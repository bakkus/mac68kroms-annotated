; DESKMGR.s
; Desk Manager
; $00EF2A-$00F20E

SystemEvent:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        CLR.W     $C(SP)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.W    (A3),D0
        CMPI.W    #9,D0
        BCC.S     SYSEVT_RESTORE
        ADD.W     D0,D0
        LEA       SYSEVT_DISPATCH(PC),A0
        ADDA.W    0(A0,D0.W),A0
        JMP       (A0)
SYSEVT_DISPATCH:
        DC.W      $0016,$0016,$001E,$001E,$001E,$001E,$0072,$007E
        DC.W      $0072
SYSEVT_HANDLED:
        ADDQ.B    #1,$10(SP)
SYSEVT_RESTORE:
        _SetPort
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)
        RTS
SYSEVT_KEYEVENT:
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A0
        BSR.S     TEXTEDIT_CONT_2
        BNE.S     SYSEVT_RESTORE
        MOVE.W    (A3),D0
        MOVE.W    $24(A1),D1
        BTST.L    D0,D1
        BEQ.S     SYSEVT_RESTORE
        BSR.S     TEXTEDIT_CONT_3
        BRA.S     SYSEVT_HANDLED
TEXTEDIT_CONT_2:
        MOVE.W    $6C(A0),D0
        BPL.S     TEXTEDIT_ERR
        NOT.W     D0
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A0
        MOVEA.L   0(A0,D0.W),A0
        MOVEA.L   (A0),A1
        MOVEQ     #0,D0
        RTS
TEXTEDIT_ERR:
        MOVEQ     #-1,D0
        RTS
TEXTEDIT_CONT_3:
        MOVEQ     #64,D0
TEXTEDIT_CONT_4:
        LINK.W    A6,#-$20
        LEA       -8(A6),A0
        MOVE.W    $18(A1),(A0)+
        MOVE.W    D0,(A0)+
        MOVE.L    A3,(A0)
        LEA       -$20(A6),A0
        DC.W      $A204                   ; A-line trap
        UNLK      A6
        RTS
DA_ACCRUN_ENTRY:
        MOVEQ     #65,D0
        BRA.S     TEXTEDIT_CONT_4
SYSEVT_ACTIVATE:
        MOVEA.L   2(A3),A0
        BSR.S     TEXTEDIT_CONT_2
        BNE.S     SYSEVT_RESTORE
        BSR.S     TEXTEDIT_CONT_3
        BRA.S     SYSEVT_HANDLED
SYSEVT_DISKEVT:
        SUBA.W    #$0018,SP
        MOVEA.L   SP,A0
        MOVE.W    4(A3),$16(A0)
        _MountVol
        ADDA.W    #$0018,SP
        MOVE.W    D0,2(A3)
        BRA.S     SYSEVT_RESTORE
SystemClick:
        MOVEM.L   D0/D3-D4/A3-A4,-(SP)
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   $18(SP),A4
        MOVE.L    $1C(SP),D4
        MOVE.L    A4,D0
        BEQ.W     SYSTEMCLICK_EMPTY
        MOVEA.L   D0,A0
        BSR.S     TEXTEDIT_CONT_2
        BNE.S     SYSTEMCLICK_EXIT
        MOVE.L    A1,D3
        MOVEQ     #0,D0
        MOVE.B    $7E(A4),D0
        CLR.L     -(SP)
        MOVE.W    D0,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.W    #1,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    $A(A0),-(SP)
        MOVEA.L   $7E(A4),A0
        BSET.B    #7,(A0)
        MOVE.L    A0,-(SP)
        _LoadResource
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVEA.L   $7E(A4),A0
        BCLR.B    #7,(A0)
        MOVE.L    (SP)+,D0
        BEQ.S     SYSTEMCLICK_EXIT
        SUBQ.W    #2,D0
        BEQ.S     SYSTEMCLICK_OK
        SUBQ.W    #2,D0
        BEQ.S     SYSTEMCLICK_OK_2
        CLR.L     -(SP)
        _FrontWindow
        MOVE.L    (SP)+,D0
        CMP.L     A4,D0
        BNE.S     SYSTEMCLICK_NO
        MOVEA.L   D4,A3
        MOVEA.L   D3,A1
        BSR.W     TEXTEDIT_CONT_3
SYSTEMCLICK_EXIT:
        _SetPort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
SYSTEMCLICK_EMPTY:
        TST.L     ($0A6C).W
        BEQ.S     SYSTEMCLICK_EXIT
        MOVE.L    ($09DE).W,-(SP)
        _SetPort
        MOVE.L    ($09EE).W,-(SP)
        _SetClip
        CLR.L     -(SP)
        _ClipAbove
        MOVEA.L   D4,A0
        MOVEA.L   ($0A6C).W,A1
        MOVEQ     #-1,D0
        JSR       (A1)
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_NO:
        MOVE.L    A4,-(SP)
        _SelectWindow
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_OK:
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    $A(A0),-(SP)
        MOVEA.L   (A5),A0
        PEA       -$74(A0)
        _DragWindow
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_OK_2:
        CLR.W     -(SP)
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    $A(A0),-(SP)
        _TrackGoAway
        TST.B     (SP)+
        BEQ.S     SYSTEMCLICK_EXIT
        MOVEA.L   D3,A1
        MOVE.L    ($0A88).W,D0
        BNE.S     SYSTEMCLICK_OK_3
        MOVE.W    $18(A1),-(SP)
        _CloseDeskAcc
        BRA.S     SYSTEMCLICK_EXIT
SYSTEMCLICK_OK_3:
        MOVEA.L   D0,A0
        JSR       (A0)
        BRA.S     SYSTEMCLICK_EXIT
SystemTask:
        MOVEM.L   D3/A3,-(SP)
        BSET.B    #7,($0A62).W
        BNE.W     SYSTEMTASK_CONT
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        CLR.L     -(SP)
        _FrontWindow
        MOVEA.L   (SP)+,A0
        BSR.W     TEXTEDIT_CONT_2
        BNE.S     SYSTEMTASK_SKIP
        BTST.B    #7,5(A1)
        BNE.S     SYSTEMTASK_SKIP
        MOVEQ     #66,D0
        BSR.W     TEXTEDIT_CONT_4
SYSTEMTASK_SKIP:
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3
SYSTEMTASK_LOOP:
        MOVE.L    (A3)+,D0
        BEQ.S     SYSTEMTASK_SKIP_2
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        MOVE.W    4(A1),D0
        ANDI.W    #$20A0,D0
        CMPI.W    #$2020,D0
        BNE.S     SYSTEMTASK_SKIP_2
        MOVEQ     #0,D0
        MOVE.W    $22(A1),D0
        BEQ.S     SYSTEMTASK_EMPTY
        ADD.L     $1A(A1),D0
        CMP.L     Ticks,D0
        BGT.S     SYSTEMTASK_SKIP_2
        MOVE.L    Ticks,$1A(A1)
SYSTEMTASK_EMPTY:
        BSR.W     DA_ACCRUN_ENTRY
SYSTEMTASK_SKIP_2:
        SUBQ.W    #1,D3
        BGT.S     SYSTEMTASK_LOOP
        _SetPort
        CLR.B     ($0A62).W
SYSTEMTASK_CONT:
        MOVEM.L   (SP)+,D3/A3
        RTS
SystemMenu:
        MOVEM.L   A2-A3,-(SP)
        MOVE.L    $C(SP),D1
        SWAP      D1
        MOVE.W    ($0A20).W,D0
        BEQ.S     SYSTEMMENU_EMPTY
        MOVE.W    D0,D1
SYSTEMMENU_EMPTY:
        MOVEA.L   UTableBase,A2
        MOVE.W    UnitNtryCnt,D2
SYSTEMMENU_LOOP:
        MOVE.L    (A2)+,D0
        BEQ.S     SYSTEMMENU_SKIP
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        BTST.B    #5,5(A1)
        BEQ.S     SYSTEMMENU_SKIP
        CMP.W     $26(A1),D1
        BNE.S     SYSTEMMENU_SKIP
        MOVEA.L   $C(SP),A3
        MOVEQ     #67,D0
        BSR.W     TEXTEDIT_CONT_4
        BRA.S     SYSTEMMENU_DONE
SYSTEMMENU_SKIP:
        SUBQ.W    #1,D2
        BGT.S     SYSTEMMENU_LOOP
SYSTEMMENU_DONE:
        MOVEM.L   (SP)+,A2-A3
        MOVE.L    (SP)+,(SP)
        RTS
SysEdit:
        CLR.W     6(SP)
        SUBQ.W    #8,SP
        PEA       4(SP)
        _GetPort
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     SYSEDIT_SKIP
        MOVEA.L   D0,A0
        BSR.W     TEXTEDIT_CONT_2
        BNE.S     SYSEDIT_SKIP
        MOVE.W    8(SP),D0
        ADDI.W    #$0044,D0
        BSR.W     TEXTEDIT_CONT_4
        ADDQ.B    #1,$A(SP)
SYSEDIT_SKIP:
        _SetPort
        BRA.S     CLOSEDA_EPILOG
OpenDeskAcc:
        CLR.W     8(SP)
        SUBA.W    #$0020,SP
        MOVE.L    $24(SP),$12(SP)
        CLR.W     $16(SP)
        CLR.W     $1A(SP)
        CLR.L     $1C(SP)
        MOVEA.L   SP,A0
        _Open
        BNE.S     OPENDESKACC_ERR
        MOVE.W    $18(SP),D0
        MOVE.W    D0,$28(SP)
        NOT.W     D0
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A1
        MOVEA.L   0(A1,D0.W),A1
        MOVEA.L   (A1),A1
        MOVE.L    $1E(A1),D0
        BEQ.S     OPENDESKACC_ERR
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        _SelectWindow
        _ShowWindow
OPENDESKACC_ERR:
        ADDA.W    #$0020,SP
        MOVE.L    (SP)+,(SP)
        RTS
CloseDeskAcc:
        MOVE.W    4(SP),D0
        SUBA.W    #$001E,SP
        MOVE.W    D0,$18(SP)
        MOVEA.L   SP,A0
        _Close
        ADDA.W    #$001E,SP
CLOSEDA_EPILOG:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
