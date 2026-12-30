; LOADER.s
; Segment Loader
; $004B44-$004DA8

LoadSeg:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.W    $18(SP),D0
        BSR.S     LOADSEG_CONT
        BEQ.S     LOADSEG_ERR
        BSET.B    #7,(A0)
        MOVE.L    (A0),-(SP)
        CLR.B     (SP)
        MOVEA.L   (SP)+,A0
        MOVEA.L   A5,A1
        ADDA.W    CurJTOffset,A1
        ADDA.W    (A0),A1
        CMPI.W    #$4EF9,4(A1)
        BEQ.S     LOADSEG_EMPTY
        MOVE.W    2(A0),D0
        BEQ.S     LOADSEG_EMPTY
        MOVE.W    $18(SP),D1
        MOVEQ     #0,D2
LOADSEG_LOOP:
        MOVE.W    (A1)+,D2
        MOVE.W    D1,-2(A1)
        MOVE.W    #$4EF9,(A1)+
        PEA       4(A0,D2.L)
        MOVE.L    (SP)+,(A1)+
        SUBQ.W    #1,D0
        BNE.S     LOADSEG_LOOP
LOADSEG_EMPTY:
        MOVEA.L   $14(SP),A1
        SUBQ.L    #6,A1
        MOVE.L    A1,$16(SP)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        ADDQ.W    #2,SP
        TST.B     LoadTrap
        BEQ.S     LOADSEG_EXIT
        _Debugger
LOADSEG_EXIT:
        RTS
LOADSEG_ERR:
        MOVEQ     #15,D0
        _SysError
        _Debugger
LOADSEG_CONT:
        SUBQ.W    #4,SP
        MOVE.L    #$434F4445,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0
        RTS
UnloadSeg:
UnLoadSeg:
        MOVEA.L   4(SP),A0
        CMPI.W    #$4EF9,(A0)
        BNE.S     UNLOADSEG_EMPTY
        MOVE.W    -2(A0),D0
        BSR.S     LOADSEG_CONT
        BCLR.B    #7,(A0)
        MOVEA.L   (A0),A0
        MOVEA.L   A5,A1
        ADDA.W    CurJTOffset,A1
        ADDA.W    (A0),A1
        MOVE.W    2(A0),D0
        BEQ.S     UNLOADSEG_EMPTY
UNLOADSEG_LOOP:
        MOVE.W    (A1),D1
        MOVE.L    4(A1),D2
        SUB.L     A0,D2
        SUBQ.L    #4,D2
        MOVE.W    D2,(A1)+
        MOVE.W    #$3F3C,(A1)+
        MOVE.W    D1,(A1)+
        MOVE.W    #$A9F0,(A1)+
        SUBQ.W    #1,D0
        BNE.S     UNLOADSEG_LOOP
UNLOADSEG_EMPTY:
        MOVE.L    (SP)+,(SP)
        RTS
LAUNCH_RESERVE_LIMIT:
        MOVE.L    MemTop,D0
        SUBI.L    #$5F00,D0
        BRA.W     LAUNCH_CLAMP_STACK
Chain:
        CLR.W     LaunchFlag
        BRA.S     LAUNCH_COPY_APNAME
Launch:
        ST.B      LaunchFlag
LAUNCH_COPY_APNAME:
        MOVE.W    4(A0),CurPageOption
        MOVEA.L   (A0)+,A0
        LEA       CurApName,A1
        MOVEQ     #32,D0
        _BlockMove
        MOVE.W    CurApRefNum,D0
        BLE.S     Launch_RestoreScrap
        MOVE.W    D0,-(SP)
        _CloseResFile
        CLR.W     CurApRefNum
Launch_RestoreScrap:
        MOVEA.L   BufPtr,SP
        CLR.L     StkLowPt
        TST.W     LaunchFlag
        BEQ.S     LAUNCH_CLEAR_HOOKS
        MOVE.L    ScrapHandle,D0
        BLE.S     LAUNCH_INIT_APPLZONE
        MOVEA.L   D0,A0
        _GetHandleSize
        SUBA.L    D0,SP
        MOVEA.L   SP,A1
        MOVEA.L   (A0),A0
        MOVE.L    D0,-(SP)
        _BlockMove
LAUNCH_INIT_APPLZONE:
        _InitApplZone
        CLR.W     CurApRefNum
        TST.L     ScrapHandle
        BLE.S     LAUNCH_REINSTALL_DRVRS
        MOVE.L    (SP)+,D1
        MOVE.L    D1,D0
        _NewHandle
        MOVE.L    A0,ScrapHandle
        MOVE.L    D1,D0
        MOVEA.L   (A0),A1
        MOVEA.L   SP,A0
        _BlockMove
        ADDA.L    D1,SP
LAUNCH_REINSTALL_DRVRS:
        _RDrvrInstall
LAUNCH_CLEAR_HOOKS:
        CLR.L     ($09F6).W
        CLR.L     ($0A6C).W
        LEA       ($0A88).W,A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.W     ($0A62).W
        CLR.L     ($0AF2).W
        SUBQ.W    #2,SP
        PEA       CurApName
        _OpenResFile
        MOVE.W    (SP)+,CurApRefNum
        BLE.W     SEGSTACK_ERR
        MOVEQ     #0,D0
        BSR.W     LOADSEG_CONT
        BEQ.W     SEGSTACK_ERR
        MOVE.L    A0,SaveSegHandle
        MOVEA.L   (A0),A0
        TST.W     CurPageOption
        BEQ.S     SegStack
        BPL.W     LAUNCH_RESERVE_LIMIT
        MOVE.L    MemTop,D0
        SUBI.L    #$D900,D0
LAUNCH_CLAMP_STACK:
        CMP.L     SP,D0
        BGE.S     SegStack
        MOVEA.L   D0,SP
SegStack:
        SUBA.L    (A0)+,SP
        MOVEA.L   SP,A5
        SUBA.L    (A0)+,SP
        MOVE.L    A5,CurrentA5
        MOVE.L    SP,CurStackBase
        MOVE.L    SP,StkLowPt
        MOVE.L    (A0)+,D0
        MOVEA.L   (A0)+,A1
        MOVE.W    A1,CurJTOffset
        ADDA.L    A5,A1
        LEA       2(A1),A3
        _BlockMove
        MOVE.L    SaveSegHandle,-(SP)
        _ReleaseResource
        LEA       8(A5),A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVE.L    ($0AEC).W,(A0)+
        CLR.W     (A0)+
        MOVEA.L   SP,A0
        SUBA.L    DefltStack,A0
        _SetApplLimit
        MOVEQ     #0,D7
        JSR       (A3)
        MOVE.W    CurApRefNum,-(SP)
        _CloseResFile
        CLR.W     CurApRefNum
ExitToShell:
        LEA       LoaderPBlock,A0
        MOVEA.L   A0,A1
        PEA       ($02E0).W
        MOVE.L    (SP)+,(A1)+
        CLR.L     (A1)+
        BRA.W     Launch
SEGSTACK_ERR:
        MOVEQ     #26,D0
        _SysError
        _Debugger
GetAppParms:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    $10(A5),(A1)
        MOVEA.L   (SP)+,A1
        MOVE.W    CurApRefNum,(A1)
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        LEA       CurApName,A0
        MOVEQ     #32,D0
        _BlockMove
        RTS
RDrvrInstall:
        MOVEM.L   D0-D4/A0-A3,-(SP)
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3
        MOVEQ     #-1,D4
RDRVRINSTALL_CONT:
        MOVE.L    (A3)+,D0
        BEQ.S     RDRVRINSTALL_SKIP
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A1
        BTST.B    #6,5(A1)
        BEQ.S     RDRVRINSTALL_SKIP
        MOVE.L    (A1),D0
        BEQ.S     RDRVRINSTALL_SKIP
        CMP.L     ApplZone,D0
        BLT.S     RDRVRINSTALL_NO
        MOVEQ     #39,D0
        MOVEA.L   A1,A0
RDRVRINSTALL_LOOP:
        CLR.B     (A0)+
        DBF       D0,RDRVRINSTALL_LOOP
        BSET.B    #6,5(A1)
        MOVE.W    D4,$18(A1)
RDRVRINSTALL_SKIP:
        SUBQ.W    #1,D4
        SUBQ.W    #1,D3
        BNE.S     RDRVRINSTALL_CONT
        MOVEM.L   (SP)+,D0-D4/A0-A3
        RTS
RDRVRINSTALL_NO:
        CLR.L     $1E(A1)
        MOVE.L    $14(A1),D0
        CMP.L     ApplZone,D0
        BLT.S     RDRVRINSTALL_SKIP
        CLR.L     $14(A1)
        BRA.S     RDRVRINSTALL_SKIP
