; MMGR.s
; Menu Manager, and _PlotIcon (Toolbox/MenuMgr/MenuMgr.a)
; $00C94A-$00D382
;
; The Menu Manager keeps the menus of a program, finds the command that the user selects, and
; changes the items. Definition routines in resources draw the menu bar and the menus.
; InitWindows calls InitMenus. GetMenu and GetNewMBar, which make menus from resources, are in
; GMGR.s.
;
; THE MENU LIST. MenuList has the handle of a block of 102 bytes, with space for 16 menus:
;
;     0      lastMenu, the offset of the last entry in this block. 0 = no menus
;     2      lastRight, the right end of the last title
;     4      mbResID, the variant for the MBDF
;     6      the entries, 6 bytes each: the handle of the menu, and the left edge of its title
;
; Many routines here identify a menu by the offset of its entry: 6 is the first menu. GetIndex finds
; the offset for a menu number. InitApplZone, which makes the application heap empty, also sets
; MenuList to 0.
;
; THE MENU. A menu is one relocatable block:
;
;     0      menuID, the menu number. It is negative for the menu of a desk accessory (DA)
;     2      menuWidth and menuHeight. DirtyMenuSize sets them to -1: the size is not known
;     6      menuDefHandle, the handle of the MDEF
;     $A     menuEnable: bit 0 = the full menu, bits 1 to 31 = the items
;     $E     menuData: the title, then the items, then a byte with the value 0
;
; An item is its text, a Pascal string, and then 4 bytes: icon, Command key, mark and style. The
; position of an item changes with the text of the items before it. Thus GetItemRecord goes through
; all of these to find it. _Munger puts in, replaces or removes the bytes of an item. An item above
; 31 has no enable bit, and some routines have no test for this.
;
; THE DEFINITION ROUTINES. The MBDF draws the bar and the box of an open menu. The MDEF draws the
; items in the box, finds the item at the mouse, and calculates the size of the menu. Each menu can
; have a different MDEF. CallMBarProc and GetTheMProc load the code and lock it for the call. The
; standard routines are in _MBDF_0_.s and _MDEF_0_.s. The messages to the MBDF are:
;
;     0      draw the bar                         DrawMBar, DrawMenuBar
;     1      find the title at a point            MenuSelect
;     2      calculate the left edges             InsertMenu
;     3      start                                CreateMenuList
;     5      invert a title or the full bar       HiliteMenu, TurnIndexOn, TurnIndexOff
;     7      open the box of a menu               DrawTheMenu
;     8      close it                             RestoreBits
;
; Message 6 asks for the height of the bar. No routine in this module sends it.
;
; HOW MENUSELECT WORKS. It uses the port of the Window Manager. Its loop has these steps:
;
;     1. The MBDF tells which title is at the mouse. If it is a new title, the routine closes the
;        open menu and inverts the new title. Then it calls the routine in MBarHook, if there is
;        one, and opens the new menu.
;     2. If a menu is open, the MDEF finds the item at the mouse, and inverts it if it is enabled.
;        If the mouse is in the bar but not on a title, the loop does not do this step.
;     3. WaitMouseUp tells if the button is down. If it is, the loop calls the routine in MenuHook,
;        if there is one, and starts again.
;
; When the button is up, FlashFeedBack flashes the item, and RestoreBits closes the menu. If there
; is an item, the title of its menu stays inverted, and TheMenu has the menu number. The program
; calls HiliteMenu(0) after its work, and the title gets its usual look again. If a DA has the menu
; or the full bar, SystemMenu gets the result, and the program gets 0. MenuKey does the same for a
; Command key, but it opens no menu.
;
; NEW ITEMS. AppendMenu is InsMenuItem with the position 999. AddString reads the string one
; character at a time. AppendChar makes the item in the frame. After one of the characters ^ / ! <
; the next character sets one of the 4 bytes. The character ( disables the item. A return or the
; character ; ends the item, and CloseItem puts it into the menu. AddResMenu and InsrtResMenu make
; items from the names of resources. They do not call AppendChar, thus these characters are usual
; text in a name.
;
; WHERE TO START. Read CreateMenuList, InsertMenu, CallMBarProc and GetItemRecord first. Then read
; MenuSelect with DrawTheMenu, and AppendChar with InsertTheItem. PlotIcon, at the end, draws an
; icon. MDEF 0 uses it for the icon of an item.
;
; FAULTS. These routines for menus have faults: InitProcMenu, EnableItem, DisableItem, MenuSelect,
; NullMDEFProc, GetTheMProc, GetMenuBar, DisposeMenu, FlashMenuBar, CallMBarProc, MenuKey and
; CalcMenuSize. These routines for new or changed items also have faults: AddString, InsertTheItem,
; AppendChar, InsertEnableBit, GetItemRecord, GetItemProperty, DELMENUITEM, SETITEM and
; InsrtResMenu. InitMList, NewMenu and PlotIcon have faults too.

;---------------------------------------------------------------------------------------------------
; InitProcMenu                                                                              $00C94A
;
; Starts the Menu Manager with a special menu bar definition routine (MBDF). The routine loads the
; MBDF, makes the menu list, and records the variant in the list.
;
; There are 2 faults here. Inside Macintosh gives this routine one argument, the resource number.
; The code removes 2 words from the stack: the resource number and the variant. If a program gives
; one argument, the word above it becomes the resource number. At the return, SP is 2 bytes too
; high. Also, CallMBarProc always gets MBDF 0 again. Thus a different MBDF has no effect in this
; ROM, and only the variant stays. System 4.1 (1987) corrects the 2 faults: its patch for the SE,
; PTCH 630, has a new InitProcMenu (offset $1B64) and a new CallMBarProc (offset $25B8).
;
; In:    4(SP).W  variant for the MBDF
;        6(SP).W  resource number of the MBDF
; Out:   none
; Uses:  D0, D1, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:411-435. In 1994 the routine gets one argument, as in the books.
;        MenuMgrPatch.a:77-79 replaces the routine for the Plus and the SE
; Map:   WMGREND, MMGR and INITPROCMENU
;---------------------------------------------------------------------------------------------------
InitProcMenu:
MMGR:
        SUBQ.W    #4,SP                         ; space for the handle
        MOVE.L    #'MBDF',-(SP)
        MOVE.W    $E(SP),-(SP)                  ; the resource number
        _GetResource
        MOVE.L    (SP)+,barProc                 ; keep the handle
        BEQ.S     InitProcMenu.standard         ; no such resource
        BSR.S     CreateMenuList                ; make the list if there is none
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,mbResID(A1)             ; the variant
        ADDQ.W    #2,SP                         ; remove the resource number
InitProcMenu.return:
        JMP       (A0)
        ; The MBDF is missing: remove the 2 arguments and start with the standard MBDF.
InitProcMenu.standard:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #4,SP
        MOVE.L    A0,-(SP)
        BSR.S     InitMenus
        MOVEA.L   (SP)+,A0
        BRA.S     InitProcMenu.return

;---------------------------------------------------------------------------------------------------
; InitMenus                                                                                 $00C97C
;
; Starts the Menu Manager with the standard menu bar, MBDF 0. GetResource finds it in a file of the
; program, in the ROM or in the System file. If the menu list exists, the routine changes only
; barProc.
;
; In:    none
; Out:   MenuList  the empty menu list
; Uses:  D0, D1, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:437-461
;---------------------------------------------------------------------------------------------------
InitMenus:
        MOVEQ     #0,D0                         ; resource number 0
        SUBQ.W    #4,SP
        MOVE.L    #'MBDF',-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data
        _GetResource
        MOVE.L    (SP)+,barProc
        BNE.S     CreateMenuList                ; continue with the menu list
        MOVE.W    #mBarNFnd,D0                  ; no MBDF: the system cannot operate
        _SysError

;---------------------------------------------------------------------------------------------------
; CreateMenuList                                                                            $00C99C
;
; Makes the menu list and sets the Menu Manager variables, then draws an empty menu bar. If MenuList
; is not 0, the Menu Manager is active and the routine stops. InitApplZone sets MenuList to 0 when
; _Launch makes a new application heap. _Chain keeps the list.
;
; Name:  Apple, MenuMgr.a:475
; In:    none
; Out:   MenuList, MenuFlash, MBarEnable, MBarHook, MenuHook, barFlash  initial values
; Uses:  D0, D1, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:467-509
;---------------------------------------------------------------------------------------------------
CreateMenuList:
        MOVE.L    MenuList,D0
        BNE.W     CreateMenuList.IMDone         ; a list exists
        BSR.S     InitMList                     ; A0 = a new empty list
        MOVE.L    A0,MenuList
        ; The user selects in the Control Panel how many times an item flashes. The number is in
        ; bits 2 and 3 of a parameter RAM byte.
        MOVEQ     #$C,D0
        AND.B     PCDeskPat,D0
        LSR.W     #2,D0
        MOVE.W    D0,MenuFlash                  ; 0 to 3 flashes
        CLR.W     MBarEnable                    ; the application owns the menu bar
        CLR.L     MBarHook                      ; no hook routines
        CLR.L     MenuHook
        CLR.W     barFlash                      ; the menu bar is not inverted
        MOVE.W    #3,D0                         ; message 3 = initialize, the standard MBDF ignores it
        MOVEQ     #0,D1
        BSR.W     CallMBarProc
        _ClearMenuBar
        _DrawMenuBar                            ; draw the empty bar
CreateMenuList.IMDone:
        RTS

;---------------------------------------------------------------------------------------------------
; CalcMBHeight                                                                              $00C9D6
;
; Calculates the height of the menu bar from the system font: ascent + descent + 5 pixels. With
; Chicago 12, the height is 20. InitWindows calls it after InitMenus. It does not use the MBDF. The
; MBDF calculates the same value for message 6.
;
; In:    none
; Out:   MBarHeight  the height in pixels
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/MenuMgr.a:617-622. In 1994 the routine asks the MBDF, with message 6
;---------------------------------------------------------------------------------------------------
CalcMBHeight:
        BSR.S     GetBarFontInfo                ; D0 = ascent and descent
        MOVEQ     #5,D1                         ; 5 pixels for the space and for the black line
        ADD.W     D0,D1                         ; + descent
        SWAP      D0
        ADD.W     D0,D1                         ; + ascent
        MOVE.W    D1,MBarHeight
        RTS

;---------------------------------------------------------------------------------------------------
; GetBarFontInfo                                                                            $00C9E6
;
; Gets the ascent and the descent of the font in the Window Manager port.
;
; Name:  ours. MenuMgr.a:131 tells that Apple removed a routine GetMenuInfo in 1989. The routine
;        GetMenuInfo of the MBDF does the same work
; In:    none
; Out:   D0.L  ascent in the high word, descent in the low word
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
GetBarFontInfo:
        MOVE.L    D4,-(SP)
        JSR       SetWPort(PC)                  ; D4 = the port of the caller
        SUBQ.W    #8,SP                         ; space for a FontInfo record
        MOVE.L    SP,-(SP)
        _GetFontInfo
        JSR       RestorePort(PC)
        MOVE.L    (SP)+,D0                      ; ascent and descent
        ADDQ.W    #4,SP                         ; ignore the maximum width and the leading
        MOVE.L    (SP)+,D4
        RTS

;---------------------------------------------------------------------------------------------------
; InitMList                                                                                 $00C9FE
;
; Makes an empty menu list of 102 bytes: a header of 6 bytes and 16 entries of 6 bytes. An entry is
; a menu handle and the left edge of the title. The routine does not examine the result of
; NewHandle.
;
; Name:  Apple, MenuMgr.a:512
; In:    none
; Out:   A0.L  handle to the list
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:512-530. That version also makes the color table.
;---------------------------------------------------------------------------------------------------
InitMList:
        MOVEQ     #$66,D0                       ; 6 + 16 * 6 bytes
        _NewHandle

;---------------------------------------------------------------------------------------------------
; ClearMList                                                                                $00CA02
;
; Makes a menu list empty.
;
; Name:  ours
; In:    A0.L  handle to the list
; Out:   none. A0 does not change.
; Uses:  D0, A1
;---------------------------------------------------------------------------------------------------
ClearMList:
        MOVEA.L   (A0),A1
        CLR.W     (A1)+                         ; lastMenu = 0: no menus
        MOVE.W    #mbMenu1Loc,(A1)+             ; lastRight: the first title starts 10 pixels from the left
        CLR.W     (A1)+                         ; mbResID = 0: the variant of the menu bar goes away also
        MOVEQ     #$17,D0                       ; 24 longs = 16 entries
ClearMList.next:
        CLR.L     (A1)+
        DBF       D0,ClearMList.next
        RTS

;---------------------------------------------------------------------------------------------------
; ClearMenuBar                                                                              $00CA16
;
; Removes all menus from the menu list. It does not draw the menu bar and does not dispose of the
; menus.
;
; In:    none
; Out:   TheMenu  0
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:568-602. In 1994 the routine disposes of the list and makes a new
;        one
;---------------------------------------------------------------------------------------------------
ClearMenuBar:
        BSR.W     GetA0List                     ; only the test for a purged list is important here
        MOVEA.L   MenuList,A0
        BSR.S     ClearMList
        CLR.W     TheMenu                       ; no title is inverted
        RTS

;---------------------------------------------------------------------------------------------------
; InsertMenu                                                                                $00CA26
;
; Puts a menu into the menu list, before a given menu or at the end. The menu bar shows it after the
; next DrawMenuBar.
;
; The list has space for 16 menus. If the list is full, or if it has a menu with the same number,
; the routine does nothing and gives no error.
;
; In:    4(SP).W  put the menu before the menu with this number. 0 or an unknown number = at the end
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:842-1045. In 1994 the list has no limit of 16 menus: Munger makes
;        it
;        larger. Submenus have their own list
;---------------------------------------------------------------------------------------------------
InsertMenu:
        MOVEM.L   D3-D4/A2-A4,-(SP)
        BSR.W     GetA0List                     ; A0 = the list
        MOVEA.L   A0,A3
        CMPI.W    #$60,(A3)                     ; 16 entries of 6 bytes
        BGE.S     InsertMenu.done               ; the list is full
        MOVEA.L   $1A(SP),A4                    ; the new menu
        MOVEA.L   (A4),A2
        MOVE.W    (A2),D1                       ; its number
        BSR.S     GetIndex
        BNE.S     InsertMenu.done               ; the list has this menu
        MOVE.W    $18(SP),D1                    ; the menu that comes after it
        BSR.S     GetIndex
        BNE.S     InsertMenu.makeSpace          ; found: D0 = its offset
        MOVE.W    (A3),D0
        ADDQ.W    #mlEntrySize,D0               ; not found: after the last entry
        BRA.S     InsertMenu.store
        ; Move the entries up by one, from the last one down to the position of the new menu.
InsertMenu.makeSpace:
        MOVE.W    (A3),D2                       ; the last entry
InsertMenu.moveUp:
        MOVE.L    0(A3,D2.W),mlEntrySize(A3,D2.W) ; the handle
        MOVE.W    menuLeft(A3,D2.W),mlEntrySize+menuLeft(A3,D2.W) ; the left edge
        SUBQ.W    #mlEntrySize,D2
        CMP.W     D0,D2
        BGE.S     InsertMenu.moveUp
InsertMenu.store:
        MOVE.L    A4,0(A3,D0.W)
        ADDQ.W    #mlEntrySize,(A3)             ; one more menu
        ; The left edge of each title after this one changes. The MBDF calculates them.
        MOVE.W    #2,D0                         ; message 2 = calculate the left edges
        MOVEQ     #0,D1                         ; of all titles
        BSR.W     CallMBarProc
InsertMenu.done:
        MOVEM.L   (SP)+,D3-D4/A2-A4
SIXBYTEXIT_MMGR:
        ; The end of routines with 6 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetIndex                                                                                  $00CA7E
;
; Finds a menu in the menu list by its number. The result is the offset of the entry from the start
; of the list.
;
; Name:  Apple, MenuMgr.a:805
; In:    D1.W  menu number
; Out:   D0.W  offset of the entry, 0 = not found, also in the condition codes
;        A0.L  if found, pointer to the menu
; Uses:  D0, D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:805-840
;---------------------------------------------------------------------------------------------------
GetIndex:
        TST.W     D1
        BEQ.S     GetIndex.NOINDEX              ; no menu has the number 0
        BSR.W     GetA1List                     ; A1 = the list
        MOVE.W    (A1),D2                       ; the last entry: the search goes from right to left
        BEQ.S     GetIndex.NOINDEX              ; no menus
GetIndex.GILOOP:
        MOVE.L    0(A1,D2.W),D0                 ; the entries, from right to left
        BEQ.S     GetIndex.NEXTINDEX            ; an entry without a handle
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D1                       ; the menu number is the first field
        BEQ.S     GetIndex.GOTINDEX             ; found
GetIndex.NEXTINDEX:
        SUBQ.W    #mlEntrySize,D2
        BNE.S     GetIndex.GILOOP
GetIndex.NOINDEX:
        MOVEQ     #0,D2
GetIndex.GOTINDEX:
        MOVE.W    D2,D0                         ; also sets the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; DeleteMenu                                                                                $00CAA2
;
; Removes a menu from the menu list. The menu stays in memory, because a different list can also
; have it. The menu bar does not change until DrawMenuBar.
;
; In:    4(SP).W  menu number
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:681-756. In 1994 Munger removes the entry, and the MBDF
;        calculates the
;        left edges. Submenus have their own list
;---------------------------------------------------------------------------------------------------
DeleteMenu:
        MOVE.W    4(SP),D1
        BSR.S     GetIndex
        BEQ.S     TwoBytExit                    ; not in the list
        BSR.W     GetA1List
        CMP.W     (A1),D0                       ; is it the last menu?
        BNE.S     DeleteMenu.notLast
        MOVE.W    menuLeft(A1,D0.W),lastRight(A1) ; yes: the bar now ends at the left edge of this menu
        BRA.S     DeleteMenu.OneLessMenu
DeleteMenu.notLast:
        MOVE.W    mlEntrySize+menuLeft(A1,D0.W),D2 ; left edge of the next title
        SUB.W     menuLeft(A1,D0.W),D2          ; D2 = width of this title
        SUB.W     D2,lastRight(A1)
        ; Move each entry after it down by one, and its title to the left by the width. The last
        ; step copies 6 bytes after the last entry. They do not matter, because the list is one
        ; entry shorter. If the list has 16 menus, these bytes are after the end of the block.
DeleteMenu.moveDown:
        MOVE.L    mlEntrySize(A1,D0.W),0(A1,D0.W) ; the handle
        MOVE.W    mlEntrySize+menuLeft(A1,D0.W),menuLeft(A1,D0.W) ; the left edge
        SUB.W     D2,menuLeft(A1,D0.W)          ; minus the width
        ADDQ.W    #mlEntrySize,D0
        CMP.W     (A1),D0
        BLE.S     DeleteMenu.moveDown
DeleteMenu.OneLessMenu:
        SUBQ.W    #mlEntrySize,(A1)             ; one less menu
TwoBytExit:
        ; The end of routines with 2 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawMBar                                                                                  $00CAE4
;
; Draws an empty menu bar without titles. InitWindows uses it after InitMenus. The MBDF then keeps
; the clipRgn of the Window Manager port on the menu bar.
;
; In:    none
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1047-1056
;---------------------------------------------------------------------------------------------------
DrawMBar:
        CLR.W     D0                            ; message 0 = draw
        MOVEQ     #-1,D1                        ; parameter -1 = without titles
        BSR.W     CallMBarProc
        RTS

;---------------------------------------------------------------------------------------------------
; DrawMenuBar                                                                               $00CAEE
;
; Draws the menu bar with the titles of all menus in the list.
;
; In:    none
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1058-1099. In 1994 the routine also calls HiliteMenu before and
;        after
;---------------------------------------------------------------------------------------------------
DrawMenuBar:
        BSET      #7,AlarmState                 ; the alarm flashes the apple: bit 7 = 1 records that the apple has its usual look
        CLR.W     D0                            ; message 0 = draw
        MOVEQ     #0,D1                         ; parameter 0 = with titles
        BSR.W     CallMBarProc
        RTS

;---------------------------------------------------------------------------------------------------
; HiliteMenu                                                                                $00CAFE
;
; Inverts the title of a menu, and puts the title that was inverted before back to normal. An
; application calls HiliteMenu(0) after it did the work of a menu command.
;
; In:    4(SP).W  menu number, 0 = no menu
; Out:   TheMenu  the menu with the inverted title, 0 = none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1169-1239. In 1994 the routine draws no title if the menu bar has
;        a
;        height of 3 or less
;---------------------------------------------------------------------------------------------------
HiliteMenu:
        MOVE.W    TheMenu,D1                    ; the menu that is inverted now
        BEQ.S     HiliteMenu.HLOn               ; none
        CMP.W     4(SP),D1                      ; the same menu?
        BEQ.S     HiliteMenu.HLDone             ; yes: nothing to draw
        BSR.W     GetIndex
        BEQ.S     HiliteMenu.HLOn               ; that menu is not in the list now
        MOVEQ     #0,D1                         ; high word 0 = normal
        MOVE.W    D0,D1                         ; low word = the offset of the entry
        MOVE.W    #5,D0                         ; message 5 = invert a title
        BSR.W     CallMBarProc
HiliteMenu.HLOn:
        MOVE.W    4(SP),D1                      ; the new title
        BSR.W     GetIndex
        BEQ.S     HiliteMenu.HLNone             ; 0, or not in the list
        SWAP      D0
        MOVE.W    #1,D0                         ; high word 1 = inverted
        SWAP      D0
        MOVE.L    D0,D1
        MOVE.W    #5,D0
        BSR.W     CallMBarProc
HiliteMenu.HLDone:
        MOVEA.L   (SP)+,A0                      ; the new menu goes into TheMenu
        MOVE.W    (SP)+,TheMenu                 ; the argument
        JMP       (A0)
        ; The number of a menu that is not in the list must not go into TheMenu.
HiliteMenu.HLNone:
        MOVEA.L   (SP)+,A0                      ; 0, or not in the list
        ADDQ.L    #2,SP
        CLR.W     TheMenu
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EnableItem                                                                                $00CB4A
;
; Makes a menu item available to the user. Item 0 is the full menu.
;
; This routine and DisableItem have a bug for items above 31. BSET in a register uses the bit number
; modulo 32. Thus a call for item 32 changes the full menu. The source of 1994 has a test for this.
;
; In:    4(SP).W  item number, 0 = the full menu
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1241-1263
;---------------------------------------------------------------------------------------------------
EnableItem:
        BSR.S     EnableFetch                   ; D0 = the item, D1 = the enable flags
        BSET      D0,D1
EnableCom:
        MOVE.L    D1,menuEnable(A0)
EnableItem.EnableDone:
        BRA.W     SIXBYTEXIT_MMGR

;---------------------------------------------------------------------------------------------------
; EnableFetch                                                                               $00CB56
;
; Gets the arguments for EnableItem and DisableItem.
;
; Name:  Apple, MenuMgr.a:1265
; In:    8(SP).W  item number: the stack also has the return address of the caller
;        $A(SP).L  menu handle
; Out:   A0.L  pointer to the menu
;        D0.W  item number
;        D1.L  the enable flags: bit 0 = the menu, bits 1 to 31 = the items
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1265-1271
;---------------------------------------------------------------------------------------------------
EnableFetch:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        MOVE.L    menuEnable(A0),D1
        RTS

;---------------------------------------------------------------------------------------------------
; DisableItem                                                                               $00CB66
;
; Makes a menu item gray. The user cannot select it. Item 0 is the full menu. EnableItem tells about
; a bug for items above 31.
;
; In:    4(SP).W  item number, 0 = the full menu
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1273-1289
;---------------------------------------------------------------------------------------------------
DisableItem:
        BSR.S     EnableFetch
        BCLR      D0,D1
        BRA.S     EnableCom

;---------------------------------------------------------------------------------------------------
; GetMenuPtr                                                                                $00CB6C
;
; Gets a menu from its offset in the menu list. If the menu or the list is not in memory, the system
; stops with error 84.
;
; Name:  Apple, MenuMgr.a:1291
; In:    D5.W  offset of the entry
; Out:   A0.L  pointer to the menu
;        A1.L  handle to the menu
; Uses:  A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:1291-1301
;---------------------------------------------------------------------------------------------------
GetMenuPtr:
        BSR.S     GetA0List
        MOVEA.L   0(A0,D5.W),A1
        TST.L     (A1)                          ; is the menu in memory?
        BEQ.S     ListPurged
        MOVEA.L   (A1),A0
        RTS

;---------------------------------------------------------------------------------------------------
; GetA0List                                                                                 $00CB7A
;
; Gets the address of the current menu list into A0. If the list is not in memory, the system stops
; with error 84.
;
; Name:  Apple, MenuMgr.a:1303
; In:    none
; Out:   A0.L  pointer to the list
; Uses:  A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1303-1317
;---------------------------------------------------------------------------------------------------
GetA0List:
        MOVEA.L   MenuList,A0

;---------------------------------------------------------------------------------------------------
; GetListPtr                                                                                $00CB7E
;
; Gets the address of a menu list from its handle, with the same test as GetA0List. SetMenuBar uses
; it for the new list.
;
; Name:  ours
; In:    A0.L  handle to a menu list
; Out:   A0.L  pointer to the list
; Uses:  A0
;---------------------------------------------------------------------------------------------------
GetListPtr:
        TST.L     (A0)
        BEQ.S     ListPurged                    ; not in memory
        MOVEA.L   (A0),A0
        RTS

;---------------------------------------------------------------------------------------------------
; GetA1List                                                                                 $00CB86
;
; Gets the address of the current menu list into A1. If the list is not in memory, the system stops
; with error 84.
;
; Name:  Apple, MenuMgr.a:1319
; In:    none
; Out:   A1.L  pointer to the list
; Uses:  A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:1319-1329
;---------------------------------------------------------------------------------------------------
GetA1List:
        MOVEA.L   MenuList,A1
        TST.L     (A1)
        BEQ.S     ListPurged
        MOVEA.L   (A1),A1
        RTS
ListPurged:
        MOVEQ     #menuPrgErr,D0                ; error 84: a menu was purged
        _SysError

;---------------------------------------------------------------------------------------------------
; TurnIndexOff                                                                              $00CB96
;
; Puts a menu title back to normal. The MBDF of this ROM ignores the difference between on and off:
; it inverts the title each time.
;
; Name:  Apple, MenuMgr.a:1145
; In:    D0.W  offset of the entry, 0 = the full menu bar
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1145-1167
;---------------------------------------------------------------------------------------------------
TurnIndexOff:
        MOVEQ     #0,D1                         ; 0 = normal
        BRA.S     TurnIndexCom

;---------------------------------------------------------------------------------------------------
; TurnIndexOn                                                                               $00CB9A
;
; Inverts a menu title.
;
; Name:  Apple, MenuMgr.a:1155
; In:    D0.W  offset of the entry, 0 = the full menu bar
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1155-1167
;---------------------------------------------------------------------------------------------------
TurnIndexOn:
        MOVEQ     #1,D1                         ; 1 = inverted
TurnIndexCom:
        SWAP      D1                            ; on or off goes into the high word
        MOVE.W    D0,D1                         ; the offset goes into the low word
        MOVE.W    #5,D0                         ; message 5 = invert a title
        BSR.W     CallMBarProc
        RTS

;---------------------------------------------------------------------------------------------------
; MenuSelect                                                                                $00CBAA
;
; Tracks the mouse in the menu bar and in the menus until the user releases the button. The result
; is the selected item. The application calls it after a click in the menu bar.
;
; The loop asks the MBDF which title is below the mouse. It opens a menu if the title changes. Below
; the menu bar, the menu definition routine (MDEF) finds the item. The title of the selected menu
; stays inverted until the application calls HiliteMenu(0).
;
; In:    4(SP).L  mouse position at the click, global coordinates
; Out:   8(SP).L  menu number in the high word, item number in the low word. 0 = no item, or an item
;        of a desk accessory. If the routine in MBarHook stops the call, the result is the menu
;        number with the item 0.
; Uses:  D0-D2, A0, A1, and what the menu bar and menu definition routines, the routines in
;        MBarHook, MenuHook and DeskHook, an FKEY resource, ResErrProc, EjectNotify, the window
;        definition functions, the grafProcs of the port and the JGNEFilter procedure change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1378-1727. In 1994 the routine also opens submenus
;---------------------------------------------------------------------------------------------------
MenuSelect:
        LINK.W    A6,#-$14                      ; 12 bytes for the fields. No code uses the other 8
        MOVEM.L   D3-D7/A3,-(SP)
        ; One long of zeros has 2 uses: its first word is the argument of HiliteMenu, and its second
        ; word is space for the result of WaitMouseUp.
        CLR.L     -(SP)
        _HiliteMenu                             ; no title is inverted
        CLR.L     msResult(A6)                  ; result = 0
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     MenuSelect.DONEMSELECT        ; the button is up
        PEA       -msPort(A6)                   ; the port of the caller
        _GetPort
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        CLR.W     D5                            ; D5 = the menu below the mouse, as an offset in the menu list
        CLR.W     D4                            ; D4 = the open menu, 0 = none
        MOVE.L    msStart(A6),D3                ; D3 = mouse position
        ; The loop. Ask the MBDF for the title at the mouse position.
MenuSelect.MSLoop:
        MOVE.W    #1,D0                         ; message 1 = hit test
        MOVE.L    D3,D1
        BSR.W     CallMBarProc
        TST.L     D0
        BMI.W     MenuSelect.SameMenu           ; negative: not in the menu bar
        ; A bug: with 0, the routine does not close the open menu and does not clear the item. The
        ;        user moves the mouse from an item to the part of the bar without titles, and
        ;        releases the button there. The program then gets the item. The 1994 source removes
        ;        the menu and the result (MenuMgr.a:1559-1569).
        BEQ.W     MenuSelect.NextMouse          ; 0: in the menu bar, but not on a title
        MOVE.L    D0,D5                         ; a title: its offset
        BSR.W     GetMenuPtr
        MOVE.W    (A0),msResult(A6)             ; the menu number goes into the result
        CMP.W     D5,D4                         ; is this menu open?
        BEQ.W     MenuSelect.SameMenu
        ; The mouse is on a new title. Close the open menu, and open the new one.
        TST.W     D4
        BEQ.S     MenuSelect.openMenu           ; no menu is open
        BSR.W     RestoreBits                   ; remove the menu from the screen
        MOVE.W    D4,D0
        BSR.S     TurnIndexOff                  ; its title back to normal
MenuSelect.openMenu:
        MOVE.W    D5,D4
        CLR.W     msResult+2(A6)                ; item = 0
        TST.W     D5
        BEQ.S     MenuSelect.noMenu
        MOVE.W    D5,D0
        BSR.S     TurnIndexOn                   ; invert the title
        ; MBarHook: an application can add work before the menu opens. The hook must remove its
        ;           argument. A result that is not 0 stops MenuSelect.
        ; A bug: if the hook stops MenuSelect, the title stays inverted and TheMenu stays 0. The
        ; result then has the menu number and item 0. The argument points to the menu rectangle, but
        ; DrawTheMenu sets that rectangle only below. The hook thus gets the rectangle of the menu
        ; before, or no data at the first menu.
        MOVE.L    MBarHook,D0
        BEQ.S     MenuSelect.draw               ; no hook
        MOVEA.L   D0,A0
        PEA       -msMenuRect(A6)               ; the menu rectangle, but not of this menu
        JSR       (A0)
        TST.W     D0
        BNE.S     MenuSelect.DONEMS             ; stop
MenuSelect.draw:
        BSR.W     DrawTheMenu                   ; draw the menu
        ; The mouse is in the open menu or out of it: the MDEF finds the item and inverts it.
MenuSelect.SameMenu:
        TST.W     D5
MenuSelect.noMenu:
        BEQ.S     MenuSelect.NextMouse          ; no menu is open
        PEA       -msMenuRect(A6)
        _ClipRect                               ; the MDEF can draw only in the menu
        BSR.W     GetMenuPtr
        MOVE.W    #mChooseMsg,-(SP)
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; menu rectangle
        MOVE.L    D3,-(SP)                      ; mouse position
        PEA       msResult+2(A6)                ; the item number, the MDEF changes it
        BSR.W     GetTheMProc                   ; A0 = the MDEF
        JSR       (A0)
        BSR.W     UnlockMProc                   ; unlock the MDEF
        BSR.W     FullClip
        ; Read the mouse again. The loop ends when the button is up.
MenuSelect.NextMouse:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.S     MenuSelect.MouseUp            ; the button is up
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP)+,D3                      ; D3 = mouse position
        MOVE.L    MenuHook,D0                   ; a hook of the application, called at each loop
        BEQ.S     MenuSelect.NoMenuHook
        MOVEA.L   D0,A0
        JSR       (A0)
MenuSelect.NoMenuHook:
        BRA.W     MenuSelect.MSLoop
        ; The button is up. Flash the selected item and close the menu.
MenuSelect.MouseUp:
        TST.W     D5
        BEQ.S     MenuSelect.NOFLASH            ; no menu was open
        BSR.W     FlashFeedBack
        BSR.S     RestoreBits
MenuSelect.NOFLASH:
        TST.W     msResult+2(A6)                ; the item
        BNE.S     MenuSelect.SetTheMenu
        CLR.W     msResult(A6)                  ; no item: the menu number is 0 also
        MOVE.W    D5,D0
        BEQ.S     MenuSelect.SetTheMenu
        BSR.W     TurnIndexOff                  ; the title back to normal
        ; A negative menu number is a menu of a desk accessory. MBarEnable is negative if a desk
        ; accessory owns the full menu bar.
MenuSelect.SetTheMenu:
        MOVE.W    msResult(A6),TheMenu
        BMI.S     MenuSelect.DoSysMenu
        TST.W     MBarEnable
        BMI.S     MenuSelect.DoSysMenu
MenuSelect.DONEMS:
        MOVE.L    -msPort(A6),-(SP)             ; the port of the caller
        _SetPort
MenuSelect.DONEMSELECT:
        MOVEM.L   (SP)+,D3-D7/A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        MOVEQ     #0,D1                         ; the program OverVue must have 0 in D1 (MenuMgr.a:226-227)
        RTS
MenuSelect.DoSysMenu:
        MOVE.L    msResult(A6),-(SP)            ; the menu of a desk accessory
        _SystemMenu                             ; the desk accessory gets the command
        CLR.L     msResult(A6)                  ; nothing for the application
        BRA.S     MenuSelect.DONEMS

;---------------------------------------------------------------------------------------------------
; RestoreBits                                                                               $00CCBC
;
; Removes the open menu from the screen. The MBDF has a copy of the pixels that were behind the
; menu, if there was memory for it. If not, it draws the windows in that area again.
;
; Name:  Apple, MenuMgr.a:2522
; In:    D4.W  offset of the menu in the menu list. The MBDF also gets the high word of D4, but
;        MenuSelect does not set it
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
;---------------------------------------------------------------------------------------------------
RestoreBits:
        MOVEM.L   D4/A2-A4,-(SP)
        MOVE.W    #8,D0                         ; message 8 = put back the pixels
        MOVE.L    D4,D1
        BSR.W     CallMBarProc
        MOVEM.L   (SP)+,D4/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; DrawTheMenu                                                                               $00CCD0
;
; Opens a menu: the MBDF keeps the pixels behind it and draws an empty box with a shadow. Then the
; MDEF draws the items.
;
; Name:  Apple, MenuMgr.a:2643
; In:    D4.W  offset of the menu for the MBDF. The MBDF also gets the high word of D4, but
;        MenuSelect does not set it
;        D5.W  the same offset, for GetMenuPtr
;        A6.L  the stack frame of MenuSelect
; Out:   -msMenuRect(A6)  the menu rectangle, 8 bytes
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:2643-2734. In 1994 5 menus can be open, and the MBDF has different
;        messages for the rectangle and for the pixels behind the menu
;---------------------------------------------------------------------------------------------------
DrawTheMenu:
        MOVEM.L   D4/A2-A4,-(SP)
        MOVE.W    #7,D0                         ; message 7 = open the box
        MOVE.L    D4,D1
        BSR.W     CallMBarProc
        MOVEA.L   D0,A0                         ; the result is a pointer to the menu rectangle
        MOVE.L    (A0),-msMenuRect(A6)          ; copy it into the stack frame
        MOVE.L    botRight(A0),-msMenuRect+4(A6)
        PEA       -msMenuRect(A6)
        _ClipRect
        CLR.W     -(SP)                         ; message 0 = draw
        BSR.W     GetMenuPtr
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; menu rectangle
        SUBQ.W    #8,SP                         ; mouse position and item pointer: the MDEF ignores them
        BSR.S     GetTheMProc
        JSR       (A0)
        BSR.S     UnlockMProc
        MOVEM.L   (SP)+,D4/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; GetTheMProc                                                                               $00CD0A
;
; Gets the address of the menu definition routine (MDEF) of a menu. It loads the MDEF if it is not
; in memory, and locks it. It does not examine the result of the load. The caller pushes the
; arguments first, and then calls A0.
;
; If the menu has no MDEF, the result is the address of NullMDEFProc.
;
; Name:  Apple, from a comment in MenuMgr.a:2745
; In:    A0.L  pointer to the menu
; Out:   A0.L  address of the code to call
; Uses:  D0, A0, and what ResErrProc changes
;---------------------------------------------------------------------------------------------------
GetTheMProc:
        MOVE.L    menuDefHandle(A0),D0
        LEA       NullMDEFProc(PC),A0           ; LEA does not change the condition codes
        BEQ.S     GetTheMProc.done              ; no MDEF
        MOVEA.L   D0,A0
        MOVE.L    A0,-(SP)
        _LoadResource                           ; LoadResource keeps A0
        _HLock
        MOVEA.L   (A0),A0
GetTheMProc.done:
        RTS

;---------------------------------------------------------------------------------------------------
; NullMDEFProc                                                                              $00CD20
;
; Takes the place of an MDEF that does not exist. It only removes the arguments.
;
; This routine has a bug. The arguments of an MDEF have 18 bytes: message 2, menu 4, rectangle 4,
; point 4, item 4. The routine removes only 12. The caller then continues with 6 bytes too many on
; the stack. CalcMenuSize thus gets a wrong menu handle for its last step, and DrawTheMenu returns
; to a wrong address.
;
; Name:  Apple, MenuMgrPatchII.a:266
; In:    4(SP)  the arguments for an MDEF
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
NullMDEFProc:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; 18 bytes are correct
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; UnlockMProc                                                                               $00CD28
;
; Unlocks the MDEF of a menu in the menu list.
;
; Name:  Apple, from a comment in MenuMgr.a:2745
; In:    D5.W  offset of the menu in the menu list
; Out:   none
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
UnlockMProc:
        BSR.W     GetMenuPtr

;---------------------------------------------------------------------------------------------------
; UnlkMDef                                                                                  $00CD2C
;
; Unlocks the MDEF of a menu.
;
; Name:  Apple, from a comment in MenuMgr.a:2745
; In:    A0.L  pointer to the menu
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
UnlkMDef:
        MOVE.L    menuDefHandle(A0),D0
        BEQ.S     UnlkMDef.done                 ; no MDEF
        MOVEA.L   D0,A0
        _HUnlock
UnlkMDef.done:
        RTS

;---------------------------------------------------------------------------------------------------
; FlashFeedBack                                                                             $00CD38
;
; Flashes the selected menu item. The user sets the number of flashes in the Control Panel.
;
; A trick makes the flash: the MDEF gets the mouse position 0,0, which is out of the menu, and
; removes the mark. Then it gets the real position and inverts the item again.
;
; Name:  Apple, MenuMgr.a:2814
; In:    D3.L  last mouse position
;        D5.W  offset of the menu
;        A6.L  the stack frame of MenuSelect
; Out:   none
; Uses:  D0, D1, A0, A1, and what the menu definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:2814-2847
;---------------------------------------------------------------------------------------------------
FlashFeedBack:
        MOVE.W    D4,-(SP)
        MOVE.W    MenuFlash,D4                  ; D4 = number of flashes
        BEQ.S     FlashFeedBack.FLASHDONE       ; 0: no flash
        MOVE.W    msResult+2(A6),ToolScratch    ; the item that is inverted, for the MDEF
        BEQ.S     FlashFeedBack.FLASHDONE       ; no item
        PEA       -msMenuRect(A6)               ; the menu rectangle
        _ClipRect
FlashFeedBack.FLASHLOOP:
        MOVEQ     #0,D1                         ; position 0,0: no item
        BSR.S     CallChoose
        MOVE.L    D3,D1                         ; the real position: the item again
        BSR.S     CallChoose
        SUBQ.W    #1,D4
        BNE.S     FlashFeedBack.FLASHLOOP
        BSR.S     FullClip                      ; clip to the full screen
FlashFeedBack.FLASHDONE:
        MOVE.W    (SP)+,D4
        RTS

;---------------------------------------------------------------------------------------------------
; FullClip                                                                                  $00CD60
;
; Sets the clipRgn of the Window Manager port to the full screen.
;
; In:    none
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:2849-2865. In 1994 the routine uses the region wideOpen
;---------------------------------------------------------------------------------------------------
FullClip:
        MOVEA.L   WMgrPort,A0
        PEA       portRect(A0)
        _ClipRect
        RTS

;---------------------------------------------------------------------------------------------------
; CallChoose                                                                                $00CD6C
;
; Tells the MDEF to find and invert the item at a given position. Then it waits for 3 vertical
; blank interrupts, thus the user sees the flash.
;
; Name:  Apple, MenuMgr.a:2792
; In:    D1.L  mouse position
;        D5.W  offset of the menu
;        A6.L  the stack frame of MenuSelect
;        ToolScratch.W  the item that is inverted
; Out:   ToolScratch.W  the new inverted item
; Uses:  D0, A0, A1, and what the menu definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:2792-2812
;---------------------------------------------------------------------------------------------------
CallChoose:
        MOVE.W    #mChooseMsg,-(SP)
        BSR.W     GetMenuPtr
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; menu rectangle
        MOVE.L    D1,-(SP)
        PEA       ToolScratch                   ; item number
        BSR.S     GetTheMProc
        JSR       (A0)
        BSR.S     UnlockMProc
        MOVE.L    Ticks,D0
        ADDQ.L    #3,D0                         ; 3 ticks = 1/20 second
CallChoose.wait:
        CMP.L     Ticks,D0
        BGT.S     CallChoose.wait
        RTS

;---------------------------------------------------------------------------------------------------
; GetMenuBar                                                                                $00CD94
;
; Makes a copy of the current menu list. An application can change the menu bar and later put the
; first one back with SetMenuBar.
;
; The copy has the menu handles, not the menus. The routine does not examine the result of
; NewHandle.
;
; In:    none
; Out:   4(SP).L  handle to the copy
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:2883-2946. In 1994 HandToHand makes the copy, because the list
;        can have
;        different sizes. The copy has no system menus
;---------------------------------------------------------------------------------------------------
GetMenuBar:
        ; A bug: there is no test for MenuList = 0, thus before InitMenus. GetA0List then uses the
        ;        long at address 0 as the address of the list (MenuMgr.a:158-164, 2936-2938).
        BSR.W     InitMList                     ; A0 = a new empty list
        MOVE.L    A0,4(SP)                      ; result
        MOVEA.L   (A0),A1                       ; A1 = the destination
        BSR.W     GetA0List                     ; A0 = the current list
CopyMList:
        ; Copy a menu list: A0 = source, A1 = destination.
        MOVEQ     #$66,D0                       ; all 102 bytes
        _BlockMove
        RTS

;---------------------------------------------------------------------------------------------------
; SetMenuBar                                                                                $00CDA8
;
; Copies a menu list into the current menu list. The menu bar on the screen changes only at the next
; DrawMenuBar.
;
; In:    4(SP).L  handle to a menu list
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:2967-3000. In 1994 the routine disposes of the current list, and
;        uses
;        a copy of the given list
;---------------------------------------------------------------------------------------------------
SetMenuBar:
        MOVEA.L   4(SP),A0
        BSR.W     GetListPtr                    ; A0 = the new list
        BSR.W     GetA1List                     ; A1 = the current list
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        BRA.S     CopyMList

;---------------------------------------------------------------------------------------------------
; DisposeMenu                                                                               $00CDB8
;
; Removes a menu from memory. The application must first remove it from the menu list with
; DeleteMenu.
;
; The routine reads bit 5 of the master pointer, the resource flag. This is correct only with 24-bit
; addresses, where the Memory Manager keeps its flags in the high byte. The source of 1994 asks the
; Resource Manager.
;
; In:    4(SP).L  menu handle
; Out:   none
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/MenuMgr/MenuMgr.a:3028-3060
;---------------------------------------------------------------------------------------------------
DisposeMenu:
        ; A bug: the master pointer of a purged menu is 0, and has no resource flag. The routine
        ;        then releases a handle that the resource map keeps. The 1994 source calls
        ;        _ReleaseResource for each menu first (MenuMgr.a:3037-3054).
        MOVEA.L   4(SP),A0
        BTST      #5,(A0)                       ; does the menu come from a resource file?
        BEQ.S     DisposeMenu.block             ; no: NewMenu made it. A purged resource also comes here
        MOVE.L    A0,-(SP)
        _ReleaseResource
        BRA.S     DisposeMenu.done
DisposeMenu.block:
        _DisposHandle
DisposeMenu.done:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; FlashMenuBar                                                                              $00CDCE
;
; Inverts the title of a menu or the full menu bar. One more call puts it back. SystemBeep calls it
; 2 times with 0 if it makes no sound, but only after InitWindows.
;
; If the menu number is not in the menu list, the menu bar does not change. This is different from
; Inside Macintosh, which tells of a change of the full menu bar.
;
; The MBDF changes the clipRgn of the Window Manager port. Thus the routine makes a copy of this
; region and puts it back at the end.
;
; The word barFlash is there to record if the full bar is inverted. But the MBDF puts the rectangle
; of an open menu into the same bytes. The error has no effect, because the MBDF inverts the bar at
; each call and ignores the difference between on and off.
;
; In:    4(SP).W  menu number, 0 = the full menu bar
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1101-1143. In 1994 only one title can be inverted. For a menu
;        number,
;        the routine clears that title or calls HiliteMenu
;---------------------------------------------------------------------------------------------------
FlashMenuBar:
        MOVE.L    D4,-(SP)
        MOVEA.L   WMgrPort,A0
        MOVEA.L   clipRgn(A0),A0                ; the clipRgn
        MOVE.L    A0,-(SP)
        _HandToHand                             ; A0 = a copy
        MOVE.L    (SP)+,D0
        ; Put the arguments for the 2 traps at the end on the stack now: first for DisposRgn, and
        ; then for CopyRgn.
        MOVE.L    A0,-(SP)                      ; for DisposRgn
        MOVE.L    A0,-(SP)                      ; for CopyRgn: the source
        MOVE.L    D0,-(SP)                      ; for CopyRgn: the destination
        MOVE.W    $14(SP),D1                    ; the menu number
        BEQ.S     FlashMenuBar.FlashWholeBar    ; the full menu bar
        BSR.W     GetIndex
        BEQ.S     FlashMenuBar.restoreClip      ; not in the list
        CMP.W     TheMenu,D1                    ; is the title inverted?
        BEQ.S     FlashMenuBar.titleOff
        BSR.W     TurnIndexOn
        BRA.S     FlashMenuBar.restoreClip
FlashMenuBar.titleOff:
        BSR.W     TurnIndexOff                  ; a bug: TheMenu stays. HiliteMenu(0) then inverts the title again
FlashMenuBar.restoreClip:
        _CopyRgn                                ; put back the clipRgn
        _DisposRgn                              ; dispose of the copy
        MOVE.L    (SP)+,D4
        BRA.W     TwoBytExit                    ; remove 2 bytes of arguments
FlashMenuBar.FlashWholeBar:
        MOVEQ     #0,D0                         ; offset 0 = the full menu bar
        NOT.W     barFlash                      ; change between on and off
        BEQ.S     FlashMenuBar.barOff
        BSR.W     TurnIndexOn
        BRA.S     FlashMenuBar.restoreClip
FlashMenuBar.barOff:
        BSR.W     TurnIndexOff
        BRA.S     FlashMenuBar.restoreClip

;---------------------------------------------------------------------------------------------------
; CallMBarProc                                                                              $00CE1E
;
; Calls the menu bar definition routine (MBDF). It draws the menu bar, finds the title below the
; mouse, and opens the menus.
;
; The routine gets the MBDF from the Resource Manager at each call and always asks for number 0. A
; variant number from the menu list goes to the MBDF. It does not examine the result of GetResource.
; The constant 0 is a fault: the MBDF that a program gives to InitProcMenu gets no call. A patch of
; Apple for the SE reads the number from the menu list (Patches/PatchSEROM.a:2182-2220). It also
; restores the lock state of the MBDF.
;
; Name:  Apple, MenuMgr.a:622
; In:    D0.W  message: 0 = draw, 1 = hit test, 2 = calculate the left edges, 3 = initialize, 5 =
;        invert a title or the full bar, 6 = height, 7 = open a menu, 8 = close a menu
;        D1.L  parameter for the MBDF
; Out:   D0.L  result of the MBDF
; Uses:  D0, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:622-679
;---------------------------------------------------------------------------------------------------
CallMBarProc:
        CLR.L     -(SP)                         ; space for the result
        MOVEA.L   MenuList,A0                   ; the menu list
        MOVEA.L   (A0),A0
        MOVE.W    mbResID(A0),-(SP)             ; variant
        MOVE.W    D0,-(SP)                      ; message
        MOVE.L    D1,-(SP)                      ; parameter
        SUBQ.W    #4,SP
        MOVE.L    #'MBDF',-(SP)
        CLR.W     -(SP)                         ; always number 0
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data
        _GetResource
        MOVE.L    (SP)+,barProc
        MOVEA.L   barProc,A0
        _HLock
        MOVEA.L   barProc,A0
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVEA.L   barProc,A0
        _HUnlock
        MOVE.L    (SP)+,D0                      ; result of the MBDF
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemRecord                                                                             $00CE5C
;
; Finds an item in the data of a menu. After the menu title, each item has its text, then 4 bytes:
; icon, command key, mark and style. A text with length 0 ends the list.
;
; There is a fault after an item with 251 characters or more. The sum of 5 and the length is then
; more than 255, and the next MOVE.B keeps the high byte of D1. Thus the step from the next item is
; 256 bytes too long. If the caller wants this next item, A0 is correct, but A1 is 256 too high.
; The 1994 source has the same fault.
;
; Name:  Apple, MenuMgr.a:3224
; In:    A0.L  pointer to the menu
;        D0.W  item number, 1 = the first
; Out:   A0.L  pointer to the text of the item, 0 = not found
;        A1.L  pointer to the 4 bytes after the text, 0 = not found
;        D1.L  if not found, the address of the byte that ends the list. For an item number of
;        0 or less, D1 gets the A1 of the caller.
;        The condition codes are "equal" if there is no such item.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3224-3270
;---------------------------------------------------------------------------------------------------
GetItemRecord:
        TST.W     D0
        BLE.S     GetItemRecord.NOITEM          ; 0 and negative numbers are not items
        MOVEQ     #0,D1
        LEA       menuData(A0),A1
        MOVE.B    (A1)+,D1                      ; length of the title
        ADDA.W    D1,A1                         ; A1 = the first item
GetItemRecord.GETILOOP:
        SUBQ.W    #1,D0
        BEQ.S     GetItemRecord.GOTITEM         ; this is the item
        MOVE.B    (A1),D1
        BEQ.S     GetItemRecord.NOITEM          ; the end of the list
        ADDQ.W    #5,D1                         ; the length byte, the text and 4 bytes
        ADDA.W    D1,A1
        BRA.S     GetItemRecord.GETILOOP
GetItemRecord.NOITEM:
        MOVE.L    A1,D1                         ; the end, for a caller that adds an item
        SUBA.L    A0,A0
        MOVEA.L   A0,A1
        MOVE.L    A0,D0                         ; sets the condition codes
        RTS
GetItemRecord.GOTITEM:
        TST.B     (A1)
        BEQ.S     GetItemRecord.NOITEM          ; one number after the last item
        MOVEA.L   A1,A0                         ; the text
        MOVE.B    (A1)+,D1
        ADDA.W    D1,A1                         ; the bytes after it
        RTS

;---------------------------------------------------------------------------------------------------
; SetItemProperty                                                                           $00CE8E
;
; Writes one of the 4 bytes of a menu item. A change of the icon, the command key or the style can
; change the size of the menu. Thus the routine then marks the size as not known. A change of the
; mark does not do this.
;
; Name:  Apple, MenuMgr.a:3196
; In:    D2.W  which byte: itemIcon, itemCmd, itemMark or itemStyle
;        5(SP).B  the new value, the low byte of a word
;        6(SP).W  item number
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3196-3222
;---------------------------------------------------------------------------------------------------
SetItemProperty:
        MOVEA.L   8(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    6(SP),D0
        BSR.S     GetItemRecord
        BEQ.S     TWOPARMEXIT_MMGR              ; no such item
        MOVE.B    5(SP),0(A1,D2.W)
        SUBQ.W    #itemMark,D2
        BEQ.S     TWOPARMEXIT_MMGR              ; the mark: the size stays
        MOVE.L    8(SP),-(SP)
        BSR.W     DirtyMenuSize
TWOPARMEXIT_MMGR:
        ; The end of routines with 8 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetItemProperty                                                                           $00CEB4
;
; Reads one of the 4 bytes of a menu item into a word of the caller. If the menu has no such item,
; the routine clears only the high byte of the word. The low byte then keeps its previous value.
;
; Name:  Apple, MenuMgr.a:3172
; In:    D2.W  which byte: itemIcon, itemCmd, itemMark or itemStyle
;        4(SP).L  pointer to the word for the result
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   the word  the value
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3172-3194
;---------------------------------------------------------------------------------------------------
GetItemProperty:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.S     GetItemRecord
        MOVEA.L   4(SP),A0
        CLR.B     (A0)                          ; high byte = 0
        MOVE.L    A1,D0
        BEQ.S     TenBytExit_MMGR               ; no such item
        MOVE.B    0(A1,D2.W),1(A0)              ; low byte = the value
TenBytExit_MMGR:
        ; The end of routines with 10 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetItemIcon                                                                               $00CED8
;
; Gets the icon number of a menu item.
;
; In:    4(SP).L  pointer to the word for the result
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   the word  icon number, 0 = no icon
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3102-3110
;---------------------------------------------------------------------------------------------------
GetItemIcon:
        MOVEQ     #itemIcon,D2
        BRA.S     GetItemProperty

;---------------------------------------------------------------------------------------------------
; SetItemIcon                                                                               $00CEDC
;
; Sets the icon number of a menu item.
;
; In:    4(SP).W  icon number, 0 = no icon
;        6(SP).W  item number
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3142-3150
;---------------------------------------------------------------------------------------------------
SetItemIcon:
        MOVEQ     #itemIcon,D2
        BRA.S     SetItemProperty

;---------------------------------------------------------------------------------------------------
; GetItemStyle                                                                              $00CEE0
;
; Gets the text style of a menu item.
;
; In:    4(SP).L  pointer to the word for the result
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   the word  the style bits
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3122-3130
;---------------------------------------------------------------------------------------------------
GetItemStyle:
        MOVEQ     #itemStyle,D2
        BRA.S     GetItemProperty

;---------------------------------------------------------------------------------------------------
; SetItemStyle                                                                              $00CEE4
;
; Sets the text style of a menu item.
;
; In:    4(SP).W  the style bits, in the low byte
;        6(SP).W  item number
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3162-3170
;---------------------------------------------------------------------------------------------------
SetItemStyle:
        MOVEQ     #itemStyle,D2
        BRA.S     SetItemProperty

;---------------------------------------------------------------------------------------------------
; GetItemMark                                                                               $00CEE8
;
; Gets the mark of a menu item, for example the check mark.
;
; In:    4(SP).L  pointer to the word for the result
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   the word  the mark, 0 = no mark
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3092-3100
;---------------------------------------------------------------------------------------------------
GetItemMark:
        MOVEQ     #itemMark,D2
        BRA.S     GetItemProperty

;---------------------------------------------------------------------------------------------------
; SetItemMark                                                                               $00CEEC
;
; Sets the mark of a menu item. CheckItem also comes here.
;
; In:    4(SP).W  the mark in the low byte, 0 = no mark
;        6(SP).W  item number
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3132-3140
;---------------------------------------------------------------------------------------------------
SetItemMark:
        MOVEQ     #itemMark,D2
        BRA.S     SetItemProperty

;---------------------------------------------------------------------------------------------------
; CheckItem                                                                                 $00CEF0
;
; Puts a check mark at a menu item, or removes the mark. The routine replaces the Boolean argument
; on the stack with the correct mark, and continues in SetItemMark.
;
; In:    4(SP).B  not 0 = check mark, 0 = no mark
;        6(SP).W  item number
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3077-3090
;---------------------------------------------------------------------------------------------------
CheckItem:
        TST.B     4(SP)
        BEQ.S     CheckItem.CNOMARK
        MOVE.W    #checkMark,4(SP)
        BRA.S     SetItemMark
CheckItem.CNOMARK:
        CLR.W     4(SP)                         ; noMark
        BRA.S     SetItemMark

;---------------------------------------------------------------------------------------------------
; UpChar                                                                                    $00CF04
;
; Changes a letter to upper case. MenuKey uses it, because Command-C and Command-Shift-C are the
; same command.
;
; Name:  Apple, MenuMgr.a:3671
; In:    D0.B  character
; Out:   D0.B  the upper case character
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
UpChar:
        MOVE.B    D0,-(SP)                      ; the string of UprString is one byte on the stack
        MOVEA.L   SP,A0
        MOVEQ     #1,D0                         ; length
        _UprString +$0200                       ; the flag also removes the accents
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MenuKey                                                                                   $00CF10
;
; Finds the menu item for a Command key. The result has the same form as that of MenuSelect. The
; routine examines the menus from right to left and ignores disabled menus and items.
;
; This routine has 3 bugs. If the menu list is empty, the routine uses the header of the list as a
; menu handle. Items above 31 have no enable bit, and BTST reads bits 0 to 31 again for them. For a
; menu of a desk accessory, see the comment at the end.
;
; In:    4(SP).W  the character, in the low byte
; Out:   6(SP).L  menu number in the high word, item number in the low word. 0 = no item, or an item
;        of a desk accessory.
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:3720-3867. In 1994 the routine has only the first of the 3
;        bugs, and it also finds items in submenus
;---------------------------------------------------------------------------------------------------
MenuKey:
        MOVEM.L   D3-D5/A3,-(SP)
        MOVE.B    $15(SP),D0                    ; the character
        BSR.S     UpChar
        MOVE.B    D0,D4                         ; D4 = the character in upper case
        BSR.W     GetA0List
        MOVE.W    (A0),D5                       ; D5 = the offset of the last menu. No test for 0 is here
MenuKey.KEYBARLOOP:
        BSR.W     GetMenuPtr                    ; the next menu
        MOVEA.L   A0,A3                         ; A3 = the menu
        BTST      #0,menuEnable+3(A3)           ; bit 0 of the flags = the full menu
        BEQ.S     MenuKey.NEXTBAR               ; disabled
        MOVEQ     #1,D3                         ; D3 = item number
MenuKey.KEYITEMLOOP:
        MOVE.L    menuEnable(A3),D0             ; the enable flags
        BTST      D3,D0
        BEQ.S     MenuKey.KEYNEXTITEM           ; disabled
        MOVEA.L   A3,A0
        MOVE.W    D3,D0
        BSR.W     GetItemRecord
        BEQ.S     MenuKey.NEXTBAR               ; no more items
        MOVE.B    itemCmd(A1),D0                ; the Command key of the item
        BSR.S     UpChar
        CMP.B     D0,D4
        BEQ.S     MenuKey.GOTMKEY               ; found
MenuKey.KEYNEXTITEM:
        ADDQ.W    #1,D3                         ; the next item
        BRA.S     MenuKey.KEYITEMLOOP
MenuKey.NEXTBAR:
        SUBQ.W    #6,D5                         ; the menu to the left
        BNE.S     MenuKey.KEYBARLOOP
        CLR.L     $16(SP)                       ; no item: result = 0
MenuKey.MKEYDONE:
        MOVEM.L   (SP)+,D3-D5/A3
        BRA.W     TwoBytExit
        ; Found. Invert the title of the menu, for the user to see which menu has the command.
MenuKey.GOTMKEY:
        BSR.W     GetMenuPtr
        MOVE.W    (A0),D0                       ; menu number
        SWAP      D0
        MOVE.W    D3,D0
        MOVE.L    D0,$16(SP)                    ; result = menu and item
        SWAP      D0
        MOVE.W    D0,-(SP)
        _HiliteMenu
        ; A desk accessory gets its commands from SystemMenu. A negative menu number is its menu,
        ; and a negative MBarEnable tells that it owns the full menu bar.
        TST.W     MBarEnable
        BMI.S     MenuKey.DeskMKey              ; it owns the full bar
        MOVE.L    $16(SP),D0
        BPL.S     MenuKey.MKEYDONE              ; the menu of the application
        ; This is a bug: from the branch at $00CF7A, D0 does not have the result, because HiliteMenu
        ; changed it. SystemMenu finds the correct desk accessory from MBarEnable, but gives it a
        ; wrong menu and item.
MenuKey.DeskMKey:
        MOVE.L    D0,-(SP)                      ; the menu of a desk accessory
        _SystemMenu
        CLR.L     $16(SP)                       ; nothing for the application
        BRA.S     MenuKey.MKEYDONE

;---------------------------------------------------------------------------------------------------
; GetItem                                                                                   $00CF8C
;
; Gets the text of a menu item. If there is no such item, the text is empty.
;
; In:    4(SP).L  pointer to the string for the result, 256 bytes
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   the string  the text
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3952-3979
;---------------------------------------------------------------------------------------------------
GetItem:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.W     GetItemRecord
        MOVEA.L   4(SP),A1                      ; MOVEA does not change the condition codes
        BEQ.S     GetItem.NOITEM1               ; no such item
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.W    #1,D0                         ; length byte + text
        _BlockMove
GetItem.DONEGI:
        BRA.W     TenBytExit_MMGR               ; remove 10 bytes of arguments
GetItem.NOITEM1:
        CLR.B     (A1)                          ; an empty string
        BRA.S     GetItem.DONEGI

;---------------------------------------------------------------------------------------------------
; DirtyMenuSize                                                                             $00CFB0
;
; Marks the size of a menu as not known. The MBDF calculates the size again before it opens the
; menu.
;
; Name:  Apple, MenuMgr.a:1986
; In:    4(SP).L  menu handle
; Out:   none
; Uses:  A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1985-1998
;---------------------------------------------------------------------------------------------------
DirtyMenuSize:
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    #-1,menuWidth(A0)             ; width and height = -1
        BRA.S     StripIt

;---------------------------------------------------------------------------------------------------
; CalcMenuSize                                                                              $00CFC0
;
; Asks the MDEF to calculate the width and the height of a menu.
;
; In:    4(SP).L  menu handle
; Out:   menuWidth and menuHeight of the menu
; Uses:  D0, A0, and what the menu definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:2001-2029. In 1994 the routine also sets the port
;---------------------------------------------------------------------------------------------------
CalcMenuSize:
        ; A bug: the routine unlocks the MDEF at its end. If the MDEF makes this call, its code has
        ;        no lock while it operates. A patch of Apple keeps the state of the lock
        ;        (MenuMgrPatch.a:174-190).
        MOVE.W    #mSizeMsg,-(SP)
        MOVEA.L   6(SP),A0
        MOVE.L    A0,-(SP)                      ; menu handle
        CLR.L     -(SP)                         ; the rectangle, the point and the item are not important here
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVEA.L   (A0),A0
        BSR.W     GetTheMProc
        JSR       (A0)
        MOVEA.L   4(SP),A0                      ; the menu again: the MDEF can move memory
        MOVEA.L   (A0),A0
        BSR.W     UnlkMDef
StripIt:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
        ; No code comes to these 6 instructions: the ROM has no branch, address or trap for them.
        ; They test if an item is enabled. A3 has the menu handle, D4 the item number. The same 16
        ; bytes are the last part of EnableTest in MDEF 0 ($038F10).
        MOVEA.L   (A3),A0
        MOVE.L    menuEnable(A0),D0
        BTST      D4,D0
        BEQ.S     CalcMenuSize.exit             ; not enabled: the condition code is "equal"
        BTST      #0,D0                         ; the full menu
CalcMenuSize.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; NewMenu                                                                                   $00CFF6
;
; Makes an empty menu with a title. The menu uses MDEF 0. GetResource finds it in a file of the
; program, in the ROM or in the System file. The routine does not examine the result of NewHandle or
; GetResource.
;
; In:    4(SP).L  pointer to the title
;        8(SP).W  menu number
; Out:   $A(SP).L  menu handle
; Uses:  D0, D1, A0, A1, and what ResErrProc changes
; Apple: Toolbox/MenuMgr/MenuMgr.a:3981-4035
;---------------------------------------------------------------------------------------------------
NewMenu:
        MOVEQ     #0,D1
        MOVEQ     #menuBlkSize+2,D0             ; the fixed fields, the length byte of the title and the byte that ends the list
        MOVEA.L   4(SP),A0
        MOVE.B    (A0),D1
        ADD.W     D1,D0                         ; + the title
        _NewHandle
        MOVE.L    A0,$A(SP)                     ; result
        MOVEA.L   (A0),A1
        MOVE.W    D1,-(SP)                      ; keep the length of the title
        MOVE.W    $A(SP),(A1)+                  ; menuID
        CLR.L     (A1)+                         ; menuWidth and menuHeight = 0
        SUBQ.W    #4,SP
        MOVE.L    #'MDEF',-(SP)
        CLR.W     -(SP)                         ; MDEF 0
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data
        _GetResource
        MOVEA.L   (SP)+,A0
        ; GetResource can move memory. Thus the routine gets the address of the menu from the handle
        ; again.
        MOVEA.L   $C(SP),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #menuDefHandle,A1
        MOVE.L    A0,(A1)+                      ; menuDefHandle
        MOVE.L    MinusOne,(A1)+                ; menuEnable: the menu and all items are enabled
        MOVE.W    (SP)+,D1                      ; the length of the title
        MOVEA.L   4(SP),A0                      ; copy the title with its length byte
NewMenu.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,NewMenu.copy
        CLR.B     (A1)+                         ; a text with length 0 ends the list
        BRA.W     SIXBYTEXIT_MMGR

;---------------------------------------------------------------------------------------------------
; AppendMenu                                                                                $00D046
;
; Puts items at the end of a menu. The routine pushes 999 below the return address as the position,
; and continues in InsMenuItem. InsMenuItem changes a number that is too large to the end of the
; menu.
;
; In:    4(SP).L  pointer to the string with the items
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4049-4058
;---------------------------------------------------------------------------------------------------
AppendMenu:
        MOVEA.L   (SP)+,A0
        MOVE.W    #999,-(SP)                    ; after item 999
        MOVE.L    A0,-(SP)

;---------------------------------------------------------------------------------------------------
; InsMenuItem                                                                               $00D04E
;
; Puts items into a menu after a given item. The string can have more than one item. Special
; characters in the string set the icon, the mark, the Command key and the style.
;
; All new items go to the same position. Thus they are in the menu in the opposite sequence, also
; after the last item. With a number that is much too large, such as the 999 of AppendMenu, each item
; goes to the end, and they keep their sequence.
;
; In:    4(SP).W  put the items after this item, 0 = at the start
;        6(SP).L  pointer to the string with the items
;        $A(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4061-4089
;---------------------------------------------------------------------------------------------------
InsMenuItem:
        LINK.W    A6,#-niProps                  ; niProps is the last field, thus this is the size of the frame
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   imString(A6),A4               ; A4 = the string
        MOVEA.L   imMenu(A6),A3                 ; A3 = the menu handle
        MOVE.W    imAfter(A6),D6
        ADDQ.W    #1,D6                         ; D6 = the number of the new item
        BSR.S     AddString
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        BRA.W     TenBytExit_MMGR               ; remove 10 bytes of arguments

;---------------------------------------------------------------------------------------------------
; AddString                                                                                 $00D070
;
; Gives each character of the string to AppendChar, which makes the items. Then it closes the last
; item and marks the size of the menu as not known.
;
; The routine has a bug for an empty string. The counter starts at -1, thus the loop gives 65536
; characters to AppendChar, and the text can go after the end of the buffer. The 1994 source has a
; different loop without this bug.
;
; Name:  Apple, MenuMgr.a:4091
; In:    A3.L  menu handle
;        A4.L  the string
;        D6.W  number that the caller wants for each new item. GetGoodIndex limits it
;        A6.L  the stack frame of InsMenuItem
; Out:   none
; Uses:  D0-D3, D5, A0-A2, A4
; Apple: Toolbox/MenuMgr/MenuMgr.a:4091-4134
;---------------------------------------------------------------------------------------------------
AddString:
        CLR.W     D3
        MOVE.B    (A4)+,D3                      ; length of the string
        BSR.S     InitItem                      ; start with an empty item
        SUBQ.W    #1,D3                         ; DBF makes one more loop than its counter
AddString.APLOOP:
        MOVE.B    (A4)+,D0                      ; the next character
        BSR.S     AppendChar                    ; a semicolon or a return ends an item
        DBF       D3,AddString.APLOOP
        BSR.W     CloseItem                     ; the last item has no such character after it
        MOVE.L    A3,-(SP)
        BSR.W     DirtyMenuSize
        RTS

;---------------------------------------------------------------------------------------------------
; InitItem                                                                                  $00D08C
;
; Clears the fields in the stack frame for a new item.
;
; Name:  Apple, MenuMgr.a:4136
; In:    A6.L  the stack frame of InsMenuItem
; Out:   none
; Uses:  A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:4136-4144
;---------------------------------------------------------------------------------------------------
InitItem:
        LEA       -niProps(A6),A0
        CLR.L     (A0)+                         ; icon, Command key, mark and style
        CLR.L     (A0)                          ; state, disable flag and number of characters
        RTS
MCharTable:
        ; The special characters for AppendChar: ^ icon, / Command key, ! mark, < style, return and
        ; semicolon: end of the item, ( disabled.
        DC.B      '^/!<',$0D,';('
StyleChrTab:
        ; The letters after <: bold, italic, underline, outline, shadow. The index is the bit number
        ; in the style byte.
        DC.B      'BIUOS'

;---------------------------------------------------------------------------------------------------
; AppendChar                                                                                $00D0A2
;
; Processes one character of the string that _AppendMenu and _InsMenuItem get. It is a small state
; machine. A usual character goes into the text of the new item. The characters ^ / ! < say that the
; next character sets an item byte, ( disables the item, and a semicolon or a return ends the item.
; The state and the text are in the stack frame of the caller.
;
; In:    D0.B  the character
;        D6.W  number that the caller wants. GetGoodIndex limits it
;        A3.L  menu handle
;        A6.L  frame with niProps, niState, niFlags, niCount and niText
; Out:   the fields of the frame, and at the end of an item also the menu
; Uses:  D0-D2, D5, A0-A2
; Name:  Apple, MenuMgr.a:4146
; Apple: Toolbox/MenuMgr/MenuMgr.a:4146-4258
;---------------------------------------------------------------------------------------------------
AppendChar:
        CLR.W     D1
        MOVE.B    -niState(A6),D1
        BEQ.S     AppendChar.NORMSTATE          ; no item byte waits for this character
        CMPI.B    #1,D1                         ; is it an icon number?
        BNE.S     AppendChar.notdigit           ; no
        SUBI.W    #'0',D0                       ; the digit becomes a number
AppendChar.notdigit:
        CMPI.B    #4,D1                         ; is it a style letter?
        BNE.S     AppendChar.UPDATEPROP         ; no: the character is the new value
        ; Look for the letter in "BIUOS". Its index is also the bit number of the style: bold,
        ; italic, underline, outline, shadow.
        MOVEQ     #4,D2
AppendChar.find:
        CMP.B     StyleChrTab(PC,D2.W),D0
        BEQ.S     AppendChar.ADDTOSTYLE
        DBF       D2,AppendChar.find
        ; Not a style letter: ignore it. The state stays 4, thus the next character is also a style
        ; letter. In "<xBold" the B makes the item bold.
        RTS
AppendChar.ADDTOSTYLE:
        LEA       -niProps-1(A6),A0             ; the state starts at 1, thus the base is one less
        MOVE.B    0(A0,D1.W),D0
        BSET      D2,D0                         ; add this style to those that the item has
AppendChar.UPDATEPROP:
        LEA       -niProps-1(A6),A0
        MOVE.B    D0,0(A0,D1.W)                 ; the icon, command key, mark or style
        CLR.B     -niState(A6)                  ; no item byte waits for the next character
        RTS
        ; Look for the character in the table ^ / ! < return ; ( from the end to the start.
        ; A bug: this also finds byte 2 of a character with 2 bytes. In Shift JIS, the katakana TA
        ;        is $83 $5E, and $5E is ^. The 1994 source asks _CharByte first
        ;        (MenuMgr.a:4111-4116).
AppendChar.NORMSTATE:
        LEA       MCharTable(PC),A0
        MOVE.W    #6,D1
AppendChar.NSLOOP:
        CMP.B     0(A0,D1.W),D0
        BEQ.S     AppendChar.SPECIALCHAR
        DBF       D1,AppendChar.NSLOOP
        ; A usual character: put it at the end of the text.
AppendChar.MultiChar:
        MOVE.W    -niCount(A6),D1
        LEA       -niText(A6),A0
        MOVE.B    D0,0(A0,D1.W)
        ADDQ.W    #1,-niCount(A6)
        RTS
AppendChar.SPECIALCHAR:
        CMPI.W    #3,D1                         ; one of ^ / ! < ?
        BGT.S     AppendChar.CHECKTERM          ; no
        ADDQ.W    #1,D1                         ; index 0-3 becomes state 1-4
        MOVE.B    D1,-niState(A6)
        RTS
AppendChar.CHECKTERM:
        SUBQ.W    #6,D1                         ; is it ( ?
        BNE.S     CloseItem                     ; no, a return or a semicolon: the item is complete
        ST        -niFlags(A6)                  ; yes: the item starts disabled
        RTS

;---------------------------------------------------------------------------------------------------
; CloseItem                                                                                 $00D11C
;
; Ends the new item. If the item has text, the routine puts it into the menu and clears the frame
; for the next item. An item without text does not go into the menu, but its flags and item bytes
; then stay for the next item.
;
; In:    D6.W  number that the caller wants. GetGoodIndex limits it
;        A3.L  menu handle
;        A6.L  frame with the new item
; Out:   the menu has the item
; Uses:  D0-D2, D5, A0-A2
; Name:  Apple, MenuMgr.a:4261
; Apple: Toolbox/MenuMgr/MenuMgr.a:4260-4274
;---------------------------------------------------------------------------------------------------
CloseItem:
        MOVE.W    -niCount(A6),D0
        BEQ.S     CloseItem.CLOSEDONE           ; no text: no item
        BSR.S     InsertTheItem
        BSR.W     InitItem                      ; clear the item bytes, state, flag and count
CloseItem.CLOSEDONE:
        RTS

;---------------------------------------------------------------------------------------------------
; GetGoodIndex                                                                              $00D12A
;
; Limits the number for a new item to the number of items plus one. Thus a number that is too large
; puts the item at the end of the menu. There is no test for a number below 1.
;
; In:    D6.W  number that the caller wants
;        A3.L  menu handle
; Out:   D5.W  number that the new item gets
; Uses:  D0-D2, D5, A0, A1
; Name:  Apple, MenuMgr.a:4276
; Apple: Toolbox/MenuMgr/MenuMgr.a:4276-4291
;---------------------------------------------------------------------------------------------------
GetGoodIndex:
        MOVE.W    D6,D5
        SUBQ.W    #2,SP                         ; space for the count
        MOVE.L    A3,-(SP)
        _CountMItems
        MOVE.W    (SP)+,D0
        ADDQ.W    #1,D0                         ; the number after the last item
        CMP.W     D0,D5
        BLE.S     GetGoodIndex.ok
        MOVE.W    D0,D5                         ; too large: put the item at the end
GetGoodIndex.ok:
        RTS

;---------------------------------------------------------------------------------------------------
; InsertTheItem                                                                             $00D13E
;
; Puts the new item of the frame into the menu before item D6, or at the end if D6 is too large.
; The routine makes the item record in the frame. Then _Munger puts it into the menu in one step.
;
; In:    D6.W  number that the caller wants. GetGoodIndex limits it
;        A3.L  menu handle
;        A6.L  frame with the new item
; Out:   D5.W  number that the item got
; Uses:  D0-D2, D5, A0-A2
; Name:  Apple, MenuMgr.a:4293
; Apple: Toolbox/MenuMgr/MenuMgr.a:4293-4347
;---------------------------------------------------------------------------------------------------
InsertTheItem:
        ; Find the position. For the number after the last item, D1 points to the zero byte at
        ; the end of the menu. A fault: D5 can be 0 or negative, and D1 is then 0. _Munger then
        ; moves the bytes from address 0 up.
        BSR.S     GetGoodIndex                  ; D5 = the number, not more than the count plus one
        MOVE.W    D5,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord                 ; A0 = the record of item D5
        BEQ.S     InsertTheItem.build           ; the number after the last item, or a bad one (above)
        MOVE.L    A0,D1                         ; the new record goes before this one
        MOVEA.L   (A3),A0
        BSR.S     InsertEnableBit               ; only here: at the end, no subsequent item has a bit that must move
        ; An item record is a length byte, the text, and the bytes for icon, key, mark and style.
        ; The text is in the frame: copy the 4 bytes to its end.
InsertTheItem.build:
        LEA       -niText(A6),A0
        MOVEA.L   A0,A2
        MOVE.W    -niCount(A6),D2
        ADDA.W    D2,A0
        LEA       -niProps(A6),A1
        MOVEQ     #3,D0
InsertTheItem.copy:
        MOVE.B    (A1)+,(A0)+
        DBF       D0,InsertTheItem.copy
        ; The byte before the text is the low byte of niCount. The count is less than 256, thus this
        ; byte is the length byte of the record.
        SUBQ.W    #1,A2
        ADDQ.W    #5,D2                         ; length byte and item bytes
        EXT.L     D2
        MOVEA.L   D1,A1
        SUBA.L    (A3),A1                       ; the position as an offset in the menu
        ; _Munger with no target and a target length of 0 only inserts.
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    A3,-(SP)
        MOVE.L    A1,-(SP)                      ; offset
        CLR.L     -(SP)                         ; no target
        CLR.L     -(SP)                         ; target length
        MOVE.L    A2,-(SP)                      ; the record
        MOVE.L    D2,-(SP)                      ; its length
        _Munger
        ADDQ.W    #4,SP                         ; a fault: no test for an error. If there is no memory, the item is not in the menu, and the enable bits can be incorrect
        TST.B     -niFlags(A6)
        BEQ.S     InsertTheItem.InsertDone
        MOVE.L    A3,-(SP)                      ; there was a ( in the text: disable the item. From item 32 up, it clears an incorrect flag (EnableItem)
        MOVE.W    D5,-(SP)
        BSR.W     DisableItem
InsertTheItem.InsertDone:
        RTS

;---------------------------------------------------------------------------------------------------
; InsertEnableBit                                                                           $00D194
;
; Makes space for the enable bit of a new item and sets it. Bit 0 of menuEnable is for the menu and
; bit n is for item n. The bits from n to 30 move up by one, and bit 31 goes away. The routine has
; no test for an item above 31. For item 32 it changes no bit. For a larger item the 2 rotates do
; not match, and the bits of other items change. Apple's later source has this test
; (MenuMgr.a:4356).
;
; In:    D5.W  number of the new item
;        A0.L  pointer to the menu
; Out:   menuEnable of the menu
; Uses:  D0, D2
; Name:  Apple, MenuMgr.a:4349
; Apple: Toolbox/MenuMgr/MenuMgr.a:4349-4366
;---------------------------------------------------------------------------------------------------
InsertEnableBit:
        MOVE.L    menuEnable(A0),D2
        ROR.L     D5,D2                         ; bit n is then bit 0
        ; Calculate 32-n as the negative of n-32. NEG sets the extend flag when the result is not
        ; zero. This flag is the new bit: ROXR moves it in first, and it becomes bit n.
        MOVE.W    D5,D0
        SUBI.W    #$20,D0
        NEG.W     D0
        ROXR.L    D0,D2                         ; the bits go back, the initial bit 31 goes into X
        MOVE.L    D2,menuEnable(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; GETMHANDLE                                                                                $00D1AA
;
; _GetMHandle: gets the handle of the menu that has a given ID and is in the menu list.
;
; In:    4(SP).W  menu ID
; Out:   6(SP).L  menu handle, or NIL if the menu list does not have the menu
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4368-4394
;---------------------------------------------------------------------------------------------------
GETMHANDLE:
        CLR.L     6(SP)                         ; result NIL
        MOVE.W    4(SP),D1
        BSR.W     GetIndex                      ; D0 = offset of its entry in the menu list
        BEQ.S     GETMHANDLE.done               ; not in the list
        MOVE.W    D5,-(SP)
        MOVE.W    D0,D5                         ; the next routine wants the offset in D5
        BSR.W     GetMenuPtr                    ; A1 = menu handle
        MOVE.W    (SP)+,D5
        MOVE.L    A1,6(SP)                      ; the result
GETMHANDLE.done:
        BRA.W     TwoBytExit                    ; remove the ID and return

;---------------------------------------------------------------------------------------------------
; DELMENUITEM                                                                               $00D1CA
;
; _DelMenuItem: removes an item from a menu. The routine does only the part for the enable bits.
; Then it goes into SETITEM, which then replaces the full item record with no bytes. There is no
; test for the item number before the enable bits change. A number after the last item removes an
; enable bit but no item, and item 0 removes the bit of the menu. Item 32 changes no bit, and a
; number above 32 changes the bits of other items. A subsequent source of Apple does not do this
; step for a number above 31 (MenuMgr.a:4419).
;
; In:    4(SP).W  item number
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4396-4442
;---------------------------------------------------------------------------------------------------
DELMENUITEM:
        ; The return address goes on the stack again, in the position of SETITEM's string argument.
        ; The stack is then the same as in SETITEM, and the exit of SETITEM removes the correct
        ; number of bytes.
        MOVE.L    (SP),-(SP)
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   $1E(SP),A3                    ; menu handle
        MOVEA.L   (A3),A0
        MOVE.W    $1C(SP),D0                    ; item number
        ; Remove the enable bit of item n. The bits above it move down by one, and bit 31 becomes 1.
        MOVE.L    menuEnable(A0),D1
        MOVE.W    D0,D2                         ; 32-n, and NEG sets X: this is the new bit 31
        SUBI.W    #$20,D2
        NEG.W     D2
        ROXL.L    D2,D1                         ; bit n goes into X, and the new 1 comes in
        ROL.L     D0,D1                         ; the other bits go back to their positions
        MOVE.L    D1,menuEnable(A0)
        BSR.W     GetItemRecord                 ; A0 = the item record
        BEQ.S     SetIDone                      ; no such item
        MOVEQ     #5,D4                         ; remove the length byte and the 4 item bytes, and the text
        MOVEQ     #0,D2                         ; put no bytes there
        MOVEA.L   D2,A2
        BRA.S     SICommon                      ; go on in SETITEM

;---------------------------------------------------------------------------------------------------
; SETITEM                                                                                   $00D1FC
;
; _SetItem: changes the text of a menu item. The icon, key, mark and style of the item stay. The
; characters of the new text have no special meaning here. A fault: the length byte 0 of an empty
; text ends the list of items, thus this item and all items after it go away.
;
; In:    4(SP).L  pointer to the new text, a Pascal string
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4444-4489
;---------------------------------------------------------------------------------------------------
SETITEM:
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   $1E(SP),A3                    ; menu handle
        MOVE.W    $1C(SP),D3                    ; item number
        MOVEA.L   $18(SP),A2                    ; new text
        MOVE.W    D3,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord                 ; A0 = the item record
        BEQ.S     SetIDone                      ; no such item
        MOVEQ     #1,D4                         ; replace the length byte and the text
        MOVEQ     #1,D2
        ADD.B     (A2),D2                       ; length of the new string with its length byte
SICommon:
        ; DELMENUITEM comes in here. A0 = item record, A2 = new bytes, D2 = their number, D4 = bytes
        ; to remove without the text.
        ; The counts come from ADD.B, which does not keep the carry. Thus the count is incorrect
        ; for a text of 251 characters or more in DELMENUITEM, and of 255 characters in SETITEM.
        MOVEA.L   A0,A4
        SUBA.L    (A3),A4                       ; offset in the menu
        ADD.B     (A0),D4                       ; add the length of the initial text
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)                      ; offset
        CLR.L     -(SP)                         ; no target: replace the bytes at the offset
        MOVE.L    D4,-(SP)                      ; number of bytes to remove
        MOVE.L    A2,-(SP)                      ; new bytes
        MOVE.L    D2,-(SP)                      ; their number
        _Munger
        ADDQ.W    #4,SP                         ; the result is not necessary
        MOVE.L    A3,-(SP)
        BSR.W     DirtyMenuSize                 ; the size of the menu is not correct now: calculate it again later
SetIDone:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        BRA.W     TenBytExit_MMGR               ; remove the 10 bytes of arguments and return

;---------------------------------------------------------------------------------------------------
; SETMENUFLASH                                                                              $00D242
;
; _SetMFlash: sets how many times a menu item flashes when the user selects it.
;
; In:    4(SP).W  number of flashes
; Out:   MenuFlash
; Uses:  A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:4491-4500
;---------------------------------------------------------------------------------------------------
SETMENUFLASH:
        MOVE.W    4(SP),MenuFlash
        BRA.W     TwoBytExit                    ; remove the argument and return

;---------------------------------------------------------------------------------------------------
; AddResMenu                                                                                $00D24C
;
; _AddResMenu: puts the names of all resources of a type at the end of a menu. This is InsrtResMenu
; after item 999. The routine puts this number below the return address and goes on into
; InsrtResMenu, which limits the number to the count of items.
;
; In:    4(SP).L  resource type
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:4502-4518
;---------------------------------------------------------------------------------------------------
AddResMenu:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.W    #$3E7,-(SP)                   ; after the last item
        MOVE.L    A0,-(SP)

;---------------------------------------------------------------------------------------------------
; InsrtResMenu                                                                              $00D254
;
; _InsertResMenu: puts the names of all resources of a type into a menu, after a given item. The new
; items are in the sequence of the alphabet. A name that starts with a . or a % character does not
; go into the menu, and each new name comes only one time. For 'FONT' or 'FOND' the routine does the
; work 2 times: first for the 'FOND' resources and then for the 'FONT' resources. A font that has
; the same name in the 2 types thus gives only one item. The routine changes the type in the
; arguments of the caller for this.
;
; In:    4(SP).W  number of the item before the new items
;        6(SP).L  resource type
;        $A(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu definition routine and ResErrProc change
;---------------------------------------------------------------------------------------------------
InsrtResMenu:
        CMPI.L    #'FONT',6(SP)
        BNE.S     InsrtResMenu.start
        MOVE.B    #'D',9(SP)                    ; 'FONT' becomes 'FOND'
InsrtResMenu.start:
        LINK.W    A6,#-niProps
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    ResLoad,-(SP)                 ; keep it for _SetResLoad at the end
        CLR.W     ResLoad                       ; only the names are necessary, not the data
        BSR.W     InitItem                      ; clear the new item
        ; The new items are a group from item D5 to item D7-1. D5 does not change. D7 goes up with
        ; each new item.
        MOVEA.L   irmMenu(A6),A3                ; menu handle
        MOVE.W    irmItem(A6),D6                ; number of the item before
        ADDQ.W    #1,D6                         ; number of the first new item
        BSR.W     GetGoodIndex                  ; D5 = D6, not more than the count plus one
        MOVE.W    D5,D7                         ; the group has no items
        ; Do this for each type. D4 = number of resources, D3 = index of the current one.
InsrtResMenu.pass:
        SUBQ.W    #2,SP
        MOVE.L    irmType(A6),-(SP)             ; resource type
        _CountResources
        MOVE.W    (SP)+,D4
        BEQ.S     InsrtResMenu.nexttype         ; none of this type
        MOVEQ     #1,D3
InsrtResMenu.resource:
        SUBQ.W    #4,SP
        MOVE.L    irmType(A6),-(SP)
        MOVE.W    D3,-(SP)
        _GetIndResource                         ; its handle stays on the stack for _GetResInfo
        ; _GetResInfo writes the name on the text of the new item. The length byte of the name goes
        ; into the low byte of niCount. Thus the name is the item text, and no copy is necessary.
        ; AppendChar does not see the name, and no character in it is special.
        LEA       -niLength(A6),A4
        CLR.L     -(SP)                         ; the ID is not necessary
        CLR.L     -(SP)                         ; the type also
        MOVE.L    A4,-(SP)                      ; the name goes here
        _GetResInfo
        TST.B     (A4)                          ; does it have a name?
        BEQ.S     InsrtResMenu.skip             ; no
        CMPI.B    #'.',1(A4)                    ; a driver, for example
        BEQ.S     InsrtResMenu.skip
        CMPI.B    #'%',1(A4)
        BEQ.S     InsrtResMenu.skip
        ; Find the position in the group: before the first item with a larger name. D6 = item
        ; number, A2 = its record.
        MOVE.W    D5,D6
        CMP.W     D7,D6
        BEQ.S     InsrtResMenu.insert           ; the group has no items
        MOVEA.L   (A3),A0
        MOVE.W    D6,D0
        BSR.W     GetItemRecord
        MOVEA.L   A0,A2                         ; record of the first item in the group
InsrtResMenu.compare:
        TST.B     (A2)                          ; end of the menu?
        BEQ.S     InsrtResMenu.insert
        MOVEA.L   A2,A0                         ; the item
        MOVEA.L   A4,A1                         ; the new name
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0                            ; length of the item text in the high word
        MOVE.B    (A1)+,D0                      ; length of the name in the low word
        _RelString
        BGT.S     InsrtResMenu.insert           ; the item is larger: the name goes before it
        ; A bug: the item can be the one after the group, which has no relation to the resources.
        ;        If it has the same text and the group has an item, the name does not go into the
        ;        menu. The 1994 source compares only the new items (MenuMgr.c:88-107).
        BEQ.S     InsrtResMenu.skip             ; they are the same: do not add it again
        CMP.W     D7,D6                         ; after the last item of the group?
        BEQ.S     InsrtResMenu.insert
        ; The next item. The step is the text, its length byte and the 4 item bytes.
        MOVEQ     #0,D0
        MOVE.B    (A2),D0
        ADDQ.W    #5,D0
        ADDA.L    D0,A2
        ADDQ.W    #1,D6
        BRA.S     InsrtResMenu.compare
        ; CloseItem puts the name into the menu as item D6. It changes D5.
InsrtResMenu.insert:
        MOVE.W    D5,-(SP)
        BSR.W     CloseItem
        MOVE.W    (SP)+,D5
        ADDQ.W    #1,D7                         ; the group has one item more
InsrtResMenu.skip:
        ADDQ.W    #1,D3
        CMP.W     D4,D3
        BLE.S     InsrtResMenu.resource
        ; After 'FOND' do the same for 'FONT'.
InsrtResMenu.nexttype:
        CMPI.L    #'FOND',irmType(A6)
        BNE.S     InsrtResMenu.finish
        MOVE.B    #'T',irmType+3(A6)            ; 'FOND' becomes 'FONT'
        BRA.W     InsrtResMenu.pass
InsrtResMenu.finish:
        MOVE.L    A3,-(SP)
        _CalcMenuSize
        _SetResLoad                             ; the initial ResLoad is on the stack as its argument
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        BRA.W     TenBytExit_MMGR               ; remove the 10 bytes of arguments and return

;---------------------------------------------------------------------------------------------------
; CountMItems                                                                               $00D32A
;
; _CountMItems: counts the items of a menu. The routine looks for item 1, then for item 2, until
; there is no such item. Each search starts again at the start of the menu, thus the time goes up
; with the square of the count.
;
; In:    4(SP).L  menu handle
; Out:   8(SP).W  number of items
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4520-4544
;---------------------------------------------------------------------------------------------------
CountMItems:
        MOVEQ     #0,D2
CountMItems.CountMLoop:
        ADDQ.W    #1,D2
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    D2,D0
        BSR.W     GetItemRecord
        BNE.S     CountMItems.CountMLoop        ; there is such an item
        SUBQ.W    #1,D2                         ; D2 was the first number without an item
        MOVE.W    D2,8(SP)                      ; the result
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the argument
        RTS

;---------------------------------------------------------------------------------------------------
; PlotIcon                                                                                  $00D346
;
; _PlotIcon: draws a 32 by 32 icon in the current port with CopyBits. The routine makes a BitMap for
; the icon in the low-memory variable IconBitmap. There is no test for a purged icon: its NIL
; pointer then becomes the address of the bits.
;
; In:    4(SP).L  icon handle, or NIL for no icon
;        8(SP).L  pointer to the rectangle, in local coordinates
;        A5.L  address of the pointer to the QuickDraw globals, for thePort
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/MenuMgr/MenuMgr.a:4546-4581
;---------------------------------------------------------------------------------------------------
PlotIcon:
        LEA       IconBitmap,A1
        MOVE.L    4(SP),D0
        BEQ.S     PlotIcon.DONEIPLOT            ; no icon
        MOVEA.L   D0,A0
        MOVE.L    (A0),(A1)+                    ; baseAddr: the bits of the icon
        MOVE.W    #4,(A1)+                      ; rowBytes: 32 pixels
        CLR.L     (A1)+                         ; bounds: from 0,0
        MOVE.L    #$200020,(A1)                 ; to 32,32
        MOVE.L    8(SP),D1                      ; the rectangle, before the stack changes
        LEA       IconBitmap,A1
        MOVE.L    A1,-(SP)                      ; source BitMap
        MOVEA.L   (A5),A0                       ; address of the QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        PEA       portBits(A0)                  ; destination BitMap
        PEA       bounds(A1)                    ; source rectangle: the full icon
        MOVE.L    D1,-(SP)                      ; destination rectangle
        CLR.W     -(SP)                         ; mode srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
PlotIcon.DONEIPLOT:
        BRA.W     TWOPARMEXIT_MMGR              ; remove the 8 bytes of arguments and return
MMGREND:
