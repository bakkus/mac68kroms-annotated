; RgnBlt.s
; Copies a rectangle of pixels, or fills it with a pattern, through three regions
; $0076E0-$007C8A
;
; RgnBlt moves a rectangle of pixels, or fills one with a pattern, only where
; the destination bitmap and three regions intersect. Lines, rectangles,
; regions, ScrollRect and StretchBits come through here. BitBlt, which draws
; one rectangle with no clip of its own, is below this file. The transfer
; modes are the same ones BitBlt uses.
;
; First this routine intersects the destination rectangle, the bitmap bounds
; and the three region boxes. An empty result stops, without hiding the
; cursor. Otherwise ShieldCursor hides the cursor when it touches that
; rectangle. A rectangular region is 10 bytes. Subtracting the three sizes
; from 30 leaves zero only when every region is a rectangle, and then BitBlt
; draws the clipped rectangle. Any other region builds a mask for each row.
;
; The mask is a row of long words on the stack, aligned to a word of the
; bitmap. SeekRgn walks each region that is not a rectangle. One such region
; is written straight into the mask. Two or three are combined with AND, and
; the AND is skipped when no region changed on this row. The loops transfer
; 32 pixels at a time. A negative mode hides and shows the cursor and draws
; nothing.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, CopyBits
; Apple: QuickDraw 1984: RgnBlt.a

;---------------------------------------------------------------------------------------------------
; RgnBlt                                                                                    $0076E0
;
; The regions are usually clipRgn, visRgn, and the caller's region, or a wide
; open region when the caller has none.
;
; The frame below A6 is this ROM's layout, which is not the later rbMinRect
; block. -$94(A6) is the intersection. -$8C(A6) is the stack before the
; buffers. -$A0(A6) is the horizontal coordinate of the first mask bit, and
; -$A2(A6) is the number of long words in the mask, minus one. -$AC(A6) and
; -$AE(A6) are the first row and the row where the loop stops. -$B0(A6) is
; +1 or -1, and -$B2(A6) is +4 or -4. The state records of the three regions
; start at -$58(A6), -$70(A6) and -$88(A6).
;
; PROCEDURE RgnBlt(srcBits, dstBits: BitMap; srcRect, dstRect: Rect;
;                  mode: INTEGER; pat: Pattern; rgnA, rgnB, rgnC: RgnHandle)
;
; In:    rbSrcBits(A6), rbDstBits(A6)  the bitmaps
;        rbSrcRect(A6), rbDstRect(A6)  the rectangles
;        rbMode(A6)                    the transfer mode
;        rbPat(A6)                     the pattern
;        rbRgnA(A6), rbRgnB(A6), rbRgnC(A6)  the three regions
;        (A5)                          the address of thePort
; Out:   the arguments are removed
; Uses:  A0. D0-D7 and A1-A5 are restored
; Apple: QuickDraw 1984: RgnBlt.a
;---------------------------------------------------------------------------------------------------
RgnBlt:
        LINK.W    A6,#-$CE
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-$8C(A6)                   ; the mask and the scan buffers go below this
        MOVE.L    A5,-$CC(A6)
        MOVE.W    rbMode(A6),-(SP)
        MOVE.L    rbPat(A6),-(SP)
        JSR       ColorMap(PC)                  ; the mode and the pattern for colrBit
        MOVE.L    (SP)+,rbPat(A6)
        MOVE.W    (SP)+,rbMode(A6)
        MOVEA.L   rbRgnA(A6),A1
        MOVEA.L   (A1),A1                       ; the region, not the handle
        MOVEA.L   rbRgnB(A6),A2
OKRECT:
        MOVEA.L   (A2),A2
        MOVEA.L   rbRgnC(A6),A3
        MOVEA.L   (A3),A3
        MOVEA.L   rbDstRect(A6),A4
        MOVEA.L   rbDstBits(A6),A5
        MOVE.L    A4,-(SP)                      ; the destination rectangle
        PEA       bounds(A5)
        PEA       rgnBBox(A1)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #5,-(SP)
        PEA       -$94(A6)
        JSR       RSect(PC)
        BEQ.W     RGNBLT_GOHOME                 ; the intersection is empty
        PEA       -$94(A6)
        MOVE.L    bounds+topLeft(A5),-(SP)      ; top and left, for ShieldCursor
        MOVEA.L   -$CC(A6),A5
        JSR       ShieldCursor(PC)
        MOVEA.L   rbDstBits(A6),A5
        MOVE.W    #$001E,D0                     ; 10 + 10 + 10, three rectangles
        SUB.W     rgnSize(A1),D0
        SUB.W     rgnSize(A2),D0
        SUB.W     rgnSize(A3),D0
        BNE.S     OKRECT_NO                     ; some region is larger than a rectangle
        MOVEA.L   rbSrcRect(A6),A2
        LEA       -rbSrcRect2(A6),A0
        MOVE.W    -$94(A6),D0                   ; how far the clip moved the top
        SUB.W     top(A4),D0
        ADD.W     top(A2),D0
        MOVE.W    D0,top(A0)
        MOVE.W    -$92(A6),D0                   ; and the left
        SUB.W     left(A4),D0
        ADD.W     left(A2),D0
        MOVE.W    D0,left(A0)                   ; BitBlt uses only this corner
        MOVE.L    rbSrcBits(A6),-(SP)
        MOVE.L    A5,-(SP)
        MOVE.L    A0,-(SP)
        PEA       -$94(A6)
        MOVE.W    rbMode(A6),-(SP)
        MOVE.L    rbPat(A6),-(SP)
        MOVEA.L   -$CC(A6),A5
        JSR       BitBlt(PC)
        BRA.W     RGNBLT_DONE
OKRECT_NO:
        MOVE.W    -$92(A6),D1
        SUB.W     bounds+left(A5),D1
        ANDI.W    #$FFF0,D1                     ; the mask starts on a word of the bitmap
        ADD.W     bounds+left(A5),D1
        MOVE.W    D1,-$A0(A6)
        MOVE.W    -$8E(A6),D0                   ; the right edge of the intersection
        SUB.W     D1,D0
        LSR.W     #5,D0                         ; 32 pixels in a long
        MOVE.W    D0,-$A2(A6)                   ; DBF count: one less than the longs allocated
RGNBLT_CLRMASK:
        CLR.L     -(SP)
        DBF       D0,RGNBLT_CLRMASK
        MOVE.L    SP,-rbMaskBuf(A6)
        MOVE.W    #$8001,-$4A(A6)               ; thisV of a rectangle: no row changes
        MOVE.W    #$8001,-$62(A6)
        MOVE.W    #$8001,-$7A(A6)
        MOVE.W    #$7FFF,-$48(A6)               ; nextV
        MOVE.W    #$7FFF,-$60(A6)
        MOVE.W    #$7FFF,-$78(A6)
        CLR.W     -rbRectFlag(A6)
        CMPI.W    #rgnData,rgnSize(A1)
        BEQ.S     RGNBLT_CLRMASK_CONT_2         ; region A is a rectangle
        ADDQ.W    #2,-rbRectFlag(A6)
        MOVEA.L   A1,A0
        LEA       -$58(A6),A1                   ; state record of region A
        MOVE.W    -$92(A6),D0                   ; left and right limits of the mask
        MOVE.W    -$8E(A6),D1
        MOVE.W    -$A0(A6),D2                   ; coordinate of the first mask bit
        JSR       InitRgn(PC)                  ; its scan buffer stays on the stack
RGNBLT_CLRMASK_CONT_2:
        CMPI.W    #rgnData,rgnSize(A2)
        BEQ.S     RGNBLT_CLRMASK_CONT_3
        ADDQ.W    #4,-rbRectFlag(A6)
        MOVEA.L   A2,A0
        LEA       -$70(A6),A1                   ; state record of region B
        MOVE.W    -$92(A6),D0
        MOVE.W    -$8E(A6),D1
        MOVE.W    -$A0(A6),D2
        JSR       InitRgn(PC)
RGNBLT_CLRMASK_CONT_3:
        CMPI.W    #rgnData,rgnSize(A3)
        BEQ.S     RGNBLT_CLRMASK_CONT_4
        ADDQ.W    #8,-rbRectFlag(A6)
        MOVEA.L   A3,A0
        LEA       -$88(A6),A1                   ; state record of region C
        MOVE.W    -$92(A6),D0
        MOVE.W    -$8E(A6),D1
        MOVE.W    -$A0(A6),D2
        JSR       InitRgn(PC)
RGNBLT_CLRMASK_CONT_4:
        CMPI.W    #2,-rbRectFlag(A6)
        BNE.S     RGNBLT_CLRMASK_CONT_5
        MOVE.L    -rbMaskBuf(A6),-$50(A6)       ; only A: SeekRgn writes the mask itself
        BRA.S     RGNBLT_CLRMASK_NO_4
RGNBLT_CLRMASK_CONT_5:
        CMPI.W    #4,-rbRectFlag(A6)
        BNE.S     RGNBLT_CLRMASK_NO_3
        MOVE.L    -rbMaskBuf(A6),-$68(A6)       ; only B
        BRA.S     RGNBLT_CLRMASK_NO_4
RGNBLT_CLRMASK_NO_3:
        CMPI.W    #8,-rbRectFlag(A6)
        BNE.S     RGNBLT_CLRMASK_NO_4
        MOVE.L    -rbMaskBuf(A6),-$80(A6)       ; only C
RGNBLT_CLRMASK_NO_4:
        MOVE.W    -$94(A6),-$AC(A6)             ; start at the top and go down
        MOVE.W    -$90(A6),-$AE(A6)             ; stop at the bottom
        MOVE.W    #1,-$B0(A6)
        MOVE.W    #4,-$B2(A6)                   ; one long to the right
        MOVE.W    rowBytes(A5),D0
        EXT.L     D0
        MOVE.L    D0,-$BA(A6)
        MOVE.L    -rbMaskBuf(A6),-$9E(A6)
        CLR.L     D7                            ; do not invert
        MOVE.W    rbMode(A6),D2
        BMI.W     RGNBLT_DONE                   ; a negative mode draws nothing
        BCLR.B    #2,D2
        BEQ.S     RGNBLT_CLRMASK_NO_5
        NOT.L     D7                            ; invert all 32 pixels
RGNBLT_CLRMASK_NO_5:
        ANDI.W    #$000F,D2                     ; 0 to 3, or 8 to 11
        MOVEQ     #3,D0
        AND.W     D2,D0
        ADD.W     D0,D2                         ; twice the slot in the mode table
        LEA       ABCDONE_MODE_TBL(PC),A0
        ADDA.W    0(A0,D2.W),A0
        MOVE.L    A0,-$C0(A6)
        BTST.B    #3,D2                         ; bit 3 is still the pattern bit
        BEQ.S     RGNBLT_CLRMASK_NO_6
        MOVE.W    bounds+left(A5),D2
        MOVEA.L   rbPat(A6),A0
        LEA       -rbExPat(A6),A1
        MOVEA.L   -$CC(A6),A5
        JSR       PatExpand(PC)                 ; D7.B inverts the pattern once
        MOVEA.L   rbDstBits(A6),A5
        MOVEQ     #15,D7
        AND.W     -$94(A6),D7                   ; the row is the top modulo 16
        LSL.W     #2,D7
        MOVE.L    -rbExPat(A6,D7.W),D6
        BRA.W     RGNBLT_GETDST
RGNBLT_CLRMASK_NO_6:
        MOVEA.L   rbSrcRect(A6),A2
        MOVEA.L   rbSrcBits(A6),A3
        MOVE.W    rowBytes(A3),D0
        EXT.L     D0
        MOVE.L    D0,-$B6(A6)
        MOVE.L    baseAddr(A3),D0
        CMP.L     baseAddr(A5),D0
        BNE.S     RGNBLT_SRCOK                  ; different bitmaps
        MOVE.W    top(A4),D0
        SUB.W     bounds+top(A5),D0
        MOVE.W    top(A2),D1
        SUB.W     bounds+top(A5),D1             ; the same top, so this is dstTop - srcTop
        SUB.W     D1,D0
        BLT.S     RGNBLT_SRCOK                  ; the copy moves up
        BGT.S     RGNBLT_CLRMASK_NO_7           ; the copy moves down
        MOVE.W    left(A4),D0
        SUB.W     bounds+left(A5),D0
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A3),D1
        SUB.W     D1,D0
        BLE.S     RGNBLT_SRCOK                  ; the copy moves left, or not at all
        NEG.W     -$B2(A6)                      ; the copy moves right: start at the right end
        BRA.S     RGNBLT_SRCOK
RGNBLT_CLRMASK_NO_7:
        NEG.W     -$B0(A6)                      ; step up
        NEG.L     -$B6(A6)
        NEG.L     -$BA(A6)
        MOVE.W    -$90(A6),-$AC(A6)
        SUBQ.W    #1,-$AC(A6)                   ; the bottom edge is not a row
        MOVE.W    -$94(A6),-$AE(A6)
        SUBQ.W    #1,-$AE(A6)                   ; stop once the top row has been drawn
RGNBLT_SRCOK:
        MOVE.W    left(A4),D6
        SUB.W     bounds+left(A5),D6
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A3),D1
        SUB.W     D1,D6
        ANDI.W    #$000F,D6                     ; pixels the source shifts right
        MOVE.W    -$AC(A6),D0
        SUB.W     top(A4),D0                    ; the same row, in source coordinates
        ADD.W     top(A2),D0
        SUB.W     bounds+top(A3),D0
        MULU.W    rowBytes(A3),D0
        MOVEA.L   baseAddr(A3),A0
        ADDA.L    D0,A0
        MOVE.W    -$92(A6),D0
        SUB.W     left(A4),D0
        ADD.W     left(A2),D0
        SUB.W     bounds+left(A3),D0
        ADD.W     D6,D0                         ; the long that holds the right-hand pixels
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-$AA(A6)
RGNBLT_GETDST:
        MOVE.W    -$AC(A6),D0
        SUB.W     bounds+top(A5),D0
        MULU.W    rowBytes(A5),D0
        MOVEA.L   baseAddr(A5),A0
        ADDA.L    D0,A0
        MOVE.W    -$92(A6),D0
        SUB.W     bounds+left(A5),D0
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-rbDstAddr(A6)
        TST.W     -$B2(A6)
        BPL.S     RGNBLT_GETDST_NO              ; left to right
        MOVE.W    -$A2(A6),D0
        ASL.W     #2,D0                         ; point at the last long, not past it
        EXT.L     D0
        ADD.L     D0,-rbDstAddr(A6)
        ADD.L     D0,-$AA(A6)
        ADD.L     D0,-$9E(A6)
RGNBLT_GETDST_NO:
        MOVE.W    -$AC(A6),-$BC(A6)             ; the row being drawn
RGNBLT_NXTMASK:
        JSR       RGNBLT_GOHOME_CONT(PC)        ; the mask for this row
        MOVEA.L   -$AA(A6),A3                   ; source long
        MOVEA.L   -rbDstAddr(A6),A5
        MOVEA.L   -$9E(A6),A4                   ; mask long
        MOVE.W    -$A2(A6),D2
        MOVEA.L   -$C0(A6),A2
        JMP       (A2)
RGNBLT_NXTMASK_NEXT:
        MOVE.L    -$B6(A6),D0                   ; source modes: the next source row
        ADD.L     D0,-$AA(A6)
        BRA.S     BUMPV
RGNBLT_NXTMASK_NEXT_2:
        ADDQ.W    #4,D7                         ; pattern modes: the next pattern row
        ANDI.W    #$003F,D7
        MOVE.L    -rbExPat(A6,D7.W),D6
BUMPV:
        MOVE.L    -$BA(A6),D0
        ADD.L     D0,-rbDstAddr(A6)
        MOVE.W    -$BC(A6),D0
        ADD.W     -$B0(A6),D0
        MOVE.W    D0,-$BC(A6)
        CMP.W     -$AE(A6),D0
        BNE.S     RGNBLT_NXTMASK
RGNBLT_DONE:
        MOVEA.L   -$CC(A6),A5
        JSR       ShowCursor(PC)                ; the match for ShieldCursor
RGNBLT_GOHOME:
        MOVEA.L   -$8C(A6),SP                   ; drop the mask and the scan buffers
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #rbParams,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RGNBLT_GOHOME_CONT                                                                        $007A4E
;
; Builds the mask for the current row. SeekRgn returns D1 = 0 when the row is
; unchanged and the old scan is still right. A rectangle takes no part in the
; mask: its edges are already in the intersection. The word at -$CE(A6) collects
; those D1 results. The case word is a displacement from the table, and the
; flag in rbRectFlag is 0, 2, 4, 6, 8, 10, 12 or 14.
;
; In:    -$BC(A6)  the row. -rbRectFlag(A6)  which regions are not rectangles
; Out:   the mask at -rbMaskBuf(A6)
; Uses:  D0, D1, A0-A3
; Apple: QuickDraw 1984: RgnBlt.a
;---------------------------------------------------------------------------------------------------
RGNBLT_GOHOME_CONT:
        MOVE.W    -rbRectFlag(A6),D0
        MOVE.W    RGNBLT_GOHOME_CONT_2(PC,D0.W),D0
        JMP       RGNBLT_GOHOME_CONT_2(PC,D0.W)
RGNBLT_GOHOME_CONT_2:
        DC.W      $FFE2,$0010,$001E,$003A,$002C,$0074,$00AE,$00E8
; flag 0 jumps to RGNBLT_GOHOME and is not used: three rectangles call BitBlt.
; Then only A, only B, A and B, only C, A and C, B and C, and all three.
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1                   ; only region A
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$70(A6),A1                   ; only region B
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$88(A6),A1                   ; only region C
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1                   ; regions A and B
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$70(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     ABLOOP_DONE                   ; neither scan changed
        MOVEA.L   -$50(A6),A0                   ; scan buffer of A
        MOVEA.L   -$68(A6),A1
        MOVEA.L   -rbMaskBuf(A6),A2
        MOVE.W    -$A2(A6),D1
ABLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,ABLOOP
ABLOOP_DONE:
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1                   ; regions A and C
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     ACLOOP_DONE
        MOVEA.L   -$50(A6),A0
        MOVEA.L   -$80(A6),A1                   ; scan buffer of C
        MOVEA.L   -rbMaskBuf(A6),A2
        MOVE.W    -$A2(A6),D1
ACLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,ACLOOP
ACLOOP_DONE:
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$70(A6),A1                   ; regions B and C
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     BCLOOP_DONE
        MOVEA.L   -$68(A6),A0
        MOVEA.L   -$80(A6),A1
        MOVEA.L   -rbMaskBuf(A6),A2
        MOVE.W    -$A2(A6),D1
BCLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,BCLOOP
BCLOOP_DONE:
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1                   ; regions A, B and C
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$70(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     ABCLOOP_CONT
        MOVEA.L   -$50(A6),A0
        MOVEA.L   -$68(A6),A1
        MOVEA.L   -$80(A6),A2
        MOVEA.L   -rbMaskBuf(A6),A3
        MOVE.W    -$A2(A6),D1
ABCLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,ABCLOOP
ABCLOOP_CONT:
        RTS
; One row, 32 pixels at a time. A3 is the source, A4 the mask and A5 the
; destination. D2 counts long words minus one. A source loop shifts D6 and
; exclusive-ors D7, then steps by -$B2(A6). A pattern loop uses D6 as 32
; pixels and always steps to the right. The slots are srcCopy, srcOr, srcXor,
; srcBic, patCopy, patOr, patXor and patBic.
ABCDONE_MODE_TBL:
        DC.W      $0010,$0040,$0068,$0090,$00BA,$00D0,$00DE,$00EC
ABCDONE_LOOP:
        MOVE.L    -2(A3),D0                     ; 16 pixels before the source pointer
        LSR.L     D6,D0
        SWAP      D0                            ; those pixels move to the high word
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; 32 source pixels, aligned to the destination
        EOR.L     D7,D0
        MOVE.L    (A4),D1
        ADDA.W    -$B2(A6),A4
        AND.L     D1,D0                         ; source where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_2:
        MOVE.L    -2(A3),D0                     ; srcOr: set bits where the source and the mask are 1
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A4),D0
        ADDA.W    -$B2(A6),A4
        OR.L      D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP_2
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_3:
        MOVE.L    -2(A3),D0                     ; srcXor
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A4),D0
        ADDA.W    -$B2(A6),A4
        EOR.L     D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP_3
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_4:
        MOVE.L    -2(A3),D0                     ; srcBic: a 1 clears that destination bit
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A4),D0
        ADDA.W    -$B2(A6),A4
        NOT.L     D0
        AND.L     D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP_4
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_5:
        MOVE.L    D6,D0                         ; patCopy
        MOVE.L    (A4)+,D1
        AND.L     D1,D0
        NOT.L     D1
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,ABCDONE_LOOP_5
        BRA.W     RGNBLT_NXTMASK_NEXT_2
ABCDONE_LOOP_6:
        MOVE.L    D6,D0                         ; patOr
        AND.L     (A4)+,D0
        OR.L      D0,(A5)+
        DBF       D2,ABCDONE_LOOP_6
        BRA.W     RGNBLT_NXTMASK_NEXT_2
ABCDONE_LOOP_7:
        MOVE.L    D6,D0                         ; patXor
        AND.L     (A4)+,D0
        EOR.L     D0,(A5)+
        DBF       D2,ABCDONE_LOOP_7
        BRA.W     RGNBLT_NXTMASK_NEXT_2
ABCDONE_LOOP_8:
        MOVE.L    D6,D0                         ; patBic
        AND.L     (A4)+,D0
        NOT.L     D0
        AND.L     D0,(A5)+
        DBF       D2,ABCDONE_LOOP_8
        BRA.W     RGNBLT_NXTMASK_NEXT_2
