; LONGDIV.s
; Divides a number of 64 bits by a long
; $018764-$0187BA
;
; The start of VALIDDATE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LONGDIV                                                                                   $018764
;
; Divides a number of 64 bits by a long. The 68000 has no instruction for it, thus SANE divides with
; numbers of the type extended.
;
; SANE makes the quotient a long with the current rounding mode of the program, usually to the
; nearest number. Thus the remainder can be below 0. The callers correct this.
;
; In:    D0.L, D1.L  the dividend: high long, low long
;        D2.L        the divisor
; Out:   D1.L        the quotient
;        D0.L        the remainder, more than -divisor and less than the divisor
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
LONGDIV:
        LINK.W    A6,#-$24
        LEA       lddDividend(A6),A0
        MOVE.L    D0,(A0)+
        MOVE.L    D1,(A0)+
        MOVE.L    D2,(A0)                       ; lddDivisor
        PEA       lddDividend(A6)
        PEA       lddExt(A6)
        MOVE.W    #FFCOMP+FOZ2X,-(SP)           ; the dividend as extended
        _FP68K
        PEA       lddDivisor(A6)
        PEA       lddExt(A6)
        MOVE.W    #FFLNG+FODIV,-(SP)            ; divide it by the long
        _FP68K
        PEA       lddExt(A6)
        PEA       lddQuotient(A6)
        MOVE.W    #FFLNG+FOX2Z,-(SP)            ; the quotient as a long
        _FP68K
        ; Remainder = dividend - quotient * divisor. Only the low longs are necessary.
        MOVE.L    lddQuotient(A6),-(SP)
        MOVE.L    lddDivisor(A6),-(SP)
        PEA       lddProduct(A6)
        _LongMul
        MOVE.L    lddQuotient(A6),D1
        MOVE.L    lddDividend+lowLong(A6),D0
        SUB.L     lddProduct+lowLong(A6),D0
        UNLK      A6
        RTS
