; FixMath.s
; Fixed-point multiply
; $005776-$005870

LongMul:
        LINK.W    A6,#0
        MOVEM.L   D0-D1/A1-A2,-(SP)
        MOVEA.L   8(A6),A0
        LEA       $10(A6),A1
        LEA       $C(A6),A2
LONGMUL_ABS_A:
        TST.L     (A2)+
        SMI.B     D1
        BPL.S     LONGMUL_ABS_B
        NEG.L     -4(A2)
LONGMUL_ABS_B:
        TST.L     (A1)+
        BPL.S     LONGMUL_MUL
        NOT.B     D1
        NEG.L     (A2)
LONGMUL_MUL:
        MOVE.W    -(A1),D0
        MULU.W    -(A2),D0
        MOVE.L    D0,4(A0)
        MOVE.W    -(A1),D0
        MULU.W    -(A2),D0
        MOVE.L    D0,(A0)
        MOVE.W    (A1)+,D0
        MULU.W    2(A2),D0
        ADD.L     D0,2(A0)
        BCC.S     LONGMUL_FOLD2
        ADDQ.W    #1,(A0)
LONGMUL_FOLD2:
        MOVE.W    (A2),D0
        MULU.W    (A1),D0
        ADD.L     D0,2(A0)
        BCC.S     LONGMUL_FOLD3
        ADDQ.W    #1,(A0)
LONGMUL_FOLD3:
        TST.B     D1
        BEQ.S     LONGMUL_EXIT
        NEG.L     4(A0)
        NEGX.L    (A0)
LONGMUL_EXIT:
        MOVEM.L   (SP)+,D0-D1/A1-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
FixMul:
        LINK.W    A6,#-8
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        PEA       -8(A6)
        JSR       LongMul(PC)
        MOVE.L    -6(A6),$10(A6)
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
FixRatio:
        MOVE.W    6(SP),D0
        EXT.L     D0
        SMI.B     D1
        BPL.S     FIXRATIO_POSNUM
        NEG.L     D0
FIXRATIO_POSNUM:
        TST.W     4(SP)
        BNE.S     FIXRATIO_DEN_NONZERO
        MOVE.L    #$7FFFFFFF,8(SP)
        BRA.S     FIXRATIO_DONE
FIXRATIO_DEN_NONZERO:
        BPL.S     FIXRATIO_DENPOS
        NOT.W     D1
        NEG.W     4(SP)
FIXRATIO_DENPOS:
        DIVS.W    4(SP),D0
        MOVE.W    D0,8(SP)
        CLR.W     D0
        DIVU.W    4(SP),D0
        MOVE.W    D0,$A(SP)
FIXRATIO_DONE:
        TST.B     D1
        BEQ.S     FIXRATIO_EXIT
        NEG.L     8(SP)
FIXRATIO_EXIT:
        MOVE.L    (SP)+,(SP)
        RTS
HiWord:
        MOVE.W    4(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
LoWord:
        MOVE.W    6(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
FixRound:
        MOVE.L    #$8000,D0
        TST.L     4(SP)
        BPL.S     FIXRATIO_OVFL
        NEG.L     D0
FIXRATIO_OVFL:
        ADD.L     D0,4(SP)
        MOVE.W    4(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
