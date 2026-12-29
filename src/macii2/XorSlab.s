; XorSlab.s
; Inverts the pixels from a left to a right coordinate in one row of a mask
; $01DCE0-$01DD26
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. XorSlab has a fault.

;---------------------------------------------------------------------------------------------------
; XorSlab                                                                                   $01DCE0
;
; Inverts the pixels from a left to a right coordinate in one row of a mask. The callers use it on an
; empty mask, to set the bits of a clip rectangle.
;
; The mask is as deep as the destination, thus each pixel has 1, 2, 4 or 8 equal bits. The bit
; offsets are words with a sign. A coordinate from 4096 on is too large with 8 bits. Apple's later
; version has long words. In StretchBits, an area from 0 to 4096 then changes no pixel.
;
; In:    A0.L  the start of the row
;        D0.W  the depth as a shift count
;        D3.W  the left coordinate, from the start of the row
;        D4.W  the right coordinate, this pixel does not change
; Out:   the row
; Uses:  D0, D1, D3-D6, A0
; Apple: QuickDraw/QDUtil.a:1684-1742
; Map:   XORSLAB
;---------------------------------------------------------------------------------------------------
XorSlab:
        LSL.W     D0,D4                         ; pixels to bits
        LSL.W     D0,D3
        MOVE.W    D4,D0
        SUB.W     D3,D0
        BLE.S     XorSlab.exit                  ; no pixels
        CMPI.W    #$20,D0                       ; a bit field has at most 32 bits
        BGT.S     XorSlab.manyLongs
        EXT.L     D3                            ; the offset is a long
        BFCHG     (A0){D3:D0}                   ; for 32 bits, D0 modulo 32 is 0, and 0 means 32
XorSlab.exit:
        RTS
        ; More than 32 bits: a mask for the first long word, a mask for the last, and full long
        ; words between them.
XorSlab.manyLongs:
        MOVEQ     #$1F,D1
        MOVE.W    D3,D0
        AND.W     D1,D0
        MOVEQ     #-1,D5                        ; D5 = the pixels from the left coordinate on
        LSR.L     D0,D5
        MOVE.W    D4,D0
        AND.W     D1,D0                         ; D6 = the pixels before the right coordinate
        MOVEQ     #-1,D6
        LSR.L     D0,D6
        NOT.L     D6
        ASR.W     #5,D3                         ; bits to long words
        ASR.W     #5,D4
        SUB.W     D3,D4
        SUBQ.W    #1,D4                         ; number of full long words
        LSL.W     #2,D3                         ; long words to bytes
        ADDA.W    D3,A0
        EOR.L     D5,(A0)+                      ; the first
        BRA.S     XorSlab.test
XorSlab.fullLong:
        NOT.L     (A0)+
XorSlab.test:
        DBF       D4,XorSlab.fullLong
        EOR.L     D6,(A0)                       ; the last, or the long word after the area if D6 = 0
        RTS
