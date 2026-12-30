; PutLine.s
; PutLine
; $006E1C-$006F1C

PutLine:
        LINK.W    A6,#-4
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    $1A(A6),D2
        MOVE.W    $16(A6),D4
        CMP.W     D2,D4
        BEQ.W     PUTLINE_GOHOME
        MOVE.W    D2,D0
        SUB.W     D4,D0
        BPL.W     VSET_LOOP_END
        NEG.W     D0
VSET_LOOP_END:
        MOVE.W    $18(A6),D1
        SUB.W     $14(A6),D1
        BPL.W     VSET_CONT_3
        NEG.W     D1
VSET_CONT_3:
        CMP.W     D1,D0
        BLE.S     DVPOS_OK
        MOVE.W    D1,D0
DVPOS_OK:
        ADDQ.W    #1,D0
        LSL.W     #3,D0
        MOVEA.L   $10(A6),A3
        MOVEA.L   $C(A6),A4
        ADD.W     (A4),D0
        MOVEA.L   8(A6),A0
        CMP.W     (A0),D0
        BLE.S     DVPOS_NO
        ADDI.W    #$0200,D0
        MOVE.W    D0,(A0)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVE.W    $1A(A6),D2
DVPOS_NO:
        MOVEA.L   (A3),A3
        ADDA.W    (A4),A3
        MOVE.W    $18(A6),D1
        MOVE.W    $14(A6),D3
        CMP.W     D1,D3
        BNE.S     PUTLINE_SLANTED
        MOVE.W    D1,(A3)+
        MOVE.W    D2,(A3)+
        MOVE.W    D3,(A3)+
        MOVE.W    D4,(A3)+
        BRA.W     NOCHNG_EXIT
PUTLINE_SLANTED:
        BGT.S     NOSWAP
        EXG       D1,D3
        EXG       D2,D4
NOSWAP:
        MOVE.W    D1,D6
        CLR.L     -(SP)
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D7
        MOVE.W    D2,-4(A6)
        MOVE.W    #$8000,-2(A6)
        MOVE.L    D7,D0
        ASR.L     #$1,D0
        ADD.L     D0,-4(A6)
        TST.L     D7
        BMI.S     NOSWAP_OK
        CMPI.L    #$10000,D7
        BGE.S     NOSWAP_NO
        ADD.L     D7,-4(A6)
        BRA.S     NOSWAP_NO
NOSWAP_OK:
        CMPI.L    #$FFFF0000,D7
        BGE.S     NOSWAP_NO
        ADDQ.W    #1,-4(A6)
NOSWAP_NO:
        MOVE.W    D2,D5
LOOP:
        CMP.W     -4(A6),D5
        BEQ.S     NOCHNG
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
        MOVE.W    -4(A6),D5
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
NOCHNG:
        ADDQ.W    #1,D6
        ADD.L     D7,-4(A6)
        CMP.W     D6,D3
        BNE.S     LOOP
        CMP.W     D4,D5
        BEQ.S     NOCHNG_EXIT
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
        MOVE.W    D6,(A3)+
        MOVE.W    D4,(A3)+
NOCHNG_EXIT:
        MOVEA.L   $10(A6),A0
        SUBA.L    (A0),A3
        MOVE.W    A3,(A4)
PUTLINE_GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0014,SP
        JMP       (A0)
