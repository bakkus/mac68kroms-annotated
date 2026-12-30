; WMGR.s
; Window Manager, with color windows (Toolbox/WindowMgr/WindowMgr.a)
; $00F3B0-$0109BE
;
; The Window Manager keeps the list of the windows and draws their frames. It also finds the parts
; of the screens that a program must draw. Programs and the other managers call it through traps.
; Some routines get a direct call from a different file: the Menu Manager calls SetWPort and
; RestorePort, and the Control Manager calls GetNewRgn. NewString, SetString and DeltaPoint are
; also in this file, but they need no window. New in this ROM, as compared with the SE: windows with
; color ports, a color table for each window, more than one screen, and a desktop in color.
;
; THE LIST. WindowList points to the front window, and nextWindow points to the window behind it.
; Hidden windows are also in the list. FrontWindow gives the first visible window. It ignores the
; window in GhostWindow.
;
; THE RECORD. A window record starts with its port. Thus a pointer to a window is also a pointer
; to a port. The start of InitCursor.s tells about ports, and that of StdPoly.s about
; regions.
;
;     $00  the port, 108 bytes: a GrafPort or a CGrafPort
;     $6C  windowKind: 8 = from NewWindow, 2 = dialog, negative = desk accessory
;     $6E  wVisible, wHilited, wGoAway, wZoom: 1 byte each
;     $72  structRgn: the frame and the content, global
;     $76  contRgn: the content, global
;     $7A  updateRgn: the part of the content that the program must draw, global
;     $7E  windowDef: the handle of the WDEF
;     $82  wDataHandle: data of the WDEF, for example the 2 rectangles for the zoom box
;     $86  wTitleHandle, and wTitleWidth at $8A
;     $8C  wControlList: the controls, for the Control Manager
;     $90  nextWindow
;     $94  windowPic: a picture of the content, or 0
;     $98  wRefCon: a value for the program. The size of the record is $9C
;
; COLOR WINDOWS. NewWindow makes a window with a GrafPort, and NewCWindow makes one with a
; CGrafPort. The other fields are the same, and the two types are in the same list. The 2 ports have
; the same size, with visRgn, clipRgn and portRect at the same places. But a CGrafPort has the
; handle of a PixMap where a GrafPort has its BitMap. If bit 15 of the word at offset 6 is 1, it is
; a CGrafPort. The field bounds, which changes local coordinates to global ones, is then in the
; PixMap. WMGR finds it for the two types.
;
; THE AUXILIARY RECORD. The colors of a window are not in the window record. They are in a second
; record, which is in a list:
;
;     $00  the next record
;     $04  awOwner, the window
;     $08  awCTable, the handle of the color table
;     $0C  dialogCItem, the colors of the items, for the Dialog Manager
;     $10  awFlags, the variation code, only for 32-bit addresses
;
; The list starts at AuxWinHead. Its last record has no owner. It has the default colors, from the
; resource 'wctb' 0. A window without a record uses these. GetAuxWin finds the record for a window,
; and gives the last one if there is no other. SetWinColor changes the colors. It makes a record if
; the window has none, and removes the record if the program gives the handle of the default table.
; A color table has entries for 5 parts: 0 = content, 1 = frame, 2 = text, 3 = highlight, 4 = title
; bar. Windows of the two types can have a table. The controls have such a list too, which starts at
; AuxCtlHead. SetCtlColor and GetAuxCtl use it.
;
; THE WDEF. This module does not know the shape of a window. A 'WDEF' resource draws the frame,
; calculates structRgn and contRgn, and finds the part of the window at a point. CallWindow sends
; each message to it. WDEF 0 and WDEF 1 are in _WDEF_0_.s and _WDEF_1_.s. The low 4 bits of
; the procID are the variation code. With 24-bit addresses, this code is in the high byte of
; windowDef. With 32-bit addresses, that byte is a part of the address. NewWindow then makes an
; auxiliary record for each window and puts the code there. GetWVariant finds it in the two modes.
;
; THE WINDOW MANAGER PORTS. The frames and the desktop go into a port for all screens, in global
; coordinates. There are 2 of these. WMgrPort is a GrafPort, and this module uses it for its work.
; WMgrCPort is a CGrafPort, for a color pattern and for the colors of a window. The two have the
; same visRgn and clipRgn. WDEF 0 and WDEF 1 copy the state of the pen and of the text to WMgrCPort
; and draw there.
;
; SetWPort makes WMgrPort the current port and keeps the port of the caller in D4, for RestorePort.
; The routines use its clipRgn as a work region. ClipAbove removes from it all that is not in
; GrayRgn. It also removes the visible windows in front of a given window.
;
; SCREENS AND DESKTOP. DeviceList has a graphics device for each screen (BLOCKHEAD.s).
; InitWindows adds the rectangles of the active devices, and this area is the visRgn of the 2 ports.
; GrayRgn, the desktop, is this area without the menu bar and without the black corners. Thus it is
; not a rectangle. If bit 7 of PCDeskPat is 1, the desktop has the color pattern in DeskCPat.
; If not, it has the pattern in DeskPattern. This byte comes from the parameter RAM, and SetDeskCPat
; changes the bit in low memory. If DeskHook is not 0, PaintDesk calls that routine to paint the
; desktop. InitWindows does not use DeskHook.
;
; HOW THE SCREEN CHANGES. After a change, 3 routines repair the area that changed:
;
;     PaintOne        The WDEF draws the frame of one window. If the byte PaintWhite is not 0, the
;                     routine erases the changed part of the content with the content color. If the
;                     byte SaveUpdate is not 0, it adds this part to updateRgn.
;     PaintBehind     It paints the desktop. Then it calls PaintOne for each visible window, from a
;                     given window to the last one.
;     CalcVisBehind   It calculates the visRgn of a window, and of the windows behind it that are
;                     near the area. A visRgn is the part of contRgn that is in GrayRgn and that no
;                     window in front hides.
;
; ShowHide, SizeWindow and ZoomWindow call SaveOld before structRgn and contRgn change, and DrawNew
; after that. DrawNew compares the regions to find the area, and calls the 3 routines.
;
; MoveWindow copies the visible pixels of the window. Thus the program draws only the parts that did
; not show. A copy from one screen to a different one is correct only if the two have the same
; colors. SmartMove compares the seeds of their color tables. If these are different, it removes
; that part from the copy, and the program draws it again.
;
; UPDATE EVENTS. An update event is not in a queue. If there is no other event of the types in the
; event mask, the Event Manager calls CheckUpdate. This routine looks for a visible window with an
; updateRgn that is not empty. If the window has a windowPic, CheckUpdate draws this picture and
; makes no event. BeginUpdate keeps visRgn in SaveVisRgn, limits visRgn to updateRgn, and then makes
; updateRgn empty. EndUpdate puts the full visRgn back. InvalRgn and ValidRgn change the updateRgn
; of the current port, which must be a window.
;
; ACTIVATE EVENTS. These are also not in a queue. The routines put a window into CurActivate or
; CurDeactive, and CheckActivate of the Event Manager makes the event. Each variable has space for
; only one window. If a window is not in front, SelectWindow does all the steps. BTF1 moves it to
; the front. MakeDeactive and DoActivate change the highlight and the 2 variables. BringToFront and
; HiliteWindow make no event.
;
; THE MOUSE. FindWindow finds the part of the screen at a point. It first asks the MBDF if the point
; is in the menu bar. Then it goes from the front window to the back. If a visible window has the
; point in its structRgn, FindWindow asks the WDEF for the part, and stops if there is one.
; DragTheRgn, GrowWindow and TrackBox follow the mouse until the button goes up. Their loops call
; the routine in DragHook each time.
;
; DragWindow uses DragGrayRgn, which continues in DragTheRgn. If the outline moved to a permitted
; position, DragWindow then calls MoveWindow. DragTheRgn compares the limit from the program with
; the main screen below the menu bar, less an edge. If the limit contains this area, DragTheRgn uses
; GrayRgn in its place. Thus the user can move the windows of a program that only knows one screen
; to all screens.
;
; FAULTS. PaintOne, CheckUpdate, AllocP1, InitWindows, NewWindow, ShowWindow, GetWTitle, CallWindow,
; SendBehind, DragWindow, DragTheRgn, GetPinMouse, SETDESKCPAT and SetWinColor have faults.
; SetCtlColor and SetGuts have faults too.

;---------------------------------------------------------------------------------------------------
; WMGR                                                                                      $00F3B0
;
; Gives the address of the bit map of a port. In a standard GrafPort the BitMap is a part of the
; record. In a color port the same position has a handle to a PixMap.
;
; In:    A0.L  the port or window
; Out:   A0.L  its BitMap or PixMap. The field `bounds` is at the same offset in each record.
; Uses:  A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:560-570
; Name:  Apple, map: the name of the module. The routine is PortToMap_WDEF1 in WindowMgr.a:560
;---------------------------------------------------------------------------------------------------
WMGR:
        ADDQ.W    #portBits,A0
        TST.W     rowBytes(A0)                  ; bit 15 = 1: a color port
        BPL.S     WMGR.GotBitMap                ; a standard port
        MOVEA.L   (A0),A0                       ; the handle to the PixMap
        MOVEA.L   (A0),A0                       ; its address
WMGR.GotBitMap:
        RTS

;---------------------------------------------------------------------------------------------------
; SetUpColor                                                                                $00F3BE
;
; Finds the color of a part of a window. The address of the color stays on the stack as an argument
; for the caller, who calls _RGBBackColor or _RGBForeColor with it. The color table is not locked,
; thus the caller must use the address immediately. If the table has no entry for the part, the
; routine uses the first entry.
;
; In:    A0.L  the window
;        D0.W  the part: 0 = wContentColor, the content
; Out:   (SP).L  the address of an RGBColor. The routine pushes it
; Uses:  D0, D2, A0, A1
; Name:  Apple, WindowMgr.a:580
; Apple: Toolbox/WindowMgr/WindowMgr.a:574-611
;---------------------------------------------------------------------------------------------------
SetUpColor:
        MOVEM.L   D1/D3,-(SP)
        MOVE.W    D0,D3                         ; D3 = the part
        SUBQ.W    #4,SP                         ; space for the record
        CLR.B     -(SP)                         ; space for the Boolean result
        MOVE.L    A0,-(SP)                      ; the window
        PEA       6(SP)                         ; where to put the record
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the Boolean: without its own record, the window gets the default one
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVEA.L   awCTable(A0),A0               ; the color table of the window
        MOVEA.L   (A0),A0
        MOVE.W    ctSize(A0),D1                 ; the number of the last entry
        MULU.W    #ctEntrySize,D1               ; D1 = its offset
SetUpColor.LegalIndex:
        CMP.W     ctTable(A0,D1.W),D3           ; is it for this part?
        BEQ.S     SetUpColor.FoundIt            ; yes
        SUBQ.W    #ctEntrySize,D1               ; look at the entry before it
        BGE.S     SetUpColor.LegalIndex
        MOVEQ     #0,D1                         ; no entry for the part: use the first one
SetUpColor.FoundIt:
        LEA       ctTable+rgb(A0,D1.W),A0       ; the color comes after the number of the part
        MOVE.L    A0,D0
        MOVEM.L   (SP)+,D1/D3
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    D0,-(SP)                      ; the address of the color takes its place
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; NewString                                                                                 $00F400
;
; FUNCTION NewString (theString: Str255): StringHandle. Makes a relocatable copy of a Pascal string.
;
; In:    4(SP).L  the address of the string
; Out:   8(SP).L  the handle, or NIL if there is no memory. The routine removes the argument.
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:619-628
;---------------------------------------------------------------------------------------------------
NewString:
        BSR.S     GetSPtr
        _PtrToHand                              ; A0 = the new handle
        MOVE.L    A0,8(SP)                      ; the function result
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; GetSPtr                                                                                   $00F40C
;
; Gives the address and the size of a Pascal string for NewString and SetString. The offset 8
; includes the return address of this routine.
;
; In:    8(SP).L  the address of the string
; Out:   A0.L  the same address
;        D0.L  the size in bytes, with the length byte
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:633-639
; Name:  Apple, WindowMgr.a:633
;---------------------------------------------------------------------------------------------------
GetSPtr:
        MOVEA.L   8(SP),A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.W    #1,D0                         ; add the length byte
        RTS

;---------------------------------------------------------------------------------------------------
; SetString                                                                                 $00F418
;
; PROCEDURE SetString (h: StringHandle, theString: Str255). Puts a copy of a Pascal string into a
; handle that is there.
;
; In:    8(SP).L  the handle
;        4(SP).L  the address of the string
; Out:   none. TwoParmExit_WMGR removes the arguments.
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:646-654
;---------------------------------------------------------------------------------------------------
SetString:
        MOVEA.L   8(SP),A1                      ; the handle
        BSR.S     GetSPtr
        _PtrToXHand                             ; change the size and copy
        BRA.S     TwoParmExit_WMGR

;---------------------------------------------------------------------------------------------------
; PrevWindow                                                                                $00F422
;
; Finds the window in front of a given window in the window list. With 0 in D0 it finds the last
; window.
;
; In:    D0.L  the window
;        WindowList.L  the front window. Each window points to the next one behind it.
; Out:   A0.L  the window in front of it, or 0 if it is the front window
; Uses:  A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:667-684
; Name:  Apple, WindowMgr.a:667
;---------------------------------------------------------------------------------------------------
PrevWindow:
        MOVE.L    D0,-(SP)
        MOVEA.L   WindowList,A1
        SUBA.L    A0,A0                         ; no previous window
PrevWindow.PrevLoop:
        CMPA.L    (SP),A1
        BEQ.S     PrevWindow.DonePWindow        ; found
        MOVEA.L   A1,A0
        MOVEA.L   nextWindow(A0),A1
        MOVE.L    A1,D0
        BNE.S     PrevWindow.PrevLoop           ; go on until the end of the list
PrevWindow.DonePWindow:
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; InsertWindow                                                                              $00F43C
;
; Puts a window into the window list, behind a given window. It changes only the list and does not
; paint.
;
; In:    8(SP).L  the window
;        4(SP).L  the window in front of it, or 0 to put it at the end
; Out:   none. The routine removes the arguments.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:695-734
; Name:  Apple, WindowMgr.a:695
;---------------------------------------------------------------------------------------------------
InsertWindow:
        MOVE.L    8(SP),D1
        MOVEA.L   D1,A1
        CLR.L     nextWindow(A1)
        TST.L     WindowList
        BNE.S     InsertWindow.list             ; there are other windows
        MOVE.L    D1,WindowList                 ; the only window
        BRA.S     TwoParmExit_WMGR
InsertWindow.list:
        MOVE.L    4(SP),D0
        BEQ.S     InsertWindow.InsertLast       ; 0: at the end
        MOVEA.L   D0,A0
        MOVE.L    nextWindow(A0),nextWindow(A1) ; between this window and the next one
        MOVE.L    A1,nextWindow(A0)
        BRA.S     TwoParmExit_WMGR
InsertWindow.InsertLast:
        MOVEQ     #0,D0                         ; find the last window
        BSR.S     PrevWindow
        MOVE.L    D1,nextWindow(A0)
TwoParmExit_WMGR:
        ; The shared end of many Window Manager routines that have 8 bytes of arguments
        ; (TwoParmExit in Apple's source).
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DeleteWindow                                                                              $00F474
;
; Removes a window from the window list. It does not paint.
;
; In:    4(SP).L  the window
; Out:   none. The routine removes the argument.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:743-763
;---------------------------------------------------------------------------------------------------
DeleteWindow:
        MOVE.L    4(SP),D0
        BSR.S     PrevWindow                    ; A0 = the window in front of it
        MOVE.L    A0,D1
        BNE.S     DeleteWindow.unlink           ; it has one
        ; It is the front window. With this address, WindowList is at the offset of the field
        ; nextWindow. Thus the MOVE below changes WindowList.
        LEA       WindowList-nextWindow,A0
DeleteWindow.unlink:
        MOVEA.L   D0,A1
        MOVE.L    nextWindow(A1),nextWindow(A0) ; go around the window
        BRA.S     OneParmExit_WMGR

;---------------------------------------------------------------------------------------------------
; CalcVis                                                                                   $00F48C
;
; PROCEDURE CalcVis (window: WindowPeek). Calculates the visRgn of a window: its contRgn without the
; windows in front of it, and only on the desktop. A hidden window gets an empty visRgn.
;
; In:    4(SP).L  the window, or 0
; Out:   the visRgn of the window, in local coordinates. The routine removes the argument.
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh, Volume I, The Window Manager
;---------------------------------------------------------------------------------------------------
CalcVis:
        MOVEM.L   D4/A2-A3,-(SP)
        MOVE.L    $10(SP),D0
        BEQ.S     CalcVis.exit                  ; no window
        MOVEA.L   D0,A2
        MOVE.L    visRgn(A2),D4                 ; D4 = the handle for SubStructLoop
        TST.B     wVisible(A2)
        BNE.S     CalcVis.visible               ; not hidden
        MOVE.L    D4,-(SP)
        _SetEmptyRgn
CalcVis.exit:
        MOVEM.L   (SP)+,D4/A2-A3
OneParmExit_WMGR:
        ; The shared end for 4 bytes of arguments (OneParmExit in Apple's source).
        MOVE.L    (SP)+,(SP)
WRts1:
        RTS
CalcVis.visible:
        MOVE.L    GrayRgn,-(SP)                 ; the desktop
        MOVE.L    contRgn(A2),-(SP)
        MOVE.L    D4,-(SP)
        _SectRgn
        BSR.S     SubStructLoop                 ; subtract the windows in front
        MOVE.L    D4,-(SP)
        MOVEA.L   A2,A0
        BSR.W     WMGR                          ; A0 = the BitMap or the PixMap of the window
        MOVE.L    bounds(A0),-(SP)              ; its top left makes global coordinates local
        _OfsetRgn                               ; OffsetRgn in Inside Macintosh
        BRA.S     CalcVis.exit

;---------------------------------------------------------------------------------------------------
; SubStructLoop                                                                             $00F4CC
;
; Subtracts the structRgn of each window in front of a given window. It ignores hidden windows. The
; structRgn is the full window with its frame.
;
; In:    D4.L  the region, in global coordinates
;        A2.L  the window, which must be in the list. With 0 the routine subtracts all windows.
; Out:   the region in D4
; Uses:  D0-D2, A0, A1, A3
; Apple: Toolbox/WindowMgr/WindowMgr.a:801-819
; Name:  Apple, WindowMgr.a:801
;---------------------------------------------------------------------------------------------------
SubStructLoop:
        MOVEA.L   WindowList,A3
SubStructLoop.CVLoop:
        CMPA.L    A2,A3
        BEQ.S     WRts1                         ; this window, or the end of the list: an RTS
        TST.B     wVisible(A3)
        BEQ.S     SubStructLoop.SkipDiffRgn     ; a hidden window covers no part
        MOVE.L    D4,-(SP)
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    D4,-(SP)
        _DiffRgn
SubStructLoop.SkipDiffRgn:
        MOVEA.L   nextWindow(A3),A3
        BRA.S     SubStructLoop.CVLoop

;---------------------------------------------------------------------------------------------------
; CalcVisBehind                                                                             $00F4EA
;
; PROCEDURE CalcVisBehind (startWindow: WindowPeek, clobberedRgn: RgnHandle). Calculates the visRgn
; of a window and of the windows behind it, after a change on the screen. To save time, the routine
; ignores each window behind it that is not near the changed area.
;
; In:    8(SP).L  startWindow, or 0
;        4(SP).L  the changed area, in global coordinates
; Out:   none. TwoParmExit_WMGR removes the arguments.
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh, Volume I, The Window Manager
;---------------------------------------------------------------------------------------------------
CalcVisBehind:
        MOVE.L    A2,-(SP)
        MOVE.L    $C(SP),D0                     ; startWindow
        BEQ.S     CalcVisBehind.exit            ; none
        MOVEA.L   D0,A2
CalcVisBehind.window:
        MOVE.L    A2,-(SP)
        BSR.S     CalcVis
CalcVisBehind.next:
        MOVEA.L   nextWindow(A2),A2
        MOVE.L    A2,D0
        BEQ.S     CalcVisBehind.exit            ; the end of the list
        TST.B     wVisible(A2)
        BEQ.S     CalcVisBehind.next            ; a hidden window
        ; Compare only the rectangles around contRgn and the changed area. That is faster than a
        ; compare of the full shapes.
        SUBQ.W    #2,SP
        MOVEA.L   contRgn(A2),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   $E(SP),A0                     ; the changed area: 8(SP) before the 6 bytes above
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        PEA       ToolScratch                   ; the result rectangle has no use
        _SectRect
        TST.B     (SP)+
        BEQ.S     CalcVisBehind.next            ; they do not touch
        BRA.S     CalcVisBehind.window
CalcVisBehind.exit:
        MOVEA.L   (SP)+,A2
        BRA.W     TwoParmExit_WMGR

;---------------------------------------------------------------------------------------------------
; ClipAbove                                                                                 $00F52E
;
; PROCEDURE ClipAbove (window: WindowPeek). Makes the clipRgn of the Window Manager port smaller. It
; removes all that is not in GrayRgn, and each visible window in front of this one. Thus QuickDraw
; cannot draw on those windows.
;
; In:    4(SP).L  the window, or 0 to remove all windows
;        the clipRgn of WMgrPort
; Out:   the same clipRgn. The routine removes the argument.
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:774-795
;---------------------------------------------------------------------------------------------------
ClipAbove:
        MOVEM.L   D4/A2-A3,-(SP)
        MOVEA.L   WMgrPort,A0
        MOVE.L    clipRgn(A0),D4
        MOVEA.L   $10(SP),A2                    ; A2 = the window, for SubStructLoop
        MOVE.L    D4,-(SP)
        MOVE.L    GrayRgn,-(SP)                 ; the desktop
        MOVE.L    D4,-(SP)
        _SectRgn
        BSR.S     SubStructLoop
        MOVEM.L   (SP)+,D4/A2-A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; PaintOne                                                                                  $00F552
;
; PROCEDURE PaintOne (window: WindowPeek, clobberedRgn: RgnHandle). Draws the frame of one window
; again, in the area that changed. It can erase the changed part of the content, and it adds that
; part to updateRgn. The program draws the content after an update event.
;
; In:    8(SP).L  the window, or 0 for the desktop
;        4(SP).L  the changed area, in global coordinates
;        PaintWhite.B  0 = do not erase
;        SaveUpdate.B  0 = do not add to updateRgn
; Out:   none. WMgrPort is the current port after the call.
; Uses:  D0-D2, A0, A1, and what the window definition function, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:830-930
;---------------------------------------------------------------------------------------------------
PaintOne:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        MOVEA.L   $18(SP),A2                    ; the window
        BSR.W     SetWPClip                     ; A3 = WMgrPort, D3 = its clipRgn
        MOVE.L    A2,D0
        BNE.S     PaintOne.GOPAINTONE           ; a window
        MOVE.L    $14(SP),-(SP)                 ; the changed area
        _SetClip
        BSR.W     PaintDesk                     ; paint the desktop in it
PaintODone:
        ; TestClip also jumps to this end.
        MOVEM.L   (SP)+,D3-D4/A2-A3
        BRA.W     TwoParmExit_WMGR
PaintOne.GOPAINTONE:
        TST.B     wVisible(A2)
        BEQ.S     PaintODone                    ; a hidden window
        ; clipRgn = the changed area in this window, minus the windows in front of it. Stop if it is
        ; empty.
        MOVE.L    $14(SP),-(SP)
        MOVE.L    structRgn(A2),-(SP)
        MOVE.L    D3,-(SP)
        _SectRgn
        BSR.W     TestClip
        MOVE.L    A2,-(SP)
        BSR.S     ClipAbove
        BSR.S     TestClip
        ; Call the window definition function to draw the frame.
        MOVEA.L   A2,A3                         ; the window, for the call
        BSR.W     CallDWindow
        ; A3 = the changed part of the content.
        BSR.W     GetNewRgn
        MOVEA.L   (SP)+,A3
        MOVE.L    contRgn(A2),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    A3,-(SP)
        _SectRgn
        ; This is a bug: PaintWhite and SaveUpdate are words, and these tests read only the high
        ; byte.
        ; If a program writes the word 1, the ROM reads 0.
        TST.B     PaintWhite
        BEQ.S     PaintOne.SkipErase            ; do not erase
        ; Erase with the color of the content. For a color window, use the color port of the Window
        ; Manager: WMgrPort has only the 8 old colors.
        BTST      #isPixMap,portBits+rowBytes(A2) ; bit 7 of this byte = 1: a color window
        BEQ.S     PaintOne.port                 ; a window of the old type
        MOVE.L    WMgrCPort,-(SP)
        _SetPort
PaintOne.port:
        SUBQ.W    #6,SP                         ; space for a color
        PEA       (SP)
        _GetBackColor                           ; keep the background color
        CLR.W     D0                            ; 0 = wContentColor, the content
        MOVEA.L   A2,A0
        BSR.W     SetUpColor                    ; the address of the color stays on the stack
        _RGBBackColor
        MOVE.L    A3,-(SP)
        _EraseRgn
        PEA       (SP)                          ; the previous background color
        _RGBBackColor
        ADDQ.W    #6,SP
        MOVE.L    WMgrPort,-(SP)                ; the rest of the Window Manager uses the old port
        _SetPort
PaintOne.SkipErase:
        TST.B     SaveUpdate
        BEQ.S     PaintOne.SkipUpdate           ; no update event
        MOVE.L    updateRgn(A2),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    updateRgn(A2),-(SP)           ; BeginUpdate uses it
        _UnionRgn
PaintOne.SkipUpdate:
        MOVE.L    A3,-(SP)
        _DisposRgn
        BRA.W     PaintODone

;---------------------------------------------------------------------------------------------------
; SetWPClip                                                                                 $00F5F4
;
; Prepares the Window Manager port for PaintOne and PaintBehind.
;
; In:    A5.L  the global variables of the program
; Out:   A3.L  WMgrPort
;        D3.L  the handle of its clipRgn
;        D4.L  the previous port, but no caller uses it
; Uses:  D3, D4, A0, A3
; Apple: Toolbox/WindowMgr/WindowMgr.a:934-941
; Name:  Apple, WindowMgr.a:934
;---------------------------------------------------------------------------------------------------
SetWPClip:
        BSR.W     SetWPort
        MOVEA.L   WMgrPort,A3
        MOVE.L    clipRgn(A3),D3
        RTS

;---------------------------------------------------------------------------------------------------
; TestClip                                                                                  $00F602
;
; Ends PaintOne if clipRgn is empty, because then the window has no part to paint. To do this, the
; routine removes its return address from the stack and jumps to the end of PaintOne.
;
; In:    D3.L  the clipRgn
; Out:   none
; Uses:  D0, D1, D3, D4, A0-A3. D3, D4, A2 and A3 change only if clipRgn is empty: they get the
;        values of the caller of PaintOne
; Apple: Toolbox/WindowMgr/WindowMgr.a:950-962
; Name:  Apple, WindowMgr.a:950
;---------------------------------------------------------------------------------------------------
TestClip:
        SUBQ.W    #2,SP
        MOVE.L    D3,-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.S     TestClip.empty                ; empty
        RTS
TestClip.empty:
        ADDQ.W    #4,SP                         ; do not return to PaintOne
        BRA.W     PaintODone

;---------------------------------------------------------------------------------------------------
; PaintDesk                                                                                 $00F614
;
; Paints the desktop between the windows, with the color pattern in DeskCPat or the black and white
; pattern in DeskPattern. A program can put a different routine into DeskHook, for example to paint
; a picture there.
;
; In:    A3.L  WMgrPort
;        its clipRgn: the area to paint
; Out:   the clipRgn without the area of the windows
; Uses:  D0-D2, A0, A1, and what the routine in DeskHook and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:970-1012. That version does not call _ClipAbove.
; Name:  Apple, WindowMgr.a:970
;---------------------------------------------------------------------------------------------------
PaintDesk:
        CLR.L     -(SP)                         ; 0 = remove all windows from the clipRgn
        _ClipAbove
        MOVE.L    DeskHook,D0
        BEQ.S     PaintDesk.NoDeskHook          ; no hook
        MOVEA.L   D0,A0
        MOVEQ     #0,D0                         ; D0 = 0 tells the hook to paint
        JMP       (A0)
        ; The desktop is GrayRgn, which is not a rectangle.
PaintDesk.NoDeskHook:
        TST.B     PCDeskPat                     ; bit 7 = 1: the desktop has a color pattern
        BPL.S     PaintDesk.blackWhite          ; black and white
        SUBQ.W    #4,SP                         ; space for the current port
        PEA       (SP)
        _GetPort
        MOVE.L    WMgrCPort,-(SP)
        _SetPort                                ; a color pattern must have a color port
        MOVE.L    GrayRgn,-(SP)
        MOVE.L    DeskCPat,-(SP)
        _FillCRgn
        _SetPort                                ; the port from before
        BRA.S     PaintDesk.done
PaintDesk.blackWhite:
        MOVE.L    GrayRgn,-(SP)
        PEA       DeskPattern
        _FillRgn
PaintDesk.done:
        RTS

;---------------------------------------------------------------------------------------------------
; PaintBehind                                                                               $00F650
;
; PROCEDURE PaintBehind (startWindow: WindowPeek, clobberedRgn: RgnHandle). Paints an area of the
; screen again: the desktop, and each window from startWindow to the last one.
;
; PaintOne erases the changed content of each window, if PaintWhite is not 0. The routine also
; calculates the part of the area that has windows (D4), but does not use it.
;
; In:    8(SP).L  startWindow, or 0 for the desktop only
;        4(SP).L  the changed area, in global coordinates
; Out:   none. TwoParmExit_WMGR removes the arguments. WMgrPort is the current port after the call.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Doc:   Inside Macintosh, Volume I, The Window Manager
;---------------------------------------------------------------------------------------------------
PaintBehind:
        MOVEM.L   D3-D4/A2-A3,-(SP)
        BSR.S     SetWPClip                     ; A3 = WMgrPort, D3 = its clipRgn
        MOVE.L    $14(SP),-(SP)                 ; the changed area
        MOVE.L    D3,-(SP)
        _CopyRgn
        BSR.S     GetNewRgn
        MOVE.L    (SP)+,D4                      ; D4 = a new region
        MOVEA.L   $18(SP),A2                    ; startWindow
        MOVE.L    A2,-(SP)
        _ClipAbove                              ; without the windows in front of startWindow
        MOVE.L    D3,-(SP)
        MOVE.L    D4,-(SP)
        _CopyRgn                                ; D4 = the full area to paint
        BSR.S     PaintDesk                     ; D3 becomes the desktop part only
        ; D4 - D3 = the part that has windows. No code uses this result.
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D4,-(SP)
        _DiffRgn
        PEA       portRect(A3)                  ; clip to the full port
        _ClipRect
        MOVE.L    D4,-(SP)
        _DisposRgn
PaintBehind.loop:
        MOVE.L    A2,D0
        BEQ.S     PaintBehind.exit              ; the end of the list
        TST.B     wVisible(A2)
        BEQ.S     PaintBehind.next              ; a hidden window
        MOVE.L    A2,-(SP)
        MOVE.L    $18(SP),-(SP)                 ; the changed area: $14(SP) before the push of A2
        _PaintOne
PaintBehind.next:
        MOVEA.L   nextWindow(A2),A2
        BRA.S     PaintBehind.loop
PaintBehind.exit:
        ST        PaintWhite                    ; on: PaintOne erases
        MOVEM.L   (SP)+,D3-D4/A2-A3
        BRA.W     TwoParmExit_WMGR

;---------------------------------------------------------------------------------------------------
; GetNewRgn                                                                                 $00F6A8
;
; Calls _NewRgn and keeps the handle on the stack. A call with BSR.S is 2 bytes shorter than the 2
; instructions that it replaces. A call with BSR.W has the same size as these.
;
; In:    none
; Out:   (SP).L  the new, empty region
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:1021-1027
;---------------------------------------------------------------------------------------------------
GetNewRgn:
        SUBQ.W    #4,SP
        _NewRgn
        MOVEA.L   4(SP),A0                      ; the return address
        MOVE.L    (SP)+,(SP)                    ; the handle goes in its position
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SaveOld                                                                                   $00F6B4
;
; PROCEDURE SaveOld (window: WindowPeek). Keeps copies of structRgn and contRgn of a window before a
; change. DrawNew must follow: it compares them with the new ones and disposes of the copies. There
; is only one set of copies. Thus a 2nd SaveOld before DrawNew is an error.
;
; In:    4(SP).L  the window
; Out:   OldStructure.L, OldContent.L  the copies. The routine removes the argument.
; Uses:  D0, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:1037-1065
;---------------------------------------------------------------------------------------------------
SaveOld:
        MOVEM.L   D3-D4/A2,-(SP)
        BSR.S     GetNewRgn
        MOVE.L    (SP)+,D3                      ; D3 = the copy of structRgn
        BSR.S     GetNewRgn
        MOVE.L    (SP)+,D4                      ; D4 = the copy of contRgn
        MOVEA.L   $10(SP),A2
        MOVE.L    structRgn(A2),-(SP)
        MOVE.L    D3,-(SP)
        _CopyRgn
        MOVE.L    contRgn(A2),-(SP)
        MOVE.L    D4,-(SP)
        _CopyRgn
SaveOld.SODone:
        MOVEM.L   D3-D4,OldStructure            ; and OldContent after it
        MOVEM.L   (SP)+,D3-D4/A2
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; DrawNew                                                                                   $00F6E2
;
; PROCEDURE DrawNew (window: WindowPeek, update: BOOLEAN). Paints the screen after a change of a
; window. SaveOld kept the copies from before the change. The area to paint is (OldStructure XOR
; structRgn) OR (OldContent XOR contRgn). For a hidden window, it is OldStructure OR OldContent.
;
; In:    6(SP).L  the window
;        4(SP).B  TRUE = add the new parts to updateRgn
;        OldStructure.L, OldContent.L  from SaveOld
; Out:   none. The routine disposes of the copies and removes the arguments.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:1076-1138
;---------------------------------------------------------------------------------------------------
DrawNew:
        MOVEM.L   D3-D4/A2,-(SP)
        MOVEA.L   $12(SP),A2                    ; the window
        MOVEM.L   OldStructure,D3-D4            ; D3 = OldStructure, D4 = OldContent
        TST.B     wVisible(A2)
        BEQ.S     DrawNew.SkipXOR               ; a hidden window covers no part
        MOVE.L    structRgn(A2),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _XOrRgn
        MOVE.L    contRgn(A2),-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    D4,-(SP)
        _XOrRgn
DrawNew.SkipXOR:
        MOVE.L    D4,-(SP)                      ; D3 = the full changed area
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
        MOVE.B    $10(SP),SaveUpdate            ; from the argument
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne                               ; the window
        ST        SaveUpdate                    ; on again
        MOVE.L    nextWindow(A2),-(SP)
        MOVE.L    D3,-(SP)
        _PaintBehind                            ; the windows behind it and the desktop
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        _CalcVBehind                            ; the visRgn of this window and of the windows behind it
        MOVE.L    D3,-(SP)
        _DisposRgn
        MOVE.L    D4,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,D3-D4/A2
SixBytExit_WMGR:
        ; The shared end for 6 bytes of arguments (SixBytExit in Apple's source).
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ShowHide                                                                                  $00F742
;
; PROCEDURE ShowHide (window: WindowPeek, showFlag: BOOLEAN). Shows or hides a window and paints the
; screen again. It does not change the sequence of the windows or the highlight. If the window has
; the correct state before the call, the routine changes no data.
;
; In:    6(SP).L  the window
;        4(SP).B  TRUE = show, FALSE = hide
; Out:   none. SixBytExit_WMGR removes the arguments.
; Uses:  D0-D2, A0, and what the window definition functions, the routine in DeskHook, ResErrProc
;        and the grafProcs of the port change, but not A1: ShowWindow keeps its return address there
; Apple: Toolbox/WindowMgr/WindowMgr.a:1149-1235
;---------------------------------------------------------------------------------------------------
ShowHide:
        MOVEM.L   D3-D4/A1/A3,-(SP)
        MOVEA.L   $16(SP),A3                    ; the window
        MOVE.B    $14(SP),D3                    ; showFlag
        MOVE.B    wVisible(A3),D0
        EOR.B     D3,D0
        LSR.W     #1,D0                         ; only bit 0 is important
        BCC.S     ShowHide.SHDone               ; no change
        BSR.S     SetWPort
        MOVE.L    A3,-(SP)
        _SaveOld
        MOVE.B    D3,wVisible(A3)
        BSR.W     CallWCalc                     ; calculate structRgn and contRgn again
        MOVE.L    A3,-(SP)
        ST        -(SP)                         ; with update events
        _DrawNew
        BSR.S     RestorePort
ShowHide.SHDone:
        MOVEM.L   (SP)+,D3-D4/A1/A3
        BRA.S     SixBytExit_WMGR

;---------------------------------------------------------------------------------------------------
; SetWPort                                                                                  $00F774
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
; RestorePort                                                                               $00F77E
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
; GetWMgrPort                                                                               $00F784
;
; PROCEDURE GetWMgrPort (VAR wPort: GrafPtr). Gives the address of the Window Manager port. Its
; visRgn contains all active screens.
;
; In:    4(SP).L  the address of the result
; Out:   the port in the memory of the caller. The routine removes the argument.
; Uses:  A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:1271-1280
;---------------------------------------------------------------------------------------------------
GetWMgrPort:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVEA.L   (SP)+,A0
        MOVE.L    WMgrPort,(A0)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; GetCWMgrPort                                                                              $00F78E
;
; The trap _GetCWMgrPort. It gives the color port of the Window Manager. It has the same visRgn and
; clipRgn as WMgrPort.
;
; In:    4(SP).L  the address of a longword for the port
; Out:   the port in that longword. The routine removes the argument
; Uses:  A0, A1
; Name:  Apple, WindowMgr.a:1288
; Apple: Toolbox/WindowMgr/WindowMgr.a:1288-1293
;---------------------------------------------------------------------------------------------------
GetCWMgrPort:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVEA.L   (SP)+,A0                      ; where to put the port
        MOVE.L    WMgrCPort,(A0)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; CheckUpdate                                                                               $00F798
;
; FUNCTION CheckUpdate (VAR theEvent: EventRecord): BOOLEAN. Looks for a window for which an update
; event is necessary, from the front to the back. GetNextEvent and EventAvail call it when there is
; no other event for the program, if its event mask has update events.
;
; If a window has a picture in windowPic, the routine draws the picture. Such a window thus does not
; give an update event.
;
; In:    8(A6).L  the event record
; Out:   $C(A6).B  TRUE if there is an update event. The routine writes only its type and its
;                  window. It removes the argument.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
;---------------------------------------------------------------------------------------------------
CheckUpdate:
        LINK.W    A6,#-8
        MOVE.L    A3,-(SP)
        CLR.W     cupResult(A6)                 ; FALSE
        SUBQ.W    #4,SP                         ; save the current port on the stack
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    WindowList,D0
        BEQ.S     CheckUpdate.exit              ; no windows
CheckUpdate.window:
        MOVEA.L   D0,A3                         ; A3 = the window
        TST.B     wVisible(A3)
        BEQ.S     CheckUpdate.next              ; a hidden window
        SUBQ.W    #2,SP
        MOVE.L    updateRgn(A3),-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.S     CheckUpdate.next              ; no update
        TST.L     windowPic(A3)
        BEQ.S     CheckUpdate.event             ; no picture: an event for the program
        ; Draw the picture. The routine saves the clipRgn of the window and sets it to the full port
        ; for this time.
        MOVE.L    A3,-(SP)
        _SetPort
        SUBQ.W    #4,SP
        _NewRgn
        MOVE.L    (SP),-cupSaveClip(A6)         ; the saved clipRgn
        _GetClip
        MOVE.L    clipRgn(A3),-(SP)
        PEA       portRect(A3)
        _RectRgn
        MOVE.L    A3,-(SP)
        ; This is a bug: there is only one SaveVisRgn. The program can be between a BeginUpdate and
        ; an EndUpdate. Then this pair replaces its copy, and the window of the program gets an
        ; empty visRgn.
        _BeginUpDate                            ; draw only in updateRgn
        MOVEA.L   windowPic(A3),A0
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        PEA       picFrame(A0)                  ; draw it at its own size and position
        _DrawPicture
        MOVE.L    A3,-(SP)
        _EndUpDate                              ; the window has its full visRgn again
        MOVE.L    -cupSaveClip(A6),-(SP)
        MOVE.L    (SP),-(SP)                    ; for _SetClip, the other copy for _DisposRgn
        _SetClip
        _DisposRgn
CheckUpdate.next:
        MOVE.L    nextWindow(A3),D0
        BNE.S     CheckUpdate.window
CheckUpdate.exit:
        _SetPort                                ; the port from the stack
        MOVEA.L   (SP)+,A3
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
CheckUpdate.event:
        MOVEA.L   cupEvent(A6),A0
        MOVE.W    #updatEvt,(A0)+
        MOVE.L    A3,(A0)                       ; evtMessage = the window
        ADDQ.B    #1,cupResult(A6)              ; TRUE
        BRA.S     CheckUpdate.exit

;---------------------------------------------------------------------------------------------------
; AllocPort                                                                                 $00F820
;
; Makes a new GrafPort in the heap for InitWindows. The code continues in AllocP1. The record is as
; large as a CGrafPort, because the two have the same size.
;
; In:    none
; Out:   A3.L  the port, which is also the current port
; Uses:  D0-D2, A0, A1, A3
; Apple: Toolbox/WindowMgr/WindowMgr.a:1303-1321
; Name:  Apple, WindowMgr.a:1303
;---------------------------------------------------------------------------------------------------
AllocPort:
        MOVEQ     #portRec,D0                   ; the size of a GrafPort
        MOVEQ     #0,D1                         ; 0 = a port of the old type

;---------------------------------------------------------------------------------------------------
; AllocP1                                                                                   $00F824
;
; Makes the memory for a port or a window record, and continues in AllocP2. There is no test for a
; memory error.
;
; In:    D0.L  the size of the record
;        D1.W  0 = a GrafPort, not 0 = a CGrafPort
; Out:   A3.L  the port, which is also the current port
; Uses:  D0-D2, A0, A1, A3
; Name:  Apple, WindowMgr.a:1310
; Apple: Toolbox/WindowMgr/WindowMgr.a:1303-1321
;---------------------------------------------------------------------------------------------------
AllocP1:
        _NewPtr

;---------------------------------------------------------------------------------------------------
; AllocP2                                                                                   $00F826
;
; Opens a new port in the memory that the caller gives.
;
; In:    A0.L  the memory
;        D1.W  0 = a GrafPort, not 0 = a CGrafPort
; Out:   A3.L  the port, which is also the current port
; Uses:  D0-D2, A0, A1, A3
; Name:  Apple, WindowMgr.a:1311
; Apple: Toolbox/WindowMgr/WindowMgr.a:1303-1321
;---------------------------------------------------------------------------------------------------
AllocP2:
        MOVEA.L   A0,A3
        MOVE.L    A0,-(SP)                      ; the argument
        TST.W     D1
        BNE.S     AllocP2.AllocCPort
        _OpenPort
        RTS
AllocP2.AllocCPort:
        _OpenCPort
        RTS

;---------------------------------------------------------------------------------------------------
; InitWindows                                                                               $00F836
;
; PROCEDURE InitWindows. Starts the Window Manager for a program. It makes the two ports of the
; Window Manager, draws the empty menu bar and the desktop, and sets the window list to empty. A
; program calls it one time, after InitGraf and InitFonts.
;
; The desktop is on all active screens. WMgrPort and WMgrCPort share their visRgn and clipRgn, thus
; a change of one of these regions is good for the two ports. The first visRgn and clipRgn of
; WMgrPort are free then, and the routine uses them as work regions until its end.
;
; There is a fault. If the desktop has a color pattern, each call makes a new copy of it in the
; system heap. No code releases the copy from the call before.
;
; In:    A5.L  the global variables of the program
; Out:   WMgrPort, WMgrCPort, GrayRgn, DeskPattern, DeskCPat, WindowList, AuxWinHead, AuxCtlHead and
;        the other variables of the Window Manager
; Uses:  D0-D2, A0, A1, and what the menu bar definition routine, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:1334-1667
;---------------------------------------------------------------------------------------------------
InitWindows:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A3-A4,-(SP)
        MOVEQ     #7,D0                         ; the number of the flag bit for the next BSETs
        BSET      D0,DSWndUpdate                ; no Disk Switch alert to remove from the screen
        BSET      D0,AlarmState                 ; "reset alarm parity" (WindowMgr.a:1353)
        CLR.B     WWExist                       ; 0 = the Window Manager works
        MOVE.L    MinusOne,SaveUpdate           ; SaveUpdate and PaintWhite on
        ; Get the pattern of the desktop, 8 bytes, from 'PAT ' resource 16.
        SUBQ.W    #4,SP
        MOVE.W    #deskPatID,-(SP)
        _GetPattern
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0)+,DeskPattern
        MOVE.L    (A0),DeskPattern+4
        ; Get the color pattern of the desktop, if it has one. The pattern goes into the system
        ; heap.
        TST.B     PCDeskPat                     ; bit 7 = 1: the desktop has a color pattern
        BPL.S     InitWindows.makePorts         ; black and white
        MOVE.L    TheZone,-(SP)
        MOVE.L    SysZone,TheZone               ; GetPixPat uses the heap in TheZone
        SUBQ.W    #4,SP
        MOVE.W    #deskPatID,-(SP)              ; 'ppat' resource 16
        _GetPixPat
        MOVE.L    (SP)+,DeskCPat
        BNE.S     InitWindows.gotColor          ; it is there
        BCLR      #7,PCDeskPat                  ; no resource: use the black and white pattern
InitWindows.gotColor:
        MOVE.L    (SP)+,TheZone
InitWindows.makePorts:
        BSR.S     AllocPort                     ; A3 = the new port
        MOVE.L    A3,WMgrPort
        ; Make the color port, and give its visRgn and clipRgn also to the old port.
        MOVEA.L   A3,A4                         ; A4 = WMgrPort
        MOVE.L    visRgn(A4),D6                 ; D6 = a work region
        MOVE.L    clipRgn(A4),D7                ; D7 = the area of all screens
        MOVEQ     #portRec,D0
        MOVEQ     #-1,D1                        ; a color port
        BSR.S     AllocP1
        MOVE.L    A3,WMgrCPort
        MOVE.L    visRgn(A3),visRgn(A4)
        MOVE.L    clipRgn(A3),clipRgn(A4)
        MOVEA.L   A4,A3                         ; A3 = WMgrPort again
        MOVE.L    A3,-(SP)
        _SetPort
        ; D7 = the union of the rectangles of all active screens. This is the visRgn of the two
        ; ports.
        MOVE.L    D7,-(SP)
        _SetEmptyRgn                            ; start with an empty region
        MOVEA.L   DeviceList,A4                 ; A4 = the first device
InitWindows.DoNextDev:
        MOVEA.L   (A4),A0                       ; A0 = the record of this device
        TST.W     gdFlags(A0)                   ; bit 15 = 1: the device is active
        BPL.S     InitWindows.NxtDev            ; not active
        MOVE.L    D6,-(SP)
        MOVE.L    gdRect(A0),-(SP)
        MOVE.L    gdRect+botRight(A0),-(SP)
        _SetRecRgn                              ; D6 = the rectangle of this screen
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    D7,-(SP)
        _UnionRgn
InitWindows.NxtDev:
        MOVEA.L   (A4),A0
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A4
        BNE.S     InitWindows.DoNextDev         ; there is one more device
        MOVE.L    D7,-(SP)
        MOVE.L    visRgn(A3),-(SP)
        _CopyRgn
        ; The empty menu bar.
        _InitMenus
        JSR       CalcMBHeight(PC)
        JSR       DrawMBar(PC)
        MOVEA.L   D7,A0                         ; the area of all screens
        MOVEA.L   (A0),A0
        LEA       rgnBBox(A0),A0                ; its box: with more than one screen, only the corners of this box get a round shape
        ; Make the corners of the screen round and black. Draw a frame 3 pixels wide around a
        ; rectangle that is 3 pixels larger than the screen.
        ; Only the corners of this frame are on the screen.
        LEA       Scratch8,A4                   ; A4 = a copy of the rectangle
        MOVEA.L   A4,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        ; GrayRgn = the desktop: the screen with round corners, without the menu bar.
        BSR.W     GetNewRgn                     ; D5 = the region
        MOVE.L    (SP)+,D5
        MOVE.L    D5,GrayRgn
        _HidePen                                ; record the shape, draw no pixels
        _OpenRgn
        MOVE.L    A4,-(SP)                      ; the box of all screens
        MOVE.L    #screenRadius,-(SP)           ; the corner size
        _FrameRoundRect
        MOVE.L    D5,-(SP)
        _CloseRgn
        _ShowPen
        MOVE.L    D5,-(SP)
        MOVE.L    clipRgn(A3),-(SP)             ; the menu bar, from DrawMBar (WindowMgr.a:1518)
        MOVE.L    D5,-(SP)
        _DiffRgn
        ; The box can contain areas that are on no screen. Remove them from GrayRgn.
        MOVE.L    D7,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D5,-(SP)
        _SectRgn
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),-(SP)            ; a very large region
        _SetClip                                ; DrawMBar had set the clip to the menu bar
        MOVE.L    A4,-(SP)
        MOVE.L    #-$20003,-(SP)                ; -3, -3: larger on each side
        _InsetRect
        MOVE.L    #$30003,-(SP)                 ; 3 by 3
        _PenSize
        MOVE.L    A4,-(SP)
        MOVE.L    #$160016,-(SP)                ; the corner size: 22 by 22
        _FrameRoundRect
        _PenNormal
        MOVE.L    D5,-(SP)                      ; for FillCRgn or FillRgn below
        ; Paint the desktop, in color if it has a color pattern.
        TST.B     PCDeskPat
        BPL.S     InitWindows.UseOldPat         ; black and white
        MOVE.L    WMgrCPort,-(SP)
        _SetPort                                ; a color pattern must have a color port
        MOVE.L    DeskCPat,-(SP)
        _FillCRgn
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        BRA.S     InitWindows.DonePat
InitWindows.UseOldPat:
        PEA       DeskPattern
        _FillRgn
InitWindows.DonePat:
        MOVE.L    D5,-(SP)
        _SetClip                                ; the clip of the two ports is the desktop
        _ShowCursor
        ; Set the variables to an empty state.
        CLR.L     WindowList                    ; no windows
        ; Make the default records for the colors of windows and controls. They are the last records
        ; of their lists, and they have no owner.
        MOVEQ     #auxWinSize,D0
        _NewHandleClear
        MOVEA.L   A0,A4
        _HLock                                  ; GetResource can move blocks
        MOVE.L    A4,AuxWinHead
        MOVEA.L   (A4),A3
        SUBQ.W    #4,SP
        MOVE.L    #'wctb',-(SP)                 ; the default colors of a window
        CLR.W     -(SP)                         ; ID 0
        _RGetResource
        MOVE.L    (SP)+,awCTable(A3)
        MOVEA.L   A4,A0
        _HUnlock
        MOVEQ     #acSize,D0
        _NewHandleClear
        MOVEA.L   A0,A4
        _HLock
        MOVE.L    A4,AuxCtlHead
        MOVEA.L   (A4),A3
        SUBQ.W    #4,SP
        MOVE.L    #'cctb',-(SP)                 ; the default colors of a control
        CLR.W     -(SP)                         ; ID 0
        _RGetResource
        MOVE.L    (SP)+,acCTable(A3)
        MOVEA.L   A4,A0
        _HUnlock
        BSR.W     GetNewRgn
        MOVE.L    (SP)+,SaveVisRgn              ; BeginUpdate keeps a visRgn there
        CLR.L     GhostWindow                   ; no window that FrontWindow must ignore
        LEA       CurActivate,A0
        CLR.L     (A0)+                         ; CurActivate: no event
        CLR.L     (A0)+                         ; CurDeactive: no event
        MOVE.L    D6,-(SP)                      ; the work regions
        _DisposRgn
        MOVE.L    D7,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,D3-D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; NEWCWINDOW                                                                                $00F9F6
;
; FUNCTION NewCWindow. It has the arguments of NewWindow, and it makes a window with a color port.
; Only D1 is different. The code continues in NewWindow.
;
; In:    as NewWindow
; Out:   as NewWindow
; Uses:  as NewWindow: D0-D2, A0, A1, and what the window definition functions, ResErrProc and the
;        grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:1668-1690 calls a routine in C
;---------------------------------------------------------------------------------------------------
NEWCWINDOW:
        LINK.W    A6,#0
        MOVEQ     #-1,D1                        ; not 0 = a color port
        BRA.S     NewWindowStart
NewWindowStorage:
        ; NewWindow comes here if the program gives the memory for the record.
        _StripAddress                           ; remove the flags in the high byte
        MOVEA.L   D0,A0
        BSR.W     AllocP2                       ; make the port there
        BRA.S     NewWindowFill

;---------------------------------------------------------------------------------------------------
; NewWindow                                                                                 $00FA08
;
; FUNCTION NewWindow (wStorage: Ptr, boundsRect: Rect, title: Str255, visible: BOOLEAN, procID:
; INTEGER, behind: WindowPtr, goAwayFlag: BOOLEAN, refCon: LONGINT): WindowPtr. Makes a window, puts
; it into the window list and draws its frame.
;
; In 32-bit mode, the high byte of the handle of the definition function is a part of the address.
; The variation code then goes into the auxiliary record of the window, and each window must have
; such a record. With 24-bit addresses the code goes into the high byte of the handle.
;
; In:    $1E(A6).L  wStorage: memory for the record, or 0 = allocate it
;        $1A(A6).L  boundsRect: the content rectangle, global
;        $16(A6).L  title
;        $14(A6).B  visible
;        $12(A6).W  procID: the ID of the 'WDEF' resource * 16 + the variation code
;        $E(A6).L   behind: 0 = behind all windows, -1 = in front of all windows
;        $C(A6).B   goAwayFlag: TRUE = with a close box
;        8(A6).L    refCon: a value for the use of the program
; Out:   $22(A6).L  the window. The routine removes the arguments.
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change
; Doc:   Inside Macintosh, Volume I, The Window Manager
;---------------------------------------------------------------------------------------------------
NewWindow:
        LINK.W    A6,#0
        MOVEQ     #0,D1                         ; 0 = a port of the old type
NewWindowStart:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        BSR.W     SetWPort                      ; D4 = the port of the program, until the end
        MOVE.L    nwwStorage(A6),D0
        BNE.S     NewWindowStorage              ; the program gives the memory
        MOVEQ     #0,D0
        MOVE.W    #windowSize,D0
        BSR.W     AllocP1
NewWindowFill:
        MOVE.L    A3,nwwResult(A6)              ; A3 = the window, the function result
        MOVE.W    #applFont,txFont(A3)          ; the text font of the program
        TST.B     MMU32bit                      ; 32-bit addresses?
        BEQ.S     NewWindow.position            ; no
        SF        wVisible(A3)                  ; SetWinColor must not paint the window
        MOVE.L    A3,-(SP)
        MOVE.L    #-1,-(SP)                     ; -1 = make a record with the default color table
        _SetWinColor
        ; Set the position and size of the port. A Point has the same form as the two INTEGER
        ; arguments on the stack.
NewWindow.position:
        MOVEA.L   nwwBounds(A6),A2              ; boundsRect
        MOVE.L    (A2),-(SP)
        _MovePortTo                             ; the top left corner
        SUBQ.W    #4,SP
        MOVE.L    botRight(A2),-(SP)            ; bottom right - top left = the size
        MOVE.L    (A2),-(SP)
        BSR.W     DeltaPoint
        _PortSize
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        ; Fill the fields of the window record after the port, in sequence, through A2.
        LEA       windowKind(A3),A2
        MOVE.W    #userKind,(A2)+               ; a window of a program
        TST.B     nwwVisible(A6)
        SNE       (A2)+                         ; wVisible: change the Boolean to $FF or 0
        CLR.B     (A2)+                         ; wHilited
        TST.B     nwwGoAway(A6)
        SNE       (A2)+                         ; wGoAway
        CLR.B     (A2)+                         ; the byte after it, not used here
        MOVEQ     #2,D3                         ; 3 regions
NewWindow.region:
        BSR.W     GetNewRgn                     ; structRgn, contRgn, updateRgn
        MOVE.L    (SP)+,(A2)+
        DBF       D3,NewWindow.region
        MOVE.W    nwwProcID(A6),D3
        LSR.W     #4,D3                         ; D3 = the resource ID of the window definition function
        ; Get the 'WDEF' resource. If it is not there, try again with ID 0, the standard window. If
        ; that is also not there, this loop has no end.
NewWindow.wdef:
        SUBQ.W    #4,SP
        MOVE.L    #$57444546,-(SP)              ; 'WDEF'
        MOVE.W    D3,-(SP)
        MOVE.W    #-1,RomMapInsert              ; look also in the resources of the ROM
        _GetResource
        MOVEQ     #0,D3                         ; ID 0 for the next try
        MOVE.L    (SP)+,(A2)                    ; windowDef
        BEQ.S     NewWindow.wdef                ; not found
        MOVEQ     #$F,D3                        ; the variation code, low 4 bits of procID
        AND.W     nwwProcID(A6),D3
        TST.B     MMU32bit                      ; 32-bit addresses?
        BEQ.S     NewWindow.code24              ; no
        SUBQ.W    #6,SP                         ; space for the record and the Boolean
        MOVE.L    A3,-(SP)
        PEA       6(SP)
        _GetAuxWin
        ADDQ.W    #2,SP
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.B    D3,awFlags(A0)                ; the variation code
        BRA.S     NewWindow.codeSet
NewWindow.code24:
        MOVE.B    D3,(A2)                       ; it goes into the high byte of the handle
NewWindow.codeSet:
        ADDQ.W    #4,A2                         ; windowDef is complete
        CLR.L     (A2)+                         ; dataHandle
        MOVE.L    nwwTitle(A6),D3
        CLR.L     -(SP)
        MOVE.L    D3,-(SP)
        _NewString                              ; a copy of the title
        MOVE.L    (SP)+,(A2)+                   ; wTitleHandle
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        _StringWidth
        MOVE.W    (SP)+,(A2)+                   ; wTitleWidth, in the font of WMgrPort
        CLR.L     (A2)+                         ; wControlList
        CLR.L     (A2)+                         ; nextWindow
        CLR.L     (A2)+                         ; windowPic
        MOVE.L    nwwRefCon(A6),(A2)+
        MOVEQ     #wInitMsg,D0                  ; the definition function prepares its data
        BSR.W     CallWindow
        BSR.W     CallWCalc                     ; calculate structRgn and contRgn
        ; Put the window into the list. Only bit 0 of `behind` shows the value -1, because the
        ; address of a window in the heap is always even.
        MOVE.L    nwwBehind(A6),D5
        BTST      #0,D5
        BNE.S     NewWindow.front               ; -1: in front
        TST.L     WindowList
        BEQ.S     NewWindow.front               ; the only window is also the front window
        MOVE.L    A3,-(SP)
        MOVE.L    D5,-(SP)
        BSR.W     InsertWindow
NewWindow.PaintNewOne:
        MOVE.L    A3,-(SP)
        MOVE.L    structRgn(A3),-(SP)           ; all of the window is new
        _PaintOne
        MOVE.L    A3,-(SP)
        MOVE.L    structRgn(A3),-(SP)
        _CalcVBehind                            ; the visRgn of this window and the windows behind it
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$1A,SP                       ; $1A bytes of arguments
        JMP       (A0)
        ; The new window is in front. If it is visible, it becomes the active window.
NewWindow.front:
        TST.B     wVisible(A3)
        BEQ.S     NewWindow.link                ; hidden: no activate events
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     NewWindow.activate            ; no window was active
        BSR.W     MakeDeactive                  ; deactivate the previous front window
NewWindow.activate:
        MOVE.B    #1,wHilited(A3)               ; PaintOne then draws the highlight
        MOVE.L    A3,CurActivate                ; an activate event for the program
NewWindow.link:
        MOVE.L    WindowList,nextWindow(A3)
        MOVE.L    A3,WindowList
        BRA.S     NewWindow.PaintNewOne

;---------------------------------------------------------------------------------------------------
; CancelActivate                                                                            $00FB54
;
; Cancels the activate and deactivate events that wait for a window. CloseWindow calls it, because
; the window record is possibly not there when the program gets the event. The code calls
; CancelOneEvent for CurActivate, and then continues into it for CurDeactive.
;
; In:    A3.L  the window
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:1728-1741
; Name:  Apple, WindowMgr.a:1728
;---------------------------------------------------------------------------------------------------
CancelActivate:
        LEA       CurActivate,A0
        MOVE.L    A3,D0
        BSR.S     CancelOneEvent
        ADDQ.W    #4,A0                         ; CurDeactive

;---------------------------------------------------------------------------------------------------
; CancelOneEvent                                                                            $00FB5E
;
; Cancels one event if it is for the given window. Bit 31 of the variable tells CheckActivate that
; the program has the event.
;
; In:    A0.L  the address of CurActivate or CurDeactive
;        D0.L  the window
; Out:   none
; Uses:  D1
; Apple: Toolbox/WindowMgr/WindowMgr.a:1734-1740
; Name:  ours, @1 in CancelActivate, WindowMgr.a:1733
;---------------------------------------------------------------------------------------------------
CancelOneEvent:
        MOVE.L    (A0),D1
        EOR.L     D0,D1
        AND.L     Lo3Bytes,D1                   ; the flag in the high byte does not count
        BNE.S     CancelOneEvent.exit           ; a different window
        BSET      #7,(A0)
CancelOneEvent.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CloseWindow                                                                               $00FB6E
;
; PROCEDURE CloseWindow (theWindow: WindowPtr). Removes a window from the screen and from the window
; list, and disposes of all its data, but not of the window record. If it was the front window, the
; next visible window becomes the active one.
;
; In:    4(SP).L  the window
; Out:   none. The routine removes the argument. If the window was the current port, WMgrPort is the
;        current port after the call.
; Uses:  D0-D2, A0, A1, and what the window and control definition functions, the routine in
;        DeskHook, ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:1750-1910
;---------------------------------------------------------------------------------------------------
CloseWindow:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $10(SP),A3                    ; the window
        BSR.W     SetWPort                      ; D4 = the current port
        BSR.S     CancelActivate                ; no more activate events for it
        SUBQ.W    #4,SP                         ; the front window stays on the stack until $00FBE0
        _FrontWindow
        ; A visible window shows during this call, thus KillControls erases each control on the
        ; screen. A patch of Apple hides the window first (WindowMgrPatches.a:398-404).
        MOVE.L    A3,-(SP)
        _KillControls                           ; dispose of its controls
        MOVEQ     #wDisposeMsg,D0               ; the definition function disposes of its data
        BSR.W     CallWindow
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)                         ; FALSE = hide
        _ShowHide
        MOVE.L    A3,-(SP)
        ; Give the window the default color table. SetWinColor then removes the auxiliary record of
        ; the window.
        CLR.L     -(SP)                         ; space for the record
        CLR.B     -(SP)                         ; space for the Boolean
        CLR.L     -(SP)                         ; no window: the default record
        PEA       6(SP)
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the Boolean
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    awCTable(A0),-(SP)
        _SetWinColor
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow                  ; out of the window list
        MOVEA.L   wTitleHandle(A3),A0
        _DisposHandle
        MOVE.L    structRgn(A3),-(SP)
        _DisposRgn
        MOVE.L    contRgn(A3),-(SP)
        _DisposRgn
        MOVE.L    updateRgn(A3),-(SP)
        _DisposRgn
        MOVE.L    A3,-(SP)
        TST.W     portBits+rowBytes(A3)         ; bit 15 = 1: a color port
        BPL.S     CloseWindow.Old               ; a port of the old type
        DC.W      $AA02                         ; _CloseCPort: visRgn, clipRgn and the parts of a color port
        BRA.S     CloseWindow.Dunn
CloseWindow.Old:
        _ClosePort                              ; visRgn and clipRgn
CloseWindow.Dunn:
        MOVE.L    windowPic(A3),D0              ; the port is closed
        BEQ.S     CloseWindow.front             ; no picture
        MOVE.L    D0,-(SP)
        _KillPicture
CloseWindow.front:
        CMPA.L    (SP)+,A3                      ; was it the front window?
        BNE.S     CloseWindow.port              ; no
        MOVE.W    windowKind(A3),CurDeKind      ; CheckActivate compares it with the new window
        SUBQ.W    #4,SP
        _FrontWindow                            ; the new front window
        BSR.W     DoActivate                    ; make it active
CloseWindow.port:
        CMPA.L    D4,A3                         ; was the window the current port?
        BEQ.S     StdExitOne                    ; yes: that port is not there
        BSR.W     RestorePort
StdExitOne:
        ; An end for 4 bytes of arguments that BeginUpdate also uses (StdExitOne in Apple's source).
        MOVEM.L   (SP)+,D3-D4/A3
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; MakeDeactive                                                                              $00FC02
;
; Removes the highlight from a window and makes a deactivate event for it. If a deactivate event
; waits for a different window, that event stays. In this condition the program does not get an
; event for this window.
;
; In:    D0.L  the window
; Out:   D0.L  the window
; Uses:  D1, D2, A0, A1, and what the window definition function and ResErrProc change, but not D0
; Apple: Toolbox/WindowMgr/WindowMgr.a:1915-1932
; Name:  Apple, WindowMgr.a:1915
;---------------------------------------------------------------------------------------------------
MakeDeactive:
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        CLR.W     -(SP)                         ; FALSE = no highlight
        _HiliteWindow
        MOVE.L    (SP)+,D0
        TST.L     CurDeactive
        BGT.S     MakeDeactive.exit             ; positive: an event waits
        MOVEA.L   D0,A0
        MOVE.W    windowKind(A0),CurDeKind      ; CheckActivate compares it with the new window
        MOVE.L    D0,CurDeactive
MakeDeactive.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DisposeWindow                                                                             $00FC20
;
; PROCEDURE DisposeWindow (theWindow: WindowPtr). Closes a window and disposes of its record. Use it
; only if NewWindow allocated the record.
;
; In:    4(SP).L  the window
; Out:   none. The routine removes the argument.
; Uses:  D0-D2, A0, A1, and what the window and control definition functions, the routine in
;        DeskHook, ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:1941-1948
;---------------------------------------------------------------------------------------------------
DisposeWindow:
        MOVE.L    4(SP),-(SP)
        _CloseWindow
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVEA.L   (SP)+,A0                      ; the window
        _DisposPtr
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; ShowWindow                                                                                $00FC2E
;
; PROCEDURE ShowWindow (theWindow: WindowPtr). Makes a window visible. If all windows in front of it
; are hidden, it becomes the front window, thus the routine also selects it. A window that is
; visible before the call does not change.
;
; The window list must not be empty: the first test reads the record before the first test for 0.
;
; In:    4(SP).L  the window
; Out:   none. ShowHide removes the argument.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:1958-1991
;---------------------------------------------------------------------------------------------------
ShowWindow:
        MOVEA.L   WindowList,A0
ShowWindow.SFLoop:
        TST.B     wVisible(A0)                  ; the next window
        BNE.S     ShowWindow.JustShowIt         ; this window or one in front of it is visible: only show
        CMPA.L    4(SP),A0                      ; is it this window?
        BEQ.S     ShowWindow.ShowSelect         ; yes: it becomes the front window
        MOVEA.L   nextWindow(A0),A0
        MOVE.L    A0,D0
        BNE.S     ShowWindow.SFLoop
        ; The argument for this routine is in the correct position for ShowHide. ShowHide keeps A1,
        ; and the return address is there.
ShowWindow.JustShowIt:
        MOVEA.L   (SP)+,A1
        MOVE.B    #1,-(SP)                      ; TRUE = show
        _ShowHide
        JMP       (A1)
ShowWindow.ShowSelect:
        MOVE.L    A0,-(SP)
        _SelectWindow
        BRA.S     ShowWindow.JustShowIt

;---------------------------------------------------------------------------------------------------
; HideWindow                                                                                $00FC56
;
; PROCEDURE HideWindow (theWindow: WindowPtr). Hides a window. If it was the front window, the next
; visible window becomes the active one.
;
; In:    4(SP).L  the window
; Out:   none. The routine removes the argument.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2001-2035
;---------------------------------------------------------------------------------------------------
HideWindow:
        SUBQ.W    #4,SP
        _FrontWindow                            ; stays on the stack for the compare below
        MOVE.L    8(SP),-(SP)                   ; the window
        CLR.W     -(SP)                         ; FALSE = hide
        _ShowHide
        MOVE.L    (SP)+,D0
        CMP.L     4(SP),D0                      ; was it the front window?
        BNE.S     HideWindow.DoneHide1          ; no
        BSR.S     MakeDeactive                  ; a deactivate event for it
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP),CurActivate              ; an activate event for the new front window
        BEQ.S     HideWindow.DoneH2             ; no visible window stays
        _SelectWindow                           ; it uses the result of _FrontWindow
HideWindow.DoneHide1:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
HideWindow.DoneH2:
        ADDQ.W    #4,SP                         ; no visible window
        BRA.S     HideWindow.DoneHide1

;---------------------------------------------------------------------------------------------------
; GetWRefCon                                                                                $00FC80
;
; FUNCTION GetWRefCon (theWindow: WindowPtr): LONGINT. Gives the value that the program keeps in the
; window record. GetWindowPic also uses this code.
;
; In:    4(SP).L  the window
; Out:   8(SP).L  the value. The routine removes the argument.
; Uses:  D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2043-2052
;---------------------------------------------------------------------------------------------------
GetWRefCon:
        MOVE.W    #wRefCon,D1                   ; the offset of the field
GetWCommon:
        ; D1 = the offset of a longword in the window record.
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVEA.L   (SP)+,A1                      ; the window
        MOVE.L    0(A1,D1.W),(SP)               ; the function result
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetWRefCon                                                                                $00FC8E
;
; PROCEDURE SetWRefCon (theWindow: WindowPtr, data: LONGINT). Puts a value for the use of the
; program into the window record. SetWindowPic also uses this code.
;
; In:    8(SP).L  the window
;        4(SP).L  the value
; Out:   none. The routine removes the arguments.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2060-2071
;---------------------------------------------------------------------------------------------------
SetWRefCon:
        MOVE.W    #wRefCon,D1                   ; the offset of the field
SetWCommon:
        ; D1 = the offset of a longword in the window record.
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    (SP)+,D0                      ; the value
        MOVEA.L   (SP)+,A1                      ; the window
        MOVE.L    D0,0(A1,D1.W)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetWindowPic                                                                              $00FC9E
;
; PROCEDURE SetWindowPic (theWindow: WindowPtr, pic: PicHandle). Gives a picture to a window.
; CheckUpdate then draws the window with this picture, and the program gets no update events for it.
;
; In:    8(SP).L  the window
;        4(SP).L  the picture, or 0
; Out:   none. SetWCommon removes the arguments.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2078-2083
;---------------------------------------------------------------------------------------------------
SetWindowPic:
        MOVE.W    #windowPic,D1
        BRA.S     SetWCommon

;---------------------------------------------------------------------------------------------------
; GetWindowPic                                                                              $00FCA4
;
; FUNCTION GetWindowPic (theWindow: WindowPtr): PicHandle. Gives the picture from SetWindowPic.
;
; In:    4(SP).L  the window
; Out:   8(SP).L  the picture, or 0. GetWCommon removes the argument.
; Uses:  D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2091-2096
;---------------------------------------------------------------------------------------------------
GetWindowPic:
        MOVE.W    #windowPic,D1
        BRA.S     GetWCommon

;---------------------------------------------------------------------------------------------------
; GetWTitle                                                                                 $00FCAA
;
; PROCEDURE GetWTitle (theWindow: WindowPtr, VAR title: Str255). Copies the title of a window. The
; window must have a title handle: the code does not examine if it is 0, and SetWTitle does. The
; source of 1994 gives an empty title (WindowMgr.a:2109-2122).
;
; In:    8(SP).L  the window
;        4(SP).L  the address for the title
; Out:   the title in the memory of the caller. The routine removes the arguments.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2105-2126
;---------------------------------------------------------------------------------------------------
GetWTitle:
        MOVEM.L   (SP)+,D1/A0-A1                ; D1 = return address, A0 = result, A1 = window
        MOVEA.L   wTitleHandle(A1),A1
        MOVEA.L   (A1),A1
        MOVEQ     #0,D0
        MOVE.B    (A1),D0
GetWTitle.copy:
        MOVE.B    (A1)+,(A0)+                   ; the length byte, then the text
        DBF       D0,GetWTitle.copy
        MOVEA.L   D1,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetWTitle                                                                                 $00FCC2
;
; PROCEDURE SetWTitle (theWindow: WindowPtr, title: Str255). Changes the title of a window and draws
; its frame again. If the new title does not change the shape of the window, it draws only the
; frame. If the shape changes, it also paints the windows behind it.
;
; In:    8(SP).L  the window
;        4(SP).L  the new title
; Out:   none. TwoParmExit_WMGR removes the arguments.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2134-2214
;---------------------------------------------------------------------------------------------------
SetWTitle:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.L    $18(SP),D5                    ; the new title
        MOVEA.L   $1C(SP),A3                    ; the window
        BSR.W     SetWPort                      ; D4 = the current port
        MOVEA.L   structRgn(A3),A0
        _HandToHand                             ; D3 = a copy of the shape before the change
        MOVE.L    A0,D3
        MOVE.L    wTitleHandle(A3),D0
        BEQ.S     SetWTitle.exit                ; the window has no title handle: no change
        MOVE.L    D0,-(SP)
        MOVE.L    D5,-(SP)
        _SetString
        SUBQ.W    #2,SP
        MOVE.L    D5,-(SP)
        _StringWidth
        MOVE.W    (SP)+,wTitleWidth(A3)         ; in the font of WMgrPort
        BSR.W     CallWCalc                     ; calculate structRgn and contRgn again
        CLR.W     -(SP)
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _EqualRgn
        MOVE.W    (SP)+,D0
        BEQ.S     SetWTitle.shape               ; the shape changed
        BSR.S     RemoveContent                 ; the content stays: only the frame
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne
        BRA.S     SetWTitle.exit
        ; The area to paint = the two shapes together, without the content.
SetWTitle.shape:
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn
        BSR.S     RemoveContent
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintBehind
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _CalcVBehind
SetWTitle.exit:
        MOVE.L    D3,-(SP)                      ; the copy
        _DisposRgn
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D5/A2-A3
GoTwoParm:
        BRA.W     TwoParmExit_WMGR

;---------------------------------------------------------------------------------------------------
; RemoveContent                                                                             $00FD34
;
; Subtracts the content of a window from a region. SetWTitle uses it to paint only the frame.
;
; In:    A3.L  the window
;        D3.L  the region
; Out:   the region in D3
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2222-2228
; Name:  Apple, WindowMgr.a:2222
;---------------------------------------------------------------------------------------------------
RemoveContent:
        MOVE.L    D3,-(SP)
        MOVE.L    contRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _DiffRgn
        RTS

;---------------------------------------------------------------------------------------------------
; DeltaPoint                                                                                $00FD40
;
; Subtracts two points: point 1 - point 2. The arguments are in the order of a Pascal function, thus
; the result can stay on the stack as an argument of the next call.
;
; In:    8(SP).L  point 1
;        4(SP).L  point 2
; Out:   $C(SP).L  the difference. The routine removes the arguments.
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:2237-2248
;---------------------------------------------------------------------------------------------------
DeltaPoint:
        MOVE.W    8(SP),D0                      ; vertical
        SUB.W     4(SP),D0
        MOVE.W    D0,$C(SP)
        MOVE.W    $A(SP),D0                     ; horizontal
        SUB.W     6(SP),D0
        MOVE.W    D0,$E(SP)
        BRA.S     GoTwoParm                     ; a short branch to the long branch to TwoParmExit_WMGR

;---------------------------------------------------------------------------------------------------
; MoveGuts                                                                                  $00FD5A
;
; Moves the data of a window to a new position on the screen: its 3 regions and its port. It does
; not paint. MoveWindow and ZoomWindow use it. The regions are in global coordinates, thus they move
; by the distance. The local coordinates of the window stay the same, because the bounds of its
; BitMap or PixMap move by the opposite distance.
;
; The code first makes space for the results on the stack and then calls DeltaPoint 2 times. Each
; result is the argument of the next call.
;
; In:    A3.L  the window
;        A4.L  its structRgn
;        D0.L  the new top left corner of the content, in global coordinates
; Out:   D3.L  the distance: new position - previous position
; Uses:  D0, D1, D3, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2254-2289
; Name:  Apple, WindowMgr.a:2254
;---------------------------------------------------------------------------------------------------
MoveGuts:
        MOVE.L    A4,-(SP)                      ; for the first _OfsetRgn
        SUBQ.W    #4,SP                         ; space for the distance
        MOVE.L    D0,-(SP)
        SUBQ.W    #4,SP                         ; space for the current position
        MOVE.L    portRect(A3),-(SP)            ; top left, local
        MOVEA.L   A3,A0
        BSR.W     WMGR                          ; A0 = the BitMap or the PixMap
        MOVE.L    bounds(A0),-(SP)
        BSR.S     DeltaPoint                    ; portRect - bounds = the current position, global
        BSR.S     DeltaPoint                    ; new position - current position
        MOVE.L    (SP),D3
        _OfsetRgn
        MOVE.L    contRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
        MOVE.L    updateRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn
        MOVEA.L   A3,A0
        BSR.W     WMGR                          ; the same again, because _OfsetRgn changed A0
        PEA       bounds(A0)
        MOVE.L    D3,-(SP)
        BSR.W     NegWords                      ; change the sign of the distance on the stack
        _OffsetRect
        RTS

;---------------------------------------------------------------------------------------------------
; MoveWindow                                                                                $00FD9C
;
; Moves a window to a new position on the screen. Its size does not change. The routine copies the
; pixels that show on the screen, but not those that go to a screen with different colors. Thus the
; application draws these and the parts that did not show. With the front flag, the window also
; moves to the front.
;
; In:    4(SP).B  front flag: not 0 = move the window to the front
;        6(SP).L  new position of the top left corner of the content, global coordinates
;        $A(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2299-2435
;---------------------------------------------------------------------------------------------------
MoveWindow:
        ; Step 1: find the part of the window that shows on the screen. Keep it in D5.
        MOVEM.L   D3-D6/A3-A4,-(SP)
        BSR.W     SetWPort                      ; D4 = the port of the caller
        MOVEA.L   $22(SP),A3                    ; the window
        BSR.W     ClipGAbove                    ; clip to GrayRgn without the windows above this one
        BSR.W     GetNewRgn
        MOVE.L    (SP)+,D5
        MOVEA.L   structRgn(A3),A4              ; A4 = the structRgn: frame and content
        MOVE.L    A4,-(SP)
        MOVEA.L   WMgrPort,A0
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    D5,-(SP)
        _SectRgn                                ; D5 = the part of the window that shows
        ; Step 2: keep a copy of the previous structRgn in D6, and then move the regions of the
        ; window.
        MOVEA.L   A4,A0                         ; A0 = the handle to copy
        _HandToHand
        MOVE.L    A0,D6
        MOVE.L    $1E(SP),D0                    ; new top left corner
        BSR.S     MoveGuts                      ; move structRgn, contRgn, updateRgn and the port. D3 = the distance
        BSR.W     SmartMove                     ; remove from D5 the parts that go to a screen with different colors
        MOVE.L    D5,-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn                               ; D5 = the new position of the pixels
        TST.B     $1C(SP)                       ; does the window come to the front?
        BEQ.S     MoveWindow.NoBTF0             ; no: the windows above it stay above it
        MOVE.L    GrayRgn,-(SP)                 ; yes: the windows above it do not clip the copy
        _SetClip
        ; Step 3: copy the pixels in the screen. D5 is the mask: only the pixels that showed go to
        ; the new position.
MoveWindow.NoBTF0:
        MOVEA.L   WMgrPort,A0
        PEA       portBits(A0)
        MOVE.L    (SP),-(SP)                    ; the screen is the source and the destination
        MOVEA.L   D6,A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)                   ; from the box of the previous structRgn
        MOVEA.L   (A4),A0
        PEA       rgnBBox(A0)                   ; to the box of the new one
        CLR.W     -(SP)                         ; mode srcCopy
        MOVE.L    D5,-(SP)
        _CopyBits
        ; Step 4: repair the screen. First the windows behind draw the area that this window left.
        ; Then the window draws the parts that the copy did not supply.
        MOVE.L    A4,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn                                ; D5 = new structRgn without the copied pixels
        MOVE.L    nextWindow(A3),-(SP)
        MOVE.L    D6,-(SP)
        _PaintBehind                            ; the windows behind draw the previous area
        TST.B     $1C(SP)                       ; front flag
        BEQ.S     MoveWindow.paint              ; not to the front
        MOVE.L    A3,-(SP)
        ST        DragFlag                      ; tell BringToFront not to paint: PaintOne does it below
        BSR.W     SelWin1                       ; select the window
MoveWindow.paint:
        MOVE.L    A3,-(SP)
        MOVE.L    D5,-(SP)
        _PaintOne                               ; draw the parts that have no pixels
        ; Step 5: the visRgns change only in the previous and the new area together.
        MOVE.L    D6,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    D6,-(SP)
        _UnionRgn                               ; D6 = previous area + new area
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        _CalcVBehind                            ; new visRgns from this window to the back
        MOVE.L    D5,-(SP)
        _DisposRgn
        MOVE.L    D6,-(SP)
        _DisposRgn
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D6/A3-A4
        BRA.W     TenBytExit                    ; remove 10 bytes of arguments

;---------------------------------------------------------------------------------------------------
; SmartMove                                                                                 $00FE4C
;
; Finds the part of a window that MoveWindow can copy on the screens. The colors of two screens can
; have different numbers. If a part goes from one screen to a screen with a different color table, a
; copy of its pixels gives wrong colors. The routine removes such parts from the region, and the
; window draws them again.
;
; It compares each pair of active screens. Color tables with the same seed have the same colors.
;
; In:    D5.L  region: the part of the window that shows, at its old position
;        D3.L  the distance of the movement
; Out:   D5.L  the region, only with the parts that a copy can move
; Uses:  D0-D2, A0, A1
; Name:  Apple, WindowMgr.a:2443
; Apple: Toolbox/WindowMgr/WindowMgr.a:2441-2564
;---------------------------------------------------------------------------------------------------
SmartMove:
        MOVEM.L   D5-D7/A2-A4,-(SP)
        SUBQ.W    #8,SP                         ; space for a rectangle
        MOVEA.L   SP,A2                         ; A2 = the rectangle
        SUBQ.W    #8,SP                         ; space for 2 regions
        _NewRgn
        MOVE.L    (SP)+,D7                      ; D7 = the part of the window on the first screen
        _NewRgn
        MOVE.L    (SP)+,D6                      ; D6 = a work region
        MOVEA.L   DeviceList,A4                 ; A4 = the screen that the pixels come from
SmartMove.NxtDev1:
        MOVEA.L   (A4),A0
        TST.W     gdFlags(A0)                   ; is it active?
        BPL.W     SmartMove.SkipDev1            ; no
        MOVE.L    D7,-(SP)
        PEA       gdRect(A0)
        _RectRgn
        MOVE.L    D5,-(SP)                      ; the part of the window on this screen
        MOVE.L    D7,-(SP)
        MOVE.L    D7,-(SP)
        _SectRgn
        CLR.B     -(SP)
        MOVE.L    D7,-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.W     SmartMove.SkipDev1            ; no part of the window is there
        MOVEA.L   DeviceList,A3                 ; A3 = the screen that the pixels go to
SmartMove.NxtDev2:
        MOVEA.L   (A3),A0
        TST.W     gdFlags(A0)                   ; is it active?
        BPL.S     SmartMove.SkipDev2            ; no
        CMPA.L    A3,A4
        BEQ.S     SmartMove.SkipDev2            ; the same screen: the copy is good
        ; Compare the seeds of the 2 color tables.
        MOVEA.L   (A4),A1
        MOVEA.L   gdPMap(A1),A1
        MOVEA.L   (A1),A1
        MOVEA.L   pmTable(A1),A1
        MOVEA.L   (A1),A1
        MOVE.L    ctSeed(A1),D0                 ; D0 = the seed of the first screen
        MOVEA.L   gdPMap(A0),A1
        MOVEA.L   (A1),A1
        MOVEA.L   pmTable(A1),A1
        MOVEA.L   (A1),A1
        CMP.L     ctSeed(A1),D0
        BEQ.S     SmartMove.SkipDev2            ; the same colors: the copy is good
        ; Different colors. Move the rectangle of the second screen back by the distance. The part
        ; of the window in it goes to the second screen: remove this part.
        LEA       gdRect(A0),A0
        MOVEA.L   A2,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
        MOVE.L    A2,-(SP)
        MOVE.L    D3,-(SP)
        BSR.W     NegWords                      ; the distance in the other direction
        _OffsetRect
        MOVE.L    D6,-(SP)
        MOVE.L    A2,-(SP)
        _RectRgn
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        _SectRgn                                ; D6 = the part that goes from the first screen to the second
        CLR.B     -(SP)
        MOVE.L    D6,-(SP)
        _EmptyRgn
        TST.B     (SP)+
        BNE.S     SmartMove.SkipDev2            ; no such part
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn                                ; D5 = without this part
SmartMove.SkipDev2:
        MOVEA.L   (A3),A0
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A3
        BNE.S     SmartMove.NxtDev2             ; one more screen
SmartMove.SkipDev1:
        MOVEA.L   (A4),A0
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A4
        BNE.W     SmartMove.NxtDev1             ; one more screen
        MOVE.L    D6,-(SP)
        _DisposRgn
        MOVE.L    D7,-(SP)
        _DisposRgn
        ADDQ.W    #8,SP                         ; remove the rectangle
        MOVEM.L   (SP)+,D5-D7/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; GETWVARIANT                                                                               $00FF12
;
; FUNCTION GetWVariant (theWindow: WindowPtr): INTEGER. Gives the variation code of a window: the
; low 4 bits of the procID of NewWindow. A program must use this trap, because the place of the code
; is different in 32-bit mode.
;
; In:    4(SP).L  the window
; Out:   8(SP).W  the variation code. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2567-2606
;---------------------------------------------------------------------------------------------------
GETWVARIANT:
        MOVEA.L   4(SP),A1
        TST.B     MMU32bit                      ; 32-bit addresses?
        BEQ.S     GETWVARIANT.code24            ; no
        SUBQ.W    #6,SP                         ; space for the record and the Boolean
        MOVE.L    A1,-(SP)
        PEA       6(SP)
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the Boolean
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        CLR.W     D0
        MOVE.B    awFlags(A0),D0                ; NewWindow puts the code there
        BRA.S     GETWVARIANT.result
GETWVARIANT.code24:
        CLR.W     D0
        MOVE.B    windowDef(A1),D0              ; the high byte of the handle
        ANDI.W    #$F,D0
GETWVARIANT.result:
        MOVE.W    D0,8(SP)
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #4,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallWindow                                                                                $00FF48
;
; Calls the window definition routine (WDEF) of a window. The WDEF knows the shape of the window: it
; draws the frame, finds the part below the mouse, and calculates the regions. If the Memory Manager
; purged the WDEF, the routine loads it again.
;
; There is no test for a WDEF that does not come back from the disk. The code then jumps to address
; 0.
;
; In:    A3.L  the window
;        D0.W  message for the WDEF: 0 = draw, 1 = hit test, 2 = calculate regions, 3 = new, 4 =
;              dispose, 5 = grow, 6 = draw the grow icon
;        D3.L  parameter for the WDEF
; Out:   D0.L  result of the WDEF
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Name:  Apple, WindowMgr.a:2612
; Apple: Toolbox/WindowMgr/WindowMgr.a:2609-2663
;---------------------------------------------------------------------------------------------------
CallWindow:
        CLR.L     -(SP)                         ; space for the result
        SUBQ.W    #2,SP                         ; space for the variation code
        MOVE.L    A3,-(SP)                      ; the window
        MOVE.W    D0,-(SP)                      ; the message
        MOVE.L    D3,-(SP)                      ; the parameter
        SUBQ.W    #2,SP                         ; space for the result of GetWVariant
        MOVE.L    A3,-(SP)
        _GetWVariant
        MOVE.W    (SP)+,$A(SP)                  ; the variation code goes into its place, below the result of the WDEF
        MOVEA.L   windowDef(A3),A0
        TST.L     (A0)                          ; is the WDEF in memory?
        BNE.S     CallWindow.inMemory           ; yes
        MOVE.L    A0,D0
        _StripAddress                           ; the handle without the variation code
        MOVE.L    D0,-(SP)
        _LoadResource
CallWindow.inMemory:
        _HLock
        MOVEA.L   (A0),A0
        JSR       (A0)                          ; the WDEF removes its arguments
        MOVEA.L   windowDef(A3),A0
        _HUnlock                                ; also if the caller had a lock on the WDEF
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CallDWindow                                                                               $00FF7C
;
; Tells the window definition routine to draw the full frame of a window.
;
; Name:  Apple, WindowMgr.a:2669
; In:    A3.L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2669-2678
;---------------------------------------------------------------------------------------------------
CallDWindow:
        MOVEM.L   D3,-(SP)
        MOVEQ     #0,D3                         ; parameter 0 = all of the frame
        MOVEQ     #0,D0                         ; message 0 = draw
        BSR.S     CallWindow
        MOVE.L    (SP)+,D3
        RTS

;---------------------------------------------------------------------------------------------------
; CallWCalc                                                                                 $00FF8A
;
; Tells the window definition routine to calculate the structRgn and the contRgn of a window. A
; hidden window gets empty regions, and its WDEF gets no call.
;
; Name:  Apple, WindowMgr.a:2686
; In:    A3.L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2686-2719
;---------------------------------------------------------------------------------------------------
CallWCalc:
        MOVEQ     #2,D0                         ; message 2 = calculate the regions
        TST.B     wVisible(A3)
        BEQ.S     CallWCalc.hidden              ; the window does not show
        ; A color port has a handle to a pixel map where a usual port has its bitmap. The routine
        ; puts the bounds of the pixel map into the port for the time of the call. Thus a WDEF finds
        ; them at the same position in the 2 types of port.
        LEA       portBits+bounds(A3),A1        ; the bounds of the port
        MOVE.L    (A1)+,-(SP)                   ; save the 8 bytes
        MOVE.L    (A1)+,-(SP)
        TST.W     portVersion(A3)               ; the high bit is set only in a color port
        BPL.S     CallWCalc.call                ; a usual port
        MOVEA.L   portBits(A3),A0               ; handle to the pixel map
        MOVEA.L   (A0),A0
        MOVE.L    bounds+botRight(A0),-(A1)     ; from the end to the start: A1 is after the bounds
        MOVE.L    bounds(A0),-(A1)
CallWCalc.call:
        BSR.S     CallWindow
        MOVE.L    (SP)+,portBits+bounds+botRight(A3) ; put back the 8 bytes
        MOVE.L    (SP)+,portBits+bounds(A3)
        RTS
CallWCalc.hidden:
        MOVE.L    structRgn(A3),-(SP)
        _SetEmptyRgn
        MOVE.L    contRgn(A3),-(SP)
        _SetEmptyRgn
        MOVE.L    visRgn(A3),-(SP)
        _SetEmptyRgn
        RTS

;---------------------------------------------------------------------------------------------------
; HiliteWindow                                                                              $00FFCE
;
; Draws a window as active or as not active. If the window has this state before the call, the
; routine does not draw. The routine only changes the look: it makes no activate event.
;
; In:    4(SP).B  bit 0: 1 = active, 0 = not active
;        6(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2728-2753
;---------------------------------------------------------------------------------------------------
HiliteWindow:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVEA.L   $16(SP),A3                    ; the window
        MOVE.B    $14(SP),D3                    ; the new state
        BSR.W     SetWPort                      ; D4 = the port of the caller
        MOVE.B    wHilited(A3),D0
        EOR.W     D3,D0                         ; bit 0 = 1 if the state changes
        LSR.W     #1,D0                         ; move bit 0 into the carry
        BCC.S     HiliteWindow.SWDone           ; no change
        MOVE.B    D3,wHilited(A3)
        BSR.S     ClipVStruct                   ; clip to the part of the window that shows
        BSR.S     CallDWindow                   ; draw the frame in the new state
HiliteWindow.SWDone:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        BRA.W     SixBytExit_WMGR               ; remove 6 bytes of arguments

;---------------------------------------------------------------------------------------------------
; ClipVStruct                                                                               $00FFFC
;
; Sets the clipRgn of the current port to the part of a window that is in GrayRgn and that no other
; window hides.
;
; Name:  Apple, WindowMgr.a:2760
; In:    A3.L  the window
;        WMgrPort is the current port
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2760-2768
;---------------------------------------------------------------------------------------------------
ClipVStruct:
        MOVE.L    structRgn(A3),-(SP)           ; start with all of the window
ClipCommon:
        _SetClip
        MOVE.L    A3,-(SP)
        _ClipAbove                              ; remove each window above this one
        RTS

;---------------------------------------------------------------------------------------------------
; ClipGAbove                                                                                $010008
;
; Sets the clipRgn of the current port to GrayRgn without the windows above a given window. The
; clipRgn can thus be larger than the window: an outline or a moved window can go there.
;
; Name:  Apple, WindowMgr.a:2770
; In:    A3.L  the window
;        WMgrPort is the current port
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:2770-2772
;---------------------------------------------------------------------------------------------------
ClipGAbove:
        MOVE.L    GrayRgn,-(SP)                 ; start with all of GrayRgn
        BRA.S     ClipCommon

;---------------------------------------------------------------------------------------------------
; SizeWindow                                                                                $01000E
;
; Changes the size of a window and draws it again. The top left corner stays. If width and height
; are 0, the routine stops. GrowWindow has this result for 'no change', but because of its fault it
; usually gives the old size. The routine then draws the frame again.
;
; In:    4(SP).B  update flag: not 0 = put the new area of the content into the updateRgn
;        6(SP).W  new height
;        8(SP).W  new width
;        $A(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2784-2823
;---------------------------------------------------------------------------------------------------
SizeWindow:
        MOVEM.L   D3-D4/A3-A4,-(SP)
        MOVE.L    $16(SP),D3                    ; height and width in one long
        BEQ.S     SizeWindow.SizeDone           ; width and height are 0: no new size
        MOVEA.L   $1A(SP),A3
        MOVE.W    $16(SP),D4                    ; D4.W = height, D3.W = width
        LEA       portRect(A3),A4
        ADD.W     (A4)+,D4                      ; bottom = top + height
        ADD.W     (A4)+,D3                      ; right = left + width
        MOVE.W    D4,(A4)+
        MOVE.W    D3,(A4)+
        TST.B     wVisible(A3)
        BEQ.S     SizeWindow.SizeDone           ; a hidden window: stop
        BSR.W     SetWPort
        MOVE.L    A3,-(SP)
        _SaveOld                                ; keep the previous regions for DrawNew
        MOVE.B    $14(SP),D3                    ; the update flag for SizeGuts
        BSR.S     SizeGuts                      ; calculate, draw, and go back to the port of the caller
SizeWindow.SizeDone:
        MOVEM.L   (SP)+,D3-D4/A3-A4
TenBytExit:
        ; The end of routines with 10 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SizeGuts                                                                                  $01004C
;
; Draws a window after its size changed. SizeWindow and ZoomWindow use it after they save the
; previous regions with SaveOld.
;
; Name:  Apple, WindowMgr.a:2831
; In:    A3.L  the window
;        D3.B  update flag for DrawNew
;        D4.L  the port of the caller, from SetWPort
; Out:   none. The current port is again the port of the caller.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2831-2848
;---------------------------------------------------------------------------------------------------
SizeGuts:
        BSR.W     CallWCalc                     ; new structRgn and contRgn
        BSR.S     ClipVStruct
        BSR.W     CallDWindow                   ; draw the frame
        MOVE.L    A3,-(SP)
        MOVE.B    D3,-(SP)
        _DrawNew                                ; compare with the previous regions, and draw the area that changed
        BSR.W     RestorePort
        RTS

;---------------------------------------------------------------------------------------------------
; ZoomWindow                                                                                $010062
;
; Changes a window between the 2 sizes of the zoom box (userState and stdState). The user state is
; the size that the user made, and the standard state is the large size. The window data handle has
; the 2 rectangles.
;
; The routine does not make sure that the window has this data. It is correct only for a window with
; a zoom box. The last step uses the current port. Thus the caller must make the window the current
; port first.
;
; In:    4(SP).B  front flag: not 0 = move the window to the front
;        6(SP).W  inZoomIn = go to the user state, other value = go to the standard state
;        8(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2863-2920
;---------------------------------------------------------------------------------------------------
ZoomWindow:
        MOVEM.L   D3-D6/A2-A4,-(SP)
        BSR.W     SetWPort                      ; D4 = the port of the caller
        MOVEA.L   $24(SP),A3                    ; the window
        BSR.W     CallWCalc                     ; calculate the regions again
        MOVE.L    A3,-(SP)
        _SaveOld                                ; keep them for DrawNew
        MOVEA.L   wDataHandle(A3),A2
        MOVEA.L   (A2),A2                       ; A2 = userState, then stdState, each a rectangle in global coordinates
        CMPI.W    #inZoomIn,$22(SP)
        BEQ.S     ZoomWindow.position
        ADDQ.W    #stdState,A2
        ; The window first moves to the new top left corner. Then it gets the new width and height.
ZoomWindow.position:
        MOVEA.L   structRgn(A3),A4              ; A4 = structRgn, for the move
        MOVE.L    (A2)+,D0                      ; the new top left corner
        BSR.W     MoveGuts                      ; the same code as in MoveWindow
        MOVE.W    (A2)+,D0
        MOVE.W    (A2)+,D1
        SUBQ.W    #8,A2                         ; back to the start of the rectangle
        SUB.W     (A2)+,D0                      ; height
        SUB.W     (A2)+,D1                      ; width
        LEA       portRect(A3),A0
        ADD.W     (A0)+,D0                      ; new bottom
        ADD.W     (A0)+,D1                      ; new right
        MOVE.W    D0,(A0)+
        MOVE.W    D1,(A0)+
        MOVEQ     #1,D3                         ; update flag: make an update event for the new area
        BSR.S     SizeGuts
        TST.B     $20(SP)                       ; front flag
        BEQ.S     ZoomWindow.invalidate         ; not to the front
        MOVE.L    A3,-(SP)
        ST        DragFlag                      ; tell BringToFront not to paint
        BSR.W     SelWin1                       ; select the window
        ; All of the content gets an update event, not only the new area.
ZoomWindow.invalidate:
        PEA       portRect(A3)
        _InvalRect
        MOVEM.L   (SP)+,D3-D6/A2-A4
        BRA.W     TwoParmExit_WMGR              ; remove 8 bytes of arguments

;---------------------------------------------------------------------------------------------------
; TrackGoAway                                                                               $0100C8
;
; Tracks the mouse after a click in the close box. The result is 1 if the user releases the button
; in the box. The routine pushes the part code of the close box below the return address, and
; continues in TrackBox.
;
; In:    4(SP).L  mouse position, global coordinates
;        8(SP).L  the window
; Out:   $C(SP).B  1 = the button went up in the box, 0 = not in the box
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routines in DragHook and
;        DeskHook, an FKEY resource, ResErrProc, EjectNotify, the grafProcs of the port and the
;        JGNEFilter procedure change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2932-2945
;---------------------------------------------------------------------------------------------------
TrackGoAway:
        MOVEA.L   (SP)+,A0
        MOVE.W    #inGoAway,-(SP)
        MOVE.L    A0,-(SP)                      ; put back the return address

;---------------------------------------------------------------------------------------------------
; TrackBox                                                                                  $0100D0
;
; Tracks the mouse after a click in the close box or the zoom box. While the mouse is in the box,
; the box shows a mark. The result is 1 if the user releases the button in the box.
;
; In:    4(SP).W  part code from FindWindow: inGoAway, inZoomIn or inZoomOut
;        6(SP).L  mouse position, global coordinates
;        $A(SP).L  the window
; Out:   $E(SP).B  1 = the button went up in the box, 0 = not in the box
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routines in DragHook and
;        DeskHook, an FKEY resource, ResErrProc, EjectNotify, the grafProcs of the port and the
;        JGNEFilter procedure change
; Apple: Toolbox/WindowMgr/WindowMgr.a:2954-3016
;---------------------------------------------------------------------------------------------------
TrackBox:
        LINK.W    A6,#-tbMouse                  ; tbMouse is the last field, thus this is the size of the frame
        MOVEM.L   D3-D6/A3,-(SP)
        BSR.W     SetWPort                      ; D4 = the port of the caller
        LEA       tbPart(A6),A0
        ; FindWindow and the WDEF have different numbers for the same part. The number of FindWindow
        ; is larger by 2.
        MOVE.W    (A0)+,D6                      ; part code
        SUBQ.W    #2,D6                         ; D6 = the part number of the WDEF
        MOVE.L    (A0)+,-tbMouse(A6)            ; the mouse position
        MOVEA.L   (A0)+,A3                      ; the window
        CLR.W     (A0)                          ; result = 0
        MOVEQ     #0,D5                         ; D5 = the part that has the mark: none
        BSR.W     ClipVStruct                   ; draw only in the part of the window that shows
TrackBox.TrackGALoop:
        MOVEQ     #1,D0                         ; message 1 = hit test
        MOVE.L    -tbMouse(A6),D3               ; the mouse position is the parameter
        BSR.W     CallWindow                    ; D0 = the part below the mouse
        CMP.W     D6,D0
        BEQ.S     TrackBox.compare              ; the mouse is in the box
        MOVEQ     #0,D0                         ; all other parts are the same as none
TrackBox.compare:
        CMP.W     D0,D5
        BEQ.S     TrackBox.NextTrkGA            ; no change
        MOVE.W    D0,D5
        BSR.S     EORSymbol                     ; set or remove the mark
TrackBox.NextTrkGA:
        PEA       -tbMouse(A6)
        _GetMouse
        BSR.W     CallDragHook                  ; call the routine in DragHook
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     TrackBox.TrackGALoop          ; the button is down
        TST.W     D5                            ; was the mouse in the box?
        BEQ.S     TrackBox.DoneGA               ; no
        ADDQ.B    #1,tbResult(A6)               ; result = 1
        BSR.S     EORSymbol                     ; remove the mark
TrackBox.DoneGA:
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D6/A3
        UNLK      A6
        BRA.W     TenBytExit                    ; remove 10 bytes of arguments

;---------------------------------------------------------------------------------------------------
; EORSymbol                                                                                 $010134
;
; Tells the window definition routine to invert the mark in the close box or the zoom box. A second
; call removes the mark.
;
; The parameter for the WDEF is a long, but the routine sets only its low word. The high word has
; previous data from D3. The standard WDEF of this ROM reads only the low word.
;
; Name:  Apple, WindowMgr.a:3023
; In:    A3.L  the window
;        D6.W  part number of the WDEF: 4 = close box, 5 or 6 = zoom box
; Out:   none
; Uses:  D0-D3, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3023-3032
;---------------------------------------------------------------------------------------------------
EORSymbol:
        MOVEQ     #0,D0                         ; message 0 = draw
        MOVE.W    D6,D3                         ; only this part
        BSR.W     CallWindow
        RTS

;---------------------------------------------------------------------------------------------------
; SelectWindow                                                                              $01013E
;
; Makes a window the active window. An application calls it after a click in a window that is not in
; front. The routine moves the window to the front, changes the look of the previous and the new
; active window. It also records the activate events for the Event Manager.
;
; In:    4(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3044-3098
;---------------------------------------------------------------------------------------------------
SelectWindow:
        CLR.B     DragFlag                      ; BringToFront must paint the window

;---------------------------------------------------------------------------------------------------
; SelWin1                                                                                   $010142
;
; Does the work of SelectWindow. MoveWindow and ZoomWindow enter here, because they set DragFlag to
; stop the paint step of BringToFront.
;
; Name:  Apple, WindowMgr.a:3052
; In:    4(SP).L  the window
;        DragFlag.B  not 0 = BringToFront does not paint
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3052-3098
;---------------------------------------------------------------------------------------------------
SelWin1:
        SUBQ.W    #4,SP
        _FrontWindow                            ; the previous front window stays on the stack
        MOVE.L    8(SP),-(SP)                   ; the new window
        BSR.S     BTF1                          ; move it to the front
        MOVE.L    (SP)+,D0                      ; the previous front window
        BEQ.S     DoActivate                    ; no window was visible: only activate
        CMP.L     4(SP),D0                      ; was this window in front before?
        BEQ.S     SkipUnHilite                  ; yes: no events
        BSR.W     MakeDeactive                  ; the previous window: draw it as not active, and record a deactivate event

;---------------------------------------------------------------------------------------------------
; DoActivate                                                                                $01015A
;
; Records the activate event for a window and draws the window as active. CloseWindow enters here,
; because the previous window needs no deactivate event. SelWin1 also falls into it.
;
; Name:  Apple, WindowMgr.a:3082
; In:    4(SP).L  the window, 0 = none
; Out:   CurActivate  the window
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3082-3097
;---------------------------------------------------------------------------------------------------
DoActivate:
        MOVE.L    4(SP),D0
        MOVE.L    D0,CurActivate                ; the Event Manager makes an activate event from this
        BEQ.S     DoActivate.NoActivate         ; no window is there
SkipUnHilite:
        MOVE.L    D0,-(SP)
        ST        -(SP)                         ; not 0 = active
        _HiliteWindow
DoActivate.NoActivate:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; BringToFront                                                                              $01016E
;
; Puts a window in front of all other windows and draws the parts that did not show. It does not
; change the active window and makes no events. SelectWindow does that.
;
; In:    4(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function, ResErrProc and the grafProcs of the
;        port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3110-3119
;---------------------------------------------------------------------------------------------------
BringToFront:
        CLR.B     DragFlag                      ; paint the window

;---------------------------------------------------------------------------------------------------
; BTF1                                                                                      $010172
;
; Does the work of BringToFront. SelWin1 enters here, because its callers set DragFlag.
;
; The routine takes the structRgn of the window out of the visRgn of each window above it. Thus it
; does not calculate these visRgns from the start.
;
; Name:  Apple, WindowMgr.a:3121
; In:    4(SP).L  the window
;        DragFlag.B  not 0 = do not paint
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function, ResErrProc and the grafProcs of the
;        port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3121-3219
;---------------------------------------------------------------------------------------------------
BTF1:
        MOVEM.L   D3-D6/A2-A4,-(SP)
        MOVEA.L   $20(SP),A3                    ; the window
        BSR.W     SetWPort
        LEA       WindowList,A2                 ; A2 = address of the list head
        CMPA.L    (A2),A3
        BEQ.S     BTF1.BTFDone                  ; it is the first in the list: stop
        BSR.W     GetNewRgn
        MOVE.L    (SP)+,D3                      ; D3 = the area that hides the window, empty at the start
        MOVEA.L   (A2),A4                       ; start with the front window
        ; For each window above this one: correct its visRgn, and add its structRgn to D3.
BTF1.BTFLoop:
        CMPA.L    A3,A4
        BEQ.S     BTF1.DoneUnion                ; no more windows above it
        TST.B     wVisible(A4)
        BEQ.S     BTF1.NextBTF                  ; a hidden window hides nothing
        MOVEA.L   A4,A0
        BSR.W     WMGR                          ; A0 = the BitMap or the PixMap of the port
        MOVE.L    bounds(A0),D6                 ; top left corner of the bounds
        MOVE.L    visRgn(A4),D5
        ; The visRgn has local coordinates and the structRgn has global ones. The region goes to
        ; global and back.
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        BSR.S     NegWords                      ; change the sign of the offset on the stack
        _OfsetRgn
        MOVE.L    D5,-(SP)
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    D5,-(SP)
        _DiffRgn                                ; the new front window hides this part
        MOVE.L    D5,-(SP)
        MOVE.L    D6,-(SP)
        _OfsetRgn                               ; back to local coordinates
        MOVE.L    structRgn(A4),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _UnionRgn                               ; D3 = D3 + this window
BTF1.NextBTF:
        MOVEA.L   nextWindow(A4),A4
        MOVE.L    A4,D0
        BNE.S     BTF1.BTFLoop
        ; Remove the window from the list and put it at the head.
BTF1.DoneUnion:
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow
        MOVE.L    (A2),nextWindow(A3)           ; the previous front window is behind it
        MOVE.L    A3,(A2)                       ; the head of the list
        TST.B     DragFlag
        BNE.S     BTF1.DontPaint                ; no paint step
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        _SectRgn                                ; only the part that the other windows hid
        MOVE.L    A3,-(SP)
        MOVE.L    D3,-(SP)
        _PaintOne                               ; draw it
BTF1.DontPaint:
        MOVE.L    A3,-(SP)                      ; also if DragFlag is set
        _CalcVis                                ; no window hides it
        MOVE.L    D3,-(SP)
        _DisposRgn
BTF1.BTFDone:
        BSR.W     RestorePort                   ; the window is in front
        MOVEM.L   (SP)+,D3-D6/A2-A4
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; NegWords                                                                                  $010206
;
; Changes the sign of the 2 words of a point on the stack. A change from local to global coordinates
; needs the opposite offset of the port bounds.
;
; Name:  Apple, WindowMgr.a:3225
; In:    4(SP).L  the point
; Out:   4(SP).L  the point with opposite signs. It stays on the stack.
; Uses:  none
; Apple: Toolbox/WindowMgr/WindowMgr.a:3225-3229
;---------------------------------------------------------------------------------------------------
NegWords:
        NEG.W     4(SP)                         ; vertical
        NEG.W     6(SP)                         ; horizontal
        RTS

;---------------------------------------------------------------------------------------------------
; SendBehind                                                                                $010210
;
; Moves a window behind a different window, or behind all windows. If the window was in front, the
; next window that shows becomes the active window.
;
; The routine starts the repair of the screen at the window that was behind this one. This is
; correct if the window moves back. If it moves forward, the routine does not draw the window itself
; and does not correct its visRgn. The book tells the program to call PaintOne and CalcVis for it.
;
; This is a bug: the windows that it goes in front of also keep their visRgn, and they draw on it. A
; patch of Apple calls CalcVBehind from the moved window (WindowMgrPatches.a:1578-1675).
;
; In:    4(SP).L  the window in front of the new position, 0 = put it behind all windows
;        8(SP).L  the window to move
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3243-3359
;---------------------------------------------------------------------------------------------------
SendBehind:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $14(SP),A3                    ; the window to move
        BSR.W     SetWPort
        SUBQ.W    #4,SP
        _FrontWindow
        CMPA.L    (SP)+,A3
        BNE.S     SendBehind.GoSendIt           ; it is not the front window
        ; The active window goes back. Find the next window that shows and make it active.
        MOVEA.L   A3,A0
SendBehind.nextWindow:
        MOVEA.L   nextWindow(A0),A0
        MOVE.L    A0,D0
        BEQ.S     SendBehind.GoSendIt           ; no other window shows
        TST.B     wVisible(A0)
        BEQ.S     SendBehind.nextWindow         ; hidden
        MOVE.L    A0,-(SP)
        _SelectWindow
SendBehind.GoSendIt:
        MOVE.L    A3,-(SP)
        BSR.W     DeleteWindow                  ; the window keeps its pointer to the next window
        MOVE.L    structRgn(A3),D3              ; the area that the window leaves
        MOVE.L    nextWindow(A3),-(SP)          ; the window that was behind it
        MOVE.L    (SP),-(SP)                    ; 2 copies: for CalcVBehind and for PaintBehind
        MOVE.L    A3,-(SP)
        MOVE.L    $1C(SP),-(SP)                 ; the window that is in front of the new position
        BSR.W     InsertWindow                  ; put the window into the list again
        MOVE.L    D3,-(SP)
        _CalcVBehind                            ; new visRgns from that window to the back
        MOVE.L    D3,-(SP)
        _PaintBehind                            ; draw the same windows
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D4/A3
        BRA.W     TwoParmExit_WMGR              ; remove 8 bytes of arguments

;---------------------------------------------------------------------------------------------------
; BeginUpdate                                                                               $010266
;
; Prepares a window for an update event. Until EndUpdate, the visRgn is only the area without
; correct content. Thus the application can draw all of the window, and only these pixels change.
;
; The routine keeps the full visRgn in SaveVisRgn. Only one such region exists, thus 2 calls without
; an EndUpdate destroy the first copy.
;
; In:    4(SP).L  the window
; Out:   SaveVisRgn  the full visRgn, in global coordinates
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:3369-3415
;---------------------------------------------------------------------------------------------------
BeginUpdate:
        MOVEM.L   D3-D4/A3,-(SP)
        MOVEA.L   $10(SP),A3                    ; the window
        MOVEA.L   A3,A0
        BSR.W     WMGR                          ; A0 = the BitMap or the PixMap of the port
        MOVE.L    bounds(A0),D3
        MOVE.L    visRgn(A3),D4
        ; The saved copy has global coordinates. Thus it stays correct if the application calls
        ; SetOrigin before EndUpdate.
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        BSR.S     NegWords                      ; from local to global
        _OfsetRgn
        MOVE.L    D4,-(SP)
        MOVE.L    SaveVisRgn,-(SP)
        _CopyRgn                                ; keep the full visRgn
        MOVE.L    D4,-(SP)
        MOVE.L    updateRgn(A3),-(SP)
        MOVE.L    D4,-(SP)
        _SectRgn                                ; only the part that shows and that has no content
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        _OfsetRgn                               ; back to local coordinates
        MOVE.L    updateRgn(A3),-(SP)
        _SetEmptyRgn                            ; the updateRgn is empty: no more events for this area
        BRA.W     StdExitOne                    ; the same end as CloseWindow: get D3, D4, A3, and remove 4 bytes

;---------------------------------------------------------------------------------------------------
; EndUpdate                                                                                 $0102A6
;
; Ends the update of a window. It puts back the full visRgn that BeginUpdate kept in SaveVisRgn.
;
; The routine pushes the saved region three times at the start. OfsetRgn, CopyRgn and SetEmptyRgn
; then each find their argument on the stack.
;
; In:    4(SP).L  the window
; Out:   SaveVisRgn  empty
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:3423-3459
;---------------------------------------------------------------------------------------------------
EndUpdate:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3                      ; the window
        MOVE.L    SaveVisRgn,-(SP)              ; for SetEmptyRgn
        MOVE.L    (SP),-(SP)                    ; for CopyRgn: the source
        MOVE.L    (SP),-(SP)                    ; for OfsetRgn
        MOVEA.L   A3,A0
        BSR.W     WMGR                          ; A0 = the BitMap or the PixMap of the port
        MOVE.L    bounds(A0),-(SP)
        _OfsetRgn                               ; from global to local, with the current origin
        MOVE.L    visRgn(A3),-(SP)
        _CopyRgn                                ; the window has its full visRgn again
        _SetEmptyRgn                            ; a small region uses less memory
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; FrontWindow                                                                               $0102CE
;
; Gives the first window in the list that shows. It ignores the window in GhostWindow: an
; application can thus hide a window from code that uses the front window.
;
; In:    none
; Out:   4(SP).L  the window, 0 = none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
FrontWindow:
        CLR.L     4(SP)                         ; result = none
        TST.B     WWExist                       ; 0 = the Window Manager has its data
        BNE.S     FrontWindow.done              ; not initialized: none
        MOVEA.L   WindowList,A0                 ; start with the first window
FrontWindow.next:
        MOVE.L    A0,D0
        BEQ.S     FrontWindow.found             ; end of the list
        CMPA.L    GhostWindow,A0                ; GhostWindow?
        BEQ.S     FrontWindow.skip              ; yes: ignore it
        TST.B     wVisible(A0)
        BNE.S     FrontWindow.found             ; this one shows
FrontWindow.skip:
        MOVEA.L   nextWindow(A0),A0
        BRA.S     FrontWindow.next
FrontWindow.found:
        MOVE.L    A0,4(SP)
FrontWindow.done:
        RTS

;---------------------------------------------------------------------------------------------------
; DragWindow                                                                                $0102F8
;
; Moves the outline of a window with the mouse, and then moves the window. The window also moves to
; the front and becomes active. With the Command key down, the window moves but stays behind the
; other windows.
;
; In:    4(SP).L  pointer to the limit rectangle for the mouse, global coordinates
;        8(SP).L  mouse position at the click, global coordinates
;        $C(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routines in DragHook and
;        DeskHook, an FKEY resource, ResErrProc, EjectNotify, the grafProcs of the port and the
;        JGNEFilter procedure change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3472-3590
;---------------------------------------------------------------------------------------------------
DragWindow:
        LINK.W    A6,#-dwKeys                   ; dwKeys is the last field, thus this is the size of the frame
        MOVEM.L   D3-D6/A3-A4,-(SP)
        SUBQ.W    #2,SP
        _WaitMouseUp                            ; is the button down?
        TST.B     (SP)+
        BEQ.W     DragWindow.ExitDrag           ; no: stop, and do not select the window
        ; Make a copy of the limit rectangle. Its top is a minimum of 4 pixels below the menu bar,
        ; thus the point of the title bar below the mouse cannot go above this line. If the
        ; rectangle contains the main screen below the menu bar, less an edge, DragTheRgn uses
        ; GrayRgn and not this copy.
        MOVEA.L   dwBounds(A6),A0               ; the limit rectangle of the caller
        MOVE.W    (A0)+,D0                      ; top
        MOVE.W    MBarHeight,D1
        ADDQ.W    #4,D1                         ; 4 pixels below the menu bar
        CMP.W     D1,D0
        ; This is a bug: the compare has no sign. A negative top is larger than D1 here and stays.
        ; If DragTheRgn then uses this rectangle and not GrayRgn, the user can move the title bar
        ; behind the menu bar.
        BCC.S     DragWindow.SkipDrgPin         ; the caller has a lower limit
        MOVE.W    D1,D0
DragWindow.SkipDrgPin:
        LEA       -dwLimit(A6),A1               ; the copy
        MOVE.W    D0,(A1)+
        MOVE.W    (A0)+,(A1)+                   ; left
        MOVE.L    (A0),(A1)                     ; bottom and right
        MOVE.L    dwStart(A6),D3                ; D3 = mouse position
        MOVEA.L   dwWindow(A6),A3               ; the window
        BSR.W     SetWPort
        MOVE.L    GrayRgn,-(SP)
        _SetClip                                ; the outline can go to all of GrayRgn
        ; Read the keyboard. Bit 7 of byte 6 is key $37, the Command key.
        PEA       -dwKeys(A6)                   ; the key map
        _GetKeys
        MOVE.B    -dwKeys+6(A6),D6              ; negative = Command key down
        BPL.S     DragWindow.outline            ; the key is up
        BSR.W     ClipGAbove                    ; clip the outline, because the window stays behind the windows above it
DragWindow.outline:
        BSR.W     GetNewRgn
        MOVEA.L   (SP),A4                       ; the region stays on the stack: its space receives the result of DragGrayRgn
        MOVE.L    structRgn(A3),-(SP)
        MOVE.L    A4,-(SP)
        _CopyRgn                                ; A4 = a copy of structRgn
        MOVE.L    A4,-(SP)
        MOVE.L    D3,-(SP)
        PEA       -dwLimit(A6)
        MOVE.L    (SP),-(SP)                    ; the same rectangle for limitRect and slopRect
        CLR.W     -(SP)                         ; no axis limit
        CLR.L     -(SP)                         ; no action routine
        _DragGrayRgn                            ; follow the mouse until the button goes up
        MOVE.L    (SP)+,D5                      ; D5 = vertical and horizontal movement
        BEQ.S     DragWindow.DontMove           ; no movement
        CMPI.W    #-$8000,D5                    ; $8000 = the button went up out of the limits
        BEQ.S     DragWindow.DoneDrag           ; do not move the window
        ; New position = content corner - origin of the port bounds + movement. Horizontal is first,
        ; then vertical.
        MOVE.L    A3,-(SP)
        MOVE.L    portRect(A3),D0
        MOVEA.L   A3,A0
        BSR.W     WMGR
        SUB.W     bounds+left(A0),D0            ; horizontal, global
        ADD.W     D5,D0                         ; + movement
        MOVE.W    D0,-(SP)
        SWAP      D0
        SWAP      D5
        SUB.W     bounds(A0),D0                 ; vertical, global
        ADD.W     D5,D0
        MOVE.W    D0,-(SP)
        TST.B     D6
        SPL       -(SP)                         ; front flag = the Command key is up
        _MoveWindow
DragWindow.DoneDrag:
        MOVE.L    A4,-(SP)
        _DisposRgn
        BSR.W     RestorePort
DragWindow.ExitDrag:
        MOVEM.L   (SP)+,D3-D6/A3-A4
        UNLK      A6
        BRA.W     TwelveBytExit                 ; remove 12 bytes of arguments
        ; The window did not move. A click in the title bar only selects the window.
DragWindow.DontMove:
        TST.B     D6
        BMI.S     DragWindow.DoneDrag           ; Command key: no change
        MOVE.L    A3,-(SP)
        _SelectWindow
        BRA.S     DragWindow.DoneDrag
WMgrGray:
        ; The 50 % gray pattern in 2 parts. DragGrayRgn copies the parts into DragPattern.
        DC.L      $AA55AA55
WMgrGray2:
        DC.L      $AA55AA55                     ; the second part, for the other 4 rows

;---------------------------------------------------------------------------------------------------
; DragGrayRgn                                                                               $0103BA
;
; Moves the outline of a region with the mouse. This entry sets DragPattern to gray and continues in
; DragTheRgn.
;
; In:    the same as DragTheRgn
; Out:   the same as DragTheRgn
; Uses:  D0-D2, A0, A1, and what the action routine, the routines in DragHook and DeskHook, an FKEY
;        resource, ResErrProc, EjectNotify, the window definition functions, the grafProcs of the
;        port and the JGNEFilter procedure change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3604-3606
;---------------------------------------------------------------------------------------------------
DragGrayRgn:
        MOVE.L    WMgrGray(PC),DragPattern
        MOVE.L    WMgrGray2(PC),DragPattern+4

;---------------------------------------------------------------------------------------------------
; DragTheRgn                                                                                $0103C6
;
; Moves the outline of a region with the mouse until the user releases the button. The pattern of
; the outline is in DragPattern. The result is the movement.
;
; The routine draws in mode notPatXor: the first paint shows the outline and the second paint
; removes it. For a rectangle, FastPaint draws the outline. For a different shape, the routine
; changes the region of the caller into the outline and paints it with PaintRgn. Apple's source
; gives the reason: FrameRgn is too slow (WindowMgr.a:3666).
;
; A fault: the routine does not set the size of the pen, and FastPaint uses FrameRect. If the
; pen of the current port is not 1 by 1, the outline of a rectangle is as thick as that pen.
; System 7 sets 1 by 1 (WindowMgrPatches.a:1555-1567).
;
; 2 areas limit the movement. Out of limitRect, the outline stays at the edge. Out of slopRect, the
; outline goes away. If the button goes up there, the result is $80008000. If limitRect contains the
; main screen below the menu bar, less an edge, the two areas are GrayRgn with an edge of 4 pixels.
; Thus an old program, which only knows one screen, can move a window to all screens.
;
; In:    4(SP).L  action routine, 0 = none. The loop calls it each time.
;        8(SP).W  axis: 0 = all directions, 1 = only horizontal, 2 = only vertical
;        $A(SP).L  pointer to slopRect
;        $E(SP).L  pointer to limitRect
;        $12(SP).L  mouse position at the click, local coordinates
;        $16(SP).L  the region. The routine changes it.
; Out:   $1A(SP).L  vertical movement in the high word, horizontal movement in the low word
; Uses:  D0-D2, A0, A1, and what the action routine, the routines in DragHook and DeskHook, an FKEY
;        resource, ResErrProc, EjectNotify, the window definition functions, the grafProcs of the
;        port and the JGNEFilter procedure change
; Apple: Toolbox/WindowMgr/WindowMgr.a:3607-3921
;---------------------------------------------------------------------------------------------------
DragTheRgn:
        LINK.W    A6,#-$2C
        MOVEM.L   D3-D7/A3,-(SP)
        LEA       drStart(A6),A0                ; the arguments, from the mouse position
        MOVE.L    (A0)+,D3                      ; D3 = last mouse position
        MOVEA.L   (A0)+,A3                      ; A3 = the region
        CLR.L     (A0)                          ; movement = 0
        ; Set the pen: the drag pattern, and a mode that a second paint removes. Keep the pen state
        ; of the caller.
        PEA       -drPen(A6)                    ; the pen state of the caller
        MOVE.L    (SP),-(SP)                    ; a second copy of the pointer for SetPenState at the end
        _GetPenState
        PEA       DragPattern
        _PenPat
        MOVE.W    #notPatXor,-(SP)
        _PenMode
        BSR.W     FastPaint                     ; is the region a rectangle? Then show its outline
        BEQ.S     DragTheRgn.shown              ; yes: the outline shows
        ; Make the outline: the region minus a copy that is 1 pixel smaller at each edge.
        MOVE.L    A3,-(SP)
        BSR.W     GetNewRgn
        MOVE.L    (SP),D4                       ; D4 = the copy
        _CopyRgn
        MOVE.L    D4,-(SP)
        MOVE.L    OneOne,-(SP)                  ; 1 pixel horizontal and vertical
        _InsetRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        _DiffRgn                                ; the region of the caller is the outline from here
        MOVE.L    D4,-(SP)
        _DisposRgn
        MOVE.L    A3,-(SP)
        _PaintRgn                               ; show the outline
DragTheRgn.shown:
        MOVEQ     #-1,D5                        ; D5 = not 0: the outline shows
        ; Make 2 regions: D6 = the area where the outline follows the mouse, D7 = the area where the
        ; outline shows. First look if limitRect contains the main screen, without the menu bar and
        ; with an edge.
        BSR.W     GetNewRgn
        MOVE.L    (SP)+,D6                      ; D6 = the region for limitRect
        BSR.W     GetNewRgn
        MOVE.L    (SP)+,D7                      ; D7 = the region for slopRect
        MOVEA.L   (A5),A0
        LEA       screenBits+bounds(A0),A0      ; the rectangle of the main screen
        MOVE.L    4(A0),-(SP)
        MOVE.L    (A0),-(SP)
        MOVE.W    MBarHeight,D0
        ADD.W     D0,(SP)                       ; top: below the menu bar
        ADDI.W    #$1E,(SP)                     ; and 30 pixels more. Apple's source gives the reason: "ghost windows" (WindowMgr.a:3709)
        MOVE.L    SP,-(SP)
        MOVE.L    #$60006,-(SP)                 ; 6 pixels smaller at each edge
        _InsetRect
        MOVE.L    4(SP),-(SP)                   ; a copy of the rectangle: its bottom right
        MOVE.L    4(SP),-(SP)                   ; its top left. The MOVE.L before it moved SP, thus the offset is 4 again
        CLR.B     -(SP)
        PEA       2(SP)
        MOVE.L    drLimitRect(A6),-(SP)
        PEA       $A(SP)
        _SectRect                               ; the copy = the part that is also in limitRect
        TST.B     (SP)+                         ; ignore the result
        CLR.B     -(SP)
        PEA       $A(SP)
        PEA       6(SP)
        _EqualRect                              ; is this part the full rectangle?
        TST.B     (SP)+                         ; the ADDA does not change the condition codes
        ADDA.W    #$10,SP
        BEQ.S     DragTheRgn.NotEqual           ; no: use the rectangles of the caller
        MOVE.L    GrayRgn,-(SP)                 ; yes: use the desktop of all screens
        MOVE.L    D7,-(SP)
        _CopyRgn
        MOVE.L    D7,-(SP)
        MOVE.L    #$40004,-(SP)                 ; 4 pixels smaller at each edge
        _InsetRgn
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        _CopyRgn                                ; the two regions are the same
        BRA.S     DragTheRgn.DragLoop
DragTheRgn.NotEqual:
        MOVE.L    D7,-(SP)                      ; the two rectangles are not the same
        MOVE.L    drSlopRect(A6),-(SP)
        _RectRgn
        MOVE.L    D6,-(SP)
        MOVE.L    drLimitRect(A6),-(SP)
        _RectRgn
        ; The loop. First read the mouse. The 6 bytes are the mouse position and the result of
        ; PtInRgn. PtInRgn removes the position from the stack and puts its result in the 2 bytes
        ; that stay.
DragTheRgn.DragLoop:
        SUBQ.W    #6,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    (SP),D4                       ; D4 = mouse position
        MOVE.L    D6,-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.W     OutOfBounds                   ; the mouse is out of the limits
DragInBounds:
        MOVE.L    D4,D1
        SWAP      D1                            ; D1 = vertical position in the low word
        CMP.L     D4,D3
        BEQ.S     NoMotion                      ; the mouse did not move
        MOVE.L    D4,-(SP)                      ; the new position, for the next time
        SUB.W     D3,D4                         ; D4 = horizontal movement
        SWAP      D3
        SUB.W     D3,D1                         ; D1 = vertical movement
        ; The axis argument: set the movement in the other direction to 0.
        MOVE.W    drAxis(A6),D0                 ; axis
        BEQ.S     DragTheRgn.NConstraint        ; 0 = all directions
        SUBQ.W    #1,D0
        BNE.S     DragTheRgn.vertical           ; vertical
        CLR.W     D1                            ; horizontal: no vertical movement
        BRA.S     DragTheRgn.NConstraint
DragTheRgn.vertical:
        CLR.W     D4
DragTheRgn.NConstraint:
        ADD.W     D1,drResult(A6)               ; add to the result, vertical
        ADD.W     D4,drResult+2(A6)             ; horizontal
        MOVE.L    A3,-(SP)                      ; the arguments for OfsetRgn
        MOVE.W    D4,-(SP)
        MOVE.W    D1,-(SP)
        TST.W     D5                            ; does the outline show?
        BEQ.S     DragTheRgn.offset             ; no
        BSR.W     FastPaint                     ; a rectangle: remove it from the previous position
        BEQ.S     DragTheRgn.offset             ; done
        MOVE.L    A3,-(SP)
        _PaintRgn                               ; remove it from the previous position
DragTheRgn.offset:
        _OfsetRgn
        BSR.W     FastPaint                     ; a rectangle: show it in the new position
        BEQ.S     DragTheRgn.markOutlineVisible ; done
        MOVE.L    A3,-(SP)
        _PaintRgn                               ; show it in the new position
DragTheRgn.markOutlineVisible:
        MOVEQ     #-1,D5
        MOVE.L    (SP)+,D3                      ; D3 = last mouse position
NoMotion:
        MOVE.L    drAction(A6),D0               ; the action routine
        BSR.W     CallDrg1                      ; call it, if it is there
        BSR.W     CallDragHook                  ; call the routine in DragHook
        ; Wait for 2 clock interrupts. Apple's source gives the reason: the outline must not go away
        ; too quickly (WindowMgr.a:3845).
        MOVE.L    Ticks,D0
        ADDQ.L    #2,D0
DragTheRgn.DragDelay:
        CMP.L     Ticks,D0
        BHI.S     DragTheRgn.DragDelay
        SUBQ.W    #2,SP
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     DragTheRgn.DragLoop           ; the button is down: continue
        ; The button is up. Remove the outline and find if the mouse is in slopRect.
        TST.W     D5
        BEQ.S     DragTheRgn.ItsClear           ; the outline does not show
        BSR.W     FastPaint                     ; a rectangle: remove it
        BEQ.S     DragTheRgn.ItsClear           ; done
        MOVE.L    A3,-(SP)
        _PaintRgn
DragTheRgn.ItsClear:
        _SetPenState                            ; the pointer to the pen state is on the stack
        ; The region of the caller must be the outline at the end, as in the SE. For a rectangle
        ; this is not done until now.
        MOVEA.L   (A3),A0
        CMPI.W    #10,(A0)                      ; the size of a region that is a rectangle
        BNE.S     DragTheRgn.NoRect             ; not a rectangle: it is the outline
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        _CopyRgn                                ; D6 = a copy. The limits are not necessary after the loop
        MOVE.L    D6,-(SP)
        MOVE.L    OneOne,-(SP)                  ; 1 pixel horizontal and vertical
        _InsetRgn
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    A3,-(SP)
        _DiffRgn                                ; the region of the caller is the outline from here
        ; Is the mouse in the area where the outline shows? The use of the stack is as in the loop.
DragTheRgn.NoRect:
        SUBQ.W    #6,SP
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    D7,-(SP)
        _PtInRgn
        TST.B     (SP)+
        BNE.S     DragTheRgn.exit               ; yes: the movement is correct
        MOVE.L    #-$7FFF8000,drResult(A6)      ; $80008000 = no movement, the user stopped it
DragTheRgn.exit:
        MOVE.L    D7,-(SP)
        _DisposRgn
        MOVE.L    D6,-(SP)
        _DisposRgn
        MOVEM.L   (SP)+,D3-D7/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$16,SP                       ; remove 22 bytes of arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallDragHook                                                                              $010572
;
; Calls the routine in DragHook. An application can install one to do work while the user drags a
; window, an outline, or a box.
;
; Name:  Apple, WindowMgr.a:3927
; In:    DragHook  the routine, 0 = none
; Out:   none
; Uses:  D0, A0, and what the routine in DragHook changes
; Apple: Toolbox/WindowMgr/WindowMgr.a:3927-3934
;---------------------------------------------------------------------------------------------------
CallDragHook:
        MOVE.L    DragHook,D0

;---------------------------------------------------------------------------------------------------
; CallDrg1                                                                                  $010576
;
; Calls a routine if its address is not 0. The load of D0 must be the last instruction before the
; call, because the first instruction uses the condition codes of that load.
;
; This block also contains the part of DragTheRgn for a mouse position out of limitRect.
;
; Name:  Apple, WindowMgr.a:3929
; In:    D0.L  the routine, 0 = none
; Out:   none
; Uses:  A0, and what the routine in D0 changes
; Apple: Toolbox/WindowMgr/WindowMgr.a:3929-3934, 3941-3982
;---------------------------------------------------------------------------------------------------
CallDrg1:
        BEQ.S     CallDrg1.NoDHook              ; no routine
        MOVEA.L   D0,A0
        JSR       (A0)
CallDrg1.NoDHook:
        RTS
OutOfBounds:
        ; DragTheRgn: the mouse is out of the limits in D6. Out of the area in D7, the outline goes
        ;             away. Between the 2 areas, it stays at the edge.
        SUBQ.W    #2,SP
        MOVE.L    D4,-(SP)
        MOVE.L    D7,-(SP)
        _PtInRgn
        TST.B     (SP)+
        BNE.S     InSlopRect                    ; between the 2 areas
        TST.W     D5
        BEQ.W     NoMotion                      ; the outline does not show
        MOVEQ     #0,D5                         ; remove it
GoPaintRgn:
        BSR.W     FastPaint                     ; a rectangle: FastPaint paints it
        BEQ.S     CallDrg1.Fast                 ; done
        MOVE.L    A3,-(SP)
        _PaintRgn
CallDrg1.Fast:
        BRA.W     NoMotion

;---------------------------------------------------------------------------------------------------
; FastPaint                                                                                 $0105A0
;
; Draws the outline for DragTheRgn if the region is a rectangle. FrameRect is faster than PaintRgn
; with a region that has the form of a frame. The second part of this block is a part of DragTheRgn:
; the mouse is between the 2 limits.
;
; In:    A3.L  the region
;        A6.L  frame of DragTheRgn, with drLimitRect, for InSlopRect
; Out:   Z = 1  the region is a rectangle, and the outline is complete
;        Z = 0  a different shape: nothing occurred
; Uses:  D0-D2, A0, A1
; Name:  Apple, ControlMgrPatches.a:55 (AfterFrameRectInFastPaint is the address after _FrameRect)
;---------------------------------------------------------------------------------------------------
FastPaint:
        MOVEA.L   (A3),A0
        CMPI.W    #10,(A0)                      ; the size of a region that is a rectangle
        BNE.S     FastPaint.done                ; a different shape
        MOVEA.L   A3,A0
        _HLock
        MOVEA.L   (A3),A0
        PEA       rgnBBox(A0)                   ; the box of the region is the rectangle
        _FrameRect
        MOVEA.L   A3,A0
        _HUnlock                                ; also if the caller had a lock on the region
        MOVEQ     #0,D0                         ; Z = 1
FastPaint.done:
        RTS
InSlopRect:
        TST.W     D5
        BNE.S     FastPaint.PinBounds           ; it shows
        MOVEQ     #1,D5                         ; show it at its last position
        BRA.S     GoPaintRgn                    ; show it
FastPaint.PinBounds:
        SUBQ.W    #4,SP
        MOVE.L    drLimitRect(A6),-(SP)         ; limitRect
        MOVE.L    D4,-(SP)
        _PinRect                                ; D4 = the nearest point in limitRect
        MOVE.L    (SP)+,D4
        BRA.W     DragInBounds                  ; continue with this point as the mouse position

;---------------------------------------------------------------------------------------------------
; InvalRgn                                                                                  $0105D4
;
; Adds a region to the updateRgn of the window in the current port. The Event Manager then makes an
; update event for the window.
;
; In:    4(SP).L  the region, local coordinates
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4038-4044
;---------------------------------------------------------------------------------------------------
InvalRgn:
        MOVEQ     #0,D0                         ; 0 = add

;---------------------------------------------------------------------------------------------------
; IValCommon                                                                                $0105D6
;
; Adds a region to the updateRgn of the window in the current port, or subtracts it. InvalRgn,
; ValidRgn, InvalRect and ValidRect all use it.
;
; Name:  Apple, WindowMgr.a:4050
; In:    D0.W  0 = add, other value = subtract
;        4(SP).L  the region, local coordinates
;        A5.L  the global variables of the program
; Out:   none. The region has its initial position again.
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4050-4080
;---------------------------------------------------------------------------------------------------
IValCommon:
        MOVEM.L   D3-D5/A3,-(SP)
        MOVE.W    D0,D5                         ; D5 = the operation
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3                       ; A3 = thePort. It must be a window.
        MOVE.L    $14(SP),D4                    ; D4 = the region
        MOVEA.L   A3,A0
        BSR.W     WMGR                          ; A0 = the BitMap or the PixMap of the port
        MOVE.L    bounds(A0),D3
        MOVE.L    D4,-(SP)
        MOVE.L    D3,-(SP)
        BSR.W     NegWords                      ; from local to global
        _OfsetRgn                               ; updateRgn has global coordinates
        MOVE.L    updateRgn(A3),-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    updateRgn(A3),-(SP)           ; the result goes back into updateRgn
        TST.W     D5
        BNE.S     IValCommon.GoDiffIt           ; subtract
        _UnionRgn
        BRA.S     IValCommon.Skip1DiffIt
IValCommon.GoDiffIt:
        _DiffRgn
IValCommon.Skip1DiffIt:
        MOVE.L    D4,-(SP)                      ; back to local coordinates
        MOVE.L    D3,-(SP)
        _OfsetRgn
GoExit1:
        MOVEM.L   (SP)+,D3-D5/A3
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; InvalRect                                                                                 $01061A
;
; Adds a rectangle to the updateRgn of the window in the current port.
;
; The MOVEM saves D2 only to get 4 more bytes on the stack. NewRgn puts its result there, and
; RectRgn then finds this region as its argument.
;
; In:    4(SP).L  pointer to the rectangle, local coordinates
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4090-4115
;---------------------------------------------------------------------------------------------------
InvalRect:
        MOVEQ     #0,D0                         ; 0 = add
IRectCommon:
        MOVEM.L   D2-D5/A3,-(SP)                ; D2 = space for the new region
        MOVE.W    D0,D5                         ; the operation
        _NewRgn                                 ; the result replaces the saved D2
        MOVE.L    (SP),D4                       ; D4 = the region. It stays on the stack for RectRgn.
        MOVE.L    $18(SP),-(SP)                 ; the rectangle
        _RectRgn
        MOVE.L    D4,-(SP)
        MOVE.W    D5,D0
        BSR.S     IValCommon                    ; add it or subtract it
        MOVE.L    D4,-(SP)
        _DisposRgn
        BRA.S     GoExit1                       ; the stack has D3-D5 and A3 again

;---------------------------------------------------------------------------------------------------
; ValidRgn                                                                                  $010638
;
; Subtracts a region from the updateRgn of the window in the current port. An application calls it
; for an area that has correct content.
;
; In:    4(SP).L  the region, local coordinates
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4125-4130
;---------------------------------------------------------------------------------------------------
ValidRgn:
        MOVEQ     #-1,D0                        ; not 0 = subtract
        BRA.S     IValCommon

;---------------------------------------------------------------------------------------------------
; ValidRect                                                                                 $01063C
;
; Subtracts a rectangle from the updateRgn of the window in the current port.
;
; In:    4(SP).L  pointer to the rectangle, local coordinates
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4140-4144
;---------------------------------------------------------------------------------------------------
ValidRect:
        MOVEQ     #-1,D0                        ; not 0 = subtract
        BRA.S     IRectCommon

;---------------------------------------------------------------------------------------------------
; GrowWindow                                                                                $010640
;
; Shows the outline of a window while the user drags its grow icon, and gives the new size. It does
; not change the window. The application calls SizeWindow with the result.
;
; If the Command key is down, there is no maximum size.
;
; An error in the code: GetPinMouse writes a byte of the key map into the low byte of D6, which has
; the initial size. If the user does not change the size, the result is thus the old size and not 0,
; unless the two bytes are the same. The program then sets the same size again. If the new size is
; by chance the same as the damaged value, the result is 0, and the change is lost.
;
; In:    4(SP).L  pointer to the size limits: top = minimum height, left = minimum width, bottom =
;                 maximum height + 1, right = maximum width + 1
;        8(SP).L  mouse position at the click, global coordinates
;        $C(SP).L  the window
; Out:   $10(SP).L  new height in the high word, new width in the low word. 0 = the size did not
;                   change.
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routines in DragHook and
;        DeskHook, an FKEY resource, ResErrProc, EjectNotify, the grafProcs of the port and the
;        JGNEFilter procedure change
; Apple: Toolbox/WindowMgr/WindowMgr.a:4162-4284
;---------------------------------------------------------------------------------------------------
GrowWindow:
        LINK.W    A6,#-$5C                      ; the frame has the pen state, the outline, a copy of the limits and the keys
        MOVEM.L   D3-D7/A3-A4,-(SP)
        BSR.W     SetWPort                      ; D4 = the port of the caller
        MOVE.L    gwStart(A6),D3                ; D3 = mouse position
        MOVEA.L   gwWindow(A6),A3               ; the window
        BSR.W     ClipGAbove                    ; clip to GrayRgn without the windows above this one
        ; Set the pen for an outline that a second paint removes.
        PEA       -gwPen(A6)                    ; the pen state of the caller
        MOVE.L    (SP),-(SP)                    ; a second copy of the pointer for SetPenState at the end
        _GetPenState
        _PenNormal
        MOVE.W    #notPatXor,-(SP)
        _PenMode
        PEA       WMgrGray(PC)
        _PenPat
        ; A4 = a rectangle in the stack frame: the content of the window in global coordinates.
        LEA       -gwRect(A6),A4
        MOVE.L    portRect(A3),(A4)
        MOVE.L    portRect+botRight(A3),botRight(A4)
        MOVE.L    A4,-(SP)
        MOVEA.L   A3,A0
        BSR.W     WMGR
        MOVE.L    bounds(A0),-(SP)
        BSR.W     NegWords                      ; from local to global
        _OffsetRect
        BSR.S     CallGrow                      ; show the outline
        BSR.W     GWCalcSize
        MOVE.L    D0,D6                         ; D6 = the initial size. GetPinMouse changes its low byte
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.L    botRight(A4),-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,D5                      ; D5 = distance from the bottom right corner to the mouse
        ; The loop: read the mouse, and draw the outline again if the mouse moved.
GrowWindow.GDragLoop:
        MOVE.L    D3,-(SP)                      ; the last position
        BSR.S     GetPinMouse                   ; D3 = new position, in the size limits
        MOVE.L    (SP),D0
        MOVE.L    D3,-(SP)
        MOVE.L    D0,-(SP)
        BSR.W     DeltaPoint
        MOVE.L    (SP)+,D7                      ; D7 = movement
        BEQ.S     GrowWindow.GDNextLoop         ; no movement
        BSR.S     CallGrow                      ; remove the outline
        ADD.W     D7,right(A4)
        SWAP      D7
        ADD.W     D7,bottom(A4)
        BSR.S     CallGrow                      ; show it at the new size
GrowWindow.GDNextLoop:
        BSR.W     CallDragHook
        CLR.W     -(SP)
        _WaitMouseUp
        TST.B     (SP)+
        BNE.S     GrowWindow.GDragLoop          ; the button is down
        BSR.S     CallGrow                      ; remove the outline
        BSR.W     GWCalcSize                    ; D0 = the new size
        CMP.L     D0,D6                         ; the compare uses the damaged value
        BNE.S     GrowWindow.changed
        MOVEQ     #0,D0                         ; no change: the result is 0
GrowWindow.changed:
        MOVE.L    D0,gwResult(A6)               ; the result
        _SetPenState                            ; the pointer to the pen state is on the stack
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D3-D7/A3-A4
        UNLK      A6
TwelveBytExit:
        ; The end of routines with 12 bytes of arguments.
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallGrow                                                                                  $0106F4
;
; Tells the window definition routine to draw the outline for GrowWindow. A second call with the
; same rectangle removes the outline.
;
; Name:  Apple, WindowMgr.a:4289
; In:    A3.L  the window
;        A4.L  the rectangle of the content, global coordinates
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:4289-4298
;---------------------------------------------------------------------------------------------------
CallGrow:
        MOVE.L    D3,-(SP)
        MOVEQ     #5,D0                         ; message 5 = grow
        MOVE.L    A4,D3                         ; the parameter is the rectangle
        BSR.W     CallWindow
        MOVE.L    (SP)+,D3
        RTS

;---------------------------------------------------------------------------------------------------
; GetPinMouse                                                                               $010702
;
; Reads the mouse for GrowWindow. If the mouse is out of the size limits, the routine gives the
; nearest position that is in the limits. If the Command key is down, there is no maximum size.
;
; One stack position has 2 uses. The saved botRight of the rectangle is not removed after its use,
; because PinRect writes its result into the same 4 bytes.
;
; Name:  Apple, WindowMgr.a:4305
; In:    A4.L  the rectangle of the content
;        D5.L  distance from the bottom right corner to the mouse
;        gwLimits(A6).L  pointer to the size limits, in the stack frame of GrowWindow
; Out:   D3.L  the mouse position, in the limits
;        D6.B  the byte of the key map with the Command key. This is an error: D6 has a value of
;              GrowWindow. The source of 1994 has a TST.B here (note of 1987-11-22)
; Uses:  D0, D1, D3, D6, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4305-4349
;---------------------------------------------------------------------------------------------------
GetPinMouse:
        MOVE.L    botRight(A4),-(SP)            ; save the corner
        SUBQ.W    #8,SP                         ; space for the mouse position and for the result of DeltaPoint
        MOVE.L    SP,-(SP)
        _GetMouse
        MOVE.L    D5,-(SP)
        BSR.W     DeltaPoint
        MOVEA.L   gwLimits(A6),A0
        LEA       gwLimitCopy(A6),A1            ; a copy of the limits, because the code can change it
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        PEA       gwKeyMap(A6)
        _GetKeys
        MOVE.B    gwKeyMap+6(A6),D6             ; bit 7 = key $37, the Command key
        BPL.S     GetPinMouse.NoCmd             ; not down
        MOVE.L    #$7FFE7FFE,gwLimitCopy+botRight(A6) ; 32766 by 32766
GetPinMouse.NoCmd:
        MOVE.L    (SP)+,botRight(A4)            ; the corner that the mouse gives
        BSR.S     GWCalcSize                    ; D0 = the size that the mouse gives
        MOVE.L    (SP),botRight(A4)             ; the saved corner again
        PEA       gwLimitCopy(A6)               ; the size limits are a rectangle
        MOVE.L    D0,-(SP)                      ; the size is a point: PinRect moves it into the limits
        _PinRect
        ; Calculate the mouse position again from the permitted size: corner + size + distance.
        SWAP      D5                            ; vertical distance
        MOVE.W    (A4),D3                       ; top
        ADD.W     (SP)+,D3                      ; + height
        ADD.W     D5,D3
        SWAP      D3                            ; vertical position in the high word
        SWAP      D5
        MOVE.W    left(A4),D3
        ADD.W     (SP)+,D3                      ; + width
        ADD.W     D5,D3
        RTS

;---------------------------------------------------------------------------------------------------
; GWCalcSize                                                                                $01075A
;
; Calculates the size of the rectangle that GrowWindow draws.
;
; Name:  Apple, WindowMgr.a:4356
; In:    A4.L  the rectangle
; Out:   D0.L  height in the high word, width in the low word
; Uses:  D0, A0
; Apple: Toolbox/WindowMgr/WindowMgr.a:4356-4363
;---------------------------------------------------------------------------------------------------
GWCalcSize:
        SUBQ.W    #4,SP
        MOVE.L    botRight(A4),-(SP)
        MOVE.L    (A4),-(SP)
        BSR.W     DeltaPoint                    ; bottom right - top left
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; FindWindow                                                                                $01076A
;
; Finds what is below the mouse: the menu bar, the desk, or a part of a window. An application calls
; it first after each mouse click.
;
; The menu bar definition routine (MBDF) tells if the position is in the menu bar. Thus a different
; MBDF can have a bar of a different shape. The SE only compares the position with MBarHeight.
;
; In:    4(SP).L  pointer to the variable for the window
;        8(SP).L  mouse position, global coordinates
; Out:   $C(SP).W  part code, from inDesk to inZoomOut
;        the variable  the window, 0 = none
; Uses:  D0, D2, A0, A1, and what the menu bar definition routine, the window definition functions
;        and ResErrProc change, but not D1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4375-4495
;---------------------------------------------------------------------------------------------------
FindWindow:
        MOVEM.L   D1/D3/A3,-(SP)
        LEA       $10(SP),A0                    ; the arguments
        MOVEA.L   (A0)+,A1
        CLR.L     (A1)                          ; window = none
        MOVE.L    (A0)+,D3                      ; D3 = mouse position
        CLR.W     (A0)                          ; part code = inDesk
        MOVEQ     #1,D0                         ; message 1 = hit test. The word parameter, in the high word, is 0
        MOVE.L    D3,D1                         ; the position
        JSR       CallMBarProc(PC)
        TST.L     D0
        BMI.S     FindWindow.NotOnMBar          ; the MBDF gives a negative number: not in the menu bar
        MOVEQ     #inMenuBar,D0
        BRA.S     FindWindow.GoDoneFW
        ; Examine each window from front to back: first the structRgn, then the hit test of the
        ; WDEF.
FindWindow.NotOnMBar:
        MOVEA.L   WindowList,A3
FindWindow.FWLoop:
        MOVE.L    A3,D0
        BEQ.S     FindWindow.DoneFW1            ; no window is there
        TST.B     wVisible(A3)
        BEQ.S     FindWindow.NextFW             ; the window does not show
        CLR.W     -(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    structRgn(A3),-(SP)
        _PtInRgn
        TST.B     (SP)+
        BEQ.S     FindWindow.NextFW             ; not in this window
        MOVEQ     #1,D0                         ; message 1 = hit test
        BSR.W     CallWindow                    ; D0 = the part number of the WDEF
        TST.W     D0
        BNE.S     FindWindow.FoundWindow        ; the WDEF found a part
FindWindow.NextFW:
        MOVEA.L   nextWindow(A3),A3
        BRA.S     FindWindow.FWLoop
FindWindow.FoundWindow:
        MOVEA.L   $10(SP),A0
        MOVE.L    A3,(A0)                       ; give the window to the caller
        TST.W     windowKind(A3)                ; a desk accessory has a negative kind
        BPL.S     FindWindow.GoChkDrag          ; an application window
        MOVEQ     #inSysWindow,D0
FindWindow.GoDoneFW:
        BRA.S     FindWindow.DoneFWindow
        ; Change the part number of the WDEF into the part code. From the grow icon up, the code is
        ; larger by 2.
FindWindow.GoChkDrag:
        CMPI.W    #wInDrag,D0
        BLT.S     FindWindow.ItsInContent       ; the content
        BGT.S     FindWindow.itsInGrow          ; the grow icon, the close box or the zoom box
        MOVEQ     #inDrag,D0
        BRA.S     FindWindow.DoneFWindow
FindWindow.itsInGrow:
        ADDQ.W    #2,D0
        BRA.S     FindWindow.DoneFWindow
FindWindow.ItsInContent:
        MOVEQ     #inContent,D0
FindWindow.DoneFWindow:
        MOVE.W    D0,$18(SP)
        MOVEM.L   (SP)+,D1/D3/A3
        BRA.W     TwoParmExit_WMGR              ; remove 8 bytes of arguments
        ; The click is in the desk. If DeskHook has a routine, the desk is the same as a system
        ; window, and SystemClick gets the click.
FindWindow.DoneFW1:
        MOVE.L    DeskHook,D0
        BEQ.S     FindWindow.DoneFWindow        ; no hook: inDesk = 0
        MOVEQ     #inSysWindow,D0
        BRA.S     FindWindow.DoneFWindow

;---------------------------------------------------------------------------------------------------
; DrawGrowIcon                                                                              $0107EE
;
; Draws the grow icon of a window, and the lines of the scroll bar areas. The window definition
; routine does the work. WDEF 0 draws an empty box and not the icon if the window is not active.
; WDEF 1 ignores this message and does not draw.
;
; In:    4(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function and ResErrProc change
; Apple: Toolbox/WindowMgr/WindowMgr.a:4504-4521
;---------------------------------------------------------------------------------------------------
DrawGrowIcon:
        MOVEM.L   D4/A3,-(SP)
        MOVEA.L   $C(SP),A3
        BSR.W     SetWPort                      ; D4 = the port of the caller
        MOVEQ     #6,D0                         ; message 6 = draw the grow icon
        BSR.W     CallWindow
        BSR.W     RestorePort
        MOVEM.L   (SP)+,D4/A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; SETDESKCPAT                                                                               $01080C
;
; PROCEDURE SetDeskCPat (deskPixPat: PixPatHandle). Sets the color pattern of the desktop, and draws
; the desktop again. The value 0 sets the black and white pattern of the System file.
;
; There is a fault: the routine does not release the pattern that was there before. The source of
; 1994 does this.
;
; In:    4(SP).L  the pattern, or 0
; Out:   DeskCPat, and bit 7 of PCDeskPat: 1 = the desktop has a color pattern
; Uses:  D0-D2, A0, A1, and what the window definition function, the routine in DeskHook, ResErrProc
;        and the grafProcs of the port change
; Apple: Toolbox/WindowMgr/WindowMgr.a:4523-4570
;---------------------------------------------------------------------------------------------------
SETDESKCPAT:
        MOVE.L    4(SP),D0
        BEQ.S     SETDESKCPAT.TurnOff           ; no color pattern
        MOVE.L    D0,DeskCPat
        BSET      #7,PCDeskPat
SETDESKCPAT.DrawIt:
        CLR.L     -(SP)                         ; no window: the desktop
        MOVE.L    GrayRgn,-(SP)
        _PaintOne                               ; paint it in its full area
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #4,SP
        JMP       (A0)
SETDESKCPAT.TurnOff:
        SUBQ.W    #4,SP
        MOVE.W    #deskPatID,-(SP)              ; 'PAT ' resource 16
        _GetPattern
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0)+,DeskPattern
        MOVE.L    (A0),DeskPattern+4
        BCLR      #7,PCDeskPat                  ; no color pattern
        BRA.S     SETDESKCPAT.DrawIt

;---------------------------------------------------------------------------------------------------
; SetWinColor                                                                               $010846
;
; PROCEDURE SetWinColor (theWindow: WindowPtr, newColorTable: WCTabHandle). Sets the color table of
; a window in its auxiliary record, and draws the window again. These records are a list that starts
; at AuxWinHead. The last record has no owner and has the default table.
;
; The value -1 gives the default table. SetGuts then writes the default table over this argument,
; and the code below reads it from there.
;
; A fault: with window 0, the call must change the default table (Inside Macintosh V). SetGuts does
; this, but the code after it uses address 0 as a window. It does not draw the windows again. If the
; byte at $6E is not 0, PaintOne gets the long at $72 as the region. System 7 corrects this
; (WindowMgrPatches.a:690-715).
;
; In:    4(SP).L  handle to the color table. A table equal to the default table removes the record
;                 of the window
;        8(SP).L  the window
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition function, ResErrProc and the grafProcs of the
;        port change
; Name:  Apple, WindowMgr.a:4587
; Apple: Toolbox/WindowMgr/WindowMgr.a:4572-4643
;---------------------------------------------------------------------------------------------------
SetWinColor:
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   AuxWinHead,A2                 ; A2 = the first record
        LEA       AuxWinHead,A3                 ; A3 = the address of the list head
        BSR.S     SetGuts                       ; change the list
        MOVEA.L   $10(SP),A2                    ; A2 = the window
        ; For a color window, set the background color of its port to the color of the content.
        BTST      #isPixMap,portBits+rowBytes(A2) ; bit 7 of this byte = 1: a color window
        BEQ.S     SetWinColor.paint             ; a window of the old type
        SUBQ.W    #4,SP                         ; space for the current port
        PEA       (SP)
        _GetPort
        MOVE.L    A2,-(SP)
        _SetPort
        MOVEA.L   $10(SP),A0                    ; the color table: the saved port moved it from $C(SP)
        MOVEA.L   (A0),A0
        MOVE.W    ctSize(A0),D1                 ; the number of the last entry
        MULU.W    #ctEntrySize,D1
SetWinColor.LegalIndex:
        CMPI.W    #wContentColor,ctTable(A0,D1.W) ; is this the color of the content?
        BEQ.S     SetWinColor.FoundIt           ; yes
        SUBQ.W    #ctEntrySize,D1               ; look at the entry before it
        BGE.S     SetWinColor.LegalIndex
        MOVEQ     #0,D1                         ; no such entry: use the first one
SetWinColor.FoundIt:
        PEA       ctTable+rgb(A0,D1.W)
        _RGBBackColor
        _SetPort                                ; the port from before
SetWinColor.paint:
        TST.B     wVisible(A2)
        BEQ.S     SetEnd_WMGR                   ; hidden: do not draw it
        MOVE.L    A2,-(SP)
        MOVE.L    structRgn(A2),-(SP)           ; all of the window
        _PaintOne
        BRA.S     SetEnd_WMGR

;---------------------------------------------------------------------------------------------------
; SetCtlColor                                                                               $01089E
;
; PROCEDURE SetCtlColor (theControl: ControlHandle, newColorTable: CCTabHandle). Sets the color
; table of a control in its auxiliary record, and draws the control again. The list for controls
; starts at AuxCtlHead. SetGuts does the work.
;
; A fault: with control 0, the call must change the default table (Inside Macintosh V). SetGuts
; does this, but the code after it uses 0 as a handle, and can call Draw1Control with it. System 7
; corrects this (WindowMgrPatches.a:718-746).
;
; In:    4(SP).L  handle to the color table. A table equal to the default table removes the record
;                 of the control
;        8(SP).L  the control
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition function and ResErrProc change
; Name:  Apple, WindowMgr.a:4645
; Apple: Toolbox/WindowMgr/WindowMgr.a:4645-4672
;---------------------------------------------------------------------------------------------------
SetCtlColor:
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   AuxCtlHead,A2                 ; A2 = the first record
        LEA       AuxCtlHead,A3                 ; A3 = the address of the list head
        BSR.S     SetGuts                       ; change the list
        MOVEA.L   $10(SP),A0                    ; the control
        MOVEA.L   (A0),A1
        TST.B     contrlVis(A1)
        BEQ.S     SetEnd_WMGR                   ; hidden: do not draw it
        MOVE.L    A0,-(SP)
        _Draw1Control
SetEnd_WMGR:
        MOVEM.L   (SP)+,A2-A3                   ; the end of the two routines
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetGuts                                                                                   $0108C6
;
; Sets the color table in the auxiliary record of a window or a control. There are 3 cases:
;
;   - The table is the default table: the routine removes the record of the owner.
;   - The table is -1, or a table without an entry (ctSize = -1): the owner gets a new record with
;   the default table.
;   - A different table: it goes into the record of the owner. If the owner has no record, the
;   routine makes one.
;
; An error in the code: in 32-bit mode, the first case must keep the record, because it has the
; variation code of the window. The record gets the default table, but it is out of the list before
; the test for the mode. The source of 1994 corrects this.
;
; If an owner with a record gets -1, it has two records then. The first case removes only the new
; one.
;
; There are 2 more faults. With owner 0 and the default table, the first case removes the default
; record. If the default table is not a resource, the first case releases it together with a record
; that has the same handle.
;
; In:    A2.L  handle to the first record of the list
;        A3.L  the address of the list head
;        sgTable(A6), sgOwner(A6)  the arguments of the caller. They are above its saved A2 and A3
; Out:   none
; Uses:  D0-D2, A0-A2
; Name:  Apple, WindowMgr.a:4669
; Apple: Toolbox/WindowMgr/WindowMgr.a:4669-4790
;---------------------------------------------------------------------------------------------------
SetGuts:
        LINK.W    A6,#0
        CLR.L     -(SP)                         ; space for the record
        CLR.W     -(SP)                         ; space for the Boolean result
        CLR.L     -(SP)                         ; owner 0 = the default record
        PEA       6(SP)                         ; address of the space for the record
        MOVEA.L   A2,A1
        BSR.W     GetAuxGuts
        ADDQ.W    #2,SP                         ; ignore the Boolean
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0                       ; its data
        MOVEA.L   awCTable(A0),A0               ; the default table
        CMPA.L    sgTable(A6),A0
        BEQ.S     SetGuts.DeAlAux               ; equal: the owner gets no record
        CMPI.L    #-1,sgTable(A6)
        BEQ.S     SetGuts.SpecAlloc
        MOVE.L    A0,-(SP)
        MOVEA.L   sgTable(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #-1,ctSize(A0)                ; an empty table?
        MOVEA.L   (SP)+,A0                      ; MOVEA does not change the condition codes
        BEQ.S     SetGuts.SpecAlloc             ; yes
        CLR.L     -(SP)                         ; space for the record and the Boolean, as before
        CLR.W     -(SP)
        MOVE.L    sgOwner(A6),-(SP)             ; the window or the control
        PEA       6(SP)
        MOVEA.L   A2,A1
        BSR.S     GetAuxGuts
        MOVE.B    (SP)+,D0                      ; 0 = not found
        MOVEA.L   (SP)+,A0                      ; MOVEA does not change the condition codes
        BEQ.S     SetGuts.AllocAux              ; no record: make one
        MOVEA.L   (A0),A0
        MOVE.L    sgTable(A6),awCTable(A0)      ; replace the table
SetGuts.SWCDone:
        UNLK      A6
        RTS
SetGuts.SpecAlloc:
        MOVE.L    A0,sgTable(A6)                ; use the default table
        ; Make a new record and put it at the start of the list. No test for a memory error is here.
SetGuts.AllocAux:
        MOVEQ     #auxWinSize,D0                ; a new record
        _NewHandleClear
        MOVE.L    A0,(A3)                       ; the new head of the list
        MOVEA.L   (A0),A0
        MOVE.L    A2,(A0)                       ; next = the previous first record
        MOVE.L    sgTable(A6),awCTable(A0)
        MOVE.L    sgOwner(A6),awOwner(A0)
        BRA.S     SetGuts.SWCDone
SetGuts.DeAlAux:
        MOVEA.L   A0,A2                         ; A2 = the default table
        ; Remove the record of this owner from the list. A1 = the position of the handle to the
        ; current record.
        MOVEA.L   A3,A1
SetGuts.search:
        MOVE.L    (A1),D1
        MOVEA.L   D1,A0
        BEQ.S     SetGuts.done                  ; the end of the list: the owner has no record
        MOVEA.L   (A0),A0
        MOVE.L    awOwner(A0),D0
        CMP.L     sgOwner(A6),D0
        BEQ.S     SetGuts.unlink                ; found
        MOVEA.L   A0,A1                         ; the next field is the first field of the record
        BRA.S     SetGuts.search
SetGuts.unlink:
        MOVE.L    (A0),(A1)                     ; the record goes out of the list
        MOVEA.L   awCTable(A0),A0               ; dispose of the table that the record had
        _HGetState                              ; the flags of the handle
        BTST      #resource,D0                  ; is the table a resource?
        BNE.S     SetGuts.tableDone             ; yes: do not release it
        _DisposHandle
SetGuts.tableDone:
        TST.B     MMU32bit                      ; 32-bit addresses?
        BEQ.S     SetGuts.dispose               ; no
        MOVEA.L   D1,A0
        MOVEA.L   (A0),A0
        MOVE.L    A2,awCTable(A0)               ; keep the record, with the default table
        BRA.S     SetGuts.done
SetGuts.dispose:
        MOVEA.L   D1,A0
        _DisposHandle                           ; and of the record
SetGuts.done:
        BRA.S     SetGuts.SWCDone

;---------------------------------------------------------------------------------------------------
; GetAuxWin                                                                                 $010984
;
; Finds the auxiliary record of a window. The Window Manager, the Dialog Manager, the WDEFs 0 and 1
; and the CDEF for buttons call it, through the trap _GetAuxWin.
;
; Name:  Apple, WindowMgr.a:4805
; In:    4(SP).L  pointer to the variable for the record
;        8(SP).L  the window
; Out:   $C(SP).B  1 = found, 0 = the window has no record
;        the variable  handle to the record, or to the default record
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4805-4810
;---------------------------------------------------------------------------------------------------
GetAuxWin:
        MOVEA.L   AuxWinHead,A1
        BRA.S     GetAuxGuts

;---------------------------------------------------------------------------------------------------
; GetAuxCtl                                                                                 $01098A
;
; Finds the auxiliary record of a control. The Control Manager, the CDEF for buttons and the CDEF
; for scroll bars call it, through the trap _GetAuxCtl.
;
; Name:  Apple, WindowMgr.a:4811
; In:    4(SP).L  pointer to the variable for the record
;        8(SP).L  the control
; Out:   $C(SP).B  1 = found, 0 = the control has no record
;        the variable  handle to the record, or to the default record
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4811-4812
;---------------------------------------------------------------------------------------------------
GetAuxCtl:
        MOVEA.L   AuxCtlHead,A1

;---------------------------------------------------------------------------------------------------
; GetAuxGuts                                                                                $01098E
;
; Finds the auxiliary record of an owner in a list. If the owner has no record, the routine gives
; the last record: this is the default record for all owners.
;
; Name:  Apple, WindowMgr.a:4813
; In:    A1.L  handle to the first record
;        4(SP).L  pointer to the variable for the record
;        8(SP).L  the owner, a window or a control, 0 = the default record
; Out:   $C(SP).B  1 = found, 0 = not found
;        the variable  handle to the record
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/WindowMgr/WindowMgr.a:4813-4847
;---------------------------------------------------------------------------------------------------
GetAuxGuts:
        MOVE.B    #1,$C(SP)                     ; result = found
        MOVE.L    8(SP),D0                      ; the owner
GetAuxGuts.next:
        MOVEA.L   (A1),A0                       ; the data of the record
        CMP.L     awOwner(A0),D0
        BEQ.S     GetAuxGuts.found
        MOVE.L    A1,D2                         ; D2 = this record
        MOVE.L    (A0),D1                       ; the next record
        MOVEA.L   D1,A1
        BNE.S     GetAuxGuts.next               ; not the end of the list
        ; The end of the list. For owner 0 without such a record, the result is 1 and the handle is
        ; 0.
        TST.L     D0
        BEQ.S     GetAuxGuts.found
        CLR.B     $C(SP)                        ; result = not found
        MOVEA.L   D2,A1                         ; the last record
GetAuxGuts.found:
        MOVEA.L   4(SP),A0
        MOVE.L    A1,(A0)                       ; give the record to the caller
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
WMGREND:
