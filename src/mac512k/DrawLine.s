; DrawLine.s
; Line drawing
; $0068FE-$006E1C
;
; Draws one line in the port bitmap, clipped to the clip region and the
; visible region, with the size, mode and pattern of the pen. DoLine passes
; the old pen and the new point. The pen itself is left where it was.
;
; A horizontal or vertical line is the rectangle around its ends, grown by
; the pen. A one-pixel black or white line in a rectangular clip is written
; a word at a time. A thicker one, or one with a patterned pen, goes to
; RgnBlt. A slanted line is a run of horizontal slabs. FixRatio makes the
; slope, and each row adds that slope to the two edges of the pen.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/DrawLine.m.a

;---------------------------------------------------------------------------------------------------
; DrawLine                                                                                  $0068FE
;
; Draws the line from one end to the other with the pen of the port. The pen
; does not move. A negative pnVis, or a pen mode below patCopy, draws nothing.
;
; The ends are sorted, and the pen size is added on the bottom and the right.
; RSect intersects that rectangle with the bitmap and with the boxes of the
; clip region and the visible region.
;
; Three ways remain. A horizontal or vertical line of one black or white pixel,
; inside a single clip rectangle and a single visible rectangle, is stored
; straight into the bitmap. Any other horizontal or vertical line is painted
; by RgnBlt as that rectangle. A slanted line becomes one slab on each row:
; the slope is added to both edges, and DrawSlab paints the row.
;
; In:    8(A6)   one end, v then h. This is the end pushed last
;        $C(A6)  the other end, v then h
;        (A5)    the address of the QuickDraw globals
; Out:   the two ends are removed. A0 is the return
; Uses:  A0. D0-D7 and A1-A5 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/DrawLine.m.a
;---------------------------------------------------------------------------------------------------
DrawLine:
        LINK.W    A6,#-$C0                      ; edges, masks and the expanded pattern
        MOVEM.L   D0-D7/A1-A5,-(SP)             ; A0 is left for the return
        MOVE.L    SP,-$74(A6)                   ; SP before the masks. It is restored on exit
        MOVE.L    A5,-$B6(A6)                   ; the caller's A5
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A3                       ; the port
        TST.W     pnVis(A3)                     ; negative while HidePen is in effect
        BLT.W     DRAWLINE_GOHOME               ; draw nothing
        MOVE.L    A3,-$BA(A6)                   ; the port, for the calls that borrow A5
        MOVEQ     #-8,D0                        ; keep the bits above the low three
        AND.W     pnMode(A3),D0
        CMPI.W    #8,D0                         ; pattern modes are 8 to 15. 8 is patCopy
        BNE.W     DRAWLINE_GOHOME               ; a source mode draws nothing
        MOVE.W    pnMode(A3),-(SP)
        PEA       pnPat(A3)                     ; ColorMap may change the mode and the pattern for colrBit
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,-$C0(A6)                ; the pattern
        MOVE.W    (SP)+,-$BC(A6)                ; the mode
        MOVEA.L   A3,A5                         ; A5 is the port until a call needs the globals
        MOVEA.L   clipRgn(A5),A2
        MOVEA.L   (A2),A2                       ; A2 = the clip region
        MOVEA.L   visRgn(A5),A3
        MOVEA.L   (A3),A3                       ; A3 = the visible region
        MOVE.W    $C(A6),D1                     ; v of the end that was pushed first
        MOVE.W    $E(A6),D2                     ; its h
        MOVE.W    8(A6),D3                      ; v of the end that was pushed last
        MOVE.W    $A(A6),D4                     ; its h
        CMP.W     D3,D1
        BLE.S     DRAWLINE_NOPEN                ; the vertical pair is in order
        EXG       D1,D3
DRAWLINE_NOPEN:
        CMP.W     D4,D2
        BLE.S     VOK2_NO                       ; the horizontal pair is in order
        EXG       D2,D4
VOK2_NO:
        ADD.W     pnSize+h(A5),D4               ; the pen hangs down and to the right
        ADD.W     pnSize(A5),D3
        MOVE.W    D1,-$7C(A6)                   ; lineRect: top, left, bottom, right
        MOVE.W    D2,-$7A(A6)
        MOVE.W    D3,-$78(A6)
        MOVE.W    D4,-$76(A6)
        PEA       -$7C(A6)                      ; lineRect
        PEA       portBits+bounds(A5)           ; the bitmap
        PEA       rgnBBox(A2)                   ; the box of the clip region
        PEA       rgnBBox(A3)                   ; the box of the visible region
        MOVE.W    #4,-(SP)                      ; four rectangles
        PEA       -$84(A6)                      ; minRect, the part that can show
        JSR       RSect(PC)
        BEQ.W     DRAWLINE_GOHOME               ; Z: no part shows
        PEA       -$84(A6)                      ; hide the cursor where it crosses minRect
        MOVE.L    portBits+bounds(A5),-(SP)     ; topLeft of the bitmap is the origin
        MOVEA.L   -$B6(A6),A5                   ; ShieldCursor goes through the caller's A5
        JSR       ShieldCursor(PC)
        MOVEA.L   -$BA(A6),A5                   ; A5 = the port again
        MOVE.W    $C(A6),D1                     ; the same two ends, not the sorted rectangle
        MOVE.W    $E(A6),D2
        MOVE.W    8(A6),D3
        MOVE.W    $A(A6),D4
        CMP.W     D2,D4
        BEQ.S     DRAWLINE_HVCHECK              ; the same h: vertical, or a single point
        CMP.W     D1,D3
        BGT.S     SLANTED                       ; slanted, and the last end is the lower one
        BLT.S     VSWAP                         ; slanted, and the last end is the upper one
DRAWLINE_HVCHECK:
        CMPI.L    #$10001,pnSize(A5)            ; height 1 and width 1
        BNE.S     DRAWLINE_USERGN
        MOVEA.L   -$C0(A6),A0                   ; the pattern
        MOVE.L    (A0)+,D0
        BEQ.S     DRAWLINE_PATOK                ; the first long is 0, white
        CMPI.L    #$FFFFFFFF,D0
        BNE.S     DRAWLINE_USERGN               ; neither white nor black
DRAWLINE_PATOK:
        CMP.L     (A0)+,D0
        BNE.S     DRAWLINE_USERGN               ; the two longs of the pattern differ
        CMPI.W    #$000A,(A2)
        BNE.S     DRAWLINE_USERGN               ; the clip region is more than one rectangle
        CMPI.W    #$000A,(A3)
        BEQ.W     DRAWLINE_ABLOOP_CONT          ; both regions are one rectangle: the fast line
DRAWLINE_USERGN:
        PEA       portBits(A5)                  ; source bitmap
        PEA       portBits(A5)                  ; destination bitmap. A pattern has no source
        PEA       -$84(A6)                      ; source rectangle
        PEA       -$84(A6)                      ; destination rectangle
        MOVE.W    pnMode(A5),-(SP)              ; the port's mode. RgnBlt calls ColorMap
        PEA       pnPat(A5)
        MOVE.L    clipRgn(A5),-(SP)
        MOVE.L    visRgn(A5),-(SP)
        MOVE.W    #$000A,-$86(A6)               ; size 10. The eight bytes of minRect are the box
        LEA       -$86(A6),A0
        MOVE.L    A0,-$8A(A6)                   ; a handle to that rectangular region
        PEA       -$8A(A6)                      ; third region: no clip past minRect
        MOVEA.L   -$B6(A6),A5
        JSR       RgnBlt(PC)
        BRA.W     DRAWLINE_DONE
VSWAP:
        EXG       D1,D3                         ; D1 and D2 become the upper end
        EXG       D2,D4
SLANTED:
        MOVE.W    D3,D0
        ADD.W     pnSize(A5),D0                 ; the bottom of the pen
        CMP.W     rgnBBox+top(A2),D0
        BLE.W     DRAWLINE_DONE                 ; the clip box was already in the intersection
        CMP.W     rgnBBox+bottom(A2),D1
        BGE.W     DRAWLINE_DONE                 ; so was this side of it
        MOVE.W    D2,-$90(A6)                   ; left edge. The integer is the upper h
        MOVE.W    #$8000,-$8E(A6)               ; the fraction one half
        MOVE.L    -$90(A6),-$94(A6)             ; the right edge starts equal to the left
        MOVE.W    pnSize+h(A5),D0
        BLE.W     DRAWLINE_DONE                 ; no width
        ADD.W     D0,-$94(A6)                   ; the right edge is one pen width over
        MOVE.W    pnSize(A5),D6
        BLE.W     DRAWLINE_DONE                 ; no height
        CLR.L     -(SP)                         ; space for the slope
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)                       ; dh
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)                       ; dv
        JSR       FixRatio(PC)                  ; slope = dh / dv, a Fixed number
        MOVE.L    (SP)+,D7
        MOVE.L    D7,-$98(A6)                   ; the slope
        CLR.L     -(SP)
        CLR.W     -(SP)                         ; pen height as a Fixed number, fraction 0
        MOVE.W    D6,-(SP)
        MOVE.L    D7,-(SP)
        JSR       FixMul(PC)                    ; the horizontal distance from pen top to pen bottom
        MOVE.L    (SP)+,D6
        MOVE.L    D7,D0
        ASR.L     #$1,D0                        ; half the slope, so the row uses its center
        ADD.L     D0,-$90(A6)
        ADD.L     D0,-$94(A6)
        TST.L     D7
        BMI.S     NEGSLOPE                      ; the line goes to the left
        SUB.L     D6,-$90(A6)                   ; the bottom of the pen draws the left edge
        CMPI.L    #$10000,D7                    ; 1.0, one pixel or more in each row
        BGE.S     DRAWLINE_PSLOPE_HI
        ADD.L     D7,-$90(A6)                   ; steep: add the slope back to the left edge
        BRA.S     NEGSLOPE_LOOP
DRAWLINE_PSLOPE_HI:
        SUBQ.W    #1,-$94(A6)                   ; flat: one pixel less on the right edge
        BRA.S     NEGSLOPE_LOOP
NEGSLOPE:
        SUB.L     D6,-$94(A6)                   ; the bottom of the pen draws the right edge
        CMPI.L    #$FFFF0000,D7                 ; -1.0
        BLT.S     NEGSLOPE_FLIP
        ADD.L     D7,-$94(A6)                   ; steep: add the slope to the right edge
        BRA.S     NEGSLOPE_LOOP
NEGSLOPE_FLIP:
        ADDQ.W    #1,-$90(A6)                   ; flat: one pixel more on the left edge
NEGSLOPE_LOOP:
        MOVE.W    -$84(A6),D1                   ; minRect.top
        MOVE.W    -$82(A6),D2
        MOVE.W    -$80(A6),D3
        MOVE.W    -$7E(A6),D4
        CMP.W     -$7C(A6),D1                   ; against lineRect.top
        BEQ.S     NEGSLOPE_OK                   ; the top of the line is inside minRect
        MOVE.W    D1,D0
        SUB.W     -$7C(A6),D0                   ; how many rows are hidden
        MOVE.L    D7,D5
        SWAP      D5
        MULS.W    D0,D5                         ; integer part of the slope, signed
        SWAP      D5
        CLR.W     D5
        MOVE.L    D7,D6
        MULU.W    D0,D6                         ; the fraction
        ADD.L     D6,D5
        ADD.L     D5,-$90(A6)
        ADD.L     D5,-$94(A6)                   ; both edges move by slope times those rows
NEGSLOPE_OK:
        MOVE.W    #$8001,-$A(A6)                ; thisV of the clip state, -32767
        MOVE.W    #$8001,-$22(A6)               ; thisV of the visible state
        MOVE.W    #$7FFF,-8(A6)                 ; nextV of the clip state
        MOVE.W    #$7FFF,-$20(A6)               ; nextV of the visible state
        MOVE.W    -$82(A6),D2                   ; minRect.left
        SUB.W     portBits+bounds+left(A5),D2
        ANDI.W    #$FFF0,D2                     ; back to a word boundary, 16 pixels
        ADD.W     portBits+bounds+left(A5),D2
        MOVE.W    D2,-$A6(A6)                   ; bufLeft, the coordinate of the first mask bit
        MOVE.W    -$7E(A6),D0                   ; minRect.right
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; longs in the mask, minus 1 for DBF
        MOVE.W    D0,-$A8(A6)
DRAWLINE_CLRMASK:
        CLR.L     -(SP)
        DBF       D0,DRAWLINE_CLRMASK           ; one row of mask, every bit 0
        MOVE.L    SP,-$A4(A6)                   ; the mask buffer
        CLR.W     -$8C(A6)                      ; 0: both regions are rectangles
        CMPI.W    #$000A,(A2)
        BEQ.S     DRAWLINE_INITRGN1             ; the clip region is one rectangle
        ADDQ.W    #2,-$8C(A6)                   ; 2: the clip region needs its own mask
        MOVEA.L   A2,A0
        LEA       -$18(A6),A1                   ; the clip state, 24 bytes
        MOVE.W    -$82(A6),D0                   ; minRect.left
        MOVE.W    -$7E(A6),D1                   ; minRect.right
        MOVE.W    -$A6(A6),D2                   ; bufLeft
        JSR       InitRgn(PC)                   ; the mask stays on the stack
DRAWLINE_INITRGN1:
        CMPI.W    #$000A,(A3)
        BEQ.S     DRAWLINE_INITRGN2             ; the visible region is one rectangle
        ADDQ.W    #4,-$8C(A6)                   ; 4: the visible region needs its own mask
        MOVEA.L   A3,A0
        LEA       -$30(A6),A1                   ; the visible state
        MOVE.W    -$82(A6),D0
        MOVE.W    -$7E(A6),D1
        MOVE.W    -$A6(A6),D2
        JSR       InitRgn(PC)                   ; its mask stays on the stack too
DRAWLINE_INITRGN2:
        TST.W     -$8C(A6)
        BNE.S     DRAWLINE_PIXADDR              ; a row routine builds the mask
        MOVEA.L   -$A4(A6),A0
        MOVE.W    -$82(A6),D3
        SUB.W     -$A6(A6),D3                   ; left, relative to bufLeft
        MOVE.W    -$7E(A6),D4
        SUB.W     -$A6(A6),D4                   ; right, relative to bufLeft
        JSR       XorSlab(PC)                   ; the mask was 0, so the bits from left to right are set
DRAWLINE_PIXADDR:
        MOVE.W    -$84(A6),D1                   ; minRect.top
        SUB.W     portBits+bounds+top(A5),D1
        MULU.W    portBits+rowBytes(A5),D1
        ADD.L     portBits+baseAddr(A5),D1
        SUB.W     portBits+bounds+left(A5),D2   ; D2 is still bufLeft. InitRgn does not write it
        LSR.W     #3,D2                         ; eight pixels in a byte
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-$AC(A6)                   ; address of the first word of the first row
        CLR.L     D7
        MOVE.W    -$BC(A6),D2                   ; the mode
        BCLR.B    #2,D2
        BEQ.S     DRAWLINE_SLAB_MODE            ; bit 2 clear: do not invert the pattern
        NOT.L     D7                            ; $FF in every byte. PatExpand exclusive-ors it in
DRAWLINE_SLAB_MODE:
        JSR       SlabMode(PC)                  ; A0 = the DrawSlab loop for the low two mode bits
        MOVE.L    A0,-$B2(A6)
        MOVE.W    portBits+bounds+left(A5),D2   ; horizontal phase of the pattern
        MOVEA.L   -$C0(A6),A0
        LEA       -$70(A6),A1                   ; sixteen longs, one for each pattern row
        MOVEA.L   -$B6(A6),A5                   ; PatExpand reads the port through (A5)
        JSR       PatExpand(PC)
        MOVEA.L   -$BA(A6),A5                   ; A5 = the port again
        MOVEQ     #15,D7
        AND.W     -$84(A6),D7                   ; low 4 bits of minRect.top, the pattern phase
        LSL.W     #2,D7
        MOVE.L    -$70(A6,D7.W),D6              ; the pattern long for this row
        MOVE.W    -$A6(A6),D1
        SUB.W     D1,-$90(A6)                   ; the edges are now relative to bufLeft
        SUB.W     D1,-$94(A6)
        SUB.W     D1,-$82(A6)                   ; minRect.left, relative to bufLeft
        SUB.W     D1,-$7E(A6)                   ; minRect.right
        MOVE.W    -$84(A6),-$AE(A6)             ; the row being drawn
DRAWLINE_ROW_LOOP:
        JSR       DRAWLINE_ROWLOOP(PC)          ; the mask for this row
        MOVE.W    -$90(A6),D1                   ; integer part of the left edge
        MOVE.W    -$94(A6),D2                   ; integer part of the right edge
        MOVEA.L   -$B2(A6),A0
        MOVEA.L   -$AC(A6),A1                   ; the destination row
        MOVEA.L   -$A4(A6),A2                   ; the mask
        LEA       -$84(A6),A3                   ; minRect. DrawSlab clips the slab to it
        JSR       DrawSlab(PC)
        ADDQ.W    #4,D7
        ANDI.W    #$003F,D7                     ; after 16 longs the pattern repeats
        MOVE.L    -$70(A6,D7.W),D6
        MOVE.W    portBits+rowBytes(A5),D0
        EXT.L     D0
        ADD.L     D0,-$AC(A6)                   ; down one row of the bitmap
        MOVE.L    -$98(A6),D0                   ; the slope
        ADD.L     D0,-$90(A6)
        ADD.L     D0,-$94(A6)
        ADDQ.W    #1,-$AE(A6)
        MOVE.W    -$AE(A6),D0
        CMP.W     -$80(A6),D0                   ; minRect.bottom. The bottom row is not drawn
        BLT.S     DRAWLINE_ROW_LOOP
DRAWLINE_DONE:
        MOVEA.L   -$B6(A6),A5
        JSR       ShowCursor(PC)                ; balances ShieldCursor
DRAWLINE_GOHOME:
        MOVEA.L   -$74(A6),SP                   ; drops every mask
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the two ends
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DRAWLINE_ROWLOOP                                                                          $006C88
;
; Builds the mask for the row in -$AE(A6). The word at -$8C(A6) is 0 when both
; regions are rectangles, 2 for the clip region, 4 for the visible region and
; 6 for both. Those values index a table of four distances.
;
; The distances are $0008, $000A, $001E and $0032. The second pair is the bytes
; of the ORI below, so that ORI is not an instruction and it does not run.
; $0008 is the RTS: the mask XorSlab filled is right for every row. $000A seeks
; the clip region and uses its mask. $001E does the same for the visible
; region. $0032 seeks both and ANDs the masks.
;
; In:    A6    the frame of DrawLine
; Out:   -$A4(A6)  the address of the mask for this row
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/DrawLine.m.a
;---------------------------------------------------------------------------------------------------
DRAWLINE_ROWLOOP:
        MOVE.W    -$8C(A6),D0                   ; 0, 2, 4 or 6
        MOVE.W    DRAWLINE_ROWLOOP_CONT(PC,D0.W),D0
        JMP       DRAWLINE_ROWLOOP_CONT(PC,D0.W)
DRAWLINE_ROWLOOP_CONT:
        DC.W      $0008,$000A                   ; rectangles, and the clip region only
        ORI.B     #$32,(A6)+                    ; $001E and $0032: visible only, and both
        RTS                                     ; the mask from XorSlab stands
        MOVE.W    -$AE(A6),D0                   ; the row
        LEA       -$18(A6),A1                   ; the clip state
        JSR       SeekRgn(PC)
        MOVE.L    scanBuf(A1),-$A4(A6)          ; use the clip mask itself
        RTS
        MOVE.W    -$AE(A6),D0
        LEA       -$30(A6),A1                   ; the visible state
        JSR       SeekRgn(PC)
        MOVE.L    scanBuf(A1),-$A4(A6)
        RTS
        MOVE.W    -$AE(A6),D0
        LEA       -$18(A6),A1                   ; the clip state
        JSR       SeekRgn(PC)
        LEA       -$30(A6),A1                   ; the visible state. D0 is still the row
        JSR       SeekRgn(PC)
        MOVEA.L   -$10(A6),A0                   ; scanBuf of the clip state
        MOVEA.L   -$28(A6),A1                   ; scanBuf of the visible state
        MOVEA.L   -$A4(A6),A2                   ; the combined mask
        MOVE.W    -$A8(A6),D1                   ; longs, minus 1
DRAWLINE_ABLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,DRAWLINE_ABLOOP
        RTS

;---------------------------------------------------------------------------------------------------
; DRAWLINE_ABLOOP_CONT                                                                      $006CF6
;
; The fast line: one pixel thick, horizontal or vertical, black or white, and
; clipped to one rectangle. D0 is the pattern long, 0 for white and -1 for
; black. White flips bit 2 of the mode, so a white patCopy is a black
; notPatCopy. A mode past $C changes no pixel.
;
; Below $A the loops paint black, with OR. $A, patXor, inverts, with EOR.
; $B and $C paint white, with AND of the inverted masks.
;
; In:    D0.L  the pattern long, 0 or -1
;        D1-D4 the two ends, v and h of each
;        A5    the port
;        A6    the frame of DrawLine
; Out:   goes to DRAWLINE_DONE
; Uses:  D0-D3, D5-D7, A4
; Apple: QuickDraw/Classic/DrawLine.m.a
;---------------------------------------------------------------------------------------------------
DRAWLINE_ABLOOP_CONT:
        MOVE.W    -$BC(A6),D5                   ; the mode
        TST.W     D0
        BNE.S     DRAWLINE_ABLOOP_NO            ; black: the mode stays
        EORI.W    #4,D5                         ; white: flip bit 2, the pattern-invert bit
DRAWLINE_ABLOOP_NO:
        CMPI.W    #$000C,D5
        BGT.W     DRAWLINE_DONE                 ; past notPatCopy: the mode changes no pixel
        CMP.W     D1,D3
        BNE.W     HSET_LOOP_END_2               ; the two v coordinates differ: vertical
        BSR.W     VSET_NEXT                     ; A4 = the first word, D0 = the bit, D1 = its word
        JSR       BitMask(PC)                   ; bits of that word from the pixel through bit 15
        MOVE.W    D0,D6
        MOVE.W    -$7E(A6),D2                   ; minRect.right
        SUB.W     portBits+bounds+left(A5),D2
        MOVE.W    D2,D0
        JSR       LeftMask(PC)                  ; bits of the last word that the line owns
        MOVE.W    D0,D3
        LSR.W     #4,D2                         ; the word that holds the right edge
        CMPI.W    #$000A,D5
        BLT.S     HSET                          ; below patXor: paint black
        BEQ.S     HTOGL                         ; patXor: invert
        NOT.W     D6                            ; patBic or notPatCopy: paint white
        NOT.W     D3
        SUB.W     D1,D2                         ; words after the first
        BEQ.S     DRAWLINE_ABLOOP_CONT_5        ; the line is in one word
        AND.W     D6,(A4)+
        CLR.L     D6                            ; D6 = 0, so the first mask is done
        SUBQ.W    #1,D2
        BEQ.S     DRAWLINE_ABLOOP_CONT_5        ; no full words
        LSR.W     #1,D2                         ; longs, and the carry is one extra word
        BCC.S     DRAWLINE_ABLOOP_CONT_3
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     DRAWLINE_ABLOOP_CONT_4
DRAWLINE_ABLOOP_CONT_2:
        MOVE.L    D6,(A4)+
DRAWLINE_ABLOOP_CONT_3:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
DRAWLINE_ABLOOP_CONT_4:
        BGT.S     DRAWLINE_ABLOOP_CONT_2        ; two longs still to clear
        BEQ.S     DRAWLINE_ABLOOP_CONT_3        ; one long still to clear
DRAWLINE_ABLOOP_CONT_5:
        OR.W      D3,D6                         ; one word: D6 still holds the first mask
        AND.W     D6,(A4)
        BRA.W     DRAWLINE_DONE
HTOGL:
        SUB.W     D1,D2                         ; words after the first
        BEQ.S     HTOGL_END
        EOR.W     D6,(A4)+
        MOVEQ     #-1,D6                        ; D6 = -1 for the full words
        SUBQ.W    #1,D2
        BEQ.S     HTOGL_END
        LSR.W     #1,D2
        BCC.S     HTOGL_DBL_LONG
        EOR.W     D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     HTOGL_LOOP_END
HTOGL_NEXT_LONG:
        NOT.L     (A4)+
HTOGL_DBL_LONG:
        NOT.L     (A4)+
        SUBQ.W    #2,D2
HTOGL_LOOP_END:
        BGT.S     HTOGL_NEXT_LONG               ; two longs still to invert
        BEQ.S     HTOGL_DBL_LONG                ; one long still to invert
HTOGL_END:
        AND.W     D3,D6
        EOR.W     D6,(A4)
        BRA.W     DRAWLINE_DONE
HSET:
        SUB.W     D1,D2                         ; words after the first
        BEQ.S     HSET_END
        OR.W      D6,(A4)+
        MOVEQ     #-1,D6                        ; D6 = -1 for the full words
        SUBQ.W    #1,D2
        BEQ.S     HSET_END
        LSR.W     #1,D2
        BCC.S     HSET_DBL_LONG
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     HSET_LOOP_END
HSET_NEXT_LONG:
        MOVE.L    D6,(A4)+
HSET_DBL_LONG:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
HSET_LOOP_END:
        BGT.S     HSET_NEXT_LONG                ; two longs still to set
        BEQ.S     HSET_DBL_LONG                 ; one long still to set
HSET_END:
        AND.W     D3,D6
        OR.W      D6,(A4)
        BRA.W     DRAWLINE_DONE
HSET_LOOP_END_2:
        CMP.W     D2,D4                         ; the flags are unused
        BSR.W     VSET_NEXT
        JSR       LEFTMASK_CONT(PC)             ; the single bit of this column
        MOVE.W    -$80(A6),D1                   ; minRect.bottom
        SUB.W     -$84(A6),D1                   ; minus minRect.top
        SUBQ.W    #1,D1                         ; rows, minus 1 for DBF
        CMPI.W    #$000A,D5
        BLT.S     VSET                          ; below patXor: paint black
        BEQ.S     VTOGL                         ; patXor: invert
        NOT.W     D0                            ; patBic or notPatCopy: paint white
VCLR:
        AND.W     D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,VCLR
        BRA.W     DRAWLINE_DONE
VTOGL:
        EOR.W     D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,VTOGL
        BRA.W     DRAWLINE_DONE
VSET:
        OR.W      D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,VSET
        BRA.W     DRAWLINE_DONE

;---------------------------------------------------------------------------------------------------
; VSET_NEXT                                                                                 $006DF2
;
; Finds the first pixel of a fast line in the bitmap.
;
; In:    A5    the port
;        A6    the frame of DrawLine. minRect.top and minRect.left are the pixel
; Out:   A4    the word that holds the pixel
;        D0    the pixel's distance from the left of the bitmap
;        D1    the number of that word in the row
;        D7    the bytes in a row
; Uses:  D0, D1, D7, A4
; Apple: QuickDraw/Classic/DrawLine.m.a
;---------------------------------------------------------------------------------------------------
VSET_NEXT:
        MOVE.W    -$84(A6),D1                   ; minRect.top
        MOVE.W    -$82(A6),D2                   ; minRect.left
        MOVEA.L   portBits+baseAddr(A5),A4      ; the bitmap
        MOVE.W    D1,D0
        SUB.W     portBits+bounds+top(A5),D0
        MOVE.W    portBits+rowBytes(A5),D7      ; rowBytes
        MULU.W    D7,D0
        ADDA.L    D0,A4
        MOVE.W    D2,D0
        SUB.W     portBits+bounds+left(A5),D0   ; minRect.left, in pixels from the bitmap's left
        MOVE.W    D0,D1                         ; the word in the row
        LSR.W     #4,D1                         ; twice: the count is in words, the address in bytes
        ADDA.W    D1,A4
        ADDA.W    D1,A4
        RTS
