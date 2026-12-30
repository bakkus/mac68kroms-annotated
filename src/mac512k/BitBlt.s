; BitBlt.s
; Copies a rectangle of pixels, or fills it with a pattern
; $007342-$0076E0
;
; BitBlt fills or copies one rectangle. It clips nothing and does not hide
; the cursor: RgnBlt does that, and RgnBlt is the only caller. The size comes
; from the destination rectangle. From the source rectangle, only the top
; left corner is used.
;
; The transfer mode has three parts. Bits 0 and 1 select the operation:
; 0 copy, 1 or, 2 xor, 3 bic. Bit 2 inverts the source or the pattern first.
; Bit 3 uses the pattern in place of the source bitmap. D7 is all ones or
; zero, and a source loop exclusive-ors the source with it. PatExpand inverts
; a pattern once, before the first row.
;
; The rectangles are in the local coordinates of their bitmaps. The code
; subtracts the top left of bounds and multiplies the row by rowBytes. A
; destination word starts on a word. The source can sit elsewhere in its
; word, so a loop reads a long at -2(A4), shifts it right by 0 to 15, and
; keeps the low word. Nothing here compares the source rectangle with the
; bounds of its bitmap.
;
; If both bitmaps have the same baseAddr, the copy must read each source word
; before it writes there. A copy that moves down starts at the bottom row. A
; copy that moves right along the same rows starts each row at its right end.
; The test compares only baseAddr. Two bitmaps with different base addresses
; and the same memory can destroy a source word before it is read.
;
; END8 and LEFT0 are the fast loops: srcCopy, no shift, and at least two
; words. Every other mode uses MODETAB. A one-word row enters at the masked
; tail of the same loop. notSrcCopy does not use the fast loops, because the
; invert has to happen on every word.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, CopyBits
; Apple: QuickDraw 1984: BitBlt.a

;---------------------------------------------------------------------------------------------------
; BitBlt                                                                                    $007342
;
; The first part calculates the addresses, the shift, the masks of the first
; and last words, and the loop for the mode. Each loop does one row and jumps
; to NXTSRC or NXTSRC_NEXT. WORD8 does every row of a one-word patCopy and
; jumps to GOHOME.
;
;     D3   +2 to the right, or -2 to the left
;     D4   mask of the first word
;     D5   mask of the last word
;     D6   the shift, or the pattern long for this row
;     D7   all ones to invert a source, or the pattern-row index
;     D1   mask of the current word
;     D2   words still to do after this one
;     A1   the loop
;     A4   the source word
;     A5   the destination word
;
; The row count is at -$52(A6). The source and destination addresses for the
; current row are at -$4C(A6) and -$50(A6). The word count is at -$54(A6):
; zero means the rectangle fits in one word.
;
; PROCEDURE BitBlt(srcBits, dstBits: BitMap; srcRect, dstRect: Rect;
;                  mode: INTEGER; pat: Pattern)
;
; In:    bbSrcBits(A6)  the source BitMap
;        bbDstBits(A6)  the destination BitMap
;        bbSrcRect(A6)  the source rectangle
;        bbDstRect(A6)  the destination rectangle
;        bbMode(A6)     the transfer mode, 0 to 15
;        bbPat(A6)      the pattern
;        (A5)           the address of thePort. PatExpand needs it
; Out:   the six arguments are removed
; Uses:  A0. D0-D7 and A1-A5 are restored
; Apple: QuickDraw 1984: BitBlt.a
;---------------------------------------------------------------------------------------------------
BitBlt:
        LINK.W    A6,#-$58                      ; locals through the saved A5
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    A5,-$58(A6)                   ; PatExpand needs this A5
        MOVEA.L   bbSrcRect(A6),A2
        MOVEA.L   bbDstRect(A6),A3
        MOVEA.L   bbSrcBits(A6),A4
        MOVEA.L   bbDstBits(A6),A5
        MOVE.W    bottom(A3),D0
        SUB.W     top(A3),D0
        BLE.W     GOHOME                        ; no rows
        MOVE.W    D0,-$52(A6)                   ; the row count
        MOVEQ     #2,D3                         ; one word to the right
        MOVE.W    top(A2),D0
        SUB.W     bounds+top(A4),D0
        MOVE.W    D0,-bbSrcV(A6)                ; source row, from the top of its bitmap
        MOVE.W    top(A3),D0
        SUB.W     bounds+top(A5),D0
        MOVE.W    D0,-bbDstV(A6)
        MOVE.W    rowBytes(A4),-bbSrcRow(A6)
        MOVE.W    rowBytes(A5),-bbDstRow(A6)
        CLR.W     D7                            ; do not invert
        MOVE.W    bbMode(A6),D0
        BTST.B    #2,D0
        BEQ.S     MODEOK
        NOT.W     D7                            ; invert: D7.B is $FF for PatExpand too
MODEOK:
        BTST.B    #3,D0
        BEQ.S     DIREC                         ; a source mode
        MOVE.W    bounds+left(A5),D2            ; horizontal phase of the pattern
        MOVEA.L   bbPat(A6),A0
        LEA       -bbExPat(A6),A1               ; 16 longs, one for each row
        MOVEA.L   -$58(A6),A5
        JSR       PatExpand(PC)
        MOVEA.L   bbDstBits(A6),A5
        MOVEQ     #15,D7
        AND.W     top(A3),D7                    ; the row is the vertical coordinate modulo 16
        LSL.W     #2,D7
        MOVE.L    -bbExPat(A6,D7.W),D6
        BRA.S     GETSRC_CONT                   ; no source address, and no shift
DIREC:
        MOVE.L    baseAddr(A4),D0
        CMP.L     baseAddr(A5),D0
        BNE.S     GETSRC                        ; different bitmaps
        MOVE.W    -bbSrcV(A6),D0
        CMP.W     -bbDstV(A6),D0
        BGT.S     GETSRC                        ; the copy moves up: top to bottom is safe
        BLT.S     UPSIDE                        ; the copy moves down
        MOVE.W    left(A2),D0
        SUB.W     bounds+left(A4),D0
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        CMP.W     D1,D0
        BGE.S     GETSRC                        ; the copy moves left, or not at all
        NEG.W     D3                            ; the copy moves right: start at the right end
        BRA.S     GETSRC
UPSIDE:
        MOVE.W    -$52(A6),D0
        SUBQ.W    #1,D0                         ; the last row
        ADD.W     D0,-bbSrcV(A6)
        ADD.W     D0,-bbDstV(A6)
        NEG.W     -bbSrcRow(A6)
        NEG.W     -bbDstRow(A6)
GETSRC:
        MOVE.W    left(A3),D6
        SUB.W     bounds+left(A5),D6
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A4),D1
        SUB.W     D1,D6
        ANDI.W    #$000F,D6                     ; pixels the source must shift right
        MOVE.W    -bbSrcV(A6),D0
        MULU.W    rowBytes(A4),D0
        MOVEA.L   baseAddr(A4),A4
        ADDA.L    D0,A4
        ADD.W     D6,D1                         ; the word that holds the right-hand source pixels
        ASR.W     #3,D1
        ANDI.W    #$FFFE,D1                     ; an even address
        ADDA.W    D1,A4
        MOVE.L    A4,-$4C(A6)
GETSRC_CONT:
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        MOVE.W    -bbDstV(A6),D0
        MULU.W    rowBytes(A5),D0
        MOVEA.L   baseAddr(A5),A5
        ADDA.L    D0,A5
        MOVE.W    D1,D0
        ASR.W     #4,D1                         ; 16 pixels in a word
        ADD.W     D1,D1
        ADDA.W    D1,A5
        MOVE.L    A5,-$50(A6)
        MOVE.W    D0,D1
        JSR       BitMask(PC)                   ; the first word: this pixel and the pixels to its right
        MOVE.W    D0,D4
        ANDI.W    #$000F,D1                     ; pixels of the word that lie before the rectangle
        MOVE.W    right(A3),D0
        SUB.W     left(A3),D0
        BLE.W     GOHOME                        ; no width
        ADD.W     D1,D0
        MOVE.W    D0,D1
        JSR       LeftMask(PC)                  ; the last word: the pixels to the left of the right edge
        MOVE.W    D0,D5
        ASR.W     #4,D1
        MOVE.W    D1,-$54(A6)                   ; 0: one word. A right edge on a word boundary counts one more
        TST.W     D3
        BPL.S     DIROK
        ADD.W     D1,D1                         ; start at the right-hand word
        ADDA.W    D1,A4
        MOVE.L    A4,-$4C(A6)
        ADDA.W    D1,A5
        MOVE.L    A5,-$50(A6)
        EXG       D4,D5                         ; the first word is now the right-hand one
DIROK:
        MOVE.W    bbMode(A6),D0
        BNE.S     DIROK_NO                      ; not srcCopy. notSrcCopy is not a fast loop
        TST.W     D6
        BNE.S     DIROK_NO                      ; a shift
        TST.W     -$54(A6)
        BLE.S     DIROK_NO                      ; one word
        LEA       END8(PC),A1                   ; srcCopy, no shift, left to right
        TST.W     D3
        BPL.S     ROWLOOP
        LEA       LEFT0(PC),A1                  ; the same copy, right to left
        BRA.S     ROWLOOP
DIROK_NO:
        ANDI.W    #$000B,D0                     ; drop the invert bit
        MOVE.W    D0,D1
        ANDI.W    #3,D0
        ADD.W     D0,D1                         ; twice the slot: 0, 2, 4, 6, then 8, 10, 12, 14
        TST.W     -$54(A6)
        BNE.S     DOMAIN
        ADDI.W    #$0010,D1                     ; one word: the second half of MODETAB
DOMAIN:
        LEA       MODETAB(PC),A1
        DC.W      $D2F1,$1000                   ; ADDA.W 0(A1,D1.W),A1 — the loop for this mode
ROWLOOP:
        MOVE.W    D4,D1
        MOVE.W    -$54(A6),D2
        JMP       (A1)
NXTSRC:
        MOVEA.L   -$4C(A6),A4
        ADDA.W    -bbSrcRow(A6),A4
        MOVE.L    A4,-$4C(A6)
        BRA.S     ROWBOTTOM
NXTSRC_NEXT:
        ADDQ.W    #4,D7                         ; the next pattern row
        ANDI.W    #$003F,D7                     ; after row 15 comes row 0
        MOVE.L    -bbExPat(A6,D7.W),D6
ROWBOTTOM:
        MOVEA.L   -$50(A6),A5
        ADDA.W    -bbDstRow(A6),A5
        MOVE.L    A5,-$50(A6)
        SUBQ.W    #1,-$52(A6)
        BNE.S     ROWLOOP
GOHOME:
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0016,SP                     ; six arguments, 22 bytes
        JMP       (A0)
; MODETAB is eight loops for two or more words, then the same eight for one
; word. The slots are srcCopy, srcOr, srcXor, srcBic, patCopy, patOr, patXor
; and patBic. notSrc and notPat use the same slots: D7 or PatExpand inverts.
; Displacements are from MODETAB. The multi-word entries skip the instruction
; that applies the last-word mask. The one-word entries include it, so both
; edge masks land on the only word.
MODETAB:
        DC.W      $007C,$00A0,$00BE,$00DC,$0126,$015E,$0170,$019C
        DC.W      $007A,$009E,$00BC,$00DA,$00FA,$015C,$0190,$019A
; srcCopy with no shift, right to left. The middle words move by predecrement,
; two longs at a time. D2 counts words after the first. The last word falls
; into END0, and a negative D2 makes END0 stop after that one word.
LEFT0:
        MOVE.W    (A4),D0
        ADDA.W    D3,A4
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1                       ; destination pixels that stay
        OR.W      D1,D0
        MOVE.W    D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1                        ; no mask on the middle words
        SUBQ.W    #1,D2
        BEQ.S     END0                          ; only the last word is left
        SUBA.W    D3,A4                         ; predecrement addresses the next word
        SUBA.W    D3,A5
        LSR.W     #1,D2                         ; longs, and the carry is one leftover word
        BCC.S     LONE0
        MOVE.W    -(A4),-(A5)
        SUBQ.W    #1,D2
        BRA.S     LMORE0
LTWO0:
        MOVE.L    -(A4),-(A5)
LONE0:
        MOVE.L    -(A4),-(A5)
        SUBQ.W    #2,D2
LMORE0:
        BGT.S     LTWO0
        BEQ.S     LONE0
        ADDA.W    D3,A4
        ADDA.W    D3,A5
        BRA.S     END0
; srcCopy with no shift, left to right. The last word still goes through
; MAIN0, which is a shift of zero here.
END8:
        MOVE.W    (A4)+,D0
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     END0
        LSR.W     #1,D2
        BCC.S     END8_CONT_2
        MOVE.W    (A4)+,(A5)+
        SUBQ.W    #1,D2
        BRA.S     END8_CONT_3
END8_CONT:
        MOVE.L    (A4)+,(A5)+
END8_CONT_2:
        MOVE.L    (A4)+,(A5)+
        SUBQ.W    #2,D2
END8_CONT_3:
        BGT.S     END8_CONT
        BEQ.S     END8_CONT_2
; srcCopy and notSrcCopy. One long from two source words, shifted, replaces
; the masked part of one destination word. END0 is the one-word entry and
; the last word of a longer row.
END0:
        AND.W     D5,D1
MAIN0:
        MOVE.L    -2(A4),D0
        ADDA.W    D3,A4
        LSR.L     D6,D0
        EOR.W     D7,D0                         ; notSrcCopy
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     MAIN0                         ; more full words
        BEQ.S     END0                          ; the last word
        BRA.W     NXTSRC
; srcOr and notSrcOr. The source bits are set in the destination.
END1:
        AND.W     D5,D1
END1_LOOP:
        MOVE.L    -2(A4),D0
        ADDA.W    D3,A4
        LSR.L     D6,D0
        EOR.W     D7,D0
        AND.W     D1,D0
        OR.W      D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     END1_LOOP
        BEQ.S     END1
        BRA.W     NXTSRC
; srcXor and notSrcXor.
END2:
        AND.W     D5,D1
END2_LOOP:
        MOVE.L    -2(A4),D0
        ADDA.W    D3,A4
        LSR.L     D6,D0
        EOR.W     D7,D0
        AND.W     D1,D0
        EOR.W     D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     END2_LOOP
        BEQ.S     END2
        BRA.W     NXTSRC
; srcBic and notSrcBic. Destination bits clear where the source is 1.
END3:
        AND.W     D5,D1
END3_LOOP:
        MOVE.L    -2(A4),D0
        ADDA.W    D3,A4
        LSR.L     D6,D0
        EOR.W     D7,D0
        AND.W     D1,D0
        NOT.W     D0
        AND.W     D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     END3_LOOP
        BEQ.S     END3
        BRA.W     NXTSRC
; patCopy of one word, for every row. D3 is borrowed as the destination
; row bytes. The loop exits to GOHOME, so the row loop never runs.
; The instruction after BRA.W GOHOME is the multi-word patCopy entry from
; MODETAB. It is not a fall-through.
WORD8:
        AND.W     D5,D1                         ; both edges on the one word
        MOVE.W    D1,D5
        NOT.W     D5                            ; pixels that stay
        MOVE.W    -bbDstRow(A6),D3
        MOVE.W    -$52(A6),D2                   ; every row
WORD8A:
        AND.W     D1,D6
        MOVE.W    (A5),D0
        AND.W     D5,D0
        OR.W      D6,D0
        MOVE.W    D0,(A5)
        ADDA.W    D3,A5
        ADDQ.W    #4,D7
        ANDI.W    #$003F,D7
        MOVE.W    -bbExPat(A6,D7.W),D6          ; one word of the next pattern row
        SUBQ.W    #1,D2
        BNE.S     WORD8A
        BRA.W     GOHOME
        MOVE.W    D6,D0                         ; patCopy, two or more words
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     WORD8_CONT_4                  ; only the last word is left
        LSR.W     #1,D2
        BCC.S     WORD8_CONT_2
        MOVE.W    D6,(A5)+
        SUBQ.W    #1,D2
        BRA.S     WORD8_CONT_3
WORD8_CONT:
        MOVE.L    D6,(A5)+
WORD8_CONT_2:
        MOVE.L    D6,(A5)+
        SUBQ.W    #2,D2
WORD8_CONT_3:
        BGT.S     WORD8_CONT
        BEQ.S     WORD8_CONT_2
WORD8_CONT_4:
        AND.W     D5,D1
        AND.W     D1,D6
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D6
        MOVE.W    D6,(A5)+
        BRA.W     NXTSRC_NEXT
; patOr. WORD8_CONT_5 is the one-word entry. MAIN9 is the multi-word entry.
WORD8_CONT_5:
        AND.W     D5,D1
MAIN9:
        MOVE.W    D6,D0
        AND.W     D1,D0
        OR.W      D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     MAIN9
        BEQ.S     WORD8_CONT_5
        BRA.W     NXTSRC_NEXT
        MOVE.W    D6,D0                         ; patXor, two or more words
        AND.W     D1,D0
        EOR.W     D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     MAIN9_CONT_6
        LSR.W     #1,D2                         ; the middle words have no mask
        BCC.S     MAIN9_CONT_4
        EOR.W     D6,(A5)+
        SUBQ.W    #1,D2
        BRA.S     MAIN9_CONT_5
MAIN9_CONT_3:
        EOR.L     D6,(A5)+
MAIN9_CONT_4:
        EOR.L     D6,(A5)+
        SUBQ.W    #2,D2
MAIN9_CONT_5:
        BGT.S     MAIN9_CONT_3
        BEQ.S     MAIN9_CONT_4
; patXor of one word, and the last word of a longer row.
MAIN9_CONT_6:
        AND.W     D5,D1
        AND.W     D1,D6
        EOR.W     D6,(A5)+
        BRA.W     NXTSRC_NEXT
; patBic. A zero in the pattern word clears that destination bit.
END11:
        AND.W     D5,D1
MAIN11:
        MOVE.W    D6,D0
        AND.W     D1,D0
        NOT.W     D0
        AND.W     D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     MAIN11
        BEQ.S     END11
        BRA.W     NXTSRC_NEXT
COPYRIGHT_QD:
        DC.B      'CopyRight 1983 Apple Computer Inc.'
