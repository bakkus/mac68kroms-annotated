; GMGR.s
; Calls that get objects from resources (Toolbox/GetMgr/GetMgr.a)
; $010520-$0106E4
;
; The start of DESKMGR.s also tells about this file.
;
; FAULTS. GetMenu and GetNewMBar have faults.

;---------------------------------------------------------------------------------------------------
; GetPattern                                                                                $010520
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
; GetCursor                                                                                 $01053A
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
; GetString                                                                                 $010542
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
; GetIcon                                                                                   $01054A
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
; GetPicture                                                                                $010552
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
; GetNewWindow                                                                              $01055A
;
; Makes a window from a window template, type 'WIND'. It gives the fields of the template to
; _NewWindow, then removes the template from memory.
;
; FUNCTION GetNewWindow(windowID: INTEGER; wStorage: Ptr; behind: WindowPtr): WindowPtr
;
; In:    12(SP).W  ID of the template
;        8(SP).L  address for the window record, or 0
;        4(SP).L  the window that is in front of the new one, -1: none, 0: all
; Out:   14(SP).L  the window, or 0 if there is no template or its load has an error
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:188-350 (the 1994 code also has color windows, and keeps
;        the template)
;---------------------------------------------------------------------------------------------------
GetNewWindow:
        LINK.W    A6,#-2
        CLR.W     -gnwUnused(A6)                ; this word has no use: nothing reads it
        MOVE.L    A3,-(SP)
        CLR.L     gnwResult(A6)                 ; result: no window
        SUBQ.W    #4,SP
        MOVE.L    #'WIND',-(SP)
        MOVE.W    gnwID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GetNewWindow.NoGetNew1        ; no template, or an error of the load
        ; The template: rectangle, window type (8), visible flag ($A), close box flag ($C),
        ; reference value ($E), title ($12).
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    gnwStorage(A6),-(SP)
        MOVE.L    A0,-(SP)                      ; the rectangle
        PEA       witTitle(A0)
        MOVE.L    witProcID(A0),-(SP)           ; 2 arguments in 1 long: the visible flag and the window type
        MOVE.L    gnwBehind(A6),-(SP)
        MOVE.W    witGoAway(A0),-(SP)           ; the close box flag
        MOVE.L    witRefCon(A0),-(SP)           ; the reference value
        MOVEA.L   A3,A0
        _HLock                                  ; the arguments point into the template
        _NewWindow
        MOVE.L    (SP)+,gnwResult(A6)
        ; This removes the template also if the program has a handle to it. That handle is then
        ; incorrect. The book says that the routine does this (Inside Macintosh I, GetNewWindow).
        ; The 1994 source keeps the template and lets the Memory Manager purge it (GetMgr.a:317-320).
        MOVE.L    A3,-(SP)
        _ReleaseResource
GetNewWindow.NoGetNew1:
        MOVEA.L   (SP)+,A3                      ; the exit for all cases
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetNewControl                                                                             $0105B4
;
; Makes a control from a control template, type 'CNTL'. It gives the fields of the template to
; _NewControl, then removes the template from memory.
;
; FUNCTION GetNewControl(controlID: INTEGER; owner: WindowPtr): ControlHandle
;
; In:    8(SP).W  ID of the template
;        4(SP).L  the window for the control
; Out:   10(SP).L  the control, or 0 if there is no template or its load has an error
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:359-407
;---------------------------------------------------------------------------------------------------
GetNewControl:
        LINK.W    A6,#0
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
        MOVE.L    (A1)+,-(SP)                   ; 2 arguments: the visible flag and the value
        MOVE.L    (A1)+,-(SP)                   ; 2 arguments: the minimum and the maximum
        MOVE.W    (A1)+,-(SP)                   ; the control type
        MOVE.L    (A1)+,-(SP)                   ; the reference value
        MOVEA.L   A3,A0
        _HLock                                  ; the arguments point into the template
        _NewControl
        MOVE.L    (SP)+,gncResult(A6)
        ; This removes the template also if the program has a handle to it. That handle is then
        ; incorrect. The book says that the routine does this (Inside Macintosh I, GetNewControl).
        ; The 1994 source keeps the template and lets the Memory Manager purge it (GetMgr.a:403-407).
        MOVE.L    A3,-(SP)
        _ReleaseResource
GetNewControl.NoNew2:
        MOVEA.L   (SP)+,A3                      ; the exit for all cases
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetMenu                                                                                   $010604
;
; Gets a menu from a resource and makes it ready. In the resource, the field for the menu definition
; procedure holds a resource ID. In memory, it must hold the handle of the procedure. The routine
; loads the procedure, puts in the handle, and calculates the size of the menu.
;
; If the menu is already in memory, the field can hold the handle before this call. Then the routine
; must not change it. To find this, it gets the menu without a load. _GetResInfo then tells if the
; field is the handle of an MDEF resource.
;
; There is a fault here: the ROM resources are not in this test, because RomMapInsert is 0. For the
; MDEF from the ROM, _GetResInfo finds no type. The routine then uses the high word of the handle as
; the ID. For a handle below $10000 this is 0, the ID of the usual procedure, and the result is
; correct. ROZInit puts the handles of the ROM resources near the start of the system heap. The fault
; thus has no effect on an SE. The 1994 source sets RomMapInsert first (GetMgr.a:475).
;
; FUNCTION GetMenu(resourceID: INTEGER): MenuHandle
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the menu, or 0
; Uses:  D0, A0, and what the menu definition procedure and ResErrProc change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:454-541
;---------------------------------------------------------------------------------------------------
GetMenu:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVE.W    ResLoad,-(SP)                 ; for the exit
        MOVEQ     #0,D0                         ; do not load it
        BSR.S     DoTheGet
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
        MOVE.L    (SP)+,menuDefHandle(A0)       ; no test for 0. Without an MDEF, the next trap stops with an address error (NullMDEFProc)
        MOVE.L    A3,-(SP)
        _CalcMenuSize
GetMenu.GetMDone:
        _SetResLoad                             ; ResLoad from the start
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DoTheGet                                                                                  $010668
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
; GetNewMBar                                                                                $010682
;
; Makes a menu list from an 'MBAR', a list of menu IDs. The menu routines only work on the current
; menu list. Thus the routine keeps the current list, makes the new one in its position, and then
; puts the first one back.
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
        ; The loop puts in at least 1 menu. It does not look for a count of 0. There is a fault: the
        ; code does not test the result of _GetRMenu. If a menu of the list has no resource,
        ; _InsertMenu gets the handle 0 and reads from address 0.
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
        MOVE.L    A3,-(SP)
        _ReleaseResource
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
