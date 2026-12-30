; XorSlab.s
; Inverts the pixels from a left to a right coordinate in one row of a buffer
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; XorSlab
;
; Inverts the pixels from a left to a right coordinate in one row of a buffer. A row of a region is
; a list of coordinates. If the routine inverts between each pair of them, the pixels in the region
; become 1.
;
; In:    A0.L  the start of the row, pixel 0 is the high bit of its first word
;        D3.W  the left coordinate
;        D4.W  the right coordinate, this pixel does not change
; Out:   the row
; Uses:  D0, D1, D3-D6, A0
; Apple: QuickDraw/Classic/Util.m.a:593-652
;---------------------------------------------------------------------------------------------------
XorSlab:
        MOVE.L    A0,D1                         ; keep the start of the row
        LEA       MASKTAB(PC),A0
        MOVEQ     #$F,D0
        MOVE.W    D3,D5
        AND.W     D0,D5
        ADD.W     D5,D5
        MOVE.W    0(A0,D5.W),D5                 ; the pixels to the left of the left coordinate
        NOT.W     D5                            ; D5 = the left mask
        MOVE.W    D4,D6
        AND.W     D0,D6
        ADD.W     D6,D6
        MOVE.W    0(A0,D6.W),D6                 ; D6 = the right mask
        MOVEA.L   D1,A0
        ASR.W     #4,D3                         ; the number of the first word
        ADDA.W    D3,A0
        ADDA.W    D3,A0
        ASR.W     #4,D4
        SUB.W     D3,D4                         ; D4 = the words from the first to the last, 1 too many if D6 = 0
        BGT.S     XorSlab.NOTIN1                ; more than one word
        ; The first and the last pixel are in one word: use the pixels that are in the two masks.
        AND.W     D5,D6
        EOR.W     D6,(A0)
        RTS                                     ; also writes a word with no change, if the mask is 0
XorSlab.NOTIN1:
        EOR.W     D5,(A0)+                      ; a full word
        BRA.S     XorSlab.test
XorSlab.INVLONG:
        NOT.L     (A0)+                         ; 2 full words
        ; D4 - 1 full words come before the last word. The loop inverts 2 words at a time.
XorSlab.test:
        SUBQ.W    #2,D4
        BGT.S     XorSlab.INVLONG
        BLT.S     XorSlab.ENDWORD               ; no full word remains
        NOT.W     (A0)+                         ; 1 full word
XorSlab.ENDWORD:
        EOR.W     D6,(A0)
        RTS
