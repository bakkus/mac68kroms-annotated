; RgnBlt.s
; Copies a rectangle of pixels, or fills it with a pattern, only in 3 regions
;
; The start of BitBlt.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RgnBlt
;
; Moves a rectangle of pixels to a bitmap, or fills a rectangle of it with a pattern, only where 3
; regions and the destination bitmap intersect. The routines for lines, rectangles and regions,
; ScrollRect and StretchBits use it.
;
; First it calculates the rectangle that can show. If the first and the third region are
; rectangles, and the second is one in that area, it clips the 2 rectangles and calls BitBlt. If
; not, and if the second region has a part there, it makes a mask for each row from the regions. It
; draws the row through this mask.
;
; The regions are usually the clip region, the visible region, and the region of the caller, or
; wideOpen if the caller has none.
;
; PROCEDURE RgnBlt(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; pat: Pattern;
; rgnA, rgnB, rgnC: RgnHandle)
;
; In:    34(SP).L  address of the source BitMap
;        30(SP).L  address of the destination BitMap
;        26(SP).L  address of the source rectangle
;        22(SP).L  address of the destination rectangle
;        20(SP).W  the transfer mode: 0 to 7 = source, 8 to 15 = pattern
;        16(SP).L  address of the pattern
;        12(SP).L  handle of the first region
;        8(SP).L  handle of the second region
;        4(SP).L  handle of the third region
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/RgnBlt.m.a:28-289
;---------------------------------------------------------------------------------------------------
RgnBlt:
        LINK.W    A6,#-rbFrameSize
        MOVEM.L   D0-D7/A2-A5,-(SP)
        MOVE.L    SP,-rbSaveStk(A6)             ; the masks go below, with different sizes
        MOVE.L    A5,-rbSaveA5(A6)
        ; ColorMap changes the mode and the pattern for the color plane that colrBit of the port
        ; selects.
        MOVE.W    rbMode(A6),-(SP)
        MOVE.L    rbPat(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,rbPat(A6)
        MOVE.W    (SP)+,rbMode(A6)
        ; Calculate the rectangle that can show: where the destination rectangle, the bitmap and the
        ; boxes of the 3 regions intersect.
        MOVEA.L   rbRgnA(A6),A1
        MOVEA.L   (A1),A1
        MOVEA.L   rbRgnB(A6),A2
        MOVEA.L   (A2),A2
        MOVEA.L   rbRgnC(A6),A3
        MOVEA.L   (A3),A3
        MOVE.L    rbDstRect(A6),-(SP)
        MOVEA.L   rbDstBits(A6),A4              ; A4 = the destination bitmap
        PEA       bounds(A4)
        PEA       rgnBBox(A1)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #5,-(SP)
        PEA       -rbMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     GOHOME_RgnBlt                 ; no part shows
        PEA       -rbMinRect(A6)
        MOVE.L    bounds(A4),-(SP)
        JSR       ShieldCursor(PC)              ; hides the cursor if it touches the area
        ; Is one rectangle sufficient? Regions A and C must be rectangles. Region B, usually the
        ; visible region, must be one only in this area.
        CMPI.W    #rgnData,(A1)                 ; size 10: a rectangle
        BNE.S     RgnBlt.useMask
        CMPI.W    #rgnData,(A3)
        BNE.S     RgnBlt.useMask
        CMPI.W    #rgnData,(A2)
        BEQ.S     RgnBlt.OKRECT
        MOVE.L    rbRgnB(A6),-(SP)
        PEA       -rbMinRect(A6)
        JSR       TrimRect(PC)
        BLT.W     DONE_RgnBlt                   ; LT: no part shows
        BGT.S     RgnBlt.useMask                ; GT: not a rectangle
        ; One rectangle. Move the top left corner of the source as much as the clip moved the corner
        ; of the destination. BitBlt uses only this corner, thus the bottom and right side stay
        ; without a value.
RgnBlt.OKRECT:
        MOVEA.L   rbSrcRect(A6),A2
        LEA       -rbSrcRect2(A6),A0
        MOVEA.L   rbDstRect(A6),A3
        MOVE.W    top-rbMinRect(A6),D0
        SUB.W     top(A3),D0
        ADD.W     top(A2),D0
        MOVE.W    D0,top(A0)
        MOVE.W    left-rbMinRect(A6),D0
        SUB.W     left(A3),D0
        ADD.W     left(A2),D0
        MOVE.W    D0,left(A0)
        MOVE.L    rbSrcBits(A6),-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A0,-(SP)
        PEA       -rbMinRect(A6)
        MOVE.W    rbMode(A6),-(SP)
        MOVE.L    rbPat(A6),-(SP)
        JSR       BitBlt(PC)
        BRA.W     DONE_RgnBlt
        ; The area is not a rectangle. Make a mask for one row on the stack, all bits 0. It starts
        ; at a word boundary of the bitmap.
RgnBlt.useMask:
        MOVE.W    left-rbMinRect(A6),D1
        SUB.W     bounds+left(A4),D1
        ANDI.W    #$FFF0,D1
        ADD.W     bounds+left(A4),D1
        MOVE.W    D1,-rbBufLeft(A6)
        MOVE.W    right-rbMinRect(A6),D0
        SUB.W     D1,D0
        LSR.W     #5,D0                         ; 32 pixels for each long
        MOVE.W    D0,-rbBufSize(A6)
RgnBlt.clearMask:
        CLR.L     -(SP)
        DBF       D0,RgnBlt.clearMask
        MOVE.L    SP,-rbMaskBuf(A6)
        ; Prepare a state record for each region. First give all 3 the values for a rectangle: no
        ; row with a change.
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,nextV-rbStateA(A6)
        MOVE.W    D0,nextV-rbStateB(A6)
        MOVE.W    D0,nextV-rbStateC(A6)
        NEG.W     D0
        MOVE.W    D0,thisV-rbStateA(A6)
        MOVE.W    D0,thisV-rbStateB(A6)
        MOVE.W    D0,thisV-rbStateC(A6)
        ; Then each region that is not a rectangle gets a separate mask on the stack. D5 = the flags
        ; of these regions. The code loads each region pointer again.
        CLR.W     D5
        MOVEA.L   rbRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)
        BEQ.S     RgnBlt.regionB
        ADDQ.W    #2,D5
        LEA       -rbStateA(A6),A1
        BSR.S     INITONE_RgnBlt
RgnBlt.regionB:
        MOVEA.L   rbRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)
        BEQ.S     RgnBlt.regionC
        ADDQ.W    #4,D5
        LEA       -rbStateB(A6),A1
        BSR.S     INITONE_RgnBlt
RgnBlt.regionC:
        MOVEA.L   rbRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)
        BEQ.S     CRECT_RgnBlt
        ADDQ.W    #8,D5
        LEA       -rbStateC(A6),A1
        PEA       CRECT_RgnBlt(PC)              ; the return address for INITONE_RgnBlt, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_RgnBlt
;
; Prepares the playback of one region that is not a rectangle. A local routine of RgnBlt. For rgnA
; and rgnB, RgnBlt calls it. For rgnC, RgnBlt pushes the address CRECT_RgnBlt and falls into it.
; Thus the code from CRECT_RgnBlt on is the last part of RgnBlt: the set-up of the addresses, and
; the loop for all rows. Each row goes through a mask, which is the intersection of the 3 regions on
; that row.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of RgnBlt
; Out:   SP    lower: the scan line buffer of the region stays on the stack
; Uses:  D0-D2, A0
; Name:  Apple, RgnBlt.m.a:290 (INITONE)
; Apple: QuickDraw/Classic/RgnBlt.m.a:290-544
;---------------------------------------------------------------------------------------------------
INITONE_RgnBlt:
        MOVE.W    -rbMinRect+left(A6),D0        ; no pixel to the left of this is necessary
        MOVE.W    -rbMinRect+right(A6),D1       ; no pixel from here on is necessary
        MOVE.W    -rbBufLeft(A6),D2             ; coordinate of the first bit of the buffer
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to RgnBlt
CRECT_RgnBlt:
        ; If only one region is not a rectangle, that region is the mask. Then its state record gets
        ; the address of the mask, and SeekRgn writes into the mask directly. The buffer that
        ; InitRgn allocated for it has no function then.
        MOVE.L    -rbMaskBuf(A6),D7
        MOVE.W    D5,-rbRectFlag(A6)            ; D5: 2 for A, plus 4 for B, plus 8 for C
        CMPI.W    #2,D5                         ; only rgnA?
        BNE.S     INITONE_RgnBlt.notA
        MOVE.L    D7,-rbStateA+scanBuf(A6)
        BRA.S     INITONE_RgnBlt.down
INITONE_RgnBlt.notA:
        CMPI.W    #4,D5                         ; only rgnB?
        BNE.S     INITONE_RgnBlt.notB
        MOVE.L    D7,-rbStateB+scanBuf(A6)
        BRA.S     INITONE_RgnBlt.down
INITONE_RgnBlt.notB:
        CMPI.W    #8,D5                         ; only rgnC?
        BNE.S     INITONE_RgnBlt.down           ; 2 or 3 regions: each has its buffer
        MOVE.L    D7,-rbStateC+scanBuf(A6)
        ; Prepare for the usual direction: down, and from left to right.
INITONE_RgnBlt.down:
        MOVE.W    -rbMinRect+top(A6),-rbFirstV(A6)
        MOVE.W    -rbMinRect+bottom(A6),-rbLastV(A6)
        MOVE.L    #$40001,-rbHBump(A6)          ; rbHBump = 4 bytes and rbVBump = 1 row
        MOVE.W    rowBytes(A4),D0               ; A4 = destination BitMap
        EXT.L     D0
        MOVE.L    D0,-rbDstRow(A6)
        MOVE.L    D7,-rbMaskAddr(A6)
        ; D7 inverts the source or the pattern, if the mode has bit 2 (modes 4-7 and 12-15).
        MOVEQ     #0,D7                         ; do not invert
        MOVE.W    rbMode(A6),D2
        BMI.W     DONE_RgnBlt                   ; a negative mode does not draw through a mask. BitBlt has no such test
        BCLR      #2,D2
        BEQ.S     INITONE_RgnBlt.mode
        NOT.L     D7                            ; invert all bits
        ; Find the loop for the mode. D2 is 0-3 here (source) or 8-11 (pattern). D2 plus its 2 low
        ; bits gives 0, 2, 4, 6, 8, 10, 12, 14, which is the index into a table of words.
INITONE_RgnBlt.mode:
        ANDI.W    #$F,D2                        ; other bits of the mode have no effect
        MOVEQ     #3,D0
        AND.W     D2,D0
        ADD.W     D0,D2
        LEA       RgnBltModes(PC),A0
        ADDA.W    0(A0,D2.W),A0
        MOVE.L    A0,-rbModeCase(A6)
        BTST      #3,D2                         ; from a pattern?
        BEQ.S     INITONE_RgnBlt.USESRC         ; no, from a source bitmap
        ; Pattern: make 16 rows of 32 pixels from it, aligned to the local coordinates and
        ; not to the
        ;          rectangle. PatExpand also inverts it with D7. After that, D7 is free for the row
        ;          index.
        MOVE.W    bounds+left(A4),D2
        MOVEA.L   rbPat(A6),A0
        LEA       -rbExPat(A6),A1
        JSR       PatExpand(PC)
        MOVEQ     #$F,D7
        AND.W     -rbMinRect+top(A6),D7         ; row of the pattern = vertical coordinate modulo 16
        LSL.W     #2,D7                         ; 4 bytes for each row
        MOVE.L    -rbExPat(A6,D7.W),D6          ; D6 = pattern of the first row
        BRA.W     INITONE_RgnBlt.dest
        ; Source: if source and destination are in the same bitmap, they can overlap, for example
        ;         when a window scrolls. Find a direction that reads each long word before it writes
        ;         there.
INITONE_RgnBlt.USESRC:
        MOVEA.L   rbDstRect(A6),A1
        MOVEA.L   rbSrcRect(A6),A2
        MOVEA.L   rbSrcBits(A6),A3
        MOVE.W    rowBytes(A3),D0
        EXT.L     D0
        MOVE.L    D0,-rbSrcRow(A6)
        MOVE.L    (A3),D0
        CMP.L     (A4),D0                       ; the same baseAddr?
        BNE.S     INITONE_RgnBlt.shift          ; no: no overlap
        MOVE.W    (A1),D0
        SUB.W     bounds+top(A4),D0             ; top of the destination, counted from the first row of the bitmap
        MOVE.W    (A2),D1
        SUB.W     bounds+top(A3),D1             ; the same for the source
        SUB.W     D1,D0
        BLT.S     INITONE_RgnBlt.shift          ; the copy moves up: down is the correct direction
        BGT.S     INITONE_RgnBlt.upward         ; the copy moves down
        MOVE.W    left(A1),D0
        SUB.W     bounds+left(A4),D0
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A3),D1
        SUB.W     D1,D0
        BLE.S     INITONE_RgnBlt.shift          ; the copy moves left or not at all: correct
        NEG.W     -rbHBump(A6)                  ; the copy moves right: start each row at its right end
        BRA.S     INITONE_RgnBlt.shift
        ; The copy moves down: start with the bottom row and go up.
INITONE_RgnBlt.upward:
        NEG.W     -rbVBump(A6)
        NEG.L     -rbSrcRow(A6)
        NEG.L     -rbDstRow(A6)
        MOVE.W    -rbMinRect+bottom(A6),-rbFirstV(A6)
        SUBQ.W    #1,-rbFirstV(A6)              ; bottom - 1 is the last row of the rectangle
        MOVE.W    -rbMinRect+top(A6),-rbLastV(A6)
        SUBQ.W    #1,-rbLastV(A6)
        ; D6 = how many pixels the source bits must shift to the right in their word.
INITONE_RgnBlt.shift:
        MOVE.W    left(A1),D6
        SUB.W     bounds+left(A4),D6
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A3),D1
        SUB.W     D1,D6                         ; horizontal distance from source to destination
        ANDI.W    #$F,D6                        ; the remainder is a distance in full words
        ; Calculate the address of the first source long word.
        MOVE.W    -rbFirstV(A6),D0
        SUB.W     (A1),D0                       ; row in dstRect
        ADD.W     (A2),D0                       ; row in the source coordinates
        SUB.W     bounds+top(A3),D0
        MULU.W    rowBytes(A3),D0
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0
        MOVE.W    -rbMinRect+left(A6),D0
        SUB.W     left(A1),D0
        ADD.W     left(A2),D0
        SUB.W     bounds+left(A3),D0
        ADD.W     D6,D0                         ; the word with the last pixels for the first destination word
        LSR.W     #4,D0                         ; pixels to words
        ADD.W     D0,D0                         ; words to bytes
        ADDA.W    D0,A0
        MOVE.L    A0,-rbSrcAddr(A6)
        ; Calculate the address of the first destination long word. It starts at a full word, the
        ; same as the mask.
INITONE_RgnBlt.dest:
        MOVE.W    -rbFirstV(A6),D0
        SUB.W     bounds+top(A4),D0
        MULU.W    rowBytes(A4),D0
        MOVEA.L   (A4),A0
        ADDA.L    D0,A0
        MOVE.W    -rbMinRect+left(A6),D0
        SUB.W     bounds+left(A4),D0
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-rbDstAddr(A6)
        TST.W     -rbHBump(A6)
        BPL.S     INITONE_RgnBlt.start          ; from left to right
        ; From right to left: each pointer starts at the last long word of its row.
        MOVE.W    -rbBufSize(A6),D0
        ASL.W     #2,D0
        EXT.L     D0
        ADD.L     D0,-rbDstAddr(A6)
        ADD.L     D0,-rbSrcAddr(A6)
        ADD.L     D0,-rbMaskAddr(A6)
INITONE_RgnBlt.start:
        MOVE.W    -rbFirstV(A6),-rbVert(A6)
        ; Draw one row: get the mask for it, load the pointers, and jump to the loop of the mode.
        ; The loop goes back to NEXTSRC_RgnBlt or NEXTPAT_RgnBlt.
INITONE_RgnBlt.row:
        JSR       SEEKMASK_RgnBlt(PC)
        MOVEA.L   -rbSrcAddr(A6),A3
        MOVEA.L   -rbDstAddr(A6),A5             ; A5 is not the globals until DONE_RgnBlt
        MOVEA.L   -rbMaskAddr(A6),A4
        MOVE.W    -rbBufSize(A6),D2             ; counter for DBF
        MOVEA.L   -rbModeCase(A6),A2
RgnBltRow:
        JMP       (A2)
NEXTSRC_RgnBlt:
        ; Source modes come here after each row.
        MOVE.L    -rbSrcRow(A6),D0
        ADD.L     D0,-rbSrcAddr(A6)
        BRA.S     INITONE_RgnBlt.BUMPV
NEXTPAT_RgnBlt:
        ; Pattern modes come here after each row.
        ADDQ.W    #4,D7                         ; next of the 16 pattern rows
        ANDI.W    #$3F,D7                       ; after row 15 comes row 0
        MOVE.L    -rbExPat(A6,D7.W),D6
INITONE_RgnBlt.BUMPV:
        MOVE.L    -rbDstRow(A6),D0              ; the next row
        ADD.L     D0,-rbDstAddr(A6)
        MOVE.W    -rbVert(A6),D0
        ADD.W     -rbVBump(A6),D0               ; up or down
        MOVE.W    D0,-rbVert(A6)
        CMP.W     -rbLastV(A6),D0
        BNE.S     INITONE_RgnBlt.row            ; more rows
DONE_RgnBlt:
        ; All rows are complete, or BitBlt did the work, or the mode does not draw, or no
        ; part of the second region is in rbMinRect.
        MOVEA.L   -rbSaveA5(A6),A5              ; the A5 of the application. ShowCursor of this ROM does not use it
        JSR       ShowCursor(PC)                ; show the cursor again after ShieldCursor
GOHOME_RgnBlt:
        ; RgnBlt comes directly here when RSect gives an empty rectangle. Then it did not call
        ; ShieldCursor.
        MOVEA.L   -rbSaveStk(A6),SP             ; release the mask and the region buffers
        MOVEM.L   (SP)+,D0-D7/A2-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #rbParams,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_RgnBlt
;
; Makes the mask for the current row: the intersection of the regions that are not rectangles. A
; local routine of RgnBlt. SeekRgn moves each region to the row. If no region changed since the last
; row, the mask stays correct, and the AND loop is not necessary. The regions that are rectangles
; have no part in the mask, because rbMinRect includes their limits.
;
; In:    A6.L  frame of RgnBlt, with rbVert, rbRectFlag and the state records
; Out:   the mask at rbMaskBuf
; Uses:  D0, D1, A0-A3
; Name:  Apple, RgnBlt.a:539 of 1984 (SEEKMASK)
; Apple: QuickDraw 1984: RgnBlt.a:539-661
;---------------------------------------------------------------------------------------------------
SEEKMASK_RgnBlt:
        MOVE.W    -rbVert(A6),D0                ; D0 = row for SeekRgn
        MOVE.W    -rbRectFlag(A6),D1            ; an even number, thus directly the index
        MOVE.W    SEEKMASK_RgnBlt.cases(PC,D1.W),D1
SeekMaskJump_RgnBlt:
        JMP       SEEKMASK_RgnBlt.cases(PC,D1.W)
SEEKMASK_RgnBlt.cases:
        DC.W      SeekOK_RgnBlt-SEEKMASK_RgnBlt.cases ; 0  all are rectangles: not used, RgnBlt calls BitBlt then
        DC.W      SeekA_RgnBlt-SEEKMASK_RgnBlt.cases ; 2  only rgnA
        DC.W      SeekB_RgnBlt-SEEKMASK_RgnBlt.cases ; 4  only rgnB
        DC.W      SeekAB_RgnBlt-SEEKMASK_RgnBlt.cases ; 6  rgnA and rgnB
        DC.W      SeekC_RgnBlt-SEEKMASK_RgnBlt.cases ; 8  only rgnC
        DC.W      SeekAC_RgnBlt-SEEKMASK_RgnBlt.cases ; 10  rgnA and rgnC
        DC.W      SeekBC_RgnBlt-SEEKMASK_RgnBlt.cases ; 12  rgnB and rgnC
        DC.W      SeekABC_RgnBlt-SEEKMASK_RgnBlt.cases ; 14  all 3
SeekA_RgnBlt:
        LEA       -rbStateA(A6),A1
        BRA.S     SEEKMASK_RgnBlt.JMPSEEK
SeekB_RgnBlt:
        LEA       -rbStateB(A6),A1
        BRA.S     SEEKMASK_RgnBlt.JMPSEEK
SeekC_RgnBlt:
        LEA       -rbStateC(A6),A1
        ; One region: SeekRgn writes into the mask. CRECT_RgnBlt put this address there, thus the
        ;             MOVE is not necessary.
SEEKMASK_RgnBlt.JMPSEEK:
        MOVE.L    -rbMaskBuf(A6),scanBuf(A1)
        JMP       SeekRgn(PC)                   ; its RTS returns to RgnBlt
SeekAB_RgnBlt:
        LEA       -rbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; D1 = 1 if the region changed
        LEA       -rbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1                      ; did one of them change?
        BEQ.S     SeekOK_RgnBlt                 ; no: the mask stays correct
        MOVEA.L   -rbStateA+scanBuf(A6),A0
        MOVEA.L   -rbStateB+scanBuf(A6),A1
        BRA.S     SEEKMASK_RgnBlt.CPY2BUF
SeekAC_RgnBlt:
        LEA       -rbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -rbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SeekOK_RgnBlt                 ; no change
        MOVEA.L   -rbStateA+scanBuf(A6),A0
        MOVEA.L   -rbStateC+scanBuf(A6),A1
        BRA.S     SEEKMASK_RgnBlt.CPY2BUF
SeekBC_RgnBlt:
        LEA       -rbStateB(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -rbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SeekOK_RgnBlt                 ; no change
        MOVEA.L   -rbStateB+scanBuf(A6),A0
        MOVEA.L   -rbStateC+scanBuf(A6),A1
        ; 2 regions: mask = region 1 AND region 2.
SEEKMASK_RgnBlt.CPY2BUF:
        MOVEA.L   -rbMaskBuf(A6),A2
        MOVE.W    -rbBufSize(A6),D1
SEEKMASK_RgnBlt.BCLOOP:
        MOVE.L    (A0)+,D0                      ; AND of 2 buffers
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_RgnBlt.BCLOOP
SeekOK_RgnBlt:
        RTS
SeekABC_RgnBlt:
        LEA       -rbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; collect the 3 results in one word
        LEA       -rbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)
        LEA       -rbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKMASK_RgnBlt.ABCDONE       ; no change
        ; 3 regions: mask = region A AND region B AND region C.
        MOVEA.L   -rbStateA+scanBuf(A6),A0
        MOVEA.L   -rbStateB+scanBuf(A6),A1
        MOVEA.L   -rbStateC+scanBuf(A6),A2
        MOVEA.L   -rbMaskBuf(A6),A3
        MOVE.W    -rbBufSize(A6),D1
SEEKMASK_RgnBlt.ABCLOOP:
        MOVE.L    (A0)+,D0                      ; AND of 3 buffers
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,SEEKMASK_RgnBlt.ABCLOOP
SEEKMASK_RgnBlt.ABCDONE:
        RTS
RgnBltModes:
        ; The loops of RgnBlt for one row. The index is the mode without bit 2 (bit 2 only inverts),
        ; as RgnBlt changes it. In each loop: A3 = source, A4 = mask, A5 = destination, D2 = number
        ; of long words minus 1. For a source, D6 = shift, and D7 = 0 or all ones to invert. For a
        ; pattern, D6 = 32 pixels of the pattern.
        DC.W      MASK0_RgnBlt-RgnBltModes      ; srcCopy, notSrcCopy
        DC.W      MASK1_RgnBlt-RgnBltModes      ; srcOr, notSrcOr
        DC.W      MASK2_RgnBlt-RgnBltModes      ; srcXor, notSrcXor
        DC.W      MASK3_RgnBlt-RgnBltModes      ; srcBic, notSrcBic
        DC.W      MASK8_RgnBlt-RgnBltModes      ; patCopy, notPatCopy
        DC.W      MASK9_RgnBlt-RgnBltModes      ; patOr, notPatOr
        DC.W      MASK10_RgnBlt-RgnBltModes     ; patXor, notPatXor
        DC.W      MASK11_RgnBlt-RgnBltModes     ; patBic, notPatBic
MASK0_RgnBlt:
        ; srcCopy: the source where the mask is 1, the initial destination where it is 0. 2 long
        ; reads, one word apart, give 48 source bits.
        ; After the shift, the low word of each is complete, and the SWAP puts the first one into
        ; the high word.
        MOVE.L    -2(A3),D0                     ; starts 1 word before the source pointer
        LSR.L     D6,D0
        SWAP      D0                            ; high word = the left 16 pixels
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3               ; 4 or -4
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels, aligned to the destination
        EOR.L     D7,D0                         ; invert them, if the mode has bit 2
        MOVE.L    (A4),D1
        ADDA.W    -rbHBump(A6),A4
        AND.L     D1,D0                         ; source where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK0_RgnBlt
        BRA.W     NEXTSRC_RgnBlt                ; row complete
MASK1_RgnBlt:
        ; srcOr: set the destination bits where the source and the mask are 1.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels, as in MASK0_RgnBlt
        EOR.L     D7,D0
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    -rbHBump(A6),A4
        OR.L      D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK1_RgnBlt
        BRA.W     NEXTSRC_RgnBlt
MASK2_RgnBlt:
        ; srcXor: invert the destination bits where the source and the mask are 1.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels
        EOR.L     D7,D0
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    -rbHBump(A6),A4
        EOR.L     D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK2_RgnBlt
        BRA.W     NEXTSRC_RgnBlt
MASK3_RgnBlt:
        ; srcBic: clear the destination bits where the source and the mask are 1.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels
        EOR.L     D7,D0
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    -rbHBump(A6),A4
        NOT.L     D0                            ; 0 = clear this bit
        AND.L     D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK3_RgnBlt
        BRA.W     NEXTSRC_RgnBlt
MASK8_RgnBlt:
        ; These are the pattern loops. D6 has 32 pixels of the pattern. They do not shift, and they
        ; go only to the right.
        MOVE.L    D6,D0                         ; patCopy
        MOVE.L    (A4)+,D1
        AND.L     D1,D0                         ; pattern where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,MASK8_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
MASK9_RgnBlt:
        MOVE.L    D6,D0                         ; patOr
        AND.L     (A4)+,D0
        OR.L      D0,(A5)+
        DBF       D2,MASK9_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
MASK10_RgnBlt:
        MOVE.L    D6,D0                         ; patXor
        AND.L     (A4)+,D0
        EOR.L     D0,(A5)+
        DBF       D2,MASK10_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
MASK11_RgnBlt:
        MOVE.L    D6,D0                         ; patBic
        AND.L     (A4)+,D0
        NOT.L     D0                            ; 0 = clear this bit
        AND.L     D0,(A5)+
        DBF       D2,MASK11_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
