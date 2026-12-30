; DrawLine.s
; QuickDraw: code that draws lines (QuickDraw/DrawLine.a)
; $01C13E-$01C76C
;
; DrawLine draws one line with the pen of the current port, in clipRgn and visRgn. DoLine in
; DoLine.s is its only caller. The pen always has a pattern, thus DrawLine sets the bit for
; it in the mode. Good modes are 8 to 15, the arithmetic modes $28 to $2F and the highlight, $3A.
;
; THE START. BITSTOPIX makes a PixMap from the bitmap of the port, and ColorMap gives the colors.
; The stack frame of DrawLine starts with the same fields as that of StretchBits. StretchBits.s
; tells about them. qlMinRect is the part of the box around the line that can show. If it is empty,
; the routine ends. If the destination is the screen of the current device, _ShieldCursor hides the
; cursor if it touches this part.
;
; There are 3 methods:
;
;     FASTLINE      horizontal or vertical, a pen of 1 by 1, and the conditions of the fast loop
;     StretchBits   all other horizontal and vertical lines: they are rectangles. It gets the mode
;                   of the port, without the bit that DrawLine sets. This is one of the faults
;     DrawSlab      slanted lines, one row at a time (DrawSlab.s)
;
; SLANTED LINES. The line starts at its higher end. DrawLine keeps the left and the right edge of
; the row as Fixed numbers, qlLeftEdge and qlRightEdge. After each row, it adds the slope to them,
; which is the horizontal change for one row. The start of the edges comes from the size of the pen.
; The bottom of the pen draws one of the 2 edges, thus this edge moves by the slope for each row of
; the pen. A small change of the edges then gives a line with a pen of 1 by 1 its usual width. In a
; steep line it is 1 pixel for each row.
;
; The part between the edges is a slab. The general loop has a pattern and a mask of the clip
; regions for each row, as RgnBlt has (RgnBlt.s). The fast loop has none of them. It is for a clip
; area that is a rectangle, a pattern that is fully black or white, and a mode from 8 to 15. For a
; white pattern, the code uses black with the opposite mode. In a color port, the test for black and
; white reads the handles of 2 patterns and not their bits. Thus the fast loop and FASTLINE almost
; never occur there. This is one of the faults.
;
; FAULTS. DrawLine has faults.

;---------------------------------------------------------------------------------------------------
; DrawLine                                                                                  $01C13E
;
; Draws a line with the size, mode and pattern of the pen, in the clip region and the visible region
; of the port. It does not move the pen.
;
; There are 3 procedures. A horizontal or vertical line of 1 pixel in black or white goes to
; FASTLINE, if there is one clip rectangle and the mode is below 16. Other horizontal and vertical
; lines are rectangles for StretchBits. A slanted line becomes one horizontal slab for each row:
; the routine adds the slope to the 2 edges of the slab and calls DrawSlab for each row.
;
; The horizontal and vertical lines have 2 faults that the slanted lines do not have.
;
; StretchBits gets pnMode without bit 3, if the program set a source mode with PenMode. Then the
; bitmap is also the source, and the pattern has no effect. In black and white, srcCopy does not
; change the line, and srcXor sets all its pixels to 0. FASTLINE is good. For a slanted line,
; $01C1A2 sets the bit.
;
; ColorMap ends the highlight that a program asked for in HiliteMode. StretchBits calls ColorMap a
; second time, and then patXor inverts the line. A slanted line gets the highlight color. The source
; of 1994 corrects the 2 faults (DrawLine.a:174-177, 340-343).
;
; In a color port, FASTLINE is almost never used. The test for black or white at $01C280 reads 8
; bytes at pnPat, but a color port has 2 handles there (pnPixPat and fillPixPat). Apple corrected
; this with a patch of RSect (Patches/PatchIIROM.a:2183-2201, 2838-2935).
;
; In:    8(SP).L  one end of the line, in local coordinates
;        4(SP).L  the other end
;        A5.L     address of the pointer to the QuickDraw globals
; Out:   none. The routine removes the arguments
;        HiliteMode  bit 7 = 1: the highlight is off
; Uses:  A0
; Apple: QuickDraw/DrawLine.a:101-719 (a later form). The frame is in
;        Patches/PatchIIROM.a:2799-2815.
; Map:   DRAWLINE
;---------------------------------------------------------------------------------------------------
DrawLine:
        LINK.W    A6,#-qlBounds
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-qlSaveSP(A6)              ; the masks go below, with different sizes
        MOVE.L    A5,-qlSaveA5(A6)
        CLR.L     -qfDstMaskBuf(A6)
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),-qlWideOpen(A6)
        MOVEA.L   (A0),A3                       ; A3 = the port
        TST.W     pnVis(A3)
        BLT.W     GOHOME_DrawLine               ; HidePen is active
        MOVE.L    A3,-qlPort(A6)
        ; A stack address that is a multiple of 4 makes the long words of the masks fast.
        MOVE.L    SP,D1
        BTST      #1,D1                         ; SP is always even
        BEQ.S     DrawLine.aligned
        CLR.W     -(SP)
DrawLine.aligned:
        LEA       portBits(A3),A1
        LEA       -qfDstPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX makes a PixMap from the bitmap or from the PixMap of the port
        MOVE.L    D1,-qlBounds(A6)
        LEA       SHFTTBL(PC),A0
        MOVE.W    pixelSize-qfDstPix(A6),D0
        MOVEQ     #0,D1
        MOVE.B    0(A0,D0.W),D1
        MOVE.W    D1,-qfDstShift(A6)
        ; Examine the mode. A pen always has a pattern, thus the routine sets the bit for it. Good
        ; modes are 8 to 15, the arithmetic modes $28 to $2F, and $3A, the highlight.
        LEA       pnPat(A3),A0
        MOVE.L    A0,-qfLocPat(A6)
        MOVE.W    pnMode(A3),D0
        BSET      #3,D0                         ; the bit for a pattern
        MOVEQ     #$10,D1
        BTST      #5,D0                         ; an arithmetic mode?
        BEQ.S     DrawLine.noRith
        CMPI.W    #$3A,D0
        BEQ.S     DrawLine.ok                   ; the highlight
        MOVEQ     #$30,D1
DrawLine.noRith:
        CMP.W     D1,D0                         ; D1 = the last mode that is possible
        BGT.W     GOHOME_DrawLine               ; not a mode: draw nothing
DrawLine.ok:
        MOVE.W    D0,-qfLocMode(A6)             ; this mode is possible
        TST.W     portBits+rowBytes(A3)
        SMI       -qfNewPat(A6)                 ; a color port has 1 in this bit, and its pattern is a PixPat
        CLR.B     -qfPixSrc(A6)
        CLR.B     -qfMultiColor(A6)
        JSR       ([$1A10.W,ZA0,ZA0.W])         ; trap $AB04: ColorMap gets the colors, and changes the mode if necessary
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
        MOVEM.W   D1-D4,-qlLineRect(A6)
        ; qlMinRect = the common part of 4 rectangles: the line, the bounds of the PixMap and the
        ; boxes of the 2 regions.
        PEA       -qlLineRect(A6)
        PEA       bounds-qfDstPix(A6)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)
        PEA       -qlMinRect(A6)
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BEQ.W     GOHOME_DrawLine               ; no part shows
        ; Hide the cursor if the destination is the screen of TheGDevice.
        MOVEA.L   -qlSaveA5(A6),A5
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0),D0
        CMP.L     -qfDstPix(A6),D0
        SEQ       -qlOnScreen(A6)               ; the same base address
        BNE.S     DrawLine.NOTSCRN
        PEA       -qlMinRect(A6)
        MOVE.L    -qlBounds(A6),-(SP)
        JSR       ([$F54.W,ZA0,ZA0.W])          ; _ShieldCursor
        ; The fast procedure is possible if the clip area is a rectangle and the pattern is black or
        ; white.
DrawLine.NOTSCRN:
        MOVEA.L   -qlPort(A6),A5
        CLR.B     -qlFast(A6)
        CMPI.W    #rgnData,(A2)                 ; size 10: the clip region is a rectangle
        BNE.S     DrawLine.FLAGOK
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawLine.CKPAT
        MOVE.L    visRgn(A5),-(SP)
        PEA       -qlMinRect(A6)
        JSR       ([$1AA4.W,ZA0,ZA0.W])         ; trap $AB29: TrimRect
        BLT.W     DONE_DrawLine                 ; LT: no part shows
        BGT.S     DrawLine.FLAGOK               ; GT: not a rectangle
DrawLine.CKPAT:
        BTST      #5,1-qfLocMode(A6)            ; an arithmetic mode or the highlight
        BNE.S     DrawLine.FLAGOK
        MOVEA.L   -qfLocPat(A6),A0              ; the fault: in a color port, this is the address of a handle
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0
        BNE.S     DrawLine.FLAGOK               ; the first 4 bytes are not equal to the last 4
        NOT.L     D0
        BEQ.S     DrawLine.YESFLAG              ; black
        NOT.L     D0
        BNE.S     DrawLine.FLAGOK               ; not white
        EORI.W    #4,-qfLocMode(A6)             ; white: use black with the inverse mode
DrawLine.YESFLAG:
        ST        -qlFast(A6)
        MOVEQ     #7,D0
        AND.W     -qfLocMode(A6),D0
        MOVE.B    DrawLine.MODEMAP(PC,D0.W),D0
        BMI.W     DONE_DrawLine                 ; this mode changes no pixel
        MOVE.W    D0,-qfLocMode(A6)
        BRA.S     DrawLine.FLAGOK
DrawLine.MODEMAP:
        DC.B      0                             ; patCopy: the foreground color
        DC.B      0                             ; patOr: the foreground color
        DC.B      1                             ; patXor: invert
        DC.B      2                             ; patBic: the background color
        DC.B      2                             ; notPatCopy: the background color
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
        TST.B     -qlFast(A6)                   ; horizontal or vertical
        BEQ.S     DrawLine.NOTFAST
        CMPI.L    #$10001,pnSize(A5)            ; 1 by 1?
        BEQ.W     FASTLINE
        ; The line is a rectangle. StretchBits gets the mode and the pattern of the port, because it
        ; calls ColorMap again.
DrawLine.NOTFAST:
        PEA       portBits(A5)                  ; source bitmap = destination bitmap
        CLR.L     -(SP)                         ; no mask
        PEA       portBits(A5)
        PEA       -qlMinRect(A6)                ; source rectangle = destination rectangle
        CLR.L     -(SP)
        PEA       -qlMinRect(A6)
        MOVE.W    pnMode(A5),-(SP)              ; not qfLocMode: the bit for a pattern can be 0
        PEA       pnPat(A5)
        MOVE.L    clipRgn(A5),-(SP)
        MOVE.L    visRgn(A5),-(SP)
        MOVE.L    -qlWideOpen(A6),-(SP)
        MOVEA.L   -qlSaveA5(A6),A5
        CLR.W     -(SP)                         ; the source has no colors
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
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
        MOVE.W    D2,-qlLeftEdge(A6)
        MOVE.W    #-$8000,2-qlLeftEdge(A6)      ; the fraction 1/2
        MOVE.L    -qlLeftEdge(A6),-qlRightEdge(A6)
        MOVE.W    pnSize+h(A5),D0
        BLE.W     DONE_DrawLine                 ; no width: do not draw
        ADD.W     D0,-qlRightEdge(A6)
        MOVE.W    pnSize+v(A5),D6
        BLE.W     DONE_DrawLine                 ; no height: do not draw
        ; Slope = horizontal distance / vertical distance, a Fixed number. D7 = slope.
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D7
        MOVE.L    D7,-qlSlope(A6)
        ; D6 = pen height * slope, the horizontal distance between the edges at the top and at the
        ; bottom of the pen.
        CLR.L     -(SP)
        CLR.W     -(SP)                         ; the pen height as a Fixed number: the fraction is 0
        MOVE.W    D6,-(SP)
        MOVE.L    D7,-(SP)
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul
        MOVE.L    (SP)+,D6
        ; Add slope/2, to use the center of the row. Then move one edge by D6, because
        ; the bottom of the pen draws that edge. Thus a pen of 1 by 1 gives 1 pixel in each row of a
        ; steep line. In a flat line, it gives as many pixels in each row as the slope.
        MOVE.L    D7,D0
        ASR.L     #1,D0
        ADD.L     D0,-qlLeftEdge(A6)
        ADD.L     D0,-qlRightEdge(A6)
        TST.L     D7
        BMI.S     DrawLine.NEGSLOPE             ; the line goes to the left
        SUB.L     D6,-qlLeftEdge(A6)
        CMPI.L    #$10000,D7                    ; $10000 = 1.0
        BGE.S     DrawLine.LESSV1               ; flat: 1 pixel or more for each row
        ADD.L     D7,-qlLeftEdge(A6)
        BRA.S     DrawLine.SLOPEOK
DrawLine.LESSV1:
        SUBQ.W    #1,-qlRightEdge(A6)
        BRA.S     DrawLine.SLOPEOK
DrawLine.NEGSLOPE:
        SUB.L     D6,-qlRightEdge(A6)           ; the line goes to the left
        CMPI.L    #-$10000,D7                   ; -1.0
        BLT.S     DrawLine.LESSV2
        ADD.L     D7,-qlRightEdge(A6)
        BRA.S     DrawLine.SLOPEOK
DrawLine.LESSV2:
        ADDQ.W    #1,-qlLeftEdge(A6)
        ; If the top of the line does not show, move the 2 edges by slope * (the number of rows that
        ; do not show).
DrawLine.SLOPEOK:
        MOVEM.W   -qlMinRect(A6),D1-D4
        CMP.W     top-qlLineRect(A6),D1
        BEQ.S     DrawLine.TOPOK                ; all rows at the top show
        MOVE.W    D1,D0
        SUB.W     top-qlLineRect(A6),D0
        MOVE.L    D7,D5
        SWAP      D5
        MULS.W    D0,D5                         ; the integer part, signed
        SWAP      D5
        CLR.W     D5
        MOVE.L    D7,D6
        MULU.W    D0,D6                         ; the fraction
        ADD.L     D6,D5
        ADD.L     D5,-qlLeftEdge(A6)
        ADD.L     D5,-qlRightEdge(A6)
        ; qfBufLeft = the pixel at the start of the long word that has the left edge of qlMinRect.
        ; The masks start there.
DrawLine.TOPOK:
        MOVE.W    -qfDstShift(A6),D5
        MOVE.W    left-qlMinRect(A6),D2
        SUB.W     bounds+left-qfDstPix(A6),D2
        LSL.W     D5,D2                         ; pixels to bits
        ANDI.W    #$FFE0,D2
        MOVE.W    D2,D1
        LSR.W     #3,D1                         ; bits to bytes
        MOVE.W    D1,-qfPatHPos(A6)             ; a large pattern starts at the left edge of the bitmap
        LSR.W     D5,D2
        ADD.W     bounds+left-qfDstPix(A6),D2
        MOVE.W    D2,-qfBufLeft(A6)
        TST.B     -qlFast(A6)
        BNE.W     SKIPSETUP_DrawLine            ; no mask is necessary
        ; Make the mask for one row on the stack, all zeros. It has the depth of the destination.
        MOVE.W    right-qlMinRect(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long word of 1 bit
        ADDQ.W    #1,D0
        LSL.W     D5,D0                         ; * the depth
        SUBQ.W    #1,D0
        MOVE.W    D0,-qfBufSize(A6)
DrawLine.CLRMASK:
        CLR.L     -(SP)
        DBF       D0,DrawLine.CLRMASK
        MOVE.L    SP,-qfRgnBuf(A6)
        ; Prepare a state record for each region that is not a rectangle. For a rectangle, the
        ; record gives no row with a change.
        CLR.W     D5                            ; D5 = the flags of the 2 regions
        MOVE.W    #-$7FFF,thisV-qfStateA(A6)
        MOVE.W    #$7FFF,nextV-qfStateA(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     DrawLine.ARECT                ; a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -qfStateA(A6),A1
        BSR.S     INITONE_DrawLine              ; makes a buffer for this region on the stack
DrawLine.ARECT:
        MOVE.W    #-$7FFF,thisV-qfStateB(A6)
        MOVE.W    #$7FFF,nextV-qfStateB(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     BRECT_DrawLine                ; a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -qfStateB(A6),A1
        PEA       BRECT_DrawLine(PC)            ; the return address for INITONE_DrawLine, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_DrawLine                                                                          $01C462
;
; Prepares the state record of one region for DrawLine. InitRgn makes a buffer on the stack and does
; not remove it. Thus this routine cannot have a frame, and it enters InitRgn with a jump.
;
; The second half of DrawLine comes after it. DrawLine calls the routine for the clip region. For
; the visible region it only pushes a return address and runs into the routine.
;
; In:    A0.L  the region
;        A1.L  the state record
;        A6    the frame of DrawLine
; Out:   SP    lower by the size of the buffer
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/DrawLine.m.a:426-429
;---------------------------------------------------------------------------------------------------
INITONE_DrawLine:
        MOVE.W    left-qlMinRect(A6),D0
        MOVE.W    right-qlMinRect(A6),D1
        MOVE.W    -qfBufLeft(A6),D2
        JMP       InitRgn(PC)
BRECT_DrawLine:
        ; DrawLine continues. If the 2 regions are rectangles, the mask is the same for all rows:
        ; set its bits from the left to the right side of qlMinRect.
        MOVE.W    D5,-qfRectFlag(A6)
        BNE.S     INITONE_DrawLine.NOTRECT      ; a routine makes the mask for each row
        MOVEA.L   -qfRgnBuf(A6),A0
        MOVE.W    left-qlMinRect(A6),D3
        SUB.W     -qfBufLeft(A6),D3
        MOVE.W    right-qlMinRect(A6),D4
        SUB.W     -qfBufLeft(A6),D4
        MOVE.W    -qfDstShift(A6),D0
        JSR       ([$1AA8.W,ZA0,ZA0.W])         ; trap $AB2A: XorSlab. The mask was 0, thus it sets the bits
        ; If only one region is not a rectangle, and the depth is 1, its buffer is the mask. Thus
        ; SeekRgn writes directly into the mask, and no copy is necessary.
INITONE_DrawLine.NOTRECT:
        TST.W     -qfDstShift(A6)
        BNE.S     INITONE_DrawLine.seek
        CMPI.W    #2,D5
        BNE.S     INITONE_DrawLine.checkVis     ; not only the clip region
        MOVE.L    -qfRgnBuf(A6),scanBuf-qfStateA(A6)
        BRA.S     INITONE_DrawLine.seek
INITONE_DrawLine.checkVis:
        CMPI.W    #4,D5
        BNE.S     INITONE_DrawLine.seek         ; not only the visible region
        MOVE.L    -qfRgnBuf(A6),scanBuf-qfStateB(A6)
INITONE_DrawLine.seek:
        MOVE.W    -qfDstShift(A6),-(SP)
        JSR       ([$1A34.W,ZA0,ZA0.W])         ; trap $AB0D: GETSEEK puts the routine for the mask into qfSeekMask
SKIPSETUP_DrawLine:
        ; The address of the first long word in the bitmap. D2 = qfBufLeft.
        MOVE.W    top-qlMinRect(A6),D1
        SUB.W     bounds+top-qfDstPix(A6),D1
        MOVE.W    rowBytes-qfDstPix(A6),D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits of a PixMap
        MOVE.W    D0,-qlDstRow(A6)
        MULU.W    D0,D1
        ADD.L     baseAddr-qfDstPix(A6),D1
        SUB.W     bounds+left-qfDstPix(A6),D2
        MOVE.W    -qfDstShift(A6),D7
        LSL.W     D7,D2                         ; pixels to bits
        LSR.W     #3,D2                         ; bits to bytes
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-qlDstLeft(A6)
        ; Make the horizontal coordinates relative to the start of the mask.
        MOVE.W    -qfBufLeft(A6),D1
        SUB.W     D1,-qlLeftEdge(A6)
        SUB.W     D1,-qlRightEdge(A6)
        SUB.W     D1,left-qlMinRect(A6)
        SUB.W     D1,right-qlMinRect(A6)
        TST.B     -qlFast(A6)
        BEQ.S     INITONE_DrawLine.GOSLOW       ; with masks and a pattern
        ; The fast loop, without a mask or a pattern. DrawSlab clips each slab to the rectangle at
        ; A3.
        MOVE.W    -qfLocMode(A6),D2
        JSR       ([$1A30.W,ZA0,ZA0.W])         ; trap $AB0C: FastSlabMode, A4 = the code for this mode
        LEA       -qlMinRect(A6),A3
        MOVE.L    -qlSlope(A6),D7
        MOVEA.L   -qlDstLeft(A6),A5
        MOVE.L    -qfFColor(A6),D4
        MOVE.L    -qfBColor(A6),D5
        MOVE.W    bottom-qlMinRect(A6),D6
        SUB.W     top-qlMinRect(A6),D6
        SUBQ.W    #1,D6                         ; D6 = the number of rows, minus 1 for DBF
INITONE_DrawLine.NXTFAST:
        MOVE.W    -qlLeftEdge(A6),D1            ; only the integer part
        MOVE.W    -qlRightEdge(A6),D2
        MOVEA.L   A5,A1
        MOVE.W    -qfDstShift(A6),D0
        JSR       ([$1A2C.W,ZA0,ZA0.W])         ; trap $AB0B: DrawSlab
        ADDA.W    -qlDstRow(A6),A5              ; the next row
        ADD.L     D7,-qlLeftEdge(A6)
        ADD.L     D7,-qlRightEdge(A6)
        DBF       D6,INITONE_DrawLine.NXTFAST
        BRA.W     DONE_DrawLine
        ; The general loop. First expand the pattern to the depth of the destination.
INITONE_DrawLine.GOSLOW:
        MOVEQ     #0,D7                         ; do not invert
        MOVE.W    -qfLocMode(A6),D2
        BTST      #5,D2
        BNE.S     INITONE_DrawLine.NOTINV       ; an arithmetic mode has no invert bit
        BCLR      #2,D2                         ; the invert bit
        BEQ.S     INITONE_DrawLine.NOTINV
        NOT.L     D7                            ; D7 = -1: invert
INITONE_DrawLine.NOTINV:
        MOVEA.L   -qlSaveA5(A6),A5
        JSR       ([$1A54.W,ZA0,ZA0.W])         ; trap $AB15: PatExpand. A fault: it can move the regions, but the state records have their addresses
        MOVE.W    -qfPatRow(A6),D1
        BNE.S     INITONE_DrawLine.DONEW        ; a large pattern
        ; Give a small pattern the values of a large one: 16 rows of 4 bytes. Thus the loop has only
        ; one case.
        MOVEQ     #$F,D6                        ; 16 rows
        MOVEQ     #4,D1
        MOVE.W    D1,-qfPatRow(A6)
        MOVE.W    #3,-qfPatHMask(A6)
        MOVE.W    #$3F,-qfPatVMask(A6)
        BRA.S     INITONE_DrawLine.DOOLD
INITONE_DrawLine.DONEW:
        MOVEQ     #0,D6                         ; a pattern of more than 8 by 8 pixels
        MOVE.W    -qfPatVMask(A6),D6
        ADDQ.W    #1,D6
        DIVU.W    -qfPatRow(A6),D6              ; the number of rows, a power of 2
        SUBQ.W    #1,D6
        ; The first row of the pattern. It comes from the local coordinate, thus the pattern does
        ; not depend on the start of the line.
INITONE_DrawLine.DOOLD:
        AND.W     top-qlMinRect(A6),D6
        MULU.W    D1,D6
        MOVE.W    D6,-qfPatVPos(A6)
        MOVE.W    -qfLocMode(A6),D2
        JSR       ([$1A94.W,ZA0,ZA0.W])         ; trap $AB25: SlabMode, A4 = the code for this mode
        MOVE.W    top-qlMinRect(A6),-qfVert(A6)
        MOVEA.L   -qlDstLeft(A6),A5
        MOVE.L    -qfFColor(A6),D4
        MOVE.L    -qfBColor(A6),D5
        MOVE.L    -qlSlope(A6),D7
INITONE_DrawLine.NXTMASK:
        JSR       ([-qfSeekMask.W,A6,ZA0.W])    ; makes the mask for this row
        LEA       -qlMinRect(A6),A3
        LEA       ([-qfExPat.W,A6],D6.W),A0
        MOVE.L    (A0),D6                       ; D6 = the first long word of the pattern row
        MOVE.W    -qlLeftEdge(A6),D1
        MOVE.W    -qlRightEdge(A6),D2
        MOVEA.L   A5,A1
        MOVEA.L   -qfRgnBuf(A6),A2
        MOVE.W    -qfDstShift(A6),D0
        JSR       ([$1A2C.W,ZA0,ZA0.W])         ; trap $AB0B: DrawSlab
        MOVE.W    -qfPatVPos(A6),D6
        ADD.W     -qfPatRow(A6),D6
        AND.W     -qfPatVMask(A6),D6            ; after the last row, the pattern starts again
        MOVE.W    D6,-qfPatVPos(A6)
        ADDA.W    -qlDstRow(A6),A5              ; the next row
        ADD.L     D7,-qlLeftEdge(A6)
        ADD.L     D7,-qlRightEdge(A6)
        ADDQ.W    #1,-qfVert(A6)
        MOVE.W    -qfVert(A6),D0
        CMP.W     bottom-qlMinRect(A6),D0
        BLT.S     INITONE_DrawLine.NXTMASK
DONE_DrawLine:
        MOVEA.L   -qlSaveA5(A6),A5
        TST.B     -qlOnScreen(A6)
        BEQ.S     GOHOME_DrawLine               ; no call of ShieldCursor before
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
GOHOME_DrawLine:
        BSET      #hiliteBit,HiliteMode         ; a highlight is for one operation only
        MOVEA.L   -qlSaveSP(A6),SP              ; removes the masks
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        RTD       #8                            ; and remove the 2 points
FASTLINE:
        ; This part draws a horizontal or vertical line of 1 pixel, or one point, in one color.
        ; qfLocMode is 0 for the foreground color, 1 for invert, and 2 for the background color.
        CMP.W     D1,D3                         ; D1 and D3 = the 2 vertical coordinates
        BNE.W     INITONE_DrawLine.VLINE        ; vertical
        ; Horizontal. D6 = the mask for the first long word, D3 = the mask for the last one, D1 and
        ; D2 = their numbers in the row.
        BSR.W     HVSETUP
        MOVEQ     #-1,D6
        LSR.L     D0,D6
        MOVE.W    right-qlMinRect(A6),D2
        SUB.W     bounds+left-qfDstPix(A6),D2
        EXT.L     D2
        LSL.L     D3,D2                         ; pixels to bits
        MOVEQ     #$1F,D0
        AND.L     D2,D0
        MOVEQ     #-1,D3
        LSR.L     D0,D3
        NOT.L     D3                            ; 0 if the right edge is at the end of a long word: the next long word then gets its old value
        LSR.L     #5,D2
        CMPI.W    #1,-qfLocMode(A6)
        BLT.S     INITONE_DrawLine.HSET         ; foreground
        BEQ.S     INITONE_DrawLine.HTOGL        ; invert
        MOVE.L    -qfBColor(A6),D5
        BRA.S     INITONE_DrawLine.HDRAW
INITONE_DrawLine.HSET:
        MOVE.L    -qfFColor(A6),D5              ; the foreground color
INITONE_DrawLine.HDRAW:
        SUB.W     D1,D2                         ; D2 = the number of long words, minus 1
        BEQ.S     INITONE_DrawLine.ALLONE       ; all in one long word
        MOVE.L    D5,D1
        AND.L     D6,D1
        NOT.L     D6                            ; the pixels to the left of the line stay
        AND.L     (A4),D6
        OR.L      D1,D6
        MOVE.L    D6,(A4)+
        SUBQ.W    #1,D2
        BEQ.S     INITONE_DrawLine.DOEND        ; only the last long word stays
        BRA.S     INITONE_DrawLine.DOONE
INITONE_DrawLine.DOTWO:
        MOVE.L    D5,(A4)+                      ; 2 long words or more stay
INITONE_DrawLine.DOONE:
        MOVE.L    D5,(A4)+                      ; 1 long word stays
        SUBQ.W    #2,D2
        BGT.S     INITONE_DrawLine.DOTWO        ; 2 long words or more stay
        BEQ.S     INITONE_DrawLine.DOONE        ; 1 stays
INITONE_DrawLine.DOEND:
        AND.L     D3,D5                         ; the last long word, with its mask
        NOT.L     D3                            ; the pixels to the right of the line stay
        AND.L     (A4),D3
        OR.L      D5,D3
        MOVE.L    D3,(A4)
        BRA.W     DONE_DrawLine
INITONE_DrawLine.ALLONE:
        AND.L     D3,D6                         ; the 2 masks
        AND.L     D6,D5
        NOT.L     D6
        AND.L     (A4),D6
        OR.L      D5,D6
        MOVE.L    D6,(A4)
        BRA.W     DONE_DrawLine
INITONE_DrawLine.HTOGL:
        SUB.W     D1,D2                         ; invert a horizontal line
        BEQ.S     INITONE_DrawLine.ONETOGL      ; all in one long word
        EOR.L     D6,(A4)+
        SUBQ.W    #1,D2
        BEQ.S     INITONE_DrawLine.ENDTOGL      ; only the last long word stays
        BRA.S     INITONE_DrawLine.TOGLONE
INITONE_DrawLine.TOGLTWO:
        NOT.L     (A4)+                         ; invert 2 long words
INITONE_DrawLine.TOGLONE:
        NOT.L     (A4)+                         ; invert 1 long word
        SUBQ.W    #2,D2
        BGT.S     INITONE_DrawLine.TOGLTWO
        BEQ.S     INITONE_DrawLine.TOGLONE
INITONE_DrawLine.ENDTOGL:
        EOR.L     D3,(A4)                       ; the last long word
        BRA.W     DONE_DrawLine
INITONE_DrawLine.ONETOGL:
        AND.L     D3,D6                         ; the 2 masks
        EOR.L     D6,(A4)
        BRA.W     DONE_DrawLine
        ; Vertical. D2 = the mask of one pixel: the ones from the pixel to the right, less the ones
        ; that start one pixel farther.
INITONE_DrawLine.VLINE:
        BSR.S     HVSETUP
        MOVEQ     #-1,D2
        LSR.L     D0,D2
        MOVE.L    D2,D0
        MOVE.W    pixelSize-qfDstPix(A6),D1
        LSR.L     D1,D0
        NOT.L     D0
        AND.L     D0,D2
        MOVE.W    bottom-qlMinRect(A6),D1
        SUB.W     top-qlMinRect(A6),D1
        SUBQ.W    #1,D1                         ; the number of rows, minus 1 for DBF
        CMPI.W    #1,-qfLocMode(A6)
        BLT.S     INITONE_DrawLine.VSET         ; foreground
        BEQ.S     INITONE_DrawLine.VTOGL        ; invert
        MOVE.L    -qfBColor(A6),D5
        BRA.S     INITONE_DrawLine.VDRAW
INITONE_DrawLine.VSET:
        MOVE.L    -qfFColor(A6),D5              ; the foreground color
INITONE_DrawLine.VDRAW:
        AND.L     D2,D5                         ; the color in one pixel
        NOT.L     D2                            ; the other pixels stay
INITONE_DrawLine.NXTV:
        MOVE.L    D2,D3                         ; one pixel in each row
        AND.L     (A4),D3
        OR.L      D5,D3
        MOVE.L    D3,(A4)
        ADDA.W    D7,A4                         ; the next row
        DBF       D1,INITONE_DrawLine.NXTV
        BRA.W     DONE_DrawLine
INITONE_DrawLine.VTOGL:
        EOR.L     D2,(A4)                       ; invert one pixel in each row
        ADDA.W    D7,A4                         ; the next row
        DBF       D1,INITONE_DrawLine.VTOGL
        BRA.W     DONE_DrawLine

;---------------------------------------------------------------------------------------------------
; HVSETUP                                                                                   $01C730
;
; Gives FASTLINE the position of the first pixel of the line in the bitmap.
;
; Name:  Apple, DrawLine.a:938
; In:    A6    the frame of DrawLine
; Out:   A4.L  address of the long word with the first pixel
;        D0.L  the number of bits before the pixel in this long word
;        D1.L  the number of this long word in the row
;        D3.L  the depth as a shift
;        D7.W  bytes from one row to the next
; Uses:  D0, D1, D3, D7, A4
; Apple: QuickDraw/DrawLine.a:938-955
;---------------------------------------------------------------------------------------------------
HVSETUP:
        MOVEA.L   baseAddr-qfDstPix(A6),A4
        MOVE.W    top-qlMinRect(A6),D0
        SUB.W     bounds+top-qfDstPix(A6),D0
        MOVE.W    rowBytes-qfDstPix(A6),D7
        ANDI.W    #$1FFF,D7                     ; without the flag bits of a PixMap
        MULU.W    D7,D0
        ADDA.L    D0,A4
        MOVE.W    left-qlMinRect(A6),D0
        SUB.W     bounds+left-qfDstPix(A6),D0
        EXT.L     D0
        MOVE.W    -qfDstShift(A6),D3
        EXT.L     D3
        LSL.L     D3,D0                         ; pixels to bits
        MOVE.L    D0,D1
        LSR.L     #5,D1                         ; bits to long words
        ADDA.L    D1,A4                         ; 4 times: 4 bytes in each long word
        ADDA.L    D1,A4
        ADDA.L    D1,A4
        ADDA.L    D1,A4
        ANDI.W    #$1F,D0
        RTS
