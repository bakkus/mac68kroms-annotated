; InitCursor.s
; InitCursor, SetCursor, HideCursor, ShowCursor, ObscureCursor
; $00533A-$0053B4

InitCursor:
        MOVEA.L   (A5),A0
        PEA       -$6C(A0)
        JSR       SetCursor(PC)
        JMP       PUSH_JInitCrsr(PC)
SetCursor:
        MOVEA.L   4(SP),A0
        MOVE.W    $42(A0),-(SP)
        MOVE.W    $40(A0),-(SP)
        MOVE.W    #$0010,-(SP)
        PEA       (A0)
        PEA       $20(A0)
        JSR       PUSH_JSetCrsr(PC)
        MOVE.L    (SP)+,(SP)
        RTS
HideCursor:
        JMP       PUSH_JHideCursor(PC)
ShowCursor:
        JMP       PUSH_JShowCursor(PC)
ShieldCursor:
        LINK.W    A6,#0
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEA.L   $C(A6),A0
        MOVE.W    2(A0),D0
        SUB.W     $A(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.W    (A0),D0
        SUB.W     8(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.W    6(A0),D0
        SUB.W     $A(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.W    4(A0),D0
        SUB.W     8(A6),D0
        MOVE.W    D0,-(SP)
        JSR       PUSH_JShieldCursor(PC)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
ObscureCursor:
        JMP       PUSH_JCrsrObscure(PC)
