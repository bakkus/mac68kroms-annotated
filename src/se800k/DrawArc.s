; DrawArc.s
; Draws all shapes of QuickDraw that have curves
;
; The start of FrameRoundRect.s also tells about this file.
;
; FAULTS. DrawArc has a fault.

;---------------------------------------------------------------------------------------------------
; DrawArc
;
; Draws all shapes of QuickDraw that have curves: ovals, round rectangles, arcs and wedges, full or
; as an outline. It goes down row by row. An oval state record gives the left and the right edge of
; the outer oval on each row. A different record gives the hole of an outline. For an arc, line1 and
; line2 go from the center to the ends of the arc and cut the row. DrawSlab draws the parts that
; stay, through the mask. This part prepares all values. The loop starts in INITONE_DrawArc.
;
; There is a fault: the center is (top + bottom) / 2 in signed words. If the sum is more than 32767
; or less than -32768, the lines of an arc start at an incorrect point. The same occurs for left +
; right. A system patch corrects this on the Plus, SE and Portable (AllB&WQDPatch.a:349-449).
;
; In:    4(SP).W   arcAngle in degrees, negative = counterclockwise
;        6(SP).W   startAngle in degrees, 0 = up
;        8(SP).L   address of the pattern
;        $C(SP).W  transfer mode, 8 to 15. With other modes the routine does not draw
;        $E(SP).W  height of the corner ovals
;        $10(SP).W width of the corner ovals
;        $12(SP).B not zero: only an outline, as thick as the pen
;        $14(SP).L address of the rectangle
;        A5.L      address of the pointer to the QuickDraw globals
; Out:   none
; Uses:  A0
; Name:  Apple, DrawArc.m.a:46
; Apple: QuickDraw/Classic/DrawArc.m.a:46-534
;---------------------------------------------------------------------------------------------------
DrawArc:
        LINK.W    A6,#-daPatIndex               ; daPatIndex is the last field, thus this is the size of the frame
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-daSaveStk(A6)
        MOVE.L    A5,-daSaveA5(A6)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3                       ; thePort
        TST.W     pnVis(A3)
        BLT.W     GOHOME_DrawArc                ; the pen is hidden
        MOVE.L    A3,-daPort(A6)
        MOVEQ     #-8,D0
        AND.W     daMode(A6),D0
        CMPI.W    #patCopy,D0                   ; only pattern modes, 8 to 15
        BNE.W     GOHOME_DrawArc
        ; A negative colrBit stops the color separation. Then ColorMap does not change the mode or
        ; the pattern, and the call is not necessary.
        TST.W     colrBit(A3)
        BMI.S     DrawArc.NOCOLOR
        MOVE.W    daMode(A6),-(SP)
        MOVE.L    daPat(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,daPat(A6)               ; ColorMap changes its parameters on the stack
        MOVE.W    (SP)+,daMode(A6)
        ; From here on, A5 is the port and not the globals, but not during ShieldCursor, PatExpand
        ; and ShowCursor. A2 = clipRgn, A3 = visRgn.
DrawArc.NOCOLOR:
        MOVEA.L   A3,A5
        MOVEA.L   clipRgn(A5),A2
        MOVEA.L   (A2),A2
        MOVEA.L   visRgn(A5),A3
        MOVEA.L   (A3),A3
        MOVE.L    daDstRect(A6),-(SP)
        PEA       portBounds(A5)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)                      ; 4 rectangles
        PEA       -daMinRect(A6)
        JSR       RSect(PC)                     ; their intersection
        BEQ.W     GOHOME_DrawArc                ; no pixel to draw
        ; Is the fast procedure possible? It uses no mask and no pattern. The conditions: only a
        ; rectangle clips, and the pattern is black or white.
        CLR.B     -daFastFlag(A6)
        CMPI.W    #rgnData,(A2)                 ; a region of 10 bytes is a rectangle
        BNE.S     DrawArc.FLAGOK                ; clipRgn is not
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawArc.CKPAT                 ; the 2 regions are rectangles
        MOVE.L    visRgn(A5),-(SP)
        PEA       -daMinRect(A6)
        JSR       TrimRect(PC)                  ; is the part of visRgn in daMinRect a rectangle?
        BLT.W     GOHOME_DrawArc                ; that part is empty
        BGT.S     DrawArc.FLAGOK                ; no rectangle
DrawArc.CKPAT:
        MOVEA.L   daPat(A6),A0                  ; is the pattern black or white?
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0                      ; are the 2 long words the same?
        BNE.S     DrawArc.FLAGOK
        NOT.L     D0
        BEQ.S     DrawArc.YESFLAG               ; all ones: black
        NOT.L     D0
        BNE.S     DrawArc.FLAGOK                ; not all zeros: not white
        EORI.W    #4,daMode(A6)                 ; to draw white is to draw black in the inverse mode
DrawArc.YESFLAG:
        ST        -daFastFlag(A6)               ; one color
        MOVEQ     #7,D0
        AND.W     daMode(A6),D0
        MOVE.B    DrawArc.MODEMAP(PC,D0.W),D0
        BMI.W     GOHOME_DrawArc                ; this mode does not change a pixel
        MOVE.W    D0,daMode(A6)                 ; this gives 0, 1 or 2
        BRA.S     DrawArc.FLAGOK
DrawArc.MODEMAP:
        DC.B      0                             ; patCopy with black: black
        DC.B      0                             ; patOr with black: black
        DC.B      1                             ; patXor with black: invert
        DC.B      2                             ; patBic with black: white
        DC.B      2                             ; notPatCopy with black: white
        DC.B      $FF,$FF,$FF                   ; notPatOr, notPatXor, notPatBic with black: no change
        ; Make the angles correct: arcAngle positive, startAngle from 0 to 359.
DrawArc.FLAGOK:
        CLR.B     -daSkipFlag(A6)
        MOVE.W    daArcAngle(A6),D0
        BEQ.W     GOHOME_DrawArc                ; an arc of 0 degrees
        BPL.S     DrawArc.POSANG
        ADD.W     D0,daStart(A6)                ; negative: start at the other end
        NEG.W     D0
        MOVE.W    D0,daArcAngle(A6)
DrawArc.POSANG:
        CMPI.W    #360,D0                       ; the angle is positive
        SLT       -daArcFlag(A6)
        BGE.W     DrawArc.NOTARC                ; a full oval: line1 and line2 are not necessary
        MOVE.W    daStart(A6),D0
        EXT.L     D0
        DIVS.W    #360,D0
        SWAP      D0                            ; the remainder
        TST.W     D0
        BPL.S     DrawArc.STARTOK
        ADDI.W    #360,D0
DrawArc.STARTOK:
        MOVE.W    D0,daStart(A6)                ; the start is from 0 to 359
        ADD.W     daArcAngle(A6),D0
        CMPI.W    #360,D0
        BLT.S     DrawArc.STOPOK
        SUBI.W    #360,D0
DrawArc.STOPOK:
        MOVE.W    D0,-daStopAngle(A6)           ; the stop is from 0 to 359
        ; Find the center and the size of the rectangle.
        MOVEA.L   daDstRect(A6),A0
        MOVE.W    (A0),D0
        ADD.W     bottom(A0),D0
        ASR.W     #1,D0
        MOVE.W    D0,-daMidV(A6)
        MOVE.W    left(A0),D0
        ADD.W     right(A0),D0
        ASR.W     #1,D0
        MOVE.W    D0,-daMidH(A6)
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,-daWidth(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-daHeight(A6)
        CLR.L     -(SP)
        MOVE.W    -daWidth(A6),-(SP)
        MOVE.W    -daHeight(A6),-(SP)
        _FixRatio
        MOVE.L    (SP)+,D7                      ; width / height
        ; The slope is the horizontal movement of line1 or line2 for each row. QuickDraw adjusts the
        ; angles to the rectangle: 45 degrees is always the corner. SlopeFromAngle gives the slope
        ; for equal sides. Thus the routine multiplies it by width / height.
        CLR.L     -(SP)
        MOVE.W    daStart(A6),-(SP)
        JSR       SlopeFromAngle(PC)            ; slope = -tan(angle)
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        _FixMul
        MOVE.L    (SP)+,-daSlope1(A6)
        CLR.L     -(SP)
        MOVE.W    -daStopAngle(A6),-(SP)
        JSR       SlopeFromAngle(PC)
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        _FixMul
        MOVE.L    (SP)+,-daSlope2(A6)
        ; Find where line1 and line2 cross the top of the rectangle: center - slope * height / 2. For
        ; example, a rectangle is 100 pixels wide and 50 high, and the angle is 45 degrees. The slope
        ; is -1 * 100 / 50 = -2. The top is 25 rows above the center. Thus the line crosses it 50
        ; pixels to the right of the center, at the corner.
        ; The 68000 has no multiplication of 32 bits, thus the routine multiplies the 2 words of the
        ; slope and adds the products.
        MOVE.W    -daMidH(A6),D6
        SWAP      D6
        CLR.W     D6                            ; the center as a Fixed number
        MOVE.W    -daHeight(A6),D7
        LSR.W     #1,D7
        MOVE.W    -daSlope1+2(A6),D0            ; the fraction
        MULU.W    D7,D0
        MOVE.L    D0,-daLine1(A6)
        MOVE.W    -daSlope1(A6),D0              ; the integer, with its sign
        MULS.W    D7,D0
        ADD.W     D0,-daLine1(A6)
        MOVE.L    D6,D0
        SUB.L     -daLine1(A6),D0
        MOVE.L    D0,-daLine1(A6)
        MOVE.W    -daSlope2+2(A6),D0
        MULU.W    D7,D0
        MOVE.L    D0,-daLine2(A6)
        MOVE.W    -daSlope2(A6),D0
        MULS.W    D7,D0
        ADD.W     D0,-daLine2(A6)
        SUB.L     -daLine2(A6),D6
        MOVE.L    D6,-daLine2(A6)
        ; In which part of the oval are line1 and line2? The flag is negative for the top part,
        ; positive for the bottom part, and 0 for a horizontal direction.
        MOVE.W    daStart(A6),D0
        CMPI.W    #180,D0
        BGE.S     DrawArc.west1
        SUBI.W    #90,D0                        ; 0 to 89 is up, 91 to 179 is down
        BRA.S     DrawArc.flag1
DrawArc.west1:
        SUBI.W    #270,D0                       ; 180 to 269 is down, 271 to 359 is up
        NEG.W     D0
DrawArc.flag1:
        MOVE.W    D0,-daFlag1(A6)
        MOVE.W    -daStopAngle(A6),D0
        CMPI.W    #180,D0
        BGE.S     DrawArc.west2
        SUBI.W    #90,D0
        BRA.S     DrawArc.flag2
DrawArc.west2:
        SUBI.W    #270,D0
        NEG.W     D0
DrawArc.flag2:
        MOVE.W    D0,-daFlag2(A6)
        ; Can the loop ignore the top part? Yes, if the arc is 180 degrees from 90, or if it is
        ; smaller and line1 and line2 do not go up.
        MOVE.W    daArcAngle(A6),D0
        CMPI.W    #180,D0
        BGT.S     DrawArc.NOTARC                ; more than 180: it is in the two parts
        BLT.S     DrawArc.ACUTE
        CMPI.W    #90,daStart(A6)
        SEQ       -daSkipFlag(A6)
        BRA.S     DrawArc.NOTARC
DrawArc.ACUTE:
        MOVE.W    -daFlag1(A6),D0               ; less than 180 degrees
        OR.W      -daFlag2(A6),D0
        SPL       -daSkipFlag(A6)               ; the sign is positive only if no flag is negative
        ; Prepare the outer oval.
DrawArc.NOTARC:
        MOVEA.L   daDstRect(A6),A0
        LEA       -daOuter(A6),A1
        MOVE.W    daOvHt(A6),D1
        MOVE.W    daOvWd(A6),D2
        JSR       InitOval(PC)
        ; The sides of a round rectangle are straight between the corners. The ovals must not move
        ; on these rows.
        MOVE.W    daOvHt(A6),D0
        ASR.W     #1,D0
        ADD.W     -daOuter+OVALTOP(A6),D0
        MOVE.W    D0,-daSkipTop(A6)             ; top + half the height of the corners
        MOVEA.L   daDstRect(A6),A0
        ADD.W     bottom(A0),D0
        SUB.W     (A0),D0
        SUB.W     daOvHt(A6),D0
        MOVE.W    D0,-daSkipBot(A6)             ; plus the height of the straight sides
        ; For an outline, prepare the inner oval: the pen size smaller on each side. If no area
        ; stays, the shape is solid.
        MOVE.W    #32767,-daInner+OVALTOP(A6)   ; solid: no row is as low as this
        TST.B     daHollow(A6)
        BEQ.S     DrawArc.SOLID                 ; solid
        MOVEA.L   daDstRect(A6),A0
        MOVEM.W   (A0),D0-D3                    ; D0 = top, D1 = left, D2 = bottom, D3 = right
        MOVE.L    pnSize(A5),D4                 ; height in the high word, width in the low word
        ADD.W     D4,D1
        SUB.W     D4,D3
        CMP.W     D3,D1
        BGE.S     DrawArc.SOLID                 ; the pen fills the full width
        SWAP      D4                            ; the pen height
        ADD.W     D4,D0
        SUB.W     D4,D2
        CMP.W     D2,D0
        BGE.S     DrawArc.SOLID                 ; the pen fills the full height
        MOVEM.W   D0-D3,-daTempRect(A6)
        LEA       -daTempRect(A6),A0
        LEA       -daInner(A6),A1
        MOVE.W    daOvHt(A6),D1
        SUB.W     D4,D1                         ; the pen is on 2 sides: subtract its height 2 times
        SUB.W     D4,D1
        MOVE.W    daOvWd(A6),D2
        SWAP      D4                            ; the pen width
        SUB.W     D4,D2
        SUB.W     D4,D2
        JSR       InitOval(PC)
        ; Hide the cursor if it is in the rectangle.
DrawArc.SOLID:
        PEA       -daMinRect(A6)
        MOVE.L    portBounds(A5),-(SP)          ; from local to global coordinates
        MOVEA.L   -daSaveA5(A6),A5              ; the A5 of the application. ShieldCursor of this ROM does not use it
        JSR       ShieldCursor(PC)
        MOVEA.L   -daPort(A6),A5
        ; The mask starts at the word of the bitmap that has the left edge.
        MOVE.W    -daMinRect+left(A6),D2
        SUB.W     portBounds+left(A5),D2
        ANDI.W    #$FFF0,D2                     ; 16 pixels are a word
        ADD.W     portBounds+left(A5),D2
        MOVE.W    D2,-daBufLeft(A6)
        TST.B     -daFastFlag(A6)
        BNE.W     SKIPSETUP_DrawArc             ; the fast procedure has no mask
        MOVE.W    -daMinRect+right(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long word
        MOVE.W    D0,-daBufSize(A6)
DrawArc.CLRMASK:
        CLR.L     -(SP)                         ; the mask is on the stack, all zeros
        DBF       D0,DrawArc.CLRMASK
        MOVE.L    SP,-daMaskBuf(A6)
        ; Prepare each region that is not a rectangle. A rectangle gets a state that is correct for
        ; all rows.
        CLR.W     D5                            ; no such region
        MOVE.W    #-32767,-daStateA+thisV(A6)
        MOVE.W    #32767,-daStateA+nextV(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     DrawArc.ARECT                 ; clipRgn is a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -daStateA(A6),A1
        BSR.S     INITONE_DrawArc
DrawArc.ARECT:
        MOVE.W    #-32767,-daStateB+thisV(A6)
        MOVE.W    #32767,-daStateB+nextV(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     BRECT_DrawArc                 ; visRgn is a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -daStateB(A6),A1
        PEA       BRECT_DrawArc(PC)             ; return address for INITONE_DrawArc

;---------------------------------------------------------------------------------------------------
; INITONE_DrawArc
;
; Prepares the playback of one region that is not a rectangle. A local routine of DrawArc. For
; clipRgn, DrawArc calls it. For visRgn, DrawArc pushes the address BRECT_DrawArc and falls into it.
; Thus the code from BRECT_DrawArc on is the last part of DrawArc: the remaining set-up, and the
; loop for all rows.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of DrawArc
; Out:   SP    lower: the scan line buffer of the region stays on the stack
; Uses:  D0-D2, A0
; Name:  Apple, DrawArc.a:501 of 1984 (INITONE)
; Apple: QuickDraw 1984: DrawArc.a:501-759
;---------------------------------------------------------------------------------------------------
INITONE_DrawArc:
        MOVE.W    -daMinRect+left(A6),D0
        MOVE.W    -daMinRect+right(A6),D1
        MOVE.W    -daBufLeft(A6),D2             ; the code after SKIPSETUP_DrawArc uses D2
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to DrawArc
BRECT_DrawArc:
        ; If the 2 regions are rectangles, the mask is the same for all rows: ones from the left to
        ; the right of daMinRect.
        MOVE.W    D5,-daRectFlag(A6)
        BNE.S     SKIPSETUP_DrawArc
        MOVEA.L   -daMaskBuf(A6),A0
        MOVE.W    -daMinRect+left(A6),D3
        SUB.W     -daBufLeft(A6),D3
        MOVE.W    -daMinRect+right(A6),D4
        SUB.W     -daBufLeft(A6),D4
        JSR       XorSlab(PC)
SKIPSETUP_DrawArc:
        ; Calculate the address of the first row to draw.
        MOVE.W    -daMinRect+top(A6),D1
        SUB.W     portBounds+top(A5),D1
        MULU.W    portBits+rowBytes(A5),D1
        ADD.L     portBits+baseAddr(A5),D1
        SUB.W     portBounds+left(A5),D2        ; D2 = daBufLeft
        LSR.W     #3,D2                         ; pixels to bytes
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-daDstLeft(A6)
        ; From here on, all horizontal coordinates count from the start of the mask. Only the
        ; integer words of the Fixed numbers change.
        MOVE.W    -daBufLeft(A6),D1
        SUB.W     D1,-daMinRect+left(A6)
        SUB.W     D1,-daMinRect+right(A6)
        SUB.W     D1,-daOuter+LEFTMOSTEDGE(A6)
        SUB.W     D1,-daOuter+RIGHTMOSTEDGE(A6)
        SUB.W     D1,-daInner+LEFTMOSTEDGE(A6)
        SUB.W     D1,-daInner+RIGHTMOSTEDGE(A6)
        SUB.W     D1,-daLine1(A6)
        SUB.W     D1,-daLine2(A6)
        ; Get the loop for the mode.
        MOVE.W    daMode(A6),D2
        TST.B     -daFastFlag(A6)
        BEQ.S     INITONE_DrawArc.slow
        JSR       FastSlabMode(PC)              ; black, invert or white
        MOVE.L    A4,-daModeCase(A6)
        ; The fast loops ignore the pattern, but ONESLAB reads it. An odd index gives an address
        ; error there.
        CLR.W     -daPatIndex(A6)
        BRA.W     INITONE_DrawArc.GOFORIT
INITONE_DrawArc.slow:
        JSR       SlabMode(PC)                  ; copy, or, xor or bic, with mask and pattern
        MOVE.L    A4,-daModeCase(A6)
        ; Make 16 rows of 32 pixels from the pattern. D7 inverts it, if the mode has bit 2 (modes 12
        ; to 15).
        MOVEQ     #0,D7
        MOVE.W    daMode(A6),D2
        BCLR      #2,D2
        BEQ.S     INITONE_DrawArc.NOTINV
        NOT.L     D7
INITONE_DrawArc.NOTINV:
        MOVE.W    portBounds+left(A5),D2
        MOVEA.L   daPat(A6),A0
        LEA       -daExPat(A6),A1
        MOVEA.L   -daSaveA5(A6),A5              ; PatExpand uses the globals
        JSR       PatExpand(PC)
        MOVEA.L   -daPort(A6),A5
        MOVEQ     #$F,D0
        AND.W     -daMinRect+top(A6),D0         ; row of the pattern = vertical coordinate modulo 16
        LSL.W     #2,D0                         ; 4 bytes for each row
        MOVE.W    D0,-daPatIndex(A6)
        ; The loop for the rows. It starts at the top of the oval, also if the first rows are above
        ; daMinRect. BumpOval calculates each edge from the edge of the row before it.
INITONE_DrawArc.GOFORIT:
        MOVE.W    -daOuter+OVALTOP(A6),D7       ; D7 = row
NEXTROW_DrawArc:
        CMP.W     -daSkipTop(A6),D7
        BLT.S     INITONE_DrawArc.YESBUMP       ; in the top corners
        CMP.W     -daSkipBot(A6),D7
        BLT.S     INITONE_DrawArc.nobump        ; straight sides: no change
INITONE_DrawArc.YESBUMP:
        MOVE.W    D7,-(SP)                      ; BumpOval changes D7
        MOVE.W    D7,D0
        LEA       -daOuter(A6),A3
        JSR       BumpOval(PC)
        MOVE.W    (SP),D0
        LEA       -daInner(A6),A3
        JSR       BumpOval(PC)                  ; no effect on a row without a hole
        MOVE.W    (SP)+,D7
        ; At the center, the arc goes from the top part into the bottom part. Change the sign of the
        ; flags: if line1 was a limit, it is not a limit from here on, and the opposite. The same is
        ; true for line2. A flag of 0 does not change: that line is horizontal and is not a limit.
INITONE_DrawArc.nobump:
        CMP.W     -daMidV(A6),D7
        BNE.S     INITONE_DrawArc.NOTMID        ; not the center
        TST.B     -daArcFlag(A6)
        BEQ.S     INITONE_DrawArc.NOTMID        ; no arc
        NEG.W     -daFlag1(A6)
        NEG.W     -daFlag2(A6)
        CLR.B     -daSkipFlag(A6)               ; do not ignore the bottom part
        MOVE.W    daArcAngle(A6),D0
        CMPI.W    #180,D0
        BGT.S     INITONE_DrawArc.OBTUSE1       ; more than 180: the arc is in the two parts
        BLT.S     INITONE_DrawArc.ACUTE1
        CMPI.W    #270,daStart(A6)
        BNE.S     INITONE_DrawArc.OBTUSE1
        BRA.W     DONE_DrawArc                  ; 180 degrees from 270: only the top part
INITONE_DrawArc.ACUTE1:
        MOVE.W    -daFlag1(A6),D0               ; less than 180 degrees
        OR.W      -daFlag2(A6),D0
        BPL.W     DONE_DrawArc                  ; not in the bottom part: the arc is complete
        ; A clockwise arc goes to the right in the top part and to the left in the bottom part. Thus
        ; line1 is the left limit above the center and the right limit below it. Interchange line1
        ; and line2, and then line1 is always the left limit.
INITONE_DrawArc.OBTUSE1:
        MOVE.W    -daFlag1(A6),D0
        MOVE.W    -daFlag2(A6),-daFlag1(A6)
        MOVE.W    D0,-daFlag2(A6)
        MOVE.L    -daLine1(A6),D0
        MOVE.L    -daLine2(A6),-daLine1(A6)
        MOVE.L    D0,-daLine2(A6)
        MOVE.L    -daSlope1(A6),D0
        MOVE.L    -daSlope2(A6),-daSlope1(A6)
        MOVE.L    D0,-daSlope2(A6)
INITONE_DrawArc.NOTMID:
        CMP.W     -daMinRect+top(A6),D7
        BLT.W     NODRAW_DrawArc                ; above the rectangle: calculate, but do not draw
        TST.B     -daSkipFlag(A6)
        BNE.W     NEXTPAT_DrawArc               ; the arc is not in this part
        TST.B     -daFastFlag(A6)
        BNE.S     INITONE_DrawArc.nomask
        BSR.W     SEEKMASK_DrawArc              ; get the mask for this row
INITONE_DrawArc.nomask:
        TST.B     -daArcFlag(A6)
        BNE.S     INITONE_DrawArc.DOARC         ; an arc
        CMP.W     -daInner+OVALTOP(A6),D7
        BLT.W     SOVAL_DrawArc                 ; above the hole: solid
        CMP.W     -daInner+OVALBOT(A6),D7
        BGE.W     SOVAL_DrawArc                 ; below the hole: solid
        BRA.W     HOVAL_DrawArc
        ; An arc. The left limit on this row is the left edge of the oval, or line1 if it is more to
        ; the right. The right limit is the right edge, or line2 if it is more to the left.
INITONE_DrawArc.DOARC:
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        TST.W     -daFlag1(A6)
        BPL.S     INITONE_DrawArc.left          ; line1 is not in this part
        CMP.W     -daLine1(A6),D1
        BGE.S     INITONE_DrawArc.left
        MOVE.W    -daLine1(A6),D1               ; the maximum
INITONE_DrawArc.left:
        MOVE.W    D1,-daOuterLeft(A6)
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        TST.W     -daFlag2(A6)
        BPL.S     INITONE_DrawArc.right         ; line2 is not in this part
        CMP.W     -daLine2(A6),D2
        BLE.S     INITONE_DrawArc.right
        MOVE.W    -daLine2(A6),D2               ; the minimum
INITONE_DrawArc.right:
        MOVE.W    D2,-daOuterRight(A6)
        CMP.W     -daInner+OVALTOP(A6),D7
        BLT.W     SARC_DrawArc                  ; no hole on this row
        CMP.W     -daInner+OVALBOT(A6),D7
        BGE.W     SARC_DrawArc
        ; With a hole: the left part of the ring ends at the hole or at line2. The right part starts
        ; at the hole or at line1.
        MOVE.W    -daInner+LEFTMOSTEDGE(A6),D0
        TST.W     -daFlag2(A6)
        BPL.S     INITONE_DrawArc.inleft
        CMP.W     -daLine2(A6),D0
        BLE.S     INITONE_DrawArc.inleft
        MOVE.W    -daLine2(A6),D0
INITONE_DrawArc.inleft:
        MOVE.W    D0,-daInnerLeft(A6)
        MOVE.W    -daInner+RIGHTMOSTEDGE(A6),D0
        TST.W     -daFlag1(A6)
        BPL.S     INITONE_DrawArc.inright
        CMP.W     -daLine1(A6),D0
        BGE.S     INITONE_DrawArc.inright
        MOVE.W    -daLine1(A6),D0
INITONE_DrawArc.inright:
        MOVE.W    D0,-daInnerRight(A6)
        CMP.W     D2,D1
        BGE.S     INITONE_DrawArc.gap           ; the left limit is not to the left of the right limit
        MOVE.W    -daInnerLeft(A6),D2
        BSR.S     ONESLAB                       ; left part of the ring
        MOVE.W    -daInnerRight(A6),D1
        MOVE.W    -daOuterRight(A6),D2
        BRA.W     DOSLAB_DrawArc                ; right part of the ring
        ; The left limit is not to the left of the right limit. If the arc is larger than 180
        ; degrees and has line1 and line2 in this part, the space between them is not in the arc.
        ; The 2 sides of that space are in it. In all other conditions the row is empty.
INITONE_DrawArc.gap:
        MOVE.W    -daFlag1(A6),D0
        AND.W     -daFlag2(A6),D0
        BPL.W     NEXTPAT_DrawArc               ; one of them is not in this part
        CMPI.W    #180,daArcAngle(A6)
        BLE.W     NEXTPAT_DrawArc               ; a small arc: empty
        ; The space can be fully in the left or in the right part of the ring. Then it cuts this
        ; part into 2 pieces, and the row has 3 pieces.
        CMP.W     -daInnerLeft(A6),D2
        BNE.S     INITONE_DrawArc.notleft       ; line2 is not in the left part
        MOVE.W    -daInner+LEFTMOSTEDGE(A6),D2  ; from line1 to the hole
        BRA.S     INITONE_DrawArc.third
INITONE_DrawArc.notleft:
        MOVE.W    -daOuterLeft(A6),D0
        CMP.W     -daInnerRight(A6),D0
        BNE.S     INITONE_DrawArc.NOT3          ; line1 is not in the right part: 2 pieces
        MOVE.W    -daInner+RIGHTMOSTEDGE(A6),D1 ; from the hole to line2
        MOVE.W    -daOuterRight(A6),D2
INITONE_DrawArc.third:
        BSR.S     ONESLAB
INITONE_DrawArc.NOT3:
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1  ; the left and right sides
        MOVE.W    -daInnerLeft(A6),D2
        BSR.S     ONESLAB
        MOVE.W    -daInnerRight(A6),D1
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        BRA.S     DOSLAB_DrawArc

;---------------------------------------------------------------------------------------------------
; ONESLAB
;
; Draws one horizontal piece of the shape. A local routine of DrawArc. It loads the registers for
; DrawSlab, which returns to the caller. DrawSlab does not draw if the left end is not less than the
; right end.
;
; In:    D1.W  left end, counted from daBufLeft
;        D2.W  right end
;        A6.L  frame of DrawArc
; Out:   none
; Uses:  D0-D3, D6, A0-A4
; Name:  Apple, DrawArc.a:766 of 1984
; Apple: QuickDraw 1984: DrawArc.a:766-795
;---------------------------------------------------------------------------------------------------
ONESLAB:
        MOVEQ     #$3F,D6                       ; the index wraps after 16 rows of 4 bytes
        AND.W     -daPatIndex(A6),D6
        MOVE.L    -daExPat(A6,D6.W),D6          ; D6 = pattern of this row
        LEA       MASKTAB(PC),A0
        MOVEA.L   -daDstLeft(A6),A1
        MOVEA.L   -daMaskBuf(A6),A2
        LEA       -daMinRect(A6),A3             ; the left and right limits
        MOVEA.L   -daModeCase(A6),A4
        JMP       DrawSlab(PC)
SARC_DrawArc:
        ; DrawArc comes here for a row of an arc without a hole. D1 = daOuterLeft, D2 =
        ; daOuterRight.
        CMP.W     D2,D1
        BLT.S     DOSLAB_DrawArc                ; one piece
        ; The left limit is not to the left of the right limit, as at .gap above: draw the 2 sides,
        ; or no pixel.
        MOVE.W    -daFlag1(A6),D0
        AND.W     -daFlag2(A6),D0
        BPL.S     NEXTPAT_DrawArc               ; one of them is not in this part
        CMPI.W    #180,daArcAngle(A6)
        BLE.S     NEXTPAT_DrawArc               ; a small arc: empty
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1  ; from the left edge to line2
        BSR.S     ONESLAB
        MOVE.W    -daOuterLeft(A6),D1           ; from line1 to the right edge
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        BRA.S     DOSLAB_DrawArc

;---------------------------------------------------------------------------------------------------
; HOVAL_DrawArc
;
; Draws one row of the outline of an oval: the left and the right part of the ring. It is a part of
; the row loop of DrawArc, not a subroutine. The end of the loop and the exit of DrawArc are after
; it.
;
; In:    D7.W  the row
;        A5.L  the port
;        A6.L  frame of DrawArc
; Out:   none
; Uses:  A0. The other registers get their values from the entry of DrawArc back.
; Name:  Apple, DrawArc.a:802 of 1984 (HOVAL)
; Apple: QuickDraw 1984: DrawArc.a:802-843
;---------------------------------------------------------------------------------------------------
HOVAL_DrawArc:
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        MOVE.W    -daInner+LEFTMOSTEDGE(A6),D2
        BSR.S     ONESLAB
        MOVE.W    -daInner+RIGHTMOSTEDGE(A6),D1
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        BSR.S     ONESLAB
        BRA.S     NEXTPAT_DrawArc
SOVAL_DrawArc:
        ; A row of an oval without a hole.
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
DOSLAB_DrawArc:
        BSR.S     ONESLAB                       ; the last piece of this row
NEXTPAT_DrawArc:
        ; Go to the next row of the pattern and of the bitmap.
        ADDQ.W    #4,-daPatIndex(A6)
        MOVE.W    portBits+rowBytes(A5),D0
        EXT.L     D0
        ADD.L     D0,-daDstLeft(A6)
NODRAW_DrawArc:
        ; Rows above daMinRect come here directly. line1 and line2 must move on each row.
        MOVE.L    -daSlope1(A6),D0
        ADD.L     D0,-daLine1(A6)
        MOVE.L    -daSlope2(A6),D0
        ADD.L     D0,-daLine2(A6)
        ADDQ.W    #1,D7
        CMP.W     -daMinRect+bottom(A6),D7
        BLT.W     NEXTROW_DrawArc               ; more rows
DONE_DrawArc:
        MOVEA.L   -daSaveA5(A6),A5              ; the A5 of the application. ShowCursor of this ROM does not use it
        JSR       ShowCursor(PC)                ; show the cursor again after ShieldCursor
GOHOME_DrawArc:
        ; DrawArc comes directly here when no pixel can change. Then it did not call ShieldCursor.
        MOVEA.L   -daSaveStk(A6),SP             ; release the mask and the region buffers
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #daParams,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_DrawArc
;
; Makes the mask for the current row: the intersection of clipRgn and visRgn, as far as they are not
; rectangles. A local routine of DrawArc. The same routine of RgnBlt is faster. For 2 regions, this
; one makes the mask again on each row, also if no region changed.
;
; In:    D7.W  the row
;        A6.L  frame of DrawArc, with daRectFlag and the state records
; Out:   daMaskBuf  address of the mask, which holds the bits for the row
; Uses:  D0, D1, A0-A2
; Name:  Apple, DrawArc.a:852 of 1984 (SEEKMASK)
; Apple: QuickDraw 1984: DrawArc.a:852-893
;---------------------------------------------------------------------------------------------------
SEEKMASK_DrawArc:
        MOVE.W    D7,D0                         ; D0 = row for SeekRgn
        MOVE.W    -daRectFlag(A6),D1            ; an even number, thus directly the index
        MOVE.W    SEEKMASK_DrawArc.RECTJMP(PC,D1.W),D1
SeekMaskJump_DrawArc:
        JMP       SEEKMASK_DrawArc.RECTJMP(PC,D1.W)
SEEKMASK_DrawArc.RECTJMP:
        DC.W      IGNORE_DrawArc-SEEKMASK_DrawArc.RECTJMP ; 0  2 rectangles: the mask is the same for all rows
        DC.W      A_DrawArc-SEEKMASK_DrawArc.RECTJMP ; 2  only clipRgn
        DC.W      B_DrawArc-SEEKMASK_DrawArc.RECTJMP ; 4  only visRgn
        DC.W      AB_DrawArc-SEEKMASK_DrawArc.RECTJMP ; 6  the 2 regions
A_DrawArc:
        LEA       -daStateA(A6),A1
SEEKMASK_DrawArc.JSRSEEK:
        JSR       SeekRgn(PC)                   ; one region: its buffer is the mask
        MOVE.L    scanBuf(A1),-daMaskBuf(A6)
IGNORE_DrawArc:
        RTS                                     ; the mask is complete
B_DrawArc:
        LEA       -daStateB(A6),A1
        BRA.S     SEEKMASK_DrawArc.JSRSEEK
AB_DrawArc:
        LEA       -daStateA(A6),A1
        JSR       SeekRgn(PC)
        LEA       -daStateB(A6),A1
        JSR       SeekRgn(PC)
        ; 2 regions: mask = clipRgn AND visRgn.
        MOVEA.L   -daStateA+scanBuf(A6),A0
        MOVEA.L   -daStateB+scanBuf(A6),A1
        MOVEA.L   -daMaskBuf(A6),A2
        MOVE.W    -daBufSize(A6),D1
SEEKMASK_DrawArc.ABLOOP:
        MOVE.L    (A0)+,D0                      ; AND of 2 buffers
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_DrawArc.ABLOOP
        RTS
