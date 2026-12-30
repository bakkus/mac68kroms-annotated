; BootData.s
; Tables copied into RAM during start-up
; $00059A-$00067A

DT_SCC_INIT_DATA:
        DC.W      $0940,$044C,$0200,$03C0,$0F08,$0010,$0010,$0101
        DC.W      $0980,$044C,$03C0,$0F08,$0010,$0010,$0101,$090A
InitSCC:
        MOVEA.L   #$BFFFF9,A0
        MOVEA.L   #$9FFFF8,A1
        MOVE.L    A0,SCCWr
        MOVE.L    A1,SCCRd
        LEA       DT_SCC_INIT_DATA(PC),A2
        MOVEQ     #16,D1
        BSR.S     SCC_WRITE_REGS
        ADDQ.L    #2,A0
        ADDQ.L    #2,A1
        MOVEQ     #16,D1
SCC_WRITE_REGS:
        MOVE.B    (A1),D2
        BRA.S     SCC_WRITE_ENTER
SCC_WRITE_LOOP:
        MOVE.L    (SP),(SP)
        MOVE.L    (SP),(SP)
        MOVE.B    (A2)+,(A0)
SCC_WRITE_ENTER:
        DBF       D1,SCC_WRITE_LOOP
        RTS
JmpTblInit:
        MOVE.L    A0,D0
L_mJmpTbl2:
        MOVEQ     #0,D2
        MOVE.W    (A0)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A1)+
        DBF       D1,L_mJmpTbl2
        RTS
DRVR_INSTALL_TABLE:
        JMP       DRVR_Sound(PC)
        JMP       DRVR_Sony(PC)
        JMP       Driver_AIn(PC)
        JMP       Driver_AOut(PC)
        JMP       Driver_BIn(PC)
        JMP       Driver_BOut(PC)
InitIOMgr:
        MOVEQ     #32,D0
        MOVE.W    D0,UnitNtryCnt
        ASL.L     #$2,D0
        _NewPtrSysClear
        MOVE.L    A0,UTableBase
        LEA       DRVR_INSTALL_TABLE(PC),A2
        MOVEQ     #5,D1
        MOVEQ     #3,D7
INITIOMGR_LOOP:
        ADDQ.W    #2,A2
        MOVEA.L   A2,A1
        MOVEQ     #0,D0
        MOVE.W    (A2)+,D0
        ADDA.L    D0,A1
        MOVE.W    D7,D0
        NOT.W     D0
        SUBA.W    #$0032,SP
        MOVE.W    D0,$18(SP)
        _DrvrInstall
        MOVE.W    #1,$1A(SP)
        MOVEA.L   SP,A0
        _Status
        MOVEA.L   $1C(A0),A3
        MOVEA.L   (A3),A3
        MOVE.L    A1,(A3)+
        CLR.W     (A3)
        MOVE.B    (A1),(A3)
        CMPI.W    #5,D7
        BCC.S     INITIOMGR_NEXT
        LEA       $12(A1),A1
        MOVE.L    A1,$12(SP)
        CLR.B     $1B(SP)
        MOVEA.L   SP,A0
        _Open
INITIOMGR_NEXT:
        ADDA.W    #$0032,SP
        ADDQ.W    #1,D7
        DBF       D1,INITIOMGR_LOOP
        RTS
