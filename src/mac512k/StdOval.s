; StdOval.s
; Ovals
; $007D76-$007E50

StdOval:
        LINK.W    A6,#-4
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    $C(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDOVAL_NOTPIC
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEQ     #80,D0
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       PutPicRect(PC)
STDOVAL_NOTPIC:
        MOVEA.L   8(A6),A0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        MOVE.W    D0,-2(A6)
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-4(A6)
        MOVE.L    A0,-(SP)
        TST.B     D7
        BNE.S     NOTFR
        TST.L     $60(A3)
        BEQ.S     STDOVAL_NOTRGN
        MOVE.L    A0,-(SP)
        MOVE.L    -4(A6),-(SP)
        MOVE.L    -$94(A4),-(SP)
        PEA       -$96(A4)
        PEA       -$98(A4)
        JSR       PutOval(PC)
STDOVAL_NOTRGN:
        MOVE.B    #1,-(SP)
        BRA.S     STDOVAL_DOIT
NOTFR:
        CLR.B     -(SP)
STDOVAL_DOIT:
        MOVE.L    -4(A6),-(SP)
        JSR       PushVerb(PC)
        CLR.W     -(SP)
        MOVE.W    #$0168,-(SP)
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
CallOval:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdOval(PC),A0
        BEQ.S     CALLOVAL_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $10(A0),A0
CALLOVAL_USESTD:
        JMP       (A0)
FrameOval:
        MOVEQ     #0,D0
        JMP       CallOval(PC)
PaintOval:
        MOVEQ     #1,D0
        JMP       CallOval(PC)
EraseOval:
        MOVEQ     #2,D0
        JMP       CallOval(PC)
InvertOval:
        MOVEQ     #3,D0
        JMP       CallOval(PC)
FillOval:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #4,D0
        JMP       CallOval(PC)
