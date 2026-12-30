; TBEvents.s
; Toolbox Event Manager
; $00B690-$00B868

GetKeys:
        MOVEA.L   4(SP),A1
        LEA       KeyMap,A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   4(SP),A1
        MOVEQ     #3,D1
        BSR.S     JOURNAL_DISPATCH
        MOVE.L    (SP)+,(SP)
        RTS
Button:
        LEA       4(SP),A1
        CLR.W     (A1)
        TST.B     MBState
        BMI.S     BTN_DONE
        ADDQ.B    #1,(A1)
BTN_DONE:
        MOVEQ     #2,D1
        BRA.S     JOURNAL_DISPATCH
TickCount:
        LEA       4(SP),A1
        MOVE.L    Ticks,(A1)
        MOVEQ     #0,D1
JOURNAL_DISPATCH:
        MOVE.W    JournalFlag,D0
        BEQ.S     JRNL_RTS
        BPL.S     JRNL_RECORD
        MOVEQ     #16,D0
        BRA.S     JRNL_CONTROL
JRNL_RECORD:
        MOVEQ     #17,D0
JRNL_CONTROL:
        SUBA.W    #$0028,SP
        MOVE.W    D0,$1A(SP)
        MOVE.W    JournalRef,$18(SP)
        MOVE.L    A1,$1C(SP)
        MOVE.W    D1,$20(SP)
        MOVEA.L   SP,A0
        _Control
        ADDA.W    #$0028,SP
        BNE.S     JRNL_DISABLE
        RTS
JRNL_DISABLE:
        CLR.W     JournalFlag
        ST.B      CrsrCouple
JRNL_RTS:
        RTS
GetMouse:
        MOVEA.L   4(SP),A1
        MOVE.L    Mouse,(A1)
        MOVEQ     #1,D1
        BSR.S     JOURNAL_DISPATCH
        MOVE.L    4(SP),-(SP)
        _GlobalToLocal
        MOVE.L    (SP)+,(SP)
        RTS
StillDown:
        LINK.W    A6,#-$14
        CLR.W     8(A6)
        SUBQ.W    #2,SP
        _Button
        TST.W     (SP)+
        BEQ.S     STILLDN_DONE
        SUBQ.W    #2,SP
        MOVE.W    #7,-(SP)
        PEA       -$14(A6)
        _EventAvail
        TST.W     (SP)+
        BNE.S     STILLDN_DONE
        ADDQ.B    #1,8(A6)
STILLDN_DONE:
        UNLK      A6
        RTS
WaitMouseUp:
        LINK.W    A6,#-$14
        CLR.W     -(SP)
        _StillDown
        MOVE.W    (SP)+,8(A6)
        BNE.S     WAITMUP_DONE
        SUBQ.W    #2,SP
        MOVE.W    #4,-(SP)
        PEA       -$14(A6)
        _GetNextEvent
WAITMUP_DONE:
        UNLK      A6
        RTS
EventAvail:
        MOVEQ     #-1,D0
        BRA.S     TBOX_GET_EVENT
GetNextEvent:
        MOVEQ     #0,D0
TBOX_GET_EVENT:
        LINK.W    A6,#0
        MOVEM.L   D3/A3,-(SP)
        MOVE.L    D0,D3
        CLR.W     $E(A6)
        MOVEA.L   8(A6),A3
        MOVE.W    $C(A6),D0
        MOVEA.L   A3,A0
        BSR.W     SYNTH_ACTIVATE
        BEQ.S     TGEVT_POLL_OS
        ADDQ.B    #1,$E(A6)
        BRA.S     TGEVT_SYSEVT
TGEVT_POLL_OS:
        MOVE.W    $C(A6),D0
        MOVEA.L   A3,A0
        TST.W     D3
        BPL.S     TGEVT_GET_OS
        _OSEventAvail
        BRA.S     TGEVT_JOURNAL
TGEVT_GET_OS:
        _GetOSEvent
TGEVT_JOURNAL:
        MOVEA.L   A3,A1
        MOVEQ     #4,D1
        BSR.W     JOURNAL_DISPATCH
        TST.W     (A3)
        BEQ.S     TGEVT_CHK_UPDATE
        ADDQ.B    #1,$E(A6)
        BRA.S     TGEVT_SYSEVT
TGEVT_CHK_UPDATE:
        MOVE.W    $C(A6),D0
        BTST.B    #6,D0
        BEQ.S     TGEVT_SYSEVT
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        _CheckUpDate
        MOVE.W    (SP)+,$E(A6)
TGEVT_SYSEVT:
        TST.W     D3
        BMI.S     TGEVT_CLEANUP
        TST.W     $E(A6)
        BEQ.S     TGEVT_CLEANUP
        SUBQ.W    #2,SP
        MOVE.L    A3,-(SP)
        _SystemEvent
        TST.W     (SP)+
        BEQ.S     TGEVT_CLEANUP
        CLR.W     $E(A6)
TGEVT_CLEANUP:
        TST.W     (A3)
        BNE.S     TGEVT_RETURN
        PEA       Scratch8
        _GetMouse
TGEVT_RETURN:
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
SYNTH_ACTIVATE:
        BTST.B    #8,D0
        BEQ.S     SACT_NO_EVENT
        MOVE.L    ($0A68).W,D1
        BGT.S     SACT_DO_DEACT
        MOVE.L    ($0A64).W,D1
        BLE.S     SACT_NO_EVENT
        MOVEQ     #1,D2
SACT_BUILD_EVT:
        MOVEQ     #0,D0
        _OSEventAvail
        MOVE.W    #8,(A0)+
        MOVE.L    D1,(A0)
        MOVE.L    ($0A68).W,D0
        BEQ.S     SACT_SET_MODS
        MOVE.W    ($0A22).W,D0
        MOVE.L    ($0A64).W,D1
        BEQ.S     SACT_SET_MODS
        MOVEA.L   D1,A0
        MOVE.W    $6C(A0),D1
        EOR.W     D0,D1
        BPL.S     SACT_SET_MODS
        ADDQ.W    #2,D2
SACT_SET_MODS:
        MOVE.W    $E(A3),D0
        ANDI.W    #$FFFC,D0
        OR.W      D2,D0
        MOVE.W    D0,$E(A3)
        TST.W     D3
        BNE.S     SACT_HAS_EVENT
        LSR.W     #1,D0
        BCC.S     SACT_MARK_DEACT
        BSET.B    #7,($0A64).W
SACT_HAS_EVENT:
        MOVEQ     #-1,D1
        RTS
SACT_NO_EVENT:
        MOVEQ     #0,D1
        RTS
SACT_MARK_DEACT:
        BSET.B    #7,($0A68).W
        BRA.S     SACT_HAS_EVENT
SACT_DO_DEACT:
        CLR.W     D2
        DC.W      $60AA
        DC.B      '(C) 1982 Apple AJH'
