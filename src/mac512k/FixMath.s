; FixMath.s
; Fixed-point multiply
; $005776-$005870
;
; LongMul multiplies two long integers into a 64-bit product. FixMul, FixRatio and
; FixRound are the Fixed operations. A Fixed is a long: the high word is the integer
; and the low word is the fraction of 65536. HiWord and LoWord take the two halves
; of a long. The result of each function is the space the caller allocated under the
; arguments. (A5) is not used.
;
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, the Fixed-point routines, and
;        the long-integer routines HiWord, LoWord and LongMul
; Apple: QuickDraw fixed-point traps

;---------------------------------------------------------------------------------------------------
; LongMul                                                                                   $005776
;
; Multiplies the two longs and stores the 64-bit product, high half first. Both
; factors are made positive, and the product is negated when the signs differ. The
; multiply is four unsigned 16-by-16 products. The cross products are added at the
; middle of the 64-bit value, and a carry increments the high word.
;
; In:    8(A6)   the address of the 8-byte result, high long then low long
;        $C(A6)  the second factor
;        $10(A6) the first factor
; Out:   the 8 bytes at the result address. The three arguments are removed
; Uses:  D0, D1, A0-A2
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, LongMul
;---------------------------------------------------------------------------------------------------
LongMul:
        LINK.W    A6,#0
        MOVEM.L   D0-D1/A1-A2,-(SP)
        MOVEA.L   8(A6),A0                      ; result
        LEA       $10(A6),A1                    ; first factor
        LEA       $C(A6),A2                     ; second factor
LONGMUL_ABS_A:
        TST.L     (A2)+                         ; A2 ends up on the first factor
        SMI.B     D1                            ; $FF when the second factor is negative
        BPL.S     LONGMUL_ABS_B
        NEG.L     -4(A2)
LONGMUL_ABS_B:
        TST.L     (A1)+
        BPL.S     LONGMUL_MUL
        NOT.B     D1                            ; both negative: the byte returns to 0
        NEG.L     (A2)
LONGMUL_MUL:
        MOVE.W    -(A1),D0                      ; low word of the first
        MULU.W    -(A2),D0                      ; times low word of the second
        MOVE.L    D0,4(A0)                      ; low 32 bits
        MOVE.W    -(A1),D0                      ; high times high
        MULU.W    -(A2),D0
        MOVE.L    D0,(A0)
        MOVE.W    (A1)+,D0                      ; high of the first times low of the second
        MULU.W    2(A2),D0
        ADD.L     D0,2(A0)                      ; into the middle of the 64 bits
        BCC.S     LONGMUL_FOLD2
        ADDQ.W    #1,(A0)
LONGMUL_FOLD2:
        MOVE.W    (A2),D0                       ; high of the second times low of the first
        MULU.W    (A1),D0
        ADD.L     D0,2(A0)
        BCC.S     LONGMUL_FOLD3
        ADDQ.W    #1,(A0)
LONGMUL_FOLD3:
        TST.B     D1
        BEQ.S     LONGMUL_EXIT                  ; the signs were the same
        NEG.L     4(A0)
        NEGX.L    (A0)
LONGMUL_EXIT:
        MOVEM.L   (SP)+,D0-D1/A1-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; the pointer and the two factors
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FixMul                                                                                    $0057DC
;
; Multiplies two Fixed numbers. LongMul writes a 64-bit product in the local 8 bytes.
; The Fixed product is bits 16 through 47 of that product, the long at -6(A6).
;
; In:    8(A6)   the second Fixed
;        $C(A6)  the first Fixed
;        $10(A6) the result Fixed
; Out:   the product. The two arguments are removed
; Uses:  D0, D1, A0-A2, and the 8 bytes under the frame
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, FixMul
;---------------------------------------------------------------------------------------------------
FixMul:
        LINK.W    A6,#-8
        MOVE.L    $C(A6),-(SP)                  ; first factor, the deeper LongMul argument
        MOVE.L    8(A6),-(SP)
        PEA       -8(A6)
        JSR       LongMul(PC)
        MOVE.L    -6(A6),$10(A6)                ; bits 16..47
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FixRatio                                                                                  $0057FE
;
; Divides the numerator by the denominator and returns the Fixed quotient. The integer
; word is a signed divide. The fraction is the remainder shifted into the high half
; and divided, unsigned, by the denominator. A zero denominator stores $7FFFFFFF, and
; the sign is still applied, so a negative numerator becomes $80000001.
;
; In:    4(SP)   the denominator, a word
;        6(SP)   the numerator, a word
;        8(SP)   the result Fixed
; Out:   the quotient. The two words are removed
; Uses:  D0, D1
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, FixRatio
;---------------------------------------------------------------------------------------------------
FixRatio:
        MOVE.W    6(SP),D0
        EXT.L     D0
        SMI.B     D1                            ; $FF when the numerator is negative
        BPL.S     FIXRATIO_POSNUM
        NEG.L     D0
FIXRATIO_POSNUM:
        TST.W     4(SP)
        BNE.S     FIXRATIO_DEN_NONZERO
        MOVE.L    #$7FFFFFFF,8(SP)
        BRA.S     FIXRATIO_DONE
FIXRATIO_DEN_NONZERO:
        BPL.S     FIXRATIO_DENPOS
        NOT.W     D1                            ; the low byte flips with the denominator
        NEG.W     4(SP)
FIXRATIO_DENPOS:
        DIVS.W    4(SP),D0                      ; quotient low, remainder high
        MOVE.W    D0,8(SP)                      ; the integer word
        CLR.W     D0                            ; remainder now occupies the high half
        DIVU.W    4(SP),D0
        MOVE.W    D0,$A(SP)                     ; the fraction
FIXRATIO_DONE:
        TST.B     D1
        BEQ.S     FIXRATIO_EXIT
        NEG.L     8(SP)
FIXRATIO_EXIT:
        MOVE.L    (SP)+,(SP)                    ; drop the two words
        RTS

;---------------------------------------------------------------------------------------------------
; HiWord                                                                                    $005840
;
; Returns the high word of a long.
;
; In:    4(SP)   the long. Its high word is the word at this address
;        8(SP)   the result word
; Out:   the high word. The long is removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, HiWord
;---------------------------------------------------------------------------------------------------
HiWord:
        MOVE.W    4(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; LoWord                                                                                    $00584A
;
; Returns the low word of a long. The low word is the word at 6(SP).
;
; In:    4(SP)   the long
;        8(SP)   the result word
; Out:   the low word. The long is removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, LoWord
;---------------------------------------------------------------------------------------------------
LoWord:
        MOVE.W    6(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; FixRound                                                                                  $005854
;
; Adds $8000 when the Fixed is positive and subtracts $8000 when it is negative, then
; returns the high word. The high word of a Fixed is the integer toward minus infinity,
; so the adjustment is half a unit in the low word before that word is taken.
;
; In:    4(SP)   the Fixed
;        8(SP)   the result word
; Out:   the rounded integer. The Fixed is removed
; Uses:  D0
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, FixRound
;---------------------------------------------------------------------------------------------------
FixRound:
        MOVE.L    #$8000,D0                     ; half a unit, in the low word
        TST.L     4(SP)
        BPL.S     FIXRATIO_OVFL
        NEG.L     D0
FIXRATIO_OVFL:
        ADD.L     D0,4(SP)
        MOVE.W    4(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
