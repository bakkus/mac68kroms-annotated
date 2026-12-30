; PutOval.s
; PutOval
; $007E50-$007F86

PutOval:
        LINK.W    A6,#-$32
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   $10(A6),A3
        MOVEA.L   (A3),A3
        MOVEA.L   A3,A2
        MOVEA.L   $C(A6),A0
        ADDA.W    (A0),A3
        MOVEA.L   A2,A1
        MOVEA.L   8(A6),A0
        ADDA.W    (A0),A1
        MOVE.L    $18(A6),-(SP)
        PEA       -$2A(A6)
        MOVE.W    $16(A6),-(SP)
        MOVE.W    $14(A6),-(SP)
        JSR       InitOval(PC)
        MOVE.W    -$24(A6),-$30(A6)
        MOVE.W    -$20(A6),-$32(A6)
        MOVE.W    $14(A6),D0
        ASR.W     #1,D0
        ADD.W     -$2A(A6),D0
        MOVE.W    D0,-$2C(A6)
        MOVEA.L   $18(A6),A0
        ADD.W     4(A0),D0
        SUB.W     (A0),D0
        SUB.W     $14(A6),D0
        MOVE.W    D0,-$2E(A6)
        MOVE.W    -$2A(A6),D6
        MOVE.W    -$30(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -$32(A6),D5
        JSR       PUTPT(PC)
NXTVERT:
        CMP.W     -$2C(A6),D6
        BLT.S     PUTOVAL_YESBUMP
        CMP.W     -$2E(A6),D6
        BLT.S     PUTOVAL_YESBUMP_SKIP
PUTOVAL_YESBUMP:
        PEA       -$2A(A6)
        MOVE.W    D6,-(SP)
        JSR       BumpOval(PC)
        MOVE.W    -$24(A6),D5
        CMP.W     -$30(A6),D5
        BEQ.S     PUTOVAL_YESBUMP_OK
        JSR       PUTPT(PC)
        MOVE.W    -$30(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -$24(A6),-$30(A6)
PUTOVAL_YESBUMP_OK:
        MOVE.W    -$20(A6),D5
        CMP.W     -$32(A6),D5
        BEQ.S     PUTOVAL_YESBUMP_SKIP
        JSR       PUTPT(PC)
        MOVE.W    -$32(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -$20(A6),-$32(A6)
PUTOVAL_YESBUMP_SKIP:
        ADDQ.W    #1,D6
        CMP.W     -$28(A6),D6
        BLT.S     NXTVERT
        MOVE.W    -$30(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -$32(A6),D5
        JSR       PUTPT(PC)
        SUBA.L    A2,A3
        MOVEA.L   $C(A6),A0
        MOVE.W    A3,(A0)
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0014,SP
        JMP       (A0)
PUTPT:
        CMPA.L    A1,A3
        BLT.S     PUTOVAL_SIZEOK
        SUBA.L    A2,A3
        SUBA.L    A2,A1
        ADDA.W    #$0400,A1
        MOVEM.L   D0-D7/A0-A3,-(SP)
        MOVEA.L   8(A6),A0
        MOVE.W    A1,(A0)
        MOVE.L    $10(A6),-(SP)
        MOVE.W    A1,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-D7/A0-A3
        MOVEA.L   $10(A6),A2
        MOVEA.L   (A2),A2
        ADDA.L    A2,A3
        ADDA.L    A2,A1
PUTOVAL_SIZEOK:
        CMPA.L    A2,A3
        BEQ.S     APPEND
        CMP.W     -2(A3),D5
        BNE.S     APPEND
        CMP.W     -4(A3),D6
        BNE.S     APPEND
        SUBQ.W    #4,A3
        RTS
APPEND:
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
        RTS
