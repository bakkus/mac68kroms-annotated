; DrawArc.s
; Arc drawing
; $00805C-$008830
;
; DrawArc paints an oval, a round rectangle, an arc or a wedge into the
; port bitmap. StdOval, StdArc and StdRRect choose the verb and call it.
; InitOval and BumpOval keep the left and right edges of one oval; PutOval
; uses those two when a frame joins the open region.
;
; A full turn is the whole oval. A shorter arc is cut by two lines that
; run from the center to the ends. A hollow shape leaves a hole the
; thickness of the pen. The clip region and the visible region make the
; mask, and DrawSlab paints the runs that remain.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals, Rounded-Corner Rectangles,
;        Arcs and Wedges
; Apple: QuickDraw 1984: DrawArc.a

;---------------------------------------------------------------------------------------------------
; DrawArc                                                                                   $00805C
;
; Draws one curved shape. The pen must be visible, and the mode must be a
; pattern mode, 8 to 15. ColorMap may replace the mode and the pattern.
; RSect intersects the rectangle with the bitmap and with the boxes of the
; clip region and the visible region. An empty intersection draws nothing.
;
; SlopeFromAngle supplies the slope of each end. FixMul scales it by
; width/height, and each row adds that slope to the line. At the vertical
; center the two lines trade places. The center is a signed sum, halved
; in the word, so a sum that does not fit the word puts the lines in the
; wrong place.
;
; The outer oval always exists. The inner oval exists for an outline whose
; pen does not already fill the rectangle. On the straight sides of a
; round rectangle the edges stay put. ShieldCursor hides the cursor, and
; each drawn row builds a mask and paints one, two or three runs.
;
; In:    8(A6)    arcAngle, in degrees. A negative value starts at the other
;                 end and sweeps the same number of degrees clockwise.
;                 Zero draws nothing
;        $A(A6)   startAngle, in degrees. 0 is straight up, positive is clockwise
;        $C(A6)   the pattern
;        $10(A6)  the mode. Only 8 to 15 draw
;        $12(A6)  height of the corner ovals
;        $14(A6)  width of the corner ovals
;        $16(A6)  not zero: an outline, as thick as the pen
;        $18(A6)  the rectangle
;        (A5)     the address of the QuickDraw globals
; Out:   the 20 argument bytes are removed. ShowCursor runs after ShieldCursor
; Uses:  A0. D0-D7 and A1-A5 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals, Rounded-Corner Rectangles,
;        Arcs and Wedges
; Apple: QuickDraw 1984: DrawArc.a
;---------------------------------------------------------------------------------------------------

DrawArc:
        LINK.W    A6,#-$12E                     ; lines, both ovals, the mask and the pattern
        MOVEM.L   D0-D7/A1-A5,-(SP)             ; A0 is left for the return
        MOVE.L    SP,-$34(A6)                   ; SP before the masks. It is restored on exit
        MOVE.L    A5,-$106(A6)                  ; the caller's A5
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A3                       ; the port
        TST.W     pnVis(A3)                     ; negative while the pen is hidden
        BLT.W     DRAWARC_GOHOME                ; draw nothing
        MOVE.L    A3,-$102(A6)                  ; the port, for the calls that borrow A5
        MOVE.W    8(A6),D0                      ; arcAngle
        BEQ.W     DRAWARC_GOHOME                ; an arc of 0 degrees
        BPL.W     POSANG                        ; already clockwise
        ADD.W     D0,$A(A6)                     ; a negative angle starts at the other end
        NEG.W     D0                            ; and sweeps the same number of degrees
        MOVE.W    D0,8(A6)                      ; arcAngle is now positive
POSANG:
        CMPI.W    #$0168,D0                     ; 360 degrees
        SLT.B     -$107(A6)                     ; $FF when the arc is shorter than a full turn
        MOVEQ     #-8,D0                        ; clear the low 3 bits
        AND.W     $10(A6),D0                    ; the mode
        CMPI.W    #8,D0                         ; pattern modes are 8 to 15. 8 is patCopy
        BNE.W     DRAWARC_GOHOME                ; a source mode draws nothing
        MOVE.W    $10(A6),-(SP)                 ; the mode
        MOVE.L    $C(A6),-(SP)                  ; the pattern. ColorMap may change both for colrBit
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,$C(A6)                  ; the pattern comes back
        MOVE.W    (SP)+,$10(A6)                 ; and the mode
        MOVEA.L   -$102(A6),A5                  ; A5 is the port until a call needs the globals
        MOVEA.L   clipRgn(A5),A2                ; clipRgn
        MOVEA.L   (A2),A2                       ; the clip region
        MOVEA.L   visRgn(A5),A3                 ; visRgn
        MOVEA.L   (A3),A3                       ; the visible region
        MOVE.L    $18(A6),-(SP)                 ; the rectangle
        PEA       portBits+bounds(A5)           ; the bitmap
        PEA       rgnBBox(A2)                   ; box of the clip region
        PEA       rgnBBox(A3)                   ; box of the visible region
        MOVE.W    #4,-(SP)                      ; four rectangles
        PEA       -$7C(A6)                      ; minRect, their intersection
        JSR       RSect(PC)
        BEQ.W     DRAWARC_GOHOME                ; nothing is visible
        CLR.B     -$108(A6)                     ; clear the skip flag. The top half is drawn
        TST.B     -$107(A6)                     ; $00 when the arc is a full turn
        BEQ.W     NOTARC                        ; the oval, with no wedge
        MOVE.W    $A(A6),D0                     ; startAngle
        EXT.L     D0
        DIVS.W    #$0168,D0                     ; divide by 360
        SWAP      D0                            ; the remainder
        TST.W     D0                            ; the 68000 remainder keeps the dividend's sign
        BPL.S     STARTOK
        ADDI.W    #$0168,D0                     ; bring a negative remainder up into 0 to 359
STARTOK:
        MOVE.W    D0,$A(A6)                     ; startAngle is now 0 to 359
        ADD.W     8(A6),D0                      ; add the arc
        CMPI.W    #$0168,D0                     ; 360 degrees
        BLT.S     STOPOK                        ; the stop is already inside one turn
        SUBI.W    #$0168,D0                     ; wrap a stop that passed 359
STOPOK:
        MOVE.W    D0,-$10A(A6)                  ; the stop, 0 to 359
        MOVEA.L   $18(A6),A0                    ; the rectangle
        MOVE.W    (A0),D0                       ; the top
        ADD.W     bottom(A0),D0                 ; the bottom
        ASR.W     #1,D0                         ; the vertical center. The sum is a signed word
        MOVE.W    D0,-$10C(A6)                  ; midV
        MOVE.W    left(A0),D0                   ; the left
        ADD.W     right(A0),D0                  ; the right
        ASR.W     #1,D0                         ; the horizontal center, the same signed sum
        MOVE.W    D0,-$10E(A6)                  ; midH
        MOVE.W    right(A0),D0                  ; the right
        SUB.W     left(A0),D0                   ; minus the left
        MOVE.W    D0,-$110(A6)                  ; width
        MOVE.W    bottom(A0),D0                 ; the bottom
        SUB.W     (A0),D0                       ; minus the top
        MOVE.W    D0,-$112(A6)                  ; height
        CLR.L     -(SP)                         ; the Fixed result
        MOVE.W    -$110(A6),-(SP)               ; width, the numerator
        MOVE.W    -$112(A6),-(SP)               ; height, the denominator
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D7                      ; width/height
        CLR.L     -(SP)
        MOVE.W    $A(A6),-(SP)                  ; startAngle
        JSR       SlopeFromAngle(PC)            ; the slope of the start
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)                      ; that slope
        MOVE.L    D7,-(SP)                      ; times width/height
        JSR       FixMul(PC)
        MOVE.L    (SP)+,-$116(A6)               ; slope of the start line
        CLR.L     -(SP)
        MOVE.W    -$10A(A6),-(SP)               ; the stop angle
        JSR       SlopeFromAngle(PC)
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)                         ; the Fixed result
        MOVE.L    D0,-(SP)                      ; its slope
        MOVE.L    D7,-(SP)                      ; times width/height
        JSR       FixMul(PC)
        MOVE.L    (SP)+,-$11A(A6)               ; slope of the stop line
        MOVE.W    -$10E(A6),D6                  ; midH
        SWAP      D6
        CLR.W     D6                            ; the center as a Fixed
        MOVE.W    -$112(A6),D7                  ; the height
        LSR.W     #1,D7                         ; half the height
        MOVE.W    -$114(A6),D0                  ; the fraction of the start slope, the low word at -$114
        MULU.W    D7,D0
        MOVE.L    D0,-$11E(A6)                  ; fraction times half the height
        MOVE.W    -$116(A6),D0                  ; the integer of the start slope
        MULS.W    D7,D0
        ADD.W     D0,-$11E(A6)                  ; add it into the integer half of the product
        MOVE.L    D6,D0                         ; the center
        SUB.L     -$11E(A6),D0
        MOVE.L    D0,-$11E(A6)                  ; where the start line crosses the top
        MOVE.W    -$118(A6),D0                  ; the fraction of the stop slope
        MULU.W    D7,D0
        MOVE.L    D0,-$122(A6)                  ; fraction times half the height
        MOVE.W    -$11A(A6),D0                  ; the integer of the stop slope
        MULS.W    D7,D0
        ADD.W     D0,-$122(A6)                  ; into the integer half
        SUB.L     -$122(A6),D6
        MOVE.L    D6,-$122(A6)                  ; where the stop line crosses the top
        MOVE.W    $A(A6),D0                     ; startAngle
        CMPI.W    #$00B4,D0                     ; 180 degrees
        BGE.S     STOPOK_OK                     ; the left half is measured from 270
        SUBI.W    #$005A,D0                     ; minus 90. Negative is above the center
        BRA.S     STOPOK_CONT
STOPOK_OK:
        SUBI.W    #$010E,D0                     ; minus 270
        NEG.W     D0                            ; 180 to 269 is below, 271 to 359 is above
STOPOK_CONT:
        MOVE.W    D0,-$124(A6)                  ; start flag. Negative in the top half
        MOVE.W    -$10A(A6),D0                  ; the stop angle
        CMPI.W    #$00B4,D0                     ; 180 degrees
        BGE.S     STOPOK_OK_2                   ; same split as the start
        SUBI.W    #$005A,D0                     ; minus 90, the same split
        BRA.S     STOPOK_CONT_2
STOPOK_OK_2:
        SUBI.W    #$010E,D0                     ; minus 270
        NEG.W     D0
STOPOK_CONT_2:
        MOVE.W    D0,-$126(A6)                  ; flag of the stop
        MOVE.W    8(A6),D0                      ; arcAngle
        CMPI.W    #$00B4,D0                     ; 180 degrees
        BGT.S     NOTARC                        ; wider than a semicircle: both halves are drawn
        BLT.S     ACUTE                         ; shorter than a semicircle
        CMPI.W    #$005A,$A(A6)                 ; 90 degrees. A semicircle from there is the bottom half
        SEQ.B     -$108(A6)                     ; skip the top
        BRA.S     NOTARC
ACUTE:
        MOVE.W    -$124(A6),D0                  ; both flags
        OR.W      -$126(A6),D0                  ; or them together
        SPL.B     -$108(A6)                     ; skip the top when neither end is in the top half
NOTARC:
        MOVE.L    $18(A6),-(SP)                 ; the rectangle
        PEA       -$D8(A6)                      ; the outer oval. The inner state is the next $2A bytes
        MOVE.W    $14(A6),-(SP)                 ; width of the corner ovals
        MOVE.W    $12(A6),-(SP)                 ; height of the corner ovals
        JSR       InitOval(PC)
        MOVE.W    $12(A6),D0                    ; the corner height
        ASR.W     #1,D0                         ; half of it
        ADD.W     -$D8(A6),D0                   ; plus the top of the oval
        MOVE.W    D0,-$FC(A6)                   ; the first straight row
        MOVEA.L   $18(A6),A0                    ; the rectangle
        ADD.W     bottom(A0),D0                 ; the bottom
        SUB.W     (A0),D0                       ; minus the top
        SUB.W     $12(A6),D0                    ; minus the corner height
        MOVE.W    D0,-$FE(A6)                   ; the first row of the bottom corners
        MOVE.W    #$7FFF,-$AE(A6)               ; inner top. 32767: a solid shape has no hole
        TST.B     $16(A6)                       ; the hollow flag
        BEQ.S     SOLID                         ; paint, erase, invert and fill are solid
        MOVEA.L   $18(A6),A0                    ; the rectangle
        MOVE.W    (A0),D2                       ; the top
        ADD.W     pnSize(A5),D2                 ; top plus the pen height
        MOVE.W    bottom(A0),D3                 ; the bottom
        SUB.W     pnSize(A5),D3                 ; bottom minus the pen height
        CMP.W     D3,D2
        BGE.S     SOLID                         ; the pen already fills the height
        MOVE.W    left(A0),D0                   ; the left
        ADD.W     pnSize+h(A5),D0               ; left plus the pen width
        MOVE.W    right(A0),D1                  ; the right
        SUB.W     pnSize+h(A5),D1               ; right minus the pen width
        CMP.W     D1,D0
        BGE.S     SOLID                         ; the pen already fills the width
        MOVE.W    D0,-$82(A6)                   ; inset left
        MOVE.W    D1,-$7E(A6)                   ; inset right
        MOVE.W    D2,-$84(A6)                   ; inset top. The rect is top, left, bottom, right
        MOVE.W    D3,-$80(A6)                   ; inset bottom
        PEA       -$84(A6)                      ; the inset rectangle
        PEA       -$AE(A6)                      ; the inner oval
        MOVE.W    $14(A6),D0                    ; the corner width
        SUB.W     pnSize+h(A5),D0               ; minus the pen width, once per side
        SUB.W     pnSize+h(A5),D0
        MOVE.W    D0,-(SP)                      ; the inner width
        MOVE.W    $12(A6),D0                    ; the corner height
        SUB.W     pnSize(A5),D0                 ; minus the pen height, once per side
        SUB.W     pnSize(A5),D0
        MOVE.W    D0,-(SP)                      ; the inner height
        JSR       InitOval(PC)
SOLID:
        PEA       -$7C(A6)                      ; minRect, in local coordinates
        MOVE.L    portBits+bounds(A5),-(SP)     ; topLeft of the bitmap is the origin
        MOVEA.L   -$106(A6),A5                  ; ShieldCursor goes through the caller's A5
        JSR       ShieldCursor(PC)
        MOVEA.L   -$102(A6),A5                  ; A5 is the port again
        MOVEM.W   -$7C(A6),D1-D4                ; minRect. These registers are set again before use
        MOVE.W    #$8001,-$A(A6)                ; thisV of the clip state, -32767
        MOVE.W    #$8001,-$22(A6)               ; thisV of the visible state
        MOVE.W    #$7FFF,-8(A6)                 ; nextV of the clip state
        MOVE.W    #$7FFF,-$20(A6)               ; nextV of the visible state
        MOVE.W    -$7A(A6),D2                   ; minRect.left
        SUB.W     portBits+bounds+left(A5),D2   ; minus the bitmap's left
        ANDI.W    #$FFF0,D2                     ; back to a word boundary, 16 pixels
        ADD.W     portBits+bounds+left(A5),D2   ; back into port coordinates
        MOVE.W    D2,-$EE(A6)                   ; bufLeft, the coordinate of the first mask bit
        MOVE.W    -$76(A6),D0                   ; minRect.right
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; longs in the mask, minus 1 for DBF
        MOVE.W    D0,-$F0(A6)
CLRMASK:
        CLR.L     -(SP)                         ; one long of the mask, every bit 0
        DBF       D0,CLRMASK
        MOVE.L    SP,-$EC(A6)                   ; the mask buffer
        CLR.W     -$E0(A6)                      ; 0: both regions are rectangles
        CMPI.W    #rgnData,rgnSize(A2)
        BEQ.S     CLRMASK_OK                    ; the clip region is one rectangle
        ADDQ.W    #2,-$E0(A6)                   ; 2: the clip region needs its own mask
        MOVEA.L   A2,A0                         ; the clip region
        LEA       -$18(A6),A1                   ; the clip state, 24 bytes
        MOVE.W    -$7A(A6),D0                   ; minRect.left
        MOVE.W    -$76(A6),D1                   ; minRect.right
        MOVE.W    -$EE(A6),D2                   ; bufLeft
        JSR       InitRgn(PC)                   ; its scan buffer stays on the stack
CLRMASK_OK:
        CMPI.W    #rgnData,rgnSize(A3)
        BEQ.S     CLRMASK_EXIT                  ; the visible region is one rectangle
        ADDQ.W    #4,-$E0(A6)                   ; 4: the visible region needs its own mask
        MOVEA.L   A3,A0                         ; the visible region
        LEA       -$30(A6),A1                   ; the visible state
        MOVE.W    -$7A(A6),D0                   ; minRect.left
        MOVE.W    -$76(A6),D1                   ; minRect.right
        MOVE.W    -$EE(A6),D2                   ; bufLeft
        JSR       InitRgn(PC)                   ; its scan buffer stays on the stack too
CLRMASK_EXIT:
        TST.W     -$E0(A6)                      ; 0 when both regions are rectangles
        BNE.S     CLRMASK_SKIP                  ; a complex region builds its mask per row
        MOVEA.L   -$EC(A6),A0                   ; the mask buffer
        MOVE.W    -$7A(A6),D3                   ; minRect.left
        SUB.W     -$EE(A6),D3                   ; left, relative to bufLeft
        MOVE.W    -$76(A6),D4                   ; minRect.right
        SUB.W     -$EE(A6),D4                   ; right, relative to bufLeft
        JSR       XorSlab(PC)                   ; the mask was 0, so the bits from left to right are set
CLRMASK_SKIP:
        MOVE.W    -$7C(A6),D1                   ; minRect.top
        SUB.W     portBits+bounds+top(A5),D1    ; minus the bitmap's top
        MULU.W    portBits+rowBytes(A5),D1      ; times rowBytes
        ADD.L     portBits+baseAddr(A5),D1      ; plus the base address
        SUB.W     portBits+bounds+left(A5),D2   ; D2 is still bufLeft. InitRgn and XorSlab do not write it
        LSR.W     #3,D2                         ; eight pixels in a byte
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-$F4(A6)                   ; address of the first word of the first drawn row
        CLR.L     D7                            ; D7 = 0: PatExpand leaves the pattern alone
        MOVE.W    $10(A6),D2                    ; the mode
        BCLR.B    #2,D2                         ; bit 2 set: notPatCopy through notPatBic
        BEQ.S     CLRMASK_SKIP_2                ; bit 2 was clear
        NOT.L     D7                            ; $FF in every byte. PatExpand exclusive-ors it in
CLRMASK_SKIP_2:
        JSR       SlabMode(PC)                  ; A0 = the DrawSlab loop for the low two mode bits
        MOVE.L    A0,-$FA(A6)                   ; the loop
        MOVE.W    portBits+bounds+left(A5),D2   ; horizontal phase of the pattern
        MOVEA.L   $C(A6),A0                     ; the pattern
        LEA       -$74(A6),A1                   ; sixteen longs, one for each pattern row
        MOVEA.L   -$106(A6),A5                  ; PatExpand reads the port through (A5)
        JSR       PatExpand(PC)
        MOVEA.L   -$102(A6),A5                  ; A5 is the port again
        MOVEQ     #15,D7                        ; low 4 bits of minRect.top
        AND.W     -$7C(A6),D7                   ; the low 4 bits select the pattern row
        LSL.W     #2,D7                         ; four bytes per row
        MOVE.L    -$74(A6,D7.W),D6              ; the pattern long for this row
        MOVE.W    -$EE(A6),D1                   ; bufLeft
        SUB.W     D1,-$7A(A6)                   ; minRect.left, relative to bufLeft
        SUB.W     D1,-$76(A6)                   ; minRect.right
        SUB.W     D1,-$D2(A6)                   ; outer left edge
        SUB.W     D1,-$CE(A6)                   ; outer right edge
        SUB.W     D1,-$A8(A6)                   ; inner left edge
        SUB.W     D1,-$A4(A6)                   ; inner right edge
        SUB.W     D1,-$11E(A6)                  ; the integer of the start line
        SUB.W     D1,-$122(A6)                  ; the integer of the stop line
        MOVE.W    -$D8(A6),-$F6(A6)             ; the row, starting at the top of the oval
DRAWARC_NEXTROW:
        MOVE.W    -$F6(A6),D0                   ; the row
        CMP.W     -$FC(A6),D0                   ; the first straight row
        BLT.S     YESBUMP                       ; still in the top corners
        CMP.W     -$FE(A6),D0                   ; the first row of the bottom corners
        BLT.S     NOBUMP                        ; straight sides: the edges stay put
YESBUMP:
        PEA       -$D8(A6)                      ; the outer oval
        MOVE.W    D0,-(SP)                      ; this row
        JSR       BumpOval(PC)
        PEA       -$AE(A6)                      ; the inner oval
        MOVE.W    D0,-(SP)                      ; this row
        JSR       BumpOval(PC)                  ; top 32767 makes a solid hole return at once
NOBUMP:
        CMP.W     -$10C(A6),D0                  ; the vertical center
        BNE.S     ACUTE1_SKIP_2                 ; not the center yet
        TST.B     -$107(A6)                     ; $00 for a full turn
        BEQ.S     ACUTE1_SKIP_2                 ; no swap
        NEG.W     -$124(A6)                     ; the top-half test now reads the bottom half
        NEG.W     -$126(A6)                     ; the stop flag too
        CLR.B     -$108(A6)                     ; the bottom half is a candidate
        MOVE.W    8(A6),D0                      ; arcAngle
        CMPI.W    #$00B4,D0                     ; 180 degrees
        BGT.S     ACUTE1_SKIP                   ; wider than a semicircle: keep going, and swap
        BLT.S     ACUTE1                        ; shorter than a semicircle
        CMPI.W    #$010E,$A(A6)                 ; a semicircle from 270 is the top half
        BNE.S     ACUTE1_SKIP                   ; some other semicircle continues
        BRA.W     DRAWARC_DONE                  ; nothing is left below the center
ACUTE1:
        MOVE.W    -$124(A6),D0                  ; the start flag
        OR.W      -$126(A6),D0                  ; both flags, after the negate
        BPL.W     DRAWARC_DONE                  ; neither end reaches into the bottom half
ACUTE1_SKIP:
        MOVE.W    -$124(A6),D0                  ; the start flag
        MOVE.W    -$126(A6),-$124(A6)
        MOVE.W    D0,-$126(A6)                  ; the two flags trade places
        MOVE.L    -$11E(A6),D0                  ; the start line
        MOVE.L    -$122(A6),-$11E(A6)
        MOVE.L    D0,-$122(A6)                  ; the two lines trade places
        MOVE.L    -$116(A6),D0                  ; the start slope
        MOVE.L    -$11A(A6),-$116(A6)
        MOVE.L    D0,-$11A(A6)                  ; the slopes follow their lines
        MOVE.W    -$F6(A6),D0                   ; the row, which the swaps used D0 for
ACUTE1_SKIP_2:
        CMP.W     -$7C(A6),D0                   ; minRect.top
        BLT.W     NODRAW                        ; above the drawn rows: move the lines, leave the bitmap
        TST.B     -$108(A6)                     ; the skip flag
        BNE.W     DOSLAB_SKIP                   ; this half is empty. The bitmap still advances
        JSR       MASKUPDATE(PC)
        TST.B     -$107(A6)                     ; set when the arc is shorter than a full turn
        BNE.S     NOMASK_OK                     ; an arc: the two lines cut this row
        MOVE.W    -$F6(A6),D0                   ; the row
        CMP.W     -$AE(A6),D0                   ; the inner top
        BLT.W     SOVAL                         ; above the hole
        CMP.W     -$AC(A6),D0                   ; the inner bottom
        BGE.W     SOVAL                         ; below the hole: one solid run
        BRA.W     HOVAL                         ; the hole is open on this row
NOMASK_OK:
        MOVE.W    -$D2(A6),D1                   ; the outer left
        TST.W     -$124(A6)                     ; the start flag. Negative: the line can cut this edge
        BPL.S     NOMASK_SKIP                   ; this end does not cut the left
        CMP.W     -$11E(A6),D1                  ; the start line
        BGE.S     NOMASK_SKIP                   ; the edge is already to the right of the line
        MOVE.W    -$11E(A6),D1                  ; pull the left edge to the line
NOMASK_SKIP:
        MOVE.W    D1,-$128(A6)                  ; clipped outer left
        MOVE.W    -$CE(A6),D2                   ; the outer right
        TST.W     -$126(A6)                     ; the stop flag
        BPL.S     NOMASK_SKIP_2                 ; this end does not cut the right
        CMP.W     -$122(A6),D2                  ; the stop line
        BLE.S     NOMASK_SKIP_2                 ; the edge is already to the left of the line
        MOVE.W    -$122(A6),D2                  ; pull the right edge to the line
NOMASK_SKIP_2:
        MOVE.W    D2,-$12A(A6)                  ; clipped outer right
        MOVE.W    -$F6(A6),D0                   ; the row
        CMP.W     -$AE(A6),D0                   ; the inner top
        BLT.W     SARC                          ; no hole on this row
        CMP.W     -$AC(A6),D0                   ; the inner bottom
        BGE.W     SARC                          ; no hole on this row
        MOVE.W    -$A8(A6),D0                   ; the inner left
        TST.W     -$126(A6)                     ; the stop flag
        BPL.S     NOMASK_SKIP_3                 ; the stop line does not cut the inner left
        CMP.W     -$122(A6),D0                  ; the stop line
        BLE.S     NOMASK_SKIP_3                 ; already on the line's side
        MOVE.W    -$122(A6),D0                  ; pull the inner left to the line
NOMASK_SKIP_3:
        MOVE.W    D0,-$12C(A6)                  ; clipped inner left
        MOVE.W    -$A4(A6),D0                   ; the inner right
        TST.W     -$124(A6)                     ; the start flag
        BPL.S     NOMASK_SKIP_4                 ; the start line does not cut the inner right
        CMP.W     -$11E(A6),D0                  ; the start line
        BGE.S     NOMASK_SKIP_4                 ; already on the line's side
        MOVE.W    -$11E(A6),D0                  ; pull the inner right to the line
NOMASK_SKIP_4:
        MOVE.W    D0,-$12E(A6)                  ; clipped inner right
        CMP.W     D2,D1                         ; clipped outer left against clipped outer right
        BGE.S     NOMASK_NO                     ; the ordinary span is empty
        MOVE.W    -$12C(A6),D2                  ; the first run ends at the clipped inner left
        BSR.S     ONESLAB                       ; outer left to inner left
        MOVE.W    -$12E(A6),D1                  ; the second run starts at the clipped inner right
        MOVE.W    -$12A(A6),D2                  ; and ends at the clipped outer right
        BRA.W     DOSLAB
NOMASK_NO:
        MOVE.W    -$124(A6),D0                  ; the start flag
        AND.W     -$126(A6),D0                  ; both flags
        BPL.W     DOSLAB_SKIP                   ; an end is outside this half
        CMPI.W    #$00B4,8(A6)                  ; arcAngle
        BLE.W     DOSLAB_SKIP                   ; 180 or less, and an empty span: draw nothing
        CMP.W     -$12C(A6),D2                  ; clipped outer right against clipped inner left
        BNE.S     NOMASK_NO_2
        MOVE.W    -$A8(A6),D2                   ; use the unclipped inner left
        BRA.W     NOMASK_CONT
NOMASK_NO_2:
        MOVE.W    -$128(A6),D0                  ; clipped outer left
        CMP.W     -$12E(A6),D0                  ; against the clipped inner right
        BNE.S     NOMASK_NO_3                   ; not this pair
        MOVE.W    -$A4(A6),D1                   ; the unclipped inner right
        MOVE.W    -$12A(A6),D2                  ; the clipped outer right
NOMASK_CONT:
        BSR.S     ONESLAB                       ; that extra run
NOMASK_NO_3:
        MOVE.W    -$D2(A6),D1                   ; the unclipped outer left
        MOVE.W    -$12C(A6),D2                  ; to the clipped inner left
        BSR.S     ONESLAB                       ; outer left to inner left
        MOVE.W    -$12E(A6),D1                  ; the clipped inner right
        MOVE.W    -$CE(A6),D2                   ; to the unclipped outer right
        BRA.S     DOSLAB

;---------------------------------------------------------------------------------------------------
; ONESLAB                                                                                   $0085B2
;
; Paints one horizontal run and returns to the caller. DrawSlab returns
; through the address this BSR pushed. D1 and D2 are already the edges,
; and D6 is the pattern word for the row.
;
; In:    D1       the left pixel
;        D2       the right pixel, exclusive
;        D6       the pattern word
;        -$FA(A6) the mode loop from SlabMode
;        -$F4(A6) the destination row
;        -$EC(A6) the mask row
;        -$7C(A6) minRect. DrawSlab clips the run to its left and right
; Out:   the run, when the mode loop returns
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw 1984: DrawArc.a
;---------------------------------------------------------------------------------------------------

ONESLAB:
        MOVEA.L   -$FA(A6),A0                   ; the mode loop
        MOVEA.L   -$F4(A6),A1                   ; the destination row
        MOVEA.L   -$EC(A6),A2                   ; the mask
        LEA       -$7C(A6),A3                   ; minRect
        JMP       DrawSlab(PC)
SARC:
        CMP.W     D2,D1                         ; clipped outer left against clipped outer right
        BLT.S     DOSLAB                        ; one run across the wedge
        MOVE.W    -$124(A6),D0
        AND.W     -$126(A6),D0                  ; both flags
        BPL.W     DOSLAB_SKIP                   ; an end is outside this half
        CMPI.W    #$00B4,8(A6)                  ; arcAngle
        BLE.S     DOSLAB_SKIP                   ; 180 or less: the empty span draws nothing
        MOVE.W    -$D2(A6),D1                   ; the unclipped outer left
        BSR.S     ONESLAB                       ; out to the clipped outer right
        MOVE.W    -$128(A6),D1                  ; the clipped outer left
        MOVE.W    -$CE(A6),D2                   ; the unclipped outer right
        BRA.S     DOSLAB
HOVAL:
        MOVE.W    -$D2(A6),D1                   ; the outer left
        MOVE.W    -$A8(A6),D2                   ; to the inner left
        BSR.S     ONESLAB
        MOVE.W    -$A4(A6),D1                   ; the inner right
        MOVE.W    -$CE(A6),D2                   ; to the outer right
        BSR.S     ONESLAB
        BRA.S     DOSLAB_SKIP                   ; the outline has no third run
SOVAL:
        MOVE.W    -$D2(A6),D1                   ; the outer left
        MOVE.W    -$CE(A6),D2                   ; to the outer right. No hole on this row
DOSLAB:
        BSR.S     ONESLAB                       ; paint the run
DOSLAB_SKIP:
        ADDQ.W    #4,D7                         ; the next pattern row
        ANDI.W    #$003F,D7                     ; sixteen rows, then the pattern repeats
        MOVE.L    -$74(A6,D7.W),D6
        MOVE.W    portBits+rowBytes(A5),D0      ; rowBytes
        EXT.L     D0
        ADD.L     D0,-$F4(A6)                   ; down one row of the bitmap
NODRAW:
        MOVE.L    -$116(A6),D0                  ; slope of the start line
        ADD.L     D0,-$11E(A6)                  ; the start line moves
        MOVE.L    -$11A(A6),D0                  ; slope of the stop line
        ADD.L     D0,-$122(A6)                  ; the stop line moves
        ADDQ.W    #1,-$F6(A6)                   ; the next row
        MOVE.W    -$F6(A6),D0
        CMP.W     -$78(A6),D0                   ; minRect.bottom. The bottom row is left alone
        BLT.W     DRAWARC_NEXTROW
DRAWARC_DONE:
        MOVEA.L   -$106(A6),A5                  ; the caller's A5
        JSR       ShowCursor(PC)                ; balances ShieldCursor
DRAWARC_GOHOME:
        MOVEA.L   -$34(A6),SP                   ; drops every mask
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return
        ADDA.W    #$0014,SP                     ; rectangle, oval, flag, mode, pattern, angles
        JMP       (A0)                          ; back to the caller

;---------------------------------------------------------------------------------------------------
; MASKUPDATE                                                                                $00865C
;
; Builds the mask for the row in -$F6(A6). The word at -$E0(A6) is 0 when
; both regions are rectangles, 2 for the clip region, 4 for the visible
; region and 6 for both. Those values index four distances.
;
; The distances are $0008, $000A, $001E and $0032. The second pair is the
; bytes of the ORI below, so that ORI is not an instruction and it does
; not run. $0008 is the RTS: the mask XorSlab filled is right for every
; row. $000A seeks the clip region and uses its mask. $001E does the same
; for the visible region. $0032 seeks both and ANDs the masks.
;
; In:    -$E0(A6)  0, 2, 4 or 6
;        -$F6(A6)  the row
; Out:   -$EC(A6)  the address of the mask for this row
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw 1984: DrawArc.a
;---------------------------------------------------------------------------------------------------

MASKUPDATE:
        MOVE.W    -$E0(A6),D0                   ; 0, 2, 4 or 6
        MOVE.W    MASKUPDATE_TBL(PC,D0.W),D0
        JMP       MASKUPDATE_TBL(PC,D0.W)
MASKUPDATE_TBL:
        DC.W      $0008,$000A                   ; rectangles, and the clip region only
        ORI.B     #$32,(A6)+                    ; $001E and $0032: visible only, and both
        RTS                                     ; the mask from XorSlab stands
        MOVE.W    -$F6(A6),D0                   ; the row
        LEA       -$18(A6),A1                   ; the clip state
        JSR       SeekRgn(PC)
        MOVE.L    scanBuf(A1),-$EC(A6)          ; use the clip mask itself
        RTS
        MOVE.W    -$F6(A6),D0                   ; the row
        LEA       -$30(A6),A1                   ; the visible state
        JSR       SeekRgn(PC)
        MOVE.L    scanBuf(A1),-$EC(A6)          ; use the visible mask itself
        RTS
        MOVE.W    -$F6(A6),D0                   ; the row
        LEA       -$18(A6),A1                   ; the clip state
        JSR       SeekRgn(PC)
        LEA       -$30(A6),A1                   ; the visible state. D0 is still the row
        JSR       SeekRgn(PC)
        MOVEA.L   -$10(A6),A0                   ; scanBuf of the clip state
        MOVEA.L   -$28(A6),A1                   ; scanBuf of the visible state
        MOVEA.L   -$EC(A6),A2                   ; the combined mask
        MOVE.W    -$F0(A6),D1                   ; longs, minus 1
MASKUPDATE_LOOP:
        MOVE.L    (A0)+,D0                      ; a long of the clip mask
        AND.L     (A1)+,D0                      ; and the visible mask
        MOVE.L    D0,(A2)+
        DBF       D1,MASKUPDATE_LOOP
        RTS

;---------------------------------------------------------------------------------------------------
; InitOval                                                                                  $0086CA
;
; Prepares an oval state for its top row. The width and the height are
; clamped to the rectangle, and a negative one becomes zero. Both edges
; start at the horizontal center, and the right edge is half a pixel
; further right. FixRatio makes height/width. LongMul squares it into
; the step, 64 bits with 32 fraction bits, and the bump is twice that.
;
; The record is $2A bytes:
;   $00  top         the first row
;   $02  bottom      the row after the last
;   $04  y           1 minus the height
;   $06  left        Fixed
;   $0A  right       Fixed
;   $0E  decision    twice the height, minus 1
;   $12  square      64 bits, starting at 0
;   $1A  step        64 bits
;   $22  bump        64 bits
;
; In:    8(A6)    height of the oval
;        $A(A6)   width of the oval
;        $C(A6)   the state record
;        $10(A6)  the rectangle
; Out:   the state. The four arguments are removed
; Uses:  A0. D0-D7 and A1-A5 are restored
; Apple: QuickDraw 1984: DrawArc.a
;---------------------------------------------------------------------------------------------------

InitOval:
        LINK.W    A6,#0                         ; no locals
        MOVEM.L   D0-D7/A0-A5,-(SP)             ; all of these come back
        MOVEA.L   $10(A6),A0                    ; the rectangle
        MOVEA.L   $C(A6),A1                     ; the state
        MOVE.W    (A0),(A1)                     ; top of the rectangle, the first row
        MOVE.W    bottom(A0),2(A1)              ; the bottom, the row after the last
        MOVE.W    $A(A6),D2                     ; the width
        BGE.S     OK1
        CLR.W     D2                            ; a negative width is zero
OK1:
        MOVE.W    8(A6),D1                      ; the height
        BGE.S     OK1_NO
        CLR.W     D1                            ; a negative height is zero
OK1_NO:
        MOVE.W    right(A0),D0                  ; the right
        SUB.W     left(A0),D0                   ; minus the left
        CMP.W     D0,D2                         ; the rectangle's width
        BLE.S     INITOVAL_OK3
        MOVE.W    D0,D2                         ; the oval is no wider than the rectangle
INITOVAL_OK3:
        MOVE.W    bottom(A0),D0                 ; the bottom
        SUB.W     (A0),D0                       ; minus the top
        CMP.W     D0,D1
        BLE.S     INITOVAL_OK3_NO               ; height already fits
        MOVE.W    D0,D1                         ; cut it down to the rectangle
INITOVAL_OK3_NO:
        MOVE.W    right(A0),$A(A1)              ; the right edge, integer
        CLR.W     $C(A1)                        ; its fraction starts at 0
        MOVE.W    left(A0),6(A1)                ; the left edge, integer
        CLR.W     8(A1)                         ; its fraction starts at 0
        MOVE.W    D2,D0                         ; the width
        SWAP      D0
        CLR.W     D0                            ; the width as a Fixed
        LSR.L     #$1,D0                        ; half the width
        ADD.L     D0,6(A1)                      ; the left edge moves to the center
        SUB.L     D0,$A(A1)                     ; the right edge moves to the center
        ADDI.L    #$8000,$A(A1)                 ; and half a pixel further right
        MOVEQ     #1,D0
        SUB.W     D1,D0                         ; 1 minus the height
        MOVE.W    D0,4(A1)                      ; y
        MOVE.W    D1,D0                         ; the height
        EXT.L     D0
        ADD.L     D0,D0                         ; twice the height
        SUBQ.L    #1,D0                         ; minus 1
        MOVE.L    D0,$E(A1)                     ; the decision
        CLR.L     $12(A1)                       ; the square starts at 0
        CLR.L     $16(A1)                       ; both halves
        CLR.L     -(SP)                         ; the Fixed result
        MOVE.W    D1,-(SP)                      ; height, the numerator
        MOVE.W    D2,-(SP)                      ; width, the denominator
        JSR       FixRatio(PC)
        MOVE.L    (SP),-(SP)                    ; the ratio again, so LongMul squares it
        PEA       $1A(A1)                       ; the result address
        JSR       LongMul(PC)
        MOVE.L    $1E(A1),D0                    ; the low half of the step
        ADD.L     D0,D0
        MOVE.L    D0,$26(A1)                    ; the low half of the bump is twice that
        MOVE.L    $1A(A1),D0                    ; the high half of the step
        ADDX.L    D0,D0
        MOVE.L    D0,$22(A1)                    ; the high half of the bump, with the carry
        MOVEM.L   (SP)+,D0-D7/A0-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; the rectangle, the state, the width and the height
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BumpOval                                                                                  $00878A
;
; Moves the oval's edges to one row. A row above the top, or at or below
; the bottom, leaves the state alone.
;
; The decision is compared with the high half of the square. While the
; decision is greater, the edges move apart by half a pixel, the step is
; added to the square, and the bump is added to the step. While the
; decision is less, the edges move together, the bump is taken off the
; step, and that new step is taken off the square. The decision then
; loses 4 times one more than y, and y grows by 2.
;
; In:    8(A6)   the row
;        $A(A6)  the state record
; Out:   the edges, the square, the step and the decision. The two
;        arguments are removed
; Uses:  A0. D0-D7 and A1-A5 are restored
; Apple: QuickDraw 1984: DrawArc.a
;---------------------------------------------------------------------------------------------------

BumpOval:
        LINK.W    A6,#0                         ; no locals
        MOVEM.L   D0-D7/A0-A5,-(SP)             ; all of these come back
        MOVEA.L   $A(A6),A2                     ; the state
        MOVE.W    8(A6),D0                      ; the row
        CMP.W     (A2),D0                       ; the first row
        BLT.W     BUMPOVAL_GOHOME               ; above the oval
        CMP.W     2(A2),D0                      ; the bottom
        BGE.W     BUMPOVAL_GOHOME               ; at or below the bottom
        MOVE.L    #$8000,D3                     ; half a pixel, as a Fixed
        MOVE.L    $A(A2),D2                     ; the right edge
        MOVE.L    6(A2),D1                      ; the left edge
        MOVE.L    $E(A2),D4                     ; the decision
        BRA.S     BUMPOVAL_WHILE1
BUMPOVAL_MORE1:
        ADD.L     D3,D2                         ; the right edge moves right
        SUB.L     D3,D1                         ; the left edge moves left
        LEA       $22(A2),A0                    ; one past the bump, so the predecrement reads it
        LEA       $1A(A2),A1                    ; one past the step
        SUB.W     D0,D0                         ; D0 becomes 0, and so does the extend bit
        ADDX.L    -(A0),-(A1)                   ; low half of the square, plus the low half of the step
        ADDX.L    -(A0),-(A1)                   ; high half of the square, plus the high half of the step
        LEA       $2A(A2),A0                    ; one past the end of the record
        LEA       $22(A2),A1                    ; one past the bump
        SUB.W     D0,D0                         ; clear the extend bit again
        ADDX.L    -(A0),-(A1)                   ; low half of the step, plus the low half of the bump
        ADDX.L    -(A0),-(A1)                   ; high half of the step, plus the high half of the bump
BUMPOVAL_WHILE1:
        CMP.L     $12(A2),D4                    ; the decision against the high half of the square
        BGT.S     BUMPOVAL_MORE1                ; still too far inside: take another half pixel
        BRA.S     BUMPOVAL_WHILE2
BUMPOVAL_MORE2:
        SUB.L     D3,D2                         ; the right edge moves left
        ADD.L     D3,D1                         ; the left edge moves right
        LEA       $2A(A2),A0                    ; one past the end of the record
        LEA       $22(A2),A1                    ; one past the bump
        SUB.W     D0,D0                         ; clear the extend bit
        SUBX.L    -(A0),-(A1)                   ; take the bump off the low half of the step
        SUBX.L    -(A0),-(A1)                   ; and off the high half
        LEA       $22(A2),A0                    ; one past the bump
        LEA       $1A(A2),A1                    ; one past the step
        SUB.W     D0,D0                         ; clear the extend bit
        SUBX.L    -(A0),-(A1)                   ; take the new step off the low half of the square
        SUBX.L    -(A0),-(A1)                   ; and off the high half
BUMPOVAL_WHILE2:
        CMP.L     $12(A2),D4                    ; the decision against the square again
        BLT.S     BUMPOVAL_MORE2                ; still too far outside: take another half pixel back
        MOVE.L    D2,$A(A2)                     ; the right edge
        MOVE.L    D1,6(A2)                      ; the left edge
        MOVE.W    4(A2),D0                      ; y
        ADDQ.W    #1,D0                         ; one more than y
        EXT.L     D0
        ASL.L     #$2,D0                        ; times 4
        SUB.L     D0,$E(A2)                     ; the decision steps down by that
        ADDQ.W    #2,4(A2)                      ; y moves on by 2
BUMPOVAL_GOHOME:
        MOVEM.L   (SP)+,D0-D7/A0-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the state and the row
        JMP       (A0)
