; GMGR.s
; Calls that get objects from resources (Toolbox/GetMgr/GetMgr.a)
; $015298-$015518
;
; The start of DESKMGR.s also tells about this file.
;
; FAULTS. GetMenu and GetNewMBar have faults.

;---------------------------------------------------------------------------------------------------
; GetPattern                                                                                $015298
;
; Gets a pattern ('PAT ') by its ID. The other small routines of this type put their type in D0 and
; use the same code.
;
; FUNCTION GetPattern(patID: INTEGER): PatHandle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Name:  Apple, GetMgr.a:111
; Apple: Toolbox/GetMgr/GetMgr.a:111-124
; Map:   GMGR and GETPATTERN
;---------------------------------------------------------------------------------------------------
GetPattern:
GMGR:
        MOVE.L    #'PAT ',D0
GetCommon:
        SUBQ.W    #4,SP                         ; D0 = the type
        MOVE.L    D0,-(SP)
        MOVE.W    $C(SP),-(SP)                  ; the ID
        _GetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        MOVE.L    D0,(SP)                       ; the result is above the argument
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetCursor                                                                                 $0152B2
;
; Gets a cursor ('CURS') by its ID. The work is in GetCommon.
;
; FUNCTION GetCursor(cursorID: INTEGER): CursHandle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/GetMgr/GetMgr.a:132-135
;---------------------------------------------------------------------------------------------------
GetCursor:
        MOVE.L    #'CURS',D0
        BRA.S     GetCommon

;---------------------------------------------------------------------------------------------------
; GetString                                                                                 $0152BA
;
; Gets a string ('STR ') by its ID. The work is in GetCommon.
;
; FUNCTION GetString(stringID: INTEGER): StringHandle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/GetMgr/GetMgr.a:143-145
;---------------------------------------------------------------------------------------------------
GetString:
        MOVE.L    #'STR ',D0
        BRA.S     GetCommon

;---------------------------------------------------------------------------------------------------
; GetIcon                                                                                   $0152C2
;
; Gets an icon ('ICON') by its ID. The work is in GetCommon.
;
; FUNCTION GetIcon(iconID: INTEGER): Handle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/GetMgr/GetMgr.a:153-155
;---------------------------------------------------------------------------------------------------
GetIcon:
        MOVE.L    #'ICON',D0
        BRA.S     GetCommon

;---------------------------------------------------------------------------------------------------
; GetPicture                                                                                $0152CA
;
; Gets a picture ('PICT') by its ID. The work is in GetCommon.
;
; FUNCTION GetPicture(picID: INTEGER): PicHandle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Apple: Toolbox/GetMgr/GetMgr.a:163-165
;---------------------------------------------------------------------------------------------------
GetPicture:
        MOVE.L    #'PICT',D0
        BRA.S     GetCommon

;---------------------------------------------------------------------------------------------------
; GETNEWCWINDOW                                                                             $0152D2
;
; Makes a window with a color port from a window template, type 'WIND'. The arguments and the result
; are those of GetNewWindow.
;
; FUNCTION GetNewCWindow(windowID: INTEGER; wStorage: Ptr; behind: WindowPtr): WindowPtr
;
; In:    as GetNewWindow
; Out:   as GetNewWindow
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:184-186
; Map:   GETNEWCWINDOW
;---------------------------------------------------------------------------------------------------
GETNEWCWINDOW:
        LINK.W    A6,#-gnwColor                 ; the frame has the 2 flags and one byte without a use
        MOVE.W    #-1,-gnwColor(A6)
        BRA.S     gnwShare

;---------------------------------------------------------------------------------------------------
; GetNewWindow                                                                              $0152DE
;
; Makes a window from a window template, type 'WIND'. It gives the fields of the template to
; _NewWindow. If there is a 'wctb' resource with the same ID, the window gets its colors. The window
; is invisible until it has its colors. Thus the user does not see it in the standard colors first.
; The template stays in memory, but the Memory Manager can purge it.
;
; FUNCTION GetNewWindow(windowID: INTEGER; wStorage: Ptr; behind: WindowPtr): WindowPtr
;
; In:    $C(SP).W  ID of the template
;        8(SP).L  address for the window record, or 0
;        4(SP).L  the window that is in front of the new one, -1: none, 0: all
; Out:   $E(SP).L  the window, or 0 if there is no template or its load has an error
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:188-350, without the 'pltt' part and the test of the position
; Map:   GETNEWWINDOW
;---------------------------------------------------------------------------------------------------
GetNewWindow:
        LINK.W    A6,#-gnwColor
        CLR.W     -gnwColor(A6)                 ; a black and white port
gnwShare:
        MOVE.L    A3,-(SP)
        CLR.L     gnwResult(A6)                 ; result: no window
        SUBQ.W    #4,SP
        MOVE.L    #'WIND',-(SP)
        MOVE.W    gnwID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.W     GetNewWindow.NoGetNew1        ; no template, or an error of the load
        ; The template: rectangle, window type (8), visible flag ($A), close box flag ($C),
        ; reference value ($E), title ($12).
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    gnwStorage(A6),-(SP)
        MOVE.L    A0,-(SP)                      ; the rectangle
        PEA       witTitle(A0)
        MOVE.B    $A(A0),-gnwVisible(A6)
        CLR.W     -(SP)                         ; invisible for now
        MOVE.W    witProcID(A0),-(SP)           ; the window type
        MOVE.L    gnwBehind(A6),-(SP)
        MOVE.W    witGoAway(A0),-(SP)           ; the close box flag
        MOVE.L    witRefCon(A0),-(SP)           ; the reference value
        MOVEA.L   A3,A0
        _HLock                                  ; the arguments point into the template
        TST.W     -gnwColor(A6)
        BEQ.S     GetNewWindow.BWWin            ; black and white
        _NewCWindow
        BRA.S     GetNewWindow.GetWDone
GetNewWindow.BWWin:
        _NewWindow                              ; a window without colors
GetNewWindow.GetWDone:
        MOVE.L    (SP)+,gnwResult(A6)
        MOVEA.L   A3,A0
        _HUnlock
        _HPurge                                 ; the Memory Manager can purge the template, also if the program made it not purgeable
        ; Set the colors, if there is a color table with the same ID.
        SUBQ.W    #4,SP
        MOVE.L    #'wctb',-(SP)
        MOVE.W    gnwID(A6),-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     GetNewWindow.ShowIt           ; none
        MOVE.L    gnwResult(A6),-(SP)
        MOVE.L    D0,-(SP)
        _SetWinColor
        ; Show the window, if the template asks for it. A window in front of all others gets
        ; ShowWindow, because this also makes it the active window.
GetNewWindow.ShowIt:
        TST.B     -gnwVisible(A6)
        BEQ.S     GetNewWindow.NoGetNew1
        MOVE.L    gnwResult(A6),-(SP)
        CMPI.L    #-1,gnwBehind(A6)
        BEQ.S     GetNewWindow.inFront
        MOVE.B    #1,-(SP)                      ; TRUE = show it
        _ShowHide
        BRA.S     GetNewWindow.NoGetNew1
GetNewWindow.inFront:
        _ShowWindow
GetNewWindow.NoGetNew1:
        MOVEA.L   (SP)+,A3                      ; the exit for all cases
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetNewControl                                                                             $015386
;
; Makes a control from a control template, type 'CNTL'. It gives the fields of the template to
; _NewControl. If there is a 'cctb' resource with the same ID, the control gets its colors. The
; control is invisible until it has its colors. The template stays in memory, but the Memory Manager
; can purge it. The frame has 1 byte. Thus SP is an odd address from here to the exit, also during
; _NewControl. The 68020 permits this, but each long on the stack then needs 2 bus cycles. The
; source of 1994 has a frame of 2 bytes.
;
; FUNCTION GetNewControl(controlID: INTEGER; owner: WindowPtr): ControlHandle
;
; In:    8(SP).W  ID of the template
;        4(SP).L  the window for the control
; Out:   $A(SP).L  the control, or 0 if there is no template or its load has an error
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:359-432
; Map:   GETNEWCONTROL
;---------------------------------------------------------------------------------------------------
GetNewControl:
        LINK.W    A6,#-gncVisible               ; an odd number: SP becomes odd
        MOVE.L    A3,-(SP)
        CLR.L     gncResult(A6)                 ; result: no control
        SUBQ.W    #4,SP
        MOVE.L    #'CNTL',-(SP)
        MOVE.W    gncID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GetNewControl.NoNew2          ; no template, or an error of the load
        ; The template: rectangle, value (8), visible flag ($A), maximum ($C), minimum ($E), control
        ; type ($10), reference value ($12), title ($16).
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    gncOwner(A6),-(SP)            ; the window
        MOVE.L    A0,-(SP)                      ; the rectangle
        PEA       citTitle(A0)
        LEA       citValue(A0),A1
        MOVE.B    2(A1),-gncVisible(A6)
        CLR.B     -(SP)                         ; invisible for now
        MOVE.W    (A1),-(SP)                    ; the value
        ADDQ.W    #4,A1                         ; to the maximum
        MOVE.L    (A1)+,-(SP)                   ; 2 arguments: the minimum and the maximum
        MOVE.W    (A1)+,-(SP)                   ; the control type
        MOVE.L    (A1)+,-(SP)                   ; the reference value
        MOVEA.L   A3,A0
        _HLock                                  ; the arguments point into the template
        _NewControl
        MOVE.L    (SP)+,gncResult(A6)
        MOVEA.L   A3,A0
        _HUnlock
        _HPurge                                 ; the Memory Manager can purge the template, also if the program made it not purgeable
        ; Set the colors, if there is a color table with the same ID.
        SUBQ.W    #4,SP
        MOVE.L    #'cctb',-(SP)
        MOVE.W    gncID(A6),-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     GetNewControl.CtlViz          ; none
        MOVE.L    gncResult(A6),-(SP)
        MOVE.L    D0,-(SP)
        _SetCtlColor
GetNewControl.CtlViz:
        TST.B     -gncVisible(A6)               ; must the control show?
        BEQ.S     GetNewControl.NoNew2          ; the template has an invisible control
        MOVE.L    gncResult(A6),-(SP)
        _ShowControl
GetNewControl.NoNew2:
        MOVEA.L   (SP)+,A3                      ; the exit for all cases
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetMenu                                                                                   $015408
;
; Gets a menu from a resource and makes it ready. In the resource, the field for the menu definition
; procedure holds a resource ID. In memory, it must hold the handle of the procedure. The routine
; loads the procedure, puts in the handle, and calculates the size of the menu. If there is an
; 'mctb' resource with the same ID, its colors go into the color table of all menus.
;
; If the menu is already in memory, the field can hold the handle before this call. Then the routine
; must not change it. To find this, it gets the menu without a load. _GetResInfo then tells if the
; field is the handle of an MDEF resource.
;
; There is a fault here: the ROM resources are not in this test, because RomMapInsert is 0. For the
; MDEF from the ROM, _GetResInfo finds no type. The routine then uses the high word of the handle as
; the ID. The handles of the ROM resources are below $10000, thus this is 0. The result is
; correct, because 0 is the ID of the usual procedure. The 1994 source sets RomMapInsert first
; (GetMgr.a:475).
;
; FUNCTION GetMenu(resourceID: INTEGER): MenuHandle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the menu, or 0
; Uses:  D0, D1, A0, A1, and what the menu definition procedure and ResErrProc change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:454-541
;---------------------------------------------------------------------------------------------------
GetMenu:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVE.W    ResLoad,-(SP)                 ; for the exit
        MOVEQ     #0,D0                         ; do not load it
        BSR.W     DoTheGet
        BEQ.S     GetMenu.GetMDone              ; no such menu
        MOVE.L    (A3),D0
        BEQ.S     GetMenu.LoadMenu              ; not in memory
        CLR.L     -(SP)                         ; space for the type
        MOVEA.L   (A3),A0
        MOVE.L    menuDefHandle(A0),-(SP)       ; a handle, or an ID in the high word
        CLR.L     -(SP)                         ; the ID is not necessary
        PEA       8(SP)                         ; the type goes into the space above
        CLR.L     -(SP)                         ; the name is not necessary
        _GetResInfo
        MOVE.L    (SP)+,D0
        CMPI.L    #'MDEF',D0
        BEQ.S     GetMenu.GetMDone              ; the menu is complete
        BRA.S     GetMenu.LoadMDEF
GetMenu.LoadMenu:
        MOVEQ     #1,D0                         ; load it
        BSR.S     DoTheGet
        BEQ.S     GetMenu.GetMDone
        ; Put the handle of the definition procedure into the menu.
GetMenu.LoadMDEF:
        SUBQ.W    #4,SP
        MOVE.L    #'MDEF',-(SP)
        MOVEA.L   (A3),A0
        MOVE.W    menuDefHandle(A0),-(SP)       ; the ID
        MOVE.W    #-1,RomMapInsert              ; look in the ROM resources also, and load the resource
        _GetResource
        MOVEA.L   (A3),A0                       ; read the address again: the menu can be at a new position
        MOVE.L    (SP)+,menuDefHandle(A0)       ; no test for 0. Without an MDEF, the next trap goes to an incorrect address (NullMDEFProc)
        MOVE.L    A3,-(SP)
        _CalcMenuSize
        ; Add the colors of the menu, if there is an 'mctb' with the same ID. This occurs each time
        ; the code gets the definition procedure.
        MOVE.B    #1,-(SP)                      ; TRUE = load resources
        _SetResLoad
        SUBQ.W    #4,SP
        MOVE.L    #'mctb',-(SP)
        MOVE.W    gmuID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3                      ; A3 is not the menu now: gmuResult already has the result
        MOVE.L    A3,D0
        BEQ.S     GetMenu.GetMDone              ; none
        MOVEA.L   A3,A0
        _HGetState                              ; for the exit from this part
        MOVE.B    D0,-(SP)
        _HLock                                  ; SetMCEntries gets an address in the block
        MOVEA.L   (A3),A0
        MOVE.W    (A0),-(SP)                    ; the number of entries
        ADDQ.W    #2,A0
        MOVE.L    A0,-(SP)                      ; the entries
        _SetMCEntries
        MOVEA.L   A3,A0
        MOVE.B    (SP)+,D0
        _HSetState
GetMenu.GetMDone:
        _SetResLoad                             ; ResLoad from the start
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DoTheGet                                                                                  $0154A0
;
; Gets a menu resource for GetMenu, with or without a load from the disk.
;
; In:    D0.B  0: only the handle, 1: load the menu
;        A6    the stack frame of GetMenu
; Out:   A3.L  the handle, also the result of GetMenu
;        Z     set: no such menu, or an error of the load
; Uses:  D0, A0, A3, and what ResErrProc changes
; Apple: Toolbox/GetMgr/GetMgr.a:548-558
;---------------------------------------------------------------------------------------------------
DoTheGet:
        MOVE.B    D0,-(SP)
        _SetResLoad
        SUBQ.W    #4,SP
        MOVE.L    #'MENU',-(SP)
        MOVE.W    gmuID(A6),-(SP)               ; resourceID of GetMenu
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,gmuResult(A6)              ; the result of GetMenu
        RTS

;---------------------------------------------------------------------------------------------------
; GetNewMBar                                                                                $0154BA
;
; Makes a menu list from an 'MBAR', a list of menu IDs. The menu routines only work on the current
; menu list. Thus the routine keeps the current list, makes the new one in its position, and then
; puts the first one back. It does not put the color table of the menus back: MenuCInfo then has the
; entries of 'mctb' 0. GetMenu adds those of a new menu only if it also gets the MDEF.
;
; FUNCTION GetNewMBar(menuBarID: INTEGER): Handle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  a handle to the new menu list, or 0
; Uses:  D0-D2, A0, A1, and what the menu definition procedure, the menu bar definition routine and
;        ResErrProc change, but not D3 and A3
; Apple: Toolbox/GetMgr/GetMgr.a:565-627
;---------------------------------------------------------------------------------------------------
GetNewMBar:
        LINK.W    A6,#0
        MOVEM.L   D3/A3,-(SP)
        CLR.L     gmbResult(A6)                 ; result: no menu list
        SUBQ.W    #4,SP
        _GetMenuBar                             ; a copy of the current list. It stays on the stack
        _ClearMenuBar
        SUBQ.W    #4,SP
        MOVE.L    #'MBAR',-(SP)
        MOVE.W    gmbID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GetNewMBar.DoneGetMBar        ; no such ID, or an error of the load
        MOVEQ     #0,D3                         ; D3 = index of the menu
        ; The loop puts in at least 1 menu. It does not look for a count of 0.
        ; There is a fault: the code does not test the result of _GetRMenu. If a menu of the list
        ; has no resource, _InsertMenu gets the handle 0 and reads from address 0.
GetNewMBar.GetMBLoop:
        SUBQ.W    #4,SP
        MOVEA.L   (A3),A0                       ; read the address again: _GetRMenu can move memory
        MOVE.W    D3,D0
        ADD.W     D0,D0
        MOVE.W    2(A0,D0.W),-(SP)              ; the first word is the number of menus
        _GetRMenu
        CLR.W     -(SP)                         ; 0: put it at the end. The menu is already on the stack
        _InsertMenu
        MOVEA.L   (A3),A0
        ADDQ.W    #1,D3
        CMP.W     (A0),D3
        BLT.S     GetNewMBar.GetMBLoop
        SUBQ.W    #4,SP
        _GetMenuBar
        MOVE.L    (SP)+,gmbResult(A6)           ; the result: a copy of the new list
GetNewMBar.DoneGetMBar:
        MOVE.L    (SP),-(SP)                    ; put the first list back
        _SetMenuBar
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)
GETMGREND:
