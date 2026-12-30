; WMGR.s
; Window Manager
; $00B868-$00C764

NewString:
        BSR.S     GET_STR_PTR_LEN
        _PtrToHand
        MOVE.L    A0,8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
GET_STR_PTR_LEN:
        MOVEA.L   8(SP),A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.W    #1,D0
        RTS
SetString:
        MOVEA.L   8(SP),A1
        BSR.S     GET_STR_PTR_LEN
        _PtrToXHand
        BRA.W     STRIP_2PARAMS_RTS
FIND_PREV_WINDOW:
        MOVE.L    D0,-(SP)
        MOVEA.L   ($09D6).W,A1
        SUBA.L    A0,A0
FPWIN_LOOP:
        CMPA.L    (SP),A1
        BEQ.S     FPWIN_FOUND
        MOVEA.L   A1,A0
        MOVEA.L   $90(A0),A1
        MOVE.L    A1,D0
        BNE.S     FPWIN_LOOP
FPWIN_FOUND:
        MOVE.L    (SP)+,D0
        RTS
INSERT_WINDOW:
        MOVE.L    8(SP),D1
        MOVEA.L   D1,A1
        CLR.L     $90(A1)
        TST.L     ($09D6).W
        BNE.S     INSWIN_HAS_LIST
        MOVE.L    D1,($09D6).W
        BRA.S     STRIP_2PARAMS_RTS
INSWIN_HAS_LIST:
        MOVE.L    4(SP),D0
        BEQ.S     INSWIN_AT_END
        MOVEA.L   D0,A0
        MOVE.L    $90(A0),$90(A1)
        MOVE.L    A1,$90(A0)
        BRA.S     STRIP_2PARAMS_RTS
INSWIN_AT_END:
        MOVEQ     #0,D0
        BSR.S     FIND_PREV_WINDOW
        MOVE.L    D1,$90(A0)
STRIP_2PARAMS_RTS:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
DeleteWindow:
        MOVE.L    4(SP),D0
        BSR.S     FIND_PREV_WINDOW
        MOVE.L    A0,D1
        BNE.S     DELWIN_UNLINK
        LEA       ($0946).W,A0
DELWIN_UNLINK:
        MOVEA.L   D0,A1
        MOVE.L    $90(A1),$90(A0)
        BRA.S     CALCVIS_EXIT_2
CalcVis:
        MOVEM.L   D4/A2-A3,-(SP)
        MOVE.L    $10(SP),D0
        BEQ.S     CALCVIS_EXIT
        MOVEA.L   D0,A2
        MOVE.L    $18(A2),D4
        TST.B     $6E(A2)
        BNE.S     CALCVIS_VISIBLE
        MOVE.L    D4,-(SP)
        _SetEmptyRgn
CALCVIS_EXIT:
        MOVEM.L   (SP)+,D4/A2-A3
CALCVIS_EXIT_2:
        MOVE.L    (SP)+,(SP)
CALCVIS_DONE:
        RTS
CALCVIS_VISIBLE:
        MOVE.L    ($09EE).W,-(SP)
        MOVE.L    $76(A2),-(SP)
        MOVE.L    D4,-(SP)
        _SectRgn
        BSR.S     CALCVIS_CONT
        MOVE.L    D4,-(SP)
        MOVE.L    8(A2),-(SP)
        _OfsetRgn
        BRA.S     CALCVIS_EXIT
CALCVIS_CONT:
        MOVEA.L   ($09D6).W,A3
CALCVIS_LOOP:
        CMPA.L    A2,A3
        BEQ.S     CALCVIS_DONE
        TST.B     $6E(A3)
        BEQ.S     CALCVIS_SKIP
        MOVE.L    D4,-(SP)
        MOVE.L    $72(A3),-(SP)
        MOVE.L    D4,-(SP)
        _DiffRgn
CALCVIS_SKIP:
        MOVEA.L   $90(A3),A3
        BRA.S     CALCVIS_LOOP
CalcVBehind:
        MOVE.L    A2,-(SP)
        MOVE.L    $C(SP),D0
        BEQ.S     CALCVBEHIND_EMPTY
        MOVEA.L   D0,A2
CALCVBEHIND_NEXT:
        MOVE.L    A2,-(SP)
        BSR.S     CalcVis
CALCVBEHIND_SKIP:
        MOVEA.L   $90(A2),A2
        MOVE.L    A2,D0
        BEQ.S     CALCVBEHIND_EMPTY
        TST.B     $6E(A2)
        BEQ.S     CALCVBEHIND_SKIP
        SUBQ.W    #2,SP
        MOVEA.L   $76(A2),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVEA.L   $E(SP),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        PEA       ($09CE).W
        _SectRect
        TST.B     (SP)+
        BEQ.S     CALCVBEHIND_SKIP
        BRA.S     CALCVBEHIND_NEXT
CALCVBEHIND_EMPTY:
        MOVEA.L   (SP)+,A2
        BRA.W     STRIP_2PARAMS_RTS
ClipAbove:
        MOVEM.L   D4/A2-A3,-(SP)
        MOVEA.L   ($09DE).W,A0
        MOVE.L    $1C(A0),D4
        MOVEA.L   $10(SP),A2
        MOVE.L    D4,-(SP)
        MOVE.L    ($09EE).W,-(SP)
        MOVE.L    D4,-(SP)
        _SectRgn
        BSR.S     CALCVIS_CONT
        MOVEM.L   (SP)+,D4/A2-A3
        MOVE.L    (SP)+,(SP)
        RTS
PaintOne:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        MOVEA.L   $18(SP),A2
        BSR.S     PAINTONE_CONT
        MOVE.L    A2,D0
        BNE.S     PAINTONE_NO
        MOVE.L    $14(SP),-(SP)
        _SetClip
        BSR.W     PAINTONE_CONT_2
PAINTONE_EXIT:
        MOVEM.L   (SP)+,D3-D4/A2-A3
        BRA.W     STRIP_2PARAMS_RTS
PAINTONE_NO:
        TST.B     $6E(A2)
        BEQ.S     PAINTONE_EXIT
        MOVE.L    $14(SP),-(SP)
        MOVE.L    $72(A2),-(SP)
        MOVE.L    D3,-(SP)
        _SectRgn
        BSR.S     PAINTONE_SKIP
        MOVE.L    A2,-(SP)
        BSR.S     ClipAbove
        BSR.S     PAINTONE_SKIP
        MOVEA.L   A2,A3
        BSR.W     MOVEWINDOW_CONT_2
        BSR.W     PAINTBEHIND_EMPTY
        MOVEA.L   (SP)+,A3
        MOVE.L    $76(A2),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    A3,-(SP)
        _SectRgn
        TST.B     ($09DC).W
        BEQ.S     PAINTONE_NO_2
        MOVE.L    A3,-(SP)
        _EraseRgn
PAINTONE_NO_2:
        TST.B     ($09DA).W
        BEQ.S     PAINTONE_NO_3
        MOVE.L    $7A(A2),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    $7A(A2),-(SP)
        _UnionRgn
PAINTONE_NO_3:
        MOVE.L    A3,-(SP)
        _DisposRgn
        BRA.S     PAINTONE_EXIT
PAINTONE_CONT:
        BSR.W     GetSetWPort
        MOVEA.L   ($09DE).W,A3
        MOVE.L    $1C(A3),D3
        RTS
PAINTONE_SKIP:
        SUBQ.W    #2,SP
        MOVE.L    D3,-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.S     PAINTONE_SKIP_ERR
        RTS
PAINTONE_SKIP_ERR:
        ADDQ.W    #4,SP
        BRA.S     PAINTONE_EXIT
PAINTONE_CONT_2:
        CLR.L     -(SP)
        _ClipAbove
        MOVE.L    ($0A6C).W,D0
        BEQ.S     PAINTONE_NO_4
        MOVEA.L   D0,A0
        MOVEQ     #0,D0
        JMP       (A0)
PAINTONE_NO_4:
        PEA       $10(A3)
        PEA       ($0A3C).W
        _FillRect
        RTS
PaintBehind:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        BSR.S     PAINTONE_CONT
        MOVE.L    $14(SP),-(SP)
        MOVE.L    D3,-(SP)
        _CopyRgn
        BSR.S     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D4
        MOVEA.L   $18(SP),A2
        MOVE.L    A2,-(SP)
        _ClipAbove
        MOVE.L    D3,-(SP)
        MOVE.L    D4,-(SP)
        _CopyRgn
        BSR.S     PAINTONE_CONT_2
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D4,-(SP)
        _DiffRgn
        PEA       $10(A3)
        _ClipRect
        MOVE.L    D4,-(SP)
        _EraseRgn
        MOVE.L    D4,-(SP)
        _DisposRgn
        CLR.W     ($09DC).W
PAINTBEHIND_LOOP:
        MOVE.L    A2,D0
        BEQ.S     PAINTBEHIND_OK
        TST.B     $6E(A2)
        BEQ.S     PAINTBEHIND_SKIP
        MOVE.L    A2,-(SP)
        MOVE.L    $18(SP),-(SP)
        _PaintOne
PAINTBEHIND_SKIP:
        MOVEA.L   $90(A2),A2
        BRA.S     PAINTBEHIND_LOOP
PAINTBEHIND_OK:
        ST.B      ($09DC).W
        MOVEM.L   (SP)+,D3-D4/A2-A3
        BRA.W     STRIP_2PARAMS_RTS
PAINTBEHIND_EMPTY:
        SUBQ.W    #4,SP
        _NewRgn
        MOVEA.L   4(SP),A0
        MOVE.L    (SP)+,(SP)
        JMP       (A0)
SaveOld:
        MOVEM.L   D3-D4/A2,-(SP)
        BSR.S     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D3
        BSR.S     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D4
        MOVEA.L   $10(SP),A2
        MOVE.L    $72(A2),-(SP)
        MOVE.L    D3,-(SP)
        _CopyRgn
        MOVE.L    $76(A2),-(SP)
        MOVE.L    D4,-(SP)
        _CopyRgn
        MOVEM.L   D3-D4,($09E6).W
        MOVEM.L   (SP)+,D3-D4/A2
        MOVE.L    (SP)+,(SP)
        RTS
DrawNew:
        MOVEM.L   D3-D4/A2,-(SP)
        MOVEA.L   $12(SP),A2
        MOVEM.L   ($09E6).W,D3-D4
        TST.B     $6E(A2)
        BEQ.S     DRAWNEW_SKIP
        MOVE.L    $72(A2),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _XOrRgn
        MOVE.L    $76(A2),-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    D4,-(SP)
        _XOrRgn
DRAWNEW_SKIP:
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
        MOVE.B    $10(SP),($09DA).W
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne
        ST.B      ($09DA).W
        MOVE.L    $90(A2),-(SP)
        MOVE.L    D3,-(SP)
        _PaintBehind
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        _CalcVBehind
        MOVE.L    D3,-(SP)
        _DisposRgn
        MOVE.L    D4,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,D3-D4/A2
DRAWNEW_EXIT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
ShowHide:
        MOVEM.L   D3-D4/A1/A3,-(SP)
        MOVEA.L   $16(SP),A3
        MOVE.B    $14(SP),D3
        CMP.B     $6E(A3),D3
        BEQ.S     SHOWHIDE_SKIP
        BSR.S     GetSetWPort
        MOVE.L    A3,-(SP)
        _SaveOld
        MOVE.B    D3,$6E(A3)
        BSR.W     MOVEWINDOW_EMPTY
        MOVE.L    A3,-(SP)
        ST.B      -(SP)
        _DrawNew
        BSR.S     RestorePort
SHOWHIDE_SKIP:
        MOVEM.L   (SP)+,D3-D4/A1/A3
        BRA.S     DRAWNEW_EXIT
GetSetWPort:
        MOVEA.L   (A5),A0
        MOVE.L    (A0),D4
        MOVE.L    ($09DE).W,(A0)
        RTS
RestorePort:
        MOVE.L    D4,-(SP)
        _SetPort
        RTS
GetWMgrPort:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.L    ($09DE).W,(A0)
        JMP       (A1)
CheckUpdate:
CheckUpDate:
        LINK.W    A6,#-8
        MOVE.L    A3,-(SP)
        CLR.W     $C(A6)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    ($09D6).W,D0
        BEQ.S     CHECKUPDATE_EXIT
CHECKUPDATE_CONT:
        MOVEA.L   D0,A3
        TST.B     $6E(A3)
        BEQ.S     CHECKUPDATE_SKIP
        SUBQ.W    #2,SP
        MOVE.L    $7A(A3),-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.S     CHECKUPDATE_SKIP
        TST.L     $94(A3)
        BEQ.S     CHECKUPDATE_NO
        MOVE.L    A3,-(SP)
        _SetPort
        SUBQ.W    #4,SP
        _NewRgn
        MOVE.L    (SP),-4(A6)
        _GetClip
        MOVE.L    $1C(A3),-(SP)
        PEA       $10(A3)
        _RectRgn
        MOVE.L    A3,-(SP)
        _BeginUpDate
        MOVEA.L   $94(A3),A0
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        PEA       2(A0)
        _DrawPicture
        MOVE.L    A3,-(SP)
        _EndUpDate
        MOVE.L    -4(A6),-(SP)
        MOVE.L    (SP),-(SP)
        _SetClip
        _DisposRgn
CHECKUPDATE_SKIP:
        MOVE.L    $90(A3),D0
        BNE.S     CHECKUPDATE_CONT
CHECKUPDATE_EXIT:
        _SetPort
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
CHECKUPDATE_NO:
        MOVEA.L   8(A6),A0
        MOVE.W    #6,(A0)+
        MOVE.L    A3,(A0)
        ADDQ.B    #1,$C(A6)
        BRA.S     CHECKUPDATE_EXIT
CHECKUPDATE_CONT_2:
        MOVEQ     #108,D0
CHECKUPDATE_EMPTY:
        _NewPtr
CHECKUPDATE_CONT_3:
        MOVEA.L   A0,A3
        MOVE.L    A0,-(SP)
        _OpenPort
        RTS
InitWindows:
        MOVEM.L   D3-D5/A3-A4,-(SP)
        MOVE.L    MinusOne,($09DA).W
        SUBQ.W    #4,SP
        MOVE.W    #$0010,-(SP)
        _GetPattern
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0)+,($0A3C).W
        MOVE.L    (A0),($0A40).W
        BSR.S     CHECKUPDATE_CONT_2
        MOVE.L    A3,($09DE).W
        PEA       $10(A3)
        MOVE.L    (SP),-(SP)
        LEA       Scratch8,A4
        MOVEQ     #12,D5
        MOVEA.L   (SP),A0
        MOVE.L    (A0)+,(A4)+
        MOVE.L    (A0),(A4)
        MOVE.W    (A0),D3
        MOVE.W    D5,(A4)
        PEA       Scratch8
        _PaintRect
        MOVE.W    D3,(A4)
        SUB.W     D5,D3
        SUBQ.W    #4,A4
        MOVE.W    D3,(A4)
        MOVE.L    A4,-(SP)
        _PaintRect
        MOVE.L    #$100010,D3
        MOVE.L    D3,-(SP)
        PEA       ($0A3C).W
        _FillRoundRect
        JSR       DELETEMENU_CONT_4(PC)
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D5
        MOVE.L    D5,($09EE).W
        _HidePen
        _OpenRgn
        MOVE.L    D3,-(SP)
        _FrameRoundRect
        MOVE.L    D5,-(SP)
        _CloseRgn
        _ShowPen
        MOVE.L    D5,-(SP)
        MOVE.L    $1C(A3),-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn
        MOVE.L    D5,-(SP)
        _SetClip
        _ShowCursor
        CLR.L     ($09D6).W
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,($09F2).W
        CLR.L     ($0A84).W
        LEA       ($0A64).W,A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVEM.L   (SP)+,D3-D5/A3-A4
        RTS
INITWINDOWS_EMPTY:
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        BSR.W     CHECKUPDATE_CONT_3
        BRA.S     NEWWINDOW_CONT
NewWindow:
        LINK.W    A6,#0
        MOVEM.L   D3-D5/A2-A4,-(SP)
        BSR.W     GetSetWPort
        MOVE.L    $1E(A6),D0
        BNE.S     INITWINDOWS_EMPTY
        MOVEQ     #0,D0
        MOVE.W    #$009C,D0
        BSR.W     CHECKUPDATE_EMPTY
NEWWINDOW_CONT:
        MOVE.L    A3,$22(A6)
        MOVE.W    #1,$44(A3)
        MOVEA.L   $1A(A6),A2
        MOVE.L    (A2),-(SP)
        _MovePortTo
        SUBQ.W    #4,SP
        MOVE.L    4(A2),-(SP)
        MOVE.L    (A2),-(SP)
        BSR.W     DeltaPoint
        _PortSize
        MOVE.L    ($09DE).W,-(SP)
        _SetPort
        LEA       $6C(A3),A2
        MOVE.W    #8,(A2)+
        TST.B     $14(A6)
        SNE.B     (A2)+
        CLR.B     (A2)+
        TST.B     $C(A6)
        SNE.B     (A2)+
        CLR.B     (A2)+
        MOVEQ     #2,D3
NEWWINDOW_LOOP:
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,(A2)+
        DBF       D3,NEWWINDOW_LOOP
        MOVE.W    $12(A6),D3
        LSR.W     #4,D3
NEWWINDOW_LOOP_CONT:
        SUBQ.W    #4,SP
        MOVE.L    #$57444546,-(SP)
        MOVE.W    D3,-(SP)
        _GetResource
        MOVEQ     #0,D3
        MOVE.L    (SP)+,(A2)
        BEQ.S     NEWWINDOW_LOOP_CONT
        MOVEQ     #15,D3
        AND.W     $12(A6),D3
        MOVE.B    D3,(A2)
        ADDQ.W    #4,A2
        CLR.L     (A2)+
        MOVE.L    $16(A6),D3
        CLR.L     -(SP)
        MOVE.L    D3,-(SP)
        _NewString
        MOVE.L    (SP)+,(A2)+
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        _StringWidth
        MOVE.W    (SP)+,(A2)+
        CLR.L     (A2)+
        CLR.L     (A2)+
        CLR.L     (A2)+
        MOVE.L    8(A6),(A2)+
        MOVEQ     #3,D0
        BSR.W     MOVEWINDOW_OK
        BSR.W     MOVEWINDOW_EMPTY
        MOVE.L    $E(A6),D5
        BTST.B    #0,D5
        BNE.S     NEWWINDOW_OK
        TST.L     ($09D6).W
        BEQ.S     NEWWINDOW_OK
        MOVE.L    A3,-(SP)
        MOVE.L    D5,-(SP)
        BSR.W     INSERT_WINDOW
NEWWINDOW_EXIT:
        MOVE.L    A3,-(SP)
        MOVE.L    $72(A3),-(SP)
        _PaintOne
        MOVE.L    A3,-(SP)
        MOVE.L    $72(A3),-(SP)
        _CalcVBehind
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$001A,SP
        JMP       (A0)
NEWWINDOW_OK:
        TST.B     $6E(A3)
        BEQ.S     NEWWINDOW_NO
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     NEWWINDOW_SKIP
        BSR.S     CLOSEWINDOW_CONT
NEWWINDOW_SKIP:
        ST.B      $6F(A3)
        MOVE.L    A3,($0A64).W
NEWWINDOW_NO:
        MOVE.L    ($09D6).W,$90(A3)
        MOVE.L    A3,($09D6).W
        BRA.S     NEWWINDOW_EXIT
CloseWindow:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $10(SP),A3
        BSR.W     GetSetWPort
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    A3,-(SP)
        _KillControls
        MOVEQ     #4,D0
        BSR.W     MOVEWINDOW_OK
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        _ShowHide
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow
        MOVEA.L   $86(A3),A0
        _DisposHandle
        MOVE.L    $72(A3),-(SP)
        _DisposRgn
        MOVE.L    $76(A3),-(SP)
        _DisposRgn
        MOVE.L    $7A(A3),-(SP)
        _DisposRgn
        MOVE.L    A3,-(SP)
        _ClosePort
        MOVE.L    $94(A3),D0
        BEQ.S     CLOSEWINDOW_SKIP
        MOVE.L    D0,-(SP)
        _KillPicture
CLOSEWINDOW_SKIP:
        CMPA.L    (SP)+,A3
        BNE.S     CLOSEWINDOW_SKIP_NO
        MOVE.W    $6C(A3),($0A22).W
        SUBQ.W    #4,SP
        _FrontWindow
        BSR.W     SELECTWINDOW_CONT_NO
CLOSEWINDOW_SKIP_NO:
        BSR.W     RestorePort
CLOSEWINDOW_SKIP_NO_NORESTORE:
        MOVEM.L   (SP)+,D3-D4/A3
        MOVE.L    (SP)+,(SP)
        RTS
CLOSEWINDOW_CONT:
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        CLR.W     -(SP)
        _HiliteWindow
        MOVE.L    (SP)+,D0
        TST.L     ($0A68).W
        BGT.S     CLOSEWINDOW_CONT_SKIP
        MOVEA.L   D0,A0
        MOVE.W    $6C(A0),($0A22).W
        MOVE.L    D0,($0A68).W
CLOSEWINDOW_CONT_SKIP:
        RTS
DisposWindow:
        MOVE.L    4(SP),-(SP)
        BSR.W     CloseWindow
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        _DisposPtr
        JMP       (A1)
ShowWindow:
        MOVEA.L   ($09D6).W,A0
SHOWWINDOW_NO:
        TST.B     $6E(A0)
        BNE.S     SHOWWINDOW_FOUND
        CMPA.L    4(SP),A0
        BEQ.S     SHOWWINDOW_OK
        MOVEA.L   $90(A0),A0
        MOVE.L    A0,D0
        BNE.S     SHOWWINDOW_NO
SHOWWINDOW_FOUND:
        MOVEA.L   (SP)+,A1
        ST.B      -(SP)
        _ShowHide
        JMP       (A1)
SHOWWINDOW_OK:
        MOVE.L    A0,-(SP)
        _SelectWindow
        BRA.S     SHOWWINDOW_FOUND
HideWindow:
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    8(SP),-(SP)
        CLR.W     -(SP)
        _ShowHide
        MOVE.L    (SP)+,D0
        CMP.L     4(SP),D0
        BNE.S     HIDEWINDOW_DONE
        BSR.S     CLOSEWINDOW_CONT
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP),($0A64).W
        BEQ.S     HIDEWINDOW_EMPTY
        _SelectWindow
HIDEWINDOW_DONE:
        MOVE.L    (SP)+,(SP)
        RTS
HIDEWINDOW_EMPTY:
        ADDQ.W    #4,SP
        BRA.S     HIDEWINDOW_DONE
GetWRefCon:
        MOVE.W    #$0098,D1
GETWREFCON_TAIL:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    0(A1,D1.W),(SP)
        JMP       (A0)
SetWRefCon:
        MOVE.W    #$0098,D1
SETWREFCON_TAIL:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,0(A1,D1.W)
        JMP       (A0)
SetWindowPic:
        MOVE.W    #$0094,D1
        BRA.S     SETWREFCON_TAIL
GetWindowPic:
        MOVE.W    #$0094,D1
        BRA.S     GETWREFCON_TAIL
GetWTitle:
        MOVEM.L   (SP)+,D1/A0-A1
        MOVEA.L   $86(A1),A1
        MOVEA.L   (A1),A1
        MOVEQ     #0,D0
        MOVE.B    (A1),D0
GETWTITLE_LOOP:
        MOVE.B    (A1)+,(A0)+
        DBF       D0,GETWTITLE_LOOP
        MOVEA.L   D1,A0
        JMP       (A0)
SetWTitle:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.L    $18(SP),D5
        MOVEA.L   $1C(SP),A3
        BSR.W     GetSetWPort
        MOVEA.L   $72(A3),A0
        _HandToHand
        MOVE.L    A0,D3
        MOVE.L    $86(A3),-(SP)
        MOVE.L    D5,-(SP)
        _SetString
        SUBQ.W    #2,SP
        MOVE.L    D5,-(SP)
        _StringWidth
        MOVE.W    (SP)+,$8A(A3)
        BSR.W     MOVEWINDOW_EMPTY
        MOVE.L    $72(A3),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
        MOVE.L    D3,-(SP)
        MOVE.L    $76(A3),-(SP)
        MOVE.L    D3,-(SP)
        _DiffRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintBehind
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _CalcVBehind
        MOVE.L    D3,-(SP)
        _DisposRgn
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A2-A3
SETWTITLE_EXIT_TRAMP:
        BRA.W     STRIP_2PARAMS_RTS
DeltaPoint:
        MOVE.W    8(SP),D0
        SUB.W     4(SP),D0
        MOVE.W    D0,$C(SP)
        MOVE.W    $A(SP),D0
        SUB.W     6(SP),D0
        MOVE.W    D0,$E(SP)
        BRA.S     SETWTITLE_EXIT_TRAMP
MoveWindow:
        MOVEM.L   D3-D6/A3-A4,-(SP)
        BSR.W     GetSetWPort
        MOVEA.L   $22(SP),A3
        BSR.W     HILITEWINDOW_CONT_3
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D5
        MOVEA.L   $72(A3),A4
        MOVE.L    A4,-(SP)
        MOVEA.L   ($09DE).W,A0
        MOVE.L    $1C(A0),-(SP)
        MOVE.L    D5,-(SP)
        _SectRgn
        MOVEA.L   A4,A0
        _HandToHand
        MOVE.L    A0,D6
        MOVE.L    A4,-(SP)
        SUBQ.W    #4,SP
        MOVE.L    $26(SP),-(SP)
        SUBQ.W    #4,SP
        MOVE.L    $10(A3),-(SP)
        MOVE.L    8(A3),-(SP)
        BSR.S     DeltaPoint
        BSR.S     DeltaPoint
        MOVE.L    (SP),D3
        _OfsetRgn
        MOVE.L    $76(A3),-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
        MOVE.L    $7A(A3),-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
        MOVE.L    D5,-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
        PEA       8(A3)
        MOVE.L    D3,-(SP)
        BSR.W     BRINGTOFRONT_CONT_2
        _OffsetRect
        TST.B     $1C(SP)
        BEQ.S     MOVEWINDOW_SKIP
        MOVE.L    ($09EE).W,-(SP)
        _SetClip
MOVEWINDOW_SKIP:
        MOVEA.L   ($09DE).W,A0
        PEA       2(A0)
        MOVE.L    (SP),-(SP)
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVEA.L   (A4),A0
        PEA       2(A0)
        CLR.W     -(SP)
        MOVE.L    D5,-(SP)
        _CopyBits
        MOVE.L    A4,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn
        MOVE.L    $90(A3),-(SP)
        MOVE.L    D6,-(SP)
        _PaintBehind
        TST.B     $1C(SP)
        BEQ.S     MOVEWINDOW_SKIP_2
        MOVE.L    A3,-(SP)
        ST.B      ($0A44).W
        BSR.W     SELECTWINDOW_CONT
MOVEWINDOW_SKIP_2:
        MOVE.L    A3,-(SP)
        MOVE.L    D5,-(SP)
        _PaintOne
        MOVE.L    D6,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    D6,-(SP)
        _UnionRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        _CalcVBehind
        MOVE.L    D5,-(SP)
        _DisposRgn
        MOVE.L    D6,-(SP)
        _DisposRgn
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D6/A3-A4
        BRA.W     SIZEWINDOW_EXIT
MOVEWINDOW_OK:
        CLR.L     -(SP)
        MOVEQ     #0,D1
        MOVE.B    $7E(A3),D1
        MOVE.W    D1,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.L    D3,-(SP)
        MOVEA.L   $7E(A3),A0
        MOVE.L    (A0),D0
        BNE.S     MOVEWINDOW_CONT
        MOVE.L    A0,-(SP)
        CLR.B     (SP)
        _LoadResource
        MOVE.L    (A0),D0
MOVEWINDOW_CONT:
        BSET.B    #7,(A0)
        MOVEA.L   D0,A0
        JSR       (A0)
        MOVE.L    (SP)+,D0
        MOVEA.L   $7E(A3),A0
        BCLR.B    #7,(A0)
        RTS
MOVEWINDOW_CONT_2:
        MOVE.L    D3,-(SP)
        MOVEQ     #0,D3
        MOVEQ     #0,D0
        BSR.S     MOVEWINDOW_OK
        MOVE.L    (SP)+,D3
        RTS
MOVEWINDOW_EMPTY:
        MOVEQ     #2,D0
        TST.B     $6E(A3)
        BNE.S     MOVEWINDOW_OK
        MOVE.L    $72(A3),-(SP)
        _SetEmptyRgn
        MOVE.L    $76(A3),-(SP)
        _SetEmptyRgn
        MOVE.L    $18(A3),-(SP)
        _SetEmptyRgn
        RTS
HiliteWindow:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEA.L   $16(SP),A3
        MOVE.B    $14(SP),D3
        BSR.W     GetSetWPort
        MOVE.B    $6F(A3),D0
        EOR.W     D3,D0
        LSR.W     #1,D0
        BCC.S     HILITEWINDOW_SKIP
        MOVE.B    D3,$6F(A3)
        BSR.S     HILITEWINDOW_CONT
        BSR.S     MOVEWINDOW_CONT_2
HILITEWINDOW_SKIP:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        BRA.W     DRAWNEW_EXIT
HILITEWINDOW_CONT:
        MOVE.L    $72(A3),-(SP)
HILITEWINDOW_CONT_2:
        _SetClip
        MOVE.L    A3,-(SP)
        _ClipAbove
        RTS
HILITEWINDOW_CONT_3:
        MOVE.L    ($09EE).W,-(SP)
        BRA.S     HILITEWINDOW_CONT_2
SizeWindow:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVE.L    $16(SP),D3
        BEQ.S     SIZEWINDOW_DONE
        MOVEA.L   $1A(SP),A3
        MOVE.W    $16(SP),D4
        LEA       $10(A3),A4
        ADD.W     (A4)+,D4
        ADD.W     (A4)+,D3
        MOVE.W    D4,(A4)+
        MOVE.W    D3,(A4)+
        TST.B     $6E(A3)
        BEQ.S     SIZEWINDOW_DONE
        BSR.W     GetSetWPort
        MOVE.L    A3,-(SP)
        _SaveOld
        BSR.W     MOVEWINDOW_EMPTY
        BSR.S     HILITEWINDOW_CONT
        BSR.W     MOVEWINDOW_CONT_2
        MOVE.L    A3,-(SP)
        MOVE.W    $18(SP),-(SP)
        _DrawNew
        BSR.W     RestorePort
SIZEWINDOW_DONE:
        MOVEM.L   (SP)+,D3-D4/A3-A4
SIZEWINDOW_EXIT:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
TrackGoAway:
        LINK.W    A6,#-4
        MOVEM.L   D3-D5/A3,-(SP)
        BSR.W     GetSetWPort
        LEA       8(A6),A0
        MOVE.L    (A0)+,-4(A6)
        MOVEA.L   (A0)+,A3
        CLR.W     (A0)
        MOVEQ     #0,D5
        BSR.S     HILITEWINDOW_CONT
TRACKGOAWAY_OK:
        MOVEQ     #1,D0
        MOVE.L    -4(A6),D3
        BSR.W     MOVEWINDOW_OK
        CMPI.W    #4,D0
        BEQ.S     TRACKGOAWAY_OK_2
        MOVEQ     #0,D0
TRACKGOAWAY_OK_2:
        CMP.W     D0,D5
        BEQ.S     TRACKGOAWAY_SKIP
        MOVE.W    D0,D5
        BSR.S     TRACKGOAWAY_CONT
TRACKGOAWAY_SKIP:
        PEA       -4(A6)
        _GetMouse
        BSR.W     DRAGTHERGN_CONT_3
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     TRACKGOAWAY_OK
        TST.W     D5
        BEQ.S     TRACKGOAWAY_NO
        ADDQ.B    #1,$10(A6)
        BSR.S     TRACKGOAWAY_CONT
TRACKGOAWAY_NO:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A3
        UNLK      A6
        BRA.W     STRIP_2PARAMS_RTS
TRACKGOAWAY_CONT:
        MOVEQ     #0,D0
        MOVEQ     #4,D3
        BSR.W     MOVEWINDOW_OK
        RTS
SelectWindow:
        CLR.B     ($0A44).W
SELECTWINDOW_CONT:
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    8(SP),-(SP)
        BSR.S     BRINGTOFRONT_CONT
        MOVE.L    (SP)+,D0
        BEQ.S     SELECTWINDOW_CONT_NO
        CMP.L     4(SP),D0
        BEQ.S     SELECTWINDOW_OK
        BSR.W     CLOSEWINDOW_CONT
SELECTWINDOW_CONT_NO:
        MOVE.L    4(SP),D0
        BEQ.S     SELECTWINDOW_OK_CONT
        MOVE.L    D0,($0A64).W
SELECTWINDOW_OK:
        MOVE.L    D0,-(SP)
        ST.B      -(SP)
        _HiliteWindow
SELECTWINDOW_OK_CONT:
        MOVE.L    (SP)+,(SP)
        RTS
BringToFront:
        CLR.B     ($0A44).W
BRINGTOFRONT_CONT:
        MOVEM.L   D3-D6/A2-A4,-(SP)
        MOVEA.L   $20(SP),A3
        BSR.W     GetSetWPort
        LEA       ($09D6).W,A2
        CMPA.L    (A2),A3
        BEQ.W     BRINGTOFRONT_DONE_CONT
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP)+,D3
        MOVEA.L   (A2),A4
BRINGTOFRONT_NO:
        CMPA.L    A3,A4
        BEQ.S     BRINGTOFRONT_DONE
        TST.B     $6E(A4)
        BEQ.S     BRINGTOFRONT_NO_SKIP
        MOVE.L    8(A4),D6
        MOVE.L    $18(A4),D5
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        BSR.S     BRINGTOFRONT_CONT_2
        _OfsetRgn
        MOVE.L    D5,-(SP)
        MOVE.L    $72(A3),-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        _OfsetRgn
        MOVE.L    $72(A4),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
BRINGTOFRONT_NO_SKIP:
        MOVEA.L   $90(A4),A4
        MOVE.L    A4,D0
        BNE.S     BRINGTOFRONT_NO
BRINGTOFRONT_DONE:
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow
        MOVE.L    (A2),$90(A3)
        MOVE.L    A3,(A2)
        TST.B     ($0A44).W
        BNE.S     BRINGTOFRONT_DONE_SKIP
        MOVE.L    $72(A3),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _SectRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne
BRINGTOFRONT_DONE_SKIP:
        MOVE.L    A3,-(SP)
        _CalcVis
        MOVE.L    D3,-(SP)
        _DisposRgn
BRINGTOFRONT_DONE_CONT:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D6/A2-A4
        MOVE.L    (SP)+,(SP)
        RTS
BRINGTOFRONT_CONT_2:
        NEG.W     4(SP)
        NEG.W     6(SP)
        RTS
SendBehind:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $14(SP),A3
        BSR.W     GetSetWPort
        SUBQ.W    #4,SP
        _FrontWindow
        CMPA.L    (SP)+,A3
        BNE.S     SENDBEHIND_NO_2
        MOVEA.L   A3,A0
SENDBEHIND_NO:
        MOVEA.L   $90(A0),A0
        MOVE.L    A0,D0
        BEQ.S     SENDBEHIND_NO_2
        TST.B     $6E(A0)
        BEQ.S     SENDBEHIND_NO
        MOVE.L    A0,-(SP)
        _SelectWindow
SENDBEHIND_NO_2:
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow
        MOVE.L    $72(A3),D3
        MOVE.L    $90(A3),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    $1C(SP),-(SP)
        BSR.W     INSERT_WINDOW
        MOVE.L    D3,-(SP)
        _CalcVBehind
        MOVE.L    D3,-(SP)
        _PaintBehind
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D4/A3
        BRA.W     STRIP_2PARAMS_RTS
BeginUpdate:
BeginUpDate:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $10(SP),A3
        MOVE.L    8(A3),D3
        MOVE.L    $18(A3),D4
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        BSR.S     BRINGTOFRONT_CONT_2
        _OfsetRgn
        MOVE.L    D4,-(SP)
        MOVE.L    ($09F2).W,-(SP)
        _CopyRgn
        MOVE.L    D4,-(SP)
        MOVE.L    $7A(A3),-(SP)
        MOVE.L    D4,-(SP)
        _SectRgn
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
        MOVE.L    $7A(A3),-(SP)
        _SetEmptyRgn
        BRA.W     CLOSEWINDOW_SKIP_NO_NORESTORE
EndUpdate:
EndUpDate:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        MOVE.L    ($09F2).W,-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    8(A3),-(SP)
        _OfsetRgn
        MOVE.L    $18(A3),-(SP)
        _CopyRgn
        _SetEmptyRgn
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)
        RTS
FrontWindow:
        MOVEA.L   ($09D6).W,A0
FRONTWINDOW_LOOP:
        MOVE.L    A0,D0
        BEQ.S     FRONTWINDOW_LOOP_EXIT
        CMPA.L    ($0A84).W,A0
        BEQ.S     FRONTWINDOW_LOOP_SKIP
        TST.B     $6E(A0)
        BNE.S     FRONTWINDOW_LOOP_EXIT
FRONTWINDOW_LOOP_SKIP:
        MOVEA.L   $90(A0),A0
        BRA.S     FRONTWINDOW_LOOP
FRONTWINDOW_LOOP_EXIT:
        MOVE.L    A0,4(SP)
        RTS
DragWindow:
        LINK.W    A6,#-$24
        MOVEM.L   D3-D6/A3-A4,-(SP)
        SUBQ.W    #2,SP
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     DRAGWINDOW_SKIP_CONT
        MOVEA.L   8(A6),A0
        MOVE.W    (A0)+,D0
        CMPI.W    #$0018,D0
        BCC.W     DRAGWINDOW_OK
        MOVEQ     #24,D0
DRAGWINDOW_OK:
        LEA       -$10(A6),A1
        MOVE.W    D0,(A1)+
        MOVE.W    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        MOVE.L    $C(A6),D3
        MOVEA.L   $10(A6),A3
        BSR.W     GetSetWPort
        MOVE.L    ($09EE).W,-(SP)
        _SetClip
        PEA       -$24(A6)
        _GetKeys
        MOVE.B    -$1E(A6),D6
        BPL.S     DRAGWINDOW_SKIP
        BSR.W     HILITEWINDOW_CONT_3
DRAGWINDOW_SKIP:
        BSR.W     PAINTBEHIND_EMPTY
        MOVEA.L   (SP),A4
        MOVE.L    $72(A3),-(SP)
        MOVE.L    A4,-(SP)
        _CopyRgn
        MOVE.L    A4,-(SP)
        MOVE.L    D3,-(SP)
        PEA       -$10(A6)
        MOVE.L    (SP),-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        _DragGrayRgn
        MOVE.L    (SP)+,D5
        BEQ.S     DRAGWINDOW_EMPTY
        CMPI.W    #$8000,D5
        BEQ.S     DRAGWINDOW_SKIP_SKIP
        MOVE.L    A3,-(SP)
        MOVE.L    $10(A3),D0
        SUB.W     $A(A3),D0
        ADD.W     D5,D0
        MOVE.W    D0,-(SP)
        SWAP      D0
        SWAP      D5
        SUB.W     8(A3),D0
        ADD.W     D5,D0
        MOVE.W    D0,-(SP)
        TST.B     D6
        SPL.B     -(SP)
        _MoveWindow
DRAGWINDOW_SKIP_SKIP:
        MOVE.L    A4,-(SP)
        _DisposRgn
        BSR.W     RestorePort
DRAGWINDOW_SKIP_CONT:
        MOVEM.L   (SP)+,D3-D6/A3-A4
        UNLK      A6
        BRA.W     GROWWINDOW_SKIP_CONT
DRAGWINDOW_EMPTY:
        TST.B     D6
        BMI.S     DRAGWINDOW_SKIP_SKIP
        MOVE.L    A3,-(SP)
        _SelectWindow
        BRA.S     DRAGWINDOW_SKIP_SKIP
DRAGPATTERN_SRC:
        DC.W      $AA55,$AA55
L_00C420:
        DC.W      $AA55,$AA55
DragGrayRgn:
        MOVE.L    DRAGPATTERN_SRC(PC),($0A34).W
        MOVE.L    L_00C420(PC),($0A38).W
DragTheRgn:
        LINK.W    A6,#-$14
        MOVEM.L   D3-D5/A3,-(SP)
        LEA       $16(A6),A0
        MOVE.L    (A0)+,D3
        MOVEA.L   (A0)+,A3
        CLR.L     (A0)
        PEA       -$14(A6)
        MOVE.L    (SP),-(SP)
        _GetPenState
        PEA       ($0A34).W
        _PenPat
        MOVE.W    #$000E,-(SP)
        _PenMode
        MOVE.L    A3,-(SP)
        BSR.W     PAINTBEHIND_EMPTY
        MOVE.L    (SP),D4
        _CopyRgn
        MOVE.L    D4,-(SP)
        MOVE.L    OneOne,-(SP)
        _InsetRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        _DiffRgn
        MOVE.L    D4,-(SP)
        _DisposRgn
        MOVE.L    A3,-(SP)
        _PaintRgn
        MOVEQ     #-1,D5
DRAGTHERGN_OK:
        SUBQ.W    #6,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP),D4
        MOVE.L    $12(A6),-(SP)
        _PtInRect
        TST.B     (SP)+
        BEQ.W     DRAGTHERGN_CONT_4
DRAGTHERGN_CONT:
        MOVE.L    D4,D1
        SWAP      D1
        CMP.L     D4,D3
        BEQ.S     DRAGTHERGN_SKIP_2
        MOVE.L    D4,-(SP)
        SUB.W     D3,D4
        SWAP      D3
        SUB.W     D3,D1
        MOVE.W    $C(A6),D0
        BEQ.S     DRAGTHERGN_CONT_2
        SUBQ.W    #1,D0
        BNE.S     DRAGTHERGN_CONT_NO
        CLR.W     D1
        BRA.S     DRAGTHERGN_CONT_2
DRAGTHERGN_CONT_NO:
        CLR.W     D4
DRAGTHERGN_CONT_2:
        ADD.W     D1,$1E(A6)
        ADD.W     D4,$20(A6)
        MOVE.L    A3,-(SP)
        MOVE.W    D4,-(SP)
        MOVE.W    D1,-(SP)
        TST.W     D5
        BEQ.S     DRAGTHERGN_CONT_2_SKIP
        MOVE.L    A3,-(SP)
        _PaintRgn
DRAGTHERGN_CONT_2_SKIP:
        _OfsetRgn
        MOVE.L    A3,-(SP)
        _PaintRgn
        MOVEQ     #-1,D5
        MOVE.L    (SP)+,D3
DRAGTHERGN_SKIP_2:
        MOVE.L    8(A6),D0
        BSR.S     DRAGTHERGN_EMPTY
        BSR.S     DRAGTHERGN_CONT_3
        MOVE.L    Ticks,D0
        ADDQ.L    #2,D0
DRAGTHERGN_NO_2:
        CMP.L     Ticks,D0
        BNE.S     DRAGTHERGN_NO_2
        SUBQ.W    #2,SP
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     DRAGTHERGN_OK
        TST.W     D5
        BEQ.S     DRAGTHERGN_SKIP_3
        MOVE.L    A3,-(SP)
        _PaintRgn
DRAGTHERGN_SKIP_3:
        _SetPenState
        SUBQ.W    #6,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    $E(A6),-(SP)
        _PtInRect
        TST.B     (SP)+
        BNE.S     DRAGTHERGN_SKIP_3_OK
        MOVE.L    #$80008000,$1E(A6)
DRAGTHERGN_SKIP_3_OK:
        MOVEM.L   (SP)+,D3-D5/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0016,SP
        JMP       (A0)
DRAGTHERGN_CONT_3:
        MOVE.L    ($09F6).W,D0
DRAGTHERGN_EMPTY:
        BEQ.S     DRAGTHERGN_SKIP_4
        MOVEA.L   D0,A0
        JSR       (A0)
DRAGTHERGN_SKIP_4:
        RTS
DRAGTHERGN_CONT_4:
        SUBQ.W    #2,SP
        MOVE.L    D4,-(SP)
        MOVE.L    $E(A6),-(SP)
        _PtInRect
        TST.B     (SP)+
        BNE.S     DRAGTHERGN_CONT_4_OK
        TST.W     D5
        BEQ.S     DRAGTHERGN_SKIP_2
        MOVEQ     #0,D5
DRAGTHERGN_CONT_4_CONT:
        MOVE.L    A3,-(SP)
        _PaintRgn
        BRA.S     DRAGTHERGN_SKIP_2
DRAGTHERGN_CONT_4_OK:
        TST.W     D5
        BNE.S     DRAGTHERGN_OK_4
        MOVEQ     #1,D5
        BRA.S     DRAGTHERGN_CONT_4_CONT
DRAGTHERGN_OK_4:
        SUBQ.W    #4,SP
        MOVE.L    $12(A6),-(SP)
        MOVE.L    D4,-(SP)
        _PinRect
        MOVE.L    (SP)+,D4
        BRA.W     DRAGTHERGN_CONT
InvalRgn:
        MOVEQ     #0,D0
INVALRGN_CONT:
        MOVEM.L   D3-D5/A3,-(SP)
        MOVE.W    D0,D5
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3
        MOVE.L    $14(SP),D4
        MOVE.L    8(A3),D3
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        BSR.W     BRINGTOFRONT_CONT_2
        _OfsetRgn
        MOVE.L    $7A(A3),-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    $7A(A3),-(SP)
        TST.W     D5
        BNE.S     INVALRGN_CONT_EMPTY
        _UnionRgn
        BRA.S     INVALRGN_CONT_CONT
INVALRGN_CONT_EMPTY:
        _DiffRgn
INVALRGN_CONT_CONT:
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
INVALRGN_CONT_EXIT:
        MOVEM.L   (SP)+,D3-D5/A3
        MOVE.L    (SP)+,(SP)
        RTS
InvalRect:
        MOVEQ     #0,D0
INVALRECT_CONT:
        MOVEM.L   D2-D5/A3,-(SP)
        MOVE.W    D0,D5
        _NewRgn
        MOVE.L    (SP),D4
        MOVE.L    $18(SP),-(SP)
        _RectRgn
        MOVE.L    D4,-(SP)
        MOVE.W    D5,D0
        BSR.S     INVALRGN_CONT
        MOVE.L    D4,-(SP)
        _DisposRgn
        BRA.S     INVALRGN_CONT_EXIT
ValidRgn:
        MOVEQ     #-1,D0
        BRA.S     INVALRGN_CONT
ValidRect:
        MOVEQ     #-1,D0
        BRA.S     INVALRECT_CONT
GrowWindow:
        LINK.W    A6,#-$1C
        MOVEM.L   D3-D7/A3-A4,-(SP)
        BSR.W     GetSetWPort
        MOVE.L    $C(A6),D3
        MOVEA.L   $10(A6),A3
        BSR.W     HILITEWINDOW_CONT_3
        PEA       -$1C(A6)
        MOVE.L    (SP),-(SP)
        _GetPenState
        _PenNormal
        MOVE.W    #$000E,-(SP)
        _PenMode
        PEA       DRAGPATTERN_SRC(PC)
        _PenPat
        LEA       -8(A6),A4
        MOVE.L    $10(A3),(A4)
        MOVE.L    $14(A3),4(A4)
        MOVE.L    A4,-(SP)
        MOVE.L    8(A3),-(SP)
        BSR.W     BRINGTOFRONT_CONT_2
        _OffsetRect
        BSR.W     GROWWINDOW_CONT
        BSR.W     GROWWINDOW_CONT_3
        MOVE.L    D0,D6
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.L    4(A4),-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,D5
INVALRECT_CONT_CONT:
        MOVE.L    D3,-(SP)
        BSR.W     GROWWINDOW_CONT_2
        MOVE.L    (SP),D0
        MOVE.L    D3,-(SP)
        MOVE.L    D0,-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,D7
        BEQ.S     GROWWINDOW_SKIP
        BSR.S     GROWWINDOW_CONT
        ADD.W     D7,6(A4)
        SWAP      D7
        ADD.W     D7,4(A4)
        BSR.S     GROWWINDOW_CONT
GROWWINDOW_SKIP:
        BSR.W     DRAGTHERGN_CONT_3
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     INVALRECT_CONT_CONT
        BSR.S     GROWWINDOW_CONT
        BSR.S     GROWWINDOW_CONT_3
        CMP.L     D0,D6
        BNE.S     GROWWINDOW_SKIP_EXIT
        MOVEQ     #0,D0
GROWWINDOW_SKIP_EXIT:
        MOVE.L    D0,$14(A6)
        _SetPenState
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D7/A3-A4
        UNLK      A6
GROWWINDOW_SKIP_CONT:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
GROWWINDOW_CONT:
        MOVE.L    D3,-(SP)
        MOVEQ     #5,D0
        MOVE.L    A4,D3
        BSR.W     MOVEWINDOW_OK
        MOVE.L    (SP)+,D3
        RTS
GROWWINDOW_CONT_2:
        MOVE.L    4(A4),-(SP)
        SUBQ.W    #8,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    D5,-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,4(A4)
        BSR.S     GROWWINDOW_CONT_3
        MOVE.L    (SP),4(A4)
        MOVE.L    8(A6),-(SP)
        MOVE.L    D0,-(SP)
        _PinRect
        SWAP      D5
        MOVE.W    (A4),D3
        ADD.W     (SP)+,D3
        ADD.W     D5,D3
        SWAP      D3
        SWAP      D5
        MOVE.W    2(A4),D3
        ADD.W     (SP)+,D3
        ADD.W     D5,D3
        RTS
GROWWINDOW_CONT_3:
        SUBQ.W    #4,SP
        MOVE.L    4(A4),-(SP)
        MOVE.L    (A4),-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,D0
        RTS
FindWindow:
        MOVEM.L   D3/A3,-(SP)
        LEA       $C(SP),A0
        MOVEA.L   (A0)+,A1
        CLR.L     (A1)
        MOVE.L    (A0)+,D3
        CLR.W     (A0)
        CMPI.L    #$140000,D3
        BGE.S     FINDWINDOW_NO
        MOVEQ     #1,D0
        BRA.S     FINDWINDOW_OK_CONT
FINDWINDOW_NO:
        MOVEA.L   ($09D6).W,A3
FINDWINDOW_LOOP:
        MOVE.L    A3,D0
        BEQ.W     FINDWINDOW_OK_2
        TST.B     $6E(A3)
        BEQ.S     FINDWINDOW_SKIP
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    $72(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     FINDWINDOW_SKIP
        MOVEQ     #1,D0
        BSR.W     MOVEWINDOW_OK
        TST.W     D0
        BNE.S     FINDWINDOW_OK
FINDWINDOW_SKIP:
        MOVEA.L   $90(A3),A3
        BRA.S     FINDWINDOW_LOOP
FINDWINDOW_OK:
        MOVEA.L   $C(SP),A0
        MOVE.L    A3,(A0)
        TST.W     $6C(A3)
        BPL.S     FINDWINDOW_CONT
        MOVEQ     #2,D0
FINDWINDOW_OK_CONT:
        BRA.S     FINDWINDOW_CONT_EXIT
FINDWINDOW_CONT:
        CMPI.W    #2,D0
        BLT.S     FINDWINDOW_INCONTENT
        BGT.S     FINDWINDOW_CONT_CONT
        MOVEQ     #4,D0
        BRA.S     FINDWINDOW_CONT_EXIT
FINDWINDOW_CONT_CONT:
        ADDQ.W    #2,D0
        BRA.S     FINDWINDOW_CONT_EXIT
FINDWINDOW_INCONTENT:
        MOVEQ     #3,D0
FINDWINDOW_CONT_EXIT:
        MOVE.W    D0,$14(SP)
        MOVEM.L   (SP)+,D3/A3
        BRA.W     STRIP_2PARAMS_RTS
FINDWINDOW_OK_2:
        MOVE.L    ($0A6C).W,D0
        BEQ.S     FINDWINDOW_CONT_EXIT
        MOVEQ     #2,D0
        BRA.S     FINDWINDOW_CONT_EXIT
DrawGrowIcon:
        MOVEM.L   D4/A3,-(SP)
        MOVEA.L   $C(SP),A3
        BSR.W     GetSetWPort
        MOVEQ     #6,D0
        BSR.W     MOVEWINDOW_OK
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D4/A3
        MOVE.L    (SP)+,(SP)
        RTS
