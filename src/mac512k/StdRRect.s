; StdRRect.s
; Round rectangles
; $007C8A-$007D76

StdRRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    $10(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDRRECT_NOTPIC
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEA.L   $5C(A3),A0
        MOVEA.L   (A0),A0
        MOVE.L    8(A6),D0
        CMP.L     $4C(A0),D0
        BEQ.S     OVALOK
        MOVE.L    D0,$4C(A0)
        MOVE.L    D0,-(SP)
        MOVE.B    #$0B,-(SP)
        JSR       PutPicByte(PC)
        JSR       PutPicLong(PC)
OVALOK:
        MOVEQ     #64,D0
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    $C(A6),-(SP)
        JSR       PutPicRect(PC)
STDRRECT_NOTPIC:
        MOVE.L    $C(A6),-(SP)
        TST.B     D7
        BNE.S     STDRRECT_NOTFRM
        TST.L     $60(A3)
        BEQ.S     STDRRECT_NOTRGN
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.L    -$94(A4),-(SP)
        PEA       -$96(A4)
        PEA       -$98(A4)
        JSR       PutOval(PC)
STDRRECT_NOTRGN:
        MOVE.B    #1,-(SP)
        BRA.S     STDRRECT_DOIT
STDRRECT_NOTFRM:
        CLR.B     -(SP)
STDRRECT_DOIT:
        MOVE.L    8(A6),-(SP)
        JSR       PushVerb(PC)
        CLR.W     -(SP)
        MOVE.W    #$0168,-(SP)
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
CallRRect:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVEA.L   (SP)+,A1
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdRRect(PC),A0
        BEQ.S     CALLRRECT_CONT
        MOVEA.L   D0,A0
        MOVEA.L   $C(A0),A0
CALLRRECT_CONT:
        JMP       (A0)
FrameRoundRect:
        MOVEQ     #0,D0
        JMP       CallRRect(PC)
PaintRoundRect:
        MOVEQ     #1,D0
        JMP       CallRRect(PC)
EraseRoundRect:
        MOVEQ     #2,D0
        JMP       CallRRect(PC)
InverRoundRect:
        MOVEQ     #3,D0
        JMP       CallRRect(PC)
FillRoundRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #4,D0
        JMP       CallRRect(PC)
