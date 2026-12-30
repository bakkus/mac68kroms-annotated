; CMGR.s
; Control Manager
; $00D19A-$00D724

NewControl:
        LINK.W    A6,#0
        MOVEM.L   A2-A4,-(SP)
        LEA       $22(A6),A4
        MOVEQ     #41,D0
        MOVEQ     #0,D1
        MOVEA.L   $16(A6),A0
        MOVE.B    (A0),D1
        ADD.L     D1,D0
        _NewHandle
        MOVEA.L   A0,A3
        MOVE.L    A0,(A4)
        MOVEA.L   (A3),A2
        MOVEA.L   -(A4),A1
        MOVE.L    A1,4(A2)
        MOVE.L    $8C(A1),(A2)
        MOVE.L    A3,$8C(A1)
        LEA       8(A2),A1
        MOVEA.L   -(A4),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        CLR.B     $10(A2)
        MOVE.L    A3,-(SP)
        MOVE.L    -(A4),-(SP)
        _SetCTitle
        MOVEA.L   (A3),A2
        LEA       $10(A2),A0
        SUBQ.W    #2,A4
        TST.B     (A4)
        SNE.B     (A0)+
        CLR.B     (A0)+
        MOVE.W    -(A4),(A0)+
        MOVE.W    -(A4),(A0)+
        MOVE.W    -(A4),(A0)+
        MOVE.W    -(A4),D0
        LSR.W     #4,D0
NEWCONTROL_CONT_4:
        SUBQ.W    #4,SP
        MOVE.L    #$43444546,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEQ     #0,D0
        MOVEA.L   (A3),A0
        LEA       $18(A0),A0
        MOVE.L    (SP)+,(A0)
        BEQ.S     NEWCONTROL_CONT_4
        MOVE.W    (A4),D0
        ANDI.W    #$000F,D0
        MOVE.B    D0,(A0)
        ADDQ.W    #4,A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVE.L    -(A4),(A0)+
        MOVEQ     #3,D0
        BSR.S     NEWCONTROL_FOUND
        TST.B     $14(A6)
        BEQ.S     NEWCONTROL_CONT_5
        MOVEQ     #0,D1
        BSR.S     NEWCONTROL_CONT_6
NEWCONTROL_CONT_5:
        MOVEM.L   (SP)+,A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$001A,SP
        JMP       (A0)
NEWCONTROL_CONT_6:
        MOVEQ     #0,D0
        MOVEA.L   (A3),A0
        TST.B     $10(A0)
        BEQ.S     NEWCONTROL_OK_RTS
NEWCONTROL_FOUND:
        BSR.W     DRAGCONTROL_CONT_2
        CLR.L     -(SP)
        MOVEA.L   (A3),A0
        MOVEQ     #0,D2
        MOVE.B    $18(A0),D2
        MOVE.W    D2,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.L    D1,-(SP)
        MOVEA.L   (A3),A0
        MOVEA.L   $18(A0),A0
        TST.L     (A0)
        BNE.S     NEWCONTROL_OK
        MOVE.L    A0,-(SP)
        CLR.B     (SP)
        _LoadResource
NEWCONTROL_OK:
        BSET.B    #7,(A0)
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVE.L    (SP)+,D0
        MOVEA.L   (A3),A0
        MOVEA.L   $18(A0),A0
        BCLR.B    #7,(A0)
NEWCONTROL_CONT_2:
        _SetPort
NEWCONTROL_OK_RTS:
        RTS
NEWCONTROL_CONT_3:
        BSR.W     DRAGCONTROL_CONT_2
        MOVEM.L   A1-A4,-(SP)
        _NewRgn
        MOVEA.L   (SP),A4
        MOVEQ     #2,D0
        MOVE.L    A4,D1
        BCLR.B    #$1F,D1
        BSR.S     NEWCONTROL_FOUND
        _EraseRgn
        MOVE.L    A4,-(SP)
        _InvalRgn
        MOVE.L    A4,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,A2-A4
        BRA.S     NEWCONTROL_CONT_2
DisposControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        BSR.S     NEWCONTROL_CONT_3
        MOVEA.L   A3,A0
        MOVEA.L   (A3),A1
        MOVEA.L   4(A1),A1
        LEA       $8C(A1),A1
        BSR.W     DRAWCONTROLS_CONT_2
        MOVEQ     #4,D0
        BSR.S     NEWCONTROL_FOUND
        MOVEA.L   A3,A0
        _DisposHandle
        BRA.S     SHOWCONTROL_EXIT
KillControls:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
KILLCONTROLS_EMPTY:
        MOVE.L    $8C(A3),D0
        BEQ.S     SHOWCONTROL_EXIT
        MOVE.L    D0,-(SP)
        _DisposControl
        BRA.S     KILLCONTROLS_EMPTY
ShowControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     $10(A0)
        BNE.S     SHOWCONTROL_EXIT
        ST.B      $10(A0)
        MOVEQ     #0,D1
        BSR.W     NEWCONTROL_CONT_6
SHOWCONTROL_EXIT:
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)
        RTS
HideControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVEA.L   (A3),A0
        TST.B     $10(A0)
        BEQ.S     SHOWCONTROL_EXIT
        BSR.W     NEWCONTROL_CONT_3
        MOVEA.L   (A3),A0
        CLR.B     $10(A0)
        BRA.S     SHOWCONTROL_EXIT
MoveControl:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    $10(A0),D3
        MOVE.L    A3,-(SP)
        _HideControl
        MOVEA.L   (A3),A0
        ADDQ.W    #8,A0
        MOVE.W    $C(SP),D0
        SUB.W     (A0),D0
        MOVE.W    $E(SP),D1
        SUB.W     2(A0),D1
        MOVE.L    A0,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D0,-(SP)
        _OffsetRect
MOVECONTROL_OK:
        TST.B     D3
        BEQ.S     MOVECONTROL_SKIP
        MOVE.L    A3,-(SP)
        _ShowControl
MOVECONTROL_SKIP:
        MOVEM.L   (SP)+,D3/A3
MOVECONTROL_CONT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
GetCRefCon:
        MOVEQ     #36,D1
MOVECONTROL_CONT_4:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        MOVE.L    0(A1,D1.W),(SP)
        JMP       (A0)
SetCRefCon:
        MOVEQ     #36,D1
SETCREFCON_CONT:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        MOVE.L    D0,0(A1,D1.W)
        JMP       (A0)
GetCtlAction:
        MOVEQ     #32,D1
        BRA.S     MOVECONTROL_CONT_4
SetCtlAction:
        MOVEQ     #32,D1
        BRA.S     SETCREFCON_CONT
SizeControl:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    $10(A0),D3
        MOVE.L    A3,-(SP)
        _HideControl
        MOVE.W    $C(SP),D0
        MOVE.W    $E(SP),D1
        MOVEA.L   (A3),A0
        ADDQ.W    #8,A0
        ADD.W     (A0)+,D0
        ADD.W     (A0)+,D1
        MOVE.W    D0,(A0)+
        MOVE.W    D1,(A0)+
        BRA.S     MOVECONTROL_OK
HiliteControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(SP),A3
        MOVEA.L   (A3),A0
        MOVEQ     #0,D1
        MOVEQ     #0,D0
        MOVE.B    9(SP),D1
        MOVE.B    $11(A0),D0
        CMP.B     D0,D1
        BEQ.S     HILITECONTROL_OK
        MOVE.B    D1,$11(A0)
        BNE.S     HILITECONTROL_CONT
        MOVE.W    D0,D1
HILITECONTROL_CONT:
        BSR.W     NEWCONTROL_CONT_6
HILITECONTROL_OK:
        MOVEA.L   (SP)+,A3
HILITECONTROL_CONT_2:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
GetCTitle:
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.L    D0,-(SP)
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        _BlockMove
        RTS
SetCTitle:
        MOVEM.L   D3/A3-A4,-(SP)
        MOVEA.L   $14(SP),A3
        MOVEA.L   (A3),A0
        MOVE.B    $10(A0),D3
        MOVE.L    A3,-(SP)
        _HideControl
        MOVEA.L   $10(SP),A4
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        MOVE.L    D0,-(SP)
        ADDI.W    #$0029,D0
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVE.L    (SP)+,D0
        MOVEA.L   A4,A0
        MOVEA.L   (A3),A1
        LEA       $28(A1),A1
        ADDQ.W    #1,D0
        _BlockMove
        TST.B     D3
        BEQ.S     GETCTITLE_SKIP
        MOVE.L    A3,-(SP)
        _ShowControl
GETCTITLE_SKIP:
        MOVEM.L   (SP)+,D3/A3-A4
        BRA.W     MOVECONTROL_CONT
GetCtlValue:
        MOVEQ     #18,D0
GETCTLVALUE_CONT:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.W    0(A0,D0.W),(SP)
        JMP       (A1)
GetMinCtl:
        MOVEQ     #20,D0
        BRA.S     GETCTLVALUE_CONT
GetMaxCtl:
        MOVEQ     #22,D0
        BRA.S     GETCTLVALUE_CONT
SetCtlValue:
        MOVEQ     #18,D0
SETCTLVALUE_CONT:
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(SP),A3
        MOVE.W    8(SP),D1
        MOVEA.L   (A3),A0
        CMP.W     0(A0,D0.W),D1
        BEQ.S     SETCTLVALUE_OK
        MOVE.W    D1,0(A0,D0.W)
        MOVE.W    $12(A0),D1
        CMP.W     $14(A0),D1
        BGE.S     SETCTLVALUE_NO
        MOVE.W    $14(A0),D1
SETCTLVALUE_NO:
        CMP.W     $16(A0),D1
        BLE.S     SETCTLVALUE_NO_2
        MOVE.W    $16(A0),D1
SETCTLVALUE_NO_2:
        MOVE.W    D1,$12(A0)
        MOVE.W    #$0081,D1
        BSR.W     NEWCONTROL_CONT_6
SETCTLVALUE_OK:
        MOVEA.L   (SP)+,A3
        BRA.W     HILITECONTROL_CONT_2
SetMinCtl:
        MOVEQ     #20,D0
        BRA.S     SETCTLVALUE_CONT
SetMaxCtl:
        MOVEQ     #22,D0
        BRA.S     SETCTLVALUE_CONT
TestControl:
        MOVE.L    A3,-(SP)
        MOVEA.L   $C(SP),A3
        MOVEA.L   (A3),A0
        CLR.W     $10(SP)
        MOVE.B    $10(A0),D1
        BEQ.S     TESTCONTROL_FOUND
        CMPI.B    #$FF,$11(A0)
        BEQ.S     TESTCONTROL_FOUND
        MOVE.L    8(SP),D1
        MOVEQ     #1,D0
        BSR.W     NEWCONTROL_FOUND
        MOVE.W    D0,$10(SP)
TESTCONTROL_FOUND:
        MOVEA.L   (SP)+,A3
        BRA.W     MOVECONTROL_CONT
DragControl:
        CLR.W     ($0A44).W
DRAGCONTROL_CONT:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEM.L   $E(A6),D3-D4/A3
        BSR.W     DRAGCONTROL_CONT_2
        MOVE.W    ($0A44).W,D1
        MOVEQ     #7,D0
        BSR.W     NEWCONTROL_FOUND
        TST.W     D0
        BNE.S     DRAGCONTROL_EXIT
        JSR       PAINTBEHIND_EMPTY(PC)
        TST.W     ($0A44).W
        SNE.B     (SP)
        MOVE.L    (SP),D1
        MOVEQ     #2,D0
        BSR.W     NEWCONTROL_FOUND
        CLR.B     (SP)
        MOVEA.L   (SP)+,A4
        MOVEM.L   D3-D4/A4-A5,-(SP)
        MOVE.L    $A(A6),-(SP)
        MOVE.W    8(A6),-(SP)
        MOVE.L    ($0A46).W,-(SP)
        TST.W     ($0A44).W
        BNE.S     DRAGCONTROL_OK
        CLR.L     (SP)
DRAGCONTROL_OK:
        _DragTheRgn
        MOVE.L    A4,-(SP)
        _DisposRgn
        MOVE.L    (SP)+,D3
        BEQ.S     DRAGCONTROL_DONE
        CMPI.W    #$8000,D3
        BNE.S     DRAGCONTROL_NO
DRAGCONTROL_EXIT:
        MOVEQ     #0,D3
        BRA.S     DRAGCONTROL_DONE
DRAGCONTROL_NO:
        TST.W     ($0A44).W
        BNE.S     DRAGCONTROL_DONE
        MOVEA.L   (A3),A0
        MOVE.L    8(A0),D0
        ADD.W     D3,D0
        SWAP      D0
        SWAP      D3
        ADD.W     D3,D0
        SWAP      D0
        MOVE.L    A3,-(SP)
        MOVE.L    D0,-(SP)
        _MoveControl
DRAGCONTROL_DONE:
        _SetPort
        MOVE.L    D3,D1
        MOVEM.L   (SP)+,D3-D4/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0012,SP
        JMP       (A0)
DRAGCONTROL_CONT_2:
        MOVE.L    (SP)+,D2
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    D2,-(SP)
        MOVEA.L   (A3),A0
        MOVE.L    4(A0),-(SP)
        _SetPort
        RTS
TrackControl:
        LINK.W    A6,#-$1C
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   $10(A6),A3
        MOVE.L    $C(A6),-8(A6)
        BSR.S     DRAGCONTROL_CONT_2
        MOVEQ     #0,D3
TRACKCONTROL_LOOP:
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    -8(A6),-(SP)
        _TestControl
        TST.W     D3
        BNE.S     TRACKCONTROL_NO
        MOVE.W    (SP),D3
        TST.B     D3
        BPL.S     TRACKCONTROL_NO_2
        BRA.S     TRACKCONTROL_OK
TRACKCONTROL_NO:
        CMP.W     (SP),D3
        BEQ.S     TRACKCONTROL_NO_2
        CLR.W     (SP)
TRACKCONTROL_NO_2:
        MOVE.W    (SP),$14(A6)
        _HiliteControl
        MOVE.L    8(A6),D0
        BEQ.S     TRACKCONTROL_EMPTY
        BTST.B    #0,D0
        BEQ.S     TRACKCONTROL_NO_3
        MOVEA.L   (A3),A0
        MOVE.L    $20(A0),D0
        BEQ.S     TRACKCONTROL_EMPTY
        BTST.B    #0,D0
        BEQ.S     TRACKCONTROL_NO_3
        MOVEQ     #8,D0
        MOVE.W    $14(A6),D1
        BSR.W     NEWCONTROL_FOUND
        BRA.S     TRACKCONTROL_EMPTY
TRACKCONTROL_NO_3:
        MOVE.L    A3,-(SP)
        MOVE.W    $14(A6),-(SP)
        MOVEA.L   D0,A0
        JSR       (A0)
TRACKCONTROL_EMPTY:
        PEA       -8(A6)
        _GetMouse
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     TRACKCONTROL_LOOP
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        _HiliteControl
TRACKCONTROL_EXIT:
        _SetPort
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
TRACKCONTROL_OK:
        MOVE.W    (SP)+,$14(A6)
        ADDQ.W    #4,SP
        LEA       -$1C(A6),A0
        MOVE.L    $C(A6),(A0)
        MOVE.L    A0,D1
        MOVEQ     #6,D0
        BSR.W     NEWCONTROL_FOUND
        ST.B      ($0A44).W
        MOVE.L    8(A6),D0
        BTST.B    #0,D0
        BEQ.S     TRACKCONTROL_OK_2
        MOVEA.L   (A3),A0
        MOVE.L    $20(A0),D0
        BTST.B    #0,D0
        BEQ.S     TRACKCONTROL_OK_2
        MOVEQ     #0,D0
TRACKCONTROL_OK_2:
        MOVE.L    D0,($0A46).W
        MOVE.L    A3,-(SP)
        MOVE.L    $C(A6),-(SP)
        LEA       -$1C(A6),A0
        MOVE.L    A0,-(SP)
        PEA       8(A0)
        MOVE.W    $10(A0),-(SP)
        BSR.W     DRAGCONTROL_CONT
        TST.L     D1
        BEQ.S     TRACKCONTROL_NO_4
        MOVEQ     #5,D0
        BSR.W     NEWCONTROL_FOUND
        BRA.S     TRACKCONTROL_EXIT
TRACKCONTROL_NO_4:
        CLR.W     $14(A6)
        BRA.S     TRACKCONTROL_EXIT
DrawControls:
        LINK.W    A6,#-$18
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A3,-(SP)
        _SetPort
        PEA       -$18(A6)
        MOVE.L    (SP),-(SP)
        _GetPenState
        _PenNormal
        MOVE.L    $8C(A3),D0
        BEQ.S     UPDTCONTROL_EXIT
UPDTCONTROL_BODY:
        MOVEA.L   D0,A3
        MOVEA.L   (A3),A0
        TST.B     $10(A0)
        BEQ.S     UPDTCONTROL_LOOP
        MOVEQ     #0,D1
        BSR.W     NEWCONTROL_CONT_6
UPDTCONTROL_LOOP:
        MOVEA.L   (A3),A0
        MOVE.L    (A0),D0
        BNE.S     UPDTCONTROL_BODY
UPDTCONTROL_EXIT:
        _SetPenState
        _SetPort
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
DRAWCONTROLS_CONT_2:
        MOVEM.L   D1/A2-A3,-(SP)
        MOVEQ     #-1,D0
        TST.L     (A1)
        BEQ.S     DRAWCONTROLS_FOUND
        MOVEA.L   (A1),A2
        MOVEA.L   A1,A3
        BRA.S     DRAWCONTROLS_CONT_3
DRAWCONTROLS_NEXT:
        MOVEA.L   (A2),A3
        MOVEA.L   (A3),A2
        MOVE.L    A2,D1
        BEQ.S     DRAWCONTROLS_FOUND
DRAWCONTROLS_CONT_3:
        CMPA.L    A0,A2
        BNE.S     DRAWCONTROLS_NEXT
        MOVEA.L   (A2),A2
        MOVE.L    (A2),(A3)
        MOVEQ     #0,D0
DRAWCONTROLS_FOUND:
        MOVEM.L   (SP)+,D1/A2-A3
        RTS
FindControl:
        LINK.W    A6,#-4
        MOVEM.L   D2-D3/A3,-(SP)
        LEA       8(A6),A0
        MOVEA.L   (A0)+,A1
        CLR.L     (A1)
        MOVEA.L   (A0)+,A3
        MOVE.L    (A0)+,D3
        CLR.W     (A0)
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A3,-(SP)
        _SetPort
        TST.B     $6E(A3)
        BEQ.W     TRACKCONTROL_EXIT
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        PEA       $10(A3)
        _PtInRect
        TST.B     (SP)+
        BEQ.W     TRACKCONTROL_EXIT
        MOVE.L    $8C(A3),D0
        BEQ.W     TRACKCONTROL_EXIT
        MOVEA.L   D0,A3
FINDCONTROL_NEXT:
        MOVEA.L   (A3),A0
        CMPI.B    #$FF,$11(A0)
        BEQ.S     FINDCONTROL_SKIP
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _TestControl
        MOVE.W    (SP)+,D0
        BNE.S     FINDCONTROL_FOUND
FINDCONTROL_SKIP:
        MOVEA.L   (A3),A0
        MOVEA.L   (A0),A3
        MOVE.L    A3,D0
        BNE.S     FINDCONTROL_NEXT
        BRA.W     TRACKCONTROL_EXIT
FINDCONTROL_FOUND:
        MOVEA.L   8(A6),A0
        MOVE.L    A3,(A0)
        MOVE.W    D0,$14(A6)
        BRA.S     FINDCONTROL_SKIP
