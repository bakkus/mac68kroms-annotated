; DMGR.s
; Dialog Manager
; $00E436-$00EE32

ALERT_ICON_RECT:
        DC.W      $000A,$0014,$002A,$0034
ALERT_EMPTY_TITLE:
        DC.W      $0000
InitDialogs:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.L    8(A6),RestProc
        CLR.W     ($0A9A).W
        ST.B      ($0A98).W
        LEA       ($0A9C).W,A0
        LEA       RMVERESOURCE_CONT_4_CONT_5(PC),A1
        MOVE.L    A1,(A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.W     ($0AFA).W
        MOVEQ     #4,D0
        BRA.W     MODALDIALOG_CONT_4
RMVERESOURCE_CONT_4_CONT_5:
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D2
INITDIALOGS_LOOP:
        BEQ.S     INITDIALOGS_DONE
        MOVE.W    #3,-(SP)
        _SysBeep
        MOVEA.W   #6,A0
        _Delay
        SUBQ.W    #1,D2
        BRA.S     INITDIALOGS_LOOP
INITDIALOGS_LOOP_EXIT:
        MOVEM.L   (SP)+,D1-D2/A0-A1
        CLR.W     (SP)
        CMPI.W    #3,(A0)
        BNE.S     INITDIALOGS_LOOP_CONT_2
        CMPI.B    #3,5(A0)
        BEQ.S     INITDIALOGS_LOOP_CONT
        CMPI.B    #$0D,5(A0)
        BNE.S     INITDIALOGS_LOOP_CONT_2
INITDIALOGS_LOOP_CONT:
        MOVEA.L   D2,A0
        MOVE.W    $A8(A1),(A0)
        ADDQ.B    #1,(SP)
INITDIALOGS_LOOP_CONT_2:
        MOVEA.L   D1,A1
INITDIALOGS_DONE:
        JMP       (A1)
StopAlert:
        MOVEQ     #0,D0
        BRA.S     ALERT_CONT
NoteAlert:
        MOVEQ     #1,D0
        BRA.S     ALERT_CONT
CautionAlert:
        MOVEQ     #2,D0
        BRA.S     ALERT_CONT
Alert:
        MOVEQ     #-1,D0
ALERT_CONT:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    D0,D3
        MOVE.W    $C(A6),D0
        BSR.W     COULDALERT_CONT_2
        MOVE.W    ($0A9A).W,D0
        MOVE.W    $C(A6),D1
        CMP.W     ($0A98).W,D1
        BEQ.S     ALERT_OK
        MOVE.W    D1,($0A98).W
        MOVEQ     #0,D0
ALERT_OK:
        MOVE.W    D0,($0A9A).W
        MOVE.W    $A(A1),D4
ALERT_CONT_2:
        SUBQ.W    #1,D0
        BLT.S     ALERT_CONT_3
        LSR.W     #4,D4
        BRA.S     ALERT_CONT_2
ALERT_CONT_3:
        ANDI.W    #$000F,D4
        MOVE.L    D4,D0
        ANDI.W    #3,D0
        BSR.W     ALERT_CONT_6
        BTST.B    #2,D4
        BNE.S     ALERT_CONT_4
        MOVE.W    MinusOne,$E(A6)
        BRA.W     ALERT_SKIP_2
ALERT_CONT_4:
        MOVE.L    #$1FF,D0
        _FlushEvents
        MOVE.W    8(A1),D0
        BSR.W     ALERT_CONT_5
        MOVEA.L   (A2),A1
        SUBQ.W    #4,SP
        CLR.L     -(SP)
        PEA       (A1)
        PEA       ALERT_EMPTY_TITLE(PC)
        ST.B      -(SP)
        MOVE.W    #1,-(SP)
        MOVE.L    MinusOne,-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        MOVE.L    A0,-(SP)
        _NewDialog
        MOVEA.L   (SP),A4
        PEA       -$2C(A6)
        _GetPort
        _SetPort
        TST.W     D3
        BMI.S     ALERT_SKIP
        SUBQ.W    #4,SP
        MOVE.W    D3,-(SP)
        _GetIcon
        MOVE.L    (SP)+,D0
        BEQ.S     ALERT_SKIP
        PEA       ALERT_ICON_RECT(PC)
        MOVE.L    D0,-(SP)
        _PlotIcon
ALERT_SKIP:
        ASR.W     #3,D4
        ADDQ.W    #1,D4
        MOVE.W    D4,$A8(A4)
        MOVE.L    A4,-(SP)
        MOVE.W    D4,-(SP)
        PEA       -$3C(A6)
        MOVE.L    (SP),-(SP)
        PEA       -$28(A6)
        _GetDItem
        LEA       -$28(A6),A0
        MOVEQ     #3,D0
        MOVEQ     #16,D1
        MOVEQ     #4,D2
        BSR.W     ENTRY_4
        MOVE.L    8(A6),-(SP)
        PEA       $E(A6)
        _ModalDialog
        MOVE.L    -$2C(A6),-(SP)
        _SetPort
        MOVE.L    A4,-(SP)
        _DisposDialog
ALERT_SKIP_2:
        BCLR.B    #7,(A2)
        MOVE.W    ($0A9A).W,D1
        ADDQ.W    #1,D1
        CMPI.W    #4,D1
        BLT.S     ALERT_OK_2
        MOVEQ     #3,D1
ALERT_OK_2:
        MOVE.W    D1,($0A9A).W
        MOVEQ     #6,D0
        BRA.S     GETNEWDIALOG_CONT
ALERT_CONT_5:
        SUBQ.W    #4,SP
        MOVE.L    #$4449544C,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        _HandToHand
        RTS
ALERT_CONT_6:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.L    ($0A9C).W,D1
        BEQ.S     ALERT_SKIP_3
        MOVE.W    D0,-(SP)
        MOVEA.L   D1,A0
        JSR       (A0)
ALERT_SKIP_3:
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS
GetNewDialog:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    $10(A6),D0
        BSR.W     COULDALERT_CONT_3
        SUBQ.W    #4,SP
        MOVE.L    $C(A6),-(SP)
        MOVE.L    A1,-(SP)
        PEA       $14(A1)
        ADDQ.L    #8,A1
        MOVE.L    (A1)+,-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.W    (A1)+,-(SP)
        MOVE.L    (A1)+,-(SP)
        MOVE.W    (A1)+,D0
        BSR.S     ALERT_CONT_5
        MOVE.L    A0,-(SP)
        _NewDialog
        BCLR.B    #7,(A2)
        MOVE.L    (SP)+,$12(A6)
        MOVEQ     #10,D0
GETNEWDIALOG_CONT:
        BRA.S     NEWDIALOG_CONT
NewDialog:
        BSR.W     MODALDIALOG_CONT_3
        TST.L     $22(A6)
        BNE.S     NEWDIALOG_OK
        MOVE.L    #$AA,D0
        _NewPtr
        MOVE.L    A0,$22(A6)
NEWDIALOG_OK:
        LEA       $C(A6),A0
        MOVEQ     #30,D0
        SUBA.L    D0,SP
        MOVEA.L   SP,A1
        _BlockMove
        _NewWindow
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,$26(A6)
        MOVEA.L   8(A6),A3
        MOVE.W    #2,$6C(A4)
        MOVE.L    A3,$9C(A4)
        MOVE.W    MinusOne,$A4(A4)
        MOVE.W    ($0AFA).W,$44(A4)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A4,-(SP)
        _SetPort
        MOVE.W    #1,$A8(A4)
        SUBQ.W    #4,SP
        PEA       $10(A4)
        MOVE.L    (SP),-(SP)
        _TENew
        MOVE.L    (SP),$A0(A4)
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A2
        MOVEA.L   $3E(A2),A0
        _DisposHandle
        _SetPort
        BSR.W     DRAWDIALOG_CONT_2
        MOVEQ     #0,D4
        BSR.W     FINDDITEM_CONT
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #30,D0
NEWDIALOG_CONT:
        BRA.S     ISDIALOGEVENT_CONT
NEWDIALOG_CONT_2:
        MOVE.W    (A2),D3
        SUBQ.W    #6,D3
        BEQ.S     NEWDIALOG_OK_2
        SUBQ.W    #2,D3
        BEQ.S     NEWDIALOG_OK_2
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A4
        RTS
NEWDIALOG_OK_2:
        MOVEA.L   2(A2),A4
        RTS
IsDialogEvent:
        BSR.W     MODALDIALOG_CONT_3
        CLR.W     $C(A6)
        MOVEA.L   8(A6),A2
        BSR.S     NEWDIALOG_CONT_2
        CMPI.W    #2,$6C(A4)
        BNE.S     ISDIALOGEVENT_SKIP
        MOVE.W    (A2),D3
        SUBQ.W    #1,D3
        BNE.S     ISDIALOGEVENT_NO
        SUBQ.W    #2,SP
        MOVE.L    $A(A2),-(SP)
        PEA       -$14(A6)
        _FindWindow
        SUBQ.W    #3,(SP)+
        BNE.S     ISDIALOGEVENT_SKIP
        CMPA.L    -$14(A6),A4
        BNE.S     ISDIALOGEVENT_SKIP
ISDIALOGEVENT_NO:
        ADDQ.B    #1,$C(A6)
ISDIALOGEVENT_SKIP:
        MOVEQ     #4,D0
ISDIALOGEVENT_CONT:
        BRA.S     DIALOGSELECT_CONT
DialogSelect:
        BSR.W     MODALDIALOG_CONT_3
        CLR.W     $14(A6)
        MOVEA.L   $C(A6),A3
        CLR.L     (A3)
        MOVEA.L   $10(A6),A2
        BSR.S     NEWDIALOG_CONT_2
        MOVE.L    A4,(A3)
        BSR.W     DRAWDIALOG_CONT_2
        MOVEA.L   $10(A6),A0
        LEA       -$4C(A6),A1
        MOVEQ     #16,D0
        _BlockMove
        BSR.W     RETURNS_15
        TST.W     D3
        BMI.S     DIALOGSELECT_NO
        ADDQ.B    #1,$14(A6)
DIALOGSELECT_NO:
        MOVEA.L   8(A6),A0
        MOVE.W    D3,(A0)
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #12,D0
DIALOGSELECT_CONT:
        BRA.S     MODALDIALOG_CONT_2
ModalDialog:
        BSR.W     MODALDIALOG_CONT_3
MODALDIALOG_NEXT:
        _SystemTask
        SUBQ.W    #6,SP
        MOVE.W    #$01FF,-(SP)
        PEA       -$4C(A6)
        _GetNextEvent
        MOVE.L    $C(A6),D3
        BNE.S     MODALDIALOG_CONT
        LEA       INITDIALOGS_LOOP_EXIT(PC),A0
        MOVE.L    A0,D3
MODALDIALOG_CONT:
        _FrontWindow
        PEA       -$4C(A6)
        MOVE.L    8(A6),-(SP)
        MOVEA.L   D3,A0
        JSR       (A0)
        TST.B     (SP)+
        BNE.S     MODALDIALOG_EXIT
        SUBQ.W    #2,SP
        PEA       -$4C(A6)
        _IsDialogEvent
        TST.W     (SP)+
        BEQ.S     MODALDIALOG_NO
        SUBQ.W    #2,SP
        PEA       -$4C(A6)
        PEA       -$1C(A6)
        MOVE.L    8(A6),-(SP)
        _DialogSelect
        TST.W     (SP)+
        BLE.S     MODALDIALOG_NEXT
MODALDIALOG_EXIT:
        MOVEQ     #8,D0
MODALDIALOG_CONT_2:
        BRA.S     MODALDIALOG_CONT_4
MODALDIALOG_NO:
        MOVE.W    -$4C(A6),D0
        SUBQ.W    #1,D0
        BNE.S     MODALDIALOG_NEXT
        MOVEQ     #1,D0
        BSR.W     ALERT_CONT_6
        BRA.S     MODALDIALOG_NEXT
MODALDIALOG_CONT_3:
        MOVEA.L   (SP)+,A0
        LINK.W    A6,#-$4C
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JMP       (A0)
MODALDIALOG_CONT_4:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.L    D0,SP
        JMP       (A0)
DrawDialog:
        BSR.S     MODALDIALOG_CONT_3
        MOVEA.L   8(A6),A4
        BSR.S     DRAWDIALOG_CONT_2
        MOVE.L    A4,-(SP)
        _DrawControls
        MOVEQ     #1,D4
        BSR.W     FINDDITEM_CONT
        BSR.S     CLOSEDIALOG_NO_2_CONT_2
        BRA.S     CLOSEDIALOG_CONT
CloseDialog:
        BSR.S     MODALDIALOG_CONT_3
        MOVEA.L   8(A6),A4
        BSR.S     DRAWDIALOG_CONT_2
        MOVE.L    $1C(A4),-(SP)
        _SetEmptyRgn
        MOVEQ     #2,D4
        BSR.W     FINDDITEM_CONT
        BSR.S     CLOSEDIALOG_NO_2_CONT_2
        MOVEA.L   $A0(A4),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $A0(A4),A0
        _DisposHandle
        MOVE.L    A4,-(SP)
        _CloseWindow
CLOSEDIALOG_CONT:
        MOVEQ     #4,D0
CLOSEDIALOG_CONT_2:
        BRA.S     MODALDIALOG_CONT_4
DRAWDIALOG_CONT_2:
        PEA       -$2C(A6)
        _GetPort
        MOVE.L    A4,-(SP)
        _SetPort
        MOVEA.L   $9C(A4),A3
        BSET.B    #7,(A3)
        MOVEQ     #-1,D3
        MOVE.W    $A4(A4),D2
        BMI.S     CLOSEDIALOG_NO_2
DRAWDIALOG_LOOP:
        BSR.W     DLGMGR_NEXT_4
        DBF       D2,DRAWDIALOG_LOOP
        BRA.S     CLOSEDIALOG_NO_2_CONT
CLOSEDIALOG_NO_2:
        BSR.W     DLGMGR_NEXT_4
        BEQ.S     CLOSEDIALOG_NO_2_CONT_3
        BTST.B    #4,$C(A2)
        BEQ.S     CLOSEDIALOG_NO_2
CLOSEDIALOG_NO_2_CONT:
        MOVEQ     #-2,D2
        BRA.W     ENTRY_3
CLOSEDIALOG_NO_2_CONT_2:
        BCLR.B    #7,(A3)
        MOVE.L    -$2C(A6),-(SP)
        _SetPort
CLOSEDIALOG_NO_2_CONT_3:
        RTS
DisposDialog:
        MOVEA.L   4(SP),A0
        MOVE.L    $9C(A0),-(SP)
        MOVE.L    A0,-(SP)
        _CloseDialog
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _DisposPtr
        JMP       (A1)
DISPOSEDIALOG_CONT_4:
        MOVEA.L   (A2),A0
        SUBQ.W    #4,SP
        MOVE.L    #$4449544C,-(SP)
        MOVE.W    8(A0),-(SP)
DISPOSEDIALOG_EXIT:
        _GetResource
        MOVEA.L   (SP)+,A2
        RTS
CouldAlert:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    8(A6),D0
        BSR.S     COULDALERT_CONT_2
        BEQ.S     FREEALERT_ERR
        ANDI.B    #$3F,(A2)
        BSR.S     DISPOSEDIALOG_CONT_4
        BCLR.B    #6,(A2)
        MOVEA.L   A2,A3
        MOVEQ     #-2,D4
        BSR.S     FREEALERT_CONT_3
        BCLR.B    #6,(A2)
        BRA.S     FREEALERT_ERR
COULDALERT_CONT_2:
        MOVEA.L   #$414C5254,A0
        BRA.S     COULDALERT_CONT_4
COULDALERT_CONT_3:
        MOVEA.L   #$444C4F47,A0
COULDALERT_CONT_4:
        SUBQ.W    #4,SP
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP),A2
        BSET.B    #7,(A2)
        MOVEA.L   (A2),A1
        TST.L     (SP)+
        RTS
FreeAlert:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    8(A6),D0
        BSR.S     COULDALERT_CONT_2
        BEQ.S     FREEALERT_ERR
        BCLR.B    #7,(A2)
        BSR.W     DLGMGR_CONT_8
        BSR.S     DISPOSEDIALOG_CONT_4
        BSR.W     DLGMGR_CONT_8
        MOVEA.L   A2,A3
        MOVEQ     #-1,D4
        BSR.S     FREEALERT_CONT_3
        BSR.W     DLGMGR_CONT_8
FREEALERT_ERR:
        MOVEQ     #2,D0
FREEALERT_CONT_2:
        BRA.W     CLOSEDIALOG_CONT_2
FREEALERT_CONT_3:
        BSET.B    #7,(A3)
        BSR.W     FINDDITEM_CONT
        BCLR.B    #7,(A3)
        SUBQ.W    #4,SP
        MOVE.L    #$57444546,-(SP)
        CLR.W     -(SP)
        BRA.W     DISPOSEDIALOG_EXIT
ParamText:
        LEA       ($0AB0).W,A1
        MOVEQ     #3,D2
PARAMTEXT_LOOP:
        MOVE.L    4(SP),D1
        MOVEA.L   -(A1),A0
        BEQ.S     PARAMTEXT_SKIP
        MOVE.L    A0,D0
        BEQ.S     PARAMTEXT_NO
        _DisposHandle
PARAMTEXT_NO:
        MOVEA.L   D1,A0
        BSR.W     ENTRY_5
        MOVE.L    A0,(A1)
PARAMTEXT_SKIP:
        MOVE.L    (SP)+,(SP)
        DBF       D2,PARAMTEXT_LOOP
        RTS
ErrorSound:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,($0A9C).W
        JMP       (A0)
GetDItem:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   $16(A6),A4
        BSR.W     DRAWDIALOG_CONT_2
        MOVE.W    $14(A6),D3
        SUBQ.W    #1,D3
        BSR.W     ENTRY_5_CONT
        BEQ.S     GETDITEM_SKIP
        LEA       4(A2),A0
        MOVEA.L   8(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEM.L   $C(A6),A0-A1
        MOVE.L    (A2),(A0)
        MOVEQ     #0,D0
        MOVE.B    $C(A2),D0
        MOVE.W    D0,(A1)
GETDITEM_SKIP:
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #18,D0
GETDITEM_CONT:
        BRA.W     FREEALERT_CONT_2
SetDItem:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   $14(A6),A4
        BSR.W     DRAWDIALOG_CONT_2
        MOVE.W    $12(A6),D3
        SUBQ.W    #1,D3
        BSR.W     ENTRY_5_CONT
        BEQ.S     SETDITEM_SKIP
        MOVEA.L   8(A6),A0
        LEA       4(A2),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    $C(A6),(A2)
        MOVE.B    $11(A6),$C(A2)
SETDITEM_SKIP:
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #16,D0
SETDITEM_CONT:
        BRA.S     GETDITEM_CONT
GetIText:
        MOVEQ     #0,D1
        SUBQ.B    #1,D1
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   8(A6),A1
        MOVEA.L   $C(A6),A0
        _GetHandleSize
        CMP.L     D1,D0
        BLE.S     GETITEXT_OK
        MOVE.L    D1,D0
GETITEXT_OK:
        MOVE.B    D0,(A1)+
        MOVEA.L   (A0),A0
        _BlockMove
        BRA.S     SETITEXT_CONT
SetIText:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   8(A6),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        MOVEA.L   $C(A6),A1
        MOVE.L    A1,D6
        _PtrToXHand
        MOVEA.L   ($09D6).W,A4
SETITEXT_NEXT:
        CMPI.W    #2,$6C(A4)
        BNE.S     SETITEXT_SKIP
        BSR.W     DRAWDIALOG_CONT_2
        MOVEQ     #-1,D3
SETITEXT_NEXT_2:
        BSR.W     DLGMGR_NEXT_4
        BEQ.S     SETITEXT_DONE
        CMP.L     (A2),D6
        BNE.S     SETITEXT_NEXT_2
        CMP.W     $A4(A4),D3
        BNE.S     SETITEXT_NO
        MOVE.L    $A0(A4),-(SP)
        _TECalText
SETITEXT_NO:
        PEA       -$28(A6)
        MOVE.L    (SP),-(SP)
        _EraseRect
        BSR.W     DLGMGR_CONT_18
        _ValidRect
SETITEXT_DONE:
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
SETITEXT_SKIP:
        MOVEA.L   $90(A4),A4
        MOVE.L    A4,D0
        BNE.S     SETITEXT_NEXT
SETITEXT_CONT:
        MOVEQ     #8,D0
SETITEXT_CONT_2:
        BRA.S     SETDITEM_CONT
SelIText:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   $E(A6),A4
        BSR.W     DRAWDIALOG_CONT_2
        MOVE.W    $C(A6),D3
        SUBQ.W    #1,D3
        BSR.W     ENTRY_5_CONT
        MOVE.L    8(A6),D2
        SWAP      D2
        BSR.W     ENTRY_2
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #10,D0
        BRA.S     SETITEXT_CONT_2
FINDDITEM_CONT:
        MOVEM.L   D0-D7/A0-A4,-(SP)
        MOVEQ     #-1,D3
FINDDITEM_EXIT_2:
        BSR.W     DLGMGR_NEXT_4
        BNE.S     ENTRY
        MOVEM.L   (SP)+,D0-D7/A0-A4
        RTS
FINDDITEM_CONT_2:
        MOVEA.L   (A2),A0
        MOVE.B    $C(A2),D0
        RTS
ENTRY:
        BSR.S     FINDDITEM_CONT_2
        PEA       FINDDITEM_EXIT_2(PC)
        CMPI.W    #1,D4
        BGT.W     DLGMGR_CONT_24
        BEQ.W     DLGMGR_CONT_18
        TST.W     D4
        BEQ.S     DLGMGR_CONT_9
        BTST.B    #2,D0
        BNE.S     DLGMGR_CONT
        ROXR.W    #7,D0
        BMI.S     DLGMGR_CONT_4
        BCS.S     DLGMGR_CONT_5
        RTS
DLGMGR_CONT:
        ANDI.W    #3,D0
        CMPI.W    #3,D0
        BNE.S     DLGMGR_CONT_3
        PEA       DLGMGR_CONT_2(PC)
        MOVE.L    #$434E544C,D1
        BRA.S     DLGMGR_CONT_6
DLGMGR_CONT_2:
        MOVEA.L   (A2),A1
        MOVE.W    $10(A1),D0
DLGMGR_CONT_3:
        MOVE.L    #$43444546,D1
        BRA.S     DLGMGR_CONT_7
DLGMGR_CONT_4:
        MOVE.L    #$49434F4E,D1
        BRA.S     DLGMGR_CONT_6
DLGMGR_CONT_5:
        MOVE.L    #$50494354,D1
DLGMGR_CONT_6:
        MOVE.W    $E(A2),D0
DLGMGR_CONT_7:
        SUBQ.W    #4,SP
        MOVE.L    D1,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A2
        CMPI.W    #$FFFF,D4
        BEQ.S     DLGMGR_CONT_8
        BCLR.B    #6,(A2)
        RTS
DLGMGR_CONT_8:
        SUBQ.W    #2,SP
        MOVE.L    A2,-(SP)
        _GetResAttrs
        MOVE.W    (SP)+,D0
        BTST.B    #5,D0
        BEQ.S     DLGMGR_NO
        BSET.B    #6,(A2)
DLGMGR_NO:
        RTS
DLGMGR_CONT_9:
        MOVE.L    A0,D1
        BEQ.S     DLGMGR_EMPTY
        RTS
DLGMGR_EMPTY:
        BTST.B    #2,D0
        BNE.S     DLGMGR_CONT_14
        ROXR.W    #5,D0
        BCS.S     DLGMGR_CONT_10
        BMI.S     DLGMGR_CONT_10
        ROXR.W    #2,D0
        BMI.S     DLGMGR_CONT_11
        BCS.S     DLGMGR_CONT_12
        RTS
DLGMGR_CONT_10:
        LEA       $D(A2),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        _PtrToHand
        MOVE.L    A0,-(SP)
        BRA.S     DLGMGR_CONT_16
DLGMGR_CONT_11:
        MOVE.L    #$49434F4E,D0
        BRA.S     DLGMGR_CONT_13
DLGMGR_CONT_12:
        MOVE.L    #$50494354,D0
DLGMGR_CONT_13:
        SUBQ.W    #4,SP
        MOVE.L    D0,-(SP)
        MOVE.W    $E(A2),-(SP)
        _GetResource
        BRA.S     DLGMGR_CONT_16
DLGMGR_CONT_14:
        ANDI.W    #3,D0
        CMPI.W    #3,D0
        BNE.S     DLGMGR_NO_2
        SUBQ.W    #4,SP
        MOVE.W    $E(A2),-(SP)
        MOVE.L    A4,-(SP)
        _GetNewControl
        MOVE.L    (SP),-(SP)
        MOVE.L    4(A2),-(SP)
        _MoveControl
        BRA.S     DLGMGR_CONT_15
DLGMGR_NO_2:
        SUBQ.W    #4,SP
        MOVE.L    A4,-(SP)
        PEA       -$28(A6)
        PEA       $D(A2)
        ST.B      -(SP)
        CLR.L     -(SP)
        MOVE.W    #1,-(SP)
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)
        _NewControl
DLGMGR_CONT_15:
        PEA       -$28(A6)
        _ValidRect
DLGMGR_CONT_16:
        MOVE.L    (SP)+,(A2)
        RTS
DLGMGR_CONT_18:
        BSR.W     FINDDITEM_CONT_2
        BTST.B    #2,D0
        BNE.S     DLGMGR_SKIP_2
        ROXR.W    #5,D0
        BCS.S     DLGMGR_CONT_22
        BMI.S     DLGMGR_CONT_22
        ROXR.W    #2,D0
        BMI.S     DLGMGR_CONT_20
        BCS.S     DLGMGR_CONT_21
        MOVE.L    (A2),D0
        BEQ.S     DLGMGR_SKIP
        MOVE.L    A4,-(SP)
        MOVE.W    D3,-(SP)
        ADDQ.W    #1,(SP)
        MOVEA.L   D0,A0
        JSR       (A0)
DLGMGR_SKIP:
        RTS
DLGMGR_CONT_20:
        PEA       -$28(A6)
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)
        _LoadResource
        _PlotIcon
        RTS
DLGMGR_CONT_21:
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)
        _LoadResource
        PEA       -$28(A6)
        _DrawPicture
DLGMGR_SKIP_2:
        RTS
DLGMGR_CONT_22:
        SMI.B     D7
        CMP.W     $A4(A4),D3
        BNE.S     DLGMGR_NO_3
        PEA       -$28(A6)
        MOVE.L    (SP),-(SP)
        _EraseRect
        MOVE.L    $A0(A4),-(SP)
        _TEUpdate
DLGMGR_CONT_23:
        TST.B     D7
        BNE.S     DLGMGR_SKIP_3
        LEA       -$28(A6),A0
        MOVEQ     #1,D0
        MOVEQ     #1,D1
        MOVEQ     #3,D2
        BSR.W     ENTRY_4
DLGMGR_SKIP_3:
        RTS
DLGMGR_NO_3:
        MOVEM.L   D2-D7/A3-A4,-(SP)
        MOVEA.L   (A2),A0
        _HandToHand
        MOVE.L    A0,D7
        MOVEQ     #2,D5
        LEA       ($0AA0).W,A3
        LEA       DLGMGR_CONT_22_CONT_6(PC),A4
        MOVEQ     #3,D6
DLGMGR_CONT_22_LOOP:
        MOVEQ     #0,D3
DLGMGR_CONT_22_CONT_3:
        MOVEQ     #0,D0
        MOVE.L    (A3),D4
        BEQ.S     DLGMGR_CONT_22_CONT_4
        MOVEA.L   D4,A0
        _HLock
        MOVEA.L   (A0),A0
        MOVE.B    (A0)+,D0
DLGMGR_CONT_22_CONT_4:
        SUBQ.W    #4,SP
        MOVE.L    D7,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    D0,-(SP)
        _Munger
        MOVE.L    (SP)+,D3
        BPL.S     DLGMGR_CONT_22_CONT_3
        TST.L     D4
        BEQ.S     DLGMGR_CONT_22_CONT_5
        MOVEA.L   D4,A0
        _HUnlock
DLGMGR_CONT_22_CONT_5:
        ADDQ.W    #2,A4
        ADDQ.W    #4,A3
        DBF       D6,DLGMGR_CONT_22_LOOP
        MOVEA.L   D7,A0
        BSET.B    #7,(A0)
        MOVE.L    (A0),-(SP)
        _GetHandleSize
        MOVE.L    D0,-(SP)
        PEA       -$28(A6)
        CLR.W     -(SP)
        _TextBox
        MOVEA.L   D7,A0
        _DisposHandle
        MOVEM.L   (SP)+,D2-D7/A3-A4
        BRA.S     DLGMGR_CONT_23
DLGMGR_CONT_22_CONT_6:
        DC.B      '^0^1^2^3'
DLGMGR_CONT_24:
        ROR.W     #3,D0
        BCS.W     DLGMGR_SKIP_2
        ROXR.W    #2,D0
        BCS.S     DLGMGR_CONT_26
        BMI.S     DLGMGR_CONT_26
DLGMGR_CONT_25:
        CLR.L     (A2)
        RTS
DLGMGR_CONT_26:
        _DisposHandle
        BRA.S     DLGMGR_CONT_25
        MOVE.L    A0,-(SP)
        _DisposControl
        BRA.S     DLGMGR_CONT_25
DLGMGR_CONT_28:
        MOVEA.L   -$4A(A6),A0
        TST.W     $A4(A0)
        BMI.S     DLGMGR_EXIT
        MOVE.L    $A0(A0),-(SP)
        MOVE.L    A0,-(SP)
        _SetPort
        BTST.B    #0,-$3D(A6)
        BEQ.S     DLGMGR_NO_4
        _TEActivate
        BRA.S     DLGMGR_SKIP_5
DLGMGR_NO_4:
        _TEDeactivate
DLGMGR_SKIP_5:
        MOVE.L    A4,-(SP)
        _SetPort
        BRA.S     DLGMGR_EXIT
RETURNS_15:
        MOVE.W    -$4C(A6),D0
        SUBQ.W    #1,D0
        BEQ.W     DLGMGR_CONT_32
        SUBQ.W    #2,D0
        BEQ.S     DLGMGR_CONT_30
        SUBQ.W    #2,D0
        BEQ.S     DLGMGR_CONT_30
        SUBQ.W    #1,D0
        BEQ.S     DLGMGR_CONT_29
        SUBQ.W    #2,D0
        BEQ.S     DLGMGR_CONT_28
        TST.W     $A4(A4)
        BMI.S     DLGMGR_EXIT
        MOVE.L    $A0(A4),-(SP)
        _TEIdle
DLGMGR_EXIT:
        MOVEQ     #-1,D3
        RTS
DLGMGR_CONT_29:
        MOVE.L    A4,-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        _BeginUpDate
        BSR.W     DrawDialog
        _EndUpDate
        BRA.S     DLGMGR_EXIT
DLGMGR_CONT_30:
        MOVE.B    -$47(A6),D1
        CMPI.B    #9,D1
        BEQ.S     DLGMGR_NEXT_2
        MOVE.W    $A4(A4),D3
        BMI.S     DLGMGR_EXIT
        MOVE.W    D1,-(SP)
        MOVE.L    $A0(A4),-(SP)
        _TEKey
        BRA.S     DLGMGR_EXIT_2
DLGMGR_NEXT_2:
        MOVE.W    $A4(A4),D3
DLGMGR_SKIP_6:
        BSR.S     DLGMGR_NEXT_4
        BEQ.S     DLGMGR_CONT_31
        CMP.W     $A4(A4),D3
        BEQ.S     DLGMGR_EXIT
        BTST.B    #4,$C(A2)
        BEQ.S     DLGMGR_SKIP_6
        MOVE.L    #$7FFF,D2
        BSR.W     ENTRY_2
DLGMGR_EXIT_2:
        BRA.S     DLGMGR_EXIT_4
DLGMGR_CONT_31:
        MOVEQ     #-1,D3
        TST.W     $A4(A4)
        BPL.S     DLGMGR_SKIP_6
DLGMGR_EXIT_3:
        BRA.S     DLGMGR_EXIT
DLGMGR_NEXT_4:
        ADDQ.W    #1,D3
        BSR.W     ENTRY_5_CONT
        RTS
DLGMGR_CONT_32:
        MOVE.L    -$42(A6),-$1C(A6)
        PEA       -$1C(A6)
        _GlobalToLocal
        MOVEQ     #-1,D3
DLGMGR_NEXT_3:
        BSR.S     DLGMGR_NEXT_4
        BEQ.S     DLGMGR_EXIT_3
        SUBQ.W    #2,SP
        MOVE.L    -$1C(A6),-(SP)
        PEA       -$28(A6)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     DLGMGR_NEXT_3
        BTST.B    #2,$C(A2)
        BEQ.S     DLGMGR_NO_5
        SUBQ.W    #2,SP
        MOVE.L    -$1C(A6),-(SP)
        MOVE.L    A4,-(SP)
        PEA       -$18(A6)
        _FindControl
        MOVE.W    (SP)+,D0
        BEQ.S     DLGMGR_EXIT_3
        SUBQ.W    #2,SP
        MOVE.L    -$18(A6),-(SP)
        MOVE.L    -$1C(A6),-(SP)
        MOVE.L    MinusOne,-(SP)
        _TrackControl
        TST.W     (SP)+
        BEQ.S     DLGMGR_EXIT_3
DLGMGR_EXIT_4:
        BRA.S     DLGMGR_EXIT_5
DLGMGR_NO_5:
        BTST.B    #4,$C(A2)
        BEQ.S     DLGMGR_EXIT_5
        CMP.W     $A4(A4),D3
        BEQ.S     DLGMGR_OK
        MOVEQ     #0,D2
        BSR.S     ENTRY_2
DLGMGR_OK:
        TST.W     $A4(A4)
        BMI.S     DLGMGR_EXIT_5
        MOVE.L    -$1C(A6),-(SP)
        BTST.B    #1,-$3E(A6)
        SNE.B     -(SP)
        MOVE.L    $A0(A4),-(SP)
        _TEClick
DLGMGR_EXIT_5:
        BTST.B    #7,$C(A2)
        BNE.W     DLGMGR_EXIT_3
        ADDQ.W    #1,D3
        RTS
ENTRY_2:
        TST.W     $A4(A4)
        BMI.S     DLGMGR_SKIP_7
        MOVE.L    $A0(A4),-(SP)
        _TEDeactivate
DLGMGR_SKIP_7:
        BSR.S     DLGMGR_CONT_33
        TST.W     $A4(A4)
        BMI.S     DLGMGR_SKIP_8
        MOVE.L    $A0(A4),-(SP)
        _TEActivate
DLGMGR_SKIP_8:
        RTS
ENTRY_3:
        CMP.W     $A4(A4),D3
        BEQ.S     DLGMGR_EXIT_6
DLGMGR_CONT_33:
        MOVE.L    (A2),D0
        BLE.S     DLGMGR_EXIT_6
        MOVE.W    D3,$A4(A4)
        BMI.S     DLGMGR_EXIT_6
        MOVEA.L   $A0(A4),A0
        MOVEA.L   (A0),A1
        MOVE.L    D0,$3E(A1)
        MOVEQ     #-2,D0
        CMP.L     D0,D2
        BEQ.S     DLGMGR_SKIP_9
        MOVE.L    D2,$20(A1)
DLGMGR_SKIP_9:
        LEA       (A1),A0
        MOVE.L    -$28(A6),(A0)+
        MOVE.L    -$24(A6),(A0)+
        MOVE.L    -$28(A6),(A0)+
        MOVE.L    -$24(A6),(A0)+
        MOVE.W    D0,$32(A1)
        MOVE.L    $A0(A4),-(SP)
        _TECalText
DLGMGR_EXIT_6:
        RTS
ENTRY_4:
        MOVE.L    A0,-(SP)
        MOVE.W    D2,-(SP)
        MOVE.W    D2,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.L    A0,-(SP)
        NEG.W     D2
        MOVE.W    D2,-(SP)
        MOVE.W    D2,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    D0,-(SP)
        _PenSize
        _InsetRect
        _FrameRoundRect
        _InsetRect
        RTS
ENTRY_5:
        MOVEM.L   D0-D2/A1-A2,-(SP)
        MOVE.L    A0,-(SP)
        _NewString
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D1-D2/A1-A2
        RTS
ENTRY_5_CONT:
        MOVE.L    A3,D0
        BEQ.S     ENTRY_5_CONT_2
        MOVE.L    D0,-(SP)
        _LoadResource
        MOVEA.L   (A3),A2
        MOVE.W    (A2)+,D0
        TST.W     D3
        BLT.S     ENTRY_5_CONT_2
        CMP.W     D3,D0
        BLT.S     ENTRY_5_CONT_2
        MOVE.W    D3,D0
ENTRY_5_LOOP:
        TST.W     D0
        BEQ.S     ENTRY_5_CONT_3
        MOVEQ     #14,D1
        ADD.B     $D(A2),D1
        ADDQ.W    #1,D1
        ANDI.W    #$FFFE,D1
        ADDA.W    D1,A2
        DBF       D0,ENTRY_5_LOOP
ENTRY_5_CONT_2:
        SUBA.L    A2,A2
ENTRY_5_CONT_3:
        LEA       4(A2),A0
        LEA       -$28(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    A2,D0
        RTS
