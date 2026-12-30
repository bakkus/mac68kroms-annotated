; StretchBits.s
; Copies a rectangle of dots to a rectangle of a different size
;
; The start of CopyBits.s also tells about this file.
;
; FAULTS. INITONE_Stretch has faults.

;---------------------------------------------------------------------------------------------------
; StretchBits
;
; Copies a rectangle of dots to a rectangle of a different size. This is the base of CopyBits, and
; of all text that DrText does not write directly into the bitmap. If the 2 rectangles have the same
; size, RgnBlt does the work.
;
; PROCEDURE StretchBits(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; rgnA, rgnB,
; rgnC: RgnHandle)
;
; The routine stretches one row at a time into a buffer on the stack. Then it writes that row to the
; destination, one time or more. If the image becomes smaller, the routine puts some source rows
; together with OR. Thus a thin black line does not go away, but a thin white line can.
;
; Limits: the mode must be 0 to 7. If the sizes are different, the 2 bitmaps must not overlap. If
;         bit 3 of the mode is set, RgnBlt gets sbPat as its pattern. This value is not defined if
;         ColorMap did not write it. If the sizes are different, the routine draws nothing for
;         other modes above 15.
;
; In:    30(SP).L  address of the source bitmap
;        26(SP).L  address of the destination bitmap
;        22(SP).L  address of the source rectangle
;        18(SP).L  address of the destination rectangle
;        16(SP).W  transfer mode: bits 0-1 = copy, OR, XOR, clear. Bit 2 = invert the source
;        12(SP).L  first clip region
;        8(SP).L   second clip region
;        4(SP).L   third clip region
; Out:   none
; Uses:  A0
; Apple: QuickDraw 1984: Stretch.a:6-486
;---------------------------------------------------------------------------------------------------
StretchBits:
        LINK.W    A6,#-sbFraction
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,-sbSaveStk(A6)             ; the buffers have a variable size, so the exit needs the old SP
        ; Compare the sizes of the 2 rectangles. Each size is one long: height in the high word,
        ; width in the low word.
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0                       ; D0 = destination size
        SWAP      D0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    bottom(A0),D1
        SUB.W     (A0),D1                       ; D1 = source size
        SWAP      D1
        MOVE.W    right(A0),D1
        SUB.W     left(A0),D1
        CMP.L     D0,D1
        BNE.S     StretchBits.stretch           ; different sizes
        ; RgnBlt does the work if the sizes are the same, or if the mode uses a pattern.
StretchBits.XRGNBLT:
        MOVE.L    sbSrcBits(A6),-(SP)
        MOVE.L    sbDstBits(A6),-(SP)
        MOVE.L    sbSrcRect(A6),-(SP)
        MOVE.L    sbDstRect(A6),-(SP)
        MOVE.W    sbMode(A6),-(SP)
        MOVE.L    -sbPat(A6),-(SP)              ; only good if the code came here from ColorMap
        MOVE.L    sbRgnA(A6),-(SP)
        MOVE.L    sbRgnB(A6),-(SP)
        MOVE.L    sbRgnC(A6),-(SP)
        JSR       RgnBlt(PC)
        BRA.W     GOHOME_StretchBits
        ; Select the loop that makes a row wider or narrower.
StretchBits.stretch:
        MOVE.L    D0,-sbNumer(A6)
        MOVE.L    D1,-sbDenom(A6)
        JSR       SetupStretch(PC)
        MOVE.L    A0,-sbRatioCase(A6)
        MOVE.W    D0,-sbFraction(A6)
        ; ColorMap changes the mode if the colors of the port make this necessary. It can also
        ; select a black pattern.
        MOVE.W    sbMode(A6),-(SP)
        MOVE.L    -sbPat(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,-sbPat(A6)              ; ColorMap leaves its arguments on the stack
        MOVE.W    (SP)+,D2                      ; D2 = the mode, possibly changed
        MOVE.W    D2,D3
        ROR.W     #4,D3                         ; bit 3 to the carry flag: the mode uses a pattern
        BCS.S     StretchBits.XRGNBLT
        MOVE.W    D2,sbMode(A6)
        ; Find the rectangle that gets new dots. It is the part that dstRect, the bitmap, and the
        ; boxes of the 3 regions have in common.
        MOVEA.L   sbDstBits(A6),A3              ; A3 = the destination bitmap, until the rows start
        MOVE.L    sbDstRect(A6),-(SP)
        PEA       bounds(A3)
        MOVEA.L   sbRgnA(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   sbRgnB(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   sbRgnC(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #5,-(SP)                      ; number of rectangles
        PEA       -sbMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     GOHOME_StretchBits            ; nothing to draw
        PEA       -sbMinRect(A6)                ; hide the cursor if it is in this rectangle
        MOVE.L    bounds(A3),-(SP)
        JSR       ShieldCursor(PC)
        ; Make the source row buffer on the stack. If the source has a width of 0, the count becomes
        ; 2048 longs. The routine then takes 8 KB of the stack, and the stretched rows are white.
        ; A loop can read after the end of this row. One more long is sufficient for all loops but 2:
        ; QRTR can read 3 longs too many. The last 2 are then the saved D0 and D1. SHRINK can read a
        ; large part of the stack. The dots from there go to the right of the destination rectangle,
        ; where the mask stops them. The description of SHRINK gives an exception.
        MOVE.W    -sbDenom+h(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0                         ; 32 dots in a long
        MOVE.W    D0,-sbSrcLongs(A6)
        CLR.L     -(SP)                         ; one more long at the right
StretchBits.CLRSRC:
        CLR.L     -(SP)
        DBF       D0,StretchBits.CLRSRC
        MOVE.L    SP,-sbSrcBuf(A6)
        ; Make the buffer for the stretched row. The loops write in groups. ONE, SIX and
        ; Eight can write 4 bytes after the end, and the other loops 2 bytes or less. The copy loops
        ; can read 1 long after the end. Thus one more long is sufficient. No code uses the second
        ; one. The 1984 source does not give a reason for it (Stretch.a:196-197).
        MOVE.W    -sbNumer+h(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-sbDstLongs(A6)
        CLR.L     -(SP)
        CLR.L     -(SP)
StretchBits.CLRDST:
        CLR.L     -(SP)
        DBF       D0,StretchBits.CLRDST
        MOVE.L    SP,-sbDstBuf(A6)
        ; Make the mask row. Its first dot is at a word limit of the destination.
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A3),D1
        ANDI.W    #$FFF0,D1                     ; down to a multiple of 16 dots, in global coordinates
        ADD.W     bounds+left(A3),D1            ; local again
        MOVE.W    D1,-sbBufLeft(A6)
        MOVE.W    -sbMinRect+right(A6),D0       ; right side of the part to draw
        SUB.W     D1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-sbBufSize(A6)
StretchBits.CLRMASK:
        CLR.L     -(SP)
        DBF       D0,StretchBits.CLRMASK
        MOVE.L    SP,-sbMaskBuf(A6)
        ; Set the limits of the 3 state records as for a rectangle. This has no effect.
        ; SEEKMASK_Stretch does not use the record of a rectangle, and InitRgn writes the limits for
        ; the other regions.
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,-sbStateA+nextV(A6)
        MOVE.W    D0,-sbStateB+nextV(A6)
        MOVE.W    D0,-sbStateC+nextV(A6)
        NEG.W     D0
        MOVE.W    D0,-sbStateA+thisV(A6)
        MOVE.W    D0,-sbStateB+thisV(A6)
        MOVE.W    D0,-sbStateC+thisV(A6)
        ; Make a state record and a buffer for each region that is not a rectangle. A rectangle
        ; needs none, because sbMinRect has its limits already.
        MOVEQ     #rgnData,D7                   ; the size of a region that is a rectangle
        CLR.W     D5                            ; D5 = sbRectFlag: all are rectangles
        MOVEA.L   sbRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     StretchBits.ARECT             ; rgnA is a rectangle
        ADDQ.W    #2,D5
        LEA       -sbStateA(A6),A1
        BSR.S     INITONE_Stretch
StretchBits.ARECT:
        MOVEA.L   sbRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     StretchBits.BRECT             ; rgnB is a rectangle
        ADDQ.W    #4,D5
        LEA       -sbStateB(A6),A1
        BSR.S     INITONE_Stretch
StretchBits.BRECT:
        MOVEA.L   sbRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     CRECT_StretchBits             ; rgnC is a rectangle
        ADDQ.W    #8,D5
        LEA       -sbStateC(A6),A1
        ; The address of the next step goes on the stack as a return address. Then the code
        ; continues into INITONE_Stretch, as if it called it.
        PEA       CRECT_StretchBits(PC)

;---------------------------------------------------------------------------------------------------
; INITONE_Stretch
;
; Makes the state record and the row buffer of one clip region, for StretchBits. The buffer stays on
; the stack after the return. After this short routine, the code of StretchBits continues at
; CRECT_StretchBits.
;
; In:    A0.L  address of the region
;        A1.L  its state record in the frame
;        A6.L  frame of StretchBits
; Out:   SP    lower, by the size of the buffer
; Uses:  D0-D2, A0
; Apple: QuickDraw 1984: Stretch.a:271-274
;---------------------------------------------------------------------------------------------------
INITONE_Stretch:
        MOVE.W    -sbMinRect+left(A6),D0        ; left limit
        MOVE.W    -sbMinRect+right(A6),D1       ; right limit
        MOVE.W    -sbBufLeft(A6),D2             ; first dot of the buffer
        JMP       InitRgn(PC)                   ; InitRgn returns to the caller
CRECT_StretchBits:
        ; StretchBits continues here. If all regions are rectangles, the mask is the same for all
        ; rows. Make it now.
        MOVE.W    D5,-sbRectFlag(A6)
        BNE.S     INITONE_Stretch.NOTRECT       ; there is a region that is not a rectangle
        MOVEA.L   -sbMaskBuf(A6),A0
        MOVE.W    -sbMinRect+left(A6),D3
        SUB.W     -sbBufLeft(A6),D3             ; first dot, from the start of the buffer
        MOVE.W    -sbMinRect+right(A6),D4
        SUB.W     -sbBufLeft(A6),D4             ; first dot after the rectangle
        JSR       XorSlab(PC)                   ; XorSlab sets these dots, as the buffer is 0
        ; Select the copy loop for the mode. D7 = -1 if the mode inverts the source. The loops do an
        ; EOR with D7.
INITONE_Stretch.NOTRECT:
        MOVEQ     #0,D7
        MOVE.W    sbMode(A6),D2
        BMI.W     INITONE_Stretch.DONE          ; a negative mode: no drawing
        BCLR      #2,D2                         ; modes 4-7 are modes 0-3 with an inverted source
        BEQ.S     INITONE_Stretch.SETMODE
        NOT.L     D7
INITONE_Stretch.SETMODE:
        CMPI.W    #7,D2
        BGT.W     INITONE_Stretch.DONE          ; not a mode for bitmaps: no drawing. Here modes 8 to 15 are not possible
        LEA       MODETAB_StretchBits(PC),A0    ; the distance of each loop from this table
        MOVE.B    0(A0,D2.W),D2
        SUBA.W    D2,A0                         ; address of the loop
        MOVE.L    A0,-sbModeCase(A6)
        ; Find the end of the source bitmap. D5 = the number of dots that a row must move to the
        ; right to start at a word limit.
        MOVEA.L   sbSrcBits(A6),A2
        MOVE.W    rowBytes(A2),D0
        EXT.L     D0
        MOVE.L    D0,-sbSrcRow(A6)
        MOVE.W    bounds+bottom(A2),D1          ; number of rows
        SUB.W     bounds+top(A2),D1
        MULU.W    D0,D1
        ADD.L     (A2),D1
        ADDQ.L    #2,D1                         ; a margin, because the row loops read from address - 2
        MOVE.L    D1,-sbSrcLimit(A6)
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A2),D1
        MOVE.W    D1,D5
        NEG.W     D5                            ; a left side that is not at a word limit moves to the next word
        ANDI.W    #$F,D5                        ; D5 = shift, 0-15
        ; Address of the first source row. If srcRect starts above the source bitmap, the row is
        ; negative. MULU then gives a large address after sbSrcLimit, and the routine draws nothing.
        MOVE.W    (A0),D0                       ; top
        SUB.W     bounds+top(A2),D0
        MULU.W    rowBytes(A2),D0
        MOVEA.L   (A2),A0
        ADDA.L    D0,A0
        ADD.W     D5,D1
        ASR.W     #4,D1                         ; word in the row
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-sbSrcAddr(A6)
        ; Do the same for the destination. D6 = the number of dots that the stretched row must move
        ; to the right. Dot 0 of the buffer is the left side of dstRect, also if that is not in
        ; sbMinRect. The mask then stops the dots that are too far to the left.
        MOVE.W    rowBytes(A3),D0
        EXT.L     D0
        MOVE.L    D0,-sbDstRow(A6)
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    (A0),-sbVert(A6)              ; the first row of dstRect, also if it is above the part to draw
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A3),D1
        MOVEQ     #$F,D6
        AND.W     D1,D6                         ; D6 = shift, 0-15
        MOVE.W    -sbMinRect+top(A6),D0         ; but the address is that of the first row to draw
        SUB.W     bounds+top(A3),D0
        MULU.W    rowBytes(A3),D0
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0
        ASR.W     #4,D1
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-sbDstAddr(A6)
        ; The loop for the rows adds the destination height to sbVError for each source row, and
        ; subtracts the source height for each destination row. This makes the correct ratio without
        ; a division. The start value of half a row gives rounded positions.
        MOVE.W    -sbDenom+v(A6),D0
        LSR.W     #1,D0
        NEG.W     D0
        MOVE.W    D0,-sbVError(A6)
        ; Get a source row. The read is the same as in CopyMask: 2 longs, 2 bytes apart, and a
        ; shift, give 32 dots.
INITONE_Stretch.NEXTSRC:
        MOVEA.L   -sbSrcAddr(A6),A0
        CMPA.L    -sbSrcLimit(A6),A0
        BCC.W     INITONE_Stretch.DONE          ; after the last row of the bitmap. If the rows start at its first word, one more row comes in
        MOVEA.L   -sbSrcBuf(A6),A1
        MOVE.W    -sbSrcLongs(A6),D1
INITONE_Stretch.NXTSRC2:
        MOVE.L    -2(A0),D0                     ; mode copy: the next long
        LSR.L     D5,D0                         ; low word = dots 0-15
        MOVE.W    D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0                         ; low word = dots 16-31
        MOVE.W    D0,(A1)+
        DBF       D1,INITONE_Stretch.NXTSRC2
        MOVE.L    -sbSrcRow(A6),D2
        ADD.L     D2,-sbSrcAddr(A6)             ; the next row
        MOVE.W    -sbNumer+v(A6),D0
        ADD.W     D0,-sbVError(A6)
        BGT.S     INITONE_Stretch.SRCOK         ; this row is sufficient for the next destination row
        ; The image becomes smaller. Add more source rows with OR, until it is time for a
        ; destination row.
INITONE_Stretch.SRCLOOP:
        MOVEA.L   -sbSrcAddr(A6),A0
        CMPA.L    -sbSrcLimit(A6),A0
        BCC.S     INITONE_Stretch.SRCOK         ; no more source rows
        MOVEA.L   -sbSrcBuf(A6),A1
        MOVE.W    -sbSrcLongs(A6),D1
INITONE_Stretch.NXTSRC3:
        MOVE.L    -2(A0),D0                     ; mode OR: the next long
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        DBF       D1,INITONE_Stretch.NXTSRC3
        ADD.L     D2,-sbSrcAddr(A6)
        MOVE.W    -sbNumer+v(A6),D0
        ADD.W     D0,-sbVError(A6)
        BLE.S     INITONE_Stretch.SRCLOOP
        ; Make the row wider or narrower: from sbSrcBuf to sbDstBuf, with the loop that SetupStretch
        ; selected.
INITONE_Stretch.SRCOK:
        MOVEA.L   -sbSrcBuf(A6),A0
        MOVEA.L   -sbDstBuf(A6),A1
        MOVE.W    -sbDstLongs(A6),D0
        LSL.W     #2,D0
        LEA       4(A1,D0.W),A2                 ; A2 = end of the destination buffer
        MOVE.W    -sbFraction(A6),D4            ; D4 = ratio
        MOVEA.L   -sbRatioCase(A6),A3
        ; D0 is here 4 * sbDstLongs. The loops ONE_5, Double and TRIPLE get an incorrect first byte
        ; if this is 256 or more. See Double.
        JSR       (A3)
        ; Write the row to the destination, and again for each next row that the same source row
        ; covers.
INITONE_Stretch.NXTMASK:
        MOVE.W    -sbVert(A6),D0
        CMP.W     -sbMinRect+top(A6),D0
        BLT.S     INITONE_Stretch.NODRAW        ; above the part to draw
        BSR.W     SEEKMASK_Stretch              ; the mask for this row
        MOVEA.L   -sbDstBuf(A6),A3              ; A3 = the stretched row
        MOVEA.L   -sbDstAddr(A6),A4             ; A4 = the destination
        MOVEA.L   -sbMaskBuf(A6),A2             ; A2 = the mask
        MOVE.W    -sbBufSize(A6),D2
        MOVEA.L   -sbModeCase(A6),A0            ; the loop for the mode. It comes back to NEXTDST
DOBLT:
        JMP       (A0)
NEXTDST:
        MOVE.L    -sbDstRow(A6),D0
        ADD.L     D0,-sbDstAddr(A6)
INITONE_Stretch.NODRAW:
        ADDQ.W    #1,-sbVert(A6)
        MOVE.W    -sbVert(A6),D0
        CMP.W     -sbMinRect+bottom(A6),D0
        BEQ.S     INITONE_Stretch.DONE          ; the last row is complete
        MOVE.W    -sbDenom+v(A6),D0
        SUB.W     D0,-sbVError(A6)
        BGE.S     INITONE_Stretch.NXTMASK       ; the same source row again
        BRA.W     INITONE_Stretch.NEXTSRC       ; get one more source row
INITONE_Stretch.DONE:
        JSR       ShowCursor(PC)                ; cancels the ShieldCursor
GOHOME_StretchBits:
        MOVEA.L   -sbSaveStk(A6),SP             ; removes the buffers too
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$1E,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_Stretch
;
; Makes the mask row of StretchBits correct for the current destination row. In the mask, a 1 is a
; dot that can change. There is one part for each combination of regions that are not rectangles. If
; no region changed after the last row, the mask stays as it is.
;
; After this routine come the 4 copy loops of StretchBits.
;
; In:    A6.L  frame of StretchBits
; Out:   the mask row at sbMaskBuf
; Uses:  D0, D1, A0-A3
; Apple: QuickDraw 1984: Stretch.a:494-616
;---------------------------------------------------------------------------------------------------
SEEKMASK_Stretch:
        MOVE.W    -sbVert(A6),D0
        MOVE.W    -sbRectFlag(A6),D1            ; 0 to 14, an even number: also the offset in the table
        MOVE.W    SEEKMASK_Stretch.RECTJMP(PC,D1.W),D1
sbSeekJump:
        JMP       SEEKMASK_Stretch.RECTJMP(PC,D1.W)
SEEKMASK_Stretch.RECTJMP:
        DC.W    SEEKOK_StretchBits-SEEKMASK_Stretch.RECTJMP ; all are rectangles: the mask is always correct
        DC.W    A_StretchBits-SEEKMASK_Stretch.RECTJMP ; A
        DC.W    B_StretchBits-SEEKMASK_Stretch.RECTJMP ; B
        DC.W    AB_StretchBits-SEEKMASK_Stretch.RECTJMP ; A and B
        DC.W    C_StretchBits-SEEKMASK_Stretch.RECTJMP ; C
        DC.W    AC_StretchBits-SEEKMASK_Stretch.RECTJMP ; A and C
        DC.W    BC_StretchBits-SEEKMASK_Stretch.RECTJMP ; B and C
        DC.W    ABC_StretchBits-SEEKMASK_Stretch.RECTJMP ; all 3
A_StretchBits:
        ; One region. SeekRgn writes directly into the mask row, not into the buffer that InitRgn
        ; made for the region.
        LEA       -sbStateA(A6),A1
        BRA.S     SEEKMASK_Stretch.JMPSEEK
B_StretchBits:
        LEA       -sbStateB(A6),A1
        BRA.S     SEEKMASK_Stretch.JMPSEEK
C_StretchBits:
        LEA       -sbStateC(A6),A1
SEEKMASK_Stretch.JMPSEEK:
        MOVE.L    -sbMaskBuf(A6),scanBuf(A1)
        JMP       SeekRgn(PC)
AB_StretchBits:
        ; 2 regions. Each has its own row buffer, and the mask is the AND of the two. SeekRgn gives
        ; D1 = 0 if the buffer did not change.
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; did A change?
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKOK_StretchBits            ; no change in the two: the mask is correct
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateB+scanBuf(A6),A1
        BRA.S     SEEKMASK_Stretch.CPY2BUF
AC_StretchBits:
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKOK_StretchBits
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateC+scanBuf(A6),A1
        BRA.S     SEEKMASK_Stretch.CPY2BUF
BC_StretchBits:
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKOK_StretchBits
        MOVEA.L   -sbStateB+scanBuf(A6),A0
        MOVEA.L   -sbStateC+scanBuf(A6),A1
SEEKMASK_Stretch.CPY2BUF:
        MOVEA.L   -sbMaskBuf(A6),A2
        MOVE.W    -sbBufSize(A6),D1
SEEKMASK_Stretch.BCLOOP:
        MOVE.L    (A0)+,D0                      ; 2 masks: the next long
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_Stretch.BCLOOP
SEEKOK_StretchBits:
        RTS                                     ; the mask is complete
ABC_StretchBits:
        ; 3 regions.
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)                       ; did A or B change?
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKMASK_Stretch.ABCDONE      ; no change
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateB+scanBuf(A6),A1
        MOVEA.L   -sbStateC+scanBuf(A6),A2
        MOVEA.L   -sbMaskBuf(A6),A3
        MOVE.W    -sbBufSize(A6),D1
SEEKMASK_Stretch.ABCLOOP:
        MOVE.L    (A0)+,D0                      ; 3 masks: the next long
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,SEEKMASK_Stretch.ABCLOOP
SEEKMASK_Stretch.ABCDONE:
        RTS
MASK0_StretchBits:
        ; The copy loops. A3 = the stretched row, A4 = the destination, A2 = the mask, D2 = longs -
        ; 1, D6 = shift, D7 = -1 to invert the source. Each loop makes a long from 2 reads that are
        ; 2 bytes apart, as CopyMask does.
        ; Modes 0 and 4: copy. The mask selects between the source and the old dots.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 dots of the source
        EOR.L     D7,D0
        MOVE.L    (A2)+,D1
        AND.L     D1,D0                         ; source dots that go in
        NOT.L     D1
        AND.L     (A4),D1                       ; old dots that stay
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,MASK0_StretchBits
        BRA.W     NEXTDST
MASK1_StretchBits:
        ; Modes 1 and 5: OR.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0                      ; only where the mask is 1
        OR.L      D0,(A4)+
        DBF       D2,MASK1_StretchBits
        BRA.W     NEXTDST
MASK2_StretchBits:
        ; Modes 2 and 6: XOR.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        EOR.L     D0,(A4)+
        DBF       D2,MASK2_StretchBits
        BRA.W     NEXTDST
MASK3_StretchBits:
        ; Modes 3 and 7: clear the dots that are 1 in the source.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        NOT.L     D0                            ; 0 = a dot to clear
        AND.L     D0,(A4)+
        DBF       D2,MASK3_StretchBits
        BRA.W     NEXTDST
MODETAB_StretchBits:
        ; The distance of each copy loop from this table, as a byte without a sign. The loops come
        ; before the table, thus StretchBits subtracts the distance.
        DC.B    MODETAB_StretchBits-MASK0_StretchBits ; modes 0 and 4
        DC.B    MODETAB_StretchBits-MASK1_StretchBits ; modes 1 and 5
        DC.B    MODETAB_StretchBits-MASK2_StretchBits ; modes 2 and 6
        DC.B    MODETAB_StretchBits-MASK3_StretchBits ; modes 3 and 7
