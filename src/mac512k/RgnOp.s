; RgnOp.s
; Region union, intersection, difference, and xor
; $00954E-$0097EC

RgnOp:
        LINK.W    A6,#-$232
        MOVEM.L   D3-D7/A2-A4,-(SP)
        LEA       -$22E(A6),A2
        LEA       $18(A6),A0
        BSR.W     EXPAND
        MOVEA.L   A0,A3
        LEA       $14(A6),A0
        BSR.W     EXPAND
        MOVEA.L   A0,A4
        LEA       SectScan(PC),A0
        MOVE.W    $C(A6),D0
        BEQ.S     CASEOK
        LEA       DiffScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     CASEOK
        LEA       UnionScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     CASEOK
        LEA       XORSCAN_TRAMP(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     CASEOK
        LEA       InsetScan(PC),A0
CASEOK:
        MOVE.L    A0,-$232(A6)
        MOVEA.L   $10(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-$1FE(A6)
        ANDI.W    #$FFF8,$E(A6)
        ADDA.W    $E(A6),A0
        MOVE.L    A0,-$202(A6)
        LEA       -$64(A6),A0
        MOVE.L    A0,D4
        MOVE.W    #$7FFF,(A0)
        LEA       -$C8(A6),A0
        MOVE.L    A0,D5
        MOVE.W    #$7FFF,(A0)
        LEA       -$12C(A6),A0
        MOVE.L    A0,D6
        MOVE.W    #$7FFF,(A0)
        LEA       -$190(A6),A0
        MOVE.L    A0,D7
        MOVE.W    (A3)+,-$1F6(A6)
        MOVE.W    (A4)+,-$1F8(A6)
        CMPI.W    #8,$C(A6)
        BNE.S     RGNOP_NXTVERT
        MOVE.W    #$7FFF,-$1F8(A6)
RGNOP_NXTVERT:
        MOVE.W    -$1F6(A6),D0
        CMP.W     -$1F8(A6),D0
        BEQ.S     BOTH
        BGT.S     UPDATEB
        BSR.W     UPDATEA
        BRA.S     CALC
BOTH:
        CMPI.W    #$7FFF,D0
        BEQ.W     RGNOP_DONE
        BSR.W     UPDATEA
UPDATEB:
        BSR.W     UPDATEA_CONT
CALC:
        MOVEA.L   D4,A0
        MOVEA.L   D5,A1
        MOVEA.L   D7,A2
        MOVE.W    $A(A6),D2
        PEA       CALC_CONT(PC)
        MOVE.L    -$232(A6),-(SP)
        RTS
CALC_CONT:
        MOVEA.L   D7,A0
        MOVEA.L   D6,A1
        LEA       -$1F4(A6),A2
        JSR       XORSCAN_TRAMP(PC)
        EXG       D7,D6
        LEA       -$1F4(A6),A0
        MOVEA.L   -$1FE(A6),A1
        MOVEA.L   -$202(A6),A2
        MOVE.L    -$1FA(A6),D0
        BRA.S     CALC_CONT_3
CALC_CONT_2:
        MOVE.W    (A0)+,D0
        MOVE.L    D0,(A1)+
        MOVE.W    (A0)+,D0
        MOVE.L    D0,(A1)+
CALC_CONT_3:
        CMPA.L    A2,A1
        BCS.W     OUTTEST_NO
        TST.B     8(A6)
        BEQ.W     RGNOP_SAVE
        MOVE.L    A0,D1
        MOVEA.L   $18(A6),A0
        SUBA.L    (A0),A3
        MOVEA.L   $14(A6),A0
        SUBA.L    (A0),A4
        MOVEA.L   $10(A6),A0
        SUBA.L    (A0),A1
        SUBA.L    (A0),A2
        ADDA.W    #$0100,A2
        MOVEM.L   D0-D7/A0-A2,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.W    A2,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-D7/A0-A2
        MOVEA.L   $18(A6),A0
        ADDA.L    (A0),A3
        MOVEA.L   $14(A6),A0
        ADDA.L    (A0),A4
        MOVEA.L   $10(A6),A0
        ADDA.L    (A0),A1
        ADDA.L    (A0),A2
        MOVE.L    A2,-$202(A6)
        MOVEA.L   D1,A0
OUTTEST_NO:
        CMPI.W    #$7FFF,(A0)
        BNE.S     CALC_CONT_2
        MOVE.L    A1,-$1FE(A6)
        BRA.W     RGNOP_NXTVERT
UPDATEA:
        MOVE.W    -$1F6(A6),-$1FA(A6)
        MOVEA.L   A3,A0
        MOVEA.L   D4,A1
        MOVEA.L   D7,A2
        JSR       XORSCAN_TRAMP(PC)
        MOVEA.L   A0,A3
        MOVE.W    (A3)+,-$1F6(A6)
        EXG       D4,D7
        RTS
UPDATEA_CONT:
        MOVE.W    -$1F8(A6),-$1FA(A6)
        MOVEA.L   A4,A0
        MOVEA.L   D5,A1
        MOVEA.L   D7,A2
        JSR       XORSCAN_TRAMP(PC)
        MOVEA.L   A0,A4
        MOVE.W    (A4)+,-$1F8(A6)
        EXG       D7,D5
        RTS
EXPAND:
        MOVEA.L   (A0),A1
        MOVEA.L   (A1),A1
        CMPI.W    #$000A,(A1)
        BNE.S     EXPAND_DONE
        MOVE.L    A2,(A0)
        LEA       -6(A2),A0
        MOVE.L    A0,(A2)+
        MOVE.L    2(A1),(A2)+
        MOVE.W    8(A1),(A2)+
        MOVE.W    #$7FFF,(A2)+
        MOVE.W    6(A1),(A2)+
        MOVE.W    4(A1),(A2)+
        MOVE.W    8(A1),(A2)+
        MOVE.W    #$7FFF,(A2)+
        MOVE.W    #$7FFF,(A2)+
        MOVEA.L   A0,A1
EXPAND_DONE:
        LEA       $A(A1),A0
        RTS
RGNOP_SAVE:
        MOVE.L    A1,-$1FE(A6)
RGNOP_DONE:
        MOVE.L    -$1FE(A6),D0
        MOVEA.L   $10(A6),A0
        SUB.L     (A0),D0
        LSR.W     #2,D0
        MOVE.W    D0,$1C(A6)
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0014,SP
        JMP       (A0)
XORSCAN_TRAMP:
        BRA.S     XorScan
EQUAL:
        CMPI.W    #$7FFF,D0
        BEQ.S     OUTOK2_EXIT
XorScan:
        MOVE.W    (A0)+,D0
        MOVE.W    (A1)+,D1
INSETSCAN_NEXT:
        CMP.W     D1,D0
        BEQ.S     EQUAL
        BLT.S     INSETSCAN_ALESS
        MOVE.W    D1,(A2)+
        MOVE.W    (A1)+,D1
        BRA.S     INSETSCAN_NEXT
INSETSCAN_ALESS:
        MOVE.W    D0,(A2)+
        MOVE.W    (A0)+,D0
        BRA.S     INSETSCAN_NEXT
OUTOK2_EXIT:
        MOVE.W    #$7FFF,(A2)+
        RTS
SectScan:
        CLR.W     D2
        CLR.W     D3
        BRA.S     SECTSCAN_SHARE
DiffScan:
        CLR.W     D2
        BRA.S     UNION2
UnionScan:
        MOVEQ     #-1,D2
UNION2:
        MOVEQ     #-1,D3
SECTSCAN_SHARE:
        MOVE.W    (A0)+,D0
        MOVE.W    (A1)+,D1
NEXT:
        CMP.W     D1,D0
        BLT.S     ALESS
        BGT.S     BLESS
        CMPI.W    #$7FFF,D0
        BEQ.S     SKIP2_EXIT
        CMP.W     D3,D2
        BNE.S     SKIP0
        MOVE.W    D0,(A2)+
SKIP0:
        MOVE.W    (A0)+,D0
        NOT.W     D2
        MOVE.W    (A1)+,D1
        NOT.W     D3
        BRA.S     NEXT
ALESS:
        TST.W     D3
        BEQ.S     SKIP1
        MOVE.W    D0,(A2)+
SKIP1:
        MOVE.W    (A0)+,D0
        NOT.W     D2
        BRA.S     NEXT
BLESS:
        TST.W     D2
        BEQ.S     SKIP2
        MOVE.W    D1,(A2)+
SKIP2:
        MOVE.W    (A1)+,D1
        NOT.W     D3
        BRA.S     NEXT
SKIP2_EXIT:
        MOVE.W    #$7FFF,(A2)+
        RTS
InsetScan:
        TST.W     D2
        BLT.S     OUTSET
INSET:
        CMPI.W    #$7FFF,(A0)
        BEQ.S     OUTLOOP_CONT_2
        MOVE.W    (A0)+,D0
        MOVE.W    (A0)+,D1
        ADD.W     D2,D0
        SUB.W     D2,D1
        CMP.W     D1,D0
        BGE.S     INSET
        MOVE.W    D0,(A2)+
        MOVE.W    D1,(A2)+
        BRA.S     INSET
OUTSET:
        MOVEA.W   #$8001,A1
        BRA.S     OUTLOOP_CHECK_END
OUTLOOP:
        MOVE.W    (A0)+,D0
        MOVE.W    (A0)+,D1
        ADD.W     D2,D0
        SUB.W     D2,D1
        CMP.W     A1,D0
        BGT.S     OUTLOOP_NO
        SUBQ.W    #2,A2
        BRA.S     OUTLOOP_CONT
OUTLOOP_NO:
        MOVE.W    D0,(A2)+
OUTLOOP_CONT:
        MOVE.W    D1,(A2)+
        MOVEA.W   D1,A1
OUTLOOP_CHECK_END:
        CMPI.W    #$7FFF,(A0)
        BNE.S     OUTLOOP
OUTLOOP_CONT_2:
        MOVE.W    #$7FFF,(A2)+
        RTS
