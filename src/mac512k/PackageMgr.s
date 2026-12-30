; PackageMgr.s
; Package Manager
; $00FE82-$00FF1E

InitPack:
        CLR.W     -(SP)
        _SetResLoad
        SUBQ.L    #4,SP
        MOVE.L    #$5041434B,-(SP)
        MOVE.W    $C(SP),-(SP)
        _GetResource
        MOVE.W    8(SP),D0
        LSL.W     #2,D0
        LEA       ($0AB8).W,A1
        MOVE.L    (SP)+,0(A1,D0.W)
        MOVE.B    #1,-(SP)
        _SetResLoad
        MOVEA.L   (SP)+,A0
        ADDQ.L    #2,SP
        JMP       (A0)
InitAllPacks:
        MOVE.W    #4,-(SP)
        BSR.S     InitPack
        MOVE.W    #5,-(SP)
        BSR.S     InitPack
        MOVE.W    #6,-(SP)
        BSR.S     InitPack
        MOVE.W    #7,-(SP)
        BSR.S     InitPack
        CLR.W     ($0A4A).W
        LEA       SANE_HALT_HANDLER(PC),A0
        MOVE.L    A0,($0A4C).W
        RTS
SANE_HALT_HANDLER:
        MOVEQ     #16,D0
        _SysError
PACK_DISPATCH:
        MOVEM.L   D0/A0,-(SP)
        MOVE.L    8(SP),D0
        LEA       Pack1(PC),A0
        SUB.L     A0,D0
        ADD.W     D0,D0
        LEA       ($0AB8).W,A0
        ADDA.L    D0,A0
        TST.L     (A0)
        BEQ.S     PACKDISP_FAIL
        MOVEA.L   (A0),A0
        TST.L     (A0)
        BNE.S     PACKDISP_LOADED
        MOVE.L    A0,-(SP)
        _LoadResource
PACKDISP_LOADED:
        MOVE.L    (A0),8(SP)
        MOVEM.L   (SP)+,D0/A0
        RTS
PACKDISP_FAIL:
        LSR.W     #2,D0
        ADDI.W    #$0011,D0
        _SysError
Pack0:
        BSR.S     PACK_DISPATCH
Pack1:
        BSR.S     PACK_DISPATCH
Pack2:
        BSR.S     PACK_DISPATCH
Pack3:
        BSR.S     PACK_DISPATCH
Pack4:
FP68K:
        BSR.S     PACK_DISPATCH
Pack5:
Elems68K:
        BSR.S     PACK_DISPATCH
Pack6:
        BSR.S     PACK_DISPATCH
Pack7:
DECSTR68K:
        BSR.S     PACK_DISPATCH
