; _MDEF_0_.s
; MDEF 0: the standard menu (Toolbox/MenuMgr/StandardMDEF.a)
; $031B18-$032554
;
; This resource draws the items of a menu, finds and highlights the item at the mouse, and
; calculates the size of the menu. The Menu Manager calls it. The menu record is in MMGR.s. The box
; around the items comes from _MBDF_0_.s, already in the color of the menu. New in this ROM, as
; compared with the SE, are submenus, colors, color icons and items in the font of a script. Also
; new is an arrow that shows that a menu has more items.
;
; THE ITEMS. The MDEF has no table of the positions. Each routine starts at item 1 and adds the
; heights of the items. An item with an icon has 36 rows. All others have MFHeight rows, the height
; of a line of text. An item has these parts, from left to right:
;
;     mark           a column of MWidMax points, also if there is no mark
;     icon           40 points, only if the item has an icon
;     text           in the style of the item
;     Command key    2 * MWidMax points at the right side, only if the item has a key or a submenu
;
; If TESysJust is negative, the parts go from right to left. If the text starts with '-', the item
; is a gray line and has no other parts. DrawTheItem makes an item gray if EnableTest finds that it
; is not enabled.
;
; THE COMMAND BYTE. Two values of this byte are not a key. They change the meaning of a second byte
; of the item:
;
;     $1B  hMenuCmd         The item has a submenu, and the mark byte is its menu number. The item
;                           has an arrow at the position of the key, and no mark.
;     $1C  scriptMenuCmd    The icon byte is the number of a script. The item has no icon and no
;                           key. Its text gets the system font of that script (SetScriptFont).
;
; ICONS. The resource ID of an icon is 256 + the icon byte. DrawTheItem looks for a 'cicn' first,
; which has its own colors. If it does not get one, it draws an 'ICON' in the color of the text.
;
; THE COLORS. SetColors selects 2 colors for a part of an item, from the color table of the
; menus. It uses the first of these entries that the table has:
;
;     entry of       color of the part                       background
;     the item       mctRGB1 = mark, 2 = text, 3 = key       mctRGB4
;     the title      mctRGB3 for all parts                   mctRGB4
;     the bar        mctRGB3 for all parts                   mctRGB2
;
; If there is no entry, or if the screen has 1 bit for each pixel, the item is black on white. For
; the highlight, the color of the text and the background change places. Thus InvertItem does not
; invert the pixels. It erases the item and draws it again. All parts of an item with the highlight
; have the color of its text, but a color icon keeps its colors on a screen with 4 bits or more.
;
; HOW THE CHOOSE MESSAGE WORKS. The caller gives the number of the item with the highlight, and gets
; the new number in the same variable. The number is 0 if no enabled item is at the mouse. If the
; number changed, InvertItem draws the 2 items. MenuSelect sends this message in its loop while a
; menu is open. The low word of MenuDisable has the number of the item at the mouse, also if the
; item is not enabled. The rectangle of that item goes into mbItemRect, in the block at MBSaveLoc.
; The Menu Manager uses it for a submenu.
;
; THE SCROLL. DoCalcMsg limits the height of a menu to the space below the menu bar, less 16
; points. A longer menu can scroll. TopMenuItem has the position of the top of item 1, which can be
; above the menu rectangle. AtMenuBottom has the end of the last item. If there are more items above
; or below, an arrow is in the first or the last line of the menu. That line is then not a part of
; the area for the items.
;
; While the mouse is above or below this area, each message moves the items by MFHeight rows, until
; the first or last item shows. _ScrollRect moves the pixels. Then DrawMenu draws all items again,
; but the clip region is only the empty area. A submenu can be open when the scroll starts. For
; this, the first message that must scroll does not move the items. It removes the highlight, draws
; the arrow if it is not there, sets the flag mbUglyScroll, and gives item 0. The Menu Manager can
; then close the submenu. A draw message clears the flag.
;
; FAULTS. _MDEF_0_, InvertItem, DrawMenu, BlitUpScrollIndic, DrawTheItem, BitClearItem,
; BlitHierArrow, GetItemRecord_MDEF and DoCalcMsg have faults.

        ; The header of a heap block: $C0 = the tag, $0A3C = the length with this header. The long
        ; after it is the relative handle.
        DC.L      $C0000A3C,$0000010C

;---------------------------------------------------------------------------------------------------
; _MDEF_0_                                                                                  $031B20
;
; The start of resource 'MDEF' 0, the standard menu. It draws the items of a menu, finds the item at
; the mouse, or calculates the size of the menu. A message above 2 does nothing.
;
; The code locks the menu for the call, because the routines keep addresses in it. At the end the
; menu has no lock, also if the caller had locked it.
;
; Name:  _MDEF_0_ is the name of the map
; In:    $14(SP).W  message
;        $10(SP).L  menu handle
;        $C(SP).L  address of the menu rectangle
;        8(SP).L  mouse position, only for message 1. 0 = only remove the highlight
;        4(SP).L  address of the item number, only for message 1
; Out:   see the routines of the messages
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change, but not D3-D7 and
;        A2-A4
; Apple: Toolbox/MenuMgr/StandardMDEF.a:406-465
; Map:   _MDEF_0_
;---------------------------------------------------------------------------------------------------
_MDEF_0_:
        BRA.S     _MDEF_0_.StartMDEF
        DC.W      0                             ; flags
        DC.B      'MDEF'                        ; the type of this resource
        DC.W      0                             ; its ID
        DC.W      6                             ; version 6
_MDEF_0_.StartMDEF:
        LINK.W    A6,#-mdfMenuRect
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   MMENUHANDLE(A6),A3            ; A3 = the menu, a handle, for all routines below
        MOVEA.L   A3,A0
        _HLock
        CLR.W     -mdfInvert(A6)                ; no highlight
        LEA       _MDEF_0_.GoMdefProc(PC),A0
        MOVE.W    MMESSAGE(A6),D0
        CMPI.W    #2,D0
        BHI.S     _MDEF_0_.InvalidMsg           ; more than 2: no such message
        CMPI.W    #0,D0
        BCS.S     _MDEF_0_.InvalidMsg           ; less than 0: the branch never occurs, because the compare above has no sign
        ADD.W     D0,D0
        ADDA.W    _MDEF_0_.GoMdefProc(PC,D0.W),A0 ; the offset is relative to the table
        JSR       (A0)
_MDEF_0_.InvalidMsg:
        MOVEA.L   A3,A0
        _HUnlock
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP                       ; remove the 18 bytes of arguments
        JMP       (A0)
_MDEF_0_.GoMdefProc:
        DC.W   DoDrawMsg-_MDEF_0_.GoMdefProc    ; 0: draw the items
        DC.W      DoChooseMsg-_MDEF_0_.GoMdefProc ; 1: find the item at the mouse, scroll
        DC.W      DoCalcMsg-_MDEF_0_.GoMdefProc ; 2: calculate the size

;---------------------------------------------------------------------------------------------------
; DoChooseMsg                                                                               $031B74
;
; For message 1. It finds the item at the mouse, removes the highlight of the old item, and
; highlights the new one. The caller gives the number of the old item, and gets the new number in
; the same variable. If the mouse is above or below a menu that has more items there, the routine
; scrolls the menu by the height of one line.
;
; A menu that can scroll shows an arrow in place of its first or last line. The routine makes the
; menu rectangle smaller by this line, and puts it back at the end.
;
; There can be an open submenu when the scroll starts. For this case, the first call that has to
; scroll does not move the items. It removes the highlight, draws the arrow if it is not there, and
; sets the flag mbUglyScroll. The Menu Manager then closes the submenu, and the next call scrolls.
;
; A disabled item gets no highlight, and its number does not go to the caller. MenuDisable has the
; number of the item in both cases.
;
; Name:  Apple, StandardMDEF.a:479
; In:    MPOINT(A6).L  mouse position, 0 = only remove the highlight
;        MWHICHITEM(A6).L  address of the number of the item with the highlight, 0 = none
;        MMENURECT(A6).L  address of the menu rectangle
;        A3.L  menu handle, locked
;        TopMenuItem  top of item 1. It is above the rectangle if the menu scrolls
;        AtMenuBottom  bottom of the last item
; Out:   the item number at that address: the new item, or 0
;        mbItemRect  in the block of MBSaveLoc: the rectangle of the item at the mouse
;        MenuDisable.L  menu number, then the number of the item at the mouse, 0 = none
; Uses:  D0-D7, A0-A2, A4, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:479-831. Later the menu also scrolls more slowly near its
;        edge
;---------------------------------------------------------------------------------------------------
DoChooseMsg:
        BSR.W     GetSizes_MDEF
        MOVEA.L   MWHICHITEM(A6),A4
        MOVE.W    (A4),D3                       ; D3 = the old item
        CLR.W     (A4)                          ; no new item yet
        MOVEA.L   MMENURECT(A6),A2
        MOVE.L    (A2),-mdfMenuRect(A6)         ; keep the rectangle: the code below changes it
        MOVE.L    bottom(A2),-mdfMenuRect+bottom(A6)
        MOVE.W    TopMenuItem,D4                ; D4 = the top of item 1
        MOVE.L    MPOINT(A6),D5
        BEQ.W     DoChooseMsg.NOITEMSEL         ; no position: no item
        ; If items are below or above the rectangle, there is an arrow in the last or first line.
        ; This line is not part of the area for the items.
        MOVE.W    AtMenuBottom,D0
        CMP.W     bottom(A2),D0
        BLE.S     DoChooseMsg.NoScroll          ; no arrow at the bottom
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,bottom(A2)
DoChooseMsg.NoScroll:
        MOVE.W    TopMenuItem,D0
        CMP.W     (A2),D0
        BGE.S     DoChooseMsg.NoScroll2         ; no arrow at the top
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,(A2)
DoChooseMsg.NoScroll2:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    D5,-(SP)
        MOVE.L    A2,-(SP)
        _PtInRect
        TST.B     (SP)+
        BNE.W     DoChooseMsg.DoChoose
        CMP.W     left(A2),D5
        BLT.W     DoChooseMsg.NOITEMSEL         ; at the left of the menu
        CMP.W     right(A2),D5
        BGT.W     DoChooseMsg.NOITEMSEL         ; at the right of the menu
        ; The mouse is above or below. D7 = the distance of the scroll, positive = down.
        MOVE.W    MFHeight(A6),D7
        SWAP      D5                            ; vertical
        CMP.W     (A2),D5
        BGE.W     DoChooseMsg.notAbove          ; not above
        ; The mouse is above, and the items must go down. D4 = the new top of item 1.
        ADD.W     D7,D4
        CMP.W     (A2),D4
        BGT.W     DoChooseMsg.NOITEMSEL         ; item 1 shows already
        MOVE.W    AtMenuBottom,D0
        CMP.W     bottom(A2),D0
        BGT.S     DoChooseMsg.scroll            ; the arrow at the bottom is there already
        MOVEA.L   A2,A0                         ; the last item shows, and now goes below the rectangle: draw the arrow
        BSR.W     BlitDownScrollIndic
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,bottom(A2)
DoChooseMsg.scroll:
        MOVE.W    D3,D0                         ; remove the highlight
        BSR.W     InvertItem
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        TST.W     mbUglyScroll(A0)
        BNE.S     DoChooseMsg.OkToScroll        ; the second call: a submenu is closed now
        MOVE.W    #1,mbUglyScroll(A0)
        BRA.S     DoChooseMsg.DoneScroll        ; do not scroll at this call
        ; Move the pixels. D6 = the region that is empty after this. The stack keeps this region and
        ; a second one, for the clip region.
DoChooseMsg.OkToScroll:
        MOVE.W    D4,TopMenuItem
        CLR.L     -(SP)
        _NewRgn
        MOVE.L    (SP),D6
        CLR.L     -(SP)
        _NewRgn
        BSR.W     SaveCurrentColors_MDEF
        ; The background color is for the empty area. SetColors takes D4 as an item number, but
        ; here it has the top of item 1. If the menu has a color entry with this number, the empty
        ; area gets the background of that entry. This is the color of the menu, because
        ; MenuCTblSanityChk copies it into each entry of an item.
        MOVE.W    #mctRGB2,-mdfColorPart(A6)
        BSR.W     SetColors
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)                         ; no horizontal movement
        MOVE.W    D7,-(SP)
        MOVE.L    D6,-(SP)
        _ScrollRect
        BSR.W     ChkScrollArrows
        BSR.W     ResetPreviousColors_MDEF
        ; Draw all items again, but the clip region lets only the empty area change.
        MOVE.L    (SP),-(SP)
        _GetClip
        MOVE.L    D6,-(SP)
        _SetClip
        SUBQ.W    #4,SP                         ; space for the result
        _MenuChoice
        ADDQ.W    #4,SP                         ; no effect: _MenuChoice only reads MenuDisable
        BSR.W     DrawMenu
        MOVE.L    (SP),-(SP)                    ; the old clip region
        _SetClip
        _DisposRgn
        _DisposRgn
DoChooseMsg.DoneScroll:
        CLR.W     MenuDisable+2                 ; the mouse is not on an item
        BRA.W     DoChooseMsg.DoChooseDone
        ; Not above. If it is below, the items must go up.
DoChooseMsg.notAbove:
        MOVE.W    bottom(A2),D0
        CMP.W     D0,D5
        BLT.S     DoChooseMsg.NOITEMSEL         ; not below
        CMP.W     AtMenuBottom,D0
        BGE.S     DoChooseMsg.NOITEMSEL         ; the last item shows already
        NEG.W     D7                            ; up
        ADD.W     D7,D4
        MOVE.W    TopMenuItem,D0
        CMP.W     (A2),D0
        BLT.W     DoChooseMsg.scroll            ; the arrow at the top is there already
        MOVEA.L   A2,A0                         ; item 1 shows, and now goes above the rectangle: draw the arrow
        BSR.W     BlitUpScrollIndic
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,(A2)
        BRA.W     DoChooseMsg.scroll
        ; In the menu. Add the heights of the items until the sum is below the mouse. D2 = the
        ; bottom of item D4.
DoChooseMsg.DoChoose:
        MOVE.W    D4,D2
        MOVEQ     #1,D4
DoChooseMsg.MSELOOP:
        MOVEA.L   (A3),A0
        MOVE.W    D4,D0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     DoChooseMsg.NOITEMSEL         ; after the last item
        BSR.W     GetItemHeight
        ADD.W     D0,D2
        CMP.W     MPOINT(A6),D2
        BGT.S     DoChooseMsg.GOTSEL            ; the mouse is in this item
        ADDQ.W    #1,D4
        BRA.S     DoChooseMsg.MSELOOP
DoChooseMsg.GOTSEL:
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1
        MOVE.L    (A1)+,(A0)
        MOVE.L    (A1),bottom(A0)
        MOVE.W    D2,bottom(A0)
        SUB.W     D0,D2                         ; the top of the item
        MOVE.W    D2,(A0)
        MOVEA.L   MBSaveLoc,A0                  ; MenuSelect needs this rectangle when the mouse moves to a submenu
        MOVEA.L   (A0),A0
        MOVE.L    TempRect,mbItemRect(A0)
        MOVE.L    TempRect+bottom,mbItemRect+bottom(A0)
        BSR.W     EnableTest
        BEQ.S     DoChooseMsg.DoInverting       ; not enabled: the caller gets 0
        MOVE.W    D4,(A4)
        BRA.S     DoChooseMsg.DoInverting
DoChooseMsg.NOITEMSEL:
        CLR.W     D4                            ; no item: the result is 0
DoChooseMsg.DoInverting:
        CMP.W     (A4),D3
        BEQ.S     DoChooseMsg.GetDisabledItem   ; the same item: nothing to draw
        MOVE.W    D3,D0                         ; the old item, in its usual colors
        BSR.W     InvertItem
        MOVE.W    (A4),D0
        NOT.W     -mdfInvert(A6)                ; the new item, with the highlight
        BSR.W     InvertItem
        CLR.W     -mdfInvert(A6)
DoChooseMsg.GetDisabledItem:
        MOVEA.L   (A3),A0
        SWAP      D4
        MOVE.W    menuID(A0),D4
        SWAP      D4                            ; high word = menu number, low word = item
        MOVE.L    D4,MenuDisable
DoChooseMsg.DoChooseDone:
        MOVE.L    -mdfMenuRect(A6),(A2)
        MOVE.L    -mdfMenuRect+bottom(A6),bottom(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; ChkScrollArrows                                                                           $031D1C
;
; Removes an arrow that is not necessary after the scroll, because the last or first item shows now.
; It makes the region of the empty area larger by the line of the arrow, and erases it. DrawMenu
; then draws the item there.
;
; It writes the new edge directly into the rectangle at the start of the region. This is correct
; only because the region is a rectangle.
;
; Name:  Apple, StandardMDEF.a:950
; In:    D6.L  the region of the empty area
;        A6.L  frame of the MDEF, with MFHeight
;        D7.W  the distance of the scroll, positive = down
;        A2.L  address of the menu rectangle without the arrows
;        TopMenuItem  the new top of item 1
;        AtMenuBottom  the bottom of the last item before the scroll
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:950-994
;---------------------------------------------------------------------------------------------------
ChkScrollArrows:
        TST.W     D7
        BGE.S     ChkScrollArrows.ChkScrollDown ; down: the last item cannot come into view
        MOVE.W    D7,D0
        NEG.W     D0
        ADD.W     MFHeight(A6),D0               ; the line of the arrow
        ADD.W     bottom(A2),D0                 ; D0 = the bottom of the menu + one line, because AtMenuBottom does not have its new value
        CMP.W     AtMenuBottom,D0
        BLT.S     ChkScrollArrows.ChkScrollDown ; there are more items below
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,rgnBBox+bottom(A0)
        MOVE.L    D6,-(SP)
        _EraseRgn
ChkScrollArrows.ChkScrollDown:
        MOVE.W    (A2),D0
        SUB.W     MFHeight(A6),D0               ; the line of the arrow
        SUB.W     D7,D0                         ; TopMenuItem already has the new value
        CMP.W     TopMenuItem,D0
        BGE.S     ChkScrollArrows.NotFirstItem  ; there are more items above
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,rgnBBox(A0)
        MOVE.L    D6,-(SP)
        _EraseRgn
ChkScrollArrows.NotFirstItem:
        RTS

;---------------------------------------------------------------------------------------------------
; GetSizes_MDEF                                                                             $031D62
;
; Gets the sizes of the font of the current port, and calculates the height of an item.
;
; If the system font and the current font are Chicago, the maximum width becomes 2 less. The mark
; column then has 2 points less, and the space for the Command key has 4 points less.
;
; Name:  Apple, StandardMDEF.a:1002 (GetSizes)
; In:    none
; Out:   MAscent(A6), MDescent(A6), MWidMax(A6), MFHeight(A6)
; Uses:  D0-D2, A0-A2, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1002-1027
;---------------------------------------------------------------------------------------------------
GetSizes_MDEF:
        LEA       MAscent(A6),A2
        MOVE.L    A2,-(SP)
        _GetFontInfo
        MOVE.W    (A2)+,D0                      ; ascent
        ADD.W     (A2)+,D0                      ; + descent
        TST.W     ROM85
        BMI.S     GetSizes_MDEF.last            ; a ROM of 64K does not have SysFontFam
        TST.W     SysFontFam
        BNE.S     GetSizes_MDEF.NotChicago      ; the system font is not Chicago
GetSizes_MDEF.last:
        TST.W     CurFMInput                    ; the family of the last font that a program used
        BNE.S     GetSizes_MDEF.NotChicago      ; not Chicago
        SUBQ.W    #2,(A2)
GetSizes_MDEF.NotChicago:
        ADDQ.W    #2,A2                         ; to the leading
        ADD.W     D0,(A2)                       ; MFHeight = ascent + descent + leading
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemHeight                                                                             $031D88
;
; Gives the height of one item. The command character $1C tells that the icon byte is not an icon,
; but the number of a script.
;
; Name:  Apple, StandardMDEF.a:1113
; In:    A1.L  icon byte of the item, with its other properties after it
;        A6.L  frame of the MDEF, with MFHeight
; Out:   D0.W  36 for an item with an icon, or MFHeight
; Uses:  D0
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1113-1155. In 1994 the style of the item and the size
;        of its icon also change the height
;---------------------------------------------------------------------------------------------------
GetItemHeight:
        MOVE.W    MFHeight(A6),D0
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BEQ.S     GetItemHeight.fontLarger      ; no icon
        TST.B     itemIcon(A1)
        BEQ.S     GetItemHeight.fontLarger      ; no icon
        MOVEQ     #36,D0                        ; 32 for the icon, and 4 for the space
GetItemHeight.fontLarger:
        RTS

;---------------------------------------------------------------------------------------------------
; EnableTest                                                                                $031D9C
;
; Tells if an item is enabled. Bit 0 of menuEnable is for the full menu, and the bits 1 to 31 are
; for the items. The items above 31 have no bit, thus only bit 0 counts for them.
;
; Name:  Apple, StandardMDEF.a:1237
; In:    A3.L  menu handle
;        D4.W  item number
; Out:   Z flag  set = not enabled
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1237-1248
; Doc:   Inside Macintosh V-235, "Enable and Disable"
;---------------------------------------------------------------------------------------------------
EnableTest:
        MOVEA.L   (A3),A0
        MOVE.L    menuEnable(A0),D0
        CMPI.W    #$1F,D4
        BGT.S     EnableTest.menu               ; no bit for this item
        BTST      D4,D0
        BEQ.S     EnableTest.ETDONE             ; the item is not enabled
EnableTest.menu:
        BTST      #0,D0
EnableTest.ETDONE:
        RTS

;---------------------------------------------------------------------------------------------------
; InvertItem                                                                                $031DB2
;
; Draws one item again, with the highlight or without it. It finds the position of the item from the
; heights of the items before it. The highlight exchanges the color of the text and that of the
; background. Thus the routine cannot only invert the pixels, but must draw the item.
;
; There is no test for the end of the list. If the number is too large, the routine draws an area
; below the last item. The Menu Manager does not cause this: it starts with 0, and each other number
; comes from this MDEF. The routine compares only the low byte of the number, thus for item 257 it
; finds item 1. The source of 1994 has a test for the end and compares the full word
; (StandardMDEF.a:1270-1273).
;
; Name:  Apple, StandardMDEF.a:1261
; In:    A3.L  menu handle
;        D0.W  item number, 0 = do nothing
;        TopMenuItem  top of item 1
;        A6.L  frame of the MDEF, with MMENURECT and the sizes from GetSizes_MDEF
;        -mdfInvert(A6).W  not 0 = with the highlight
; Out:   none. It changes TempRect
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change, but not D3 and D4
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1261-1372
;---------------------------------------------------------------------------------------------------
InvertItem:
        MOVEM.L   D3-D4,-(SP)
        MOVE.W    D0,D3                         ; D3 = the item number
        BEQ.W     InvertItem.INVERTDONE         ; no item
        MOVE.W    TopMenuItem,D2                ; D2 = the top of the item
        MOVEQ     #1,D4
InvertItem.IILOOP:
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        BSR.S     GetItemHeight
        CMP.B     D3,D4                         ; only the low byte
        BEQ.S     InvertItem.GOINVERT
        ADD.W     D0,D2
        ADDQ.W    #1,D4
        BRA.S     InvertItem.IILOOP
InvertItem.GOINVERT:
        MOVE.B    1(A0),D1                      ; not in use now: see the end
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1
        MOVE.L    (A1)+,(A0)                    ; the left and right sides of the menu
        MOVE.L    (A1),botRight(A0)
        MOVE.W    D2,top(A0)
        ADD.W     D0,D2
        MOVE.W    D2,bottom(A0)
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    #srcOr,-(SP)
        _TextMode
        ; Set the clip region to the item, but only its part in the menu rectangle and in the port.
        SUBQ.W    #4,SP                         ; the old clip region stays on the stack
        _NewRgn
        MOVE.L    (SP),-(SP)
        _GetClip
        SUBQ.W    #2,SP                         ; space for the result
        MOVE.L    MMENURECT(A6),-(SP)
        PEA       TempRect
        PEA       -mdfArrowRect(A6)
        _SectRect
        ADDQ.W    #2,SP                         ; ignore the result
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        SUBQ.W    #2,SP
        PEA       portRect(A0)
        PEA       -mdfArrowRect(A6)
        PEA       -mdfArrowRect(A6)
        _SectRect
        ADDQ.W    #2,SP
        PEA       -mdfArrowRect(A6)
        _ClipRect
        ; Erase the item in the background color. For the highlight, this is the color of the text.
        BSR.W     SaveCurrentColors_MDEF
        MOVE.W    #mctRGB2,-mdfColorPart(A6)
        BSR.W     SetColors
        PEA       TempRect
        _EraseRect
        BSR.W     ResetPreviousColors_MDEF
        ; Draw the item again.
        LEA       TempRect,A0
        MOVE.W    (A0),D3
        ADD.W     MAscent(A6),D3                ; D3 = the baseline
        MOVE.W    left(A0),D5
        MOVE.W    right(A0),D6
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        MOVEA.L   A0,A2                         ; the text
        MOVEA.L   A1,A4                         ; the properties
        BSR.W     DrawTheItem
        MOVE.L    (SP),-(SP)                    ; the old clip region
        _SetClip
        _DisposRgn
        MOVEM.L   (SP)+,D3-D7/A2-A4
InvertItem.INVERTDONE:
        MOVEM.L   (SP)+,D3-D4
        RTS
        ; This is dead code, because no branch comes here. It made an item gray. In the ROM of the
        ; SE, a number with bit 15 set selects this work.
        CMPI.B    #'-',D1                       ; D1 = the first character
        BEQ.S     InvertItem.INVERTDONE         ; a line between items is gray already
        BSR.S     GrayRect
        BRA.S     InvertItem.INVERTDONE

;---------------------------------------------------------------------------------------------------
; GrayRect                                                                                  $031E88
;
; Makes a rectangle gray: it paints the background color over half of the points.
;
; Name:  Apple, StandardMDEF.a:1382
; In:    A0.L  rectangle
;        A3.L  menu handle
;        D4.W  item number, for its background color
;        A6.L  frame of the MDEF, with -mdfInvert and -mdfDepth, see SetColors
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1382-1398
;---------------------------------------------------------------------------------------------------
GrayRect:
        MOVE.L    A0,-(SP)                      ; for _PaintRect
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    #patBic,-(SP)                 ; clear the points where the pattern is black
        _PenMode
        MOVE.W    #mctRGB2,-mdfColorPart(A6)
        BSR.W     SetColors
        _PaintRect
        _PenNormal
        RTS

;---------------------------------------------------------------------------------------------------
; TweakPos                                                                                  $031EA8
;
; Gives a part of an item, such as the mark or the icon, its horizontal position. The free space for
; the remaining parts becomes smaller. For text from right to left, the parts go to the right side.
;
; Name:  Apple, StandardMDEF.a:1406
; In:    D0.W  width of the part
;        D5.W  left side of the free space
;        D6.W  right side of the free space
; Out:   D2.W  position of the part
;        D5.W, D6.W  the new free space
; Uses:  D2, D5, D6
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1406-1415
;---------------------------------------------------------------------------------------------------
TweakPos:
        MOVE.W    D5,D2
        ADDQ.W    #2,D2
        ADD.W     D0,D5
        TST.B     TESysJust+1
        BPL.S     TweakPos.exit                 ; from left to right
        SUB.W     D0,D6
        SUB.W     D0,D5                         ; put the left side back
        MOVE.W    D6,D2
TweakPos.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DoDrawMsg                                                                                 $031EBC
;
; For message 0. It draws the items of a menu from the top of its rectangle. If the last item is
; below the rectangle, it draws an arrow in the last line.
;
; Name:  Apple, StandardMDEF.a:1526
; In:    MMENURECT(A6).L  address of the menu rectangle
;        A3.L  menu handle, locked
; Out:   TopMenuItem  the top of the rectangle
;        AtMenuBottom  the bottom of the last item
;        mbUglyScroll  0, in the block of MBSaveLoc: see DoChooseMsg
; Uses:  D0-D2, A0-A2, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1526-1561. In 1994 the caller sets TopMenuItem
;---------------------------------------------------------------------------------------------------
DoDrawMsg:
        BSR.W     GetSizes_MDEF
        MOVEA.L   MMENURECT(A6),A0
        MOVE.W    top(A0),TopMenuItem           ; item 1 is at the top
        CLR.W     AtMenuBottom
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        CLR.W     mbUglyScroll(A0)
        BSR.S     DrawMenu
        BSR.S     ChkScrollIndic
        RTS

;---------------------------------------------------------------------------------------------------
; DrawMenu                                                                                  $031EDC
;
; Draws all the items of a menu, from the position in TopMenuItem. The clip region stops the items
; that are out of the rectangle.
;
; A fault: an item with an icon has 36 rows, but if its text starts with '-', DrawTheItem goes to
;          DrawDash and does not calculate D7. This routine then adds one half of the old D7 to the
;          position. Thus the items after it are not at the place where DoChooseMsg looks for them.
;
; Name:  Apple, StandardMDEF.a:1567
; In:    A3.L  menu handle, locked
;        MMENURECT(A6).L  address of the menu rectangle, for the left and right sides
;        A6.L  frame of the MDEF, with the sizes from GetSizes_MDEF
;        TopMenuItem  top of item 1
; Out:   AtMenuBottom  end of the last item
; Uses:  D0-D2, A0, A1, and what ResErrProc and the grafProcs of the port change. It changes
;        TempRect
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1567-1608
;---------------------------------------------------------------------------------------------------
DrawMenu:
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEQ     #1,D4
        MOVE.W    TopMenuItem,D3                ; D3 = the baseline of the item
        ADD.W     MAscent(A6),D3
        CLR.L     -(SP)                         ; style 0 and font 0: one long for the two arguments
        _TextFace
        _TextFont
        MOVE.W    #srcOr,-(SP)
        _TextMode
        ; One item. D5 and D6 = the left and right sides of the free space. A2 = the text, A4 = the
        ; properties.
DrawMenu.DRAW1MLOOP:
        MOVEA.L   MMENURECT(A6),A0              ; each item
        MOVE.L    (A0)+,D5                      ; top and left
        MOVE.L    (A0),D6                       ; bottom and right
        MOVE.W    D4,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord_MDEF
        BEQ.S     DoneDraw                      ; after the last item
        MOVEA.L   A0,A2
        MOVEA.L   A1,A4
        BSR.W     DrawTheItem                   ; with an icon, it moves D3 down by half of D7
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.S     DrawMenu.add                  ; a script number, not an icon
        ; Go to the baseline of the subsequent item.
        TST.B     itemIcon(A4)
        BEQ.S     DrawMenu.add                  ; no icon
        MOVE.W    D7,D0                         ; add the other half of the difference
        LSR.W     #1,D0
        SUB.W     D0,D7
        ADD.W     D7,D3
DrawMenu.add:
        ADD.W     MFHeight(A6),D3
        ADDQ.W    #1,D4
        BRA.S     DrawMenu.DRAW1MLOOP
DoneDraw:
        SUB.W     MAscent(A6),D3                ; from the baseline to the top
        MOVE.W    D3,AtMenuBottom
        MOVEM.L   (SP)+,D3-D7/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; ChkScrollIndic                                                                            $031F3A
;
; Draws the arrow at the bottom if there are items below the menu rectangle. It continues in
; BlitDownScrollIndic.
;
; Name:  Apple, StandardMDEF.a:1615
; In:    MMENURECT(A6).L  address of the menu rectangle
;        AtMenuBottom  the bottom of the last item
;        A3.L  menu handle
;        A6.L  frame of the MDEF, with the sizes from GetSizes_MDEF
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1615-1627
;---------------------------------------------------------------------------------------------------
ChkScrollIndic:
        MOVEA.L   MMENURECT(A6),A0
        MOVE.W    AtMenuBottom,D0
        CMP.W     bottom(A0),D0
        BGT.S     BlitDownScrollIndic           ; items below: draw the arrow
        RTS

;---------------------------------------------------------------------------------------------------
; BlitDownScrollIndic                                                                       $031F4A
;
; Draws the arrow that shows that there are more items below. It goes into the last line of the
; menu.
;
; Name:  Apple, StandardMDEF.a:1637
; In:    A0.L  address of the menu rectangle
;        A3.L  menu handle
;        A6.L  frame of the MDEF, with the sizes from GetSizes_MDEF
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1637-1647
;---------------------------------------------------------------------------------------------------
BlitDownScrollIndic:
        MOVEM.L   D4/A3-A4,-(SP)
        MOVE.W    bottom(A0),-mdfArrowRect+bottom(A6)
        MOVE.W    bottom(A0),-mdfArrowRect(A6)
        MOVE.W    MFHeight(A6),D0
        SUB.W     D0,-mdfArrowRect(A6)          ; the last line
        MOVE.W    left(A0),-mdfArrowRect+left(A6)
        MOVE.W    right(A0),-mdfArrowRect+right(A6)
        LEA       DownArrow_MDEF0(PC),A4
        BRA.S     DoTheBlit

;---------------------------------------------------------------------------------------------------
; BlitUpScrollIndic                                                                         $031F74
;
; Draws the arrow that shows that there are more items above. It goes into the first line of the
; menu.
;
; At DoTheBlit, the two routines have the same code. It erases the line in the background color of
; the menu, and copies the arrow into it, MWidMax points from the left side.
;
; Name:  Apple, StandardMDEF.a:1649
; In:    A0.L  address of the menu rectangle
;        A3.L  menu handle
;        A6.L  frame of the MDEF, with the sizes from GetSizes_MDEF
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1649-1681
;---------------------------------------------------------------------------------------------------
BlitUpScrollIndic:
        MOVEM.L   D4/A3-A4,-(SP)
        MOVE.W    (A0),-mdfArrowRect(A6)
        MOVE.W    (A0),-mdfArrowRect+bottom(A6)
        MOVE.W    MFHeight(A6),D0
        ADD.W     D0,-mdfArrowRect+bottom(A6)   ; the first line
        MOVE.W    left(A0),-mdfArrowRect+left(A6)
        MOVE.W    right(A0),-mdfArrowRect+right(A6)
        LEA       UpArrow_MDEF0(PC),A4
DoTheBlit:
        BSR.W     SaveCurrentColors_MDEF
        MOVE.W    #-1,D4                        ; no item has this number: SetColors takes the colors of the menu
        MOVE.W    #mctRGB2,-mdfColorPart(A6)
        BSR.W     SetColors
        PEA       -mdfArrowRect(A6)
        _EraseRect
        ; Make a block with a BitMap record for the arrow. The code does not examine if there is
        ; memory.
        MOVE.W    #bitmapRec,D0
        _NewHandle
        _HLock
        MOVEA.L   (A0),A3                       ; A3 = the BitMap, no longer the menu
        MOVE.W    #2,rowBytes(A3)
        CLR.L     bounds(A3)
        MOVE.L    #$100010,bounds+bottom(A3)    ; 16 by 16
        MOVE.L    A4,baseAddr(A3)               ; the dots are in the ROM
        ; The arrow starts MWidMax points from the left side. It is MWidMax + 4 points wide, 16 for
        ; Chicago.
        MOVE.W    MWidMax(A6),D0
        ADD.W     D0,-mdfArrowRect+left(A6)
        MOVE.W    -mdfArrowRect+left(A6),-mdfArrowRect+right(A6)
        ADDQ.W    #4,D0
        ADD.W     D0,-mdfArrowRect+right(A6)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        MOVE.L    A3,-(SP)                      ; source
        MOVE.L    A3,-(SP)                      ; mask: the same dots, thus the background stays
        PEA       portBits(A0)                  ; destination
        PEA       bounds(A3)
        PEA       bounds(A3)
        PEA       -mdfArrowRect(A6)
        _CopyMask
        MOVEA.L   A3,A0
        _RecoverHandle                          ; the handle from the address
        _DisposHandle
        MOVEM.L   (SP)+,D4/A3-A4
        BSR.W     ResetPreviousColors_MDEF
        RTS

;---------------------------------------------------------------------------------------------------
; DrawTheItem                                                                               $032010
;
; Draws one item. An item has, from left to right: the mark, the icon, the text, and the Command
; symbol with its key. If TESysJust is negative, the parts go from right to left. Each part
; has its own color. At the end the routine makes the item gray if it is not enabled.
;
; The command character can have a special meaning. With hMenuCmd, the item has a submenu, and the
; mark byte is its number. The routine then draws an arrow in place of the key. With scriptMenuCmd,
; the icon byte is the number of a script, and the text gets the font of this script.
;
; A fault: a color icon ('cicn') must have 32 by 32 pixels. For a different size, the code at
;          .wrongSize releases the icon, but the address of TempRect for _PlotCIcon stays on the
;          stack. The RTS at the end takes this address as the return address, and the processor
;          goes to TempRect in low memory. Inside Macintosh V-234 tells only that the menu does
;          not show an icon larger than 32 by 32.
;
; Name:  Apple, StandardMDEF.a:1854
; In:    D3.W  the baseline of the item without an icon
;        D4.W  item number
;        D5.W, D6.W  the left and right sides of the menu
;        A2.L  the text of the item
;        A3.L  menu handle, locked
;        A4.L  the 4 property bytes of the item
;        A6.L  frame of the MDEF, with -mdfInvert, MMENURECT and the sizes from GetSizes_MDEF
; Out:   D3.W  the baseline of the item. With an icon, this is lower by one half of D7
;        D7.W  the rows more that an item with an icon has. Without an icon, D7 does not change
; Uses:  D0-D3, D5-D7, A0-A2, and what ResErrProc and the grafProcs of the port change. It changes
;        TempRect
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1854-2319
;---------------------------------------------------------------------------------------------------
DrawTheItem:
        BSR.W     SaveCurrentColors_MDEF
        CMPI.B    #'-',1(A2)
        BEQ.W     DrawDash                      ; a line between items
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.S     DrawTheItem.DrawMark          ; no icon
        MOVE.B    itemIcon(A4),D0
        BEQ.S     DrawTheItem.DrawMark          ; no icon
        MOVEQ     #$24,D0                       ; the height of an item with an icon
        SUB.W     MFHeight(A6),D0
        MOVE.W    D0,D7                         ; D7 = the difference
        LSR.W     #1,D0
        ADD.W     D0,D3                         ; the text is in the middle, if MFHeight is not more than 36
        ; The mark. Its column is there also if the item has no mark.
DrawTheItem.DrawMark:
        MOVE.W    MWidMax(A6),D0
        BSR.W     TweakPos
        CMPI.B    #hMenuCmd,itemCmd(A4)
        BEQ.S     DrawTheItem.CHKDRAWICON       ; the mark byte is the number of the submenu
        TST.B     itemMark(A4)
        BEQ.S     DrawTheItem.CHKDRAWICON       ; no mark
        MOVE.W    D2,-(SP)
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.W    #mctRGB1,-mdfColorPart(A6)
        BSR.W     SetColors
        CLR.W     D0
        MOVE.B    itemMark(A4),D0
        MOVE.W    D0,-(SP)
        _DrawChar
        ; Draw the icon, resource 'cicn' or 'ICON' with the ID 256 + the icon byte, in a square of
        ; 32 points.
DrawTheItem.CHKDRAWICON:
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.W     DrawTheItem.DrawCmdChar       ; the icon byte is a script number
        TST.B     itemIcon(A4)
        BEQ.W     DrawTheItem.DrawCmdChar       ; no icon
        MOVEQ     #40,D0
        BSR.W     TweakPos
        LEA       TempRect,A0
        MOVE.L    A0,-(SP)                      ; for _PlotCIcon or _PlotIcon
        ; The top of the icon = the top of the item + 2.
        MOVE.W    D3,D1
        MOVE.W    D7,D0
        LSR.W     #1,D0
        SUB.W     D0,D1
        SUB.W     MAscent(A6),D1
        ADDQ.W    #2,D1
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D2,(A0)
        ADDQ.W    #3,(A0)+                      ; left
        MOVE.L    -4(A0),(A0)                   ; bottom and right start with the same values
        ADDI.W    #32,(A0)+
        ADDI.W    #32,(A0)
        SUBQ.W    #4,SP
        MOVE.W    #$100,D0
        MOVE.B    itemIcon(A4),D0
        MOVE.W    D0,-(SP)
        _GetCIcon
        MOVE.L    (SP)+,-mdfIcon(A6)
        BEQ.S     DrawTheItem.DoPlotIcon        ; no color icon, or no memory for it
        MOVEA.L   -mdfIcon(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    iconPMap+pmBounds(A0),D0      ; top and left
        MOVE.L    iconPMap+pmBounds+bottom(A0),D1 ; bottom and right
        SUB.W     D0,D1                         ; the width
        CMPI.W    #$20,D1
        BNE.S     DrawTheItem.wrongSize         ; see above
        SWAP      D0
        SWAP      D1
        SUB.W     D0,D1                         ; the height
        CMPI.W    #$20,D1
        BNE.S     DrawTheItem.wrongSize
        ; The icon has its own colors. With fewer than 4 bits for each pixel, its colors can come
        ; from the port, and the highlight exchanges black and white.
        CMPI.W    #4,-mdfDepth(A6)
        BLT.S     DrawTheItem.fewColors
        PEA       RGBBlack
        _RGBForeColor
        PEA       RGBWhite
        _RGBBackColor
        BRA.S     DrawTheItem.plot
DrawTheItem.fewColors:
        PEA       RGBBlack
        PEA       RGBWhite
        TST.W     -mdfInvert(A6)
        BNE.S     DrawTheItem.inverted
        _RGBBackColor
        _RGBForeColor
        BRA.S     DrawTheItem.plot
DrawTheItem.inverted:
        _RGBForeColor                           ; white
        _RGBBackColor                           ; black
DrawTheItem.plot:
        MOVE.L    -mdfIcon(A6),-(SP)
        _PlotCIcon
DrawTheItem.wrongSize:
        MOVE.L    -mdfIcon(A6),-(SP)
        _DisposCIcon
        BRA.S     DrawTheItem.DrawCmdChar
DrawTheItem.DoPlotIcon:
        CLR.L     -(SP)                         ; space for the handle
        MOVE.L    #'ICON',-(SP)
        MOVE.W    #$100,D0
        MOVE.B    itemIcon(A4),D0
        MOVE.W    D0,-(SP)
        _GetResource                            ; the handle stays on the stack for _PlotIcon
        MOVE.W    #mctRGB2,-mdfColorPart(A6)    ; the color of the text
        BSR.W     SetColors
        _PlotIcon
        ; The command key: at the right, or at the left for text from right to left.
DrawTheItem.DrawCmdChar:
        TST.B     itemCmd(A4)
        BEQ.S     DrawTheItem.DRAWITEXT         ; no command key
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BEQ.S     DrawTheItem.DRAWITEXT         ; not a key
        MOVE.W    #mctRGB3,-mdfColorPart(A6)
        BSR.W     SetColors
        MOVE.W    MWidMax(A6),D0
        ADD.W     D0,D0                         ; space for two characters
        SUB.W     D0,D6
        MOVE.W    D6,-(SP)
        TST.B     TESysJust+1
        BPL.S     DrawTheItem.drawkey           ; from left to right
        MOVE.W    D5,(SP)                       ; replace the position on the stack
        ADDQ.W    #2,(SP)
        ADD.W     D0,D5
        ADD.W     D0,D6                         ; put the right side back
DrawTheItem.drawkey:
        MOVE.W    D3,-(SP)                      ; vertical position
        _MoveTo
        CMPI.B    #hMenuCmd,itemCmd(A4)
        BNE.S     DrawTheItem.DoCmdKey
        BSR.W     BlitHierArrow                 ; the arrow of a submenu
        BRA.S     DrawTheItem.DRAWITEXT
DrawTheItem.DoCmdKey:
        MOVE.B    TESysJust+1,D1
        EXT.W     D1
        BNE.S     DrawTheItem.JustifiedCmd      ; not 0: the key comes before the symbol
        MOVE.W    #commandMark,-(SP)            ; the Command symbol
        _DrawChar
        CLR.W     D0
        MOVE.B    itemCmd(A4),D0                ; the key
        MOVE.W    D0,-(SP)
        _DrawChar
        BRA.S     DrawTheItem.DRAWITEXT
DrawTheItem.JustifiedCmd:
        CLR.W     D0
        MOVE.B    itemCmd(A4),D0
        MOVE.W    D0,-(SP)
        _DrawChar
        MOVE.W    #commandMark,-(SP)
        _DrawChar
        ; The text, in the style of the item.
DrawTheItem.DRAWITEXT:
        MOVE.W    #mctRGB2,-mdfColorPart(A6)
        BSR.W     SetColors
        CLR.W     D0
        MOVE.B    itemStyle(A4),D0
        MOVE.W    D0,-(SP)
        _TextFace
        CMPI.B    #scriptMenuCmd,itemCmd(A4)
        BNE.S     DrawTheItem.where
        BSR.W     SetScriptFont                 ; the font of the script
DrawTheItem.where:
        MOVE.B    TESysJust+1,D1
        EXT.W     D1
        BNE.S     DrawTheItem.DrawIntl          ; not left: _TextBox must align the text
        MOVE.W    D5,-(SP)
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.L    A2,-(SP)
        _DrawString
        BRA.S     DrawTheItem.plain
DrawTheItem.DrawIntl:
        LEA       TempRect,A0
        SUBQ.W    #1,D5                         ; Apple: "textBox indents by one" (StandardMDEF.a:2249)
        MOVE.W    D3,(A0)
        MOVE.W    MAscent(A6),D0
        SUB.W     D0,(A0)+                      ; top
        MOVE.W    D5,(A0)+                      ; left
        MOVE.W    D3,(A0)
        MOVE.W    MDescent(A6),D0
        ADD.W     D0,(A0)+                      ; bottom
        MOVE.W    D6,(A0)                       ; right
        MOVEQ     #0,D0
        MOVE.B    (A2)+,D0                      ; the length
        MOVE.L    A2,-(SP)                      ; the characters
        MOVE.L    D0,-(SP)
        PEA       TempRect
        MOVE.W    D1,-(SP)                      ; the alignment
        _TextBox
DrawTheItem.plain:
        CLR.L     -(SP)                         ; style 0 and font 0
        _TextFace
        _TextFont
        ; Make the item gray if it is not enabled.
        BSR.W     EnableTest
        BNE.S     DoneDrawItem                  ; enabled
        BSR.S     BitClearItem
DoneDrawItem:
        BSR.W     ResetPreviousColors_MDEF
        RTS

;---------------------------------------------------------------------------------------------------
; BitClearItem                                                                              $03220E
;
; Makes an item gray that DrawTheItem drew.
;
; A fault: the routine does not look for scriptMenuCmd. For an item with a script number, it takes
;          this number as an icon, and uses the height 36 and an old value of D7. Thus the gray area
;          has the wrong rows.
;
; Name:  Apple, StandardMDEF.a:2328
; In:    D3.W  the baseline of the item
;        D4.W  item number
;        D7.W  the rows more of an item with an icon
;        A3.L  menu handle
;        A4.L  the 4 property bytes of the item
;        A6.L  frame of the MDEF, with MMENURECT and the sizes from GetSizes_MDEF
; Out:   none. It changes TempRect
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2328-2355
;---------------------------------------------------------------------------------------------------
BitClearItem:
        MOVEM.L   D3/D7,-(SP)
        ; Go to the baseline of the subsequent item.
        TST.B     itemIcon(A4)
        BEQ.S     BitClearItem.add              ; no icon
        MOVE.W    D7,D0                         ; add the other half of the difference
        LSR.W     #1,D0
        SUB.W     D0,D7
        ADD.W     D7,D3
BitClearItem.add:
        ADD.W     MFHeight(A6),D3
        LEA       TempRect,A0
        MOVEA.L   MMENURECT(A6),A1              ; the left and right sides of the menu
        MOVE.L    (A1),(A0)
        MOVE.L    bottom(A1),bottom(A0)
        SUB.W     MAscent(A6),D3                ; the top of the subsequent item
        MOVE.W    D3,bottom(A0)
        TST.B     itemIcon(A4)
        BEQ.S     BitClearItem.noIcon
        SUBI.W    #$24,D3                       ; the height with an icon
        BRA.S     BitClearItem.top
BitClearItem.noIcon:
        SUB.W     MFHeight(A6),D3
BitClearItem.top:
        MOVE.W    D3,(A0)
        BSR.W     GrayRect
        MOVEM.L   (SP)+,D3/D7
        RTS

;---------------------------------------------------------------------------------------------------
; SetScriptFont                                                                             $032254
;
; Sets the font of the port to the system font of a script. If the result is negative, the font
; does not change.
;
; Name:  Apple, StandardMDEF.a:2365
; In:    A4.L  the 4 property bytes of the item. The icon byte is the script number
;        (A5).L  address of the QuickDraw globals, for DrawDash
;        A6.L  frame of the MDEF, with -mdfColorPart, MFHeight and MAscent, for DrawDash
; Out:   none
; Uses:  D0, A0, A1, and what the code of the Script Manager changes
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2365-2378
;---------------------------------------------------------------------------------------------------
SetScriptFont:
        CLR.L     -(SP)                         ; space for the result
        CLR.W     D0
        MOVE.B    itemIcon(A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    #smScriptSysFond,-(SP)
        MOVE.L    #-$7BFBFFF4,-(SP)             ; GetScript: 4 bytes of arguments, a result of 4 bytes, selector smGetScript
        _ScriptUtil
        MOVE.L    (SP)+,D0
        BLT.S     SetScriptFont.verbErr         ; an error
        MOVE.W    D0,-(SP)
        _TextFont
SetScriptFont.verbErr:
        RTS
DrawDash:
        ; DrawDash (Apple, StandardMDEF.a:1880) is the part of DrawTheItem for an item that starts
        ; with '-': a gray line in the middle of the first MFHeight rows. An item with an icon has
        ; 36 rows, and the line is there too. It goes back to DrawTheItem.
        MOVE.W    #mctRGB2,-mdfColorPart(A6)
        BSR.W     SetColors
        MOVEA.L   (A5),A0
        PEA       gray(A0)
        _PenPat
        MOVE.W    D3,-(SP)                      ; keep the baseline
        MOVE.W    D5,-(SP)                      ; horizontal position for _MoveTo
        MOVE.W    MFHeight(A6),D0
        LSR.W     #1,D0                         ; half of the height, from the top of the item
        SUB.W     MAscent(A6),D0
        ADD.W     D0,D3
        MOVE.W    D3,-(SP)
        _MoveTo
        MOVE.W    D6,-(SP)                      ; to the right side
        MOVE.W    D3,-(SP)
        _LineTo
        MOVE.W    (SP)+,D3                      ; the baseline
        _PenNormal
        BRA.W     DoneDrawItem

;---------------------------------------------------------------------------------------------------
; BlitHierArrow                                                                             $0322A6
;
; Draws the arrow of an item with a submenu, at the position of the pen. The arrow has 16 by 16
; dots, and the routine changes it to the height of a line.
;
; Name:  Apple, StandardMDEF.a:1784
; In:    the pen of the port, at the baseline
;        A6.L  frame of the MDEF, with the sizes from GetSizes_MDEF
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:1784-1799
;---------------------------------------------------------------------------------------------------
BlitHierArrow:
        MOVEM.L   D4/A3,-(SP)
        SUBQ.W    #4,SP                         ; space for the position
        MOVE.L    SP,-(SP)
        _GetPen
        MOVE.L    (SP)+,D4
        SWAP      D4                            ; vertical
        SUB.W     MAscent(A6),D4                ; from the baseline to the top of the line
        SWAP      D4
        MOVE.L    D4,-mdfArrowRect(A6)
        MOVE.L    D4,-mdfArrowRect+bottom(A6)
        MOVE.W    MFHeight(A6),D4
        ADD.W     D4,-mdfArrowRect+bottom(A6)
        ADD.W     D4,-mdfArrowRect+right(A6)
        ; Make a block with a BitMap record for the arrow. The code does not examine if there is
        ; memory.
        MOVE.W    #bitmapRec,D0
        _NewHandle
        _HLock
        MOVEA.L   (A0),A3
        MOVE.W    #2,rowBytes(A3)
        CLR.L     bounds(A3)
        MOVE.L    #$100010,bounds+bottom(A3)    ; 16 by 16
        LEA       HierArrow(PC),A1
        MOVE.L    A1,baseAddr(A3)               ; the dots are in the ROM
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        MOVE.L    A3,-(SP)                      ; source
        MOVE.L    A3,-(SP)                      ; mask: the same dots, thus the background stays
        PEA       portBits(A0)                  ; destination
        PEA       bounds(A3)
        PEA       bounds(A3)
        PEA       -mdfArrowRect(A6)
        _CopyMask
        MOVEA.L   A3,A0
        _RecoverHandle                          ; the handle from the address
        _DisposHandle
        MOVEM.L   (SP)+,D4/A3
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemRecord_MDEF                                                                        $03231A
;
; Finds an item in the data of a menu. After the menu title, each item has its text and then 4
; bytes: icon, command key, mark and style. A text with the length 0 ends the list. The Menu Manager
; has GetItemRecord for the same work. Its code is different.
;
; There is a fault after an item with 252 characters or more. The sum of 4 and the length is then
; more than 255, and the next MOVE.B keeps the high byte of D1. Thus the step from the next item is
; 256 bytes too long.
;
; Name:  Apple, StandardMDEF.a:2404 (GetItemRecord)
; In:    A0.L  menu record
;        D0.W  item number
; Out:   A0.L  text of the item, or 0 = no such item
;        A1.L  its 4 property bytes, or 0
;        Z flag  set = no such item
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2404-2461. That version also keeps the
;        address of the last item that it found
;---------------------------------------------------------------------------------------------------
GetItemRecord_MDEF:
        TST.W     D0
        BLE.S     GetItemRecord_MDEF.NOITEM     ; 0 and negative numbers are not items
        MOVEQ     #0,D1
        LEA       menuData(A0),A1
        MOVE.B    (A1)+,D1                      ; the length of the title
        ADDA.W    D1,A1                         ; A1 = the first item
GetItemRecord_MDEF.GETILOOP:
        SUBQ.W    #1,D0
        BEQ.S     GetItemRecord_MDEF.GOTITEM    ; this is the item
        MOVE.B    (A1)+,D1
        BEQ.S     GetItemRecord_MDEF.NOITEM     ; the end of the list
        ADDQ.W    #4,D1                         ; the text and 4 bytes
        ADDA.W    D1,A1
        BRA.S     GetItemRecord_MDEF.GETILOOP
GetItemRecord_MDEF.NOITEM:
        SUBA.L    A0,A0
        MOVEA.L   A0,A1
        MOVE.L    A0,D0                         ; sets the Z flag
        RTS
GetItemRecord_MDEF.GOTITEM:
        TST.B     (A1)
        BEQ.S     GetItemRecord_MDEF.NOITEM     ; the end of the list
        MOVEA.L   A1,A0                         ; the text
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1                         ; the properties. ADDA does not change the Z flag: it is clear from the length
        RTS

;---------------------------------------------------------------------------------------------------
; DoCalcMsg                                                                                 $03234A
;
; For message 2. It calculates menuWidth and menuHeight. The width is that of the widest item, and 4
; points more. The height is the sum of all items, but less than that of the screen without the menu
; bar, less 16 points. The height then includes each item that fits, also after one that does not,
; and the menu can scroll.
;
; The width of an item is the sum of its parts: the column of the mark, 40 points for an icon, and
; the text in its style. A command key or a submenu adds 2 * MWidMax + 8 points.
;
; A fault: for an item with a script number, the routine calculates the font number for the width
;          from the command byte. The script number is in the icon byte. The command byte is always
;          $1C, thus the routine always measures with font $7400. DrawTheItem gets the correct font
;          from the Script Manager. Apple's later version uses that font here too
;          (StandardMDEF.a:190-191).
;
; Name:  Apple, StandardMDEF.a:2605
; In:    A3.L  menu handle, locked
;        A6.L  frame of the MDEF
; Out:   menuWidth and menuHeight of the menu. Without items, they are 0
; Uses:  D0-D2, D5-D7, A0-A2, A4, and what ResErrProc and the grafProcs of the port change
; Apple: Toolbox/MenuMgr/StandardMDEF.a:2605-2733
;---------------------------------------------------------------------------------------------------
DoCalcMsg:
        SUBQ.W    #4,SP                         ; space for the port of the caller
        MOVE.L    SP,-(SP)                      ; _GetPort writes it there
        _GetPort
        MOVE.L    WMgrPort,-(SP)                ; the old port of the Window Manager, not the color port
        _SetPort
        CLR.W     -(SP)                         ; the system font
        _TextFont
        BSR.W     GetSizes_MDEF
        MOVEA.L   WMgrPort,A0
        MOVE.W    portRect+bottom(A0),D5        ; the height of the screen
        TST.W     ROM85
        BMI.S     DoCalcMsg.oldrom              ; a ROM of 64K does not have MBarHeight
        SUB.W     MBarHeight,D5
        BNE.S     DoCalcMsg.limit               ; always, if the screen is higher than the menu bar
DoCalcMsg.oldrom:
        SUBI.W    #20,D5
DoCalcMsg.limit:
        SUBI.W    #$10,D5                       ; a margin of 16 points
        ; D6 = the size of the menu: the height in the high word, the width in the low word.
        MOVEQ     #0,D6
        MOVEQ     #1,D0
        MOVEA.L   (A3),A0
        BSR.S     GetItemRecord_MDEF
        BEQ.W     DoCalcMsg.DoCalcDone1         ; no items: the size is 0
        MOVEA.L   A0,A4                         ; A4 = the text of the item
DoCalcMsg.CMLOOP:
        MOVEQ     #0,D7                         ; D7 = the width of this item
        MOVEA.L   (A3),A0
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        BEQ.W     DoCalcMsg.DoCalcDone          ; the end of the list
        LEA       1(A4,D0.W),A1                 ; its properties
        BSR.W     GetItemHeight
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BEQ.S     DoCalcMsg.height              ; a script number, not an icon
        TST.B     itemIcon(A1)
        BEQ.S     DoCalcMsg.height              ; no icon
        MOVEQ     #40,D7                        ; the width for an icon
        MOVEQ     #36,D0                        ; the height
DoCalcMsg.height:
        SWAP      D6                            ; the height goes into the low word
        ADD.W     D0,D6
        CMP.W     D5,D6
        BLT.S     DoCalcMsg.width               ; there is space for this item
        SUB.W     D0,D6                         ; no: the menu must scroll to show it
DoCalcMsg.width:
        SWAP      D6
        MOVE.W    MWidMax(A6),D1
        ADD.W     D1,D7                         ; the column of the mark
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BEQ.S     DoCalcMsg.textwidth           ; not a key
        TST.B     itemCmd(A1)
        BEQ.S     DoCalcMsg.textwidth           ; no command key
        ADD.W     D1,D7                         ; two characters
        ADD.W     D1,D7
        ADDQ.W    #8,D7                         ; and 8 points of space
DoCalcMsg.textwidth:
        MOVEQ     #0,D1
        MOVE.B    itemStyle(A1),D1              ; the style changes the width
        MOVE.W    D1,-(SP)
        _TextFace
        CMPI.B    #scriptMenuCmd,itemCmd(A1)
        BNE.S     DoCalcMsg.usualFont
        CLR.W     D0
        MOVE.B    itemCmd(A1),D0                ; always $1C: see above
        MULU.W    #$200,D0                      ; 512 font numbers for a script
        ADDI.W    #$3C00,D0
        MOVE.W    D0,-(SP)
        _TextFont
        CLR.W     -(SP)
        MOVE.L    A4,-(SP)
        _StringWidth
        CLR.W     -(SP)                         ; font 0 again
        _TextFont
        BRA.S     DoCalcMsg.add
DoCalcMsg.usualFont:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    A4,-(SP)
        _StringWidth
DoCalcMsg.add:
        ADD.W     (SP)+,D7
        CMP.W     D7,D6
        BGE.S     DoCalcMsg.CALCNEXT            ; not the widest item
        MOVE.W    D7,D6
DoCalcMsg.CALCNEXT:
        MOVEQ     #0,D0
        MOVE.B    (A4),D0
        LEA       5(A4,D0.W),A4                 ; the length byte, the text and 4 property bytes
        BRA.W     DoCalcMsg.CMLOOP
DoCalcMsg.DoCalcDone:
        ADDQ.W    #4,D6                         ; space at the right
DoCalcMsg.DoCalcDone1:
        MOVEA.L   (A3),A0
        MOVE.W    D6,menuWidth(A0)
        SWAP      D6                            ; the height
        MOVE.W    D6,menuHeight(A0)
        CLR.W     -(SP)
        _TextFace
        _SetPort                                ; the port of the caller, from the stack
        RTS

;---------------------------------------------------------------------------------------------------
; SaveCurrentColors_MDEF                                                                    $032432
;
; Keeps the 2 colors of the current port in the frame, and finds how many bits a pixel of its screen
; has. The MBDF has 2 routines for this.
;
; Name:  Apple, StandardMDEF.a:3087 (SaveCurrentColors)
; In:    A6.L  frame of the MDEF
; Out:   -mdfSaveFore(A6), -mdfSaveBack(A6)  the colors, 6 bytes each
;        -mdfDepth(A6).W  bits for each pixel
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:3087-3112
;---------------------------------------------------------------------------------------------------
SaveCurrentColors_MDEF:
        PEA       -mdfSaveFore(A6)
        PEA       -mdfSaveBack(A6)
        _GetBackColor
        _GetForeColor
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   (SP)+,A0
        SUBQ.W    #4,SP                         ; space for the result
        PEA       portRect(A0)
        _GetMaxDevice                           ; the active screen with the most bits that this port touches
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A1
        MOVEA.L   (A1),A1
        MOVE.W    pmPixelSize(A1),-mdfDepth(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; ResetPreviousColors_MDEF                                                                  $032460
;
; Puts the 2 colors of the port back to those that SaveCurrentColors_MDEF kept.
;
; Name:  Apple, StandardMDEF.a:3122 (ResetPreviousColors)
; In:    -mdfSaveFore(A6), -mdfSaveBack(A6)  the colors
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:3122-3143
;---------------------------------------------------------------------------------------------------
ResetPreviousColors_MDEF:
        PEA       -mdfSaveFore(A6)
        PEA       -mdfSaveBack(A6)
        _RGBBackColor
        _RGBForeColor
        RTS

;---------------------------------------------------------------------------------------------------
; SetColors                                                                                 $03246E
;
; Sets the colors of the port for a part of an item. The colors come from the color table of the
; menus. The routine looks for the entry of the item, then for that of the menu title, and then for
; that of the menu bar. Without an entry, or on a screen with 1 bit for each pixel, it uses black on
; white:
;
;     entry     foreground                      background
;     item      mark, text or key, as selected  mctRGB4
;     title     mctRGB3                         mctRGB4
;     menu bar  mctRGB3                         mctRGB2
;
; For an item with the highlight, all parts have the color of the text. This color and the
; background change places.
;
; Name:  Apple, StandardMDEF.a:3154
; In:    A3.L  menu handle
;        D4.W  item number. A number without an entry, such as -1, selects the colors of the menu
;        -mdfColorPart(A6).W  mctRGB1, mctRGB2 or mctRGB3
;        -mdfInvert(A6).W  not 0 = with the highlight
;        -mdfDepth(A6).W  bits for each pixel
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/StandardMDEF.a:3154-3236
; Doc:   Inside Macintosh V-233 and V-234, the entries of the color table
;---------------------------------------------------------------------------------------------------
SetColors:
        CMPI.W    #2,-mdfDepth(A6)
        BLT.S     SetColors.SetDefault          ; 1 bit for each pixel
        TST.W     -mdfInvert(A6)
        BEQ.S     SetColors.find
        MOVE.W    #mctRGB2,-mdfColorPart(A6)    ; the background must be one color for all parts
SetColors.find:
        SUBQ.W    #4,SP                         ; space for the result
        MOVEA.L   (A3),A0
        MOVE.W    menuID(A0),-(SP)
        MOVE.W    D4,-(SP)
        _GetMCEntry
        MOVE.L    (SP)+,D1
        BEQ.S     SetColors.TryTitleEntry       ; no entry for this item
        MOVEA.L   D1,A0
        MOVE.W    -mdfColorPart(A6),D0
        PEA       0(A0,D0.W)
        PEA       mctRGB4(A0)
        BRA.S     SetColors.DoTheSet
SetColors.TryTitleEntry:
        SUBQ.W    #4,SP
        MOVEA.L   (A3),A0
        MOVE.W    menuID(A0),-(SP)
        CLR.W     -(SP)                         ; item 0: the title
        _GetMCEntry
        MOVE.L    (SP)+,D1
        BEQ.S     SetColors.TryMenuBarEntry     ; no entry for this title
        MOVEA.L   D1,A0
        MOVE.W    #mctRGB3,D0                   ; the default for the items
        PEA       0(A0,D0.W)
        PEA       mctRGB4(A0)
        BRA.S     SetColors.DoTheSet
SetColors.TryMenuBarEntry:
        SUBQ.W    #4,SP
        CLR.L     -(SP)                         ; menu 0, item 0: the entry of the menu bar
        _GetMCEntry
        MOVE.L    (SP)+,D1
        BEQ.S     SetColors.SetDefault          ; no entry
        MOVEA.L   D1,A0
        MOVE.W    #mctRGB3,D0
        PEA       0(A0,D0.W)
        PEA       mctRGB2(A0)
        BRA.S     SetColors.DoTheSet
SetColors.SetDefault:
        PEA       RGBBlack
        PEA       RGBWhite
        ; The stack has the addresses of the foreground color and the background color.
SetColors.DoTheSet:
        TST.W     -mdfInvert(A6)
        BEQ.S     SetColors.usual
        _RGBForeColor                           ; the background color
        _RGBBackColor                           ; the foreground color
        BRA.S     SetColors.SetColorsDone
SetColors.usual:
        _RGBBackColor
        _RGBForeColor
SetColors.SetColorsDone:
        RTS
HierArrow:
        ; The arrow of an item with a submenu, 16 by 16 dots.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0020                         ; ..........#.....
        DC.W      $0030                         ; ..........##....
        DC.W      $0038                         ; ..........###...
        DC.W      $003C                         ; ..........####..
        DC.W      $003E                         ; ..........#####.
        DC.W      $003F                         ; ..........######
        DC.W      $003E                         ; ..........#####.
        DC.W      $003C                         ; ..........####..
        DC.W      $0038                         ; ..........###...
        DC.W      $0030                         ; ..........##....
        DC.W      $0020                         ; ..........#.....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
DownArrow_MDEF0:
        ; The arrow for more items below.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $7FF0                         ; .###########....
        DC.W      $3FE0                         ; ..#########.....
        DC.W      $1FC0                         ; ...#######......
        DC.W      $0F80                         ; ....#####.......
        DC.W      $0700                         ; .....###........
        DC.W      $0200                         ; ......#.........
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
UpArrow_MDEF0:
        ; The arrow for more items above.
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0200                         ; ......#.........
        DC.W      $0700                         ; .....###........
        DC.W      $0F80                         ; ....#####.......
        DC.W      $1FC0                         ; ...#######......
        DC.W      $3FE0                         ; ..#########.....
        DC.W      $7FF0                         ; .###########....
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      $0000                         ; ................
        DC.W      0                             ; no code reads this word
