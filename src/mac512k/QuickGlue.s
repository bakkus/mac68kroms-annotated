; QuickGlue.s
; QuickDraw glue and small helpers
; $00B208-$00B280

NewHandle_Inline:
        MOVEQ     #0,D0
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        _NewHandle
        BNE.S     MEMFULL_SYSERR
        MOVE.L    A0,(SP)
        JMP       (A1)
MEMFULL_SYSERR:
        MOVEQ     #25,D0
        _SysError
        _Debugger
SetHSize:
        MOVEQ     #0,D0
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A0
        _SetHandleSize
        BNE.S     MEMFULL_SYSERR
        JMP       (A1)
KILLPICTURE_BODY:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _DisposHandle
        JMP       (A1)
HLock_Inline:
        MOVEA.L   4(SP),A0
        BSET.B    #7,(A0)
        MOVE.L    (SP)+,(SP)
        RTS
HUNLOCK_POP_RTS:
        MOVEA.L   4(SP),A0
        BCLR.B    #7,(A0)
        MOVE.L    (SP)+,(SP)
        RTS
PUSH_JShowCursor:
        MOVE.L    ($0804).W,-(SP)
        RTS
PUSH_JHideCursor:
        MOVE.L    ($0800).W,-(SP)
        RTS
PUSH_JSetCrsr:
        MOVE.L    ($0818).W,-(SP)
        RTS
PUSH_JInitCrsr:
        MOVE.L    ($0814).W,-(SP)
        RTS
PUSH_JCrsrObscure:
        MOVE.L    ($081C).W,-(SP)
        RTS
PUSH_JShieldCursor:
        MOVE.L    ($0808).W,-(SP)
        RTS
PUSH_JScrnAddr:
        MOVE.L    ($080C).W,-(SP)
        RTS
PUSH_JScrnSize:
        MOVE.L    ($0810).W,-(SP)
        RTS
FMSwapFont:
        MOVE.L    ($08E0).W,-(SP)
        RTS
