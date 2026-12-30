; RgnBlt.s
; Region bit transfer
; $0076E0-$007C8A

RgnBlt:
        LINK.W    A6,#-$CE
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-$8C(A6)
        MOVE.L    A5,-$CC(A6)
        MOVE.W    $18(A6),-(SP)
        MOVE.L    $14(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,$14(A6)
        MOVE.W    (SP)+,$18(A6)
        MOVEA.L   $10(A6),A1
        MOVEA.L   (A1),A1
        MOVEA.L   $C(A6),A2
OKRECT:
        MOVEA.L   (A2),A2
        MOVEA.L   8(A6),A3
        MOVEA.L   (A3),A3
        MOVEA.L   $1A(A6),A4
        MOVEA.L   $22(A6),A5
        MOVE.L    A4,-(SP)
        PEA       6(A5)
        PEA       2(A1)
        PEA       2(A2)
        PEA       2(A3)
        MOVE.W    #5,-(SP)
        PEA       -$94(A6)
        JSR       RSect(PC)
        BEQ.W     RGNBLT_GOHOME
        PEA       -$94(A6)
        MOVE.L    6(A5),-(SP)
        MOVEA.L   -$CC(A6),A5
        JSR       ShieldCursor(PC)
        MOVEA.L   $22(A6),A5
        MOVE.W    #$001E,D0
        SUB.W     (A1),D0
        SUB.W     (A2),D0
        SUB.W     (A3),D0
        BNE.S     OKRECT_NO
        MOVEA.L   $1E(A6),A2
        LEA       -$C8(A6),A0
        MOVE.W    -$94(A6),D0
        SUB.W     (A4),D0
        ADD.W     (A2),D0
        MOVE.W    D0,(A0)
        MOVE.W    -$92(A6),D0
        SUB.W     2(A4),D0
        ADD.W     2(A2),D0
        MOVE.W    D0,2(A0)
        MOVE.L    $26(A6),-(SP)
        MOVE.L    A5,-(SP)
        MOVE.L    A0,-(SP)
        PEA       -$94(A6)
        MOVE.W    $18(A6),-(SP)
        MOVE.L    $14(A6),-(SP)
        MOVEA.L   -$CC(A6),A5
        JSR       BitBlt(PC)
        BRA.W     RGNBLT_DONE
OKRECT_NO:
        MOVE.W    -$92(A6),D1
        SUB.W     8(A5),D1
        ANDI.W    #$FFF0,D1
        ADD.W     8(A5),D1
        MOVE.W    D1,-$A0(A6)
        MOVE.W    -$8E(A6),D0
        SUB.W     D1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-$A2(A6)
RGNBLT_CLRMASK:
        CLR.L     -(SP)
        DBF       D0,RGNBLT_CLRMASK
        MOVE.L    SP,-$9A(A6)
        MOVE.W    #$8001,-$4A(A6)
        MOVE.W    #$8001,-$62(A6)
        MOVE.W    #$8001,-$7A(A6)
        MOVE.W    #$7FFF,-$48(A6)
        MOVE.W    #$7FFF,-$60(A6)
        MOVE.W    #$7FFF,-$78(A6)
        CLR.W     -$96(A6)
        CMPI.W    #$000A,(A1)
        BEQ.S     RGNBLT_CLRMASK_CONT_2
        ADDQ.W    #2,-$96(A6)
        MOVEA.L   A1,A0
        LEA       -$58(A6),A1
        MOVE.W    -$92(A6),D0
        MOVE.W    -$8E(A6),D1
        MOVE.W    -$A0(A6),D2
        JSR       InitRgn(PC)
RGNBLT_CLRMASK_CONT_2:
        CMPI.W    #$000A,(A2)
        BEQ.S     RGNBLT_CLRMASK_CONT_3
        ADDQ.W    #4,-$96(A6)
        MOVEA.L   A2,A0
        LEA       -$70(A6),A1
        MOVE.W    -$92(A6),D0
        MOVE.W    -$8E(A6),D1
        MOVE.W    -$A0(A6),D2
        JSR       InitRgn(PC)
RGNBLT_CLRMASK_CONT_3:
        CMPI.W    #$000A,(A3)
        BEQ.S     RGNBLT_CLRMASK_CONT_4
        ADDQ.W    #8,-$96(A6)
        MOVEA.L   A3,A0
        LEA       -$88(A6),A1
        MOVE.W    -$92(A6),D0
        MOVE.W    -$8E(A6),D1
        MOVE.W    -$A0(A6),D2
        JSR       InitRgn(PC)
RGNBLT_CLRMASK_CONT_4:
        CMPI.W    #2,-$96(A6)
        BNE.S     RGNBLT_CLRMASK_CONT_5
        MOVE.L    -$9A(A6),-$50(A6)
        BRA.S     RGNBLT_CLRMASK_NO_4
RGNBLT_CLRMASK_CONT_5:
        CMPI.W    #4,-$96(A6)
        BNE.S     RGNBLT_CLRMASK_NO_3
        MOVE.L    -$9A(A6),-$68(A6)
        BRA.S     RGNBLT_CLRMASK_NO_4
RGNBLT_CLRMASK_NO_3:
        CMPI.W    #8,-$96(A6)
        BNE.S     RGNBLT_CLRMASK_NO_4
        MOVE.L    -$9A(A6),-$80(A6)
RGNBLT_CLRMASK_NO_4:
        MOVE.W    -$94(A6),-$AC(A6)
        MOVE.W    -$90(A6),-$AE(A6)
        MOVE.W    #1,-$B0(A6)
        MOVE.W    #4,-$B2(A6)
        MOVE.W    4(A5),D0
        EXT.L     D0
        MOVE.L    D0,-$BA(A6)
        MOVE.L    -$9A(A6),-$9E(A6)
        CLR.L     D7
        MOVE.W    $18(A6),D2
        BMI.W     RGNBLT_DONE
        BCLR.B    #2,D2
        BEQ.S     RGNBLT_CLRMASK_NO_5
        NOT.L     D7
RGNBLT_CLRMASK_NO_5:
        ANDI.W    #$000F,D2
        MOVEQ     #3,D0
        AND.W     D2,D0
        ADD.W     D0,D2
        LEA       ABCDONE_MODE_TBL(PC),A0
        ADDA.W    0(A0,D2.W),A0
        MOVE.L    A0,-$C0(A6)
        BTST.B    #3,D2
        BEQ.S     RGNBLT_CLRMASK_NO_6
        MOVE.W    8(A5),D2
        MOVEA.L   $14(A6),A0
        LEA       -$40(A6),A1
        MOVEA.L   -$CC(A6),A5
        JSR       PatExpand(PC)
        MOVEA.L   $22(A6),A5
        MOVEQ     #15,D7
        AND.W     -$94(A6),D7
        LSL.W     #2,D7
        MOVE.L    -$40(A6,D7.W),D6
        BRA.W     RGNBLT_GETDST
RGNBLT_CLRMASK_NO_6:
        MOVEA.L   $1E(A6),A2
        MOVEA.L   $26(A6),A3
        MOVE.W    4(A3),D0
        EXT.L     D0
        MOVE.L    D0,-$B6(A6)
        MOVE.L    (A3),D0
        CMP.L     (A5),D0
        BNE.S     RGNBLT_SRCOK
        MOVE.W    (A4),D0
        SUB.W     6(A5),D0
        MOVE.W    (A2),D1
        SUB.W     6(A5),D1
        SUB.W     D1,D0
        BLT.S     RGNBLT_SRCOK
        BGT.S     RGNBLT_CLRMASK_NO_7
        MOVE.W    2(A4),D0
        SUB.W     8(A5),D0
        MOVE.W    2(A2),D1
        SUB.W     8(A3),D1
        SUB.W     D1,D0
        BLE.S     RGNBLT_SRCOK
        NEG.W     -$B2(A6)
        BRA.S     RGNBLT_SRCOK
RGNBLT_CLRMASK_NO_7:
        NEG.W     -$B0(A6)
        NEG.L     -$B6(A6)
        NEG.L     -$BA(A6)
        MOVE.W    -$90(A6),-$AC(A6)
        SUBQ.W    #1,-$AC(A6)
        MOVE.W    -$94(A6),-$AE(A6)
        SUBQ.W    #1,-$AE(A6)
RGNBLT_SRCOK:
        MOVE.W    2(A4),D6
        SUB.W     8(A5),D6
        MOVE.W    2(A2),D1
        SUB.W     8(A3),D1
        SUB.W     D1,D6
        ANDI.W    #$000F,D6
        MOVE.W    -$AC(A6),D0
        SUB.W     (A4),D0
        ADD.W     (A2),D0
        SUB.W     6(A3),D0
        MULU.W    4(A3),D0
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0
        MOVE.W    -$92(A6),D0
        SUB.W     2(A4),D0
        ADD.W     2(A2),D0
        SUB.W     8(A3),D0
        ADD.W     D6,D0
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-$AA(A6)
RGNBLT_GETDST:
        MOVE.W    -$AC(A6),D0
        SUB.W     6(A5),D0
        MULU.W    4(A5),D0
        MOVEA.L   (A5),A0
        ADDA.L    D0,A0
        MOVE.W    -$92(A6),D0
        SUB.W     8(A5),D0
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-$A6(A6)
        TST.W     -$B2(A6)
        BPL.S     RGNBLT_GETDST_NO
        MOVE.W    -$A2(A6),D0
        ASL.W     #2,D0
        EXT.L     D0
        ADD.L     D0,-$A6(A6)
        ADD.L     D0,-$AA(A6)
        ADD.L     D0,-$9E(A6)
RGNBLT_GETDST_NO:
        MOVE.W    -$AC(A6),-$BC(A6)
RGNBLT_NXTMASK:
        JSR       RGNBLT_GOHOME_CONT(PC)
        MOVEA.L   -$AA(A6),A3
        MOVEA.L   -$A6(A6),A5
        MOVEA.L   -$9E(A6),A4
        MOVE.W    -$A2(A6),D2
        MOVEA.L   -$C0(A6),A2
        JMP       (A2)
RGNBLT_NXTMASK_NEXT:
        MOVE.L    -$B6(A6),D0
        ADD.L     D0,-$AA(A6)
        BRA.S     BUMPV
RGNBLT_NXTMASK_NEXT_2:
        ADDQ.W    #4,D7
        ANDI.W    #$003F,D7
        MOVE.L    -$40(A6,D7.W),D6
BUMPV:
        MOVE.L    -$BA(A6),D0
        ADD.L     D0,-$A6(A6)
        MOVE.W    -$BC(A6),D0
        ADD.W     -$B0(A6),D0
        MOVE.W    D0,-$BC(A6)
        CMP.W     -$AE(A6),D0
        BNE.S     RGNBLT_NXTMASK
RGNBLT_DONE:
        MOVEA.L   -$CC(A6),A5
        JSR       ShowCursor(PC)
RGNBLT_GOHOME:
        MOVEA.L   -$8C(A6),SP
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0022,SP
        JMP       (A0)
RGNBLT_GOHOME_CONT:
        MOVE.W    -$96(A6),D0
        MOVE.W    RGNBLT_GOHOME_CONT_2(PC,D0.W),D0
        JMP       RGNBLT_GOHOME_CONT_2(PC,D0.W)
RGNBLT_GOHOME_CONT_2:
        DC.W      $FFE2,$0010,$001E,$003A,$002C,$0074,$00AE,$00E8
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$70(A6),A1
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$70(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     ABLOOP_DONE
        MOVEA.L   -$50(A6),A0
        MOVEA.L   -$68(A6),A1
        MOVEA.L   -$9A(A6),A2
        MOVE.W    -$A2(A6),D1
ABLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,ABLOOP
ABLOOP_DONE:
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     ACLOOP_DONE
        MOVEA.L   -$50(A6),A0
        MOVEA.L   -$80(A6),A1
        MOVEA.L   -$9A(A6),A2
        MOVE.W    -$A2(A6),D1
ACLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,ACLOOP
ACLOOP_DONE:
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$70(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     BCLOOP_DONE
        MOVEA.L   -$68(A6),A0
        MOVEA.L   -$80(A6),A1
        MOVEA.L   -$9A(A6),A2
        MOVE.W    -$A2(A6),D1
BCLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,BCLOOP
BCLOOP_DONE:
        RTS
        MOVE.W    -$BC(A6),D0
        LEA       -$58(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-$CE(A6)
        LEA       -$70(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        LEA       -$88(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,-$CE(A6)
        BEQ.S     ABCLOOP_CONT
        MOVEA.L   -$50(A6),A0
        MOVEA.L   -$68(A6),A1
        MOVEA.L   -$80(A6),A2
        MOVEA.L   -$9A(A6),A3
        MOVE.W    -$A2(A6),D1
ABCLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,ABCLOOP
ABCLOOP_CONT:
        RTS
ABCDONE_MODE_TBL:
        DC.W      $0010,$0040,$0068,$0090,$00BA,$00D0,$00DE,$00EC
ABCDONE_LOOP:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        MOVE.L    (A4),D1
        ADDA.W    -$B2(A6),A4
        AND.L     D1,D0
        NOT.L     D1
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_2:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A4),D0
        ADDA.W    -$B2(A6),A4
        OR.L      D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP_2
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_3:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A4),D0
        ADDA.W    -$B2(A6),A4
        EOR.L     D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP_3
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_4:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -$B2(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A4),D0
        ADDA.W    -$B2(A6),A4
        NOT.L     D0
        AND.L     D0,(A5)
        ADDA.W    -$B2(A6),A5
        DBF       D2,ABCDONE_LOOP_4
        BRA.W     RGNBLT_NXTMASK_NEXT
ABCDONE_LOOP_5:
        MOVE.L    D6,D0
        MOVE.L    (A4)+,D1
        AND.L     D1,D0
        NOT.L     D1
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,ABCDONE_LOOP_5
        BRA.W     RGNBLT_NXTMASK_NEXT_2
ABCDONE_LOOP_6:
        MOVE.L    D6,D0
        AND.L     (A4)+,D0
        OR.L      D0,(A5)+
        DBF       D2,ABCDONE_LOOP_6
        BRA.W     RGNBLT_NXTMASK_NEXT_2
ABCDONE_LOOP_7:
        MOVE.L    D6,D0
        AND.L     (A4)+,D0
        EOR.L     D0,(A5)+
        DBF       D2,ABCDONE_LOOP_7
        BRA.W     RGNBLT_NXTMASK_NEXT_2
ABCDONE_LOOP_8:
        MOVE.L    D6,D0
        AND.L     (A4)+,D0
        NOT.L     D0
        AND.L     D0,(A5)+
        DBF       D2,ABCDONE_LOOP_8
        BRA.W     RGNBLT_NXTMASK_NEXT_2
