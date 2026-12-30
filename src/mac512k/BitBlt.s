; BitBlt.s
; BitBlt
; $007342-$0076E0

BitBlt:
        LINK.W    A6,#-$58
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    A5,-$58(A6)
        MOVEA.L   $12(A6),A2
        MOVEA.L   $E(A6),A3
        MOVEA.L   $1A(A6),A4
        MOVEA.L   $16(A6),A5
        MOVE.W    4(A3),D0
        SUB.W     (A3),D0
        BLE.W     GOHOME
        MOVE.W    D0,-$52(A6)
        MOVEQ     #2,D3
        MOVE.W    (A2),D0
        SUB.W     6(A4),D0
        MOVE.W    D0,-$42(A6)
        MOVE.W    (A3),D0
        SUB.W     6(A5),D0
        MOVE.W    D0,-$44(A6)
        MOVE.W    4(A4),-$46(A6)
        MOVE.W    4(A5),-$48(A6)
        CLR.W     D7
        MOVE.W    $C(A6),D0
        BTST.B    #2,D0
        BEQ.S     MODEOK
        NOT.W     D7
MODEOK:
        BTST.B    #3,D0
        BEQ.S     DIREC
        MOVE.W    8(A5),D2
        MOVEA.L   8(A6),A0
        LEA       -$40(A6),A1
        MOVEA.L   -$58(A6),A5
        JSR       PatExpand(PC)
        MOVEA.L   $16(A6),A5
        MOVEQ     #15,D7
        AND.W     (A3),D7
        LSL.W     #2,D7
        MOVE.L    -$40(A6,D7.W),D6
        BRA.S     GETSRC_CONT
DIREC:
        MOVE.L    (A4),D0
        CMP.L     (A5),D0
        BNE.S     GETSRC
        MOVE.W    -$42(A6),D0
        CMP.W     -$44(A6),D0
        BGT.S     GETSRC
        BLT.S     UPSIDE
        MOVE.W    2(A2),D0
        SUB.W     8(A4),D0
        MOVE.W    2(A3),D1
        SUB.W     8(A5),D1
        CMP.W     D1,D0
        BGE.S     GETSRC
        NEG.W     D3
        BRA.S     GETSRC
UPSIDE:
        MOVE.W    -$52(A6),D0
        SUBQ.W    #1,D0
        ADD.W     D0,-$42(A6)
        ADD.W     D0,-$44(A6)
        NEG.W     -$46(A6)
        NEG.W     -$48(A6)
GETSRC:
        MOVE.W    2(A3),D6
        SUB.W     8(A5),D6
        MOVE.W    2(A2),D1
        SUB.W     8(A4),D1
        SUB.W     D1,D6
        ANDI.W    #$000F,D6
        MOVE.W    -$42(A6),D0
        MULU.W    4(A4),D0
        MOVEA.L   (A4),A4
        ADDA.L    D0,A4
        ADD.W     D6,D1
        ASR.W     #3,D1
        ANDI.W    #$FFFE,D1
        ADDA.W    D1,A4
        MOVE.L    A4,-$4C(A6)
GETSRC_CONT:
        MOVE.W    2(A3),D1
        SUB.W     8(A5),D1
        MOVE.W    -$44(A6),D0
        MULU.W    4(A5),D0
        MOVEA.L   (A5),A5
        ADDA.L    D0,A5
        MOVE.W    D1,D0
        ASR.W     #4,D1
        ADD.W     D1,D1
        ADDA.W    D1,A5
        MOVE.L    A5,-$50(A6)
        MOVE.W    D0,D1
        JSR       BitMask(PC)
        MOVE.W    D0,D4
        ANDI.W    #$000F,D1
        MOVE.W    6(A3),D0
        SUB.W     2(A3),D0
        BLE.W     GOHOME
        ADD.W     D1,D0
        MOVE.W    D0,D1
        JSR       LeftMask(PC)
        MOVE.W    D0,D5
        ASR.W     #4,D1
        MOVE.W    D1,-$54(A6)
        TST.W     D3
        BPL.S     DIROK
        ADD.W     D1,D1
        ADDA.W    D1,A4
        MOVE.L    A4,-$4C(A6)
        ADDA.W    D1,A5
        MOVE.L    A5,-$50(A6)
        EXG       D4,D5
DIROK:
        MOVE.W    $C(A6),D0
        BNE.S     DIROK_NO
        TST.W     D6
        BNE.S     DIROK_NO
        TST.W     -$54(A6)
        BLE.S     DIROK_NO
        LEA       END8(PC),A1
        TST.W     D3
        BPL.S     ROWLOOP
        LEA       LEFT0(PC),A1
        BRA.S     ROWLOOP
DIROK_NO:
        ANDI.W    #$000B,D0
        MOVE.W    D0,D1
        ANDI.W    #3,D0
        ADD.W     D0,D1
        TST.W     -$54(A6)
        BNE.S     DOMAIN
        ADDI.W    #$0010,D1
DOMAIN:
        LEA       MODETAB(PC),A1
        DC.W      $D2F1,$1000
ROWLOOP:
        MOVE.W    D4,D1
        MOVE.W    -$54(A6),D2
        JMP       (A1)
NXTSRC:
        MOVEA.L   -$4C(A6),A4
        ADDA.W    -$46(A6),A4
        MOVE.L    A4,-$4C(A6)
        BRA.S     ROWBOTTOM
NXTSRC_NEXT:
        ADDQ.W    #4,D7
        ANDI.W    #$003F,D7
        MOVE.L    -$40(A6,D7.W),D6
ROWBOTTOM:
        MOVEA.L   -$50(A6),A5
        ADDA.W    -$48(A6),A5
        MOVE.L    A5,-$50(A6)
        SUBQ.W    #1,-$52(A6)
        BNE.S     ROWLOOP
GOHOME:
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0016,SP
        JMP       (A0)
MODETAB:
        DC.W      $007C,$00A0,$00BE,$00DC,$0126,$015E,$0170,$019C
        DC.W      $007A,$009E,$00BC,$00DA,$00FA,$015C,$0190,$019A
LEFT0:
        MOVE.W    (A4),D0
        ADDA.W    D3,A4
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     END0
        SUBA.W    D3,A4
        SUBA.W    D3,A5
        LSR.W     #1,D2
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
END0:
        AND.W     D5,D1
MAIN0:
        MOVE.L    -2(A4),D0
        ADDA.W    D3,A4
        LSR.L     D6,D0
        EOR.W     D7,D0
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)
        ADDA.W    D3,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     MAIN0
        BEQ.S     END0
        BRA.W     NXTSRC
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
WORD8:
        AND.W     D5,D1
        MOVE.W    D1,D5
        NOT.W     D5
        MOVE.W    -$48(A6),D3
        MOVE.W    -$52(A6),D2
WORD8A:
        AND.W     D1,D6
        MOVE.W    (A5),D0
        AND.W     D5,D0
        OR.W      D6,D0
        MOVE.W    D0,(A5)
        ADDA.W    D3,A5
        ADDQ.W    #4,D7
        ANDI.W    #$003F,D7
        MOVE.W    -$40(A6,D7.W),D6
        SUBQ.W    #1,D2
        BNE.S     WORD8A
        BRA.W     GOHOME
        MOVE.W    D6,D0
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     WORD8_CONT_4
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
        MOVE.W    D6,D0
        AND.W     D1,D0
        EOR.W     D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     MAIN9_CONT_6
        LSR.W     #1,D2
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
MAIN9_CONT_6:
        AND.W     D5,D1
        AND.W     D1,D6
        EOR.W     D6,(A5)+
        BRA.W     NXTSRC_NEXT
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
