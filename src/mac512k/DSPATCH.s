; DSPATCH.s
; A-line trap dispatcher, GetTrapAddress and SetTrapAddress
; $001018-$0010C4

EMT1010_TrapDispatch:
        SUBQ.L    #2,SP
        MOVEM.L   D1-D2/A2,-(SP)
        MOVEA.L   $10(SP),A2
        MOVE.W    (A2)+,D2
        MOVE.L    A2,$10(SP)
        MOVE.W    D2,D1
        CMPI.W    #$A800,D2
        BCS.S     TRAP_OS_PATH
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVE.L    D2,$C(SP)
        CMPI.W    #$AC00,D1
        MOVEM.L   (SP)+,D1-D2/A2
        BCS.S     TRAP_TBOX_DISPATCH
        MOVE.L    (SP)+,(SP)
TRAP_TBOX_DISPATCH:
        RTS
TRAP_RESOLVE_HANDLER:
        ANDI.W    #$01FF,D2
        EXT.L     D2
        ADD.W     D2,D2
        LEA       mnStackSize,A2
        MOVE.W    0(A2,D2.W),D2
        ADD.W     D2,D2
        BCS.S     TRAP_RESOLVE_RAM
        ADD.L     ROMBase,D2
        RTS
TRAP_RESOLVE_RAM:
        ADD.L     RAMBase,D2
        RTS
TRAP_OS_PATH:
        BCLR.B    #8,D2
        BNE.S     TRAP_OS_NOSAVEREG
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVEA.L   D2,A2
        MOVEM.L   A0-A1,-(SP)
        JSR       (A2)
        MOVEM.L   (SP)+,A0-A1
TRAP_OS_RETURN:
        MOVEM.L   (SP)+,D1-D2/A2
        ADDQ.W    #4,SP
        TST.W     D0
        RTS
TRAP_OS_NOSAVEREG:
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVEA.L   D2,A2
        MOVE.L    A1,-(SP)
        JSR       (A2)
        MOVEA.L   (SP)+,A1
        BRA.S     TRAP_OS_RETURN
GetTrapAddress:
        MOVE.L    A2,-(SP)
        MOVE.W    D0,D2
        BSR.S     TRAP_RESOLVE_HANDLER
        MOVEA.L   D2,A0
        MOVEA.L   (SP)+,A2
        MOVEQ     #0,D0
        RTS
SetTrapAddress:
        MOVE.L    A0,D1
        CMP.L     ROMBase,D1
        BLT.S     INSTDISP_RamPath
        SUB.L     ROMBase,D1
INSTDISP_Store:
        ROR.W     #1,D1
        ANDI.W    #$01FF,D0
        ADD.W     D0,D0
        LEA       mnStackSize,A0
        MOVE.W    D1,0(A0,D0.W)
        MOVEQ     #0,D0
        RTS
INSTDISP_RamPath:
        SUB.L     RAMBase,D1
        ADDQ.W    #1,D1
        BRA.S     INSTDISP_Store
