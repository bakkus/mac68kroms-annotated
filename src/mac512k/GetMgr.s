; GetMgr.s
; GetPattern, GetCursor, GetString, GetIcon, GetPicture
; $00F20E-$00F390

GetPattern:
        MOVE.L    #$50415420,D0
GETPATTERN_EXIT:
        SUBQ.W    #4,SP
        MOVE.L    D0,-(SP)
        MOVE.W    $C(SP),-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        MOVE.L    D0,(SP)
        JMP       (A0)
GetCursor:
        MOVE.L    #$43555253,D0
        BRA.S     GETPATTERN_EXIT
GetString:
        MOVE.L    #$53545220,D0
        BRA.S     GETPATTERN_EXIT
GetIcon:
        MOVE.L    #$49434F4E,D0
        BRA.S     GETPATTERN_EXIT
GetPicture:
        MOVE.L    #$50494354,D0
        BRA.S     GETPATTERN_EXIT
GetNewWindow:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        CLR.L     $12(A6)
        SUBQ.W    #4,SP
        MOVE.L    #$57494E44,-(SP)
        MOVE.W    $10(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GETPATTERN_EXIT_FOUND
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    $C(A6),-(SP)
        MOVE.L    A0,-(SP)
        PEA       $12(A0)
        MOVE.L    8(A0),-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.W    $C(A0),-(SP)
        MOVE.L    $E(A0),-(SP)
        BSET.B    #7,(A3)
        _NewWindow
        MOVE.L    (SP)+,$12(A6)
        MOVE.L    A3,-(SP)
        _ReleaseResource
GETPATTERN_EXIT_FOUND:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
GetNewControl:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        CLR.L     $E(A6)
        SUBQ.W    #4,SP
        MOVE.L    #$434E544C,-(SP)
        MOVE.W    $C(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GETNEWCONTROL_FOUND
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    8(A6),-(SP)
        MOVE.L    A0,-(SP)
        PEA       $16(A0)
        LEA       8(A0),A1
        MOVE.L    (A1)+,-(SP)
        MOVE.L    (A1)+,-(SP)
        MOVE.W    (A1)+,-(SP)
        MOVE.L    (A1)+,-(SP)
        BSET.B    #7,(A3)
        _NewControl
        MOVE.L    (SP)+,$E(A6)
        MOVE.L    A3,-(SP)
        _ReleaseResource
GETNEWCONTROL_FOUND:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
GetRMenu:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        SUBQ.W    #4,SP
        MOVE.L    #$4D454E55,-(SP)
        MOVE.W    8(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,$A(A6)
        BEQ.S     GETRMENU_EXIT
        SUBQ.W    #4,SP
        MOVE.L    #$4D444546,-(SP)
        MOVEA.L   (A3),A0
        MOVE.W    6(A0),-(SP)
        _GetResource
        MOVEA.L   (A3),A0
        MOVE.L    (SP)+,6(A0)
        MOVE.L    A3,-(SP)
        _CalcMenuSize
GETRMENU_EXIT:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
GetNewMBar:
        LINK.W    A6,#0
        MOVEM.L   D3/A3,-(SP)
        CLR.L     $A(A6)
        SUBQ.W    #4,SP
        _GetMenuBar
        _ClearMenuBar
        SUBQ.W    #4,SP
        MOVE.L    #$4D424152,-(SP)
        MOVE.W    8(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GETNEWMBAR_FOUND
        MOVEQ     #0,D3
GETNEWCONTROL_FOUND_CONT_3:
        SUBQ.W    #4,SP
        MOVEA.L   (A3),A0
        MOVE.W    D3,D0
        ADD.W     D0,D0
        MOVE.W    2(A0,D0.W),-(SP)
        BSR.S     GetRMenu
        CLR.W     -(SP)
        _InsertMenu
        MOVEA.L   (A3),A0
        ADDQ.W    #1,D3
        CMP.W     (A0),D3
        BLT.S     GETNEWCONTROL_FOUND_CONT_3
        SUBQ.W    #4,SP
        _GetMenuBar
        MOVE.L    (SP)+,$A(A6)
        MOVE.L    A3,-(SP)
        _ReleaseResource
GETNEWMBAR_FOUND:
        MOVE.L    (SP),-(SP)
        _SetMenuBar
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
