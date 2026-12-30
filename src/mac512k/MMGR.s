; MMGR.s
; Menu Manager
; $00C764-$00D19A
;
; The traps that keep a program's menus, track a selection, and change
; the items. PlotIcon, at the end, draws one icon. This ROM draws the
; menu bar, the menu frame and the shadow itself. The MDEF draws the
; items, hits them, and measures the menu.
;
; THE LIST. MenuList is a handle to 102 bytes, room for 16 menus:
;
;     0      lastMenu. The offset of the last entry. 0 means none
;     2      lastRight. The right edge of the last title. It starts at 10
;     4      a word this ROM leaves 0
;     6      the entries, 6 bytes each. menuoH is the handle. menuLeft
;            is the left edge of the title
;
; An entry offset of 6 is the first menu. InsertMenu does nothing once
; lastMenu is $60.
;
; THE MENU. One relocatable block:
;
;     0      menuID. A negative ID belongs to a desk accessory
;     2      menuWidth
;     4      menuHeight
;     6      menuDefHandle, the MDEF
;     $A     menuEnable. Bit 0 is the whole menu. Bits 1 to 31 are the items
;     $E     menuData. The title, the items, and a final zero byte
;
; An item is a Pascal string and then four bytes: icon, Command key, mark
; and style. RETURNS_16 walks the title and the earlier items to find one.
; AppendMenu reads metacharacters out of the bytes of an ADDQ that is
; never executed.
;
; THE MDEF. Message 0 draws the items, message 1 (mChooseMsg) hits them,
; and message 2 (mSizeMsg) stores the width and the height. The handle is
; loaded and locked for the call, then unlocked. An open menu keeps the
; pixels it covers in SavedHandle.
;
; MenuFlash is how many times a chosen item flashes. TheMenu is the menu
; whose title stays inverted. MBarHook runs before a menu opens, and
; MenuHook runs once around the select loop. A negative MBarEnable, or a
; negative menu ID, means SystemMenu owns the selection.
;
; Doc:   Inside Macintosh Vol I, The Menu Manager
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
; InitMenus                                                                                 $00C764
;
; Builds the empty menu list and the globals, then draws the bar.
; MenuFlash comes from bits 2 and 3 of PCDeskPat, so it starts at 0,
; 1, 2 or 3. MBarEnable, MBarHook and MenuHook start clear.
;
; In:    none
; Out:   MenuList, MenuFlash, MBarEnable, TheMenu, MBarHook, MenuHook
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, InitMenus
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
InitMenus:
        BSR.S     INITMENUS_NEWLIST                 ; 102 bytes: header plus 16 entries
        MOVE.L    A0,MenuList                       ; MenuList
        MOVEQ     #12,D0                            ; bits 2 and 3
        AND.B     PCDeskPat,D0                      ; of PCDeskPat
        LSR.W     #2,D0
        MOVE.W    D0,MenuFlash                      ; MenuFlash is 0, 1, 2 or 3
        CLR.W     MBarEnable                        ; the bar is not owned by the system
        CLR.L     MBarHook                          ; no menu-bar hook
        CLR.L     MenuHook                          ; no per-loop hook
        _ClearMenuBar
        _DrawMenuBar
        RTS
;---------------------------------------------------------------------------------------------------
; INITMENUS_NEWLIST                                                                         $00C788
;
; Allocates the menu list and fills it. ClearMenuBar enters below the
; allocation and fills the list MenuList already has.
;
; The block is 102 bytes. The header is lastMenu, lastRight and one
; word that stays 0. Sixteen entries of 6 bytes follow. lastMenu
; starts at 0 and lastRight starts at 10.
;
; In:    none. ClearMenuBar passes the existing handle in A0
; Out:   A0.L  the handle, from NewHandle
; Uses:  D0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
INITMENUS_NEWLIST:
        MOVEQ     #102,D0                           ; the list is 102 bytes
        _NewHandle
CALCMBHEIGHT_EMPTY_2:
        MOVEA.L   (A0),A1
        CLR.W     (A1)+                             ; lastMenu = 0, no entries
        MOVE.W    #$000A,(A1)+                      ; lastRight = 10, the left margin
        CLR.W     (A1)+                             ; the third header word stays 0
        MOVEQ     #23,D0                            ; 24 longs, the 96 bytes of entries
CALCMBHEIGHT_LOOP:
        CLR.L     (A1)+
        DBF       D0,CALCMBHEIGHT_LOOP
        RTS
;---------------------------------------------------------------------------------------------------
; ClearMenuBar                                                                              $00C7A0
;
; PROCEDURE ClearMenuBar. Empties the menu list and clears TheMenu.
; The handle is the same one.
;
; In:    none
; Out:   MenuList emptied, TheMenu = 0
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, ClearMenuBar
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
ClearMenuBar:
        MOVEA.L   MenuList,A0
        BSR.S     CALCMBHEIGHT_EMPTY_2
        CLR.W     TheMenu                           ; TheMenu = 0
        RTS
;---------------------------------------------------------------------------------------------------
; InsertMenu                                                                                $00C7AC
;
; PROCEDURE InsertMenu (theMenu: MenuHandle; beforeID: INTEGER).
; Puts the menu in the list in front of beforeID. beforeID 0, or an
; ID that is not in the list, appends it. A menu whose ID is already
; in the list is left out. A list whose lastMenu is already $60
; (16 menus) is left unchanged.
;
; The title is measured in the system font, plain. Its entry is 6
; bytes: the handle, then the left edge. The width is the string
; width plus 13. Later titles move right by that width, and lastRight
; grows by it.
;
; In:    4(SP).W  beforeID, then the menu handle
; Out:   the menu list. Both arguments are removed
; Uses:  D0-D3, A0-A4
; Doc:   Inside Macintosh Vol I, The Menu Manager, InsertMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
InsertMenu:
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   MenuList,A3
        MOVEA.L   (A3),A3
        CMPI.W    #$0060,(A3)                       ; 16 menus fill the list: last offset is $60
        BGE.S     INSERTMENU_CONT_CONT
        MOVEA.L   $1A(SP),A4
        MOVEA.L   (A4),A2
        MOVE.W    (A2),D1                           ; menuID
        BSR.S     INSERTMENU_CONT_2                 ; reject a menu that is already in the list
        BNE.S     INSERTMENU_CONT_CONT
        JSR       GetSetWPort(PC)
        CLR.L     -(SP)                             ; one long is font 0 and face 0
        _TextFont                                   ; system font
        _TextFace                                   ; plain
        CLR.W     -(SP)
        PEA       menuData(A2)                      ; the title
        _StringWidth
        MOVEQ     #13,D3                            ; title width plus 13 pixels of space
        ADD.W     (SP)+,D3
        MOVE.W    $18(SP),D1                        ; beforeID. 0, or an unknown ID, appends
        BSR.S     INSERTMENU_CONT_2
        BNE.S     CALCMBHEIGHT_LOOP_NO
        MOVE.W    (A3),D0
        ADDQ.W    #6,D0
        MOVE.W    lastRight(A3),D1
        BRA.S     INSERTMENU_CONT
CALCMBHEIGHT_LOOP_NO:
        MOVE.W    menuLeft(A3,D0.W),D1              ; the left edge of the menu this one goes before
        MOVE.W    (A3),D2
INSERTMENU_NO:
        MOVE.L    menuoH(A3,D2.W),menuoH+menu2Size(A3,D2.W)  ; slide the later entries up by one slot
        MOVE.W    menuLeft(A3,D2.W),menuLeft+menu2Size(A3,D2.W)
        ADD.W     D3,menuLeft+menu2Size(A3,D2.W)    ; their titles move right by the new width
        SUBQ.W    #6,D2
        CMP.W     D0,D2
        BGE.S     INSERTMENU_NO
INSERTMENU_CONT:
        ADD.W     D3,lastRight(A3)                  ; the bar grows by the new title
        MOVE.L    A4,menuoH(A3,D0.W)                ; the handle
        MOVE.W    D1,menuLeft(A3,D0.W)              ; its left edge
        ADDQ.W    #6,(A3)                           ; lastMenu advances by one entry
        JSR       RestorePort(PC)
INSERTMENU_CONT_CONT:
        MOVEM.L   (SP)+,D3-D4/A2-A4
;---------------------------------------------------------------------------------------------------
; INSERTMENU_CONT_EXIT                                                                      $00C822
;
; Drops 6 bytes of arguments and returns through the saved address.
;
; In:    the return address on the stack, then 6 bytes
; Out:   those 6 bytes are gone
; Uses:  A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
INSERTMENU_CONT_EXIT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                             ; pop the return, drop 6 bytes, and return
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; INSERTMENU_CONT_2                                                                         $00C828
;
; Finds the menu whose ID is D1. ID 0 is not found.
;
; In:    D1.W  the menu ID
; Out:   D0.W  the entry offset, or 0. Z is set when it is missing
;        D2.W  the same offset
; Uses:  A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
INSERTMENU_CONT_2:
        TST.W     D1                                ; ID 0 is not a menu
        BEQ.S     INSERTMENU_EMPTY
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1),D2
        BEQ.S     INSERTMENU_EMPTY
INSERTMENU_CONT_3:
        MOVE.L    menuoH(A1,D2.W),D0                ; the handle at this entry
        BEQ.S     INSERTMENU_SKIP_2
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D1                           ; compare menuID
        BEQ.S     INSERTMENU_FOUND_2
INSERTMENU_SKIP_2:
        SUBQ.W    #6,D2
        BNE.S     INSERTMENU_CONT_3
INSERTMENU_EMPTY:
        MOVEQ     #0,D2                             ; not found
INSERTMENU_FOUND_2:
        MOVE.W    D2,D0
        RTS
;---------------------------------------------------------------------------------------------------
; DeleteMenu                                                                                $00C84E
;
; PROCEDURE DeleteMenu (menuID: INTEGER). Takes that menu out of the
; list. The menu handle is not disposed. A missing ID does nothing.
;
; The titles after it move left by its width. Removing the last title
; sets lastRight to the left edge that title had.
;
; In:    4(SP).W  the menu ID
; Out:   the menu list. The argument is removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, DeleteMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DeleteMenu:
        MOVE.W    4(SP),D1
        BSR.S     INSERTMENU_CONT_2
        BEQ.S     DELETEMENU_EXIT
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        CMP.W     (A1),D0                           ; this is the last entry
        BNE.S     INSERTMENU_CONT_3_NO
        MOVE.W    menuLeft(A1,D0.W),lastRight(A1)   ; the bar now ends where this title started
        BRA.S     DELETEMENU_NO_2_CONT
INSERTMENU_CONT_3_NO:
        MOVE.W    menuLeft+menu2Size(A1,D0.W),D2    ; the width of this title
        SUB.W     menuLeft(A1,D0.W),D2
        SUB.W     D2,lastRight(A1)
DELETEMENU_NO_2:
        MOVE.L    menuoH+menu2Size(A1,D0.W),menuoH(A1,D0.W)  ; slide the later entries down
        MOVE.W    menuLeft+menu2Size(A1,D0.W),menuLeft(A1,D0.W)
        SUB.W     D2,menuLeft(A1,D0.W)
        ADDQ.W    #6,D0
        CMP.W     (A1),D0
        BLE.S     DELETEMENU_NO_2
DELETEMENU_NO_2_CONT:
        SUBQ.W    #6,(A1)                           ; one fewer menu
DELETEMENU_EXIT:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; DELETEMENU_CONT_2                                                                         $00C892
;
; Writes the title's rectangle into Scratch8. A1 is the menu list and
; D0 is the entry offset. The rect runs from menuLeft-1 to the next
; title's left plus 4, or to lastRight+4 for the last title. Top is 1
; and bottom is 19.
;
; In:    A1.L  the menu list. D0.W  the entry
; Out:   Scratch8  the rectangle
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DELETEMENU_CONT_2:
        LEA       Scratch8,A0
        MOVE.W    #1,(A0)+                          ; top = 1
        MOVE.W    menuLeft(A1,D0.W),(A0)            ; the title's menuLeft
        SUBQ.W    #1,(A0)+                          ; one pixel to the left of it
        MOVE.W    #$0013,(A0)+                      ; bottom = 19
        CMP.W     (A1),D0
        BEQ.S     DELETEMENU_LASTRIGHT
        ADDQ.W    #6,D0
        MOVE.W    menuLeft(A1,D0.W),(A0)
        BRA.S     DELETEMENU_SETRIGHT
DELETEMENU_LASTRIGHT:
        MOVE.W    lastRight(A1),(A0)                ; the last title runs to lastRight
DELETEMENU_SETRIGHT:
        ADDQ.W    #4,(A0)                           ; the rect is 4 pixels wider on the right
        RTS
;---------------------------------------------------------------------------------------------------
; DELETEMENU_CONT_4                                                                         $00C8B8
;
; Erases the menu bar and draws the line under it. InitWindows calls
; this for the empty bar, and DrawMenuBar calls it before the titles.
; A3 comes back as the Window Manager port. The clip is (0, 0, screen
; width, 20). The round rect uses a 16 by 16 oval. The line is y = 19.
;
; In:    none
; Out:   A3.L  WMgrPort, with the bar as its clip
; Uses:  D0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DELETEMENU_CONT_4:
        MOVEA.L   WMgrPort,A3
        MOVE.L    clipRgn(A3),-(SP)                 ; clip to the menu bar, top 0
        CLR.L     -(SP)
        MOVE.W    portRect+right(A3),-(SP)
        MOVE.W    #$0014,-(SP)                      ; bottom = 20
        _SetRecRgn
        PEA       portRect(A3)
        MOVE.L    #$100010,-(SP)                    ; oval 16 by 16, the screen corners
        _EraseRoundRect
        MOVE.W    portRect+right(A3),-(SP)
        MOVEQ     #19,D0                            ; v = 19. The same word is the h of LineTo
        MOVE.W    D0,-(SP)
        SWAP      D0                                ; MoveTo(0, 19), the line under the bar
        MOVE.L    D0,-(SP)
DELETEMENU_CONT_4_CONT:
        _MoveTo
        _LineTo
        RTS
;---------------------------------------------------------------------------------------------------
; DrawMenuBar                                                                               $00C8EA
;
; PROCEDURE DrawMenuBar. Erases the bar, draws each title, grays the
; disabled ones, and inverts TheMenu if that menu is enabled.
;
; In:    none
; Out:   the bar. The caller's port is restored
; Uses:  D0-D5, A0-A4
; Doc:   Inside Macintosh Vol I, The Menu Manager, DrawMenuBar
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DrawMenuBar:
        MOVEM.L   D3-D5/A3-A4,-(SP)
        JSR       GetSetWPort(PC)
        BSR.S     DELETEMENU_CONT_4
        JSR       FullClip(PC)
        MOVEQ     #6,D3
        MOVEA.L   MenuList,A3
        MOVEA.L   (A3),A3
        TST.W     (A3)
        BEQ.S     DRAWMENUBAR_DONE
DRAWMENUBAR_NEXT:
        MOVE.W    menuLeft(A3,D3.W),-(SP)           ; h = menuLeft + 8
        ADDQ.W    #8,(SP)
        MOVE.W    #$000E,-(SP)                      ; v = 14
        _MoveTo
        MOVE.W    D3,D5
        BSR.W     DISABLEITEM_NEXT                  ; D5 is the entry offset
        MOVEA.L   A0,A4
        PEA       menuData(A4)                      ; the title
        _DrawString
        BTST.B    #0,menuEnable+3(A4)               ; bit 0 set: the whole menu is enabled
        BEQ.S     DRAWMENUBAR_CONT
        MOVE.W    TheMenu,D0                        ; an enabled menu that is TheMenu is inverted
        CMP.W     (A4),D0
        BNE.S     DRAWMENUBAR_NEXT_2
        MOVE.W    D3,D0
        BSR.W     DISABLEITEM_CONT_5
        BRA.S     DRAWMENUBAR_NEXT_2
DRAWMENUBAR_CONT:
        MOVE.W    D3,D0
        MOVEA.L   A3,A1                             ; disabled: gray the title instead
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
;---------------------------------------------------------------------------------------------------
; DRAWMENUBAR_CONT_2                                                                        $00C950
;
; Paints the title rectangle in Scratch8 with the gray pattern, in
; patBic. That is the disabled title.
;
; In:    Scratch8  the title rectangle
; Out:   the title, grayed. The pen is normal again
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DRAWMENUBAR_CONT_2:
        MOVE.W    #$000B,-(SP)                      ; patBic
        _PenMode
        PEA       DRAGPATTERN_SRC(PC)               ; the gray pattern
        _PenPat
        PEA       Scratch8
        _PaintRect
        _PenNormal
        RTS
;---------------------------------------------------------------------------------------------------
; HiliteMenu                                                                                $00C966
;
; PROCEDURE HiliteMenu (menuID: INTEGER). Inverts the old title off
; and the new title on, and stores the ID in TheMenu. The same ID
; again changes nothing. An ID of 0 clears the hilite.
;
; In:    4(SP).W  the menu ID, under the saved D4
; Out:   TheMenu. The argument is removed
; Uses:  D0, D1, D4, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, HiliteMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
HiliteMenu:
        MOVE.L    D4,-(SP)
        JSR       GetSetWPort(PC)
        BSR.W     FullClip
        MOVE.W    TheMenu,D1
        CMP.W     8(SP),D1                          ; already the hilited menu
        BEQ.S     DRAWMENUBAR_CONT_2_OK
        BSR.S     DISABLEITEM_CONT_4                ; invert the old title off
        MOVE.W    8(SP),D1
        MOVE.W    D1,TheMenu                        ; TheMenu = the new ID
        BSR.S     DISABLEITEM_CONT_4                ; invert the new title on
DRAWMENUBAR_CONT_2_OK:
        JSR       RestorePort(PC)
        MOVE.L    (SP)+,D4
        BRA.W     DELETEMENU_EXIT
;---------------------------------------------------------------------------------------------------
; EnableItem                                                                                $00C990
;
; PROCEDURE EnableItem (theMenu: MenuHandle; item: INTEGER). Sets that
; bit of menuEnable. Item 0 is the whole menu.
;
; In:    4(SP).W  the item, then the menu handle
; Out:   menuEnable. Both arguments are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, The Menu Manager, EnableItem
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
EnableItem:
        BSR.S     ENABLEITEM_CONT
        BSET.B    D0,D1                             ; set the item's enable bit
DRAWMENUBAR_CONT_2_EXIT:
        MOVE.L    D1,menuEnable(A0)
        BRA.W     INSERTMENU_CONT_EXIT
;---------------------------------------------------------------------------------------------------
; ENABLEITEM_CONT                                                                           $00C99C
;
; Loads the menu and its enable mask for EnableItem and DisableItem.
;
; In:    8(SP).W  the item, $A(SP).L  the menu, counting this call
; Out:   A0.L  the menu. D0.W  the item. D1.L  menuEnable
; Uses:  none beyond Out
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
ENABLEITEM_CONT:
        MOVEA.L   $A(SP),A0                         ; the menu handle
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0                          ; the item. 0 is the whole menu
        MOVE.L    menuEnable(A0),D1                 ; menuEnable
        RTS
;---------------------------------------------------------------------------------------------------
; DisableItem                                                                               $00C9AC
;
; PROCEDURE DisableItem (theMenu: MenuHandle; item: INTEGER). Clears
; that bit of menuEnable. Item 0 is the whole menu.
;
; In:    4(SP).W  the item, then the menu handle
; Out:   menuEnable. Both arguments are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, The Menu Manager, DisableItem
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DisableItem:
        BSR.S     ENABLEITEM_CONT
        BCLR.B    D0,D1                             ; clear the item's enable bit
        BRA.S     DRAWMENUBAR_CONT_2_EXIT
;---------------------------------------------------------------------------------------------------
; DISABLEITEM_NEXT                                                                          $00C9B2
;
; The menu at entry offset D5.
;
; In:    D5.W  the entry offset
; Out:   A0.L  the menu. A1.L  its handle
; Uses:  none beyond Out
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DISABLEITEM_NEXT:
        MOVEA.L   MenuList,A0
        MOVEA.L   (A0),A0
        MOVEA.L   menuoH(A0,D5.W),A1                ; the handle at entry D5
        MOVEA.L   (A1),A0                           ; A0 = the menu, A1 = its handle
DISABLEITEM_EXIT:
        RTS
;---------------------------------------------------------------------------------------------------
; DISABLEITEM_CONT_4                                                                        $00C9C0
;
; Inverts the title of menu ID D1. A missing ID, offset 0, or an odd
; offset does nothing. The title rectangle is built by
; DELETEMENU_CONT_2.
;
; In:    D1.W  the menu ID
; Out:   the title, inverted when the ID is in the list
; Uses:  D0, D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DISABLEITEM_CONT_4:
        BSR.W     INSERTMENU_CONT_2                 ; D1 is a menu ID
        BEQ.S     DISABLEITEM_EXIT
DISABLEITEM_CONT_5:
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        CMP.W     (A1),D0
        BGT.S     DISABLEITEM_SKIP                  ; not an entry in this list
        ANDI.W    #$FFFE,D0                         ; an odd value, or offset 0, is not a title
        BEQ.S     DISABLEITEM_SKIP
        BSR.W     DELETEMENU_CONT_2
        PEA       Scratch8
        _InverRect                                  ; InverRect of the title
DISABLEITEM_SKIP:
        RTS
;---------------------------------------------------------------------------------------------------
; MenuSelect                                                                                $00C9E2
;
; FUNCTION MenuSelect (startPt: Point): LONGINT. Tracks the mouse
; until the button comes up and returns the menu ID in the high word
; and the item in the low word. The result is 0 when nothing was
; chosen. The work is done in the Window Manager port.
;
; The first long pushed is both the argument of HiliteMenu(0) and the
; result word of WaitMouseUp. While the button is down the loop picks
; the title under the mouse, or the item in the open menu. A new title
; closes the old menu. MBarHook is called with the menu rectangle
; before the menu opens; a nonzero result stops the track and returns
; that menu with item 0. MenuHook is called once each time around.
;
; On the way out, a chosen item is flashed MenuFlash times. A negative
; menu ID, or a negative MBarEnable, is given to SystemMenu and the
; result becomes 0. TheMenu keeps the ID when the program gets it.
;
; In:    8(A6).L  the start point
; Out:   $C(A6).L  menu ID and item. The point is removed
; Uses:  D0-D7, A0-A4, and the MDEF, MBarHook and MenuHook
; Doc:   Inside Macintosh Vol I, The Menu Manager, MenuSelect
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MenuSelect:
        LINK.W    A6,#-$20
        MOVEM.L   D3-D7/A3,-(SP)
        CLR.L     -(SP)                             ; four zero bytes: HiliteMenu's word, then WaitMouseUp's word
        _HiliteMenu                                 ; HiliteMenu(0) leaves the result word of WaitMouseUp
        CLR.L     $C(A6)                            ; menu ID and item, both 0
        _WaitMouseUp
        TST.B     (SP)+                             ; the high byte of the boolean
        BEQ.W     MENUSELECT_EXIT_2
        PEA       -$20(A6)
        _GetPort
        MOVE.L    WMgrPort,-(SP)                    ; draw into the Window Manager port
        _SetPort
        BSR.W     FullClip
        CLR.W     D4                                ; D4 = the open menu's entry, 0 = none
        MOVE.L    8(A6),D3                          ; D3 = the mouse, v in the high word
        BRA.S     MENUSELECT_LOOP_2
MENUSELECT_LOOP:
        CMPI.L    #$140000,D3                       ; v >= 20: below the bar, so test the open menu
        BGE.W     MENUSELECT_SKIP
MENUSELECT_LOOP_2:
        CLR.W     D5
        MOVEA.L   MenuList,A0
        MOVEA.L   (A0),A0
        CMP.W     lastRight(A0),D3                  ; past the last title
        BGE.S     MENUSELECT_FOUND
        MOVE.W    (A0),D5
MENUSELECT_CONT:
        CMP.W     menuLeft(A0,D5.W),D3              ; search titles from the right
        BGT.S     MENUSELECT_FOUND
        SUBQ.W    #6,D5
        BNE.S     MENUSELECT_CONT
MENUSELECT_FOUND:
        MOVE.W    menuLeft(A0,D5.W),D6              ; D6 = that title's left edge
        CMP.W     D5,D4
        BEQ.S     MENUSELECT_SKIP
        TST.W     D4
        BEQ.S     MENUSELECT_NO
        BSR.W     MENUSELECT_CONT_3                 ; close the menu that was open
        MOVE.W    D4,D0
        BSR.W     DISABLEITEM_CONT_5                ; and unhilite its title
MENUSELECT_NO:
        MOVE.W    D5,D4
        CLR.W     $C(A6)                            ; clear the result before the new menu is stored
        TST.W     D5
        BEQ.S     MENUSELECT_SKIP_2
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    (A0),$C(A6)                       ; result menu ID
        CLR.W     $E(A6)                            ; no item yet
        MOVEA.L   WMgrPort,A1
        MOVE.W    D6,D0
        ADD.W     menuWidth(A0),D0                  ; left + width + 8
        ADDQ.W    #8,D0
        CMP.W     portRect+right(A1),D0             ; keep the menu on the screen
        BLE.S     MENUSELECT_OK_2
        MOVE.W    portRect+right(A1),D6
        SUBQ.W    #8,D6
        SUB.W     menuWidth(A0),D6
MENUSELECT_OK_2:
        LEA       -$1C(A6),A1
        MOVEQ     #20,D0                            ; top = 20, just under the bar
        MOVE.W    D0,(A1)+
        MOVE.W    D6,(A1)+
        ADD.W     menuHeight(A0),D0                 ; bottom = 20 + menuHeight
        MOVE.W    D0,(A1)+
        ADD.W     menuWidth(A0),D6                  ; right = left + menuWidth
        MOVE.W    D6,(A1)+
        MOVE.W    D5,D0
        BSR.W     DISABLEITEM_CONT_5                ; hilite the new title
        MOVE.L    MBarHook,D0                       ; MBarHook may claim the menu
        BEQ.S     MENUSELECT_NO_2
        MOVEA.L   D0,A0
        PEA       -$1C(A6)                          ; the menu rectangle
        JSR       (A0)
        TST.W     D0
        BNE.S     MENUSELECT_NO_7                   ; nonzero: stop, and return this menu with item 0
MENUSELECT_NO_2:
        BSR.W     MENUSELECT_CONT_5
MENUSELECT_SKIP:
        TST.W     D5
MENUSELECT_SKIP_2:
        BEQ.S     MENUSELECT_GETMOUSE
        PEA       -$1C(A6)
        _ClipRect
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    #1,-(SP)                          ; mChooseMsg
        MOVE.L    A1,-(SP)
        PEA       -$1C(A6)
        MOVE.L    D3,-(SP)
        PEA       $E(A6)                            ; VAR item, the low word of the result
        BSR.W     MENUSELECT_CONT_8
        JSR       (A0)
        BSR.W     MENUSELECT_CONT_9
        BSR.W     FullClip
MENUSELECT_GETMOUSE:
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP)+,D3
        MOVE.L    MenuHook,D0                       ; MenuHook, once around the loop
        BEQ.S     MENUSELECT_WAIT
        MOVEA.L   D0,A0
        JSR       (A0)
MENUSELECT_WAIT:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.W     MENUSELECT_LOOP                   ; still down: around again
        TST.W     D5
        BEQ.S     MENUSELECT_NO_6
        BSR.W     MENUSELECT_CONT_11                ; flash the chosen item, then close the menu
        BSR.S     MENUSELECT_CONT_3
MENUSELECT_NO_6:
        TST.W     $E(A6)                            ; no item: drop the menu ID too
        BNE.S     MENUSELECT_EXIT
        CLR.W     $C(A6)
        MOVE.W    D5,D0
        BSR.W     DISABLEITEM_CONT_5                ; unhilite the title
MENUSELECT_EXIT:
        MOVE.W    $C(A6),TheMenu                    ; TheMenu keeps a chosen menu's ID
        BMI.S     MENUSELECT_CONT_2                 ; a negative ID belongs to a desk accessory
        TST.W     MBarEnable                        ; a negative MBarEnable belongs to the system
        BMI.S     MENUSELECT_CONT_2
MENUSELECT_NO_7:
        MOVE.L    -$20(A6),-(SP)
        _SetPort
MENUSELECT_EXIT_2:
        MOVEM.L   (SP)+,D3-D7/A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)                        ; drop the point and leave the result long
        RTS
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_2                                                                         $00CB30
;
; Gives the selection to SystemMenu and clears the result.
;
; In:    $C(A6).L  the menu ID and the item
; Out:   $C(A6).L  0
; Uses:  D0, A0, and SystemMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_2:
        MOVE.L    $C(A6),-(SP)                      ; SystemMenu gets the selection
        _SystemMenu
        CLR.L     $C(A6)                            ; the application sees 0
        BRA.S     MENUSELECT_NO_7
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_3                                                                         $00CB3C
;
; Copies the saved pixels back onto the screen and disposes of the
; handle.
;
; In:    SavedHandle, and the bitmap header at -$14(A6)
; Out:   the screen restored. SavedHandle is freed
; Uses:  D0, D7, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_3:
        MOVEA.L   SavedHandle,A0                    ; the saved pixels
        MOVE.L    (A0),-$14(A6)
        PEA       -$14(A6)
        MOVEA.L   WMgrPort,A0
        PEA       portBits(A0)                      ; the screen
        BSR.S     MENUSELECT_CONT_4
        MOVEA.L   SavedHandle,A0
        _DisposHandle                               ; copy the pixels back, then free them
        RTS
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_4                                                                         $00CB5A
;
; CopyBits between the two bitmaps already on the stack. Both
; rectangles are the bounds at -$E(A6). The mode is srcCopy and the
; mask is NIL. The return address is held in D7 across the trap.
;
; In:    two bitmap pointers on the stack
; Out:   those pointers are removed
; Uses:  D0, D7, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_4:
        MOVE.L    (SP)+,D7
        PEA       -$E(A6)                           ; both rectangles are the saved bounds
        MOVE.L    (SP),-(SP)
        CLR.W     -(SP)                             ; srcCopy, no mask
        CLR.L     -(SP)
        _CopyBits
        MOVE.L    D7,-(SP)
        RTS
MENUSELECT_NEWHANDLE_ERR:
        MOVEQ     #25,D0                            ; dsMemFullErr
        _SysError
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_5                                                                         $00CB70
;
; Opens the menu whose rectangle is at -$1C(A6). The pixels under the
; rectangle, grown by 4, are saved in a bitmap. The frame is the left,
; bottom and right edges. A pen of 2 by 2 then draws the shadow on the
; bottom and the right. Message 0 tells the MDEF to draw the items.
;
; A NewHandle failure is system error 25, dsMemFullErr.
;
; In:    -$1C(A6)  the menu rectangle. D5.W  the entry offset
; Out:   SavedHandle, and the menu on the screen
; Uses:  D0, D1, D4, D7, A0-A4, and the MDEF
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_5:
        MOVEM.L   D4/A2-A4,-(SP)                    ; pen size 2 by 2, for the shadow
        MOVE.L    #$20002,D4
        LEA       Scratch8,A3
        LEA       -$1C(A6),A4
        MOVEA.L   A4,A2
        MOVE.L    A3,-(SP)                          ; copy the menu rect, then grow it by 4
        MOVE.L    (A2)+,(A3)+
        MOVE.L    (A2),(A3)+
        MOVE.L    #$FFFCFFFC,-(SP)                  ; InsetRect by -4 and -4
        _InsetRect
        MOVEQ     #15,D0
        ADD.W     -(A3),D0
        MOVE.W    -(A3),D1
        SUB.W     -(A3),D0
        SUB.W     -(A3),D1
        LSR.W     #4,D0
        ADD.W     D0,D0
        MOVE.W    D0,-$10(A6)                       ; rowBytes
        MULU.W    D1,D0                             ; height times rowBytes
        _NewHandle
        BNE.S     MENUSELECT_NEWHANDLE_ERR
        MOVE.L    A0,SavedHandle                    ; SavedHandle holds the pixels under the menu
        MOVE.L    (A0),-$14(A6)                     ; baseAddr
        MOVE.L    (A3)+,-$E(A6)                     ; bounds. The bitmap header sits at -$14(A6)
        MOVE.L    (A3),-$A(A6)
        MOVEA.L   WMgrPort,A0
        PEA       portBits(A0)                      ; from the screen
        PEA       -$14(A6)                          ; into that bitmap
        BSR.S     MENUSELECT_CONT_4
        MOVE.L    A4,-(SP)
        _EraseRect                                  ; the menu's own rectangle, not the outset one
        _PenNormal
        MOVE.L    (A2),-(SP)                        ; bottom and right of the menu
        MOVE.L    (SP),-(SP)
        MOVE.L    (A4),-(SP)
        SUBQ.W    #1,2(SP)
        MOVE.L    (SP),-(SP)                        ; left - 1
        MOVE.W    (A2),4(SP)
        MOVE.W    (A4),$C(SP)                       ; the top of the right edge
        _MoveTo
        _LineTo
        _LineTo
        _LineTo
        BSR.S     MENUSELECT_CONT_7                 ; the left, the bottom and the right. No top
        MOVE.L    A4,-(SP)
        _ClipRect
        CLR.W     -(SP)                             ; message 0: draw the items
        BSR.W     DISABLEITEM_NEXT
        MOVE.L    A1,-(SP)
        MOVE.L    A4,-(SP)
        SUBQ.W    #8,SP                             ; the point and the item are not used for a draw
        BSR.S     MENUSELECT_CONT_8
        JSR       (A0)
        BSR.S     MENUSELECT_CONT_9
        BSR.W     FullClip
        MOVEM.L   (SP)+,D4/A2-A4
        RTS
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_7                                                                         $00CC0C
;
; Draws the shadow: along the bottom from left+2, then up the right
; side to top+2. D4 is the pen size, 2 by 2.
;
; In:    A4.L  the menu rectangle. D4.L  $00020002
; Out:   the shadow. The pen is normal again
; Uses:  D0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_7:
        MOVE.L    D4,-(SP)                          ; width 2, height 2
        _PenSize
        MOVE.W    right(A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    (A4),-(SP)
        ADD.W     D4,(SP)                           ; top + 2
        MOVE.W    D0,-(SP)
        MOVE.W    bottom(A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    left(A4),-(SP)
        ADD.W     D4,(SP)                           ; left + 2
        MOVE.W    D0,-(SP)
        _MoveTo
        _LineTo                                     ; bottom from left+2 to the right, then up to top+2
        _LineTo
        _PenNormal
        RTS
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_8                                                                         $00CC34
;
; Loads and locks the MDEF. A0 enters as the menu.
;
; In:    A0.L  the menu
; Out:   A0.L  the MDEF code. The handle is locked
; Uses:  none beyond Out
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_8:
        MOVEA.L   menuDefHandle(A0),A0              ; the MDEF handle
        MOVE.L    A0,-(SP)
        _LoadResource
        BSET.B    #7,(A0)                           ; lock the MDEF
        MOVEA.L   (A0),A0                           ; its code
        RTS
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_9                                                                         $00CC44
;
; Unlocks the MDEF of the menu at entry D5.
;
; In:    D5.W  the entry offset
; Out:   the MDEF handle, unlocked
; Uses:  A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_9:
        BSR.W     DISABLEITEM_NEXT
MENUSELECT_CONT_10:
        MOVEA.L   menuDefHandle(A0),A0
        BCLR.B    #7,(A0)                           ; unlock the MDEF
        RTS
;---------------------------------------------------------------------------------------------------
; MENUSELECT_CONT_11                                                                        $00CC52
;
; Flashes the chosen item. MenuFlash is the count. Each pass asks the
; MDEF to choose point 0, then the real mouse point, and waits about
; 3 ticks. The item number lives in ToolScratch for those calls.
; A count of 0, or item 0, does not flash.
;
; In:    D4.W  the open entry. $E(A6).W  the item. D3.L  the mouse
; Out:   the item flashed. D4 is restored
; Uses:  D0, D1, A0, A1, and the MDEF
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUSELECT_CONT_11:
        MOVE.W    D4,-(SP)
        MOVE.W    MenuFlash,D4                      ; MenuFlash
        BEQ.S     MENUSELECT_SKIP_3
        MOVE.W    $E(A6),ToolScratch                ; the item, where the flash can write it
        BEQ.S     MENUSELECT_SKIP_3                 ; nothing to flash
        PEA       -$1C(A6)
        _ClipRect
MENUSELECT_LOOP_3:
        MOVEQ     #0,D1                             ; a point of 0 clears the hilite
        BSR.S     FULLCLIP_CONT
        MOVE.L    D3,D1                             ; the real point puts it back
        BSR.S     FULLCLIP_CONT
        SUBQ.W    #1,D4
        BNE.S     MENUSELECT_LOOP_3
        BSR.S     FullClip
MENUSELECT_SKIP_3:
        MOVE.W    (SP)+,D4
        RTS
;---------------------------------------------------------------------------------------------------
; FullClip                                                                                  $00CC7A
;
; Clips the Window Manager port to its portRect.
;
; In:    none
; Out:   the clip
; Uses:  A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
FullClip:
        MOVEA.L   WMgrPort,A0
        PEA       portRect(A0)                      ; clip to the whole screen
        _ClipRect
        RTS
;---------------------------------------------------------------------------------------------------
; FULLCLIP_CONT                                                                             $00CC86
;
; One choose call for the flash, then a wait of about 3 ticks. D1 is
; the point. The item variable is ToolScratch.
;
; In:    D1.L  the point. D5.W  the entry
; Out:   the MDEF has seen the point
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
FULLCLIP_CONT:
        MOVE.W    #1,-(SP)                          ; mChooseMsg
        BSR.W     DISABLEITEM_NEXT
        MOVE.L    A1,-(SP)
        PEA       -$1C(A6)
        MOVE.L    D1,-(SP)
        PEA       ToolScratch                       ; whichItem is ToolScratch, not the result
        BSR.S     MENUSELECT_CONT_8
        JSR       (A0)
        BSR.S     MENUSELECT_CONT_9
        MOVE.L    Ticks,D0
        ADDQ.L    #3,D0                             ; about 3 ticks
FULLCLIP_NO:
        CMP.L     Ticks,D0
        BGT.S     FULLCLIP_NO
        RTS
;---------------------------------------------------------------------------------------------------
; GetMenuBar                                                                                $00CCAE
;
; FUNCTION GetMenuBar: Handle. A new 102-byte handle, with a copy of
; the menu list in it.
;
; In:    none
; Out:   4(SP).L  the copy
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetMenuBar
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
GetMenuBar:
        BSR.W     INITMENUS_NEWLIST
        MOVE.L    A0,4(SP)
        MOVEA.L   (A0),A1
        MOVEA.L   MenuList,A0
GETMENUBAR_CONT:
        MOVEA.L   (A0),A0
        MOVEQ     #102,D0                           ; 102 bytes, the whole list
        _BlockMove
        RTS
;---------------------------------------------------------------------------------------------------
; SetMenuBar                                                                                $00CCC4
;
; PROCEDURE SetMenuBar (menuList: Handle). Copies those 102 bytes over
; the current menu list. The handle passed in is not disposed.
;
; In:    4(SP).L  the list to copy
; Out:   MenuList's data. The argument is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, SetMenuBar
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
SetMenuBar:
        MOVEA.L   4(SP),A0
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        MOVE.L    (SP)+,(SP)                        ; the argument was the source. Copy into MenuList
        BRA.S     GETMENUBAR_CONT
;---------------------------------------------------------------------------------------------------
; DisposMenu                                                                                $00CCD2
;
; PROCEDURE DisposeMenu (theMenu: MenuHandle). Disposes the handle.
; It does not take the menu out of the list.
;
; In:    4(SP).L  the menu
; Out:   the handle freed. The argument is removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, The Menu Manager, DisposeMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
DisposMenu:
        MOVEA.L   4(SP),A0
        _DisposHandle                               ; the handle is in A0. The trap reads A0
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; FlashMenuBar                                                                              $00CCDC
;
; PROCEDURE FlashMenuBar (menuID: INTEGER). Inverts that title, or the
; whole bar when the ID is 0. TheMenu is not changed. The bar invert
; is a round rect of the screen, clipped to the top 20 pixels.
;
; In:    4(SP).W  the menu ID, under the saved D4
; Out:   the bar. The argument is removed
; Uses:  D0, D1, D4, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, FlashMenuBar
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
FlashMenuBar:
        MOVE.L    D4,-(SP)
        JSR       GetSetWPort(PC)
        BSR.S     FullClip
        MOVE.W    8(SP),D1                          ; 0 inverts the whole bar
        BEQ.S     FLASHMENUBAR_EMPTY
        BSR.W     DISABLEITEM_CONT_4
FLASHMENUBAR_EXIT:
        JSR       RestorePort(PC)
        MOVE.L    (SP)+,D4
        BRA.W     DELETEMENU_EXIT
FLASHMENUBAR_EMPTY:
        MOVEA.L   WMgrPort,A0
        PEA       portRect(A0)
        MOVE.L    clipRgn(A0),-(SP)
        CLR.L     -(SP)
        MOVE.W    portRect+right(A0),-(SP)
        MOVE.W    #$0014,-(SP)                      ; bottom of the bar
        _SetRecRgn
        MOVE.L    #$100010,-(SP)                    ; 16 by 16, through the clip of the bar
        _InverRoundRect
        BRA.S     FLASHMENUBAR_EXIT
;---------------------------------------------------------------------------------------------------
; RETURNS_16                                                                                $00CD1A
;
; Finds item D0 of the menu in A0. The title is skipped. Each item is
; a Pascal string and then 4 bytes. A zero length ends the list.
;
; In:    A0.L  the menu. D0.W  the item, counting from 1
; Out:   Z set if the item is missing, and A0, A1 and D0 are 0.
;        Otherwise A0 is the text and A1 is the 4 attribute bytes
; Uses:  D1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_16:
        TST.W     D0                                ; item 0 or less is not an item
        BLE.S     MENUMGR_FOUND
        MOVEQ     #0,D1
        LEA       menuData(A0),A1                   ; skip the title
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1
MENUMGR_NEXT:
        SUBQ.W    #1,D0
        BEQ.S     RETURNS_17
        MOVE.B    (A1)+,D1                          ; a zero length is the end of the items
        BEQ.S     MENUMGR_FOUND
        ADDQ.W    #4,D1                             ; the text plus the 4 attribute bytes
        ADDA.W    D1,A1
        BRA.S     MENUMGR_NEXT
MENUMGR_FOUND:
        SUBA.L    A0,A0
        MOVEA.L   A0,A1
        MOVE.L    A0,D0
        RTS
RETURNS_17:
        TST.B     (A1)                              ; the text is not empty
        BEQ.S     MENUMGR_FOUND
        MOVEA.L   A1,A0
        MOVE.B    (A1)+,D1                          ; A0 = the text, A1 = icon, command, mark, style
        ADDA.W    D1,A1
        RTS
;---------------------------------------------------------------------------------------------------
; MENUMGR_CONT                                                                              $00CD4A
;
; Stores one attribute byte and recalculates the menu. D2 selects the
; byte: 0 icon, 2 mark, 3 style. The byte written is the low byte of
; the word parameter. A missing item is left alone.
;
; In:    D2.W  the attribute. Stack: byte, item, menu
; Out:   the attribute. 8 bytes of arguments are removed
; Uses:  D0, D1, A0, A1, and the MDEF
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUMGR_CONT:
        MOVEA.L   8(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    6(SP),D0
        BSR.S     RETURNS_16
        BEQ.S     MENUMGR_SKIP
        MOVE.B    5(SP),0(A1,D2.W)                  ; the low byte of the parameter
        MOVE.L    8(SP),-(SP)                       ; the size may have changed
        _CalcMenuSize
MENUMGR_SKIP:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; MENUMGR_CONT_2                                                                            $00CD6A
;
; Returns one attribute byte in the low byte of the VAR word. The high
; byte is cleared. A missing item returns 0. D2 selects the byte.
;
; In:    D2.W  the attribute. Stack: VAR word, item, menu
; Out:   the VAR word. 10 bytes of arguments are removed
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MENUMGR_CONT_2:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.S     RETURNS_16
        MOVEA.L   4(SP),A0
        CLR.W     (A0)                              ; the VAR word, high byte already 0
        MOVE.L    A1,D0
        BEQ.S     MENUMGR_NO
        MOVE.B    0(A1,D2.W),1(A0)                  ; store the attribute in the low byte
MENUMGR_NO:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetItmIcon                                                                                $00CD8E
;
; PROCEDURE GetItemIcon (theMenu; item: INTEGER; VAR icon: Byte).
;
; In:    the VAR byte, the item, and the menu
; Out:   the icon number. The arguments are removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetItemIcon
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
GetItmIcon:
        MOVEQ     #0,D2                             ; itemIcon
        BRA.S     MENUMGR_CONT_2
;---------------------------------------------------------------------------------------------------
; SetItmIcon                                                                                $00CD92
;
; PROCEDURE SetItemIcon (theMenu; item: INTEGER; icon: Byte).
;
; In:    the icon, the item, and the menu
; Out:   the item's icon byte. The arguments are removed
; Uses:  D0-D2, A0, A1, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, SetItemIcon
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
SetItmIcon:
        MOVEQ     #0,D2                             ; itemIcon
        BRA.S     MENUMGR_CONT
;---------------------------------------------------------------------------------------------------
; GetItmStyle                                                                               $00CD96
;
; PROCEDURE GetItemStyle (theMenu; item: INTEGER; VAR chStyle: Style).
;
; In:    the VAR style, the item, and the menu
; Out:   the style. The arguments are removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetItemStyle
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
GetItmStyle:
        MOVEQ     #3,D2                             ; itemStyle
        BRA.S     MENUMGR_CONT_2
;---------------------------------------------------------------------------------------------------
; SetItmStyle                                                                               $00CD9A
;
; PROCEDURE SetItemStyle (theMenu; item: INTEGER; chStyle: Style).
;
; In:    the style, the item, and the menu
; Out:   the item's style byte. The arguments are removed
; Uses:  D0-D2, A0, A1, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, SetItemStyle
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
SetItmStyle:
        MOVEQ     #3,D2                             ; itemStyle
        BRA.S     MENUMGR_CONT
;---------------------------------------------------------------------------------------------------
; GetItmMark                                                                                $00CD9E
;
; PROCEDURE GetItemMark (theMenu; item: INTEGER; VAR markChar: Char).
;
; In:    the VAR character, the item, and the menu
; Out:   the mark. The arguments are removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetItemMark
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
GetItmMark:
        MOVEQ     #2,D2                             ; itemMark
        BRA.S     MENUMGR_CONT_2
;---------------------------------------------------------------------------------------------------
; SetItmMark                                                                                $00CDA2
;
; PROCEDURE SetItemMark (theMenu; item: INTEGER; markChar: Char).
; CheckItem enters here after writing the mark over its boolean.
;
; In:    the character, the item, and the menu
; Out:   the item's mark byte. The arguments are removed
; Uses:  D0-D2, A0, A1, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, SetItemMark
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
SetItmMark:
        MOVEQ     #2,D2                             ; itemMark
        BRA.S     MENUMGR_CONT
;---------------------------------------------------------------------------------------------------
; CheckItem                                                                                 $00CDA6
;
; PROCEDURE CheckItem (theMenu; item: INTEGER; checked: BOOLEAN).
; A set boolean becomes checkMark ($12). A clear one becomes noMark.
; SetItmMark does the store. The boolean is read from its high byte.
;
; In:    4(SP).W  the boolean, then the item and the menu
; Out:   the mark. The arguments are removed
; Uses:  D0-D2, A0, A1, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, CheckItem
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
CheckItem:
        TST.B     4(SP)                             ; the boolean is in the high byte
        BEQ.S     CHECKITEM_NO
        MOVE.W    #$0012,4(SP)                      ; checkMark
        BRA.S     SetItmMark
CHECKITEM_NO:
        CLR.W     4(SP)                             ; noMark
        BRA.S     SetItmMark
;---------------------------------------------------------------------------------------------------
; MenuKey                                                                                   $00CDBA
;
; FUNCTION MenuKey (ch: CHAR): LONGINT. The menu ID is in the high
; word and the item in the low word, or 0 if no command matches.
; A character at $60 or above loses $20 before the compare, and the
; command character is folded the same way.
;
; Disabled menus and disabled items are skipped. A match hilites that
; menu. A negative MBarEnable, or a negative menu ID, goes to
; SystemMenu and the result becomes 0. On the MBarEnable path the
; long in D0 is the swapped copy: the menu ID is in the low word.
;
; In:    4(SP).W  the character
; Out:   6(SP).L  the menu ID and the item. The character is removed
; Uses:  D0-D5, A0-A3, and SystemMenu
; Doc:   Inside Macintosh Vol I, The Menu Manager, MenuKey
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
MenuKey:
        MOVEM.L   D3-D5/A3,-(SP)
        MOVE.B    $15(SP),D4                        ; the character
        CMPI.B    #$60,D4                           ; $60 and above
        BLT.S     MENUMGR_CONT_5
        SUBI.B    #$20,D4                           ; fold to upper case
MENUMGR_CONT_5:
        MOVEA.L   MenuList,A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D5
MENUKEY_NEXT:
        BSR.W     DISABLEITEM_NEXT
        MOVEA.L   A0,A3
        BTST.B    #0,menuEnable+3(A3)               ; skip a disabled menu
        BEQ.S     MENUKEY_SKIP_2
        MOVEQ     #1,D3                             ; items start at 1
MENUKEY_NEXT_2:
        MOVE.L    menuEnable(A3),D0
        BTST.L    D3,D0                             ; skip a disabled item
        BEQ.S     MENUKEY_SKIP
        MOVEA.L   A3,A0
        MOVE.W    D3,D0
        BSR.W     RETURNS_16
        BEQ.S     MENUKEY_SKIP_2
        MOVE.B    itemCmd(A1),D0                    ; the command character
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
        CLR.L     $16(SP)                           ; no match
MENUKEY_DONE:
        MOVEM.L   (SP)+,D3-D5/A3
        BRA.W     DELETEMENU_EXIT
MENUKEY_FOUND:
        BSR.W     DISABLEITEM_NEXT
        MOVE.W    (A0),D0                           ; menu ID in the high word, item in the low word
        SWAP      D0
        MOVE.W    D3,D0
        MOVE.L    D0,$16(SP)
        SWAP      D0
        MOVE.W    D0,-(SP)
        _HiliteMenu                                 ; HiliteMenu of that menu
        TST.W     MBarEnable                        ; the system owns the bar: D0 is still the swapped long
        BMI.S     MENUKEY_OK
        MOVE.L    $16(SP),D0
        BPL.S     MENUKEY_DONE                      ; a negative menu ID also goes to the system
MENUKEY_OK:
        MOVE.L    D0,-(SP)
        _SystemMenu                                 ; SystemMenu, and the program gets 0
        CLR.L     $16(SP)
        BRA.S     MENUKEY_DONE
;---------------------------------------------------------------------------------------------------
; GetItem                                                                                   $00CE46
;
; PROCEDURE GetItem (theMenu; item: INTEGER; VAR itemString: Str255).
; Copies the item's Pascal string. A missing item writes a length of 0.
;
; In:    the string, the item, and the menu
; Out:   the string. 10 bytes of arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetItem
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
GetItem:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.W     RETURNS_16
        MOVEA.L   4(SP),A1
        BEQ.S     GETITEM_EXIT
        MOVEQ     #0,D0
        MOVE.B    (A0),D0                           ; the length byte too
        ADDQ.W    #1,D0
        _BlockMove
GETITEM_CONT:
        BRA.W     MENUMGR_NO
GETITEM_EXIT:
        CLR.B     (A1)                              ; missing: an empty string
        BRA.S     GETITEM_CONT
;---------------------------------------------------------------------------------------------------
; CalcMenuSize                                                                              $00CE6A
;
; PROCEDURE CalcMenuSize (theMenu: MenuHandle). Message 2 tells the
; MDEF to store the width and the height. The rectangle, the point and
; the item are not filled in.
;
; In:    4(SP).L  the menu
; Out:   menuWidth and menuHeight. The argument is removed
; Uses:  D0, A0, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, CalcMenuSize
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
CalcMenuSize:
        MOVE.W    #2,-(SP)                          ; mSizeMsg
        MOVEA.L   6(SP),A0
        MOVE.L    A0,-(SP)
        SUBA.W    #$000C,SP                         ; rect, point and item are not used
        MOVEA.L   (A0),A0
        BSR.W     MENUSELECT_CONT_8
        JSR       (A0)
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        BSR.W     MENUSELECT_CONT_10
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; RETURNS_18                                                                                $00CE8E
;
; Tests two enable bits of the menu in A3. Nothing in this ROM calls it.
;
; In:    A3.L  a menu handle. D4.W  an item bit
; Out:   Z from bit 0 of menuEnable. The earlier BTST is lost
; Uses:  D0, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
RETURNS_18:
        MOVEA.L   (A3),A0
        MOVE.L    menuEnable(A0),D0
        BTST.L    D4,D0                             ; bit D4 of the enable mask
        BEQ.S     CALCMENUSIZE_EXIT_2
        BTST.B    #0,D0
CALCMENUSIZE_EXIT_2:
        RTS
;---------------------------------------------------------------------------------------------------
; NewMenu                                                                                   $00CE9E
;
; FUNCTION NewMenu (menuID: INTEGER; menuTitle: Str255): MenuHandle.
; The block holds the header and the title. Width and height are 0,
; the definition is MDEF 0, and every enable bit is set. A zero byte
; after the title means there are no items. The menu is not inserted.
;
; In:    4(SP).L  the title, then the menu ID
; Out:   $A(SP).L  the handle. The title and the ID are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, NewMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
NewMenu:
        MOVEQ     #0,D1
        MOVEQ     #16,D0                            ; 16 bytes plus the title
        MOVEA.L   4(SP),A0
        MOVE.B    (A0),D1
        ADD.W     D1,D0
        _NewHandle
        MOVE.L    A0,$A(SP)                         ; the handle is the result
        MOVEA.L   (A0),A1
        MOVE.W    D1,-(SP)
        MOVE.W    $A(SP),(A1)+                      ; menuID
        CLR.L     (A1)+                             ; width and height are 0
        SUBQ.W    #4,SP
        MOVE.L    #$4D444546,-(SP)                  ; 'MDEF'
        CLR.W     -(SP)                             ; resource ID 0
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVEA.L   $C(SP),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #6,A1
        MOVE.L    A0,(A1)+                          ; menuDefHandle
        MOVE.L    MinusOne,(A1)+                    ; every enable bit set
        MOVE.W    (SP)+,D1
        MOVEA.L   4(SP),A0
NEWMENU_LOOP:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,NEWMENU_LOOP
        CLR.B     (A1)+                             ; no items yet
        BRA.W     INSERTMENU_CONT_EXIT
;---------------------------------------------------------------------------------------------------
; AppendMenu                                                                                $00CEE8
;
; PROCEDURE AppendMenu (theMenu: MenuHandle; data: Str255). Reads the
; string one byte at a time and adds the items it describes. CalcMenuSize
; runs after the last item.
;
; The bytes at APPENDMENU_CONT_2 are not instructions. In order they
; are ^ / ! < , then CR, semicolon, (, B, I, U, O and S. CR and
; semicolon end an item. ( marks the item disabled. ^ / ! < make the
; next character an icon number, a command, a mark or a style. A style
; letter sets one bit: B, I, U, O, S are bits 0 to 4. Anything else is
; text.
;
; In:    8(A6).L  the data, $C(A6).L  the menu
; Out:   the new items. Both arguments are removed
; Uses:  D0-D3, A0-A4, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, AppendMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
AppendMenu:
        LINK.W    A6,#-$118
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   $C(A6),A3
        CLR.W     D3                                ; the length of the data
        MOVE.B    (A4)+,D3
        BSR.S     APPENDMENU_NEXT
        SUBQ.W    #1,D3
APPENDMENU_LOOP:
        MOVE.B    (A4)+,D0
        BSR.S     APPENDMENU_CONT_3
        DBF       D3,APPENDMENU_LOOP
        BSR.W     APPENDMENU_NO_5                   ; flush an item that had no terminator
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
        ADDQ.B    #7,$213C(SP)                      ; never executed. The bytes are ^ / ! <
APPENDMENU_MARKS:
        DC.W      $0D3B                             ; CR and semicolon end an item
        DC.B      '(BIUOS'                          ; then (, B, I, U, O, S
APPENDMENU_CONT_3:
        CLR.W     D1
        MOVE.B    -$114(A6),D1
        BEQ.S     APPENDMENU_NO_3
        CMPI.B    #1,D1                             ; state 1: this character is an icon number
        BNE.S     APPENDMENU_NO
        SUBI.W    #$0030,D0                         ; a digit: subtract ASCII 0
APPENDMENU_NO:
        CMPI.B    #4,D1                             ; the next character is a style
        BNE.S     APPENDMENU_NO_2
        MOVEQ     #4,D2
APPENDMENU_LOOP_2:
        CMP.B     APPENDMENU_MARKS+3(PC,D2.W),D0    ; B I U O S, bits 0 to 4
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
        CLR.B     -$114(A6)                         ; back to ordinary text
        RTS
APPENDMENU_NO_3:
        LEA       APPENDMENU_CONT_2(PC),A0          ; the metacharacters, offsets 0 through 6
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
        CMPI.W    #3,D1                             ; ^ / ! < : the next character is data, states 1 to 4
        BGT.S     APPENDMENU_NO_4
        ADDQ.W    #1,D1
        MOVE.B    D1,-$114(A6)
        RTS
APPENDMENU_NO_4:
        SUBQ.W    #6,D1                             ; index 6 is the character (
        BNE.S     APPENDMENU_NO_5
        ST.B      -$113(A6)                         ; this item will be disabled
        RTS
APPENDMENU_NO_5:
        MOVE.W    -$112(A6),D1
        BEQ.S     APPENDMENU_NO_6
        MOVEA.L   A3,A0
        _GetHandleSize
        ADDQ.W    #5,D0                             ; old size + text + length byte + 4 attributes
        ADD.W     D1,D0
        _SetHandleSize
        CLR.W     D0
        MOVEA.L   (A3),A1
        LEA       menuData(A1),A1
        MOVE.B    (A1)+,D0
        ADDA.W    D0,A1
        MOVEQ     #1,D2                             ; count items until the zero byte
APPENDMENU_FIND_END:
        MOVE.B    (A1),D0
        BEQ.S     APPENDMENU_OK_2_CONT_2
        ADDA.W    D0,A1
        ADDQ.W    #5,A1
        ADDQ.W    #1,D2
        BRA.S     APPENDMENU_FIND_END
APPENDMENU_OK_2_CONT_2:
        LEA       -$10C(A6),A0
        MOVE.B    D1,(A1)+                          ; the length of the new text
APPENDMENU_OK_2_NO_3:
        MOVE.B    (A0)+,(A1)+
        SUBQ.W    #1,D1
        BNE.S     APPENDMENU_OK_2_NO_3
        LEA       -$110(A6),A0
        MOVE.W    #3,D1
APPENDMENU_ATTR_COPY:
        MOVE.B    (A0)+,(A1)+                       ; icon, command, mark, style
        DBF       D1,APPENDMENU_ATTR_COPY
        CLR.B     (A1)+                             ; the zero that ends the menu
        TST.B     -$113(A6)                         ; set when the item contained (
        BEQ.S     APPENDMENU_NO_6                   ; disabled when that flag is set
        MOVE.L    A3,-(SP)
        MOVE.W    D2,-(SP)
        BSR.W     DisableItem                       ; DisableItem for this new item number
APPENDMENU_NO_6:
        BSR.W     APPENDMENU_NEXT
        RTS
;---------------------------------------------------------------------------------------------------
; GetMHandle                                                                                $00D004
;
; FUNCTION GetMHandle (menuID: INTEGER): MenuHandle. NIL when the ID
; is not in the list.
;
; In:    4(SP).W  the menu ID
; Out:   6(SP).L  the handle. The ID is removed
; Uses:  D0, D1, A0, A1. D5 is saved
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetMHandle
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
GetMHandle:
        CLR.L     6(SP)                             ; NIL until the ID is found
        MOVE.W    4(SP),D1
        BSR.W     INSERTMENU_CONT_2
        BEQ.S     GETMHANDLE_FOUND
        MOVE.W    D5,-(SP)
        MOVE.W    D0,D5
        BSR.W     DISABLEITEM_NEXT                  ; D5 is the entry offset. Keep the caller's D5
        MOVE.W    (SP)+,D5
        MOVE.L    A1,6(SP)
GETMHANDLE_FOUND:
        BRA.W     DELETEMENU_EXIT
;---------------------------------------------------------------------------------------------------
; SetItem                                                                                   $00D024
;
; PROCEDURE SetItem (theMenu; item: INTEGER; itemString: Str255).
; Munger replaces the old Pascal string with the new one. The 4
; attribute bytes stay. A missing item is left alone. CalcMenuSize
; runs after a replacement.
;
; In:    the string, the item, and the menu
; Out:   the item text. 10 bytes of arguments are removed
; Uses:  D0-D4, A0-A4, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, SetItem
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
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
        SUBA.L    (A3),A4                           ; offset of the item from the start of the menu
        MOVEQ     #1,D4
        ADD.B     (A0),D4                           ; the old text, including its length byte
        MOVEQ     #1,D2
        ADD.B     (A2),D2                           ; the new text
        SUBQ.W    #4,SP                             ; space for the result
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        CLR.L     -(SP)                             ; NIL: replace the bytes, do not match them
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
;---------------------------------------------------------------------------------------------------
; SetMFlash                                                                                 $00D068
;
; PROCEDURE SetMenuFlash (count: INTEGER). Stores the flash count.
;
; In:    4(SP).W  the count
; Out:   MenuFlash. The argument is removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, The Menu Manager, SetMenuFlash
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
SetMFlash:
        MOVE.W    4(SP),MenuFlash                   ; MenuFlash
        BRA.W     DELETEMENU_EXIT
;---------------------------------------------------------------------------------------------------
; AddResMenu                                                                                $00D072
;
; PROCEDURE AddResMenu (theMenu: MenuHandle; theType: ResType). Inserts
; the resource names after item 999, which puts them at the end.
; InsertResMenu does the work.
;
; In:    the type, then the menu
; Out:   the new items. Both arguments are removed
; Uses:  D0-D6, A0-A4, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, AddResMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
AddResMenu:
        MOVEA.L   (SP)+,A0
        MOVE.W    #$03E7,-(SP)                      ; afterItem = 999, so the names go at the end
        MOVE.L    A0,-(SP)
;---------------------------------------------------------------------------------------------------
; InsertResMenu                                                                             $00D07A
;
; PROCEDURE InsertResMenu (theMenu: MenuHandle; theType: ResType;
; afterItem: INTEGER). One item is added
; after afterItem for each resource of that type, unless the name is
; empty or starts with '.' or '%'. Resource loading is off during the
; scan.
;
; A name that lands on an existing item is inserted with Munger, as
; text plus 4 zero attribute bytes, and a set bit is inserted in
; menuEnable. A name that lands past the last item goes through
; AppendMenu, so metacharacters in that name are interpreted.
;
; In:    8(A6).W  afterItem, $A(A6).L  the type, $E(A6).L  the menu
; Out:   the new items. 10 bytes of arguments are removed
; Uses:  D0-D6, A0-A4, and the MDEF
; Doc:   Inside Macintosh Vol I, The Menu Manager, InsertResMenu
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
InsertResMenu:
        LINK.W    A6,#-$10E
        MOVEM.L   D3-D6/A3-A4,-(SP)
        CLR.W     -(SP)                             ; do not load the resource data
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
        TST.B     (A3)                              ; an empty name
        BEQ.S     APPENDMENU_OK_2_CONT_6
        CMPI.B    #$2E,1(A3)                        ; a name that starts with '.'
        BEQ.S     APPENDMENU_OK_2_CONT_6
        CMPI.B    #$25,1(A3)                        ; or with '%'
        BEQ.S     APPENDMENU_OK_2_CONT_6
        MOVEA.L   $E(A6),A4
        MOVEA.L   (A4),A0
        MOVE.W    8(A6),D0                          ; the item after afterItem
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
        LEA       1(A3,D0.W),A0                     ; four zero attribute bytes after the name
        CLR.B     (A0)+
        CLR.B     (A0)+
        CLR.B     (A0)+
        CLR.B     (A0)+
        ADDQ.L    #5,D0                             ; length byte, the text, and 4 attribute bytes
        MOVE.L    A3,-(SP)
        MOVE.L    D0,-(SP)
        _Munger
        ADDQ.W    #4,SP
        MOVEA.L   (A4),A0
        MOVE.L    menuEnable(A0),D5
        MOVEQ     #31,D0
APPENDMENU_OK_2_LOOP_2:
        ASL.L     #$1,D5                            ; move the enable bits up
        ROXL.L    #$1,D1
        CMP.W     D6,D0
        BNE.S     APPENDMENU_OK_2_NO_4
        ASL.L     #$1,D1                            ; insert a set bit for the new item
        ADDQ.W    #1,D1
APPENDMENU_OK_2_NO_4:
        DBF       D0,APPENDMENU_OK_2_LOOP_2
        MOVE.L    D1,menuEnable(A0)                 ; the rebuilt mask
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
        MOVE.L    A4,-(SP)                          ; not found: parse the name with AppendMenu
        MOVE.L    A3,-(SP)
        _AppendMenu
        BRA.S     APPENDMENU_OK_2_CONT_6
;---------------------------------------------------------------------------------------------------
; CountMItems                                                                               $00D142
;
; FUNCTION CountMItems (theMenu: MenuHandle): INTEGER. One more than
; the last item RETURNS_16 can find.
;
; In:    4(SP).L  the menu
; Out:   8(SP).W  the count. The menu is removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, CountMItems
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
CountMItems:
        MOVEQ     #0,D2
COUNTMITEMS_NEXT:
        ADDQ.W    #1,D2
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    D2,D0
        BSR.W     RETURNS_16
        BNE.S     COUNTMITEMS_NEXT
        SUBQ.W    #1,D2                             ; one less than the first missing item
        MOVE.W    D2,8(SP)
        MOVE.L    (SP)+,(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; PlotIcon                                                                                  $00D15E
;
; PROCEDURE PlotIcon (theRect: Rect; theIcon: Handle). Copies the
; icon's 32 by 32 bits into theRect. A NIL handle draws nothing. The
; bitmap is built in IconBitmap: baseAddr is the icon, rowBytes is 4,
; and the bounds are (0, 0, 32, 32).
;
; In:    4(SP).L  the icon, 8(SP).L  the rectangle
; Out:   the icon, or nothing. Both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Menu Manager, PlotIcon
; Apple: Toolbox/MenuMgr/MenuMgr.a
;---------------------------------------------------------------------------------------------------
PlotIcon:
        LEA       IconBitmap,A1
        MOVE.L    4(SP),D0
        BEQ.S     PLOTICON_SKIP                     ; no icon
        MOVEA.L   D0,A0
        MOVE.L    (A0),(A1)+                        ; baseAddr of the icon
        MOVE.W    #4,(A1)+                          ; rowBytes 4, a 32-pixel width
        CLR.L     (A1)+                             ; bounds topLeft is 0,0
        MOVE.L    #$200020,(A1)                     ; bottom and right are 32
        MOVE.L    8(SP),D1
        LEA       IconBitmap,A1
        MOVE.L    A1,-(SP)
        MOVEA.L   (A5),A0                           ; thePort
        MOVEA.L   (A0),A0                           ; the current port
        PEA       portBits(A0)                      ; its bitmap
        PEA       bounds(A1)                        ; the icon bounds
        MOVE.L    D1,-(SP)
        CLR.W     -(SP)                             ; srcCopy
        CLR.L     -(SP)                             ; no mask
        _CopyBits
PLOTICON_SKIP:
        BRA.W     MENUMGR_SKIP
