; GetMgr.s
; GetPattern, GetCursor, GetString, GetIcon, GetPicture
; $00F20E-$00F390
;
; GetPattern and the four routines after it load one resource and
; return its handle. GetNewWindow and GetNewControl give the fields
; of a template to _NewWindow or _NewControl, then release the
; template. GetRMenu loads a menu and replaces the definition
; procedure's resource ID with its handle. GetNewMBar builds a menu
; list from the IDs in an 'MBAR' resource, then puts the previous
; menu bar back.
;
; Doc:   Inside Macintosh Vol I, The Toolbox Utilities,
;        The Window Manager, The Control Manager, The Menu Manager
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
; GetPattern                                                                                $00F20E
;
; FUNCTION GetPattern (patID: INTEGER): PatHandle. Loads a 'PAT '
; resource. GetCursor, GetString, GetIcon and GetPicture put their
; type in D0 and join at GETPATTERN_EXIT. The ID is the word under
; the return address, and the handle replaces the long above it.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0. The ID is removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, GetPattern
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetPattern:
        MOVE.L    #$50415420,D0             ; 'PAT '
GETPATTERN_EXIT:
        SUBQ.W    #4,SP                     ; space for the handle
        MOVE.L    D0,-(SP)                  ; the resource type
        MOVE.W    $C(SP),-(SP)              ; the ID
        _GetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                     ; drop the ID
        MOVE.L    D0,(SP)                   ; the handle
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetCursor                                                                                 $00F228
;
; FUNCTION GetCursor (cursorID: INTEGER): CursHandle. Loads a
; 'CURS' resource. The rest is GETPATTERN_EXIT.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0. The ID is removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, GetCursor
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetCursor:
        MOVE.L    #$43555253,D0             ; 'CURS'
        BRA.S     GETPATTERN_EXIT
;---------------------------------------------------------------------------------------------------
; GetString                                                                                 $00F230
;
; FUNCTION GetString (stringID: INTEGER): StringHandle. Loads an
; 'STR ' resource. The rest is GETPATTERN_EXIT.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0. The ID is removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, The Toolbox Utilities, GetString
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetString:
        MOVE.L    #$53545220,D0             ; 'STR '
        BRA.S     GETPATTERN_EXIT
;---------------------------------------------------------------------------------------------------
; GetIcon                                                                                   $00F238
;
; FUNCTION GetIcon (iconID: INTEGER): Handle. Loads an 'ICON'
; resource. The rest is GETPATTERN_EXIT.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0. The ID is removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, The Toolbox Utilities, GetIcon
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetIcon:
        MOVE.L    #$49434F4E,D0             ; 'ICON'
        BRA.S     GETPATTERN_EXIT
;---------------------------------------------------------------------------------------------------
; GetPicture                                                                                $00F240
;
; FUNCTION GetPicture (picID: INTEGER): PicHandle. Loads a 'PICT'
; resource. The rest is GETPATTERN_EXIT.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle, or 0. The ID is removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, GetPicture
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetPicture:
        MOVE.L    #$50494354,D0             ; 'PICT'
        BRA.S     GETPATTERN_EXIT
;---------------------------------------------------------------------------------------------------
; GetNewWindow                                                                              $00F248
;
; FUNCTION GetNewWindow (windowID: INTEGER; wStorage: Ptr;
; behind: WindowPtr): WindowPtr. Loads a 'WIND' template and
; passes its fields to _NewWindow. The template starts with the
; bounds. Then come the window type, the visible flag, the close
; box, the reference value and the title. Bit 7 of the master
; pointer locks the template while those pointers are on the
; stack. _ReleaseResource then drops it, so a handle the caller
; already held is no longer valid.
;
; In:    gnwID(A6).W  the template. gnwStorage(A6).L  the record,
;        or 0. gnwBehind(A6).L  the window in front, 0 or -1
; Out:   gnwResult(A6).L  the window, or 0. The arguments are
;        removed
; Uses:  D0, A0, A1. A3 is saved
; Doc:   Inside Macintosh Vol I, The Window Manager, GetNewWindow
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetNewWindow:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        CLR.L     gnwResult(A6)             ; no window yet
        SUBQ.W    #4,SP
        MOVE.L    #$57494E44,-(SP)          ; 'WIND'
        MOVE.W    gnwID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GETPATTERN_EXIT_FOUND     ; no template
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    gnwStorage(A6),-(SP)
        MOVE.L    A0,-(SP)                  ; the bounds
        PEA       witTitle(A0)
        MOVE.L    witProcID(A0),-(SP)       ; the type and the visible flag
        MOVE.L    gnwBehind(A6),-(SP)
        MOVE.W    witGoAway(A0),-(SP)       ; the close box
        MOVE.L    witRefCon(A0),-(SP)
        BSET.B    #7,(A3)                   ; lock the template
        _NewWindow
        MOVE.L    (SP)+,gnwResult(A6)
        MOVE.L    A3,-(SP)
        _ReleaseResource
GETPATTERN_EXIT_FOUND:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                 ; the ID, the storage and behind
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetNewControl                                                                             $00F29E
;
; FUNCTION GetNewControl (controlID: INTEGER; theWindow: WindowPtr):
; ControlHandle. Loads a 'CNTL' template and passes its fields to
; _NewControl. From citValue the words are the value, the visible
; flag, the maximum, the minimum, the type and the reference value.
; Each long on the stack swaps a pair, which is the order
; _NewControl takes. The template is locked and then released.
;
; In:    gncID(A6).W  the template. gncOwner(A6).L  the window
; Out:   gncResult(A6).L  the control, or 0. The arguments are
;        removed
; Uses:  D0, A0, A1. A3 is saved
; Doc:   Inside Macintosh Vol I, The Control Manager, GetNewControl
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetNewControl:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        CLR.L     gncResult(A6)
        SUBQ.W    #4,SP
        MOVE.L    #$434E544C,-(SP)          ; 'CNTL'
        MOVE.W    gncID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GETNEWCONTROL_FOUND       ; no template
        MOVEA.L   (A3),A0
        SUBQ.W    #4,SP
        MOVE.L    gncOwner(A6),-(SP)        ; the window
        MOVE.L    A0,-(SP)                  ; the bounds
        PEA       citTitle(A0)
        LEA       citValue(A0),A1
        MOVE.L    (A1)+,-(SP)               ; the visible flag and the value
        MOVE.L    (A1)+,-(SP)               ; the minimum and the maximum
        MOVE.W    (A1)+,-(SP)               ; the control type
        MOVE.L    (A1)+,-(SP)               ; the reference value
        BSET.B    #7,(A3)                   ; lock the template
        _NewControl
        MOVE.L    (SP)+,gncResult(A6)
        MOVE.L    A3,-(SP)
        _ReleaseResource
GETNEWCONTROL_FOUND:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                     ; the ID and the window
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetRMenu                                                                                  $00F2EE
;
; FUNCTION GetMenu (resourceID: INTEGER): MenuHandle. The trap is
; _GetRMenu. Loads a 'MENU' resource. The word at menuDefHandle is
; the resource ID of the menu definition procedure. That word is
; replaced with the handle of the 'MDEF' resource, and
; _CalcMenuSize fills the width and height. A missing procedure is
; stored as 0, and _CalcMenuSize is still called.
;
; In:    gmuID(A6).W  the resource ID
; Out:   gmuResult(A6).L  the menu, or 0. The ID is removed
; Uses:  D0, A0. A3 is saved
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetMenu
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetRMenu:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        SUBQ.W    #4,SP
        MOVE.L    #$4D454E55,-(SP)          ; 'MENU'
        MOVE.W    gmuID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,gmuResult(A6)
        BEQ.S     GETRMENU_EXIT             ; no such menu
        SUBQ.W    #4,SP
        MOVE.L    #$4D444546,-(SP)          ; 'MDEF'
        MOVEA.L   (A3),A0
        MOVE.W    menuDefHandle(A0),-(SP)   ; the procedure's ID
        _GetResource
        MOVEA.L   (A3),A0                   ; the menu may have moved
        MOVE.L    (SP)+,menuDefHandle(A0)
        MOVE.L    A3,-(SP)
        _CalcMenuSize
GETRMENU_EXIT:
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                     ; drop the ID
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetNewMBar                                                                                $00F32E
;
; FUNCTION GetNewMBar (menuBarID: INTEGER): Handle. Builds a menu
; list from an 'MBAR' resource, whose first word is a count and
; whose following words are menu IDs. The menus are inserted at
; the end, so the resource order is kept. A copy of that list is
; the result. The list that was current at entry is put back,
; and that copy is disposed.
;
; The loop body runs before the count is tested, so a count of 0
; still inserts one menu. The handle from GetRMenu is not tested.
; A missing menu is passed to _InsertMenu as 0.
;
; In:    gmbID(A6).W  the resource ID
; Out:   gmbResult(A6).L  the new menu list, or 0. The ID is removed
; Uses:  D0-D2, A0, A1. D3 and A3 are saved
; Doc:   Inside Macintosh Vol I, The Menu Manager, GetNewMBar
; Apple: Toolbox/GetMgr/GetMgr.a
;---------------------------------------------------------------------------------------------------
GetNewMBar:
        LINK.W    A6,#0
        MOVEM.L   D3/A3,-(SP)
        CLR.L     gmbResult(A6)
        SUBQ.W    #4,SP
        _GetMenuBar                         ; the current list stays here
        _ClearMenuBar
        SUBQ.W    #4,SP
        MOVE.L    #$4D424152,-(SP)          ; 'MBAR'
        MOVE.W    gmbID(A6),-(SP)
        _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     GETNEWMBAR_FOUND          ; no such list
        MOVEQ     #0,D3                     ; the menu index
GETNEWCONTROL_FOUND_CONT_3:
        SUBQ.W    #4,SP                     ; the menu handle
        MOVEA.L   (A3),A0                   ; GetRMenu can move the list
        MOVE.W    D3,D0
        ADD.W     D0,D0
        MOVE.W    2(A0,D0.W),-(SP)          ; the menu ID
        BSR.S     GetRMenu
        CLR.W     -(SP)                     ; insert it at the end
        _InsertMenu
        MOVEA.L   (A3),A0
        ADDQ.W    #1,D3
        CMP.W     (A0),D3                   ; the count
        BLT.S     GETNEWCONTROL_FOUND_CONT_3
        SUBQ.W    #4,SP
        _GetMenuBar                         ; a copy of the list just built
        MOVE.L    (SP)+,gmbResult(A6)
        MOVE.L    A3,-(SP)
        _ReleaseResource
GETNEWMBAR_FOUND:
        MOVE.L    (SP),-(SP)                ; the list from the entry
        _SetMenuBar
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
