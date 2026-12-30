; MMGR.s
; Menu Manager, and _PlotIcon (Toolbox/MenuMgr/MenuMgr.a)
; $011414-$0125C8
;
; The Menu Manager keeps the menus of a program, finds the command that the user selects, and
; changes the items. Definition routines in resources draw the menu bar and the menus. InitWindows
; calls InitMenus. GetMenu and GetNewMBar, which make menus from resources, are in GMGR.s. The
; module has submenus and pop-up menus, but no table for the colors of menus.
;
; THE MENU LIST. MenuList has the handle of a block with 2 parts. The first part has the menus of
; the menu bar, and the second part has the submenus. The block becomes larger with each menu:
;
;     0      lastMenu, the offset of the last menu of the bar. 0 = none
;     2      lastRight, the right end of the last title
;     4      mbResID, the resource ID of the MBDF. Its low 3 bits are also the variant
;     6      the menus of the bar, 6 bytes each: the handle, and the left edge of the title
;     then   lastHMenu, the size of all entries of the submenus. 0 = none
;            menuTitleSave, the handle of the pixels behind the highlighted title
;            the submenus, 6 bytes each: the handle, and a word that is 0
;
; Many routines here identify a menu by the offset of its entry: 6 is the first menu. GetIndex finds
; the offset for a menu number in the bar, and GetHIndex finds it in the submenus. The code that
; prepares a new application heap (VIAZINIT in HEAP.s) sets MenuList to 0.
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
; 31 has no enable bit. MenuKey has no test for this.
;
; SUBMENUS. If the Command key byte of an item is $1B, the item has a submenu. Its mark byte is then
; the menu number of the submenu, which is thus from 1 to 255. A program puts the submenu into the
; list with InsertMenu and -1 as the position. A submenu can have items with submenus. MenuSelect
; has space for 5 open menus.
;
; THE DEFINITION ROUTINES. The MBDF draws the bar and the box of an open menu, and keeps the pixels
; behind it. The MDEF draws the items in the box, finds the item at the mouse, scrolls the menu, and
; calculates its size. Each menu can have a different MDEF. CALLMBARPROC and CallMDefProc load the
; code and lock it for the call. The standard routines are in _MBDF_0_.s and _MDEF_0_.s. The list of
; the messages to the MBDF is at CALLMBARPROC. No code in this ROM sends 4 or 12, and only the
; Notification Manager sends 13. A block, MBSaveLoc, has the rectangle and the scroll position of
; each open menu. The MDEF has the scroll position of only one menu, in TopMenuItem and
; AtMenuBottom. Message 10 copies it into the block, and message 11 copies it back.
;
; HOW MenuSelect WORKS. It draws in the port of the Window Manager, WMgrPort. The loop has these
; steps:
;
;     1. The MBDF tells which menu is at the mouse: one with its title in the bar, or an open menu.
;        If it is a new title, MenuChanged closes the open menus and highlights the new title. Then
;        it calls the routine in MBarHook, if there is one, and opens the new menu.
;     2. The MDEF finds the item at the mouse, and highlights it if it is enabled (ChooseItem). If
;        the mouse is in the bar but not on a title, the loop does not do steps 2 and 3.
;     3. If the item has a submenu and the mouse stays on it for some time, the submenu opens
;        (CheckHItem).
;     4. WaitMouseUp tells if the button is down. If it is, the loop calls the routine in MenuHook,
;        if there is one, and starts again.
;
; On its way to the submenu, the mouse can go over other items. CheckDragging keeps the submenu open
; while the mouse is in the triangle between the item and the submenu, for a maximum time. This time
; and the time of step 3 come from the parameter RAM. The defaults are 60 ticks and 8 ticks.
;
; When the button is up, FlashFeedBack flashes the item, and RestoreAllBits closes all menus. If
; there is an item, the title in the bar stays highlighted, and TheMenu has its menu number. The
; program calls HiliteMenu(0) after its work, and the title gets its usual look again. An item with
; a submenu is not a command, and its result is 0. If the number in TheMenu or MBarEnable is
; negative, SystemMenu gets the result for a DA, and the program gets 0. MenuKey does the same for a
; Command key, but it opens no menu. It examines the menus of the bar, and then the submenus. For an
; item in a submenu, FindParentMenu finds the title to highlight.
;
; PopUpMenuSelect opens a menu from the submenus of the list at a place that the program gives. It
; has a loop of its own, and uses the frame and the subroutines of MenuSelect. MBarHeight is 0
; during this loop, thus the MBDF finds no title.
;
; NEW ITEMS. AppendMenu is InsMenuItem with the position 999. AddString reads the string one
; character at a time. AppendChar makes the item in the frame. After one of the characters ^ / ! <
; the next character sets one of the 4 bytes. After the character $1B, it is the number of a
; submenu. The character ( disables the item. A return or the character ; ends the item, and
; CloseItem puts it into the menu. The Script Manager tells which bytes are a part of a character
; with 2 bytes: these are always text. AddResMenu and InsrtResMenu make items from the names of
; resources. They do not call AppendChar, thus the special characters are usual text in a name.
;
; PlotIcon, at the end, draws an icon of 32 by 32 points. The Dialog Manager and the system error
; handler use it.
;
; FAULTS. InitProcMenu, InitMList, MenuSelect, POPUPMENUSELECT, CallMDefProc, GetMenuBar,
; SetMenuBar, DisposeMenu, CALLMBARPROC, GetItemRecord, GetItemProperty, MenuKey, NewMenu and
; AddString have faults. DELMENUITEM, InsertTheItem, SETITEM, InsrtResMenu and PlotIcon have faults
; too.

;---------------------------------------------------------------------------------------------------
; InitProcMenu                                                                              $011414
;
; Starts the Menu Manager with a special menu bar definition routine (MBDF). The routine makes the
; menu list, if there is none, and writes the resource number into it. CallMBarProc then loads
; this MBDF for each message.
;
; The special MBDF does not get the first messages. IMCommon writes D1 into a new list, but this
; routine does not set D1. Thus "initialize" goes to the MBDF whose number is in D1 of the program.
; ClearMenuBar makes a new list with the number 0, and "draw" goes to MBDF 0. A program that calls
; ClearMenuBar later gets the standard menu bar again.
;
; In:    4(SP).W  resource number of the MBDF. Its low 3 bits are also the variant
; Out:   MBDFHndl  MBDF 0. If there was a menu list: the MBDF whose number is in D1, or MBDF 0
;        mbResID of the menu list  the resource number
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:411-435. In 1994 the number is in the list before the first
;        message
; Map:   WMGREND, MMGR and INITPROCMENU
;---------------------------------------------------------------------------------------------------
InitProcMenu:
MMGR:
        SUBQ.W    #4,SP                         ; space for the handle
        MOVE.L    #'MBDF',-(SP)
        MOVE.W    $C(SP),-(SP)                  ; the argument
        _GetResource
        MOVE.L    (SP)+,MBDFHndl
        BEQ.S     InitProcMenu.standard         ; no such resource
        BSR.S     IMCommon                      ; load the MBDF with the number in D1, and make the list if there is none
        MOVEA.L   MenuList,A1
        MOVEA.L   (A1),A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,mbResID(A1)             ; the resource number
InitProcMenu.return:
        JMP       (A0)
        ; There is no such MBDF: remove the argument and start with the standard MBDF.
InitProcMenu.standard:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        MOVE.L    A0,-(SP)
        BSR.S     InitMenus
        MOVEA.L   (SP)+,A0
        BRA.S     InitProcMenu.return

;---------------------------------------------------------------------------------------------------
; InitMenus                                                                                 $011444
;
; PROCEDURE InitMenus. Starts the Menu Manager with the standard menu bar definition routine, MBDF
; 0. The work is in IMCommon.
;
; In:    none
; Out:   MBDFHndl  the MBDF
;        MenuList and the other variables of the Menu Manager, if there was no list
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:437-447
;---------------------------------------------------------------------------------------------------
InitMenus:
        MOVEQ     #0,D1                         ; the standard MBDF
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data

;---------------------------------------------------------------------------------------------------
; IMCommon                                                                                  $01144C
;
; The common part of InitMenus and InitProcMenu. It loads the MBDF. If there is no menu
; list, it makes an empty one with its number and draws an empty menu bar. Without the MBDF, the
; routine tries MBDF 0. Without MBDF 0, the system stops with error 85.
;
; ClearMenuBar makes a new list with the number 0. Thus only the first message, "initialize", goes
; to a special MBDF from here, and MBDF 0 draws the empty bar.
;
; In:    D1.W  resource number of the MBDF. InitProcMenu does not set it
; Out:   MBDFHndl  the MBDF. After a new list: MBDF 0
;        MenuList  the new list, if the variable was 0 or -1
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:445
; Apple: Toolbox/MenuMgr/MenuMgr.a:445-509. The later source also writes the number into a list that
;        exists
;---------------------------------------------------------------------------------------------------
IMCommon:
        SUBQ.W    #4,SP
        MOVE.L    #'MBDF',-(SP)
        MOVE.W    D1,-(SP)
        _GetResource
        MOVE.L    (SP)+,MBDFHndl
        BNE.S     CreateMenuList
        TST.W     D1                            ; no such MBDF: was it a special one?
        BNE.S     InitMenus                     ; yes: try the standard one
        MOVE.W    #dsMBarNFnd,D0
        _SysError
CreateMenuList:
        ; There is an MBDF. Make a list, if there is none.
        TST.L     MenuList
        BGT.S     IMCommon.IMDone               ; the list exists
        BSR.S     InitMList
        MOVE.L    A0,MenuList
        MOVEA.L   (A0),A0
        MOVE.W    D1,mbResID(A0)                ; CallMBarProc finds the MBDF with it
        CLR.W     TheMenu                       ; no title has a highlight
        ; The user selects in the Control Panel how many times an item flashes. The number is in
        ; bits 2 and 3 of a parameter RAM byte.
        MOVEQ     #$C,D0
        AND.B     PCDeskPat,D0
        LSR.W     #2,D0
        MOVE.W    D0,MenuFlash                  ; 0 to 3 flashes
        CLR.W     MBarEnable                    ; the application owns the menu bar
        CLR.L     MBarHook                      ; no hook routines
        CLR.L     MenuHook
        MOVEQ     #3,D0                         ; message 3: the MBDF makes the block MBSaveLoc if it is not there
        MOVEQ     #0,D1
        BSR.W     CALLMBARPROC
        BSR.W     GetParamRamData               ; the 2 times for submenus go into that block
        _ClearMenuBar                           ; makes a new list, with the MBDF number 0
        _DrawMenuBar                            ; draw the empty bar
        ; The Script Manager calculates the position of the script icon in the bar. This also occurs
        ; if the list exists.
IMCommon.IMDone:
        BRA.W     SMGRCALCRECT

;---------------------------------------------------------------------------------------------------
; InitMList                                                                                 $0114AA
;
; Makes an empty menu list: 12 bytes, for a list without menus and without submenus.
;
; In:    none
; Out:   A0.L  handle of the list
;        A1.L  its address
; Uses:  D0, A0, A1
; Name:  Apple, MenuMgr.a:513
; Apple: Toolbox/MenuMgr/MenuMgr.a:513-529. The later source also makes a color table
;---------------------------------------------------------------------------------------------------
InitMList:
        MOVEQ     #$C,D0
        _NewHandleClear
        MOVEA.L   (A0),A1
        MOVE.W    #$A,lastRight(A1)             ; the first title starts at pixel 10
        RTS

;---------------------------------------------------------------------------------------------------
; CalcMBHeight                                                                              $0114B8
;
; Asks the MBDF to calculate the height of the menu bar.
;
; In:    MenuList  the menu list, with the number of the MBDF
; Out:   MBarHeight, from the MBDF
; Uses:  D0, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:617-622. The later source continues in CallMBarProc
;---------------------------------------------------------------------------------------------------
CalcMBHeight:
        MOVEQ     #6,D0                         ; message 6: calculate the height
        BSR.W     CALLMBARPROC
        RTS

;---------------------------------------------------------------------------------------------------
; GetBarFontInfo                                                                            $0114C0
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
; SetWPort                                                                                  $0114D8
;
; Makes the Window Manager port the current port and keeps the previous one. It writes the variable
; thePort directly, without the trap _SetPort.
;
; In:    A5.L  the global variables of the program
; Out:   D4.L  the previous port, for RestorePort
; Uses:  D4, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:1244-1249
;---------------------------------------------------------------------------------------------------
SetWPort:
        MOVEA.L   (A5),A0                       ; the QuickDraw variables. thePort is the first
        MOVE.L    (A0),D4
        MOVE.L    WMgrPort,(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; RestorePort                                                                               $0114E2
;
; Makes the port in D4 the current port again, after SetWPort.
;
; In:    D4.L  the port
; Out:   none
; Uses:  A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:1258-1263
;---------------------------------------------------------------------------------------------------
RestorePort:
        MOVE.L    D4,-(SP)
        _SetPort
        RTS

;---------------------------------------------------------------------------------------------------
; GetParamRamData                                                                           $0114E8
;
; Reads the 2 times for submenus from the parameter RAM into the block MBSaveLoc. The first is how
; long the mouse must stay on an item before its submenu opens. The second is how long the user has
; to move the mouse into the submenu.
;
; A byte 0 gives the default: 8 or 60 ticks. If hwCbExPRAM of HWCfgFlags is 0, the
; routine does not read it and uses the defaults.
;
; In:    MBSaveLoc  the block of the MBDF
; Out:   its fields mbMenuDelay and mbMenuDrag
; Uses:  D0, A0
; Name:  Apple, MenuMgr.a:366
; Apple: Toolbox/MenuMgr/MenuMgr.a:366-409. The later source does not examine ROM85
;---------------------------------------------------------------------------------------------------
GetParamRamData:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        CLR.B     mbMenuDelay(A0)               ; 0 = use the default
        CLR.B     mbMenuDrag(A0)
        TST.W     ROM85
        BMI.S     GetParamRamData.SetLowMem     ; a ROM of 64 KB: no extended parameter RAM
        BTST      #hwCbExPRAM-8,HWCfgFlags      ; the bit in the high byte: the extended parameter RAM is valid
        BEQ.S     GetParamRamData.SetLowMem
        LEA       mbMenuDelay(A0),A0
        MOVEQ     #1,D0                         ; high word: 1 byte
        SWAP      D0
        MOVE.W    #menuDelay,D0                 ; low word: address in the parameter RAM
        _ReadXPRam
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        LEA       mbMenuDrag(A0),A0
        MOVEQ     #1,D0
        SWAP      D0
        MOVE.W    #menuDrag,D0
        _ReadXPRam
        ; A zero gets the default.
GetParamRamData.SetLowMem:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        TST.B     mbMenuDelay(A0)
        BNE.S     GetParamRamData.drag
        ADDI.B    #8,mbMenuDelay(A0)            ; 8 ticks
GetParamRamData.drag:
        TST.B     mbMenuDrag(A0)
        BNE.S     GetParamRamData.GetParmDone
        ADDI.B    #$3C,mbMenuDrag(A0)           ; 60 ticks = 1 second
GetParamRamData.GetParmDone:
        RTS

;---------------------------------------------------------------------------------------------------
; ClearMenuBar                                                                              $011546
;
; Removes all menus from the menu list. The routine disposes of the list and makes a new one. This
; ROM has no color table for menus. It does not draw the menu bar and does not dispose of the menus.
;
; In:    none
; Out:   MenuList  a new empty list. Its MBDF number is 0
;        TheMenu  0
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:568-602
;---------------------------------------------------------------------------------------------------
ClearMenuBar:
        BSR.W     GetA0List                     ; only the test for a purged list is important here
        MOVEA.L   MenuList,A0
        _DisposHandle
        BSR.W     InitMList
        MOVE.L    A0,MenuList
        CLR.W     TheMenu                       ; no title has a highlight
        RTS

;---------------------------------------------------------------------------------------------------
; InsertMenu                                                                                $01155E
;
; Puts a menu into the menu list, before the menu with a given number. If that number is not in the
; list, the menu goes to the end. If its part of the list has the number of the new menu, the
; routine does nothing.
;
; With the number -1 the menu is a submenu and goes to the front of the submenus. The menu bar does
; not show it. All other negative numbers are those of menus in the bar.
;
; In:    4(SP).W  number of the menu that comes after it, 0 = put it at the end, -1 = a submenu
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:950-1045
;---------------------------------------------------------------------------------------------------
InsertMenu:
        MOVEM.L   D3/A3-A4,-(SP)
        CMPI.W    #-1,$10(SP)
        BEQ.S     InsertMenu.InsertHMenu        ; a submenu
        BSR.W     GetA0List
        MOVEA.L   A0,A3                         ; A3 = the list
        MOVEA.L   $12(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D1                       ; its menu number
        BSR.W     GetIndex
        BNE.S     InsertMenu.DONEINSERT         ; the list has it
        MOVE.W    $10(SP),D1                    ; the menu that must come after it
        BSR.W     GetIndex
        BNE.S     InsertMenu.AllocEntry         ; found: D0 = its offset
        MOVE.W    (A3),D0
        ADDQ.W    #mlEntrySize,D0               ; not found: after the last entry
        BRA.S     InsertMenu.AllocEntry
InsertMenu.InsertHMenu:
        BSR.W     GetHA0List
        MOVEA.L   A0,A3                         ; A3 = the header of the submenus
        MOVEA.L   $12(SP),A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D1                         ; GetHIndex uses all 32 bits
        MOVE.W    (A0),D1
        BSR.S     GetHIndex
        BNE.S     InsertMenu.DONEINSERT         ; the list has it
        ADDQ.W    #mlEntrySize,(A3)             ; one more submenu
        MOVE.L    MinusOne,D1                   ; -1 = the offset of the header
        BSR.S     GetHIndex
        ADDQ.W    #6,D0                         ; the first submenu
        ; Make the new entry in low memory. Scratch8 and TempRect are the same 8 bytes. The left
        ; edge is 0.
InsertMenu.AllocEntry:
        MOVEQ     #0,D3                         ; D3 = the offset of the new entry
        MOVE.W    D0,D3
        CLR.L     Scratch8
        CLR.L     TempRect+4
        LEA       Scratch8,A0
        MOVE.L    $12(SP),(A0)                  ; the handle
        CMPI.W    #-1,$10(SP)
        BEQ.S     InsertMenu.MungeIt            ; a submenu: the header has the new size
        BSR.W     GetA1List                     ; A3 also has this address
        ADDQ.W    #mlEntrySize,(A1)             ; one more menu
        ; Put the entry into the list. No pattern: Munger only adds the 6 bytes.
InsertMenu.MungeIt:
        SUBQ.W    #4,SP
        MOVE.L    MenuList,-(SP)
        MOVE.L    D3,-(SP)
        CLR.L     -(SP)                         ; no pattern, length 0
        CLR.L     -(SP)
        MOVE.L    A0,-(SP)                      ; the new entry
        MOVE.L    #mlEntrySize,-(SP)
        _Munger
        ADDQ.W    #4,SP                         ; ignore the result
        CMPI.W    #-1,$10(SP)
        BEQ.S     InsertMenu.DONEINSERT         ; a submenu has no title
        MOVEQ     #2,D0                         ; message 2: calculate the positions
        MOVEQ     #0,D1                         ; of all titles
        BSR.W     CALLMBARPROC
InsertMenu.DONEINSERT:
        MOVEM.L   (SP)+,D3/A3-A4
SIXBYTEXIT_MMGR:
        ; The end of routines with 6 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetHIndex                                                                                 $011600
;
; Finds a submenu in the menu list by its number. It starts at the last submenu and goes to the
; first.
;
; In:    D1.L  menu number, or -1 for the header of the submenus. The high word must be 0
; Out:   D0.W  offset from the start of the list, 0 = not found, also in the condition codes
;        A0.L  if found, pointer to the menu
; Uses:  D0, D2, A0, A1
; Name:  Apple, MenuMgr.a:758
; Apple: Toolbox/MenuMgr/MenuMgr.a:758-802
;---------------------------------------------------------------------------------------------------
GetHIndex:
        MOVE.L    D3,-(SP)
        TST.L     D1
        BEQ.S     GetHIndex.HNotFound           ; no menu has the number 0
        BSR.W     GetA1List
        MOVE.W    (A1),D2                       ; offset of the last menu
        ADDQ.W    #mlEntrySize,D2               ; D2 = the header of the submenus
        CMPI.L    #-1,D1                        ; the caller wants only this offset
        BEQ.S     GetHIndex.GotHIndex
        MOVE.W    0(A1,D2.W),D3                 ; the size of the entries
        BEQ.S     GetHIndex.HNotFound           ; no submenus
        ADD.W     D2,D3                         ; the last submenu
        EXG       D2,D3                         ; D2 = this entry, D3 = the header
GetHIndex.GetHILoop:
        MOVEA.L   menuHoH(A1,D2.W),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D1                       ; the menu number is the first field
        BEQ.S     GetHIndex.GotHIndex
        SUBQ.W    #mlEntrySize,D2
        CMP.W     D2,D3
        BNE.S     GetHIndex.GetHILoop           ; more submenus
GetHIndex.HNotFound:
        MOVEQ     #0,D2
GetHIndex.GotHIndex:
        MOVE.L    (SP)+,D3
        MOVE.W    D2,D0                         ; also sets the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; GetIndex                                                                                  $011638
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
        MOVE.L    0(A1,D2.W),D0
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
; DeleteMenu                                                                                $01165A
;
; PROCEDURE DeleteMenu (menuID: INTEGER). Removes a menu from the menu list. It looks first in the
; submenus and then in the menus of the bar. The memory of the menu stays. If the title of the menu
; has the highlight, the routine removes that first. It does not draw the menu bar.
;
; In:    4(SP).W  menu number
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:681-756. The later source also removes the colors
;---------------------------------------------------------------------------------------------------
DeleteMenu:
        MOVE.W    TheMenu,D0
        CMP.W     4(SP),D0                      ; does its title have the highlight?
        BNE.S     DeleteMenu.NotHilited
        CLR.W     -(SP)
        _HiliteMenu                             ; yes: remove the highlight
DeleteMenu.NotHilited:
        MOVEQ     #0,D1                         ; GetHIndex uses all 32 bits
        MOVE.W    4(SP),D1
        BSR.S     GetHIndex
        BNE.S     DeleteMenu.FoundHMenu         ; a submenu
        BSR.S     GetIndex                      ; not a submenu: look in the bar
        BEQ.S     TwoBytExit                    ; not in the list
        BSR.W     GetA1List
        CMP.W     (A1),D0                       ; is it the last menu?
        BNE.S     DeleteMenu.OneLessMenu
        MOVE.W    menuLeft(A1,D0.W),lastRight(A1) ; yes: the bar now ends at the left edge of this menu
DeleteMenu.OneLessMenu:
        SUBQ.W    #mlEntrySize,(A1)             ; one less menu
        BRA.S     DeleteMenu.MungeIt
DeleteMenu.FoundHMenu:
        BSR.W     GetHA1List
        SUBQ.W    #mlEntrySize,(A1)             ; one submenu less
        ; Remove the 6 bytes. The pattern is the entry itself.
DeleteMenu.MungeIt:
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        MOVEA.L   MenuList,A0
        MOVEA.L   (A0),A0
        ADDA.L    D1,A0                         ; the address of the entry
        SUBQ.W    #4,SP
        MOVE.L    MenuList,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEQ     #mlEntrySize,D0
        MOVE.L    D0,-(SP)
        MOVEQ     #4,D0                         ; an address that is not 0: Munger must change the block
        MOVE.L    D0,-(SP)
        CLR.L     -(SP)                         ; length 0: remove the pattern
        _Munger
        ADDQ.W    #4,SP
        MOVEQ     #2,D0                         ; message 2: calculate the positions
        MOVEQ     #0,D1                         ; of all titles
        BSR.W     CALLMBARPROC
TwoBytExit:
        ; The end of routines with 2 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawMBar                                                                                  $0116C0
;
; Draws the menu bar without titles. InitWindows calls it.
;
; In:    none
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1047-1056
; Map:   DRAWMBAR
;---------------------------------------------------------------------------------------------------
DrawMBar:
        MOVEQ     #0,D0                         ; message 0 = draw
        MOVEQ     #-1,D1                        ; parameter -1 = without titles
        BSR.W     CALLMBARPROC
        RTS

;---------------------------------------------------------------------------------------------------
; DrawMenuBar                                                                               $0116CA
;
; PROCEDURE DrawMenuBar. Draws the menu bar with the titles of all menus in the list, and then calls
; SWAPICON for the icon of the script. It removes the highlight of a title before, and puts it back
; after.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1058-1099. The later source does not draw the script icon here
;---------------------------------------------------------------------------------------------------
DrawMenuBar:
        MOVE.W    TheMenu,-(SP)                 ; the menu with the highlight, for the second HiliteMenu
        CLR.W     -(SP)
        _HiliteMenu
        BSET      #7,AlarmState                 ; bit 7 = 1: the apple has its usual look. In this ROM, NMGNEFILTER reads only bits 0 and 1
        MOVEQ     #0,D0                         ; message 0 = draw
        MOVEQ     #0,D1                         ; parameter 0 = with titles
        BSR.W     CALLMBARPROC
        _HiliteMenu                             ; TheMenu from above
        JSR       SWAPICON(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; HILITEMENU                                                                                $0116E8
;
; PROCEDURE HiliteMenu (menuID: INTEGER). Highlights the title of a menu, and puts the old title
; back to its usual look. An application calls HiliteMenu(0) after it did the work of a menu
; command.
;
; A menu bar with a height of 3 pixels or less gets no highlight, and TheMenu becomes 0. Apple's
; source gives the reason: the MBDF allocates a very large block for the pixels of the title if the
; height is too small.
;
; In:    4(SP).W  menu number, 0 = no menu
; Out:   TheMenu  the menu with the highlighted title, 0 = none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1169-1239
;---------------------------------------------------------------------------------------------------
HILITEMENU:
        CMPI.W    #3,MBarHeight
        BGT.S     HiliteMenu                    ; the bar is high enough
        BRA.S     HILITEMENU.HLNone
HiliteMenu:
        MOVE.W    TheMenu,D1                    ; the menu that has the highlight
        BEQ.S     HILITEMENU.HLOn               ; none
        CMP.W     4(SP),D1                      ; the same menu?
        BEQ.S     HILITEMENU.HLDone             ; yes: nothing to draw
        BSR.W     GetIndex
        BEQ.S     HILITEMENU.HLOn               ; that menu is not in the list
        MOVEQ     #0,D1                         ; high word 0 = usual
        MOVE.W    D0,D1                         ; low word = the offset of the entry
        MOVEQ     #5,D0                         ; message 5 = highlight
        BSR.W     CALLMBARPROC
HILITEMENU.HLOn:
        MOVE.W    4(SP),D1
        BSR.W     GetIndex
        BEQ.S     HILITEMENU.HLNone             ; 0, or not in the bar, for example a submenu
        SWAP      D0
        MOVE.W    #1,D0                         ; high word 1 = highlighted
        SWAP      D0
        MOVE.L    D0,D1
        MOVEQ     #5,D0
        BSR.W     CALLMBARPROC
HILITEMENU.HLDone:
        MOVEA.L   (SP)+,A0                      ; the new menu goes into TheMenu
        MOVE.W    (SP)+,TheMenu                 ; the argument
        JMP       (A0)
        ; The number of a menu that is not in the bar must not go into TheMenu.
HILITEMENU.HLNone:
        MOVEA.L   (SP)+,A0                      ; 0, or not in the list
        ADDQ.L    #2,SP
        CLR.W     TheMenu
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EnableItem                                                                                $01173A
;
; Makes a menu item available to the user. Item 0 is the full menu. The menu has 32 flags, thus the
; items above 31 have none. The MDEF examines only the flag of the menu for them, and the routine
; ignores a call for them.
;
; In:    4(SP).W  item number, 0 = the full menu
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1241-1263
;---------------------------------------------------------------------------------------------------
EnableItem:
        BSR.S     EnableFetch                   ; D0 = the item, D1 = the enable flags
        CMPI.W    #31,D0
        BHI.S     EnableDone                    ; no flag for this item, also for a negative number
        BSET      D0,D1
EnableCom:
        MOVE.L    D1,menuEnable(A0)
EnableDone:
        BRA.W     SIXBYTEXIT_MMGR

;---------------------------------------------------------------------------------------------------
; EnableFetch                                                                               $01174C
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
; DisableItem                                                                               $01175C
;
; Makes a menu item gray. The user cannot select it. Item 0 is the full menu. The routine ignores a
; call for an item above 31, which has no flag.
;
; In:    4(SP).W  item number, 0 = the full menu
;        6(SP).L  menu handle
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/MenuMgr/MenuMgr.a:1273-1289
;---------------------------------------------------------------------------------------------------
DisableItem:
        BSR.S     EnableFetch                   ; D0 = the item, D1 = the enable flags
        CMPI.W    #31,D0
        BHI.S     EnableDone                    ; no flag for this item
        BCLR      D0,D1
        BRA.S     EnableCom

;---------------------------------------------------------------------------------------------------
; GetMenuPtr                                                                                $011768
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
; GetA0List                                                                                 $011776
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
GetListPtr:
        TST.L     (A0)
        BEQ.S     ListPurged                    ; not in memory
        MOVEA.L   (A0),A0
        RTS

;---------------------------------------------------------------------------------------------------
; GetA1List                                                                                 $011782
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
; GetHA0List                                                                                $011792
;
; Gets the address of the submenus in the current menu list into A0: their header comes after the
; last menu of the bar.
;
; In:    none
; Out:   A0.L  pointer to the header of the submenus
; Uses:  A0
; Name:  Apple, MenuMgr.a:1331
; Apple: Toolbox/MenuMgr/MenuMgr.a:1331-1343
;---------------------------------------------------------------------------------------------------
GetHA0List:
        BSR.S     GetA0List
        ADDA.W    (A0),A0                       ; the last menu of the bar
        ADDQ.W    #mlEntrySize,A0               ; after it
        RTS

;---------------------------------------------------------------------------------------------------
; GetHA1List                                                                                $01179A
;
; Gets the address of the submenus in the current menu list into A1.
;
; In:    none
; Out:   A1.L  pointer to the header of the submenus
; Uses:  A1
; Name:  Apple, MenuMgr.a:1345
; Apple: Toolbox/MenuMgr/MenuMgr.a:1345-1350
;---------------------------------------------------------------------------------------------------
GetHA1List:
        BSR.S     GetA1List
        ADDA.W    (A1),A1
        ADDQ.W    #mlEntrySize,A1
        RTS

;---------------------------------------------------------------------------------------------------
; MenuSelect                                                                                $0117A2
;
; FUNCTION MenuSelect (startPt: Point): LONGINT. Tracks the mouse in the menu bar and in the menus
; until the user releases the button. The result is the selected item. The application calls it
; after a click in the menu bar.
;
; The loop asks the MBDF which menu is below the mouse: one with its title in the bar, or an open
; menu. MenuChanged opens and closes menus. ChooseItem finds the item, with the menu definition
; routine (MDEF). CheckHItem opens the submenu of an item. The title of the selected menu keeps its
; highlight until the application calls HiliteMenu(0).
;
; A block of 5 entries has the open menus. FlashFeedBack, CallChoose and the routines from
; SetTickCounters to CallDrawMDEF, but not SlopeFromLine, use the stack frame or these registers of
; MenuSelect:
;
;     D3.L  mouse position
;     D4.W  offset of the menu of the last loop, 0 = none
;     D5.W  offset of the last menu that was below the mouse, 0 = none
;     A2    the port of the Window Manager
;     A4    handle to the block of the open menus
;
; A desk accessory has a negative menu number. If the title in the bar is that of a desk accessory,
; SystemMenu gets the result, also for an item of its submenus.
;
; In:    4(SP).L  mouse position at the click, global coordinates
; Out:   8(SP).L  menu number in the high word, item number in the low word. 0 = no item, or an item
;                 of a desk accessory. If the routine in MBarHook stops the call, the result is the
;                 menu number with the item 0
;        MenuDisable.L  the menu number and the number of the item at the mouse, enabled or not
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines, the routines in
;        MBarHook, MenuHook and DeskHook, an FKEY resource, ResErrProc, EjectNotify, the window
;        definition functions, the grafProcs of the port, the desk accessory and the JGNEFilter
;        procedure change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1475-1727 (OrigninalMenuSelect)
;---------------------------------------------------------------------------------------------------
MenuSelect:
        LINK.W    A6,#-$28
        MOVEM.L   D2-D7/A2-A4,-(SP)
        ; One long of zeros has 2 uses. Its first word is the argument of HiliteMenu. Its second
        ; word is space for the result of WaitMouseUp.
        CLR.L     -(SP)
        _HiliteMenu                             ; no title has a highlight
        CLR.L     msResult(A6)                  ; result = 0
        CLR.L     MenuDisable                   ; no item at the mouse
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     DoneMSelect                   ; the button is up
        PEA       -msPort(A6)                   ; the port of the caller
        _GetPort
        MOVEA.L   WMgrPort,A2
        MOVE.L    A2,-(SP)
        _SetPort
        CLR.W     D5                            ; no menu below the mouse
        CLR.W     D4                            ; no menu before
        CLR.W     -msOpenMenus(A6)
        ; The frame does not have the 2 times for this call: the subsequent lines write them. The
        ; error has no effect, because CheckHItem calls the routine again before it uses the result.
        BSR.W     SetTickCounters
        CLR.L     -msLastItemNo(A6)             ; also msLastMenuNo
        CLR.W     -msFirstMenu(A6)
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.B    mbMenuDelay(A0),-msDelayTime(A6)
        MOVE.B    mbMenuDrag(A0),-msDragTime(A6)
        MOVE.L    msStart(A6),D3                ; D3 = mouse position
        MOVEQ     #5*msOpenSize,D0              ; 5 menus can be open
        _NewHandle
        MOVEA.L   A0,A4
MenuSelect.MSLoop:
        MOVEQ     #1,D0                         ; message 1: which menu is at this position?
        MOVE.L    D3,D1
        BSR.W     CALLMBARPROC
        TST.L     D0
        BMI.S     MenuSelect.SameMenu           ; negative: not in the bar and not in a menu
        BEQ.S     MenuSelect.InTitleNoMenu      ; 0: in the menu bar, but not on a title
        MOVE.W    D0,D5                         ; D5 = its offset
        BSR.W     GetMenuPtr
        MOVE.W    (A0),msResult(A6)             ; the menu number goes into the result
        BRA.S     MenuSelect.ChgMenu
MenuSelect.InTitleNoMenu:
        CLR.W     D5                            ; no menu
        CLR.W     msResult(A6)
MenuSelect.ChgMenu:
        CMP.W     D5,D4
        BEQ.S     MenuSelect.SameMenu           ; the menu of the last loop
        BSR.W     MenuChanged                   ; open it, and close the others
        BMI.W     DoneMS                        ; the routine in MBarHook stops MenuSelect
MenuSelect.SameMenu:
        TST.W     D5
        BEQ.S     MenuSelect.NextMouse          ; no menu is open
        BSR.W     ResetRectScrollData           ; the rectangle of this menu, for the MDEF
        BSR.W     ChooseItem                    ; find the item
        BSR.W     CheckHItem                    ; does the item have a submenu?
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
        MOVE.L    MenuHook,D0                   ; a routine of the application, called in each loop
        BEQ.S     MenuSelect.NoMenuHook
        MOVEA.L   D0,A0
        JSR       (A0)
MenuSelect.NoMenuHook:
        BRA.S     MenuSelect.MSLoop
        ; The button is up. Flash the selected item and close all menus.
MenuSelect.MouseUp:
        TST.W     D5
        BEQ.S     MenuSelect.NOFLASH            ; no menu is open
        BSR.W     GetMenuPtr
        MOVE.W    msResult+2(A6),D0             ; the item
        BSR.W     GetItemRecord
        BEQ.S     MenuSelect.FlashIt            ; no item
        CMPI.B    #hMenuCmd,itemCmd(A1)
        BNE.S     MenuSelect.FlashIt            ; a usual item
        CLR.W     msResult+2(A6)                ; an item with a submenu is not a command
        BRA.S     MenuSelect.JustRestore
MenuSelect.FlashIt:
        BSR.W     FlashFeedBack
MenuSelect.JustRestore:
        BSR.W     RestoreAllBits
MenuSelect.NOFLASH:
        TST.W     msResult+2(A6)                ; the item
        BNE.S     MenuSelect.setTheMenu
        CLR.W     msResult(A6)                  ; no item: the menu number is 0 also
        MOVE.W    -msFirstMenu(A6),D0
        BEQ.S     MenuSelect.setTheMenu         ; no title has a highlight
        ; D5 can be the offset of a submenu here. To remove the highlight, the MBDF puts
        ; back the pixels that it kept. It does nothing if the offset is more than lastRight.
        MOVE.W    D5,D0
        BSR.W     TurnIndexOff
        CLR.W     -msFirstMenu(A6)
MenuSelect.setTheMenu:
        MOVE.W    -msFirstMenu(A6),TheMenu
        TST.W     TheMenu
        BMI.S     MenuSelect.DoSysMenu          ; the title of a desk accessory
        TST.W     MBarEnable
        BMI.S     MenuSelect.DoSysMenu          ; negative: a desk accessory owns the menu bar
DoneMS:
        MOVEA.L   A4,A0                         ; the block of the open menus
        _DisposHandle
        MOVE.L    -msPort(A6),-(SP)
        _SetPort
DoneMSelect:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        MOVEQ     #0,D1                         ; the program OverVue must have 0 in D1 (MenuMgr.a:226-227)
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        CLR.W     (A0)                          ; no menu is open: the MBDF starts from here at the next call
        RTS
        ; The result is for a desk accessory. The number of a submenu is not its number. Thus the
        ; title goes into MBarEnable for the call: SystemMenu then looks for the desk accessory with
        ; that number.
MenuSelect.DoSysMenu:
        TST.W     MBarEnable
        BMI.S     MenuSelect.deskAccessory      ; it owns the bar: MBarEnable is set
        MOVE.W    TheMenu,MBarEnable
        MOVE.L    msResult(A6),-(SP)
        _SystemMenu                             ; the desk accessory gets the command
        CLR.L     msResult(A6)                  ; nothing for the application
        CLR.W     MBarEnable                    ; the application owns the bar again
        BRA.S     MenuSelect.done
MenuSelect.deskAccessory:
        MOVE.L    msResult(A6),-(SP)
        _SystemMenu                             ; the desk accessory gets the command
        CLR.L     msResult(A6)                  ; nothing for the application
MenuSelect.done:
        BRA.S     DoneMS

;---------------------------------------------------------------------------------------------------
; POPUPMENUSELECT                                                                           $0118EE
;
; FUNCTION PopUpMenuSelect (theMenu: MenuHandle; top, left, popUpItem: INTEGER): LONGINT. Opens a
; menu at a given place, and tracks the mouse in it and in its submenus. The menu must be in the
; menu list as a submenu. The caller gets the result, also for a menu of a desk accessory.
;
; The entry removes 3 of the arguments, and keeps one long. The stack is then the same as in
; MenuSelect, and the routine uses its frame, its subroutines and its end. MBarHeight is 0 during
; the loop. Thus the MBDF does not see the mouse in the menu bar.
;
; The first pass of the loop comes before the first GetMouse. It uses the D3 of the caller as the
; mouse position. If the menu is not in the list, the routine ends without the port of the caller,
; and the block of the open menus stays in memory.
;
; In:    4(SP).W  popUpItem: the item that must be at the given place
;        6(SP).L  its place: left in the high word, top in the low word, global coordinates
;        $A(SP).L  menu handle
; Out:   $E(SP).L  menu number in the high word, item number in the low word. 0 = no item
;        MenuDisable.L  the menu number and the number of the item at the mouse, enabled or not
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines, the routines in
;        MenuHook and DeskHook, an FKEY resource, ResErrProc, EjectNotify, the window definition
;        functions, the grafProcs of the port and the JGNEFilter procedure change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1739-1956
;---------------------------------------------------------------------------------------------------
POPUPMENUSELECT:
        MOVE.W    4(SP),D0                      ; popUpItem
        MOVE.L    6(SP),D1                      ; left and top
        MOVE.L    (SP),6(SP)                    ; the return address
        ADDQ.W    #6,SP                         ; one long of arguments stays: the menu handle
        LINK.W    A6,#-$2E
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVE.W    D0,-puItem(A6)
        MOVE.L    D1,-puTopLeft(A6)
        CLR.L     msResult(A6)                  ; result = 0
        CLR.L     MenuDisable                   ; no item at the mouse
        SUBQ.W    #2,SP
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     POPUPMENUSELECT.EndPopUpMS    ; the button is up
        PEA       -msPort(A6)                   ; the port of the caller
        _GetPort
        MOVEA.L   WMgrPort,A2
        MOVE.L    A2,-(SP)
        _SetPort
        CLR.W     D5                            ; no menu below the mouse
        CLR.W     D4                            ; no menu before
        CLR.W     -msOpenMenus(A6)
        ; The frame does not have the 2 times for this call: the subsequent lines write them. The
        ; error has no effect, because CheckHItem calls the routine again before it uses the result.
        BSR.W     SetTickCounters
        CLR.L     -msLastItemNo(A6)             ; also msLastMenuNo
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        MOVE.B    mbMenuDelay(A0),-msDelayTime(A6)
        MOVE.B    mbMenuDrag(A0),-msDragTime(A6)
        MOVEQ     #5*msOpenSize,D0              ; 5 menus can be open
        _NewHandle
        MOVEA.L   A0,A4
        ; Find the menu in the list and open it.
        MOVEA.L   puMenu(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D1                       ; menuID, the number
        BSR.W     GetHIndex
        MOVE.W    D0,D4
        BEQ.W     POPUPMENUSELECT.EndPopUpMS    ; it is not in the list
        MOVE.W    D4,D5
        BSR.W     DrawFirstMenu
        MOVE.W    MBarHeight,-(SP)              ; its value goes back at the end
        CLR.W     MBarHeight                    ; the MBDF ignores the menu bar
POPUPMENUSELECT.PopUpMSLoop:
        MOVEQ     #1,D0                         ; message 1: which menu is at this position?
        MOVE.L    D3,D1
        BSR.W     CALLMBARPROC
        TST.L     D0
        BMI.S     POPUPMENUSELECT.SameMenu      ; negative: not in a menu
        MOVE.W    D0,D5                         ; D5 = its offset
        BSR.W     GetMenuPtr
        MOVE.W    (A0),msResult(A6)             ; the menu number goes into the result
        CMP.W     D5,D4
        BEQ.S     POPUPMENUSELECT.SameMenu      ; the menu of the last loop
        BSR.W     MenuChanged                   ; an open submenu: all menus stay open
        BMI.S     POPUPMENUSELECT.DonePopUpMS   ; not here: MenuChanged does not call MBarHook for a submenu
POPUPMENUSELECT.SameMenu:
        TST.W     D5
        BEQ.S     POPUPMENUSELECT.NextMouse     ; no menu is open
        BSR.W     ResetRectScrollData           ; the rectangle of this menu, for the MDEF
        BSR.W     ChooseItem                    ; find the item
        BSR.W     CheckHItem                    ; does the item have a submenu?
        ; Read the mouse again. The loop ends when the button is up.
POPUPMENUSELECT.NextMouse:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.S     POPUPMENUSELECT.MouseUp       ; the button is up
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP)+,D3                      ; D3 = mouse position
        MOVE.L    MenuHook,D0                   ; a routine of the application, called in each loop
        BEQ.S     POPUPMENUSELECT.NoMenuHook
        MOVEA.L   D0,A0
        JSR       (A0)
POPUPMENUSELECT.NoMenuHook:
        BRA.S     POPUPMENUSELECT.PopUpMSLoop
        ; The button is up. Flash the selected item and close all menus.
POPUPMENUSELECT.MouseUp:
        TST.W     D5
        BEQ.S     POPUPMENUSELECT.NoFlash       ; no menu is open
        BSR.W     GetMenuPtr
        MOVE.W    msResult+2(A6),D0             ; the item
        BSR.W     GetItemRecord
        BEQ.S     POPUPMENUSELECT.FlashIt       ; no item
        CMPI.B    #hMenuCmd,itemCmd(A1)
        BNE.S     POPUPMENUSELECT.FlashIt       ; a usual item
        CLR.W     msResult+2(A6)                ; an item with a submenu is not a command
        BRA.S     POPUPMENUSELECT.JustRestore
POPUPMENUSELECT.FlashIt:
        BSR.W     FlashFeedBack
POPUPMENUSELECT.JustRestore:
        BSR.W     RestoreAllBits
POPUPMENUSELECT.NoFlash:
        TST.W     msResult+2(A6)                ; the item
        BNE.S     POPUPMENUSELECT.DonePopUpMS
        CLR.W     msResult(A6)                  ; no item: the menu number is 0 also
POPUPMENUSELECT.DonePopUpMS:
        MOVE.W    (SP)+,MBarHeight              ; the height of the bar again
        BRA.W     DoneMS
POPUPMENUSELECT.EndPopUpMS:
        BRA.W     DoneMSelect

;---------------------------------------------------------------------------------------------------
; SetTickCounters                                                                           $0119FE
;
; Starts the 2 times for submenus again: until a submenu opens, and until the mouse must be in it.
;
; In:    -msDelayTime(A6), -msDragTime(A6)  the 2 times in ticks, bytes
; Out:   -msDelayTicks(A6), -msDragTicks(A6)  the clock at the end of each time
; Uses:  D0, D1, A0, A1
; Name:  Apple, MenuMgr.a:2031
; Apple: Toolbox/MenuMgr/MenuMgr.a:2031-2051
;---------------------------------------------------------------------------------------------------
SetTickCounters:
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP),-msDelayTicks(A6)
        MOVEQ     #0,D0
        MOVE.B    -msDelayTime(A6),D0
        ADD.L     D0,-msDelayTicks(A6)
        MOVE.L    (SP)+,-msDragTicks(A6)
        MOVE.B    -msDragTime(A6),D0
        ADD.L     D0,-msDragTicks(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; ResetRectScrollData                                                                       $011A1E
;
; Gets the rectangle and the scroll position of the menu below the mouse. The last menu that opened
; can be a different one.
;
; In:    D5.W  offset of the menu
; Out:   -msMenuRect(A6)  the menu rectangle, 8 bytes
;        TopMenuItem, AtMenuBottom  its scroll position, if the menu is open
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:2053
; Apple: Toolbox/MenuMgr/MenuMgr.a:2053-2080
;---------------------------------------------------------------------------------------------------
ResetRectScrollData:
        MOVEQ     #9,D0                         ; message 9: get the rectangle
        MOVEQ     #0,D1                         ; no mouse position: not a new submenu
        MOVE.W    D5,D1
        BSR.W     CALLMBARPROC
        MOVEA.L   D0,A0                         ; the result is an address
        MOVE.L    (A0),-msMenuRect(A6)
        MOVE.L    4(A0),-msMenuRect+4(A6)
        MOVEQ     #$B,D0                        ; message 11: set the scroll position
        MOVE.W    D5,D1
        BSR.W     CALLMBARPROC
        RTS

;---------------------------------------------------------------------------------------------------
; MenuChanged                                                                               $011A3E
;
; Opens the menu below the mouse, if the mouse moved to a new title. It first closes the menus that
; were open. If the mouse moved into a submenu that is open, only the frame changes.
;
; The routine in MBarHook can stop MenuSelect with a value that is not 0. The title then keeps its
; highlight, and the result of MenuSelect is the menu number with the item 0.
;
; In:    D4.W  offset of the menu of the last loop, 0 = none
;        D5.W  offset of the new menu, 0 = none
;        D3.L  mouse position
;        msResult(A6).W  number of the new menu, 0 = none
; Out:   D4.W, D5.W  the new menu. Negative: stop, also in the condition codes
; Uses:  D0, D1, D4, D5, A0, A1, and what the menu bar and menu definition routines, the routine in
;        MBarHook and ResErrProc change
; Name:  Apple, MenuMgr.a:2082
; Apple: Toolbox/MenuMgr/MenuMgr.a:2082-2178
;---------------------------------------------------------------------------------------------------
MenuChanged:
        CLR.W     msResult+2(A6)                ; no item
        TST.W     D4
        BEQ.S     MenuChanged.SkipRestore       ; no menu was open
        BSR.W     GetA0List
        CMP.W     (A0),D5                       ; is the new menu in the bar?
        BGT.S     MenuChanged.EndMenuChg        ; no: an open submenu. Keep all menus
        TST.W     D5
        BEQ.S     MenuChanged.1                 ; the mouse is on no title
        BSR.S     ResetRectScrollData
MenuChanged.1:
        BSR.W     RestoreSomeBits               ; close the menus that opened after the new one
        BSR.S     SetTickCounters               ; start the times for submenus again
        CMPI.W    #msOpenSize,-msOpenMenus(A6)
        BEQ.S     MenuChanged.EndMenuChg        ; one menu stays: it is the new one, and it is open
        MOVE.W    D4,D0                         ; remove the highlight from the title before
        BSR.W     TurnIndexOff
MenuChanged.SkipRestore:
        MOVE.W    msResult(A6),-msFirstMenu(A6) ; its number, 0 = none
        TST.W     D5
        BEQ.S     MenuChanged.EndMenuChg        ; no new title
        MOVE.W    D5,D0
        BSR.W     TurnIndexOn                   ; highlight the new title
        MOVE.L    MBarHook,D0
        BEQ.S     MenuChanged.DoTheDraw
        ; The routine in MBarHook gets the rectangle of the menu before the menu opens.
        MOVEQ     #9,D0                         ; message 9: get the rectangle
        MOVEQ     #0,D1
        MOVE.W    D5,D1
        BSR.W     CALLMBARPROC
        MOVEA.L   D0,A0
        MOVE.L    (A0),-msMenuRect(A6)
        MOVE.L    4(A0),-msMenuRect+4(A6)
        MOVEA.L   MBarHook,A0
        PEA       -msMenuRect(A6)
        JSR       (A0)
        TST.W     D0                            ; 0 = continue
        BEQ.S     MenuChanged.DoTheDraw
        MOVE.W    #-1,D5                        ; stop MenuSelect
        BRA.S     MenuChanged.EndMenuChg
MenuChanged.DoTheDraw:
        BSR.W     DrawTheMenu
MenuChanged.EndMenuChg:
        MOVE.W    D5,D4                         ; this also sets the condition codes for the caller
        RTS

;---------------------------------------------------------------------------------------------------
; ChooseItem                                                                                $011AB0
;
; Finds the item below the mouse. The MDEF highlights an enabled item, removes the highlight from
; the item before, and scrolls the menu if necessary.
;
; In:    D3.L  mouse position
;        D5.W  offset of the menu
;        msResult+2(A6)  the item that has the highlight
; Out:   msResult+2(A6)  the new item, 0 = none or not enabled
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines and ResErrProc change
; Name:  Apple, MenuMgr.a:2180
; Apple: Toolbox/MenuMgr/MenuMgr.a:2180-2205
;---------------------------------------------------------------------------------------------------
ChooseItem:
        PEA       -msMenuRect(A6)
        _ClipRect                               ; the MDEF can draw only in the menu
        BSR.W     GetMenuPtr
        MOVE.W    #mChooseMsg,-(SP)
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; menu rectangle
        MOVE.L    D3,-(SP)                      ; mouse position
        PEA       msResult+2(A6)                ; the item number, the MDEF changes it
        BSR.W     CallMDefProc                  ; calls the MDEF, which removes its arguments
        MOVEQ     #$A,D0                        ; message 10: keep the scroll position, the MDEF can change it
        MOVE.W    D5,D1
        BSR.W     CALLMBARPROC
        RTS

;---------------------------------------------------------------------------------------------------
; CheckHItem                                                                                $011AD8
;
; Opens the submenu of the item below the mouse, if the mouse stays on the item for some time. For
; an item without a submenu, for a new item, or for no item, it closes the submenus that are open.
;
; In:    D5.W  offset of the menu
;        msResult(A6)  the menu number and the item number
; Out:   none
; Uses:  D0-D3, D5-D7, A0, A1, and what the menu bar and menu definition routines and ResErrProc
;        change
; Name:  Apple, MenuMgr.a:2207
; Apple: Toolbox/MenuMgr/MenuMgr.a:2207-2295
;---------------------------------------------------------------------------------------------------
CheckHItem:
        BSR.W     GetMenuPtr
        MOVE.W    msResult+2(A6),D0
        BEQ.S     CheckHItem.NotSameItem        ; no item
        BSR.W     GetItemRecord                 ; A1 = the 4 bytes after its text
        CMPI.B    #hMenuCmd,itemCmd(A1)
        BNE.S     CheckHItem.NotSameItem        ; the item has no submenu
        ; Is it the same item as in the last loop?
        MOVE.W    msResult(A6),D0
        CMP.W     -msLastMenuNo(A6),D0
        BNE.S     CheckHItem.NotSameItem
        MOVE.W    msResult+2(A6),D0
        CMP.W     -msLastItemNo(A6),D0
        BNE.S     CheckHItem.NotSameItem        ; no: the time starts again
        MOVE.L    A1,-(SP)
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        CMP.L     -msDelayTicks(A6),D0
        BLT.S     CheckHItem.EndChkHItem        ; not all of the time is over
        ; The mouse was on the item for the full time. The submenu opens, and the user can move the
        ; mouse into it.
        MOVEQ     #0,D1
        MOVE.B    itemMark(A1),D1               ; the mark character is the number of the submenu
        BSR.W     GetHIndex
        BEQ.S     CheckHItem.NotSameItem        ; there is no such submenu
        MOVE.W    D0,D5
        BSR.W     DrawTheMenu
        MOVE.W    D5,-msSubmenu(A6)
        MOVE.W    D4,D5                         ; back to the menu below the mouse
        BSR.W     ResetRectScrollData
        BSR.S     CheckDragging
        BRA.S     CheckHItem.EndChkHItem
CheckHItem.NotSameItem:
        BSR.W     RestoreSomeBits               ; close the submenus that opened after this menu
        BSR.W     SetTickCounters               ; start the times again
CheckHItem.EndChkHItem:
        MOVE.W    msResult+2(A6),-msLastItemNo(A6)
        MOVE.W    msResult(A6),-msLastMenuNo(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; CheckDragging                                                                             $011B48
;
; Lets the user move the mouse from an item into its submenu. On this way the mouse goes over other
; items, and without this routine their submenus open or this one closes.
;
; The routine first waits until the mouse moves out of the item. Then it makes a triangle: from the
; first position out of it to the 2 corners of the near side of the submenu. While the mouse is in
; the triangle, the submenu stays open, but not longer than the time in the parameter RAM. The
; angles of 3 lines show if the mouse is in the triangle.
;
;               + D4         D3  the first position out of the item
;             / |            D6  the mouse
;     D3    /   |            D4  the top corner of the submenu
;       + - D6  | submenu    D5  the bottom corner
;           \   |
;             \ |            If the submenu is on the left, D4 and D5 are
;               + D5         its right corners.
;
; The routine ends when the user releases the button, or when the mouse is in the submenu or out of
; the triangle. It also ends when there is no more time. It calls the routine in MenuHook in each
; loop. The second half of the code is after SlopeFromLine.
;
; In:    -msSubmenu(A6)  offset of the submenu in the menu list
;        D4.W  offset of the menu that has the item
; Out:   D3.L  the last mouse position of part 1. D6 has the positions after it
;        D5.W  the same as D4
; Uses:  D0-D3, D5-D7, A0, A1, and what the menu bar definition routine, the routines in MenuHook
;        and
;        DeskHook, an FKEY resource, ResErrProc, EjectNotify, the window definition functions, the
;        grafProcs of the port and the JGNEFilter procedure change
; Name:  Apple, MenuMgr.a:2297
; Apple: Toolbox/MenuMgr/MenuMgr.a:2297-2520
;---------------------------------------------------------------------------------------------------
CheckDragging:
        MOVEM.L   D4,-(SP)                      ; D4 gets a corner below
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP)+,D3                      ; D3 = mouse position
        ; Part 1: wait until the mouse moves out of the item.
CheckDragging.InRectLoop:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     DoneDragging                  ; the button is up
        MOVEQ     #1,D0                         ; message 1: which menu is at this position?
        MOVE.L    D3,D1
        BSR.W     CALLMBARPROC
        CMP.W     -msSubmenu(A6),D0
        BEQ.W     DoneDragging                  ; the mouse is in the submenu
        SUBQ.W    #2,SP                         ; space for the result of PtInRect
        SUBQ.W    #4,SP                         ; the position stays on the stack for PtInRect
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP),D3                       ; D3 = mouse position
        MOVE.L    MenuHook,D0                   ; a routine of the application, called in each loop
        BEQ.S     CheckDragging.NoMHook
        MOVEA.L   D0,A0
        JSR       (A0)
CheckDragging.NoMHook:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        PEA       mbItemRect(A0)                ; the rectangle of the item, from the MDEF
        _PtInRect
        MOVE.B    (SP)+,D0
        BNE.S     CheckDragging.InRectLoop      ; the mouse is in the item
        ; Part 2: get the 2 corners of the submenu on the side of the item.
        MOVEQ     #9,D0                         ; message 9: get the rectangle
        MOVEQ     #0,D1
        MOVE.W    -msSubmenu(A6),D1
        BSR.W     CALLMBARPROC
        MOVEA.L   D0,A0
        MOVE.L    (A0),D4                       ; D4 = the top left corner
        MOVE.W    bottom(A0),D5
        SWAP      D5
        MOVE.W    left(A0),D5                   ; D5 = the bottom left corner
        CMP.W     D3,D4                         ; is the submenu on the right side?
        BGT.S     CheckDragging.cornersReady
        MOVE.W    right(A0),D4                  ; no: use its right side, which is near the item
        MOVE.W    right(A0),D5
CheckDragging.cornersReady:
        BSR.W     SetTickCounters               ; the time to move starts here
DragLoop_MMGR:
        ; Part 3: the submenu stays open while the mouse is in the triangle.
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BEQ.W     DoneDragging                  ; the button is up
        SUBQ.W    #2,SP
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP),D6                       ; D6 = mouse position
        MOVE.L    MenuHook,D0                   ; a routine of the application, called in each loop
        BEQ.S     CheckDragging.NoMHook2
        MOVEA.L   D0,A0
        JSR       (A0)
CheckDragging.NoMHook2:
        MOVEA.L   MBSaveLoc,A0
        MOVEA.L   (A0),A0
        PEA       mbItemRect(A0)
        _PtInRect
        MOVE.B    (SP)+,D0
        BNE.W     CheckDragging.InRectLoop      ; the mouse is in the item again: start again
        MOVEQ     #1,D0                         ; message 1: which menu is at this position?
        MOVE.L    D6,D1
        BSR.W     CALLMBARPROC
        CMP.W     -msSubmenu(A6),D0
        BEQ.S     DoneDragging                  ; the mouse is in the submenu
        CMP.W     D3,D4
        BLT.S     ChkToLeft                     ; the submenu is on the left side
        CMP.W     D3,D6
        BLT.S     DoneDragging                  ; the mouse moves away from the submenu
        ; The submenu is on the right side. Compare the angles of the lines from D3 to the mouse, to
        ; the top corner and to the bottom corner.
        MOVE.L    D6,D1
        MOVE.L    D3,D0
        BSR.S     SlopeFromLine
        MOVE.W    D0,D7                         ; D7 = the angle to the mouse
        MOVE.L    D4,D1
        MOVE.L    D3,D0
        BSR.S     SlopeFromLine
        CMP.W     D0,D7
        BLT.S     DoneDragging                  ; the mouse is above the triangle
        MOVE.L    D5,D1
        MOVE.L    D3,D0
        BSR.S     SlopeFromLine
        CMP.W     D0,D7
        BGT.S     DoneDragging                  ; the mouse is below the triangle
        BRA.S     ChkTimeOut

;---------------------------------------------------------------------------------------------------
; SlopeFromLine                                                                             $011C20
;
; Calculates the angle of the line between 2 points. The code after it is the second half of
; CheckDragging.
;
; In:    D1.L, D0.L  the 2 points. The line goes from D0 to D1
; Out:   D0.W  the angle in degrees, 0 to 180
; Uses:  D0-D2, A0
; Name:  Apple, MenuMgr.a:2472 (a local label there)
; Apple: Toolbox/MenuMgr/MenuMgr.a:2472-2482
;---------------------------------------------------------------------------------------------------
SlopeFromLine:
        LEA       -$A(SP),SP                    ; space for the results: 4 bytes of DeltaPoint, 4 of FixRatio, 2 of AngleFromSlope
        MOVE.L    D1,-(SP)
        MOVE.L    D0,-(SP)
        _DeltaPoint                             ; the difference stays on the stack as the 2 arguments of FixRatio
        _FixRatio                               ; the slope: horizontal / vertical
        _AngleFromSlope
        MOVE.W    (SP)+,D0
        RTS
ChkToLeft:
        ; The submenu is on the left side. All 3 lines start at the other end, thus their angles are
        ; from 0 to 180 degrees too.
        CMP.W     D3,D6
        BGT.S     DoneDragging                  ; the mouse moves away from the submenu
        MOVE.L    D3,D1
        MOVE.L    D6,D0
        BSR.S     SlopeFromLine
        MOVE.W    D0,D7                         ; D7 = the angle from the mouse to D3
        MOVE.L    D3,D1
        MOVE.L    D4,D0
        BSR.S     SlopeFromLine
        CMP.W     D0,D7
        BGT.S     DoneDragging                  ; the mouse is above the triangle
        MOVE.L    D3,D1
        MOVE.L    D5,D0
        BSR.S     SlopeFromLine
        CMP.W     D0,D7
        BLT.S     DoneDragging                  ; the mouse is below the triangle
ChkTimeOut:
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP)+,D0
        CMP.L     -msDragTicks(A6),D0
        BGE.S     DoneDragging                  ; there is no more time
        BRA.W     DragLoop_MMGR
DoneDragging:
        MOVEM.L   (SP)+,D4
        MOVE.W    D4,D5                         ; D5 = the menu that has the item
        RTS

;---------------------------------------------------------------------------------------------------
; RestoreBits                                                                               $011C6A
;
; Closes the menu that opened last. The MBDF puts back the pixels that were behind it. If there was
; no memory for a copy of them, the windows there draw that area again.
;
; In:    A6.L  the stack frame of MenuSelect
; Out:   -msOpenMenus(A6)  one menu less
; Uses:  D0, A0, and what the menu bar definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:2522
; Apple: Toolbox/MenuMgr/MenuMgr.a:2522-2536
;---------------------------------------------------------------------------------------------------
RestoreBits:
        SUBQ.W    #msOpenSize,-msOpenMenus(A6)
        MOVEQ     #8,D0                         ; message 8: close the last menu
        BRA.W     CALLMBARPROC

;---------------------------------------------------------------------------------------------------
; RestoreSomeBits                                                                           $011C74
;
; Closes the menus that opened after the menu below the mouse. If that menu is not open, the routine
; closes all menus.
;
; A submenu can hide a part of the menu before it. Its item at that time is in the block of the open
; menus. The routine gives this item to ChooseItem, and the MDEF then draws this item and the new
; item again, if they are not the same one.
;
; In:    D3.L  mouse position
;        D5.W  offset of the menu below the mouse, 0 = none
; Out:   msResult+2(A6)  the item below the mouse, if the routine closed a submenu
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines and ResErrProc change
; Name:  Apple, MenuMgr.a:2538
; Apple: Toolbox/MenuMgr/MenuMgr.a:2538-2573
;---------------------------------------------------------------------------------------------------
RestoreSomeBits:
        MOVEA.L   (A4),A0
        MOVE.W    -msOpenMenus(A6),D0
        BEQ.S     RestoreSomeBits.RSBNone       ; no menu is open
        CMP.W     -4(A0,D0.W),D5                ; the offset of the last open menu
        BEQ.S     RestoreSomeBits.RSBNone       ; it is the menu below the mouse: no work
RestoreSomeBits.RSBLoop:
        MOVEA.L   (A4),A0
        MOVE.W    -msOpenMenus(A6),D0
        BEQ.S     RestoreSomeBits.RSBNone       ; no menu is open
        CMP.W     -4(A0,D0.W),D5
        BEQ.S     RestoreSomeBits.RSBDone
        MOVE.W    -2(A0,D0.W),msResult+2(A6)    ; the item of the menu before it
        BSR.S     RestoreBits
        BRA.S     RestoreSomeBits.RSBLoop
RestoreSomeBits.RSBDone:
        TST.W     -msOpenMenus(A6)
        BEQ.S     RestoreSomeBits.RSBNone
        BSR.W     ChooseItem                    ; draw its items again
RestoreSomeBits.RSBNone:
        RTS

;---------------------------------------------------------------------------------------------------
; RestoreAllBits                                                                            $011CA6
;
; Closes all menus. MenuSelect calls it after the user releases the button.
;
; In:    A6.L  the stack frame of MenuSelect
; Out:   -msOpenMenus(A6)  0
; Uses:  D0, A0, and what the menu bar definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:2575
; Apple: Toolbox/MenuMgr/MenuMgr.a:2575-2591
;---------------------------------------------------------------------------------------------------
RestoreAllBits:
        TST.W     -msOpenMenus(A6)
        BEQ.S     RestoreAllBits.RestoreDone
        BSR.S     RestoreBits
        BRA.S     RestoreAllBits
RestoreAllBits.RestoreDone:
        RTS

;---------------------------------------------------------------------------------------------------
; DrawFirstMenu                                                                             $011CB2
;
; Opens the first menu of PopUpMenuSelect. DrawTheMenu does not know this case: the given item must
; be at the given place. The MDEF calculates the rectangle of the menu from that place, with a
; message that only pop-up menus use. The MBDF then keeps the pixels behind the menu and draws the
; box.
;
; The routine in MBarHook gets no call for this menu.
;
; In:    D5.W  offset of the menu
;        -puItem(A6), -puTopLeft(A6)  the item and its place
; Out:   -msMenuRect(A6)  the menu rectangle, 8 bytes
;        TopMenuItem  its scroll position, from the MDEF
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines and ResErrProc change
; Name:  Apple, MenuMgr.a:2593
; Apple: Toolbox/MenuMgr/MenuMgr.a:2593-2641
;---------------------------------------------------------------------------------------------------
DrawFirstMenu:
        ADDQ.W    #msOpenSize,-msOpenMenus(A6)
        MOVE.W    -msOpenMenus(A6),D0
        MOVEA.L   (A4),A0
        MOVE.W    D5,-4(A0,D0.W)                ; the menu
        MOVE.W    msResult+2(A6),-2(A0,D0.W)    ; the item that it opens from
        MOVE.W    #mPopUpMsg,-(SP)              ; message 3 of the MDEF: calculate the rectangle
        BSR.W     GetMenuPtr
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; the MDEF writes the menu rectangle here
        MOVE.L    -puTopLeft(A6),-(SP)
        PEA       -puItem(A6)                   ; the item. The MDEF puts the scroll position here
        BSR.W     CallMDefProc
        MOVEQ     #7,D0                         ; message 7: keep the pixels and draw the box
        SWAP      D0
        MOVE.W    D5,D0                         ; the offset is a parameter in the high word
        SWAP      D0
        LEA       -msMenuRect(A6),A0
        MOVE.L    A0,D1
        BSR.W     CALLMBARPROC
        MOVE.W    -puItem(A6),TopMenuItem
        BSR.S     CallDrawMDEF
        RTS

;---------------------------------------------------------------------------------------------------
; DrawTheMenu                                                                               $011CFC
;
; Opens a menu or a submenu: the MBDF calculates its rectangle, keeps the pixels behind it and draws
; the box. Then the MDEF draws the items. If 5 menus are open, the routine does nothing.
;
; In:    D3.L  mouse position. A submenu opens at its height
;        D5.W  offset of the menu
;        msResult+2(A6)  the item of the menu before it
; Out:   -msMenuRect(A6)  the menu rectangle, 8 bytes
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines and ResErrProc change
; Name:  Apple, MenuMgr.a:2643
; Apple: Toolbox/MenuMgr/MenuMgr.a:2643-2693
;---------------------------------------------------------------------------------------------------
DrawTheMenu:
        CMPI.W    #5*msOpenSize,-msOpenMenus(A6)
        BEQ.S     DrawTheMenu.DoneDraw          ; no space for one more
        ADDQ.W    #msOpenSize,-msOpenMenus(A6)
        MOVE.W    -msOpenMenus(A6),D0
        MOVEA.L   (A4),A0
        MOVE.W    D5,-4(A0,D0.W)                ; the menu
        MOVE.W    msResult+2(A6),-2(A0,D0.W)    ; the item that it opens from
        MOVEQ     #0,D1                         ; no mouse position for a menu of the bar
        CMPI.W    #msOpenSize,-msOpenMenus(A6)
        BEQ.S     DrawTheMenu.NotHMenu          ; the first menu: a menu of the bar
        MOVE.L    D3,D1                         ; high word = vertical mouse position
DrawTheMenu.NotHMenu:
        MOVEQ     #9,D0                         ; message 9: calculate the rectangle
        MOVE.W    D5,D1                         ; low word = the offset
        BSR.W     CALLMBARPROC
        MOVEA.L   D0,A0
        MOVE.L    (A0),-msMenuRect(A6)
        MOVE.L    4(A0),-msMenuRect+4(A6)
        MOVEQ     #7,D0                         ; message 7: keep the pixels and draw the box
        SWAP      D0
        MOVE.W    D5,D0                         ; the offset is a parameter in the high word
        SWAP      D0
        LEA       -msMenuRect(A6),A0
        MOVE.L    A0,D1
        BSR.W     CALLMBARPROC
        MOVE.W    -msMenuRect+top(A6),TopMenuItem ; the menu starts at the top of its rectangle
        BSR.S     CallDrawMDEF
DrawTheMenu.DoneDraw:
        RTS

;---------------------------------------------------------------------------------------------------
; CallDrawMDEF                                                                              $011D54
;
; Tells the MDEF to draw the items of a menu. Then the MBDF keeps the scroll position, which the
; MDEF can change.
;
; In:    D5.W  offset of the menu
;        -msMenuRect(A6)  the menu rectangle, 8 bytes
;        TopMenuItem  the scroll position
; Out:   none
; Uses:  D0, D1, A0, A1, and what the menu bar and menu definition routines and ResErrProc change
; Name:  Apple, MenuMgr.a:2695
; Apple: Toolbox/MenuMgr/MenuMgr.a:2695-2734
;---------------------------------------------------------------------------------------------------
CallDrawMDEF:
        PEA       -msMenuRect(A6)
        _ClipRect                               ; the MDEF can draw only in the menu
        CLR.W     -(SP)                         ; message 0 = draw
        BSR.W     GetMenuPtr
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; menu rectangle
        SUBQ.W    #8,SP                         ; mouse position and item pointer: the MDEF ignores them
        BSR.S     CallMDefProc                  ; call the MDEF
        MOVEQ     #$A,D0                        ; message 10: keep the scroll position
        MOVE.W    D5,D1
        BSR.W     CALLMBARPROC
        RTS

;---------------------------------------------------------------------------------------------------
; CallMDefProc                                                                              $011D74
;
; Calls the menu definition routine (MDEF) of a menu. The caller pushes the 5 arguments of an MDEF,
; and this routine gives a copy of them to the MDEF. If the Memory Manager purged the MDEF, the
; routine loads it again. It does not examine the result of the load. A menu without an MDEF gets no
; call.
;
; After the call the MDEF is unlocked, also if it was locked before.
;
; In:    A0.L  pointer to the menu
;        4(SP).L  whichItem: address of the item number
;        8(SP).L  hitPt: mouse position
;        $C(SP).L  menuRect: address of the menu rectangle
;        $10(SP).L  theMenu: menu handle
;        $14(SP).W  message for the MDEF: 0 = draw, 1 = choose, 2 = calculate the size, 3 = the
;                   place of a pop-up menu
; Out:   from the MDEF, in its arguments. The routine removes the 18 bytes of arguments
; Uses:  D0, D1, A0, A1, and what the menu definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:2736
; Apple: Toolbox/MenuMgr/MenuMgr.a:2736-2790. The later source also sets A5 for the MDEF, and
;        flushes
;        the cache for a small MDEF
;---------------------------------------------------------------------------------------------------
CallMDefProc:
        MOVE.L    menuDefHandle(A0),D1
        BEQ.S     CallMDefProc.NoMenuDef        ; the menu has no MDEF
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        LEA       -$12(SP),SP                   ; space for a copy of the arguments, 18 bytes
        LEA       8(A6),A0
        MOVEA.L   SP,A1
        MOVEQ     #$12,D0
        _BlockMove
        MOVEA.L   D1,A0
        MOVEA.L   A0,A3
        MOVE.L    A0,-(SP)                      ; the MDEF
        _LoadResource
        _HLock                                  ; A0 is still its handle: LoadResource does not change it
        MOVEA.L   (A0),A0
        JSR       (A0)                          ; the MDEF removes its arguments
        MOVEA.L   A3,A0
        _HUnlock                                ; also if the MDEF was locked before
        MOVEA.L   (SP)+,A3
        UNLK      A6
CallMDefProc.NoMenuDef:
        MOVEA.L   (SP)+,A0                      ; the return address
        LEA       $12(SP),SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FlashFeedBack                                                                             $011DAC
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
        BSR.S     FullClip                      ; the clip region has no limits
FlashFeedBack.FLASHDONE:
        MOVE.W    (SP)+,D4
        RTS

;---------------------------------------------------------------------------------------------------
; FullClip                                                                                  $011DD4
;
; Sets the clip region to wideOpen, the region of QuickDraw that has no limits on the screen.
;
; In:    A5.L  the global variables of the program
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:2849-2865
;---------------------------------------------------------------------------------------------------
FullClip:
        MOVEA.L   (A5),A0
        MOVE.L    -$82(A0),-(SP)                ; the region wideOpen of QuickDraw, which has no limits on the screen
        _SetClip
        RTS

;---------------------------------------------------------------------------------------------------
; CallChoose                                                                                $011DDE
;
; Tells the MDEF to find and highlight the item at a given position. Then it waits for 3 ticks, thus
; the user sees the flash.
;
; In:    D1.L  mouse position
;        D5.W  offset of the menu
;        A6.L  the stack frame of MenuSelect
;        ToolScratch.W  the item that has the highlight
; Out:   ToolScratch.W  the new item
; Uses:  D0, D1, A0, A1, and what the menu definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:2792
; Apple: Toolbox/MenuMgr/MenuMgr.a:2792-2812
;---------------------------------------------------------------------------------------------------
CallChoose:
        MOVE.W    #mChooseMsg,-(SP)
        BSR.W     GetMenuPtr
        MOVE.L    A1,-(SP)                      ; menu handle
        PEA       -msMenuRect(A6)               ; menu rectangle
        MOVE.L    D1,-(SP)                      ; mouse position
        PEA       ToolScratch                   ; item number
        BSR.S     CallMDefProc                  ; calls the MDEF, which removes its arguments
        MOVEA.W   #3,A0                         ; 3 ticks = 1/20 second
        _Delay
        RTS

;---------------------------------------------------------------------------------------------------
; GetMenuBar                                                                                $011DFC
;
; FUNCTION GetMenuBar: Handle. Makes a copy of the menu list. A program keeps it, changes the menu
; bar, and gives the copy to SetMenuBar later. The menus themselves do not get a copy.
;
; In:    none
; Out:   4(SP).L  handle of the copy, or 0 if there is no menu list or no memory
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:2936-2946
;---------------------------------------------------------------------------------------------------
GetMenuBar:
        MOVEA.L   MenuList,A0
        MOVE.L    A0,4(SP)
        BEQ.S     GetMenuBar.exit               ; no list: the result is 0
        _HandToHand                             ; A0 = the copy
        MOVE.L    A0,4(SP)
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D0                       ; the offset of the last menu
        ; The header of the submenus comes 6 bytes after the last menu. Its long at 2 is the handle
        ; of the pixels behind the highlighted title. This handle must not be in 2 lists.
        CLR.L     menuTitleSave+mlEntrySize(A0,D0.W)
GetMenuBar.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SetMenuBar                                                                                $011E16
;
; PROCEDURE SetMenuBar (menuList: Handle). Puts a copy of a menu list in the place of the current
; menu list. The list of the caller stays. First the routine removes the highlight from the title.
; It does not draw the menu bar.
;
; The routine disposes of the current list before it makes the copy, and does not examine if there
; was memory for the copy.
;
; In:    4(SP).L  handle of the menu list, from GetMenuBar or GetNewMBar
; Out:   MenuList  the copy
;        TheMenu  0
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:2980-2999. There it also adds the system menus
;---------------------------------------------------------------------------------------------------
SetMenuBar:
        CLR.W     -(SP)
        _HiliteMenu
SetMenuBarList:
        ; No instruction of this ROM uses this label.
        MOVEA.L   MenuList,A0
        _DisposHandle
        MOVEA.L   4(SP),A0
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        _HandToHand                             ; A0 = the copy
        MOVE.L    A0,MenuList
        RTS

;---------------------------------------------------------------------------------------------------
; DisposeMenu                                                                               $011E2E
;
; Removes a menu from memory. The application must first remove it from the menu list with
; DeleteMenu.
;
; In:    4(SP).L  menu handle
; Out:   none
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/MenuMgr/MenuMgr.a:3028-3060. In 1994 the routine calls ReleaseResource for each
;        menu
; Map:   DISPOSEMENU
;---------------------------------------------------------------------------------------------------
DisposeMenu:
        MOVEA.L   4(SP),A0
        _HGetState                              ; bit 5 of the state: is the block a resource?
        BTST      #5,D0
        BEQ.S     DisposeMenu.block             ; no: NewMenu made it. A purged resource also comes here
        MOVE.L    A0,-(SP)
        _ReleaseResource                        ; yes: the Resource Manager must know that it goes away
        BRA.S     DisposeMenu.done
DisposeMenu.block:
        _DisposHandle
DisposeMenu.done:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; FlashMenuBar                                                                              $011E46
;
; Changes the look of a menu title, or inverts the full menu bar for the number 0. If the title has
; the highlight, the routine removes it. If not, the routine does the work of HiliteMenu. Two calls
; thus make a flash.
;
; Only one title can have the highlight, because the MBDF keeps the pixels behind only one.
;
; In:    4(SP).W  menu number, 0 = the full menu bar
; Out:   TheMenu  the menu with the highlighted title, 0 = none
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:1101-1143
; Map:   FLASHMENUBAR
;---------------------------------------------------------------------------------------------------
FlashMenuBar:
        TST.W     4(SP)
        BEQ.S     FlashMenuBar.FlashWholeBar    ; the full menu bar
        MOVE.W    TheMenu,D0
        BEQ.S     FlashMenuBar.DoHiliteMenu     ; no title has a highlight
        CMP.W     4(SP),D0
        BNE.S     FlashMenuBar.DoHiliteMenu     ; a different title has it
        MOVE.W    4(SP),D1
        BSR.W     GetIndex
        BEQ.S     FlashMenuBar.FlashExit        ; the menu is not in the list
        BSR.S     TurnIndexOff                  ; remove the highlight
        CLR.W     TheMenu
        BRA.W     TwoBytExit
FlashMenuBar.DoHiliteMenu:
        BRA.W     HILITEMENU                    ; the argument is still on the stack: HiliteMenu removes it
FlashMenuBar.FlashWholeBar:
        MOVEQ     #0,D0                         ; offset 0 = the full bar
        BSR.S     TurnIndexOn
FlashMenuBar.FlashExit:
        BRA.W     TwoBytExit

;---------------------------------------------------------------------------------------------------
; TurnIndexOff                                                                              $011E78
;
; Puts a menu title back to normal. MBDF 0 puts back the pixels that it kept. Without such a copy,
; it sets TheMenu to 0 and draws the full menu bar again. For the full bar, it ignores the
; difference between on and off, and inverts the bar each time.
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
; TurnIndexOn                                                                               $011E7C
;
; Highlights a menu title. The MBDF keeps the pixels behind the title in the menu list.
;
; In:    D0.W  offset of the entry, 0 = the full menu bar
; Out:   none
; Uses:  D0, D1, A0, and what the menu bar definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:1155
; Apple: Toolbox/MenuMgr/MenuMgr.a:1155-1167
;---------------------------------------------------------------------------------------------------
TurnIndexOn:
        MOVEQ     #1,D1                         ; 1 = with highlight
TurnIndexCom:
        SWAP      D1                            ; on or off goes into the high word
        MOVE.W    D0,D1                         ; the offset goes into the low word
        MOVEQ     #5,D0                         ; message 5 = highlight, continue in CallMBarProc

;---------------------------------------------------------------------------------------------------
; CALLMBARPROC                                                                              $011E84
;
; Calls the menu bar definition routine (MBDF). Its resource number is in the menu list. The routine
; gets the MBDF from the Resource Manager at each call, locks it for the call, and then puts back
; its state. It does not examine the result of GetResource.
;
; The messages of MBDF 0, from its jump table at $032CD2:
;
;     0  draw the menu bar                      7  keep the pixels, draw the box of a menu
;     1  which menu is at this position?        8  close the last menu
;     2  calculate the positions of the titles  9  get the rectangle of a menu
;     3  initialize                            10  keep the scroll position of a menu
;     4  end, no work in MBDF 0                11  set the scroll position again
;     5  highlight a title                     12  get the region of the menu bar
;     6  calculate the height of the bar       13  change the icon of the Apple menu
;
; In:    D0.L  message in the low word. The high word is a parameter, only for message 7
;        D1.L  parameter for the MBDF
; Out:   D0.L  result of the MBDF
; Uses:  D0, A0, and what the menu bar definition routine and ResErrProc change
; Name:  Apple, MenuMgr.a:622
; Apple: Toolbox/MenuMgr/MenuMgr.a:622-679
; Map:   CALLMBARPROC
;---------------------------------------------------------------------------------------------------
CALLMBARPROC:
        MOVEM.L   D4,-(SP)
        CLR.L     -(SP)                         ; space for the result
        MOVEA.L   MenuList,A0
        MOVEA.L   (A0),A0
        MOVE.W    mbResID(A0),-(SP)             ; variant: the low 3 bits of the resource number
        ANDI.W    #7,(SP)
        MOVE.W    D0,-(SP)                      ; message
        SWAP      D0
        MOVE.W    D0,-(SP)                      ; parameter 1: the high word
        MOVE.L    D1,-(SP)                      ; parameter 2
        SUBQ.W    #4,SP
        MOVE.L    #'MBDF',-(SP)
        MOVE.W    mbResID(A0),-(SP)
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data
        _GetResource
        MOVE.L    (SP)+,MBDFHndl
        MOVEA.L   MBDFHndl,A0
        _HGetState
        MOVE.L    D0,D4                         ; keep the state of the handle
        _HLock
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVEA.L   MBDFHndl,A0
        MOVE.L    D4,D0
        _HSetState
        MOVE.L    (SP)+,D0                      ; result of the MBDF
        MOVEM.L   (SP)+,D4
        RTS

;---------------------------------------------------------------------------------------------------
; GetItemRecord                                                                             $011ED6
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
;        D1.L  if not found, the address of the byte that ends the list. For an item number of 0 or
;              less, D1 gets the A1 of the caller.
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
GetItemProperty:
        MOVEA.L   $A(SP),A0
        MOVEA.L   (A0),A0
        MOVE.W    8(SP),D0
        BSR.S     GetItemRecord
        MOVEA.L   4(SP),A0
        CLR.B     (A0)                          ; high byte = 0
        MOVE.L    A1,D0
        BEQ.S     TenBytExit_MMGR               ; no such item: the low byte of the result does not change
        MOVE.B    0(A1,D2.W),1(A0)              ; low byte = the value
TenBytExit_MMGR:
        ; The end of routines with 10 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetItemIcon                                                                               $011F52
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
; SetItemIcon                                                                               $011F56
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
; GETITEMCMD                                                                                $011F5A
;
; PROCEDURE GetItemCmd (theMenu: MenuHandle; item: INTEGER; VAR cmdChar: CHAR). Gets the Command key
; of a menu item. The value $1B tells that the item has a submenu.
;
; In:    4(SP).L  pointer to the word for the result
;        8(SP).W  item number
;        $A(SP).L  menu handle
; Out:   the word  the character, 0 = no Command key
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3112-3120
;---------------------------------------------------------------------------------------------------
GETITEMCMD:
        MOVEQ     #itemCmd,D2
        BRA.S     GetItemProperty

;---------------------------------------------------------------------------------------------------
; SETITEMCMD                                                                                $011F5E
;
; PROCEDURE SetItemCmd (theMenu: MenuHandle; item: INTEGER; cmdChar: CHAR). Sets the Command key of
; a menu item.
;
; In:    4(SP).W  the character, in the low byte, 0 = no Command key
;        6(SP).W  item number
;        8(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:3152-3160
;---------------------------------------------------------------------------------------------------
SETITEMCMD:
        MOVEQ     #itemCmd,D2
        BRA.S     SetItemProperty

;---------------------------------------------------------------------------------------------------
; GetItemStyle                                                                              $011F62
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
; SetItemStyle                                                                              $011F66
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
; GetItemMark                                                                               $011F6A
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
; SetItemMark                                                                               $011F6E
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
; CheckItem                                                                                 $011F72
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
; UpChar                                                                                    $011F86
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
; MenuKey                                                                                   $011F92
;
; Finds the menu item for a Command key. The result has the same form as that of MenuSelect. The
; routine examines the menus of the bar from right to left, then the submenus. It ignores disabled
; menus and items. For an item in a submenu, the title of the menu in the bar gets the highlight.
;
; This routine has 3 faults:
;
;     - If the menu bar has no menus, the routine uses the header of the list as a menu handle.
;     - Items above 31 have no enable flag, and BTST reads the flags 0 to 31 again for them.
;     - With a menu bar of 3 pixels or less, HiliteMenu sets TheMenu to 0. The application then gets
;     the
;       command of a desk accessory, unless MBarEnable is negative.
;
; In:    4(SP).W  the character, in the low byte
; Out:   6(SP).L  menu number in the high word, item number in the low word. 0 = no item, or an item
;                 of a desk accessory.
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine, ResErrProc and the desk accessory
;        change
; Apple: Toolbox/MenuMgr/MenuMgr.a:3720-3867
;---------------------------------------------------------------------------------------------------
MenuKey:
        LINK.W    A6,#-$C
        MOVEM.L   D3-D6/A3,-(SP)
        MOVE.B    keyChar(A6),D0
        BSR.S     UpChar
        MOVE.B    D0,D4                         ; D4 = the character in upper case
        BSR.W     GetA0List
        MOVE.W    (A0),D5                       ; D5 = the offset of the last menu. No test for 0 is here
        CLR.W     D6                            ; D6 = where the loop ends. 0 = in the menus of the bar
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
        MOVE.B    itemCmd(A1),D0                ; the Command key of the item, 0 = none
        BSR.S     UpChar
        ; The values $1B to $1F are not Command keys. $1B = the item has a submenu, and its mark is
        ; then the submenu number.
        CMPI.B    #hMenuCmd,D0
        BLT.S     MenuKey.DoCompare             ; also the characters above $7F: the test uses signed numbers
        CMPI.B    #$1F,D0
        BHI.S     MenuKey.DoCompare
        BRA.S     MenuKey.KEYNEXTITEM
MenuKey.DoCompare:
        CMP.B     D0,D4
        BEQ.S     MenuKey.GOTMKEY               ; found
MenuKey.KEYNEXTITEM:
        ADDQ.W    #1,D3
        BRA.S     MenuKey.KEYITEMLOOP
MenuKey.NEXTBAR:
        SUBQ.W    #mlEntrySize,D5               ; the menu to the left
        CMP.W     D6,D5
        BGT.S     MenuKey.KEYBARLOOP
        TST.W     D6                            ; were these the submenus?
        BNE.S     MenuKey.KEYNOTFOUND           ; yes: no item has this key
        ; Then the submenus, also from the last to the first.
        BSR.W     GetHA0List
        MOVE.W    (A0),D5
        BEQ.S     MenuKey.KEYNOTFOUND           ; no submenus
        MOVE.L    MinusOne,D1                   ; -1 = the offset of the header
        BSR.W     GetHIndex
        ADD.W     D0,D5                         ; D5 = the last submenu
        MOVE.W    D0,D6                         ; D6 = the header, the last position
        BRA.S     MenuKey.KEYBARLOOP
MenuKey.KEYNOTFOUND:
        CLR.L     keyResult(A6)                 ; the result is 0
MenuKey.MKEYDONE:
        MOVEM.L   (SP)+,D3-D6/A3
        UNLK      A6
        BRA.W     TwoBytExit
        ; Found. Highlight the title of the menu, for the user to see which menu has the command.
MenuKey.GOTMKEY:
        BSR.W     GetMenuPtr
        MOVE.W    (A0),keyResult(A6)
        MOVE.W    D3,keyResult+2(A6)
        MOVE.W    keyResult(A6),-keySearch(A6)
        TST.W     D6
        BEQ.S     MenuKey.HiliteMBar            ; a menu of the bar: this is the title
        CLR.W     -keyInBar(A6)                 ; start in the submenus
        MOVEQ     #8,D4                         ; not more than 7 steps up
        BSR.S     FindParentMenu                ; find the menu in the bar that has it
MenuKey.HiliteMBar:
        MOVE.W    -keySearch(A6),-(SP)
        _HiliteMenu
        ; A desk accessory gets its commands from SystemMenu. A negative number of the title is its
        ; menu, and a negative MBarEnable tells that it has the full menu bar.
        TST.W     MBarEnable
        BMI.S     MenuKey.DeskMKey              ; negative: it has the full bar
        TST.W     TheMenu                       ; the menu with the title, also if the item is in a submenu
        BPL.S     MenuKey.MKEYDONE              ; a menu of the application
        ; As in MenuSelect: SystemMenu must find the desk accessory by the number of the title.
MenuKey.DeskMKey:
        TST.W     MBarEnable
        BMI.S     MenuKey.ownsBar
        MOVE.W    TheMenu,MBarEnable
        MOVE.L    keyResult(A6),-(SP)
        _SystemMenu
        CLR.L     keyResult(A6)                 ; nothing for the application
        CLR.W     MBarEnable                    ; the application owns the bar again
        BRA.S     MenuKey.MKEYDONE
MenuKey.ownsBar:
        MOVE.L    keyResult(A6),-(SP)
        _SystemMenu
        CLR.L     keyResult(A6)
        BRA.S     MenuKey.MKEYDONE

;---------------------------------------------------------------------------------------------------
; FindParentMenu                                                                            $01206E
;
; Finds the menu of the bar from which a submenu opens. Submenus can be in submenus: the routine
; first goes from submenu to submenu, until no other submenu has an item for it. Then it looks in
; the menus of the bar. Only the title is necessary for MenuKey.
;
; A menu that a program puts into the list with InsertMenu(menu, -1) can have no menu in the bar,
; for example a pop-up menu. Then the result is the number of the last submenu, and HiliteMenu
; highlights no title for it. At the eighth step the system stops with error 86, for example if 2
; submenus open each other.
;
; In:    -keySearch(A6)  number of the submenu
;        -keyInBar(A6)  0
;        D4.W  8: the maximum number of steps + 1
; Out:   -keySearch(A6)  number of the menu in the bar, or of the last submenu
; Uses:  D0-D6, A0, A1, A3
; Name:  Apple, MenuMgr.a:3869
; Apple: Toolbox/MenuMgr/MenuMgr.a:3869-3950
;---------------------------------------------------------------------------------------------------
FindParentMenu:
        SUBQ.W    #1,D4
        BEQ.S     FindParentMenu.NoParent       ; too many steps: the submenus make a circle
        BSR.W     GetHA0List
        MOVE.W    (A0),D5                       ; the size of the entries
        MOVE.L    MinusOne,D1                   ; -1 = the offset of the header
        BSR.W     GetHIndex
        ADD.W     D0,D5                         ; D5 = the last submenu
        MOVE.W    D0,D6                         ; D6 = the header, the last position
FindParentMenu.MenuLoop:
        BSR.W     GetMenuPtr
        MOVEA.L   A0,A3                         ; A3 = the menu
        MOVEQ     #1,D3                         ; D3 = item number
FindParentMenu.ItemLoop:
        MOVEA.L   A3,A0
        MOVE.L    D3,D0
        BSR.W     GetItemRecord
        BEQ.S     FindParentMenu.NextMenu       ; no more items
        CMPI.B    #hMenuCmd,itemCmd(A1)
        BNE.S     FindParentMenu.NextItem       ; the item has no submenu
        MOVEQ     #0,D1
        MOVE.B    itemMark(A1),D1               ; its number
        CMP.W     -keySearch(A6),D1
        BNE.S     FindParentMenu.NextItem       ; a different submenu
        MOVE.W    (A3),-keySearch(A6)           ; found: then look for this menu
        TST.W     -keyInBar(A6)
        BEQ.S     FindParentMenu                ; it is a submenu too: one more step up
        BRA.S     FindParentMenu.FindParentEnd  ; it is in the bar: complete
FindParentMenu.NextItem:
        ADDQ.W    #1,D3
        BRA.S     FindParentMenu.ItemLoop
FindParentMenu.NextMenu:
        SUBQ.W    #mlEntrySize,D5               ; the menu before
        CMP.W     D6,D5
        BGT.S     FindParentMenu.MenuLoop
        TST.W     -keyInBar(A6)
        BEQ.S     FindParentMenu.WereOK         ; no other submenu has it: look in the bar
        BRA.S     FindParentMenu.FindParentEnd  ; no menu of the bar opens it
FindParentMenu.NoParent:
        MOVE.W    #dsHMenuFindErr,D0
        _SysError
FindParentMenu.WereOK:
        ADDQ.W    #1,-keyInBar(A6)              ; 1
        BSR.W     GetA0List
        MOVE.W    (A0),D5                       ; D5 = the last menu of the bar
        CLR.W     D6                            ; the loop ends at the start of the list
        BRA.S     FindParentMenu.MenuLoop
FindParentMenu.FindParentEnd:
        RTS

;---------------------------------------------------------------------------------------------------
; GetItem                                                                                   $0120DE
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
        ; No code of this ROM calls these lines. In the later source (DirtyHMenus, MenuMgr.a:1958),
        ; PopUpMenuSelect uses them: they tell that the size of each submenu is not correct.
        BSR.W     GetHA0List
        MOVE.W    (A0),D5                       ; the size of the entries
        MOVE.L    MinusOne,D1                   ; -1 = the offset of the header
        BSR.W     GetHIndex
        ADD.W     D0,D5                         ; D5 = the last submenu
        MOVE.W    D0,D6                         ; D6 = the header, the last position
GetItem.MenuLoop:
        BSR.W     GetMenuPtr                    ; the next submenu
        MOVE.L    A1,-(SP)
        BSR.S     DirtyMenuSize
        SUBQ.W    #mlEntrySize,D5               ; the submenu before
        CMP.W     D6,D5
        BGT.S     GetItem.MenuLoop
        RTS

;---------------------------------------------------------------------------------------------------
; DirtyMenuSize                                                                             $012124
;
; Tells that the size of a menu is not correct: width and height become -1. Thus the next use of the
; menu calculates them again.
;
; In:    4(SP).L  menu handle
; Out:   menuWidth, menuHeight  -1. The routine removes the argument
; Uses:  A0
; Name:  Apple, MenuMgr.a:1986
; Apple: Toolbox/MenuMgr/MenuMgr.a:1986-1999
;---------------------------------------------------------------------------------------------------
DirtyMenuSize:
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    #-1,menuWidth(A0)             ; also menuHeight, the next word
        BRA.S     StripIt

;---------------------------------------------------------------------------------------------------
; CALCMENUSIZE                                                                              $012134
;
; PROCEDURE CalcMenuSize (theMenu: MenuHandle). Calls the MDEF of a menu to calculate the width and
; the height of the menu. The MDEF writes them into the menu. During the call, the port of the
; Window Manager is the current port.
;
; In:    4(SP).L  menu handle
; Out:   menuWidth, menuHeight  the size, from the MDEF
; Uses:  D0, D1, A0, A1, and what the menu definition routine and ResErrProc change
; Apple: Toolbox/MenuMgr/MenuMgr.a:2001-2029
;---------------------------------------------------------------------------------------------------
CALCMENUSIZE:
        SUBQ.L    #4,SP                         ; space for the port of the caller
        MOVE.L    SP,-(SP)
        _GetPort
        MOVEA.L   WMgrPort,A1
        MOVE.L    A1,-(SP)
        _SetPort
CalcMenuSize:
        MOVE.W    #mSizeMsg,-(SP)
        MOVEA.L   $A(SP),A0                     ; the argument, above the message, the port and the return address
        MOVE.L    A0,-(SP)                      ; menu handle
        CLR.L     -(SP)                         ; the rectangle, the point and the item are not important here
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVEA.L   (A0),A0
        BSR.W     CallMDefProc
        _SetPort                                ; the port of the caller, from the stack
StripIt:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
        ; No code of this ROM comes to these 6 instructions. They test if an item is enabled. A3 has
        ; the menu handle, D4 the item number.
        MOVEA.L   (A3),A0
        MOVE.L    menuEnable(A0),D0
        BTST      D4,D0
        BEQ.S     CALCMENUSIZE.exit             ; the item is disabled: the condition code is "equal"
        BTST      #0,D0                         ; the full menu
CALCMENUSIZE.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; NewMenu                                                                                   $01216E
;
; Makes an empty menu with a title. The menu uses the standard MDEF, number 0. The routine does not
; examine the result of NewHandle or GetResource.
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
        MOVEQ     #0,D0
        SUBQ.W    #4,SP
        MOVE.L    #'MDEF',-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data
        _GetResource
        MOVEA.L   (SP)+,A0
        ; GetResource can move memory. Thus the routine gets the address of the menu from the handle
        ; again.
        MOVEA.L   $C(SP),A1
        MOVEA.L   (A1),A1
        ADDQ.W    #menuDefHandle,A1
        MOVE.L    A0,(A1)+                      ; menuDefHandle
        MOVE.L    MinusOne,(A1)+                ; menuEnable: enable the menu and all items
        MOVE.W    (SP)+,D1                      ; the length of the title
        MOVEA.L   4(SP),A0                      ; copy the title with its length byte
NewMenu.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,NewMenu.copy
        CLR.B     (A1)+                         ; a text with length 0 ends the list
        BRA.W     SIXBYTEXIT_MMGR

;---------------------------------------------------------------------------------------------------
; AppendMenu                                                                                $0121C0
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
; InsMenuItem                                                                               $0121C8
;
; Puts items into a menu after a given item. The string can have more than one item. Special
; characters in the string set the icon, the mark, the Command key, the style and the submenu.
;
; All new items go to the same position. Thus they are in the menu in the opposite sequence, also
; after the last item. With a number that is much too large, such as the 999 of AppendMenu, each
; item goes to the end, and they keep their sequence.
;
; In:    4(SP).W  put the items after this item, 0 = at the start
;        6(SP).L  pointer to the string with the items
;        $A(SP).L  menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4061-4089
; Map:   INSMENUITEM
;---------------------------------------------------------------------------------------------------
InsMenuItem:
        LINK.W    A6,#-$11C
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
; AddString                                                                                 $0121EA
;
; Reads the string with the items, one character at a time. AppendChar gets each character and
; collects the item in the stack frame. At the end of an item, CloseItem puts it into the menu. The
; Script Manager tells which bytes are part of a character with 2 bytes.
;
; There are 2 faults. For a string of 255 characters the loop has no end, because the compare uses
; only the low byte of the index. The bytes after the string then become text of the item. Also, the
; Script Manager gets the address of the length byte, and not that of the first character. In a
; script with 2-byte characters, the length can thus look like the first byte of a character. A
; special character at the start of the string then stays in the text.
;
; In:    A3.L  menu handle
;        A4.L  the string with the items
;        D6.W  number that the caller wants. GetGoodIndex limits it
;        A6.L  the stack frame of InsMenuItem
; Out:   the menu has the items, and its size is not correct
; Uses:  D0-D3, D5, A0-A2
; Name:  Apple, MenuMgr.a:4091
; Apple: Toolbox/MenuMgr/MenuMgr.a:4091-4134
;---------------------------------------------------------------------------------------------------
AddString:
        BSR.S     InitItem
        MOVEQ     #0,D3                         ; the index of the character
        BRA.S     AddString.EndApLoop
AddString.APLOOP:
        SUBQ.L    #2,SP                         ; the result
        MOVE.L    A4,-(SP)
        MOVE.W    D3,-(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        MOVE.W    (SP)+,D2                      ; D2 = 0: a character with 1 byte. Other values: a part of a character with 2 bytes
        MOVE.B    0(A4,D3.W),D0
        BSR.S     AppendChar
AddString.EndApLoop:
        ADDQ.L    #1,D3
        CMP.B     (A4),D3                       ; the length byte
        BLS.S     AddString.APLOOP
        BSR.W     CloseItem                     ; the last item has no character at its end
        MOVE.L    A3,-(SP)
        BSR.W     DirtyMenuSize                 ; the size is not correct now
        RTS

;---------------------------------------------------------------------------------------------------
; InitItem                                                                                  $012218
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
        ; semicolon: end of the item, ( disabled, $1B submenu.
        DC.B      '^/!<',$0D,';('
        DC.B      $1B                           ; submenu
StyleChrTab:
        ; The letters after <: bold, italic, underline, outline, shadow. The index is the bit number
        ; in the style byte.
        DC.B      'BIUOS'
        DC.B      $00                           ; makes the length even

;---------------------------------------------------------------------------------------------------
; AppendChar                                                                                $012230
;
; Processes one character of the string for AppendMenu or InsMenuItem. A usual character goes to the
; end of the text. A special character sets the state, and the next character is then its value. A
; return or a semicolon ends the item.
;
; The states: 0 = a usual character, 1 = icon number, 2 = Command key, 3 = mark, 4 = style, 8 =
;             submenu number.
;
; In:    D0.B  character
;        D2.W  0 = a character with 1 byte, other values = a part of a character with 2 bytes
;        A6.L  the stack frame of InsMenuItem
; Out:   the fields niProps, niState, niFlags, niCount and niText of the frame
; Uses:  D0-D2, D5, A0-A2
; Name:  Apple, MenuMgr.a:4146
; Apple: Toolbox/MenuMgr/MenuMgr.a:4146-4258
;---------------------------------------------------------------------------------------------------
AppendChar:
        MOVEQ     #0,D1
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
        CMPI.W    #8,D1
        BNE.S     AppendChar.NotHierMenu        ; not a submenu
        ; The number of a submenu: the third byte is the mark. The second byte, the Command key,
        ; gets $1B.
        MOVE.W    #itemCmd+1,D1
        MOVE.B    #hMenuCmd,0(A0,D1.W)
        MOVE.W    #itemMark+1,D1
AppendChar.NotHierMenu:
        MOVE.B    D0,0(A0,D1.W)                 ; the icon, command key, mark or style
        CLR.B     -niState(A6)                  ; no item byte waits for the next character
        RTS
AppendChar.NORMSTATE:
        TST.W     D2
        BNE.S     AppendChar.MultiChar          ; a part of a character with 2 bytes has no special meaning
        ; Look for the character in the table ^ / ! < return ; ( $1B from the end to the start.
        LEA       MCharTable(PC),A0
        MOVEQ     #7,D1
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
        BLE.S     AppendChar.PropertyChar
        CMPI.W    #7,D1                         ; $1B?
        BNE.S     AppendChar.CHECKTERM
AppendChar.PropertyChar:
        ADDQ.W    #1,D1                         ; index 0-3 becomes state 1-4, and $1B gets state 8
        MOVE.B    D1,-niState(A6)
        RTS
AppendChar.CHECKTERM:
        SUBQ.W    #6,D1                         ; is it ( ?
        BNE.S     CloseItem                     ; no, a return or a semicolon: the item is complete
        ST        -niFlags(A6)                  ; yes: the item starts disabled
        RTS

;---------------------------------------------------------------------------------------------------
; CloseItem                                                                                 $0122C6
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
; GetGoodIndex                                                                              $0122D4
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
; InsertTheItem                                                                             $0122E8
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
        ; Find the position. For the number after the last item, D1 points to the zero byte at the
        ; end of the menu. A fault: D5 can be 0 or negative, and D1 is then 0.
        ; _Munger then moves the bytes from address 0 up.
        BSR.S     GetGoodIndex                  ; D5 = the number, not more than the count plus one
        MOVE.W    D5,D0
        MOVEA.L   (A3),A0
        BSR.W     GetItemRecord                 ; A0 = the record of item D5
        BEQ.S     InsertTheItem.build           ; the number after the last item, or a bad one (above)
        MOVE.L    A0,D1                         ; the new record goes before this one
        MOVEA.L   (A3),A0
        BSR.S     AddEnableBit                  ; only here: at the end, no subsequent item has a bit that must move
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
        MOVE.L    A3,-(SP)                      ; there was a ( in the text: disable the item
        MOVE.W    D5,-(SP)
        BSR.W     DisableItem
InsertTheItem.InsertDone:
        RTS

;---------------------------------------------------------------------------------------------------
; AddEnableBit                                                                              $01233E
;
; Puts an enable bit into the flags of a menu, for a new item. The bit is 1. The bits of the items
; after it move up by one, and the last one goes away. Items above 31 have no bit, and the routine
; does nothing for them.
;
; In:    A0.L  pointer to the menu
;        D5.W  item number
; Out:   menuEnable  the new flags
; Uses:  D0, D2
; Name:  ours. In the source of 1994, InsertEnableBit has this address
; Apple: Toolbox/MenuMgr/MenuMgr.a:4349-4366
;---------------------------------------------------------------------------------------------------
AddEnableBit:
        CMPI.W    #31,D5
        BHI.S     AddEnableBit.DoneInsert       ; no flag for this item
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
AddEnableBit.DoneInsert:
        RTS

;---------------------------------------------------------------------------------------------------
; GETMHANDLE                                                                                $01235A
;
; _GetMHandle: gets the handle of the menu or submenu that has a given number and is in the menu
; list. The submenus come first.
;
; In:    4(SP).W  menu number
; Out:   6(SP).L  menu handle, or NIL if the menu list does not have the menu
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/MenuMgr/MenuMgr.a:4368-4394
;---------------------------------------------------------------------------------------------------
GETMHANDLE:
        CLR.L     6(SP)                         ; result NIL
        MOVEQ     #0,D1                         ; GetHIndex uses all 32 bits
        MOVE.W    4(SP),D1
        BSR.W     GetHIndex
        BNE.S     GETMHANDLE.GotRMenu           ; a submenu
        BSR.W     GetIndex                      ; D0 = offset of its entry in the menu list
        BEQ.S     GETMHANDLE.done               ; not in the list
GETMHANDLE.GotRMenu:
        MOVE.W    D5,-(SP)
        MOVE.W    D0,D5                         ; the next routine wants the offset in D5
        BSR.W     GetMenuPtr                    ; A1 = menu handle
        MOVE.W    (SP)+,D5
        MOVE.L    A1,6(SP)                      ; the result
GETMHANDLE.done:
        BRA.W     TwoBytExit                    ; remove the number and return

;---------------------------------------------------------------------------------------------------
; DELMENUITEM                                                                               $012382
;
; _DelMenuItem: removes an item from a menu. The routine does only the part for the enable bits.
; Then it goes into SETITEM, which then replaces the full item record with no bytes. There is no
; test for a number after the last item: up to 31, it removes an enable bit but no item. Item 0
; removes the bit of the menu. The items above 31 have no bit.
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
        CMPI.W    #31,D0
        BHI.S     DELMENUITEM.find              ; no flag for this item
        ; Remove the enable bit of item n. The bits above it move down by one, and bit 31 becomes 1.
        MOVE.L    menuEnable(A0),D1
        MOVE.W    D0,D2                         ; 32-n, and NEG sets X: this is the new bit 31
        SUBI.W    #$20,D2
        NEG.W     D2
        ROXL.L    D2,D1                         ; bit n goes into X, and the new 1 comes in
        ROL.L     D0,D1                         ; the other bits go back to their positions
        MOVE.L    D1,menuEnable(A0)
DELMENUITEM.find:
        BSR.W     GetItemRecord                 ; A0 = the item record
        BEQ.S     SetIDone                      ; no such item
        MOVEQ     #5,D4                         ; remove the length byte and the 4 item bytes, and the text
        MOVEQ     #0,D2                         ; put no bytes there
        MOVEA.L   D2,A2
        BRA.S     SICommon                      ; go on in SETITEM

;---------------------------------------------------------------------------------------------------
; SETITEM                                                                                   $0123BA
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
; SETMENUFLASH                                                                              $012400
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
; AddResMenu                                                                                $01240A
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
; InsrtResMenu                                                                              $012412
;
; _InsertResMenu: puts the names of all resources of a type into a menu, after a given item. The new
; items are in the sequence of the International Utilities. A name that starts with a . or a %
; character does not go into the menu, and each new name comes only one time.
;
; For 'FONT' or 'FOND' the routine does the work 2 times: first for the 'FOND' resources and then
; for the 'FONT' resources. A font that has the same name in the 2 types thus gives only one item.
; The routine changes the type in the arguments of the caller for this. If the Script Manager is
; there, a font that is not Roman also gets its script number into the item. The MDEF then draws the
; name with the font of that script.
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
        CLR.W     D0                            ; D0 = 1 for fonts
        CMPI.L    #'FONT',6(SP)
        BEQ.S     InsrtResMenu.isFont
        CMPI.L    #'FOND',6(SP)
        BNE.S     InsrtResMenu.frame
InsrtResMenu.isFont:
        MOVEQ     #1,D0
InsrtResMenu.frame:
        LINK.W    A6,#-irmFont
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    D0,-irmFont(A6)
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
        BEQ.W     InsrtResMenu.nexttype         ; none of this type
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
        BEQ.W     InsrtResMenu.skip             ; no
        CMPI.B    #'.',1(A4)                    ; a driver, for example
        BEQ.W     InsrtResMenu.skip
        CMPI.B    #'%',1(A4)
        BEQ.W     InsrtResMenu.skip
        ; Find the position in the group: before the first item with a larger name. D6 = item
        ; number, A2 = its record.
        MOVE.W    D5,D6
        CMP.W     D7,D6
        BEQ.S     InsrtResMenu.position         ; the group has no items
        MOVEA.L   (A3),A0
        MOVE.W    D6,D0
        BSR.W     GetItemRecord
        MOVEA.L   A0,A2                         ; record of the first item in the group
InsrtResMenu.compare:
        TST.B     (A2)                          ; end of the menu?
        BEQ.S     InsrtResMenu.position
        SUBQ.W    #2,SP
        MOVEA.L   A2,A0                         ; the text of the item
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                      ; D0 = its length
        MOVE.L    A0,-(SP)
        MOVEA.L   A4,A0                         ; the new name
        MOVEQ     #0,D1
        MOVE.B    (A0)+,D1                      ; D1 = its length
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    D1,-(SP)
        ; IUMagString compares the 2 texts. The menu has a lock, because the call can move memory.
        ; ResLoad is true for a short time, because the call can load the package.
        MOVEA.L   A3,A0
        _HLock
        MOVE.W    MinusOne,ResLoad              ; true
        MOVE.W    #iuMagString,-(SP)
        _Pack6
        CLR.W     ResLoad
        MOVEA.L   A3,A0
        _HUnlock
        MOVE.W    (SP)+,D0                      ; 1 = the item is larger, 0 = equal, -1 = the name is larger
        BGT.S     InsrtResMenu.position         ; the item is larger: the name goes before it
        ; A bug: the item can be the one after the group, which has no relation to the resources. If
        ; it has the same text and the group has an item, the name does not go into the menu.
        ; The 1994 source compares only the new items (MenuMgr.c:88-107).
        BEQ.S     InsrtResMenu.skip             ; they are the same: do not add it again
        CMP.W     D7,D6                         ; after the last item of the group?
        BEQ.S     InsrtResMenu.position
        ; The next item. The step is the text, its length byte and the 4 item bytes.
        MOVEQ     #0,D0
        MOVE.B    (A2),D0
        ADDQ.W    #5,D0
        ADDA.L    D0,A2
        ADDQ.W    #1,D6
        BRA.S     InsrtResMenu.compare
        ; D6 is the position. For a font, find its script. The trap table shows if the Script
        ; Manager is there: without it, the trap has the address of _Unimplemented.
InsrtResMenu.position:
        TST.W     -irmFont(A6)
        BEQ.S     InsrtResMenu.insert           ; not a font
        MOVE.W    #$9F,D0                       ; trap $A89F: _Unimplemented
        _GetTrapAddress
        MOVE.L    A0,D1
        MOVE.W    #$B5,D0                       ; trap $A8B5: _ScriptUtil
        _GetTrapAddress
        CMP.L     A0,D1
        BEQ.S     InsrtResMenu.insert           ; no Script Manager
        MOVE.L    A4,-(SP)                      ; the name
        PEA       -irmFontNo(A6)
        _GetFNum
        CLR.W     -(SP)                         ; space for the result
        MOVE.W    -irmFontNo(A6),-(SP)
        MOVE.L    #-$7DFDFFFA,-(SP)             ; $82020006: Font2Script, 2 bytes of arguments and 2 of result
        _ScriptUtil
        MOVE.W    (SP)+,D0                      ; the script number
        BEQ.S     InsrtResMenu.insert           ; 0 = Roman: a usual item
        MOVE.B    #$1C,-niProps+itemCmd(A6)     ; in the place of the Command key: the icon byte is a script number
        MOVE.B    D0,-niProps+itemIcon(A6)
        ; CloseItem puts the name into the menu as item D6. It changes D5.
InsrtResMenu.insert:
        MOVE.W    D5,-(SP)
        BSR.W     CloseItem
        MOVE.W    (SP)+,D5
        ADDQ.W    #1,D7                         ; the group has one item more
InsrtResMenu.skip:
        ADDQ.W    #1,D3
        CMP.W     D4,D3
        BLE.W     InsrtResMenu.resource
        ; After 'FOND' do the same for 'FONT'.
InsrtResMenu.nexttype:
        CMPI.L    #'FOND',irmType(A6)
        BNE.S     InsrtResMenu.finish
        MOVE.B    #'T',irmType+3(A6)            ; 'FOND' becomes 'FONT'
        BRA.W     InsrtResMenu.pass
InsrtResMenu.finish:
        MOVE.L    A3,-(SP)
        _CalcMenuSize
        MOVEA.L   A3,A0
        _HUnlock
        _SetResLoad                             ; the initial ResLoad is on the stack as its argument
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        BRA.W     TenBytExit_MMGR               ; remove the 10 bytes of arguments and return

;---------------------------------------------------------------------------------------------------
; CountMItems                                                                               $012570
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
; PlotIcon                                                                                  $01258C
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
