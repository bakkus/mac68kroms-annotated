; DrawLine.s
; Draws a line with the size, mode and pattern of the pen
;
; The start of StdLine.s also tells about this file.
;
; FAULTS. DrawLine has a fault.

;---------------------------------------------------------------------------------------------------
; DrawLine
;
; Draws a line with the size, mode and pattern of the pen, in the clip region and the visible region
; of the port. It does not move the pen, and it changes no register but A0.
;
; There are 3 procedures. A horizontal or vertical line of 1 pixel in black or white, with one clip
; rectangle, goes to FASTLINE. Other horizontal and vertical lines are rectangles for RgnBlt. A
; slanted line becomes one horizontal slab for each row: the routine adds the slope to the 2 edges
; of the slab and calls DrawSlab for each row.
;
; In:    8(SP).L  one end of the line, in local coordinates
;        4(SP).L  the other end
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Classic/DrawLine.m.a:42-560
;---------------------------------------------------------------------------------------------------
DrawLine:
        LINK.W    A6,#-dlFrameSize
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-dlSaveSP(A6)              ; the masks go below, with different sizes
        MOVE.L    A5,-dlSaveA5(A6)
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),-dlWideOpen(A6)
        MOVEA.L   (A0),A3                       ; A3 = the port
        TST.W     pnVis(A3)
        BLT.W     GOHOME_DrawLine               ; HidePen is active
        MOVE.L    A3,-dlPort(A6)
        ; Draw only with the pattern modes, 8 to 15.
        MOVEQ     #-8,D0
        AND.W     pnMode(A3),D0
        CMPI.W    #patCopy,D0
        BNE.W     GOHOME_DrawLine
        ; ColorMap changes the mode and the pattern on the stack, if the port draws only one of the
        ; colors.
        MOVE.W    pnMode(A3),-(SP)
        PEA       pnPat(A3)
        TST.W     colrBit(A3)
        BMI.S     DrawLine.NOCOLOR              ; no color separation
        JSR       ColorMap(PC)
DrawLine.NOCOLOR:
        MOVE.L    (SP)+,-dlPat(A6)
        MOVE.W    (SP)+,-dlMode(A6)
        MOVEA.L   A3,A5                         ; A5 = the port, until DrawLine calls a routine that uses the globals
        MOVEA.L   clipRgn(A5),A2                ; A2 = the clip region
        MOVEA.L   (A2),A2
        MOVEA.L   visRgn(A5),A3                 ; A3 = the visible region
        MOVEA.L   (A3),A3
        ; Calculate the rectangle around the line: sort the ends in each direction, then add the pen
        ; size to the bottom and the right side.
        MOVEM.W   dlEnds(A6),D1-D4
        CMP.W     D3,D1
        BLE.S     DrawLine.VOK2
        EXG       D1,D3
DrawLine.VOK2:
        CMP.W     D4,D2                         ; the vertical coordinates are in order
        BLE.S     DrawLine.HOK2
        EXG       D2,D4
DrawLine.HOK2:
        ADD.W     pnSize+h(A5),D4               ; the horizontal limits are in order
        ADD.W     pnSize+v(A5),D3
        MOVEM.W   D1-D4,-dlLineRect(A6)
        ; The line can show only where this rectangle, the bitmap and the boxes of the 2 regions
        ; intersect.
        PEA       -dlLineRect(A6)
        PEA       portBounds(A5)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)
        PEA       -dlMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     GOHOME_DrawLine               ; no part shows
        ; Hide the cursor if it touches the area. The code puts back the A5 of the application for
        ; the call, but ShieldCursor of this ROM does not use it.
        PEA       -dlMinRect(A6)
        MOVE.L    portBounds(A5),-(SP)
        MOVEA.L   -dlSaveA5(A6),A5
        JSR       ShieldCursor(PC)
        MOVEA.L   -dlPort(A6),A5
        ; Is this the fast condition? one clip rectangle and a pattern that is fully black or white.
        CLR.B     -dlFast(A6)
        CMPI.W    #rgnData,(A2)                 ; size 10: the clip region is a rectangle
        BNE.S     DrawLine.FLAGOK
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawLine.CKPAT
        MOVE.L    visRgn(A5),-(SP)
        PEA       -dlMinRect(A6)
        JSR       TrimRect(PC)                  ; is the visible region a rectangle in this area?
        BLT.W     DONE_DrawLine                 ; LT: no part shows
        BGT.S     DrawLine.FLAGOK               ; GT: not a rectangle
DrawLine.CKPAT:
        MOVEA.L   -dlPat(A6),A0
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0
        BNE.S     DrawLine.FLAGOK               ; the first 4 bytes are not equal to the last 4
        NOT.L     D0
        BEQ.S     DrawLine.YESFLAG              ; black
        NOT.L     D0
        BNE.S     DrawLine.FLAGOK               ; not white
        EORI.W    #notPatCopy-patCopy,-dlMode(A6) ; white is the same as black in the inverted mode
DrawLine.YESFLAG:
        ST        -dlFast(A6)
        MOVEQ     #7,D0
        AND.W     -dlMode(A6),D0
        MOVE.B    DrawLine.MODEMAP(PC,D0.W),D0
        BMI.W     DONE_DrawLine                 ; this mode changes no pixel
        MOVE.W    D0,-dlMode(A6)
        BRA.S     DrawLine.FLAGOK
DrawLine.6:
DrawLine.MODEMAP:
        DC.B      0                             ; patCopy: black
        DC.B      0                             ; patOr: black
        DC.B      1                             ; patXor: invert
        DC.B      2                             ; patBic: white
        DC.B      2                             ; notPatCopy: white
        DC.B      $FF,$FF,$FF                   ; notPatOr, notPatXor, notPatBic: no change
        ; Select the procedure: horizontal or vertical, or slanted.
DrawLine.FLAGOK:
        MOVEM.W   dlEnds(A6),D1-D4              ; the 2 ends of the line
        CMP.W     D2,D4
        BEQ.S     DrawLine.HVLINE               ; vertical, or only one point
        CMP.W     D1,D3
        BGT.S     DrawLine.slanted              ; slanted, in the correct sequence
        BLT.S     DrawLine.VSWAP                ; slanted, the second end is above the first
DrawLine.HVLINE:
        TST.B     -dlFast(A6)                   ; horizontal or vertical
        BEQ.S     DrawLine.NOTFAST
        CMPI.L    #$10001,pnSize(A5)            ; 1 by 1?
        BEQ.W     FASTLINE
        ; The line is a rectangle. Give RgnBlt the mode and pattern of the port, because it calls
        ; ColorMap again.
DrawLine.NOTFAST:
        PEA       portBits(A5)                  ; source bitmap = destination bitmap
        MOVE.L    (SP),-(SP)
        PEA       -dlMinRect(A6)                ; source rectangle = destination rectangle
        MOVE.L    (SP),-(SP)
        MOVE.W    pnMode(A5),-(SP)
        PEA       pnPat(A5)
        MOVE.L    clipRgn(A5),-(SP)
        MOVE.L    visRgn(A5),-(SP)
        MOVE.L    -dlWideOpen(A6),-(SP)
        MOVEA.L   -dlSaveA5(A6),A5
        JSR       RgnBlt(PC)
        BRA.W     DONE_DrawLine
        ; The line is slanted. D1, D2 = the top end, D3, D4 = the bottom end. The next 2 tests never
        ; stop the line, because RSect found an intersection with the same box before.
DrawLine.VSWAP:
        EXG       D1,D3
        EXG       D2,D4
DrawLine.slanted:
        MOVE.W    D3,D0
        ADD.W     pnSize+v(A5),D0
        CMP.W     rgnBBox+top(A2),D0
        BLE.W     DONE_DrawLine
        CMP.W     rgnBBox+bottom(A2),D1
        BGE.W     DONE_DrawLine
        ; Start the 2 edges. Left edge = the top end + 1/2. Right edge = left edge + the pen width.
        MOVE.W    D2,-dlLeftEdge(A6)
        MOVE.W    #-$8000,2-dlLeftEdge(A6)      ; the fraction 1/2
        MOVE.L    -dlLeftEdge(A6),-dlRightEdge(A6)
        MOVE.W    pnSize+h(A5),D0
        BLE.W     DONE_DrawLine                 ; no width: do not draw
        ADD.W     D0,-dlRightEdge(A6)
        MOVE.W    pnSize+v(A5),D6
        BLE.W     DONE_DrawLine                 ; no height: do not draw
        ; Slope = horizontal distance / vertical distance, a Fixed number. D7 = slope.
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        _FixRatio
        MOVE.L    (SP)+,D7
        MOVE.L    D7,-dlSlope(A6)
        ; D6 = pen height * slope, the horizontal distance between the edges at the top and at the
        ; bottom of the pen.
        CLR.L     -(SP)
        CLR.W     -(SP)                         ; the pen height as a Fixed number: the fraction is 0
        MOVE.W    D6,-(SP)
        MOVE.L    D7,-(SP)
        _FixMul
        MOVE.L    (SP)+,D6
        ; Add slope/2, to use the center of the row. Then move one edge by D6, because
        ; the bottom of the pen draws that edge. Thus a pen of 1 by 1 gives 1 pixel in each row of a
        ; steep line. In a flat line, it gives as many pixels in each row as the slope.
        MOVE.L    D7,D0
        ASR.L     #1,D0
        ADD.L     D0,-dlLeftEdge(A6)
        ADD.L     D0,-dlRightEdge(A6)
        TST.L     D7
        BMI.S     DrawLine.NEGSLOPE             ; the line goes to the left
        SUB.L     D6,-dlLeftEdge(A6)
        CMPI.L    #$10000,D7                    ; $10000 = 1.0
        BGE.S     DrawLine.LESSV1               ; flat: 1 pixel or more for each row
        ADD.L     D7,-dlLeftEdge(A6)
        BRA.S     DrawLine.SLOPEOK
DrawLine.LESSV1:
        SUBQ.W    #1,-dlRightEdge(A6)           ; subtract 1 pixel from the integer part
        BRA.S     DrawLine.SLOPEOK
DrawLine.NEGSLOPE:
        SUB.L     D6,-dlRightEdge(A6)           ; the line goes to the left
        CMPI.L    #-$10000,D7                   ; -1.0
        BLT.S     DrawLine.LESSV2
        ADD.L     D7,-dlRightEdge(A6)
        BRA.S     DrawLine.SLOPEOK
DrawLine.LESSV2:
        ADDQ.W    #1,-dlLeftEdge(A6)
        ; If rows at the top do not show, move the edges to the first row that shows. D5 = slope *
        ; number of hidden rows, a multiplication of 32 by 16 bits in 2 steps.
DrawLine.SLOPEOK:
        MOVEM.W   -dlMinRect(A6),D1-D4
        CMP.W     -dlLineRect(A6),D1
        BEQ.S     DrawLine.TOPOK                ; all rows at the top show
        MOVE.W    D1,D0
        SUB.W     -dlLineRect(A6),D0            ; D0 = number of hidden rows
        MOVE.L    D7,D5
        SWAP      D5
        MULS.W    D0,D5                         ; the integer part, signed
        SWAP      D5
        CLR.W     D5
        MOVE.L    D7,D6
        MULU.W    D0,D6                         ; the fraction
        ADD.L     D6,D5
        ADD.L     D5,-dlLeftEdge(A6)
        ADD.L     D5,-dlRightEdge(A6)
        ; The mask starts at a word boundary of the bitmap.
DrawLine.TOPOK:
        MOVE.W    left-dlMinRect(A6),D2
        SUB.W     portBounds+left(A5),D2
        ANDI.W    #$FFF0,D2
        ADD.W     portBounds+left(A5),D2
        MOVE.W    D2,-dlBufLeft(A6)
        TST.B     -dlFast(A6)
        BNE.W     SKIPSETUP_DrawLine            ; no mask is necessary
        ; Make the mask for one row on the stack, all bits 0.
        MOVE.W    right-dlMinRect(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long
        MOVE.W    D0,-dlBufSize(A6)
DrawLine.CLRMASK:
        CLR.L     -(SP)
        DBF       D0,DrawLine.CLRMASK
        MOVE.L    SP,-dlMaskBuf(A6)
        ; Prepare a state record for each region that is not a rectangle. For a rectangle, the
        ; record gives no row with a change.
        CLR.W     D5                            ; D5 = the flags of the 2 regions
        MOVE.W    #-$7FFF,thisV-dlClipState(A6)
        MOVE.W    #$7FFF,nextV-dlClipState(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     DrawLine.ARECT                ; a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -dlClipState(A6),A1
        BSR.S     INITONE_DrawLine              ; makes a mask for this region on the stack
DrawLine.ARECT:
        MOVE.W    #-$7FFF,thisV-dlVisState(A6)
        MOVE.W    #$7FFF,nextV-dlVisState(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     BRECT_DrawLine                ; a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -dlVisState(A6),A1
        PEA       BRECT_DrawLine(PC)            ; the return address for INITONE_DrawLine, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_DrawLine
;
; Prepares the state record of one region for DrawLine. InitRgn makes a mask on the stack and does
; not remove it. Thus this routine cannot have a frame, and it enters InitRgn with a jump.
;
; The second half of DrawLine comes after it. DrawLine calls the routine for the clip region. For
; the visible region it only pushes a return address and runs into the routine.
;
; In:    A0.L  the region
;        A1.L  the state record
;        A6    the frame of DrawLine
; Out:   SP    lower by the size of the mask
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/DrawLine.m.a:426-429
;---------------------------------------------------------------------------------------------------
INITONE_DrawLine:
        MOVE.W    left-dlMinRect(A6),D0
        MOVE.W    right-dlMinRect(A6),D1
        MOVE.W    -dlBufLeft(A6),D2
        JMP       InitRgn(PC)
BRECT_DrawLine:
        ; DrawLine continues. If the 2 regions are rectangles, the mask is the same for all rows:
        ; set its bits from the left to the right side of dlMinRect.
        MOVE.W    D5,-dlRgnFlags(A6)
        BNE.S     SKIPSETUP_DrawLine            ; SEEKMASK_DrawLine makes the mask for each row
        MOVEA.L   -dlMaskBuf(A6),A0
        MOVE.W    left-dlMinRect(A6),D3
        SUB.W     -dlBufLeft(A6),D3
        MOVE.W    right-dlMinRect(A6),D4
        SUB.W     -dlBufLeft(A6),D4
        JSR       XorSlab(PC)                   ; the mask was 0, thus XorSlab sets the bits
SKIPSETUP_DrawLine:
        ; Calculate the address of the first word in the bitmap. D2 = dlBufLeft.
        MOVE.W    top-dlMinRect(A6),D1
        SUB.W     portBounds+top(A5),D1
        MULU.W    portBits+rowBytes(A5),D1
        ADD.L     portBits+baseAddr(A5),D1
        SUB.W     portBounds+left(A5),D2
        LSR.W     #3,D2                         ; 8 pixels for each byte
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-dlDstLeft(A6)
        ; Make the horizontal coordinates relative to the start of the mask.
        MOVE.W    -dlBufLeft(A6),D1
        SUB.W     D1,-dlLeftEdge(A6)
        SUB.W     D1,-dlRightEdge(A6)
        SUB.W     D1,left-dlMinRect(A6)
        SUB.W     D1,right-dlMinRect(A6)
        TST.B     -dlFast(A6)
        BEQ.S     INITONE_DrawLine.GOSLOW       ; with masks and a pattern
        ; The fast loop, without a mask or a pattern. DrawSlab clips each slab to the rectangle at
        ; A3.
        MOVE.W    -dlMode(A6),D2
        JSR       FastSlabMode(PC)              ; A4 = the code for this mode
        LEA       MASKTAB(PC),A0
        LEA       -dlMinRect(A6),A3
        MOVE.L    -dlSlope(A6),D7
        MOVE.W    portBits+rowBytes(A5),D6
        MOVEA.L   -dlDstLeft(A6),A5
        MOVE.W    bottom-dlMinRect(A6),D5
        SUB.W     top-dlMinRect(A6),D5
        SUBQ.W    #1,D5                         ; D5 = number of rows, minus 1 for DBF
INITONE_DrawLine.NXTFAST:
        MOVE.W    -dlLeftEdge(A6),D1            ; only the integer part
        MOVE.W    -dlRightEdge(A6),D2
        MOVEA.L   A5,A1
        JSR       DrawSlab(PC)
        ADDA.W    D6,A5                         ; the next row
        ADD.L     D7,-dlLeftEdge(A6)
        ADD.L     D7,-dlRightEdge(A6)
        DBF       D5,INITONE_DrawLine.NXTFAST
        BRA.W     DONE_DrawLine
        ; The general loop. First expand the pattern to 16 longs, one for each row. PatExpand
        ; inverts it if bit 2 of the mode is 1.
INITONE_DrawLine.GOSLOW:
        MOVE.W    -dlMode(A6),D2
        JSR       SlabMode(PC)                  ; A4 = the code for this mode
        MOVEQ     #0,D7
        MOVE.W    -dlMode(A6),D2
        BCLR      #2,D2
        BEQ.S     INITONE_DrawLine.NOTINV
        NOT.L     D7                            ; D7 = -1: invert
INITONE_DrawLine.NOTINV:
        MOVE.W    portBounds+left(A5),D2
        MOVEA.L   -dlPat(A6),A0
        LEA       -dlPatBuf(A6),A1              ; the 16 longs directly below A6
        MOVEA.L   -dlSaveA5(A6),A5
        JSR       PatExpand(PC)
        MOVEA.L   -dlPort(A6),A5
        ; D7 = the offset of the row in the pattern. It comes from the local coordinate, thus the
        ; pattern does not depend on the start of the line.
        MOVEQ     #$F,D7
        AND.W     top-dlMinRect(A6),D7
        LSL.W     #2,D7
        LEA       -dlMinRect(A6),A3
        MOVE.W    portBits+rowBytes(A5),D5
        MOVEA.L   -dlDstLeft(A6),A5
        MOVE.L    -dlSlope(A6),D4
        MOVE.W    top-dlMinRect(A6),-dlVert(A6)
INITONE_DrawLine.NXTMASK:
        BSR.S     SEEKMASK_DrawLine             ; makes the mask for this row
        MOVE.L    -dlPatBuf(A6,D7.W),D6         ; D6 = the pattern for this row
        MOVE.W    -dlLeftEdge(A6),D1
        MOVE.W    -dlRightEdge(A6),D2
        LEA       MASKTAB(PC),A0
        MOVEA.L   A5,A1
        MOVEA.L   -dlMaskBuf(A6),A2
        JSR       DrawSlab(PC)
        ADDQ.W    #4,D7
        ANDI.W    #$3F,D7                       ; after 16 rows, the pattern starts again
        ADDA.W    D5,A5                         ; the next row
        ADD.L     D4,-dlLeftEdge(A6)
        ADD.L     D4,-dlRightEdge(A6)
        ADDQ.W    #1,-dlVert(A6)
        MOVE.W    -dlVert(A6),D0
        CMP.W     bottom-dlMinRect(A6),D0
        BLT.S     INITONE_DrawLine.NXTMASK
DONE_DrawLine:
        MOVEA.L   -dlSaveA5(A6),A5              ; balances ShieldCursor
        JSR       ShowCursor(PC)
GOHOME_DrawLine:
        MOVEA.L   -dlSaveSP(A6),SP              ; removes the masks
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the 2 points
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_DrawLine
;
; Makes the mask for the row dlVert: the pixels that are in the clip region and in the visible
; region. The table selects one of 4 cases, thus a region that is a rectangle uses no time.
;
; In:    A6    the frame of DrawLine
; Out:   dlMaskBuf(A6)  address of the mask
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/DrawLine.m.a:569-615
;---------------------------------------------------------------------------------------------------
SEEKMASK_DrawLine:
        MOVE.W    -dlVert(A6),D0                ; D0 = the row, for SeekRgn
        MOVE.W    -dlRgnFlags(A6),D1
        MOVE.W    SEEKMASK_DrawLine.RECTJMP(PC,D1.W),D1
SeekMaskJump:
        JMP       SEEKMASK_DrawLine.RECTJMP(PC,D1.W)
SEEKMASK_DrawLine.1:
SEEKMASK_DrawLine.RECTJMP:
        DC.W      IGNORE_DrawLine-SEEKMASK_DrawLine.RECTJMP ; the 2 regions are rectangles
        DC.W      A_DrawLine-SEEKMASK_DrawLine.RECTJMP ; a mask only for the clip region
        DC.W      B_DrawLine-SEEKMASK_DrawLine.RECTJMP ; a mask only for the visible region
        DC.W      AB_DrawLine-SEEKMASK_DrawLine.RECTJMP ; masks for the 2 regions
A_DrawLine:
        LEA       -dlClipState(A6),A1
        ; Only one region: use its mask directly, and do not copy it.
SEEKMASK_DrawLine.JSRSEEK:
        JSR       SeekRgn(PC)
        MOVE.L    scanBuf(A1),-dlMaskBuf(A6)
IGNORE_DrawLine:
        RTS                                     ; the mask from BRECT_DrawLine is correct for all rows
B_DrawLine:
        LEA       -dlVisState(A6),A1
        BRA.S     SEEKMASK_DrawLine.JSRSEEK
AB_DrawLine:
        ; The 2 regions: the mask is the AND of the 2 masks.
        LEA       -dlClipState(A6),A1
        JSR       SeekRgn(PC)
        LEA       -dlVisState(A6),A1
        JSR       SeekRgn(PC)
        MOVEA.L   scanBuf-dlClipState(A6),A0
        MOVEA.L   scanBuf-dlVisState(A6),A1
        MOVEA.L   -dlMaskBuf(A6),A2
        MOVE.W    -dlBufSize(A6),D1
SEEKMASK_DrawLine.ABLOOP:
        MOVE.L    (A0)+,D0                      ; the next long of the mask
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_DrawLine.ABLOOP
        RTS
FASTLINE:
        ; The end of DrawLine: a horizontal or vertical line of 1 pixel, black, inverted or white,
        ; in one rectangle. First the horizontal line.
        CMP.W     D1,D3                         ; horizontal or vertical?
        BNE.W     SEEKMASK_DrawLine.VLINE
        BSR.W     HVSETUP                       ; A4 = the first word, D0 = 2 * the bit in it, D1 = its word number
        MOVE.W    maskTabLeft(A0,D0.W),D6       ; D6 = the mask for the first word
        MOVE.W    right-dlMinRect(A6),D2
        SUB.W     portBounds+left(A5),D2
        MOVE.W    D2,D0
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        MOVE.W    0(A0,D0.W),D3                 ; D3 = the mask for the last word
        LSR.W     #4,D2                         ; D2 = number of the last word, or of the next word if D3 = 0
        CMPI.W    #1,-dlMode(A6)
        BLT.S     SEEKMASK_DrawLine.HSET        ; black
        BEQ.S     SEEKMASK_DrawLine.HTOGL       ; invert
        ; White: clear the bits. First the part of the first word, then the full words, then the
        ;        part of the last word. If there is an odd number of full words, one word goes
        ;        first. The loop clears 2 longs in each turn. It can start in its middle.
        NOT.W     D6
        NOT.W     D3
        SUB.W     D1,D2                         ; D2 = number of words after the first
        BEQ.S     SEEKMASK_DrawLine.ENDCLR      ; only one word
        AND.W     D6,(A4)+
        MOVEQ     #0,D6                         ; D6 = 0: the first mask has no more effect
        SUBQ.W    #1,D2
        BEQ.S     SEEKMASK_DrawLine.ENDCLR      ; no full words
        LSR.W     #1,D2                         ; D2 = number of longs, carry = one more word
        BCC.S     SEEKMASK_DrawLine.CLRONE      ; even: 1 long or more
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     SEEKMASK_DrawLine.CLRMORE
SEEKMASK_DrawLine.CLRTWO:
        MOVE.L    D6,(A4)+
SEEKMASK_DrawLine.CLRONE:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
SEEKMASK_DrawLine.CLRMORE:
        BGT.S     SEEKMASK_DrawLine.CLRTWO      ; 2 longs or more stay
        BEQ.S     SEEKMASK_DrawLine.CLRONE      ; 1 long stays
        ; The last word. If the line is only in one word, D6 still has the first mask.
SEEKMASK_DrawLine.ENDCLR:
        OR.W      D3,D6
        AND.W     D6,(A4)
        BRA.W     DONE_DrawLine
        ; Invert: the same procedure with EOR. D6 = -1 after the first word.
SEEKMASK_DrawLine.HTOGL:
        SUB.W     D1,D2
        BEQ.S     SEEKMASK_DrawLine.ENDTOGL     ; only one word
        EOR.W     D6,(A4)+
        MOVEQ     #-1,D6
        SUBQ.W    #1,D2
        BEQ.S     SEEKMASK_DrawLine.ENDTOGL     ; no full words
        LSR.W     #1,D2
        BCC.S     SEEKMASK_DrawLine.TOGLONE
        EOR.W     D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     SEEKMASK_DrawLine.TOGLMORE
SEEKMASK_DrawLine.TOGLTWO:
        NOT.L     (A4)+
SEEKMASK_DrawLine.TOGLONE:
        NOT.L     (A4)+
        SUBQ.W    #2,D2
SEEKMASK_DrawLine.TOGLMORE:
        BGT.S     SEEKMASK_DrawLine.TOGLTWO
        BEQ.S     SEEKMASK_DrawLine.TOGLONE
SEEKMASK_DrawLine.ENDTOGL:
        AND.W     D3,D6
        EOR.W     D6,(A4)
        BRA.W     DONE_DrawLine
        ; Black: the same procedure with OR.
SEEKMASK_DrawLine.HSET:
        SUB.W     D1,D2
        BEQ.S     SEEKMASK_DrawLine.ENDSET      ; only one word
        OR.W      D6,(A4)+
        MOVEQ     #-1,D6
        SUBQ.W    #1,D2
        BEQ.S     SEEKMASK_DrawLine.ENDSET      ; no full words
        LSR.W     #1,D2
        BCC.S     SEEKMASK_DrawLine.setOne
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     SEEKMASK_DrawLine.setMore
SEEKMASK_DrawLine.setTwo:
        MOVE.L    D6,(A4)+
SEEKMASK_DrawLine.setOne:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
SEEKMASK_DrawLine.setMore:
        BGT.S     SEEKMASK_DrawLine.setTwo
        BEQ.S     SEEKMASK_DrawLine.setOne
SEEKMASK_DrawLine.ENDSET:
        AND.W     D3,D6
        OR.W      D6,(A4)
        BRA.W     DONE_DrawLine
        ; Vertical: one bit in one word of each row.
SEEKMASK_DrawLine.VLINE:
        BSR.S     HVSETUP
        MOVE.W    maskTabBit(A0,D0.W),D0        ; D0 = the mask for the bit
        MOVE.W    bottom-dlMinRect(A6),D1
        SUB.W     top-dlMinRect(A6),D1
        SUBQ.W    #1,D1                         ; D1 = number of rows, minus 1 for DBF
        CMPI.W    #1,-dlMode(A6)
        BLT.S     SEEKMASK_DrawLine.VSET        ; black
        BEQ.S     SEEKMASK_DrawLine.VTOGL       ; invert
        NOT.W     D0
SEEKMASK_DrawLine.VCLR:
        AND.W     D0,(A4)                       ; the next row
        ADDA.W    D7,A4
        DBF       D1,SEEKMASK_DrawLine.VCLR
        BRA.W     DONE_DrawLine
SEEKMASK_DrawLine.VTOGL:
        EOR.W     D0,(A4)                       ; the next row
        ADDA.W    D7,A4
        DBF       D1,SEEKMASK_DrawLine.VTOGL
        BRA.W     DONE_DrawLine
SEEKMASK_DrawLine.VSET:
        OR.W      D0,(A4)                       ; the next row
        ADDA.W    D7,A4
        DBF       D1,SEEKMASK_DrawLine.VSET
        BRA.W     DONE_DrawLine

;---------------------------------------------------------------------------------------------------
; HVSETUP
;
; Finds the first pixel of a fast line in the bitmap, for FASTLINE.
;
; In:    A5.L  the port
;        A6    the frame of DrawLine
; Out:   A0.L  MASKTAB
;        A4.L  address of the word that has the pixel
;        D0.W  2 * the number of the bit in this word, an index in MASKTAB
;        D1.W  number of the word in the row
;        D7.W  bytes in a row
; Uses:  D0, D1, D7, A0, A4
; Name:  Apple, DrawLine.m.a:761
; Apple: QuickDraw/Classic/DrawLine.m.a:761-776
;---------------------------------------------------------------------------------------------------
HVSETUP:
        MOVEA.L   portBits+baseAddr(A5),A4
        MOVE.W    top-dlMinRect(A6),D0
        SUB.W     portBounds+top(A5),D0
        MOVE.W    portBits+rowBytes(A5),D7
        MULU.W    D7,D0
        ADDA.L    D0,A4
        MOVE.W    left-dlMinRect(A6),D0
        SUB.W     portBounds+left(A5),D0
        MOVE.W    D0,D1
        LSR.W     #4,D1                         ; 16 pixels for each word
        ADDA.W    D1,A4                         ; two times: the number is in words
        ADDA.W    D1,A4
        LEA       MASKTAB(PC),A0
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        RTS
