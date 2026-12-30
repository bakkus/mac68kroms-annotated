; StretchBits.s
; StretchBits
; $009E2C-$00A4DC

StretchBits:
        LINK.W    A6,#-$94
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,-$6C(A6)
        MOVEA.L   $16(A6),A0
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        SWAP      D0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        MOVEA.L   $1A(A6),A0
        MOVE.W    4(A0),D1
        SUB.W     (A0),D1
        SWAP      D1
        MOVE.W    6(A0),D1
        SUB.W     2(A0),D1
        CMP.L     D0,D1
        BNE.S     STRETCHBITS_CONT
XRGNBLT:
        MOVE.L    $22(A6),-(SP)
        MOVE.L    $1E(A6),-(SP)
        MOVE.L    $1A(A6),-(SP)
        MOVE.L    $16(A6),-(SP)
        MOVE.W    $14(A6),-(SP)
        MOVE.L    -$94(A6),-(SP)
        MOVE.L    $10(A6),-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       RgnBlt(PC)
        JMP       STRETCHBITS_GOHOME(PC)
STRETCHBITS_CONT:
        MOVE.W    $14(A6),-(SP)
        MOVE.L    -$94(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,-$94(A6)
        MOVE.W    (SP)+,D2
        MOVE.W    D2,D3
        ANDI.W    #8,D3
        BNE.S     XRGNBLT
        MOVE.W    D2,$14(A6)
        MOVE.L    D0,-4(A6)
        MOVE.L    D1,-8(A6)
        MOVEA.L   $1E(A6),A3
        MOVE.L    $16(A6),-(SP)
        PEA       6(A3)
        MOVEA.L   $10(A6),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVEA.L   $C(A6),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVEA.L   8(A6),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVE.W    #5,-(SP)
        PEA       -$14(A6)
        JSR       RSect(PC)
        BEQ.W     STRETCHBITS_GOHOME
        PEA       -$14(A6)
STRETCHBITS_CONT_2:
        MOVE.L    6(A3),-(SP)
        JSR       ShieldCursor(PC)
        MOVEA.L   $16(A6),A0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        MOVE.W    D0,-2(A6)
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-4(A6)
        MOVEA.L   $1A(A6),A0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        MOVE.W    D0,-6(A6)
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-8(A6)
        MOVE.W    -6(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-$1E(A6)
        CLR.L     -(SP)
CLRSRC:
        CLR.L     -(SP)
        DBF       D0,CLRSRC
        MOVE.L    SP,-$18(A6)
        MOVE.W    -2(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-$20(A6)
        CLR.L     -(SP)
        CLR.L     -(SP)
CLRDST:
        CLR.L     -(SP)
        DBF       D0,CLRDST
        MOVE.L    SP,-$1C(A6)
        MOVEA.L   $16(A6),A0
        MOVE.W    2(A0),D1
        SUB.W     8(A3),D1
        ANDI.W    #$FFF0,D1
        ADD.W     8(A3),D1
        MOVE.W    D1,-$74(A6)
        MOVE.W    -$E(A6),D0
        SUB.W     D1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-$76(A6)
CLRDST_LOOP:
        CLR.L     -(SP)
        DBF       D0,CLRDST_LOOP
        MOVE.L    SP,-$72(A6)
        MOVE.W    #$8001,-$2A(A6)
        MOVE.W    #$8001,-$42(A6)
        MOVE.W    #$8001,-$5A(A6)
        MOVE.W    #$7FFF,-$28(A6)
        MOVE.W    #$7FFF,-$40(A6)
        MOVE.W    #$7FFF,-$58(A6)
        CLR.W     -$6E(A6)
        MOVEA.L   $10(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #$000A,(A0)
        BEQ.S     CLRDST_CONT
        ADDQ.W    #2,-$6E(A6)
        LEA       -$38(A6),A1
        MOVE.W    -$12(A6),D0
        MOVE.W    -$E(A6),D1
        MOVE.W    -$74(A6),D2
        JSR       InitRgn(PC)
CLRDST_CONT:
        MOVEA.L   $C(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #$000A,(A0)
        BEQ.S     CLRDST_CONT_2
        ADDQ.W    #4,-$6E(A6)
        LEA       -$50(A6),A1
        MOVE.W    -$12(A6),D0
        MOVE.W    -$E(A6),D1
        MOVE.W    -$74(A6),D2
        JSR       InitRgn(PC)
CLRDST_CONT_2:
        MOVEA.L   8(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #$000A,(A0)
        BEQ.S     CLRDST_CONT_3
        ADDQ.W    #8,-$6E(A6)
        LEA       -$68(A6),A1
        MOVE.W    -$12(A6),D0
        MOVE.W    -$E(A6),D1
        MOVE.W    -$74(A6),D2
        JSR       InitRgn(PC)
CLRDST_CONT_3:
        TST.W     -$6E(A6)
        BNE.S     CLRDST_NO
        MOVEA.L   -$72(A6),A0
        MOVE.W    -$12(A6),D3
        SUB.W     -$74(A6),D3
        MOVE.W    -$E(A6),D4
        SUB.W     -$74(A6),D4
        JSR       XorSlab(PC)
CLRDST_NO:
        CLR.L     D7
        MOVE.W    $14(A6),D2
        BMI.W     STRETCHBITS_DONE
        BCLR.B    #2,D2
        BEQ.S     CLRDST_CONT_4
        NOT.L     D7
CLRDST_CONT_4:
        CMPI.W    #7,D2
        BGT.W     STRETCHBITS_DONE
        MOVE.W    D2,D0
        ANDI.W    #3,D0
        ADD.W     D0,D2
        LEA       STRETCH_RGN_TBL(PC),A0
        ADDA.W    0(A0,D2.W),A0
        MOVE.L    A0,-$90(A6)
        MOVEA.L   $22(A6),A2
        MOVE.W    4(A2),D0
        EXT.L     D0
        MOVE.L    D0,-$82(A6)
        MOVE.W    $A(A2),D1
        SUB.W     6(A2),D1
        MULU.W    D0,D1
        ADD.L     (A2),D1
        ADDQ.L    #2,D1
        MOVE.L    D1,-$8A(A6)
        MOVEA.L   $1A(A6),A0
        MOVE.W    2(A0),D1
        SUB.W     8(A2),D1
        MOVE.W    D1,D5
        NEG.W     D5
        ANDI.W    #$000F,D5
        MOVE.W    (A0),D0
        SUB.W     6(A2),D0
        MULU.W    4(A2),D0
        MOVEA.L   (A2),A0
        ADDA.L    D0,A0
        ADD.W     D5,D1
        ASR.W     #4,D1
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-$7A(A6)
        MOVE.W    4(A3),D0
        EXT.L     D0
        MOVE.L    D0,-$86(A6)
        MOVEA.L   $16(A6),A0
        MOVE.W    (A0),-$8C(A6)
        MOVE.W    2(A0),D1
        SUB.W     8(A3),D1
        MOVEQ     #15,D6
        AND.W     D1,D6
        MOVE.W    -$14(A6),D0
        SUB.W     6(A3),D0
        MULU.W    4(A3),D0
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0
        ASR.W     #4,D1
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-$7E(A6)
        MOVE.W    -8(A6),D0
        LSR.W     #1,D0
        NEG.W     D0
        MOVE.W    D0,-$C(A6)
NEXTSRC:
        MOVEA.L   -$7A(A6),A0
        CMPA.L    -$8A(A6),A0
        BCC.W     STRETCHBITS_DONE
        MOVEA.L   -$18(A6),A1
        MOVE.W    -$1E(A6),D1
NEXTSRC_LOOP:
        MOVE.L    -2(A0),D0
        LSR.L     D5,D0
        MOVE.W    D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0
        MOVE.W    D0,(A1)+
        DBF       D1,NEXTSRC_LOOP
        MOVE.L    -$82(A6),D2
        ADD.L     D2,-$7A(A6)
        MOVE.W    -4(A6),D0
        ADD.W     D0,-$C(A6)
        BGT.S     SRCLOOP_EXIT
SRCLOOP:
        MOVEA.L   -$7A(A6),A0
        CMPA.L    -$8A(A6),A0
        BCC.W     SRCLOOP_EXIT
        MOVEA.L   -$18(A6),A1
        MOVE.W    -$1E(A6),D1
SRCLOOP_LOOP:
        MOVE.L    -2(A0),D0
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        DBF       D1,SRCLOOP_LOOP
        ADD.L     D2,-$7A(A6)
        MOVE.W    -4(A6),D0
        ADD.W     D0,-$C(A6)
        BLE.S     SRCLOOP
SRCLOOP_EXIT:
        MOVE.L    -$18(A6),-(SP)
        MOVE.L    -$1C(A6),-(SP)
        MOVE.W    -$20(A6),-(SP)
        MOVE.W    -2(A6),-(SP)
        MOVE.W    -6(A6),-(SP)
        JSR       STRETCH_ROW(PC)
STRETCHBITS_NXTMASK:
        MOVE.W    -$8C(A6),D0
        CMP.W     -$14(A6),D0
        BLT.S     NEXTDST_SKIP
        JSR       STRETCHBITS_GOHOME_CONT(PC)
        MOVEA.L   -$1C(A6),A3
        MOVEA.L   -$7E(A6),A4
        MOVEA.L   -$72(A6),A2
        MOVE.W    -$76(A6),D2
        MOVEA.L   -$90(A6),A0
        JMP       (A0)
NEXTDST:
        MOVE.L    -$86(A6),D0
        ADD.L     D0,-$7E(A6)
NEXTDST_SKIP:
        ADDQ.W    #1,-$8C(A6)
        MOVE.W    -$8C(A6),D0
        CMP.W     -$10(A6),D0
        BEQ.S     STRETCHBITS_DONE
        MOVE.W    -8(A6),D0
        SUB.W     D0,-$C(A6)
        BGE.S     STRETCHBITS_NXTMASK
        BRA.W     NEXTSRC
STRETCHBITS_DONE:
        JSR       ShowCursor(PC)
STRETCHBITS_GOHOME:
        MOVEA.L   -$6C(A6),SP
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$001E,SP
        JMP       (A0)
STRETCHBITS_GOHOME_CONT:
        MOVE.W    -$6E(A6),D0
        MOVE.W    STRETCHBITS_GOHOME_CONT_2(PC,D0.W),D0
        JMP       STRETCHBITS_GOHOME_CONT_2(PC,D0.W)
STRETCHBITS_GOHOME_CONT_2:
        DC.W      $0010,$0012,$0026,$004E,$003A,$0084,$00BA,$00F0
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$38(A6),A1
        MOVE.L    -$72(A6),8(A1)
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$50(A6),A1
        MOVE.L    -$72(A6),8(A1)
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$68(A6),A1
        MOVE.L    -$72(A6),8(A1)
        JSR       SeekRgn(PC)
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$38(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -$50(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_AB_DONE
        MOVEA.L   -$30(A6),A0
        MOVEA.L   -$48(A6),A1
        MOVEA.L   -$72(A6),A2
        MOVE.W    -$76(A6),D1
RGN_AND_AB:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,RGN_AND_AB
RGN_AND_AB_DONE:
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$38(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -$68(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_AC_DONE
        MOVEA.L   -$30(A6),A0
        MOVEA.L   -$60(A6),A1
        MOVEA.L   -$72(A6),A2
        MOVE.W    -$76(A6),D1
RGN_AND_AC:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,RGN_AND_AC
RGN_AND_AC_DONE:
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$50(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -$68(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_BC_DONE
        MOVEA.L   -$48(A6),A0
        MOVEA.L   -$60(A6),A1
        MOVEA.L   -$72(A6),A2
        MOVE.W    -$76(A6),D1
RGN_AND_BC:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,RGN_AND_BC
RGN_AND_BC_DONE:
        RTS
        MOVE.W    -$8C(A6),D0
        LEA       -$38(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -$50(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)
        LEA       -$68(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     RGN_AND_ABC_DONE
        MOVEA.L   -$30(A6),A0
        MOVEA.L   -$48(A6),A1
        MOVEA.L   -$60(A6),A2
        MOVEA.L   -$72(A6),A3
        MOVE.W    -$76(A6),D1
RGN_AND_ABC:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,RGN_AND_ABC
RGN_AND_ABC_DONE:
        RTS
STRETCH_RGN_TBL:
        DC.W      $0008,$002C,$0048,$0064
STRETCHBLT_NEXT_COPY:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        MOVE.L    (A2)+,D1
        AND.L     D1,D0
        NOT.L     D1
        AND.L     (A4),D1
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_COPY
        BRA.W     NEXTDST
STRETCHBLT_NEXT_OR:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        OR.L      D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_OR
        BRA.W     NEXTDST
STRETCHBLT_NEXT_XOR:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        EOR.L     D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_XOR
        BRA.W     NEXTDST
STRETCHBLT_NEXT_BIC:
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        NOT.L     D0
        AND.L     D0,(A4)+
        DBF       D2,STRETCHBLT_NEXT_BIC
        BRA.W     NEXTDST
XorSlab:
        MOVE.W    D3,D0
        JSR       BitMask(PC)
        MOVE.W    D0,D5
        MOVE.W    D4,D0
        JSR       LeftMask(PC)
        MOVE.W    D0,D6
        ASR.W     #4,D3
        ADDA.W    D3,A0
        ADDA.W    D3,A0
        ASR.W     #4,D4
        SUB.W     D3,D4
        BGT.S     XORSLAB_NOTIN1
        AND.W     D5,D6
        EOR.W     D6,(A0)
        RTS
XORSLAB_NOTIN1:
        EOR.W     D5,(A0)+
        BRA.S     XORSLAB_INVLONG_CONT
XORSLAB_INVLONG:
        NOT.L     (A0)+
XORSLAB_INVLONG_CONT:
        SUBQ.W    #2,D4
        BGT.S     XORSLAB_INVLONG
        BLT.S     XORSLAB_ENDWORD
        NOT.W     (A0)+
XORSLAB_ENDWORD:
        EOR.W     D6,(A0)
        RTS
STRETCH_ROW:
        LINK.W    A6,#0
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.W    $A(A6),D3
        BEQ.W     STRETCH_ROW_EXIT
        MOVE.W    8(A6),D4
        BEQ.W     STRETCH_ROW_EXIT
        MOVEA.L   $12(A6),A0
        MOVEA.L   $E(A6),A1
        MOVE.W    $C(A6),D0
        ADDQ.W    #1,D0
        LSL.W     #2,D0
        MOVEA.L   A1,A3
        ADDA.W    D0,A3
        MOVE.W    D3,D0
        SUB.W     D4,D0
        BNE.S     STRETCH_SCALE
STRETCH_COPY:
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        CMPA.L    A3,A1
        BCS.S     STRETCH_COPY
        BRA.W     STRETCH_ROW_EXIT
STRETCH_SCALE:
        BGT.W     STRETCH_GROW
        ADD.W     D3,D0
        ADD.W     D3,D0
        BEQ.S     STRETCH_SHRINK_INIT
        BRA.W     STRETCH_GENGROW
STRETCH_SHRINK_INIT:
        MOVE.L    #$E0000000,D7
STRETCH_SHRINK_NEXT:
        MOVE.B    (A0)+,D0
        LSL.L     #$8,D0
        MOVE.B    (A0)+,D0
        LSL.L     #$8,D0
        MOVE.B    (A0)+,D0
        LSL.L     #$8,D0
        MOVEQ     #7,D2
STRETCH_SHRINK_INNER:
        ADD.L     D7,D0
        ADDX.W    D1,D1
        LSL.L     #$3,D0
        DBF       D2,STRETCH_SHRINK_INNER
        MOVE.B    D1,(A1)+
        CMPA.L    A3,A1
        BCS.S     STRETCH_SHRINK_NEXT
        BRA.W     STRETCH_ROW_EXIT
STRETCH_GROW:
        SUB.W     D4,D0
        BEQ.W     QRTR2_LOOP_2
        BRA.W     STRETCH_GENGROW
QRTR2_LOOP_2:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1
        MOVE.B    NIBBLE_DOUBLE_TBL(PC,D1.W),(A1)+
        ANDI.W    #$000F,D0
        MOVE.B    NIBBLE_DOUBLE_TBL(PC,D0.W),(A1)+
        CMPA.L    A3,A1
        BCS.S     QRTR2_LOOP_2
        BRA.W     STRETCH_ROW_EXIT
NIBBLE_DOUBLE_TBL:
        DC.W      $0003,$0C0F
        DC.B      '03<?'
        DC.W      $C0C3,$CCCF,$F0F3,$FCFF
STRETCH_GENGROW:
        MOVE.L    #$80000000,D0
        MOVEQ     #1,D1
        MOVE.W    D4,D2
        LSR.W     #1,D2
        NEG.W     D2
STRETCH_GENGROW_2:
        ADD.L     D0,D0
        BCC.S     STRETCH_GENGROW_3
        BNE.S     STRETCH_GENGROW_NO
        MOVE.L    (A0)+,D0
        ADDX.L    D0,D0
        BCS.S     STRETCH_GENGROW_NO
STRETCH_GENGROW_3:
        ADD.W     D3,D2
        BLT.S     STRETCH_GENGROW_2
        CLR.W     D5
        BRA.S     STRETCH_GENGROW_5
STRETCH_GENGROW_4:
        ADD.L     D0,D0
        BNE.S     STRETCH_GENGROW_NO
        MOVE.L    (A0)+,D0
        ADDX.L    D0,D0
STRETCH_GENGROW_NO:
        ADD.W     D3,D2
        BLT.S     STRETCH_GENGROW_4
        MOVEQ     #1,D5
STRETCH_GENGROW_5:
        ADD.L     D1,D1
        BCC.S     STRETCH_GENGROW_6
        ADD.W     D5,D1
        MOVE.L    D1,(A1)+
        CMPA.L    A3,A1
        BCC.W     STRETCH_ROW_EXIT
        MOVEQ     #1,D1
        BRA.S     STRETCH_GENGROW_7
STRETCH_GENGROW_6:
        ADD.W     D5,D1
STRETCH_GENGROW_7:
        SUB.W     D4,D2
        BGT.S     STRETCH_GENGROW_5
        BRA.S     STRETCH_GENGROW_2
STRETCH_ROW_EXIT:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP
        JMP       (A0)
