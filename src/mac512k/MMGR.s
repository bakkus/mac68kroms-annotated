; MMGR.s
; Menu Manager
; $00C764-$00D19A

InitMenus:
        BSR.S     INITMENUS_NEWLIST
        MOVE.L    A0,($0A1C).W
        MOVEQ     #12,D0
        AND.B     PCDeskPat,D0
        LSR.W     #2,D0
        MOVE.W    D0,($0A24).W
        CLR.W     ($0A20).W
        CLR.L     ($0A2C).W
        CLR.L     ($0A30).W
        _ClearMenuBar
        _DrawMenuBar
        RTS
INITMENUS_NEWLIST:
        MOVEQ     #102,D0
        _NewHandle
CALCMBHEIGHT_EMPTY_2:
        MOVEA.L   (A0),A1
        CLR.W     (A1)+
        MOVE.W    #$000A,(A1)+
        CLR.W     (A1)+
        MOVEQ     #23,D0
CALCMBHEIGHT_LOOP:
        CLR.L     (A1)+
        DBF       D0,CALCMBHEIGHT_LOOP
        RTS
ClearMenuBar:
        MOVEA.L   ($0A1C).W,A0
        BSR.S     CALCMBHEIGHT_EMPTY_2
        CLR.W     ($0A26).W
        RTS
InsertMenu:
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   ($0A1C).W,A3
        MOVEA.L   (A3),A3
        CMPI.W    #$0060,(A3)
        BGE.S     INSERTMENU_CONT_CONT
        MOVEA.L   $1A(SP),A4
        MOVEA.L   (A4),A2
        MOVE.W    (A2),D1
        BSR.S     INSERTMENU_CONT_2
        BNE.S     INSERTMENU_CONT_CONT
        JSR       GetSetWPort(PC)
        CLR.L     -(SP)
        _TextFont
        _TextFace
        CLR.W     -(SP)
        PEA       $E(A2)
        _StringWidth
        MOVEQ     #13,D3
        ADD.W     (SP)+,D3
        MOVE.W    $18(SP),D1
        BSR.S     INSERTMENU_CONT_2
        BNE.S     CALCMBHEIGHT_LOOP_NO
        MOVE.W    (A3),D0
        ADDQ.W    #6,D0
        MOVE.W    2(A3),D1
        BRA.S     INSERTMENU_CONT
CALCMBHEIGHT_LOOP_NO:
        MOVE.W    4(A3,D0.W),D1
        MOVE.W    (A3),D2
INSERTMENU_NO:
        MOVE.L    0(A3,D2.W),6(A3,D2.W)
        MOVE.W    4(A3,D2.W),$A(A3,D2.W)
        ADD.W     D3,$A(A3,D2.W)
        SUBQ.W    #6,D2
        CMP.W     D0,D2
        BGE.S     INSERTMENU_NO
INSERTMENU_CONT:
        ADD.W     D3,2(A3)
        MOVE.L    A4,0(A3,D0.W)
        MOVE.W    D1,4(A3,D0.W)
        ADDQ.W    #6,(A3)
        JSR       RestorePort(PC)
INSERTMENU_CONT_CONT:
        MOVEM.L   (SP)+,D3-D4/A2-A4
INSERTMENU_CONT_EXIT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
INSERTMENU_CONT_2:
        TST.W     D1
        BEQ.S     INSERTMENU_EMPTY
        MOVEA.L   ($0A1C).W,A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1),D2
        BEQ.S     INSERTMENU_EMPTY
INSERTMENU_CONT_3:
        MOVE.L    0(A1,D2.W),D0
        BEQ.S     INSERTMENU_SKIP_2
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D1
        BEQ.S     INSERTMENU_FOUND_2
INSERTMENU_SKIP_2:
        SUBQ.W    #6,D2
        BNE.S     INSERTMENU_CONT_3
INSERTMENU_EMPTY:
        MOVEQ     #0,D2
INSERTMENU_FOUND_2:
        MOVE.W    D2,D0
        RTS
DeleteMenu:
        MOVE.W    4(SP),D1
        BSR.S     INSERTMENU_CONT_2
        BEQ.S     DELETEMENU_EXIT
        MOVEA.L   ($0A1C).W,A1
        MOVEA.L   (A1),A1
        CMP.W     (A1),D0
        BNE.S     INSERTMENU_CONT_3_NO
        MOVE.W    4(A1,D0.W),2(A1)
        BRA.S     DELETEMENU_NO_2_CONT
INSERTMENU_CONT_3_NO:
        MOVE.W    $A(A1,D0.W),D2
        SUB.W     4(A1,D0.W),D2
        SUB.W     D2,2(A1)
DELETEMENU_NO_2:
        MOVE.L    6(A1,D0.W),0(A1,D0.W)
        MOVE.W    $A(A1,D0.W),4(A1,D0.W)
        SUB.W     D2,4(A1,D0.W)
        ADDQ.W    #6,D0
        CMP.W     (A1),D0
        BLE.S     DELETEMENU_NO_2
DELETEMENU_NO_2_CONT:
        SUBQ.W    #6,(A1)
DELETEMENU_EXIT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
DELETEMENU_CONT_2:
        LEA       Scratch8,A0
        MOVE.W    #1,(A0)+
        MOVE.W    4(A1,D0.W),(A0)
        SUBQ.W    #1,(A0)+
        MOVE.W    #$0013,(A0)+
        CMP.W     (A1),D0
        BEQ.S     DELETEMENU_LASTRIGHT
        ADDQ.W    #6,D0
        MOVE.W    4(A1,D0.W),(A0)
        BRA.S     DELETEMENU_SETRIGHT
DELETEMENU_LASTRIGHT:
        MOVE.W    2(A1),(A0)
DELETEMENU_SETRIGHT:
        ADDQ.W    #4,(A0)
        RTS
DELETEMENU_CONT_4:
        MOVEA.L   ($09DE).W,A3
        MOVE.L    $1C(A3),-(SP)
        CLR.L     -(SP)
        MOVE.W    $16(A3),-(SP)
        MOVE.W    #$0014,-(SP)
        _SetRecRgn
        PEA       $10(A3)
        MOVE.L    #$100010,-(SP)
        _EraseRoundRect
        MOVE.W    $16(A3),-(SP)
        MOVEQ     #19,D0
        MOVE.W    D0,-(SP)
        SWAP      D0
        MOVE.L    D0,-(SP)
DELETEMENU_CONT_4_CONT:
        _MoveTo
        _LineTo
        RTS
DrawMenuBar:
        MOVEM.L   D3-D5/A3-A4,-(SP)
        JSR       GetSetWPort(PC)
        BSR.S     DELETEMENU_CONT_4
        JSR       FullClip(PC)
        MOVEQ     #6,D3
        MOVEA.L   ($0A1C).W,A3
        MOVEA.L   (A3),A3
        TST.W     (A3)
        BEQ.S     DRAWMENUBAR_DONE
DRAWMENUBAR_NEXT:
        MOVE.W    4(A3,D3.W),-(SP)
        ADDQ.W    #8,(SP)
        MOVE.W    #$000E,-(SP)
        _MoveTo
        MOVE.W    D3,D5
        BSR.W     DISABLEITEM_NEXT
        MOVEA.L   A0,A4
        PEA       $E(A4)
        _DrawString
        BTST.B    #0,$D(A4)
        BEQ.S     DRAWMENUBAR_CONT
        MOVE.W    ($0A26).W,D0
        CMP.W     (A4),D0
        BNE.S     DRAWMENUBAR_NEXT_2
        MOVE.W    D3,D0
        BSR.W     DISABLEITEM_CONT_5
        BRA.S     DRAWMENUBAR_NEXT_2
DRAWMENUBAR_CONT:
        MOVE.W    D3,D0
        MOVEA.L   A3,A1
        BSR.W     DELETEMENU_CONT_2
        BSR.S     DRAWMENUBAR_CONT_2
DRAWMENUBAR_NEXT_2:
        ADDQ.W    #6,D3
        CMP.W     (A3),D3
        BLE.S     DRAWMENUBAR_NEXT
DRAWMENUBAR_DONE:
        JSR       RestorePort(PC)
        MOVEM.L   (SP)+,D3-D5/A3-A4
        RTS
DRAWMENUBAR_CONT_2:
        MOVE.W    #$000B,-(SP)
        _PenMode
        PEA       DRAGPATTERN_SRC(PC)
        _PenPat
        PEA       Scratch8
        _PaintRect
        _PenNormal
        RTS
HiliteMenu:
        MOVE.L    D4,-(SP)
        JSR       GetSetWPort(PC)
        BSR.W     FullClip
        MOVE.W    ($0A26).W,D1
        CMP.W     8(SP),D1
        BEQ.S     DRAWMENUBAR_CONT_2_OK
        BSR.S     DISABLEITEM_CONT_4
        MOVE.W    8(SP),D1
        MOVE.W    D1,($0A26).W
        BSR.S     DISABLEITEM_CONT_4
DRAWMENUBAR_CONT_2_OK:
        JSR       RestorePort(PC)
        MOVE.L    (SP)+,D4
        BRA.W     DELETEMENU_EXIT
EnableItem:
        BSR.S     ENABLEITEM_CONT
        BSET.B    D0,D1
DRAWMENUBAR_CONT_2_EXIT:
        MOVE.L    D1,$A(A0)
        BRA.W     INSERTMENU_CONT_EXIT
ENABLEITEM_CONT:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        MOVE.L    $A(A0),D1
        RTS
DisableItem:
        BSR.S     ENABLEITEM_CONT
        BCLR.B    D0,D1
        BRA.S     DRAWMENUBAR_CONT_2_EXIT
DISABLEITEM_NEXT:
        MOVEA.L   ($0A1C).W,A0
        MOVEA.L   (A0),A0
        MOVEA.L   0(A0,D5.W),A1
        MOVEA.L   (A1),A0
DISABLEITEM_EXIT:
        RTS
DISABLEITEM_CONT_4:
        BSR.W     INSERTMENU_CONT_2
        BEQ.S     DISABLEITEM_EXIT
DISABLEITEM_CONT_5:
        MOVEA.L   ($0A1C).W,A1
        MOVEA.L   (A1),A1
        CMP.W     (A1),D0
        BGT.S     DISABLEITEM_SKIP
        ANDI.W    #$FFFE,D0
        BEQ.S     DISABLEITEM_SKIP
        BSR.W     DELETEMENU_CONT_2
        PEA       Scratch8
        _InverRect
DISABLEITEM_SKIP:
        RTS
MenuSelect:
        LINK.W    A6,#-$20
        MOVEM.L   D3-D7/A3,-(SP)
        CLR.L     -(SP)
        _HiliteMenu
        CLR.L     $C(A6)
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     MENUSELECT_EXIT_2
        PEA       -$20(A6)
        _GetPort
        MOVE.L    ($09DE).W,-(SP)
        _SetPort
        BSR.W     FullClip
        CLR.W     D4
        MOVE.L    8(A6),D3
        BRA.S     MENUSELECT_LOOP_2
MENUSELECT_LOOP:
        CMPI.L    #$140000,D3
        BGE.W     MENUSELECT_SKIP
MENUSELECT_LOOP_2:
        CLR.W     D5
        MOVEA.L   ($0A1C).W,A0
        MOVEA.L   (A0),A0
        CMP.W     2(A0),D3
        BGE.S     MENUSELECT_FOUND
        MOVE.W    (A0),D5
MENUSELECT_CONT:
        CMP.W     4(A0,D5.W),D3
        BGT.S     MENUSELECT_FOUND
        SUBQ.W    #6,D5
        BNE.S     MENUSELECT_CONT
MENUSELECT_FOUND:
        MOVE.W    4(A0,D5.W),D6
        CMP.W     D5,D4
        BEQ.S     MENUSELECT_SKIP
        TST.W     D4
        BEQ.S     MENUSELECT_NO
        BSR.W     MENUSELECT_CONT_3
        MOVE.W    D4,D0
        BSR.W     DISABLEITEM_CONT_5
MENUSELECT_NO:
        MOVE.W    D5,D4
        CLR.W     $C(A6)
        TST.W     D5
        BEQ.S     MENUSELECT_SKIP_2
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    (A0),$C(A6)
        CLR.W     $E(A6)
        MOVEA.L   ($09DE).W,A1
        MOVE.W    D6,D0
        ADD.W     2(A0),D0
        ADDQ.W    #8,D0
        CMP.W     $16(A1),D0
        BLE.S     MENUSELECT_OK_2
        MOVE.W    $16(A1),D6
        SUBQ.W    #8,D6
        SUB.W     2(A0),D6
MENUSELECT_OK_2:
        LEA       -$1C(A6),A1
        MOVEQ     #20,D0
        MOVE.W    D0,(A1)+
        MOVE.W    D6,(A1)+
        ADD.W     4(A0),D0
        MOVE.W    D0,(A1)+
        ADD.W     2(A0),D6
        MOVE.W    D6,(A1)+
        MOVE.W    D5,D0
        BSR.W     DISABLEITEM_CONT_5
        MOVE.L    ($0A2C).W,D0
        BEQ.S     MENUSELECT_NO_2
        MOVEA.L   D0,A0
        PEA       -$1C(A6)
        JSR       (A0)
        TST.W     D0
        BNE.S     MENUSELECT_NO_7
MENUSELECT_NO_2:
        BSR.W     MENUSELECT_CONT_5
MENUSELECT_SKIP:
        TST.W     D5
MENUSELECT_SKIP_2:
        BEQ.S     MENUSELECT_GETMOUSE
        PEA       -$1C(A6)
        _ClipRect
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    #1,-(SP)
        MOVE.L    A1,-(SP)
        PEA       -$1C(A6)
        MOVE.L    D3,-(SP)
        PEA       $E(A6)
        BSR.W     MENUSELECT_CONT_8
        JSR       (A0)
        BSR.W     MENUSELECT_CONT_9
        BSR.W     FullClip
MENUSELECT_GETMOUSE:
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP)+,D3
        MOVE.L    ($0A30).W,D0
        BEQ.S     MENUSELECT_WAIT
        MOVEA.L   D0,A0
        JSR       (A0)
MENUSELECT_WAIT:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.W     MENUSELECT_LOOP
        TST.W     D5
        BEQ.S     MENUSELECT_NO_6
        BSR.W     MENUSELECT_CONT_11
        BSR.S     MENUSELECT_CONT_3
MENUSELECT_NO_6:
        TST.W     $E(A6)
        BNE.S     MENUSELECT_EXIT
        CLR.W     $C(A6)
        MOVE.W    D5,D0
        BSR.W     DISABLEITEM_CONT_5
MENUSELECT_EXIT:
        MOVE.W    $C(A6),($0A26).W
        BMI.S     MENUSELECT_CONT_2
        TST.W     ($0A20).W
        BMI.S     MENUSELECT_CONT_2
MENUSELECT_NO_7:
        MOVE.L    -$20(A6),-(SP)
        _SetPort
MENUSELECT_EXIT_2:
        MOVEM.L   (SP)+,D3-D7/A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
MENUSELECT_CONT_2:
        MOVE.L    $C(A6),-(SP)
        _SystemMenu
        CLR.L     $C(A6)
        BRA.S     MENUSELECT_NO_7
MENUSELECT_CONT_3:
        MOVEA.L   ($0A28).W,A0
        MOVE.L    (A0),-$14(A6)
        PEA       -$14(A6)
        MOVEA.L   ($09DE).W,A0
        PEA       2(A0)
        BSR.S     MENUSELECT_CONT_4
        MOVEA.L   ($0A28).W,A0
        _DisposHandle
        RTS
MENUSELECT_CONT_4:
        MOVE.L    (SP)+,D7
        PEA       -$E(A6)
        MOVE.L    (SP),-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        _CopyBits
        MOVE.L    D7,-(SP)
        RTS
MENUSELECT_NEWHANDLE_ERR:
        MOVEQ     #25,D0
        _SysError
MENUSELECT_CONT_5:
        MOVEM.L   D4/A2-A4,-(SP)
        MOVE.L    #$20002,D4
        LEA       Scratch8,A3
        LEA       -$1C(A6),A4
        MOVEA.L   A4,A2
        MOVE.L    A3,-(SP)
        MOVE.L    (A2)+,(A3)+
        MOVE.L    (A2),(A3)+
        MOVE.L    #$FFFCFFFC,-(SP)
        _InsetRect
        MOVEQ     #15,D0
        ADD.W     -(A3),D0
        MOVE.W    -(A3),D1
        SUB.W     -(A3),D0
        SUB.W     -(A3),D1
        LSR.W     #4,D0
        ADD.W     D0,D0
        MOVE.W    D0,-$10(A6)
        MULU.W    D1,D0
        _NewHandle
        BNE.S     MENUSELECT_NEWHANDLE_ERR
        MOVE.L    A0,($0A28).W
        MOVE.L    (A0),-$14(A6)
        MOVE.L    (A3)+,-$E(A6)
        MOVE.L    (A3),-$A(A6)
        MOVEA.L   ($09DE).W,A0
        PEA       2(A0)
        PEA       -$14(A6)
        BSR.S     MENUSELECT_CONT_4
        MOVE.L    A4,-(SP)
        _EraseRect
        _PenNormal
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    (A4),-(SP)
        SUBQ.W    #1,2(SP)
        MOVE.L    (SP),-(SP)
        MOVE.W    (A2),4(SP)
        MOVE.W    (A4),$C(SP)
        _MoveTo
        _LineTo
        _LineTo
        _LineTo
        BSR.S     MENUSELECT_CONT_7
        MOVE.L    A4,-(SP)
        _ClipRect
        CLR.W     -(SP)
        BSR.W     DISABLEITEM_NEXT
        MOVE.L    A1,-(SP)
        MOVE.L    A4,-(SP)
        SUBQ.W    #8,SP
        BSR.S     MENUSELECT_CONT_8
        JSR       (A0)
        BSR.S     MENUSELECT_CONT_9
        BSR.W     FullClip
        MOVEM.L   (SP)+,D4/A2-A4
        RTS
MENUSELECT_CONT_7:
        MOVE.L    D4,-(SP)
        _PenSize
        MOVE.W    6(A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    (A4),-(SP)
        ADD.W     D4,(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    4(A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    2(A4),-(SP)
        ADD.W     D4,(SP)
        MOVE.W    D0,-(SP)
        _MoveTo
        _LineTo
        _LineTo
        _PenNormal
        RTS
MENUSELECT_CONT_8:
        MOVEA.L   6(A0),A0
        MOVE.L    A0,-(SP)
        _LoadResource
        BSET.B    #7,(A0)
        MOVEA.L   (A0),A0
        RTS
MENUSELECT_CONT_9:
        BSR.W     DISABLEITEM_NEXT
MENUSELECT_CONT_10:
        MOVEA.L   6(A0),A0
        BCLR.B    #7,(A0)
        RTS
MENUSELECT_CONT_11:
        MOVE.W    D4,-(SP)
        MOVE.W    ($0A24).W,D4
        BEQ.S     MENUSELECT_SKIP_3
        MOVE.W    $E(A6),($09CE).W
        BEQ.S     MENUSELECT_SKIP_3
        PEA       -$1C(A6)
        _ClipRect
MENUSELECT_LOOP_3:
        MOVEQ     #0,D1
        BSR.S     FULLCLIP_CONT
        MOVE.L    D3,D1
        BSR.S     FULLCLIP_CONT
        SUBQ.W    #1,D4
        BNE.S     MENUSELECT_LOOP_3
        BSR.S     FullClip
MENUSELECT_SKIP_3:
        MOVE.W    (SP)+,D4
        RTS
FullClip:
        MOVEA.L   ($09DE).W,A0
        PEA       $10(A0)
        _ClipRect
        RTS
FULLCLIP_CONT:
        MOVE.W    #1,-(SP)
        BSR.W     DISABLEITEM_NEXT
        MOVE.L    A1,-(SP)
        PEA       -$1C(A6)
        MOVE.L    D1,-(SP)
        PEA       ($09CE).W
        BSR.S     MENUSELECT_CONT_8
        JSR       (A0)
        BSR.S     MENUSELECT_CONT_9
        MOVE.L    Ticks,D0
        ADDQ.L    #3,D0
FULLCLIP_NO:
        CMP.L     Ticks,D0
        BGT.S     FULLCLIP_NO
        RTS
GetMenuBar:
        BSR.W     INITMENUS_NEWLIST
        MOVE.L    A0,4(SP)
        MOVEA.L   (A0),A1
        MOVEA.L   ($0A1C).W,A0
GETMENUBAR_CONT:
        MOVEA.L   (A0),A0
        MOVEQ     #102,D0
        _BlockMove
        RTS
SetMenuBar:
        MOVEA.L   4(SP),A0
        MOVEA.L   ($0A1C).W,A1
        MOVEA.L   (A1),A1
        MOVE.L    (SP)+,(SP)
        BRA.S     GETMENUBAR_CONT
DisposMenu:
        MOVEA.L   4(SP),A0
        _DisposHandle
        MOVE.L    (SP)+,(SP)
        RTS
FlashMenuBar:
        MOVE.L    D4,-(SP)
        JSR       GetSetWPort(PC)
        BSR.S     FullClip
        MOVE.W    8(SP),D1
        BEQ.S     FLASHMENUBAR_EMPTY
        BSR.W     DISABLEITEM_CONT_4
FLASHMENUBAR_EXIT:
        JSR       RestorePort(PC)
        MOVE.L    (SP)+,D4
        BRA.W     DELETEMENU_EXIT
FLASHMENUBAR_EMPTY:
        MOVEA.L   ($09DE).W,A0
        PEA       $10(A0)
        MOVE.L    $1C(A0),-(SP)
        CLR.L     -(SP)
        MOVE.W    $16(A0),-(SP)
        MOVE.W    #$0014,-(SP)
        _SetRecRgn
        MOVE.L    #$100010,-(SP)
        _InverRoundRect
        BRA.S     FLASHMENUBAR_EXIT
RETURNS_16:
        TST.W     D0
        BLE.S     MENUMGR_FOUND
        MOVEQ     #0,D1
        LEA       $E(A0),A1
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1
MENUMGR_NEXT:
        SUBQ.W    #1,D0
        BEQ.S     RETURNS_17
        MOVE.B    (A1)+,D1
        BEQ.S     MENUMGR_FOUND
        ADDQ.W    #4,D1
        ADDA.W    D1,A1
        BRA.S     MENUMGR_NEXT
MENUMGR_FOUND:
        SUBA.L    A0,A0
        MOVEA.L   A0,A1
        MOVE.L    A0,D0
        RTS
RETURNS_17:
        TST.B     (A1)
        BEQ.S     MENUMGR_FOUND
        MOVEA.L   A1,A0
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1
        RTS
MENUMGR_CONT:
        MOVEA.L   8(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    6(SP),D0
        BSR.S     RETURNS_16
        BEQ.S     MENUMGR_SKIP
        MOVE.B    5(SP),0(A1,D2.W)
        MOVE.L    8(SP),-(SP)
        _CalcMenuSize
MENUMGR_SKIP:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
MENUMGR_CONT_2:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.S     RETURNS_16
        MOVEA.L   4(SP),A0
        CLR.W     (A0)
        MOVE.L    A1,D0
        BEQ.S     MENUMGR_NO
        MOVE.B    0(A1,D2.W),1(A0)
MENUMGR_NO:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
GetItmIcon:
        MOVEQ     #0,D2
        BRA.S     MENUMGR_CONT_2
SetItmIcon:
        MOVEQ     #0,D2
        BRA.S     MENUMGR_CONT
GetItmStyle:
        MOVEQ     #3,D2
        BRA.S     MENUMGR_CONT_2
SetItmStyle:
        MOVEQ     #3,D2
        BRA.S     MENUMGR_CONT
GetItmMark:
        MOVEQ     #2,D2
        BRA.S     MENUMGR_CONT_2
SetItmMark:
        MOVEQ     #2,D2
        BRA.S     MENUMGR_CONT
CheckItem:
        TST.B     4(SP)
        BEQ.S     CHECKITEM_NO
        MOVE.W    #$0012,4(SP)
        BRA.S     SetItmMark
CHECKITEM_NO:
        CLR.W     4(SP)
        BRA.S     SetItmMark
MenuKey:
        MOVEM.L   D3-D5/A3,-(SP)
        MOVE.B    $15(SP),D4
        CMPI.B    #$60,D4
        BLT.S     MENUMGR_CONT_5
        SUBI.B    #$20,D4
MENUMGR_CONT_5:
        MOVEA.L   ($0A1C).W,A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D5
MENUKEY_NEXT:
        BSR.W     DISABLEITEM_NEXT
        MOVEA.L   A0,A3
        BTST.B    #0,$D(A3)
        BEQ.S     MENUKEY_SKIP_2
        MOVEQ     #1,D3
MENUKEY_NEXT_2:
        MOVE.L    $A(A3),D0
        BTST.L    D3,D0
        BEQ.S     MENUKEY_SKIP
        MOVEA.L   A3,A0
        MOVE.W    D3,D0
        BSR.W     RETURNS_16
        BEQ.S     MENUKEY_SKIP_2
        MOVE.B    1(A1),D0
        CMPI.B    #$60,D0
        BLT.S     MENUKEY_UPPER
        SUBI.B    #$20,D0
MENUKEY_UPPER:
        CMP.B     D0,D4
        BEQ.S     MENUKEY_FOUND
MENUKEY_SKIP:
        ADDQ.W    #1,D3
        BRA.S     MENUKEY_NEXT_2
MENUKEY_SKIP_2:
        SUBQ.W    #6,D5
        BNE.S     MENUKEY_NEXT
        CLR.L     $16(SP)
MENUKEY_DONE:
        MOVEM.L   (SP)+,D3-D5/A3
        BRA.W     DELETEMENU_EXIT
MENUKEY_FOUND:
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    (A0),D0
        SWAP      D0
        MOVE.W    D3,D0
        MOVE.L    D0,$16(SP)
        SWAP      D0
        MOVE.W    D0,-(SP)
        _HiliteMenu
        TST.W     ($0A20).W
        BMI.S     MENUKEY_OK
        MOVE.L    $16(SP),D0
        BPL.S     MENUKEY_DONE
MENUKEY_OK:
        MOVE.L    D0,-(SP)
        _SystemMenu
        CLR.L     $16(SP)
        BRA.S     MENUKEY_DONE
GetItem:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.W     RETURNS_16
        MOVEA.L   4(SP),A1
        BEQ.S     GETITEM_EXIT
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.W    #1,D0
        _BlockMove
GETITEM_CONT:
        BRA.W     MENUMGR_NO
GETITEM_EXIT:
        CLR.B     (A1)
        BRA.S     GETITEM_CONT
CalcMenuSize:
        MOVE.W    #2,-(SP)
        MOVEA.L   6(SP),A0
        MOVE.L    A0,-(SP)
        SUBA.W    #$000C,SP
        MOVEA.L   (A0),A0
        BSR.W     MENUSELECT_CONT_8
        JSR       (A0)
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        BSR.W     MENUSELECT_CONT_10
        MOVE.L    (SP)+,(SP)
        RTS
RETURNS_18:
        MOVEA.L   (A3),A0
        MOVE.L    $A(A0),D0
        BTST.L    D4,D0
        BEQ.S     CALCMENUSIZE_EXIT_2
        BTST.B    #0,D0
CALCMENUSIZE_EXIT_2:
        RTS
NewMenu:
        MOVEQ     #0,D1
        MOVEQ     #16,D0
        MOVEA.L   4(SP),A0
        MOVE.B    (A0),D1
        ADD.W     D1,D0
        _NewHandle
        MOVE.L    A0,$A(SP)
        MOVEA.L   (A0),A1
        MOVE.W    D1,-(SP)
        MOVE.W    $A(SP),(A1)+
        CLR.L     (A1)+
        SUBQ.W    #4,SP
        MOVE.L    #$4D444546,-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVEA.L   $C(SP),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #6,A1
        MOVE.L    A0,(A1)+
        MOVE.L    MinusOne,(A1)+
        MOVE.W    (SP)+,D1
        MOVEA.L   4(SP),A0
NEWMENU_LOOP:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,NEWMENU_LOOP
        CLR.B     (A1)+
        BRA.W     INSERTMENU_CONT_EXIT
AppendMenu:
        LINK.W    A6,#-$118
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   $C(A6),A3
        CLR.W     D3
        MOVE.B    (A4)+,D3
        BSR.S     APPENDMENU_NEXT
        SUBQ.W    #1,D3
APPENDMENU_LOOP:
        MOVE.B    (A4)+,D0
        BSR.S     APPENDMENU_CONT_3
        DBF       D3,APPENDMENU_LOOP
        BSR.W     APPENDMENU_NO_5
        MOVE.L    A3,-(SP)
        _CalcMenuSize
        MOVEM.L   (SP)+,D3-D4/A3-A4
        UNLK      A6
        BRA.W     MENUMGR_SKIP
APPENDMENU_NEXT:
        LEA       -$114(A6),A0
        CLR.L     (A0)+
        CLR.L     (A0)
        RTS
APPENDMENU_CONT_2:
        ADDQ.B    #7,$213C(SP)
L_00CF28:
        DC.W      $0D3B
        DC.B      '(BIUOS'
APPENDMENU_CONT_3:
        CLR.W     D1
        MOVE.B    -$114(A6),D1
        BEQ.S     APPENDMENU_NO_3
        CMPI.B    #1,D1
        BNE.S     APPENDMENU_NO
        SUBI.W    #$0030,D0
APPENDMENU_NO:
        CMPI.B    #4,D1
        BNE.S     APPENDMENU_NO_2
        MOVEQ     #4,D2
APPENDMENU_LOOP_2:
        CMP.B     L_00CF28+3(PC,D2.W),D0
        BEQ.S     APPENDMENU_OK
        DBF       D2,APPENDMENU_LOOP_2
        RTS
APPENDMENU_OK:
        LEA       -$111(A6),A0
        MOVE.B    0(A0,D1.W),D0
        BSET.B    D2,D0
APPENDMENU_NO_2:
        LEA       -$111(A6),A0
        MOVE.B    D0,0(A0,D1.W)
        CLR.B     -$114(A6)
        RTS
APPENDMENU_NO_3:
        LEA       APPENDMENU_CONT_2(PC),A0
        MOVE.W    #6,D1
APPENDMENU_LOOP_3:
        CMP.B     0(A0,D1.W),D0
        BEQ.S     APPENDMENU_OK_2
        DBF       D1,APPENDMENU_LOOP_3
        MOVE.W    -$112(A6),D1
        LEA       -$10C(A6),A0
        MOVE.B    D0,0(A0,D1.W)
        ADDQ.W    #1,-$112(A6)
        RTS
APPENDMENU_OK_2:
        CMPI.W    #3,D1
        BGT.S     APPENDMENU_NO_4
        ADDQ.W    #1,D1
        MOVE.B    D1,-$114(A6)
        RTS
APPENDMENU_NO_4:
        SUBQ.W    #6,D1
        BNE.S     APPENDMENU_NO_5
        ST.B      -$113(A6)
        RTS
APPENDMENU_NO_5:
        MOVE.W    -$112(A6),D1
        BEQ.S     APPENDMENU_NO_6
        MOVEA.L   A3,A0
        _GetHandleSize
        ADDQ.W    #5,D0
        ADD.W     D1,D0
        _SetHandleSize
        CLR.W     D0
        MOVEA.L   (A3),A1
        LEA       $E(A1),A1
        MOVE.B    (A1)+,D0
        ADDA.W    D0,A1
        MOVEQ     #1,D2
APPENDMENU_FIND_END:
        MOVE.B    (A1),D0
        BEQ.S     APPENDMENU_OK_2_CONT_2
        ADDA.W    D0,A1
        ADDQ.W    #5,A1
        ADDQ.W    #1,D2
        BRA.S     APPENDMENU_FIND_END
APPENDMENU_OK_2_CONT_2:
        LEA       -$10C(A6),A0
        MOVE.B    D1,(A1)+
APPENDMENU_OK_2_NO_3:
        MOVE.B    (A0)+,(A1)+
        SUBQ.W    #1,D1
        BNE.S     APPENDMENU_OK_2_NO_3
        LEA       -$110(A6),A0
        MOVE.W    #3,D1
APPENDMENU_ATTR_COPY:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,APPENDMENU_ATTR_COPY
        CLR.B     (A1)+
        TST.B     -$113(A6)
        BEQ.S     APPENDMENU_NO_6
        MOVE.L    A3,-(SP)
        MOVE.W    D2,-(SP)
        BSR.W     DisableItem
APPENDMENU_NO_6:
        BSR.W     APPENDMENU_NEXT
        RTS
GetMHandle:
        CLR.L     6(SP)
        MOVE.W    4(SP),D1
        BSR.W     INSERTMENU_CONT_2
        BEQ.S     GETMHANDLE_FOUND
        MOVE.W    D5,-(SP)
        MOVE.W    D0,D5
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    (SP)+,D5
        MOVE.L    A1,6(SP)
GETMHANDLE_FOUND:
        BRA.W     DELETEMENU_EXIT
SetItem:
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   $1E(SP),A3
        MOVE.W    $1C(SP),D3
        MOVEA.L   $18(SP),A2
        MOVE.W    D3,D0
        MOVEA.L   (A3),A0
        BSR.W     RETURNS_16
        BEQ.S     SETITEM_FOUND
        MOVEA.L   A0,A4
        SUBA.L    (A3),A4
        MOVEQ     #1,D4
        ADD.B     (A0),D4
        MOVEQ     #1,D2
        ADD.B     (A2),D2
        SUBQ.W    #4,SP
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        CLR.L     -(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    D2,-(SP)
        _Munger
        ADDQ.W    #4,SP
        MOVE.L    A3,-(SP)
        _CalcMenuSize
SETITEM_FOUND:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        BRA.W     MENUMGR_NO
SetMFlash:
        MOVE.W    4(SP),($0A24).W
        BRA.W     DELETEMENU_EXIT
AddResMenu:
        MOVEA.L   (SP)+,A0
        MOVE.W    #$03E7,-(SP)
        MOVE.L    A0,-(SP)
InsertResMenu:
        LINK.W    A6,#-$10E
        MOVEM.L   D3-D6/A3-A4,-(SP)
        CLR.W     -(SP)
        _SetResLoad
        SUBQ.W    #2,SP
        MOVE.L    $A(A6),-(SP)
        _CountResources
        MOVE.W    (SP)+,D4
        BEQ.W     ADDRESMENU_EXIT
        MOVEQ     #1,D3
APPENDMENU_OK_2_CONT_5:
        SUBQ.W    #4,SP
        MOVE.L    $A(A6),-(SP)
        MOVE.W    D3,-(SP)
        _GetIndResource
        LEA       -$10E(A6),A3
        PEA       -4(A6)
        PEA       -8(A6)
        MOVE.L    A3,-(SP)
        _GetResInfo
        TST.B     (A3)
        BEQ.S     APPENDMENU_OK_2_CONT_6
        CMPI.B    #$2E,1(A3)
        BEQ.S     APPENDMENU_OK_2_CONT_6
        CMPI.B    #$25,1(A3)
        BEQ.S     APPENDMENU_OK_2_CONT_6
        MOVEA.L   $E(A6),A4
        MOVEA.L   (A4),A0
        MOVE.W    8(A6),D0
        ADDQ.W    #1,D0
        MOVE.W    D0,D6
        BSR.W     RETURNS_16
        BEQ.S     APPENDMENU_OK_2_CONT_7
        MOVE.L    A0,D0
        SUB.L     (A4),D0
        SUBQ.W    #4,SP
        MOVE.L    A4,-(SP)
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVE.L    A0,-(SP)
        CLR.L     -(SP)
        MOVEQ     #0,D0
        MOVE.B    (A3),D0
        LEA       1(A3,D0.W),A0
        CLR.B     (A0)+
        CLR.B     (A0)+
        CLR.B     (A0)+
        CLR.B     (A0)+
        ADDQ.L    #5,D0
        MOVE.L    A3,-(SP)
        MOVE.L    D0,-(SP)
        _Munger
        ADDQ.W    #4,SP
        MOVEA.L   (A4),A0
        MOVE.L    $A(A0),D5
        MOVEQ     #31,D0
APPENDMENU_OK_2_LOOP_2:
        ASL.L     #$1,D5
        ROXL.L    #$1,D1
        CMP.W     D6,D0
        BNE.S     APPENDMENU_OK_2_NO_4
        ASL.L     #$1,D1
        ADDQ.W    #1,D1
APPENDMENU_OK_2_NO_4:
        DBF       D0,APPENDMENU_OK_2_LOOP_2
        MOVE.L    D1,$A(A0)
APPENDMENU_OK_2_CONT_6:
        ADDQ.W    #1,D3
        CMP.W     D4,D3
        BLE.W     APPENDMENU_OK_2_CONT_5
        MOVE.L    A4,-(SP)
        _CalcMenuSize
ADDRESMENU_EXIT:
        MOVE.W    #$0100,-(SP)
        _SetResLoad
        MOVEM.L   (SP)+,D3-D6/A3-A4
        UNLK      A6
        BRA.W     MENUMGR_NO
APPENDMENU_OK_2_CONT_7:
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        _AppendMenu
        BRA.S     APPENDMENU_OK_2_CONT_6
CountMItems:
        MOVEQ     #0,D2
COUNTMITEMS_NEXT:
        ADDQ.W    #1,D2
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    D2,D0
        BSR.W     RETURNS_16
        BNE.S     COUNTMITEMS_NEXT
        SUBQ.W    #1,D2
        MOVE.W    D2,8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
PlotIcon:
        LEA       ($0A0E).W,A1
        MOVE.L    4(SP),D0
        BEQ.S     PLOTICON_SKIP
        MOVEA.L   D0,A0
        MOVE.L    (A0),(A1)+
        MOVE.W    #4,(A1)+
        CLR.L     (A1)+
        MOVE.L    #$200020,(A1)
        MOVE.L    8(SP),D1
        LEA       ($0A0E).W,A1
        MOVE.L    A1,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        PEA       6(A1)
        MOVE.L    D1,-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        _CopyBits
PLOTICON_SKIP:
        BRA.W     MENUMGR_SKIP
