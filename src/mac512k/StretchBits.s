; StretchBits.s
; StretchBits
; $009E2C-$00A4DC
;
; StretchBits copies a rectangle of pixels into a rectangle that may have
; a different size. CopyBits and StdBits come here. Equal rectangles, and
; any pattern mode, go to RgnBlt. A different size builds one source row,
; stretches it, and writes it through the mask.
;
; Where the picture gets smaller, source rows are combined with OR, and
; so are source bits in the general stretch. A thin black line stays. A
; thin white line can disappear. The mode must be one of 0 to 7 once bit
; 3 has been peeled off. A negative mode, or a mode above 15, draws
; nothing. The two bitmaps must not overlap when the sizes differ.
;
; The buffers sit on the stack under the saved registers, so the exit
; puts SP back from the long saved at the start. A source or destination
; width of zero makes the long count huge: the logical shift of a
; negative width is a large positive number.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Bit Transfer Operations
; Apple: QuickDraw 1984: Stretch.a

;---------------------------------------------------------------------------------------------------
; StretchBits                                                                               $009E2C
;
; Compares the two rectangles as height in the high word and width in
; the low word. Equal sizes call RgnBlt at once. The pattern slot is
; still untouched then. RgnBlt calls ColorMap itself.
;
; A different size calls ColorMap first. Bit 3 of the mode selects a
; pattern, and that case also goes to RgnBlt, with the pattern ColorMap
; stored. Otherwise the common part of the destination rectangle, the
; bitmap and the three region boxes is sbMinRect. An empty result draws
; nothing and does not hide the cursor.
;
; Each region that is not a rectangle gets a state record and a scan
; row. A rectangle is 10 bytes. The flag is 2 for rgnA, 4 for rgnB and
; 8 for rgnC. All three rectangles make one mask, with XorSlab, and
; every later row reuses it.
;
; In:    sbSrcBits(A6), sbDstBits(A6)  the bitmaps
;        sbSrcRect(A6), sbDstRect(A6)  the rectangles
;        sbMode(A6)                    the transfer mode
;        sbRgnA(A6), sbRgnB(A6), sbRgnC(A6)  the three regions
; Out:   the arguments are removed. The cursor is shown again when this
;        routine hid it
; Uses:  A0. D0-D7 and A1-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Bit Transfer Operations
; Apple: QuickDraw 1984: Stretch.a
;---------------------------------------------------------------------------------------------------
StretchBits:
        LINK.W    A6,#-sbPat                    ; the pattern slot is the last local
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,-sbSaveStk(A6)             ; the buffers below this are a variable size
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    bottom(A0),D0
        SUB.W     top(A0),D0                    ; destination height
        SWAP      D0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0                   ; and width, in the low word
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    bottom(A0),D1
        SUB.W     top(A0),D1
        SWAP      D1
        MOVE.W    right(A0),D1
        SUB.W     left(A0),D1                   ; source height and width
        CMP.L     D0,D1
        BNE.S     STRETCHBITS_CONT              ; the sizes differ
XRGNBLT:
        MOVE.L    sbSrcBits(A6),-(SP)
        MOVE.L    sbDstBits(A6),-(SP)
        MOVE.L    sbSrcRect(A6),-(SP)
        MOVE.L    sbDstRect(A6),-(SP)
        MOVE.W    sbMode(A6),-(SP)
        MOVE.L    -sbPat(A6),-(SP)              ; filled in only on the pattern path
        MOVE.L    sbRgnA(A6),-(SP)
        MOVE.L    sbRgnB(A6),-(SP)
        MOVE.L    sbRgnC(A6),-(SP)
        JSR       RgnBlt(PC)
        JMP       STRETCHBITS_GOHOME(PC)        ; RgnBlt hid and showed the cursor itself
STRETCHBITS_CONT:
        MOVE.W    sbMode(A6),-(SP)
        MOVE.L    -sbPat(A6),-(SP)
        JSR       ColorMap(PC)                  ; may change the mode, and may store black
        MOVE.L    (SP)+,-sbPat(A6)
        MOVE.W    (SP)+,D2
        MOVE.W    D2,D3
        ANDI.W    #8,D3
        BNE.S     XRGNBLT                       ; bit 3: a pattern mode
        MOVE.W    D2,sbMode(A6)
        MOVE.L    D0,-sbNumer(A6)               ; destination height and width
        MOVE.L    D1,-sbDenom(A6)               ; source height and width
        MOVEA.L   sbDstBits(A6),A3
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
        MOVE.W    #5,-(SP)                      ; five rectangles
        PEA       -sbMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     STRETCHBITS_GOHOME            ; nothing in common
        PEA       -sbMinRect(A6)
STRETCHBITS_CONT_2:
        MOVE.L    bounds(A3),-(SP)              ; top left, the offset into global coordinates
        JSR       ShieldCursor(PC)
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,-sbNumer+h(A6)             ; destination width
        MOVE.W    bottom(A0),D0
        SUB.W     top(A0),D0
        MOVE.W    D0,-sbNumer+v(A6)             ; destination height
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,-sbDenom+h(A6)             ; source width
        MOVE.W    bottom(A0),D0
        SUB.W     top(A0),D0
        MOVE.W    D0,-sbDenom+v(A6)             ; source height
        MOVE.W    -sbDenom+h(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0                         ; longs in a source row, minus 1
        MOVE.W    D0,-sbSrcLongs(A6)
        CLR.L     -(SP)                         ; one spare long at the right
CLRSRC:
        CLR.L     -(SP)
        DBF       D0,CLRSRC
        MOVE.L    SP,-sbSrcBuf(A6)
        MOVE.W    -sbNumer+h(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-sbDstLongs(A6)
        CLR.L     -(SP)                         ; two spare longs. The copy writes eight bytes
        CLR.L     -(SP)
CLRDST:
        CLR.L     -(SP)
        DBF       D0,CLRDST
        MOVE.L    SP,-sbDstBuf(A6)
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A3),D1
        ANDI.W    #$FFF0,D1                     ; back to a multiple of 16 pixels
        ADD.W     bounds+left(A3),D1
        MOVE.W    D1,-sbBufLeft(A6)             ; global coordinate of mask bit 0
        MOVE.W    -sbMinRect+right(A6),D0
        SUB.W     D1,D0
        LSR.W     #5,D0                         ; longs in the mask, minus 1
        MOVE.W    D0,-sbBufSize(A6)
CLRDST_LOOP:
        CLR.L     -(SP)
        DBF       D0,CLRDST_LOOP
        MOVE.L    SP,-sbMaskBuf(A6)
        MOVE.W    #$8001,-sbStateA+thisV(A6)    ; before any row. InitRgn overwrites these
        MOVE.W    #$8001,-sbStateB+thisV(A6)
        MOVE.W    #$8001,-sbStateC+thisV(A6)
        MOVE.W    #$7FFF,-sbStateA+nextV(A6)
        MOVE.W    #$7FFF,-sbStateB+nextV(A6)
        MOVE.W    #$7FFF,-sbStateC+nextV(A6)
        CLR.W     -sbRectFlag(A6)
        MOVEA.L   sbRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,rgnSize(A0)
        BEQ.S     CLRDST_CONT                   ; rgnA is a rectangle
        ADDQ.W    #2,-sbRectFlag(A6)
        LEA       -sbStateA(A6),A1
        MOVE.W    -sbMinRect+left(A6),D0
        MOVE.W    -sbMinRect+right(A6),D1
        MOVE.W    -sbBufLeft(A6),D2
        JSR       InitRgn(PC)                   ; the scan row stays on the stack
CLRDST_CONT:
        MOVEA.L   sbRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,rgnSize(A0)
        BEQ.S     CLRDST_CONT_2
        ADDQ.W    #4,-sbRectFlag(A6)
        LEA       -sbStateB(A6),A1
        MOVE.W    -sbMinRect+left(A6),D0
        MOVE.W    -sbMinRect+right(A6),D1
        MOVE.W    -sbBufLeft(A6),D2
        JSR       InitRgn(PC)
CLRDST_CONT_2:
        MOVEA.L   sbRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,rgnSize(A0)
        BEQ.S     CLRDST_CONT_3
        ADDQ.W    #8,-sbRectFlag(A6)
        LEA       -sbStateC(A6),A1
        MOVE.W    -sbMinRect+left(A6),D0
        MOVE.W    -sbMinRect+right(A6),D1
        MOVE.W    -sbBufLeft(A6),D2
        JSR       InitRgn(PC)
CLRDST_CONT_3:
        TST.W     -sbRectFlag(A6)
        BNE.S     CLRDST_NO                     ; some region is not a rectangle
        MOVEA.L   -sbMaskBuf(A6),A0
        MOVE.W    -sbMinRect+left(A6),D3
        SUB.W     -sbBufLeft(A6),D3             ; first pixel of the rectangle, in the mask
        MOVE.W    -sbMinRect+right(A6),D4
        SUB.W     -sbBufLeft(A6),D4             ; the pixel after the last one
        JSR       XorSlab(PC)                   ; the buffer is zero, so XOR sets the run
CLRDST_NO:
        CLR.L     D7                            ; zero: do not invert the source
        MOVE.W    sbMode(A6),D2
        BMI.W     STRETCHBITS_DONE              ; a negative mode draws nothing
        BCLR.B    #2,D2                         ; modes 4 to 7 are 0 to 3 with the source inverted
        BEQ.S     CLRDST_CONT_4
        NOT.L     D7
CLRDST_CONT_4:
        CMPI.W    #7,D2
        BGT.W     STRETCHBITS_DONE              ; above 15: not a bitmap mode
        MOVE.W    D2,D0
        ANDI.W    #3,D0                         ; copy, OR, XOR or clear
        ADD.W     D0,D2                         ; 0, 2, 4 or 6: a word in the table
        LEA       STRETCH_RGN_TBL(PC),A0
        ADDA.W    0(A0,D2.W),A0
        MOVE.L    A0,-sbModeCase(A6)
        MOVEA.L   sbSrcBits(A6),A2
        MOVE.W    rowBytes(A2),D0
        EXT.L     D0
        MOVE.L    D0,-sbSrcRow(A6)
        MOVE.W    bounds+bottom(A2),D1
        SUB.W     bounds+top(A2),D1             ; rows in the source bitmap
        MULU.W    D0,D1
        ADD.L     baseAddr(A2),D1
        ADDQ.L    #2,D1                         ; the row loops read from two bytes before
        MOVE.L    D1,-sbSrcLimit(A6)
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A2),D1
        MOVE.W    D1,D5
        NEG.W     D5
        ANDI.W    #$000F,D5                     ; shift that puts the left edge on a word
        MOVE.W    top(A0),D0
        SUB.W     bounds+top(A2),D0
        MULU.W    rowBytes(A2),D0               ; a negative row becomes a large address
        MOVEA.L   baseAddr(A2),A0
        ADDA.L    D0,A0
        ADD.W     D5,D1
        ASR.W     #4,D1                         ; the word that holds the left edge
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-sbSrcAddr(A6)
        MOVE.W    rowBytes(A3),D0
        EXT.L     D0
        MOVE.L    D0,-sbDstRow(A6)
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    top(A0),-sbVert(A6)           ; first destination row, even above sbMinRect
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A3),D1
        MOVEQ     #15,D6
        AND.W     D1,D6                         ; shift for the destination word
        MOVE.W    -sbMinRect+top(A6),D0         ; the first row that is actually drawn
        SUB.W     bounds+top(A3),D0
        MULU.W    rowBytes(A3),D0
        MOVEA.L   baseAddr(A3),A0
        ADDA.L    D0,A0
        ASR.W     #4,D1
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-sbDstAddr(A6)
        MOVE.W    -sbDenom+v(A6),D0
        LSR.W     #1,D0
        NEG.W     D0                            ; half a source row, so the ratio rounds
        MOVE.W    D0,-sbVError(A6)
NEXTSRC:
        MOVEA.L   -sbSrcAddr(A6),A0
        CMPA.L    -sbSrcLimit(A6),A0
        BCC.W     STRETCHBITS_DONE              ; past the last source row
        MOVEA.L   -sbSrcBuf(A6),A1
        MOVE.W    -sbSrcLongs(A6),D1
NEXTSRC_LOOP:
        MOVE.L    -2(A0),D0                     ; 32 pixels from two longs, two bytes apart
        LSR.L     D5,D0
        MOVE.W    D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0
        MOVE.W    D0,(A1)+
        DBF       D1,NEXTSRC_LOOP
        MOVE.L    -sbSrcRow(A6),D2
        ADD.L     D2,-sbSrcAddr(A6)
        MOVE.W    -sbNumer+v(A6),D0
        ADD.W     D0,-sbVError(A6)              ; add the destination height
        BGT.S     SRCLOOP_EXIT                  ; this row is enough for a destination row
SRCLOOP:
        MOVEA.L   -sbSrcAddr(A6),A0
        CMPA.L    -sbSrcLimit(A6),A0
        BCC.W     SRCLOOP_EXIT                  ; no more source rows
        MOVEA.L   -sbSrcBuf(A6),A1
        MOVE.W    -sbSrcLongs(A6),D1
SRCLOOP_LOOP:
        MOVE.L    -2(A0),D0                     ; OR this row in, so a black line survives
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        DBF       D1,SRCLOOP_LOOP
        ADD.L     D2,-sbSrcAddr(A6)
        MOVE.W    -sbNumer+v(A6),D0
        ADD.W     D0,-sbVError(A6)
        BLE.S     SRCLOOP
SRCLOOP_EXIT:
        MOVE.L    -sbSrcBuf(A6),-(SP)
        MOVE.L    -sbDstBuf(A6),-(SP)
        MOVE.W    -sbDstLongs(A6),-(SP)
        MOVE.W    -sbNumer+h(A6),-(SP)          ; destination width
        MOVE.W    -sbDenom+h(A6),-(SP)          ; source width
        JSR       STRETCH_ROW(PC)
STRETCHBITS_NXTMASK:
        MOVE.W    -sbVert(A6),D0
        CMP.W     -sbMinRect+top(A6),D0
        BLT.S     NEXTDST_SKIP                  ; still above the rectangle that is drawn
        JSR       STRETCHBITS_GOHOME_CONT(PC)   ; the mask for this row
        MOVEA.L   -sbDstBuf(A6),A3              ; the stretched row
        MOVEA.L   -sbDstAddr(A6),A4             ; the destination
        MOVEA.L   -sbMaskBuf(A6),A2             ; a 1 bit may change
        MOVE.W    -sbBufSize(A6),D2
        MOVEA.L   -sbModeCase(A6),A0
        JMP       (A0)                          ; the loop returns to NEXTDST
NEXTDST:
        MOVE.L    -sbDstRow(A6),D0
        ADD.L     D0,-sbDstAddr(A6)
NEXTDST_SKIP:
        ADDQ.W    #1,-sbVert(A6)
        MOVE.W    -sbVert(A6),D0
        CMP.W     -sbMinRect+bottom(A6),D0
        BEQ.S     STRETCHBITS_DONE              ; the last drawn row is done
        MOVE.W    -sbDenom+v(A6),D0
        SUB.W     D0,-sbVError(A6)              ; subtract the source height
        BGE.S     STRETCHBITS_NXTMASK           ; the same source row covers another row
        BRA.W     NEXTSRC
STRETCHBITS_DONE:
        JSR       ShowCursor(PC)
STRETCHBITS_GOHOME:
        MOVEA.L   -sbSaveStk(A6),SP             ; drop the buffers
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$001E,SP                     ; two bitmaps, two rects, mode, three regions
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; STRETCHBITS_GOHOME_CONT                                                                   $00A1E4
;
; Builds the mask row for the current destination row. A 1 is a pixel
; that may change. The flag is the sum of 2, 4 and 8 for each region
; that is not a rectangle, and it is also the byte offset of the case.
; One such region is written straight into the mask. Two or three are
; combined with AND, and the AND is skipped when SeekRgn changed nothing.
;
; In:    -sbVert(A6)      the row
;        -sbRectFlag(A6)  which regions are not rectangles
; Out:   the mask at -sbMaskBuf(A6)
; Uses:  D0, D1, A0-A3
; Apple: QuickDraw 1984: Stretch.a
;---------------------------------------------------------------------------------------------------
STRETCHBITS_GOHOME_CONT:
        MOVE.W    -sbRectFlag(A6),D0
        MOVE.W    STRETCHBITS_GOHOME_CONT_2(PC,D0.W),D0
        JMP       STRETCHBITS_GOHOME_CONT_2(PC,D0.W)
STRETCHBITS_GOHOME_CONT_2:
        DC.W      $0010,$0012,$0026,$004E,$003A,$0084,$00BA,$00F0
        RTS                                     ; all three are rectangles
        MOVE.W    -sbVert(A6),D0                ; rgnA alone
        LEA       -sbStateA(A6),A1
        MOVE.L    -sbMaskBuf(A6),scanBuf(A1)    ; SeekRgn writes the mask itself
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -sbVert(A6),D0                ; rgnB alone
        LEA       -sbStateB(A6),A1
        MOVE.L    -sbMaskBuf(A6),scanBuf(A1)
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -sbVert(A6),D0                ; rgnC alone
        LEA       -sbStateC(A6),A1
        MOVE.L    -sbMaskBuf(A6),scanBuf(A1)
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -sbVert(A6),D0                ; rgnA and rgnB
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; 0 when this row was already buffered
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_AB_DONE               ; neither buffer changed
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateB+scanBuf(A6),A1
        MOVEA.L   -sbMaskBuf(A6),A2
        MOVE.W    -sbBufSize(A6),D1
RGN_AND_AB:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,RGN_AND_AB
RGN_AND_AB_DONE:
        RTS
        MOVE.W    -sbVert(A6),D0                ; rgnA and rgnC
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_AC_DONE
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateC+scanBuf(A6),A1
        MOVEA.L   -sbMaskBuf(A6),A2
        MOVE.W    -sbBufSize(A6),D1
RGN_AND_AC:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,RGN_AND_AC
RGN_AND_AC_DONE:
        RTS
        MOVE.W    -sbVert(A6),D0                ; rgnB and rgnC
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_BC_DONE
        MOVEA.L   -sbStateB+scanBuf(A6),A0
        MOVEA.L   -sbStateC+scanBuf(A6),A1
        MOVEA.L   -sbMaskBuf(A6),A2
        MOVE.W    -sbBufSize(A6),D1
RGN_AND_BC:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,RGN_AND_BC
RGN_AND_BC_DONE:
        RTS
        MOVE.W    -sbVert(A6),D0                ; all three
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_ABC_DONE
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateB+scanBuf(A6),A1
        MOVEA.L   -sbStateC+scanBuf(A6),A2
        MOVEA.L   -sbMaskBuf(A6),A3
        MOVE.W    -sbBufSize(A6),D1
RGN_AND_ABC:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,RGN_AND_ABC
RGN_AND_ABC_DONE:
        RTS
STRETCH_RGN_TBL:
        DC.W      $0008,$002C,$0048,$0064       ; copy, OR, XOR, clear
STRETCHBLT_NEXT_COPY:
        MOVE.L    -2(A3),D0                     ; 32 pixels, shifted onto a destination word
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0                         ; invert when the mode is 4 to 7
        MOVE.L    (A2)+,D1
        AND.L     D1,D0                         ; source pixels the mask lets through
        NOT.L     D1
        AND.L     (A4),D1                       ; destination pixels that stay
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_COPY
        BRA.W     NEXTDST
STRETCHBLT_NEXT_OR:
        MOVE.L    -2(A3),D0                     ; srcOr
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        OR.L      D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_OR
        BRA.W     NEXTDST
STRETCHBLT_NEXT_XOR:
        MOVE.L    -2(A3),D0                     ; srcXor
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        EOR.L     D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_XOR
        BRA.W     NEXTDST
STRETCHBLT_NEXT_BIC:
        MOVE.L    -2(A3),D0                     ; srcBic: a 1 clears the destination
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        NOT.L     D0
        AND.L     D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_BIC
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; XorSlab                                                                                   $00A3A8
;
; Sets the bits of one horizontal run by XOR, which fills a mask that
; started at zero. D3 is the first pixel and D4 is the pixel after the
; last. BitMask keeps D3 and the pixels to its right. LeftMask keeps the
; pixels before D4. A run inside one word uses both masks together.
;
; In:    D3.W  the first pixel, from the start of the buffer
;        D4.W  the pixel after the last
;        A0    the buffer
; Out:   those bits flipped
; Uses:  D0, D3-D6, A0
; Apple: QuickDraw 1984: Stretch.a
;---------------------------------------------------------------------------------------------------
XorSlab:
        MOVE.W    D3,D0
        JSR       BitMask(PC)
        MOVE.W    D0,D5                         ; the left edge, inclusive
        MOVE.W    D4,D0
        JSR       LeftMask(PC)
        MOVE.W    D0,D6                         ; the right edge, exclusive
        ASR.W     #4,D3                         ; word of the first pixel
        ADDA.W    D3,A0
        ADDA.W    D3,A0
        ASR.W     #4,D4
        SUB.W     D3,D4                         ; words from the first to the last
        BGT.S     XORSLAB_NOTIN1
        AND.W     D5,D6                         ; the run is inside one word
        EOR.W     D6,(A0)
        RTS
XORSLAB_NOTIN1:
        EOR.W     D5,(A0)+
        BRA.S     XORSLAB_INVLONG_CONT
XORSLAB_INVLONG:
        NOT.L     (A0)+                         ; a whole long, all 32 pixels
XORSLAB_INVLONG_CONT:
        SUBQ.W    #2,D4                         ; the count is in words, and this steps by two
        BGT.S     XORSLAB_INVLONG
        BLT.S     XORSLAB_ENDWORD               ; an odd word is the right edge, not a full word
        NOT.W     (A0)+
XORSLAB_ENDWORD:
        EOR.W     D6,(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; STRETCH_ROW                                                                               $00A3DC
;
; Stretches one row from the source buffer to the destination buffer.
; Equal widths copy longs. A source that is three times as wide packs
; three bytes into one. A destination that is twice as wide turns each
; bit into two. Any other ratio walks the bits. The error starts at
; minus half the source width, adds the destination width for each
; source bit, and subtracts the source width for each bit it emits. A
; 1 survives until it is emitted, so shrinking ORs the bits it joins.
;
; The high bit of the source long is a sentinel. When it shifts out and
; the long is empty, the next long is loaded. The same sentinel in D1
; marks 32 bits of output.
;
; In:    8(A6)   source width. Zero returns
;        $A(A6)  destination width. Zero returns
;        $C(A6)  longs in the destination buffer, minus 1
;        $E(A6)  the destination buffer
;        $12(A6) the source buffer
; Out:   the stretched row. The arguments are removed
; Uses:  D0-D7, A0-A4 are restored
; Apple: QuickDraw 1984: Stretch.a
;---------------------------------------------------------------------------------------------------
STRETCH_ROW:
        LINK.W    A6,#0
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.W    $A(A6),D3                     ; destination width
        BEQ.W     STRETCH_ROW_EXIT
        MOVE.W    8(A6),D4                      ; source width
        BEQ.W     STRETCH_ROW_EXIT
        MOVEA.L   $12(A6),A0
        MOVEA.L   $E(A6),A1
        MOVE.W    $C(A6),D0
        ADDQ.W    #1,D0
        LSL.W     #2,D0                         ; bytes in the destination buffer
        MOVEA.L   A1,A3
        ADDA.W    D0,A3                         ; the first byte past that buffer
        MOVE.W    D3,D0
        SUB.W     D4,D0                         ; destination width minus source width
        BNE.S     STRETCH_SCALE
STRETCH_COPY:
        MOVE.L    (A0)+,(A1)+                   ; eight bytes at a time
        MOVE.L    (A0)+,(A1)+
        CMPA.L    A3,A1
        BCS.S     STRETCH_COPY
        BRA.W     STRETCH_ROW_EXIT
STRETCH_SCALE:
        BGT.W     STRETCH_GROW                  ; the destination is wider
        ADD.W     D3,D0
        ADD.W     D3,D0                         ; 3 times the destination, minus the source
        BEQ.S     STRETCH_SHRINK_INIT           ; the source is three times as wide
        BRA.W     STRETCH_GENGROW
STRETCH_SHRINK_INIT:
        MOVE.L    #$E0000000,D7                 ; each add tests the next three bits
STRETCH_SHRINK_NEXT:
        MOVE.B    (A0)+,D0                      ; 24 source bits
        LSL.L     #$8,D0
        MOVE.B    (A0)+,D0
        LSL.L     #$8,D0
        MOVE.B    (A0)+,D0
        LSL.L     #$8,D0
        MOVEQ     #7,D2                         ; eight output bits
STRETCH_SHRINK_INNER:
        ADD.L     D7,D0
        ADDX.W    D1,D1                         ; the carry is the output bit
        LSL.L     #$3,D0
        DBF       D2,STRETCH_SHRINK_INNER
        MOVE.B    D1,(A1)+
        CMPA.L    A3,A1
        BCS.S     STRETCH_SHRINK_NEXT
        BRA.W     STRETCH_ROW_EXIT
STRETCH_GROW:
        SUB.W     D4,D0                         ; destination minus twice the source
        BEQ.W     QRTR2_LOOP_2                  ; exactly twice as wide
        BRA.W     STRETCH_GENGROW
QRTR2_LOOP_2:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1
        MOVE.B    NIBBLE_DOUBLE_TBL(PC,D1.W),(A1)+
        ANDI.W    #$000F,D0
        MOVE.B    NIBBLE_DOUBLE_TBL(PC,D0.W),(A1)+
        CMPA.L    A3,A1
        BCS.S     QRTR2_LOOP_2
        BRA.W     STRETCH_ROW_EXIT
NIBBLE_DOUBLE_TBL:
        DC.W      $0003,$0C0F                   ; each bit of a nibble becomes two bits
        DC.B      '03<?'
        DC.W      $C0C3,$CCCF,$F0F3,$FCFF
STRETCH_GENGROW:
        MOVE.L    #$80000000,D0                 ; the sentinel in the source long
        MOVEQ     #1,D1                         ; the sentinel in the output long
        MOVE.W    D4,D2
        LSR.W     #1,D2
        NEG.W     D2                            ; the error starts at minus half the source
STRETCH_GENGROW_2:
        ADD.L     D0,D0                         ; the next source bit, into the carry
        BCC.S     STRETCH_GENGROW_3             ; the bit is 0
        BNE.S     STRETCH_GENGROW_NO            ; the bit is 1, and bits remain
        MOVE.L    (A0)+,D0                      ; the sentinel shifted out: next long
        ADDX.L    D0,D0                         ; keep the bit that just left
        BCS.S     STRETCH_GENGROW_NO
STRETCH_GENGROW_3:
        ADD.W     D3,D2                         ; a 0. Add the destination width
        BLT.S     STRETCH_GENGROW_2             ; not time to emit
        CLR.W     D5                            ; emit a 0
        BRA.S     STRETCH_GENGROW_5
STRETCH_GENGROW_4:
        ADD.L     D0,D0                         ; still inside a 1: take another source bit
        BNE.S     STRETCH_GENGROW_NO
        MOVE.L    (A0)+,D0
        ADDX.L    D0,D0
STRETCH_GENGROW_NO:
        ADD.W     D3,D2
        BLT.S     STRETCH_GENGROW_4             ; a 1 waits here until it is emitted
        MOVEQ     #1,D5                         ; emit a 1
STRETCH_GENGROW_5:
        ADD.L     D1,D1
        BCC.S     STRETCH_GENGROW_6             ; the output long is not full
        ADD.W     D5,D1
        MOVE.L    D1,(A1)+                      ; 32 bits
        CMPA.L    A3,A1
        BCC.W     STRETCH_ROW_EXIT
        MOVEQ     #1,D1
        BRA.S     STRETCH_GENGROW_7
STRETCH_GENGROW_6:
        ADD.W     D5,D1                         ; the new bit goes in at the bottom
STRETCH_GENGROW_7:
        SUB.W     D4,D2                         ; one output bit: subtract the source width
        BGT.S     STRETCH_GENGROW_5             ; this source bit covers another output bit
        BRA.S     STRETCH_GENGROW_2
STRETCH_ROW_EXIT:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP                     ; two widths, the long count, two buffers
        JMP       (A0)
