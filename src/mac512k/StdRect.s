; StdRect.s
; Rectangles, ovals' frames, and round-rect setup
; $006F1C-$007342

StdRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    $C(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDRECT_NOTPIC
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEQ     #48,D0
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       PutPicRect(PC)
STDRECT_NOTPIC:
        MOVE.L    8(A6),-(SP)
        TST.B     D7
        BNE.S     STDRECT_NOTFR
        TST.L     $60(A3)
        BEQ.S     STDRECT_NOTRGN
        MOVE.L    8(A6),-(SP)
        MOVE.L    -$94(A4),-(SP)
        PEA       -$96(A4)
        PEA       -$98(A4)
        JSR       PutRect(PC)
STDRECT_NOTRGN:
        JSR       FrRect(PC)
        BRA.S     STDRECT_GOHOME
STDRECT_NOTFR:
        JSR       PushVerb(PC)
        JSR       DrawRect(PC)
STDRECT_GOHOME:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
PushVerb:
        MOVEA.L   (SP)+,A0
        CMPI.B    #1,D7
        BLE.S     PUSHVERB_PAINT1
        CMPI.B    #3,D7
        BLT.S     PUSHVERB_ERASE1
        BEQ.S     PUSHVERB_ERASE1_CONT
        MOVE.W    #8,-(SP)
        PEA       $28(A3)
        BRA.S     PUSHVERB_DONE
PUSHVERB_ERASE1:
        MOVE.W    #8,-(SP)
        PEA       $20(A3)
        BRA.S     PUSHVERB_DONE
PUSHVERB_ERASE1_CONT:
        MOVE.W    #$000A,-(SP)
        PEA       -$10(A4)
        BRA.S     PUSHVERB_DONE
PUSHVERB_PAINT1:
        MOVE.W    $38(A3),-(SP)
        PEA       $3A(A3)
PUSHVERB_DONE:
        JMP       (A0)
CallRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdRect(PC),A0
        BEQ.S     CALLRECT_CONT
        MOVEA.L   D0,A0
        MOVEA.L   8(A0),A0
CALLRECT_CONT:
        JMP       (A0)
FrameRect:
        MOVEQ     #0,D0
        JMP       CallRect(PC)
PaintRect:
        MOVEQ     #1,D0
        JMP       CallRect(PC)
EraseRect:
        MOVEQ     #2,D0
        JMP       CallRect(PC)
InverRect:
        MOVEQ     #3,D0
        JMP       CallRect(PC)
FillRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #4,D0
        JMP       CallRect(PC)
DrawRect:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        TST.W     $42(A1)
        BLT.S     DRAWRECT_EXIT_2
        PEA       2(A1)
        MOVE.L    (SP),-(SP)
        MOVE.L    $E(A6),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.L    $1C(A1),-(SP)
        MOVE.L    $18(A1),-(SP)
        MOVE.L    -$82(A0),-(SP)
        JSR       RgnBlt(PC)
DRAWRECT_EXIT_2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
FrRect:
        LINK.W    A6,#-$1C
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        TST.W     $42(A0)
        BLT.W     DORECT_SKIP
        MOVEA.L   8(A6),A1
        MOVE.L    (A1)+,-$1C(A6)
        MOVE.L    (A1)+,-$18(A6)
        LEA       -$1C(A6),A1
        MOVE.W    $36(A0),D2
        MOVE.W    2(A1),D0
        MOVE.W    D0,-2(A6)
        ADD.W     D2,D0
        MOVE.W    D0,-4(A6)
        MOVE.W    6(A1),D1
        MOVE.W    D1,-$A(A6)
        SUB.W     D2,D1
        MOVE.W    D1,-6(A6)
        CMP.W     D1,D0
        BGE.W     DORECT_CONT
        MOVE.W    $34(A0),D2
        MOVE.W    (A1),D0
        MOVE.W    D0,-$C(A6)
        ADD.W     D2,D0
        MOVE.W    D0,-$E(A6)
        MOVE.W    4(A1),D1
        MOVE.W    D1,-$14(A6)
        SUB.W     D2,D1
        MOVE.W    D1,-$10(A6)
        CMP.W     D1,D0
        BGE.W     DORECT_CONT
        MOVE.W    -2(A6),-$1A(A6)
        MOVE.W    -6(A6),-$16(A6)
        MOVE.W    -$C(A6),-$1C(A6)
        MOVE.W    -$E(A6),-$18(A6)
        BSR.S     DORECT
        MOVE.W    -6(A6),-$1A(A6)
        MOVE.W    -$A(A6),-$16(A6)
        MOVE.W    -$10(A6),-$18(A6)
        BSR.S     DORECT
        MOVE.W    -4(A6),-$1A(A6)
        MOVE.W    -$10(A6),-$1C(A6)
        MOVE.W    -$14(A6),-$18(A6)
        BSR.S     DORECT
        MOVE.W    -2(A6),-$1A(A6)
        MOVE.W    -4(A6),-$16(A6)
        MOVE.W    -$E(A6),-$1C(A6)
        BSR.S     DORECT
        BRA.S     DORECT_SKIP
DORECT:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        PEA       2(A1)
        MOVE.L    (SP),-(SP)
        PEA       -$1C(A6)
        MOVE.L    (SP),-(SP)
        MOVE.W    $38(A1),-(SP)
        PEA       $3A(A1)
        MOVE.L    $1C(A1),-(SP)
        MOVE.L    $18(A1),-(SP)
        MOVE.L    -$82(A0),-(SP)
        JSR       RgnBlt(PC)
        RTS
DORECT_CONT:
        BSR.S     DORECT
DORECT_SKIP:
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
SetRect:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)+
        MOVE.L    D1,(A1)+
        JMP       (A0)
EqualRect:
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        CMPM.L    (A0)+,(A1)+
        BNE.S     SETRECT_EXIT
        CMPM.L    (A0)+,(A1)+
        BNE.S     SETRECT_EXIT
        MOVE.B    #1,(SP)
        BRA.S     EQUALRECT_EXIT
SETRECT_EXIT:
        CLR.B     (SP)
EQUALRECT_EXIT:
        MOVE.L    D0,-(SP)
        RTS
EmptyRect:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (A0)+,D0
        MOVE.W    (A0)+,D1
        CMP.W     (A0)+,D0
        BGE.S     EMPTYRECT_EXIT
        CMP.W     (A0)+,D1
        BGE.S     EMPTYRECT_EXIT
        CLR.B     (SP)
        BRA.S     EMPTYRECT_RETURN
EMPTYRECT_EXIT:
        MOVE.B    #1,(SP)
EMPTYRECT_RETURN:
        JMP       (A1)
OffsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+
        ADD.W     D0,(A1)+
        ADD.W     D1,(A1)+
        ADD.W     D0,(A1)+
        JMP       (A0)
InsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+
        ADD.W     D0,(A1)+
        SUB.W     D1,(A1)+
        SUB.W     D0,(A1)+
        JMP       (A0)
SectRect:
        LINK.W    A6,#0
        MOVE.L    $10(A6),-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.W    #2,-(SP)
        MOVE.L    8(A6),-(SP)
        BSR.W     RSect
        SNE.B     $14(A6)
        NEG.B     $14(A6)
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
RSect:
        LINK.W    A6,#0
        MOVEM.L   D1-D4/A1,-(SP)
        LEA       $C(A6),A1
        MOVE.W    (A1)+,D0
        BLE.S     SECTRECT_EMPTY
        MOVEA.L   (A1)+,A0
        MOVEM.W   (A0)+,D1-D4
        SUBQ.W    #1,D0
        BRA.S     RSECT_TEST_EMPTY
RSECT_LOOP:
        MOVEA.L   (A1)+,A0
        CMP.W     (A0)+,D1
        BGE.S     RSECT_TOP_OK
        MOVE.W    -2(A0),D1
RSECT_TOP_OK:
        CMP.W     (A0)+,D2
        BGE.S     RSECT_LEFT_OK
        MOVE.W    -2(A0),D2
RSECT_LEFT_OK:
        CMP.W     (A0)+,D3
        BLE.S     RSECT_BOT_OK
        MOVE.W    -2(A0),D3
RSECT_BOT_OK:
        CMP.W     (A0)+,D4
        BLE.S     RSECT_TEST_EMPTY
        MOVE.W    -2(A0),D4
RSECT_TEST_EMPTY:
        CMP.W     D1,D3
        BLE.S     SECTRECT_EMPTY
        CMP.W     D2,D4
        BLE.S     SECTRECT_EMPTY
        DBF       D0,RSECT_LOOP
        BRA.S     SECTRECT_DONE
SECTRECT_EMPTY:
        CLR.W     D1
        CLR.W     D2
        CLR.W     D3
        CLR.W     D4
SECTRECT_DONE:
        MOVEA.L   8(A6),A0
        MOVE.W    D1,(A0)+
        MOVE.W    D2,(A0)+
        MOVE.W    D3,(A0)+
        MOVE.W    D4,(A0)+
        MOVE.W    $C(A6),D0
        LSL.W     #2,D0
        ADDQ.W    #6,D0
        CMP.W     D1,D3
        MOVEM.L   (SP)+,D1-D4/A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP
        JMP       (A0)
UnionRect:
        MOVEA.L   $C(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.W    (A0)+,D0
        CMP.W     (A1)+,D0
        BLE.S     UNIONRECT_TOPOK
        MOVE.W    -2(A1),D0
UNIONRECT_TOPOK:
        SWAP      D0
        MOVE.W    (A0)+,D0
        CMP.W     (A1)+,D0
        BLE.S     UNIONRECT_LEFTOK
        MOVE.W    -2(A1),D0
UNIONRECT_LEFTOK:
        MOVE.W    (A0)+,D1
        CMP.W     (A1)+,D1
        BGE.S     UNIONRECT_BOTOK
        MOVE.W    -2(A1),D1
UNIONRECT_BOTOK:
        SWAP      D1
        MOVE.W    (A0)+,D1
        CMP.W     (A1)+,D1
        BGE.S     UNIONRECT_RIGHTOK
        MOVE.W    -2(A1),D1
UNIONRECT_RIGHTOK:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)+
        MOVE.L    D1,(A0)+
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
Pt2Rect:
        MOVEA.L   4(SP),A0
        MOVE.W    $E(SP),D0
        MOVE.W    $A(SP),D1
        CMP.W     D0,D1
        BGE.S     HOK
        EXG       D0,D1
HOK:
        MOVE.W    D0,2(A0)
        MOVE.W    D1,6(A0)
        MOVE.W    $C(SP),D0
        MOVE.W    8(SP),D1
        CMP.W     D0,D1
        BGE.S     HOK_NO
        EXG       D0,D1
HOK_NO:
        MOVE.W    D0,(A0)
        MOVE.W    D1,4(A0)
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
PtInRect:
        LINK.W    A6,#0
        MOVEA.L   8(A6),A0
        MOVE.W    $E(A6),D0
        MOVE.W    $C(A6),D1
        CLR.B     $10(A6)
        CMP.W     (A0)+,D1
        BLT.S     PTINRECT_EXIT
        CMP.W     (A0)+,D0
        BLT.S     PTINRECT_EXIT
        CMP.W     (A0)+,D1
        BGE.S     PTINRECT_EXIT
        CMP.W     (A0)+,D0
        BGE.S     PTINRECT_EXIT
        ADDQ.B    #1,$10(A6)
PTINRECT_EXIT:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
PutRect:
        LINK.W    A6,#0
        MOVEA.L   $C(A6),A0
        MOVEA.L   8(A6),A1
        MOVEQ     #16,D0
        ADD.W     (A0),D0
        CMP.W     (A1),D0
        BLE.S     PUTRECT_SIZEOK
        ADDI.W    #$0400,(A1)
        MOVEM.L   D3/A2,-(SP)
        MOVE.L    $10(A6),-(SP)
        MOVE.W    (A1),-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D3/A2
        MOVEA.L   $C(A6),A0
PUTRECT_SIZEOK:
        MOVEA.L   $10(A6),A1
        MOVEA.L   (A1),A1
        ADDA.W    (A0),A1
        ADDI.W    #$0010,(A0)
        MOVEA.L   $14(A6),A0
        MOVE.L    (A0),(A1)+
        MOVE.W    (A0),(A1)+
        MOVE.W    6(A0),(A1)+
        MOVE.W    4(A0),(A1)+
        MOVE.W    2(A0),(A1)+
        MOVE.L    4(A0),(A1)+
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0010,SP
        JMP       (A0)
