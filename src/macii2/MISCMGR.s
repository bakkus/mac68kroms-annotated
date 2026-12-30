; MISCMGR.s
; Toolbox Event Manager (Toolbox/ToolboxEventMgr/ToolboxEventMgr.a)
; $00F0BE-$00F3B0
;
; This module gives a program its events, the state of the mouse and the keys, and the ticks. The
; event queue is in Events.s, which also shows the event record. The loops of the ROM
; that follow the mouse, for example in a menu, call _WaitMouseUp and _GetMouse.
;
; THE TOOLBOX. Programs call these modules through traps, and the modules also call each other:
;
;     module                   its work                               calls, for example
;     MISCMGR.s                events                                 _SystemEvent, _CheckUpDate
;     WMGR.s                   windows, and what is below the mouse   _InitMenus, _KillControls
;     MMGR.s                   the menu bar, menus and submenus       _GetResource, _SystemMenu
;     CMGR.s                   buttons and scroll bars                _DragTheRgn, _InvalRgn
;     DMGR.s                   windows with a list of items           _NewWindow, _TrackControl
;     TEXTEDIT.s               text that the user can change          _Munger, _GetScrap
;     DESKMGR.s, GMGR.s        desk accessories (DAs), and calls      _DragWindow, _Open
;                              such as GetNewWindow and GetMenu
;     SCRAPMGR.s, PrGlue.s     the clipboard, and calls to print      _Read, _Write
;     RMGR.s                   resources                              _OpenRF, _Read
;     LOADER.s                 the start and the code of a program    _OpenResFile, _GetResource
;     FontManager.s            fonts for the text of QuickDraw        _GetResource
;     PACKDISPATCHER.s         code in 'PACK' resources               _GetResource
;     BYTES.s                  handles, fixed-point numbers, MacApp   _BlockMove, _SetHandleSize
;
; DEFINITION ROUTINES. The managers do not know how a window, a control or a menu looks. They send
; messages to code in a resource, which draws the object and finds the part at the mouse. A program
; can supply a different one. The standard ones:
;
;     WDEF    windows       _WDEF_0_.s, _WDEF_1_.s
;     CDEF    controls      _CDEF_0_.s, _CDEF_1_.s
;     MBDF    the menu bar  _MBDF_0_.s
;     MDEF    menus         _MDEF_0_.s
;
; COLOR. The Toolbox of this ROM can draw its objects in color. A program can supply the colors in
; resources, the color tables. The call that gets an object from a resource also looks for a color
; table with the same ID:
;
;     type    colors of                           call
;     wctb    the parts of a window               GetNewWindow, GetNewCWindow
;     cctb    the parts of a control              GetNewControl
;     mctb    a menu and its items                GetMenu
;     dctb    the window of a dialog              GetNewDialog
;     actb    the window of an alert              Alert
;     ictb    the items of a dialog or an alert   the same 2 calls, with the ID of the 'DITL'
;
; The ROM has a 'wctb' and a 'cctb' with the ID 0. They are the default, black and white. An
; auxiliary record connects a window or a control to its table (WMGR.s). The menus have one table
; for all of them (MMGR.s).
;
; A window in color and a color port are 2 different things. A window with a usual GrafPort can have
; a 'wctb'. NewCWindow and NewCDialog make a window with a color port, for a program that draws the
; content in color. A dialog with a 'dctb' and an alert with an 'actb' also get a color port. The
; 'ictb' has no effect without the 'dctb' or the 'actb'.
;
; THE MAIN LOOP is in the program (example: Inside Macintosh, Volume I, A Road Map). Before it, the
; program calls InitGraf, InitFonts, InitWindows, InitMenus, TEInit and InitDialogs. InitWindows
; draws the desktop on all active screens, and the empty menu bar on the main screen. The loop:
;
;     1. SystemTask gives time to the DAs and to other drivers.
;     2. GetNextEvent gives the next event. If the event is for a DA, it goes to the DA, and the
;        result is FALSE. The type of the event stays in the record. A mouse-down event always goes
;        to the program.
;     3. If the result is TRUE, the type of the event selects the next calls of the program:
;
;            mouse down      FindWindow, and then a call from the next table
;            key, autoKey    Command key down: MenuKey. After the work, HiliteMenu(0)
;                            Command key up: TEKey, for example
;            update          BeginUpdate, then the calls that draw the content, then EndUpdate
;            activate        TEActivate or TEDeactivate, for example
;
; A CLICK. FindWindow tells which window and which part is below the mouse. The program then calls:
;
;     inMenuBar               MenuSelect. After the work for the command, HiliteMenu(0)
;     inSysWindow             SystemClick, for the window of a DA. If DeskHook is not 0, a click on
;                             the desktop also gives inSysWindow, without a window
;     inContent               SelectWindow, if the window is not in front. If it is in front:
;                             FindControl and TrackControl for a control, TEClick for text
;     inDrag                  DragWindow
;     inGrow                  GrowWindow, which gives the new size, and then SizeWindow
;     inGoAway                TrackGoAway. If the result is TRUE, CloseWindow, for example
;     inZoomIn, inZoomOut     TrackBox. If the result is TRUE, ZoomWindow. For ZoomWindow, the
;                             window must be the current port
;
; FindControl, TrackControl and TEClick use the coordinates of the window. The other routines that
; get a point use global ones, as the event does. GlobalToLocal converts the point, if the window is
; the current port.
;
; The routines that follow the mouse usually keep control until the button is up. Their loops call
; WaitMouseUp, which then removes the mouse-up event. Thus the program does not get this event.
;
; WHO DRAWS. The Window Manager draws the frame of a window immediately. Usually it erases the
; changed part of the content and adds it to updateRgn of the window. The program draws this part
; when it gets the update event. This event comes only if there is no other event of the types in
; the event mask. If the window has a windowPic, CheckUpdate draws this picture as the content, and
; there is no update event.
;
; DIALOGS. ModalDialog in DMGR.s is such a loop in the ROM, for the dialog in front. It
; calls SystemTask and GetNextEvent. For a mouse-down event, IsDialogEvent calls FindWindow.
; DialogSelect calls EventAD, which does the work for each type of event. The loop ends when
; the filter or DialogSelect gives an item.
;
; THREE SOURCES. Only a part of the events is in the queue. The Window Manager posts no events: it
; puts a window into CurActivate or CurDeactive, and keeps the areas to draw again. GNECommon looks
; at the sources in this order, and stops at the first event:
;
;     1. CurDeactive, then CurActivate (CheckActivate). Bit 31 = 1: the program has the event
;     2. the event queue (_GetOSEvent, or _OSEventAvail for EventAvail)
;     3. the update areas of the windows (_CheckUpDate)
;
; WORK FOR THE SYSTEM. A program calls GetNextEvent again and again. The ROM uses these calls for
; its work. EventAvail does only step 4.
;
;     1. Before all other work, paint the windows again in DSAlertRect, the area of an alert of the
;        system, for example the Disk Switch alert. Bit 7 of DSWndUpdate is 0 if this is necessary.
;     2. For Command-Shift-digit, call the 'FKEY' resource with that number. If there is none, 1, 2
;        and 0 eject the disk in drive 1, 2 and 3. The program gets a null event.
;        But an autoKey event with these keys goes to step 3.
;     3. Give the event to _SystemEvent (DESKMGR.s), if SEvtEnb is not 0. If the system uses
;        the event, the result for the program is FALSE. For a new disk, _SystemEvent mounts the
;        volume, and the program also gets the event.
;     4. One time, when Ticks is 1200 or more (20 seconds), look for the internal hard disk
;        (TryDevice). Bits 0 to 2 of SCSIPoll have its SCSI ID, from the parameter RAM. The result
;        tells the next start if it must wait for that disk (FindStartupDevice.s).
;     5. At the end, jump to the filter in JGNEFilter. The ROM puts GNEFilter of
;        GNEFilter.s there, for the alarm.
;
; THE JOURNAL. A driver can record the work of a user and play it again. GetKeys, Button, TickCount,
; GetMouse and GNECommon give each result to GetJournal. If JournalFlag is not 0, GetJournal calls
; the driver in JournalRef, which can replace the result. From GNECommon, only the events from the
; queue and the null events go there. An error of the driver stops the journal.
;
; FAULTS. GNECommon has faults.

;---------------------------------------------------------------------------------------------------
; GetKeys                                                                                   $00F0BE
;
; PROCEDURE GetKeys (VAR theKeys: KeyMap). Copies the state of all keys: 128 bits, one for each key
; code. The journal driver can then record or replace the copy.
;
; In:    4(SP).L  the address of the 16-byte result
; Out:   the key map in the memory of the caller. The routine removes the argument.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:79-93
; Name:  Apple, ToolboxEventMgr.a:79.
; Map:   GETKEYS and MISCMGR
;---------------------------------------------------------------------------------------------------
GetKeys:
MISCMGR:
        MOVEA.L   4(SP),A1
        LEA       KeyMap,A0
        MOVE.L    (A0)+,(A1)+                   ; 16 bytes
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   4(SP),A1                      ; A1 = the result, for the journal
        MOVEQ     #jcGetKeys,D1
        BSR.S     GetJournal
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; Button                                                                                    $00F0DA
;
; FUNCTION Button: BOOLEAN. Tells if the mouse button is down at this time.
;
; In:    MBState.B  bit 7 is 0 while the button is down
; Out:   4(SP).B  TRUE if the button is down
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:99-107
;---------------------------------------------------------------------------------------------------
Button:
        LEA       4(SP),A1                      ; A1 = the function result
        CLR.W     (A1)                          ; FALSE
        TST.B     MBState
        BMI.S     Button.itsUp                  ; the button is up
        ADDQ.B    #1,(A1)                       ; TRUE: a Boolean is the high byte of the word
Button.itsUp:
        MOVEQ     #jcButton,D1
        BRA.S     GetJournal

;---------------------------------------------------------------------------------------------------
; TickCount                                                                                 $00F0EC
;
; FUNCTION TickCount: LONGINT. Gives the number of ticks (1/60 of a second) since the system
; started. The code continues in GetJournal.
;
; In:    none
; Out:   4(SP).L  the ticks
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:114-117
;---------------------------------------------------------------------------------------------------
TickCount:
        LEA       4(SP),A1                      ; A1 = the function result
        MOVE.L    Ticks,(A1)
        MOVEQ     #jcTickCount,D1

;---------------------------------------------------------------------------------------------------
; GetJournal                                                                                $00F0F6
;
; The journal hook. Each Toolbox routine that reads the mouse, the keys, the time or an event calls
; it with the result. If the journal is on, the routine gives that result to a driver. The driver
; can record it, or replace it with a recorded one. Thus a test tool can play a session again.
;
; In:    D1.W  which routine calls: jcTickCount, jcGetMouse, jcButton, jcGetKeys or jcEvent
;        D3.W  for jcEvent: 0 = GetNextEvent, -1 = EventAvail. The other callers do not set it.
;        A1.L  the address of the result
;        JournalFlag.W  0 = off, negative = play, positive = record
;        JournalRef.W   the reference number of the driver
; Out:   the result at A1, if the driver replaces it
; Uses:  D0, A0
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:125-161
; Doc:   Inside Macintosh, Volume I, The Toolbox Event Manager
; Name:  Apple, ToolboxEventMgr.a:125
;---------------------------------------------------------------------------------------------------
GetJournal:
        MOVE.W    JournalFlag,D0
        BEQ.S     GetJournal.adios              ; the journal is off
        BPL.S     GetJournal.ItsRecord          ; positive: record
        MOVEQ     #jPlayCtl,D0
        BRA.S     GetJournal.CallJournal
GetJournal.ItsRecord:
        MOVEQ     #jRecordCtl,D0
        ; Build a parameter block of 40 bytes on the stack. It is shorter than a standard block, but
        ; the call uses only the first 36 bytes.
GetJournal.CallJournal:
        SUBA.W    #$28,SP
        LEA       ioRefNum(SP),A0
        MOVE.W    JournalRef,(A0)+
        MOVE.W    D0,(A0)+                      ; csCode
        MOVE.L    A1,(A0)+                      ; csParam: the address of the result
        MOVE.W    D1,(A0)+                      ; csParam+4: the caller
        MOVE.W    D3,(A0)+                      ; csParam+6: GetNextEvent or EventAvail
        MOVEA.L   SP,A0
        _Control
        ADDA.W    #$28,SP                       ; ADDA does not change the flags
        BNE.S     GetJournal.BadJournal         ; the driver gave an error
        RTS
GetJournal.BadJournal:
        CLR.W     JournalFlag                   ; the journal goes off
        ST        CrsrCouple                    ; the cursor follows the mouse again
GetJournal.adios:
        RTS

;---------------------------------------------------------------------------------------------------
; GetMouse                                                                                  $00F12E
;
; PROCEDURE GetMouse (VAR mouseLoc: Point). Gives the position of the mouse in the local coordinates
; of the current GrafPort. The journal driver sees the global coordinates.
;
; In:    4(SP).L  the address of the result
; Out:   the Point in the memory of the caller. The routine removes the argument.
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:169-179
;---------------------------------------------------------------------------------------------------
GetMouse:
        MOVEA.L   4(SP),A1
        MOVE.L    Mouse,(A1)                    ; global coordinates
        MOVEQ     #jcGetMouse,D1
        BSR.S     GetJournal
        MOVE.L    4(SP),-(SP)
        _GlobalToLocal
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; StillDown                                                                                 $00F144
;
; FUNCTION StillDown: BOOLEAN. Tells if the mouse button is down since the last mouse-down event. A
; mouse event in the queue shows that the user released the button.
;
; In:    none
; Out:   8(A6).B  TRUE if the button is down and the queue has no mouse event
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:187-206
;---------------------------------------------------------------------------------------------------
StillDown:
        LINK.W    A6,#-$14                      ; 20 bytes for an event record
        CLR.W     sdnResult(A6)                 ; FALSE
        SUBQ.W    #2,SP
        _Button
        TST.W     (SP)+
        BEQ.S     StillDown.SDDONE              ; the button is up
        SUBQ.W    #2,SP
        MOVE.W    #7,-(SP)                      ; mask: null, mouse-down and mouse-up events
        PEA       -sdnEvent(A6)
        _EventAvail
        TST.W     (SP)+
        BNE.S     StillDown.SDDONE              ; an event in the queue: FALSE
        ADDQ.B    #1,sdnResult(A6)              ; TRUE
StillDown.SDDONE:
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; WaitMouseUp                                                                               $00F16C
;
; FUNCTION WaitMouseUp: BOOLEAN. The same as StillDown, but if the result is FALSE, it also removes a
; mouse-up event from the queue.
;
; In:    none
; Out:   8(A6).B  TRUE if the button is down and the queue has no mouse event
; Uses:  D0-D2, A0, A1, and what an FKEY resource, ResErrProc, EjectNotify, the routine in DeskHook,
;        the window definition functions, the grafProcs of the port and the JGNEFilter procedure
;        change
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:212-228
;---------------------------------------------------------------------------------------------------
WaitMouseUp:
        LINK.W    A6,#-$14                      ; 20 bytes for an event record
        CLR.W     -(SP)
        _StillDown
        MOVE.W    (SP)+,wmuResult(A6)           ; the result of StillDown is the result here
        BNE.S     WaitMouseUp.ItStillDown       ; the button is down
        SUBQ.W    #2,SP
        MOVE.W    #4,-(SP)                      ; mask: mouse-up events only
        PEA       -wmuEvent(A6)
        _GetNextEvent                           ; the result stays on the stack, UNLK removes it
WaitMouseUp.ItStillDown:
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; EventAvail                                                                                $00F18A
;
; FUNCTION EventAvail (eventMask: INTEGER; VAR theEvent: EventRecord): BOOLEAN. Gives the next
; event, the same as GetNextEvent, but the event stays in the queue. The filter of GetNextEvent does
; not see it, and no event goes to a desk accessory.
;
; In:    8(SP).W  the mask of the event types that the caller wants
;        4(SP).L  the address of the event record
; Out:   $A(SP).B  TRUE if there is an event. GNECommon removes the arguments.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:238-240
;---------------------------------------------------------------------------------------------------
EventAvail:
        MOVEQ     #-1,D0                        ; EventAvail
        BRA.S     GNECommon

;---------------------------------------------------------------------------------------------------
; GetNextEvent                                                                              $00F18E
;
; FUNCTION GetNextEvent (eventMask: INTEGER; VAR theEvent: EventRecord): BOOLEAN. Gives the next
; event and removes it from its queue. The work is in GNECommon. After it, the filter procedure in
; JGNEFilter can change the event and the result.
;
; Before the call, the routine changes the sequence of the values on the stack. Thus the filter
; starts with the return address of the program on the top of the stack.
;
; In:    8(SP).W  the mask of the event types that the caller wants
;        4(SP).L  the address of the event record
; Out:   $A(SP).B  TRUE if the program has an event to process. The routine removes the arguments.
;                  For the filter: A1 = the event record, D0.W = the result, 4(SP).W = the result
;                  for the program
; Uses:  D0-D2, A0, A1, and what an FKEY resource, ResErrProc, EjectNotify, the routine in DeskHook,
;        the window definition functions, the grafProcs of the port and the JGNEFilter procedure
;        change
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:253-280
;---------------------------------------------------------------------------------------------------
GetNextEvent:
        MOVEM.L   (SP)+,D0-D2                   ; D0 = return address, D1 = event record, D2 = mask and the result word
        SUBQ.W    #2,SP                         ; the result word of the program
        MOVE.L    D0,-(SP)
        MOVE.L    D1,-(SP)                      ; the event record, for the filter
        MOVEM.L   D1-D2,-(SP)                   ; the arguments and the result word for GNECommon
        MOVEQ     #0,D0                         ; GetNextEvent
        BSR.S     GNECommon
        MOVE.W    (SP)+,D0                      ; the result
        MOVEA.L   (SP)+,A1                      ; A1 = the event record
        MOVE.W    D0,4(SP)                      ; the result for the program
        MOVE.L    JGNEFilter,-(SP)              ; a filter procedure?
        BNE.S     GetNextEvent.exit             ; yes: the RTS jumps to it
        ADDQ.W    #4,SP                         ; no: remove the 0
GetNextEvent.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GNECommon                                                                                 $00F1B2
;
; The body of GetNextEvent and EventAvail. The sequence of the events is always the same: first
; activate events, then the events of the queue, then update events. GetNextEvent also does work for
; the system here:
;
;  - It removes the window of the Disk Switch alert from the screen.
;  - It processes Command-Shift-digit: it calls an 'FKEY' resource or ejects a disk.
;  - If SEvtEnb is not 0, it gives the event to the Desk Manager: it can be for a desk accessory.
;  GetNextEvent and EventAvail also look one time, 20 seconds after the start or later, for an
;  internal hard disk (TryDevice).
;
; In:    D0.L  0 = GetNextEvent, -1 = EventAvail
;        8(A6).L  the address of the event record
;        $C(A6).W  the event mask
; Out:   $E(A6).B  TRUE if there is an event for the program. The routine removes the arguments.
; Uses:  D0-D2, A0, A1, and what an FKEY resource, ResErrProc, EjectNotify, the routine in DeskHook,
;        the window definition functions and the grafProcs of the port change
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:285-551
; Name:  Apple, ToolboxEventMgr.a:285
;---------------------------------------------------------------------------------------------------
GNECommon:
        LINK.W    A6,#0
        MOVEM.L   D3/A3,-(SP)
        MOVE.L    D0,D3                         ; D3 = 0 for GetNextEvent, -1 for EventAvail
        BNE.S     GNECommon.start               ; EventAvail does not repair the screen
        ; Remove a system alert: the Disk Switch alert, or the box of a system error after the
        ; command G of MicroBug without an address. Bit 7 of DSWndUpdate is 0 if this is necessary.
        ; A bug: DSHook sets bit 7 of DSAlertRect at its end ($0080D8), and this code uses it.
        ; The top of the Disk Switch alert is then -32688 and not 80. Thus all windows above it also
        ; get an update.
        BSET      #7,DSWndUpdate
        BNE.S     GNECommon.start               ; no alert: go on
        TST.B     WWExist                       ; 0 = the Window Manager works
        BNE.S     GNECommon.start               ; no windows to paint
        SUBQ.W    #4,SP                         ; save the current port
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        SUBQ.W    #4,SP                         ; the front window, for PaintBehind
        _FrontWindow
        SUBQ.W    #4,SP                         ; a region for the area of the alert
        _NewRgn
        MOVEA.L   (SP),A3                       ; A3 = the region
        PEA       DSAlertRect
        _RectRgn
        MOVE.L    A3,-(SP)
        _PaintBehind                            ; from the front window: paint all windows again in that area
        MOVE.L    A3,-(SP)
        _DisposRgn
        _SetPort                                ; the saved port
        ; 1. An activate or deactivate event?
GNECommon.start:
        CLR.W     gneResult(A6)                 ; FALSE
        MOVEA.L   gneEvent(A6),A3
        MOVE.W    gneMask(A6),D0
        MOVEA.L   A3,A0
        BSR.W     CheckActivate
        BEQ.S     GNECommon.Dormant             ; no
        ADDQ.B    #1,gneResult(A6)              ; TRUE
        BRA.S     GNECommon.PassToSystem
        ; 2. An event in the queue of the Operating System Event Manager?
GNECommon.Dormant:
        MOVE.W    gneMask(A6),D0
        MOVEA.L   A3,A0
        TST.W     D3
        BPL.S     GNECommon.DontPeek            ; GetNextEvent: remove the event
        _OSEventAvail
        BRA.S     GNECommon.GoCheckJournal
GNECommon.DontPeek:
        _GetOSEvent
GNECommon.GoCheckJournal:
        MOVEA.L   A3,A1                         ; A1 = the event, for the journal
        MOVEQ     #jcEvent,D1
        BSR.W     GetJournal
        TST.W     (A3)
        BEQ.S     GNECommon.noneYet             ; a null event
        ADDQ.B    #1,gneResult(A6)              ; TRUE
        BRA.S     GNECommon.PassToSystem
        ; 3. An update event for a window?
GNECommon.noneYet:
        MOVE.W    gneMask(A6),D0
        BTST      #updatEvt,D0                  ; does the program want update events?
        BEQ.S     GNECommon.PassToSystem        ; no
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        _CheckUpDate
        MOVE.W    (SP)+,gneResult(A6)           ; CheckUpdate tells if there is one
        ; The event is complete. EventAvail and null events do not go to the system.
GNECommon.PassToSystem:
        TST.W     D3
        BMI.S     GNECommon.DoneGNE             ; EventAvail
        TST.W     gneResult(A6)
        BEQ.S     GNECommon.DoneGNE             ; no event
        ; Is it Command-Shift-digit? D1 gets the Command, Shift and Option bits of the modifiers.
        ; The result must be 3: Command and Shift without Option. Caps Lock has no effect.
        ; A bug: the code does not look at ScrDmpEnb. In Inside Macintosh, 0 there stops this work
        ;        for all digits.
        ; The digits of the keypad also come here. A patch of 1987 examines the key code, and thus
        ; the keypad does not start an FKEY (ToolboxEventMgrPatches.a:245-250).
        MOVEQ     #$B,D1
        AND.B     evtMeta(A3),D1
        SUBQ.B    #3,D1
        BNE.S     GNECommon.TrySysEvent         ; a different event
        MOVE.B    evtMessage+3(A3),D1           ; the character, low byte of evtMessage
        SUBI.B    #$30,D1                       ; '0'
        CMPI.B    #$A,D1
        BCC.S     GNECommon.TrySysEvent         ; not a digit
        MOVE.W    (A3),D0
        SUBQ.W    #keyUpEvt,D0
        BEQ.S     GNECommon.DoneFKey            ; key up: only remove the event
        ADDQ.W    #1,D0
        BNE.S     GNECommon.TrySysEvent         ; not key down
        SUBQ.W    #4,SP
        MOVE.L    #$464B4559,-(SP)              ; 'FKEY'
        MOVE.W    D1,-(SP)                      ; resource ID = the digit
        _GetResource
        MOVE.L    (SP)+,D0
        BNE.S     GNECommon.fkey                ; the resource is there: call it
        ; There is no FKEY resource. Digits 1, 2 and 0 then eject the disk from drive 1, 2 and 3.
        CMPI.W    #2,D1
        BGT.S     GNECommon.DoneFKey            ; 3 to 9: no eject
        TST.W     D1
        BMI.S     GNECommon.DoneFKey            ; not possible: D1 is 0 to 9 here
        BNE.S     GNECommon.eject
        MOVEQ     #3,D1                         ; 0 is drive 3
GNECommon.eject:
        MOVEQ     #kEjectFromKeyboard,D2
        MOVEA.L   JDoEject,A0                   ; D1 = the drive
        JSR       (A0)
        BRA.S     GNECommon.DoneFKey
GNECommon.fkey:
        MOVEA.L   D0,A0                         ; A0 = the handle
        MOVE.L    (A0),D0
        BEQ.S     GNECommon.DoneFKey            ; purged: no call
        _HLock
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        JSR       (A0)                          ; call the code of the resource
        MOVEA.L   (SP)+,A0
        _HUnlock
        ; The event becomes a null event and the result is FALSE. Programs that look only at the
        ; record thus do not see the key.
GNECommon.DoneFKey:
        CLR.W     (A3)
        BRA.S     GNECommon.HandBySys
        ; Give the event to the Desk Manager, unless the program set SEvtEnb to 0.
GNECommon.TrySysEvent:
        TST.B     SEvtEnb
        BEQ.S     GNECommon.DoneGNE             ; the program wants all events
        SUBQ.W    #2,SP
        MOVE.L    A3,-(SP)
        _SystemEvent
        TST.W     (SP)+
        BEQ.S     GNECommon.DoneGNE             ; the event is for the program
GNECommon.HandBySys:
        CLR.W     gneResult(A6)
        ; A test that occurs one time, for GetNextEvent and EventAvail. Bit 7 of SCSIPoll = 1 shows
        ; that it is done. It waits for 20 seconds after the start. Apple's source says that a hard
        ; disk starts slowly.
GNECommon.DoneGNE:
        BTST      #7,SCSIPoll
        BNE.S     GNECommon.mouse               ; done before
        CMPI.L    #$4B0,Ticks                   ; 1200 ticks
        BCS.S     GNECommon.mouse               ; less than 20 seconds
        BSET      #7,SCSIPoll                   ; not again
        BSR.W     TryDevice
        ; Without an event, read the mouse, so that its position goes into the journal. Apple's
        ; source says that this helps a program that tracks the mouse. There is no test for
        ; QuickDraw:
        ; before InitGraf, _GetMouse uses an incorrect port address. A patch of Apple sets the port
        ; of the Window Manager first (ToolboxEventMgrPatches.a:182-203).
GNECommon.mouse:
        TST.W     (A3)
        BNE.S     GNECommon.NeverMind           ; there is an event
        PEA       Scratch8                      ; the result has no use
        _GetMouse
GNECommon.NeverMind:
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CheckActivate                                                                             $00F2F2
;
; Makes an activate or a deactivate event. These events are not in a queue: the Window Manager only
; puts the window into CurActivate or CurDeactive. Bit 31 of such a variable shows that the program
; has the event. As a signed number the variable is then negative, thus positive = an event waits.
; The deactivate event goes first.
;
; In:    D0.W  the event mask
;        D3.W  0 = GetNextEvent, -1 = EventAvail
;        A0.L  the event record
;        A3.L  the event record, again
; Out:   D1.L  -1 and Z = 0 if there is an event, 0 and Z = 1 if not
; Uses:  D0-D2, A0
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:560-617
; Name:  Apple, ToolboxEventMgr.a:560
;---------------------------------------------------------------------------------------------------
CheckActivate:
        BTST      #activateEvt,D0
        BEQ.S     CheckActivate.DoneChkActive   ; the program does not want these events
        MOVE.L    CurDeactive,D1
        BGT.S     CheckActivate.GotDActive      ; a window to deactivate
        MOVE.L    CurActivate,D1
        BLE.S     CheckActivate.DoneChkActive   ; none, or the program has it
        MOVEQ     #1,D2                         ; bit 0 of the modifiers = activate
CheckActivate.GotActCommon:
        MOVEQ     #0,D0                         ; an empty mask
        _OSEventAvail                           ; gives a null event with time, mouse and modifiers
        MOVE.W    #activateEvt,(A0)+
        MOVE.L    D1,(A0)                       ; evtMessage = the window
        ; Bit 1 of the modifiers shows a change between a program window and a system window. A
        ; system window has a negative windowKind.
        ; Compare the signs. CurDeKind has the windowKind of the previous front window, because its
        ; record is possibly not there.
        MOVE.L    CurDeactive,D0
        BEQ.S     CheckActivate.flags           ; no such window
        MOVE.W    CurDeKind,D0
        MOVE.L    CurActivate,D1
        BEQ.S     CheckActivate.flags
        MOVEA.L   D1,A0
        MOVE.W    windowKind(A0),D1
        EOR.W     D0,D1
        BPL.S     CheckActivate.flags           ; the same sign: no change
        ADDQ.W    #2,D2                         ; set bit 1
CheckActivate.flags:
        MOVE.W    evtMeta(A3),D0
        ANDI.W    #$FFFC,D0                     ; keep the other bits
        OR.W      D2,D0
        MOVE.W    D0,evtMeta(A3)
        ; GetNextEvent marks the event as done, EventAvail does not.
        TST.W     D3
        BNE.S     CheckActivate.GotDone1        ; EventAvail
        LSR.W     #1,D0                         ; carry = bit 0 = activate
        BCC.S     CheckActivate.ClearDAct
        BSET      #7,CurActivate
CheckActivate.GotDone1:
        MOVEQ     #-1,D1                        ; there is an event
        RTS
CheckActivate.DoneChkActive:
        MOVEQ     #0,D1                         ; no event
        RTS
CheckActivate.ClearDAct:
        BSET      #7,CurDeactive
        BRA.S     CheckActivate.GotDone1
CheckActivate.GotDActive:
        CLR.W     D2                            ; bit 0 = 0
        BRA.S     CheckActivate.GotActCommon

;---------------------------------------------------------------------------------------------------
; TryDevice                                                                                 $00F35C
;
; Looks for the internal hard disk and records the result in parameter RAM. The SCSI ID of the disk
; is in bits 0 to 2 of SCSIPoll. In the SE it is always 0. At the next start, the Start Manager then
; knows if it must wait for this disk. Apple's source gives the reason: the disk gets its power from
; the computer, and can be slower than the start from a floppy.
;
; The routine selects the device and sends it the command Test Unit Ready. Only the result of the
; selection counts.
;
; In:    none
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ToolboxEventMgr/ToolboxEventMgr.a:640-683
; Name:  Apple, ToolboxEventMgr.a:640
;---------------------------------------------------------------------------------------------------
TryDevice:
        ; 8 bytes of zero: a word for results, and above it the 6 bytes of the command. Test Unit
        ; Ready is all zeros.
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVE.W    #scsiGet,-(SP)                ; get the bus
        _SCSIDispatch
        TST.W     (SP)
        BNE.S     TryDevice.TryDevDone          ; the bus is busy: no record
        MOVE.B    SCSIPoll,D0                   ; the SCSI ID of the internal disk
        ANDI.B    #7,D0
        MOVE.W    D0,-(SP)
        MOVE.W    #scsiSelect,-(SP)
        _SCSIDispatch
        TST.W     (SP)
        BEQ.S     TryDevice.SelectOK            ; the device is there
        MOVEA.W   #kDisableDynWait,A0
        _InternalWait
        BRA.S     TryDevice.TryDevDone
TryDevice.SelectOK:
        PEA       2(SP)                         ; the command
        MOVE.W    #6,-(SP)                      ; its length
        MOVE.W    #scsiCmd,-(SP)
        _SCSIDispatch
        ; The bus must become free again, also after an error. The space of the command gets the
        ; status and the message.
        PEA       2(SP)                         ; address for the status
        PEA       8(SP)                         ; address for the message: 4(SP) before the PEA above
        MOVEQ     #$3C,D0                       ; wait for 60 ticks at most
        MOVE.L    D0,-(SP)
        MOVE.W    #scsiComplete,-(SP)
        _SCSIDispatch
        MOVEA.W   #kEnableDynWait,A0
        _InternalWait
TryDevice.TryDevDone:
        ADDQ.L    #8,SP
        RTS
