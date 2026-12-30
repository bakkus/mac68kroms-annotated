; DrawLine.s
; Line drawing
; $0068FE-$006E1C

DrawLine:
        LINK.W    A6,#-$C0
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-$74(A6)
        MOVE.L    A5,-$B6(A6)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3
        TST.W     $42(A3)
        BLT.W     DRAWLINE_GOHOME
        MOVE.L    A3,-$BA(A6)
        MOVEQ     #-8,D0
        AND.W     $38(A3),D0
        CMPI.W    #8,D0
        BNE.W     DRAWLINE_GOHOME
        MOVE.W    $38(A3),-(SP)
        PEA       $3A(A3)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,-$C0(A6)
        MOVE.W    (SP)+,-$BC(A6)
        MOVEA.L   A3,A5
        MOVEA.L   $1C(A5),A2
        MOVEA.L   (A2),A2
        MOVEA.L   $18(A5),A3
        MOVEA.L   (A3),A3
        MOVE.W    $C(A6),D1
        MOVE.W    $E(A6),D2
        MOVE.W    8(A6),D3
        MOVE.W    $A(A6),D4
        CMP.W     D3,D1
        BLE.S     DRAWLINE_NOPEN
        EXG       D1,D3
DRAWLINE_NOPEN:
        CMP.W     D4,D2
        BLE.S     VOK2_NO
        EXG       D2,D4
VOK2_NO:
        ADD.W     $36(A5),D4
        ADD.W     $34(A5),D3
        MOVE.W    D1,-$7C(A6)
        MOVE.W    D2,-$7A(A6)
        MOVE.W    D3,-$78(A6)
        MOVE.W    D4,-$76(A6)
        PEA       -$7C(A6)
        PEA       8(A5)
        PEA       2(A2)
        PEA       2(A3)
        MOVE.W    #4,-(SP)
        PEA       -$84(A6)
        JSR       RSect(PC)
        BEQ.W     DRAWLINE_GOHOME
        PEA       -$84(A6)
        MOVE.L    8(A5),-(SP)
        MOVEA.L   -$B6(A6),A5
        JSR       ShieldCursor(PC)
        MOVEA.L   -$BA(A6),A5
        MOVE.W    $C(A6),D1
        MOVE.W    $E(A6),D2
        MOVE.W    8(A6),D3
        MOVE.W    $A(A6),D4
        CMP.W     D2,D4
        BEQ.S     DRAWLINE_HVCHECK
        CMP.W     D1,D3
        BGT.S     SLANTED
        BLT.S     VSWAP
DRAWLINE_HVCHECK:
        CMPI.L    #$10001,$34(A5)
        BNE.S     DRAWLINE_USERGN
        MOVEA.L   -$C0(A6),A0
        MOVE.L    (A0)+,D0
        BEQ.S     DRAWLINE_PATOK
        CMPI.L    #$FFFFFFFF,D0
        BNE.S     DRAWLINE_USERGN
DRAWLINE_PATOK:
        CMP.L     (A0)+,D0
        BNE.S     DRAWLINE_USERGN
        CMPI.W    #$000A,(A2)
        BNE.S     DRAWLINE_USERGN
        CMPI.W    #$000A,(A3)
        BEQ.W     DRAWLINE_ABLOOP_CONT
DRAWLINE_USERGN:
        PEA       2(A5)
        PEA       2(A5)
        PEA       -$84(A6)
        PEA       -$84(A6)
        MOVE.W    $38(A5),-(SP)
        PEA       $3A(A5)
        MOVE.L    $1C(A5),-(SP)
        MOVE.L    $18(A5),-(SP)
        MOVE.W    #$000A,-$86(A6)
        LEA       -$86(A6),A0
        MOVE.L    A0,-$8A(A6)
        PEA       -$8A(A6)
        MOVEA.L   -$B6(A6),A5
        JSR       RgnBlt(PC)
        BRA.W     DRAWLINE_DONE
VSWAP:
        EXG       D1,D3
        EXG       D2,D4
SLANTED:
        MOVE.W    D3,D0
        ADD.W     $34(A5),D0
        CMP.W     2(A2),D0
        BLE.W     DRAWLINE_DONE
        CMP.W     6(A2),D1
        BGE.W     DRAWLINE_DONE
        MOVE.W    D2,-$90(A6)
        MOVE.W    #$8000,-$8E(A6)
        MOVE.L    -$90(A6),-$94(A6)
        MOVE.W    $36(A5),D0
        BLE.W     DRAWLINE_DONE
        ADD.W     D0,-$94(A6)
        MOVE.W    $34(A5),D6
        BLE.W     DRAWLINE_DONE
        CLR.L     -(SP)
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D7
        MOVE.L    D7,-$98(A6)
        CLR.L     -(SP)
        CLR.W     -(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    D7,-(SP)
        JSR       FixMul(PC)
        MOVE.L    (SP)+,D6
        MOVE.L    D7,D0
        ASR.L     #$1,D0
        ADD.L     D0,-$90(A6)
        ADD.L     D0,-$94(A6)
        TST.L     D7
        BMI.S     NEGSLOPE
        SUB.L     D6,-$90(A6)
        CMPI.L    #$10000,D7
        BGE.S     DRAWLINE_PSLOPE_HI
        ADD.L     D7,-$90(A6)
        BRA.S     NEGSLOPE_LOOP
DRAWLINE_PSLOPE_HI:
        SUBQ.W    #1,-$94(A6)
        BRA.S     NEGSLOPE_LOOP
NEGSLOPE:
        SUB.L     D6,-$94(A6)
        CMPI.L    #$FFFF0000,D7
        BLT.S     NEGSLOPE_FLIP
        ADD.L     D7,-$94(A6)
        BRA.S     NEGSLOPE_LOOP
NEGSLOPE_FLIP:
        ADDQ.W    #1,-$90(A6)
NEGSLOPE_LOOP:
        MOVE.W    -$84(A6),D1
        MOVE.W    -$82(A6),D2
        MOVE.W    -$80(A6),D3
        MOVE.W    -$7E(A6),D4
        CMP.W     -$7C(A6),D1
        BEQ.S     NEGSLOPE_OK
        MOVE.W    D1,D0
        SUB.W     -$7C(A6),D0
        MOVE.L    D7,D5
        SWAP      D5
        MULS.W    D0,D5
        SWAP      D5
        CLR.W     D5
        MOVE.L    D7,D6
        MULU.W    D0,D6
        ADD.L     D6,D5
        ADD.L     D5,-$90(A6)
        ADD.L     D5,-$94(A6)
NEGSLOPE_OK:
        MOVE.W    #$8001,-$A(A6)
        MOVE.W    #$8001,-$22(A6)
        MOVE.W    #$7FFF,-8(A6)
        MOVE.W    #$7FFF,-$20(A6)
        MOVE.W    -$82(A6),D2
        SUB.W     $A(A5),D2
        ANDI.W    #$FFF0,D2
        ADD.W     $A(A5),D2
        MOVE.W    D2,-$A6(A6)
        MOVE.W    -$7E(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0
        MOVE.W    D0,-$A8(A6)
DRAWLINE_CLRMASK:
        CLR.L     -(SP)
        DBF       D0,DRAWLINE_CLRMASK
        MOVE.L    SP,-$A4(A6)
        CLR.W     -$8C(A6)
        CMPI.W    #$000A,(A2)
        BEQ.S     DRAWLINE_INITRGN1
        ADDQ.W    #2,-$8C(A6)
        MOVEA.L   A2,A0
        LEA       -$18(A6),A1
        MOVE.W    -$82(A6),D0
        MOVE.W    -$7E(A6),D1
        MOVE.W    -$A6(A6),D2
        JSR       InitRgn(PC)
DRAWLINE_INITRGN1:
        CMPI.W    #$000A,(A3)
        BEQ.S     DRAWLINE_INITRGN2
        ADDQ.W    #4,-$8C(A6)
        MOVEA.L   A3,A0
        LEA       -$30(A6),A1
        MOVE.W    -$82(A6),D0
        MOVE.W    -$7E(A6),D1
        MOVE.W    -$A6(A6),D2
        JSR       InitRgn(PC)
DRAWLINE_INITRGN2:
        TST.W     -$8C(A6)
        BNE.S     DRAWLINE_PIXADDR
        MOVEA.L   -$A4(A6),A0
        MOVE.W    -$82(A6),D3
        SUB.W     -$A6(A6),D3
        MOVE.W    -$7E(A6),D4
        SUB.W     -$A6(A6),D4
        JSR       XorSlab(PC)
DRAWLINE_PIXADDR:
        MOVE.W    -$84(A6),D1
        SUB.W     8(A5),D1
        MULU.W    6(A5),D1
        ADD.L     2(A5),D1
        SUB.W     $A(A5),D2
        LSR.W     #3,D2
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-$AC(A6)
        CLR.L     D7
        MOVE.W    -$BC(A6),D2
        BCLR.B    #2,D2
        BEQ.S     DRAWLINE_SLAB_MODE
        NOT.L     D7
DRAWLINE_SLAB_MODE:
        JSR       SlabMode(PC)
        MOVE.L    A0,-$B2(A6)
        MOVE.W    $A(A5),D2
        MOVEA.L   -$C0(A6),A0
        LEA       -$70(A6),A1
        MOVEA.L   -$B6(A6),A5
        JSR       PatExpand(PC)
        MOVEA.L   -$BA(A6),A5
        MOVEQ     #15,D7
        AND.W     -$84(A6),D7
        LSL.W     #2,D7
        MOVE.L    -$70(A6,D7.W),D6
        MOVE.W    -$A6(A6),D1
        SUB.W     D1,-$90(A6)
        SUB.W     D1,-$94(A6)
        SUB.W     D1,-$82(A6)
        SUB.W     D1,-$7E(A6)
        MOVE.W    -$84(A6),-$AE(A6)
DRAWLINE_ROW_LOOP:
        JSR       DRAWLINE_ROWLOOP(PC)
        MOVE.W    -$90(A6),D1
        MOVE.W    -$94(A6),D2
        MOVEA.L   -$B2(A6),A0
        MOVEA.L   -$AC(A6),A1
        MOVEA.L   -$A4(A6),A2
        LEA       -$84(A6),A3
        JSR       DrawSlab(PC)
        ADDQ.W    #4,D7
        ANDI.W    #$003F,D7
        MOVE.L    -$70(A6,D7.W),D6
        MOVE.W    6(A5),D0
        EXT.L     D0
        ADD.L     D0,-$AC(A6)
        MOVE.L    -$98(A6),D0
        ADD.L     D0,-$90(A6)
        ADD.L     D0,-$94(A6)
        ADDQ.W    #1,-$AE(A6)
        MOVE.W    -$AE(A6),D0
        CMP.W     -$80(A6),D0
        BLT.S     DRAWLINE_ROW_LOOP
DRAWLINE_DONE:
        MOVEA.L   -$B6(A6),A5
        JSR       ShowCursor(PC)
DRAWLINE_GOHOME:
        MOVEA.L   -$74(A6),SP
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
DRAWLINE_ROWLOOP:
        MOVE.W    -$8C(A6),D0
        MOVE.W    DRAWLINE_ROWLOOP_CONT(PC,D0.W),D0
        JMP       DRAWLINE_ROWLOOP_CONT(PC,D0.W)
DRAWLINE_ROWLOOP_CONT:
        DC.W      $0008,$000A
        ORI.B     #$32,(A6)+
        RTS
        MOVE.W    -$AE(A6),D0
        LEA       -$18(A6),A1
        JSR       SeekRgn(PC)
        MOVE.L    8(A1),-$A4(A6)
        RTS
        MOVE.W    -$AE(A6),D0
        LEA       -$30(A6),A1
        JSR       SeekRgn(PC)
        MOVE.L    8(A1),-$A4(A6)
        RTS
        MOVE.W    -$AE(A6),D0
        LEA       -$18(A6),A1
        JSR       SeekRgn(PC)
        LEA       -$30(A6),A1
        JSR       SeekRgn(PC)
        MOVEA.L   -$10(A6),A0
        MOVEA.L   -$28(A6),A1
        MOVEA.L   -$A4(A6),A2
        MOVE.W    -$A8(A6),D1
DRAWLINE_ABLOOP:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,DRAWLINE_ABLOOP
        RTS
DRAWLINE_ABLOOP_CONT:
        MOVE.W    -$BC(A6),D5
        TST.W     D0
        BNE.S     DRAWLINE_ABLOOP_NO
        EORI.W    #4,D5
DRAWLINE_ABLOOP_NO:
        CMPI.W    #$000C,D5
        BGT.W     DRAWLINE_DONE
        CMP.W     D1,D3
        BNE.W     HSET_LOOP_END_2
        BSR.W     VSET_NEXT
        JSR       BitMask(PC)
        MOVE.W    D0,D6
        MOVE.W    -$7E(A6),D2
        SUB.W     $A(A5),D2
        MOVE.W    D2,D0
        JSR       LeftMask(PC)
        MOVE.W    D0,D3
        LSR.W     #4,D2
        CMPI.W    #$000A,D5
        BLT.S     HSET
        BEQ.S     HTOGL
        NOT.W     D6
        NOT.W     D3
        SUB.W     D1,D2
        BEQ.S     DRAWLINE_ABLOOP_CONT_5
        AND.W     D6,(A4)+
        CLR.L     D6
        SUBQ.W    #1,D2
        BEQ.S     DRAWLINE_ABLOOP_CONT_5
        LSR.W     #1,D2
        BCC.S     DRAWLINE_ABLOOP_CONT_3
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     DRAWLINE_ABLOOP_CONT_4
DRAWLINE_ABLOOP_CONT_2:
        MOVE.L    D6,(A4)+
DRAWLINE_ABLOOP_CONT_3:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
DRAWLINE_ABLOOP_CONT_4:
        BGT.S     DRAWLINE_ABLOOP_CONT_2
        BEQ.S     DRAWLINE_ABLOOP_CONT_3
DRAWLINE_ABLOOP_CONT_5:
        OR.W      D3,D6
        AND.W     D6,(A4)
        BRA.W     DRAWLINE_DONE
HTOGL:
        SUB.W     D1,D2
        BEQ.S     HTOGL_END
        EOR.W     D6,(A4)+
        MOVEQ     #-1,D6
        SUBQ.W    #1,D2
        BEQ.S     HTOGL_END
        LSR.W     #1,D2
        BCC.S     HTOGL_DBL_LONG
        EOR.W     D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     HTOGL_LOOP_END
HTOGL_NEXT_LONG:
        NOT.L     (A4)+
HTOGL_DBL_LONG:
        NOT.L     (A4)+
        SUBQ.W    #2,D2
HTOGL_LOOP_END:
        BGT.S     HTOGL_NEXT_LONG
        BEQ.S     HTOGL_DBL_LONG
HTOGL_END:
        AND.W     D3,D6
        EOR.W     D6,(A4)
        BRA.W     DRAWLINE_DONE
HSET:
        SUB.W     D1,D2
        BEQ.S     HSET_END
        OR.W      D6,(A4)+
        MOVEQ     #-1,D6
        SUBQ.W    #1,D2
        BEQ.S     HSET_END
        LSR.W     #1,D2
        BCC.S     HSET_DBL_LONG
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     HSET_LOOP_END
HSET_NEXT_LONG:
        MOVE.L    D6,(A4)+
HSET_DBL_LONG:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
HSET_LOOP_END:
        BGT.S     HSET_NEXT_LONG
        BEQ.S     HSET_DBL_LONG
HSET_END:
        AND.W     D3,D6
        OR.W      D6,(A4)
        BRA.W     DRAWLINE_DONE
HSET_LOOP_END_2:
        CMP.W     D2,D4
        BSR.W     VSET_NEXT
        JSR       LEFTMASK_CONT(PC)
        MOVE.W    -$80(A6),D1
        SUB.W     -$84(A6),D1
        SUBQ.W    #1,D1
        CMPI.W    #$000A,D5
        BLT.S     VSET
        BEQ.S     VTOGL
        NOT.W     D0
VCLR:
        AND.W     D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,VCLR
        BRA.W     DRAWLINE_DONE
VTOGL:
        EOR.W     D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,VTOGL
        BRA.W     DRAWLINE_DONE
VSET:
        OR.W      D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,VSET
        BRA.W     DRAWLINE_DONE
VSET_NEXT:
        MOVE.W    -$84(A6),D1
        MOVE.W    -$82(A6),D2
        MOVEA.L   2(A5),A4
        MOVE.W    D1,D0
        SUB.W     8(A5),D0
        MOVE.W    6(A5),D7
        MULU.W    D7,D0
        ADDA.L    D0,A4
        MOVE.W    D2,D0
        SUB.W     $A(A5),D0
        MOVE.W    D0,D1
        LSR.W     #4,D1
        ADDA.W    D1,A4
        ADDA.W    D1,A4
        RTS
