; StdArc.s
; Arcs
; $007F86-$00805C

StdArc:
        LINK.W    A6,#-4
        MOVEM.L   D4/D7/A3-A4,-(SP)
        MOVE.B    $10(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDARC_NOTPIC
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEQ     #96,D0
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    $C(A6),-(SP)
        JSR       PutPicRect(PC)
        MOVE.W    $A(A6),-(SP)
        JSR       PutPicWord(PC)
        MOVE.W    8(A6),-(SP)
        JSR       PutPicWord(PC)
STDARC_NOTPIC:
        MOVEA.L   $C(A6),A0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        MOVE.W    D0,-2(A6)
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-4(A6)
        MOVE.L    A0,-(SP)
        TST.B     D7
        BNE.S     STDARC_NOTFR
        MOVE.B    #1,-(SP)
        BRA.S     DOIT
STDARC_NOTFR:
        CLR.B     -(SP)
DOIT:
        MOVE.L    -4(A6),-(SP)
        JSR       PushVerb(PC)
        MOVE.W    $A(A6),-(SP)
        MOVE.W    8(A6),-(SP)
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D4/D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
CallArc:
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
        LEA       StdArc(PC),A0
        BEQ.S     CALLARC_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $14(A0),A0
CALLARC_USESTD:
        JMP       (A0)
FrameArc:
        MOVEQ     #0,D0
        JMP       CallArc(PC)
PaintArc:
        MOVEQ     #1,D0
        JMP       CallArc(PC)
EraseArc:
        MOVEQ     #2,D0
        JMP       CallArc(PC)
InvertArc:
        MOVEQ     #3,D0
        JMP       CallArc(PC)
FillArc:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #4,D0
        JMP       CallArc(PC)
