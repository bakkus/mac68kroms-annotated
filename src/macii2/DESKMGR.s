; DESKMGR.s
; Desk Manager (Toolbox/DeskMgr/DeskMgr.a)
; $014F94-$015298
;
; This introduction is about the 2 files DESKMGR.s and GMGR.s.
;
; DESKMGR.s is the Desk Manager. It lets a desk accessory (DA) operate in the program that is open.
; GMGR.s has calls that get objects from resources.
;
; A DA IS A DRIVER. OpenDeskAcc calls _Open with its name, and CloseDeskAcc calls _Close. The window
; of a DA has the reference number of the driver in windowKind. This number is negative, and
; windowKind of a program window is not. SearchWindow uses this to find the device control entry
; (DCE) of the DA in the unit table. IOCORE.s has more on these records.
;
; MESSAGES. The Desk Manager sends all messages to an open DA with _Control and one of these codes.
; The call is immediate, thus it does not wait in the queue of the driver.
;
;     accEvent      an event for its window
;     accRun        time for its regular work
;     accCursor     its window is in front: it can change the cursor
;     accMenu       a command from its menu. dCtlMenu of the DCE has the menu number
;     accUndo to    a command of the Edit menu
;     accClear
;
; WHO GETS AN EVENT. The Event Manager (MISCMGR.s) gives an event to SystemEvent if SEvtEnb is not
; 0. The type selects the path:
;
;     key, mouse up, network, driver    to the DA in front, if dCtlEMask of its DCE has the type
;     update, activate                  to the DA that has the window, without a look at dCtlEMask
;     new disk                          _MountVol. The program also gets the event, with the error
;                                       in the high word of the message
;     eject signal of a drive           JDoEject. The program does not get the event
;     all others                        to the program
;
; If no DA takes the event, the program gets it. A mouse-down event always goes to the program.
; FindWindow tells it that the window is a system window, and the program then calls SystemClick.
; The program must also call SystemTask in its event loop. SystemTask gives time to each open driver
; with the flag dNeedTime, not only to DAs. It does not call a driver that is busy, or a driver
; whose interval (dCtlDelay) is not at its end. MenuSelect and MenuKey in MMGR.s call
; SystemMenu, if the menu number or MBarEnable is negative. The program calls SystemEdit for its
; Edit menu.
;
; For a click in the title bar of a DA, SystemClick gives _DragWindow the rectangle of the main
; screen as the limit. The Window Manager then uses the desktop of all screens (DragTheRgn). Thus
; the user can also move a DA to a different screen.
;
; OBJECTS FROM RESOURCES. GetPattern and the 4 routines after it only call _GetResource with their
; type. The other routines do more:
;
;     GetNewWindow, GetNewCWindow    give the fields of a 'WIND' template to _NewWindow or
;                                    _NewCWindow
;     GetNewControl                  gives the fields of a 'CNTL' template to _NewControl
;     GetMenu                        puts the handle of the menu definition procedure into the menu.
;                                    The resource has the ID of the procedure in that position
;     GetNewMBar                     makes a menu list from the IDs in an 'MBAR' resource
;
; COLORS. A template and a 'MENU' resource have no colors. The colors are in a second resource with
; the same ID, and the program does not have to know it:
;
;     GetNewWindow, GetNewCWindow    'wctb', for _SetWinColor
;     GetNewControl                  'cctb', for _SetCtlColor
;     GetMenu                        'mctb', for _SetMCEntries. The entries go into the one color
;                                    table of all menus, MenuCInfo
;
; If there is no such resource, the routine does not call the trap for the colors. GetMenu looks for
; the colors only when it also gets the definition procedure. A new window or control is invisible
; until it has its colors. Then the routine shows it, if the template tells this. The template of a
; window or a control stays in memory, but the Memory Manager can purge it. GetNewMBar puts the menu
; list of the program back, but not the color table.
;
; FAULTS. SystemEvent and SystemClick have faults.

;---------------------------------------------------------------------------------------------------
; SystemEvent                                                                               $014F94
;
; Gives an event to the system if it is not for the application. The Event Manager calls it for an
; event, if SEvtEnb is not 0. The routine looks if the event is for a desk accessory (DA), and then
; sends it to the driver of the DA. For a disk event, it mounts or ejects the disk.
;
; FUNCTION SystemEvent(theEvent: EventRecord): BOOLEAN
;
; In:    4(SP).L  address of the event record
; Out:   8(SP).B  1: the system used the event, 0: it is for the application
; Uses:  D0-D2, A0, A1, and what the routine in EjectNotify changes, but not A3
; Name:  Apple, DeskMgr.a:148
; Map:   SYSTEMEVENT and DESKMGR
; Apple: Toolbox/DeskMgr/DeskMgr.a:148-225
;---------------------------------------------------------------------------------------------------
SystemEvent:
DESKMGR:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3                      ; A3 = the event, for all parts below
        CLR.W     $C(SP)                        ; result: not for the system
        SUBQ.W    #4,SP                         ; space for the port, see DoneSEvt
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.W    (A3),D0                       ; type of the event
        CMPI.W    #$C,D0
        BCC.S     DoneSEvt                      ; types 12 to 15 are for the application
        ADD.W     D0,D0
        LEA       EvtDTable(PC),A0
        ADDA.W    0(A0,D0.W),A0
deskEvtJump:
        JMP       (A0)
EvtDTable:
        DC.W      DoneSEvt-EvtDTable            ; 0 null event: no work
        DC.W      DoneSEvt-EvtDTable            ; 1 mouse down: FindWindow and SystemClick do this
        DC.W      IfTopWants-EvtDTable          ; 2 mouse up
        DC.W      IfTopWants-EvtDTable          ; 3 key down
        DC.W      IfTopWants-EvtDTable          ; 4 key up
        DC.W      IfTopWants-EvtDTable          ; 5 auto-key
        DC.W      SysUpdate-EvtDTable           ; 6 update
        DC.W      DiskHandler-EvtDTable         ; 7 disk inserted
        DC.W      SysUpdate-EvtDTable           ; 8 activate
        DC.W      DoneSEvt-EvtDTable            ; 9 not used: no work
        DC.W      IfTopWants-EvtDTable          ; 10 network
        DC.W      IfTopWants-EvtDTable          ; 11 device driver
DoneSysEvt:
        ADDQ.B    #1,$10(SP)                    ; result: the system used the event
DoneSEvt:
        _SetPort                                ; the port from the start of SystemEvent
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
IfTopWants:
        ; Keys and equivalent events: for the front window, if it is the window of a DA.
        ; A bug: there is no test for no window. A0 is then 0, and SearchWindow reads the word at
        ; $6C, a part of an interrupt vector. This word is positive for an address of the ROM
        ; or RAM, thus the result is correct, but only because of this value. A patch of
        ; Apple has the test (DeskMgrPatches.a:43-55).
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A0
        BSR.S     SearchWindow
        BNE.S     DoneSEvt                      ; no DA
        MOVE.W    (A3),D0
        MOVE.W    dCtlEMask(A1),D1              ; the events that the driver wants
        BTST      D0,D1
        BEQ.S     DoneSEvt                      ; not this one: it is for the application
        BSR.S     SendDrvrMsg
        BRA.S     DoneSysEvt

;---------------------------------------------------------------------------------------------------
; SearchWindow                                                                              $014FF4
;
; Finds the driver that has a window. A window of a DA has the reference number of its driver in its
; windowKind field, and this is negative. The unit number is the number with all bits inverted.
;
; In:    A0.L  a window
; Out:   Z     set: the window is of a driver
;        A0.L  handle of its device control entry
;        A1.L  address of the device control entry
; Uses:  D0, A0, A1
; Apple: Toolbox/DeskMgr/DeskMgr.a:228-248
;---------------------------------------------------------------------------------------------------
SearchWindow:
        MOVE.W    windowKind(A0),D0
        BPL.S     SearchWindow.noGoodSearch     ; a window of the application
        NOT.W     D0
        ASL.W     #2,D0                         ; unit number * 4
        MOVEA.L   UTableBase,A0
        MOVEA.L   0(A0,D0.W),A0                 ; handle from the unit table
        MOVEA.L   (A0),A1
        MOVEQ     #0,D0                         ; Z set: found
        RTS
SearchWindow.noGoodSearch:
        MOVEQ     #-1,D0                        ; Z clear
        RTS

;---------------------------------------------------------------------------------------------------
; SendDrvrMsg                                                                               $015010
;
; Sends an event to a DA, with the control code accEvent.
;
; In:    A1.L  device control entry of the driver
;        A3.L  address of the event record
; Out:   none
; Uses:  D0, A0
; Name:  Apple, DeskMgr.a:254
; Apple: Toolbox/DeskMgr/DeskMgr.a:251-255
;---------------------------------------------------------------------------------------------------
SendDrvrMsg:
        MOVEQ     #accEvent,D0

;---------------------------------------------------------------------------------------------------
; SendDCommon                                                                               $015012
;
; Sends a control call to a DA. The call is immediate: the Device Manager does not put it in a
; queue, thus it also gets to a driver that is busy.
;
; In:    D0.W  control code: accEvent, accRun, accCursor, accMenu, or accUndo to accClear
;        A1.L  device control entry of the driver
;        A3.L  argument: for accEvent the event record, for accMenu the menu result, for the others
;              of no use
; Out:   none. The error of _Control stays in D0, but no caller uses it.
; Uses:  D0, A0
; Name:  Apple, DeskMgr.a:257
; Apple: Toolbox/DeskMgr/DeskMgr.a:257-267
;---------------------------------------------------------------------------------------------------
SendDCommon:
        LINK.W    A6,#-$20                      ; a parameter block, not cleared
        LEA       ioRefNum-sdcPB(A6),A0
        MOVE.W    dCtlRefNum(A1),(A0)+          ; to ioRefNum
        MOVE.W    D0,(A0)+                      ; to csCode
        MOVE.L    A3,(A0)                       ; to csParam
        LEA       -sdcPB(A6),A0
        _Control  +$200                         ; _Control, immediate
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; SendRunMsg                                                                                $01502C
;
; Sends accRun to a driver: the driver can do its regular work. After it are 2 parts of SystemEvent,
; for window events and disk events.
;
; In:    A1.L  device control entry of the driver
; Out:   none
; Uses:  D0, A0
; Name:  Apple, DeskMgr.a:272
; Apple: Toolbox/DeskMgr/DeskMgr.a:272-313
;---------------------------------------------------------------------------------------------------
SendRunMsg:
        MOVEQ     #accRun,D0
        BRA.S     SendDCommon
SysUpdate:
        ; Update and activate events. The event has the window, thus the window does not have to be
        ; in front.
        MOVEA.L   evtMessage(A3),A0             ; the window
        BSR.S     SearchWindow
        BNE.S     DoneSEvt                      ; a window of the application
        BSR.S     SendDrvrMsg
        BRA.S     DoneSysEvt
DiskHandler:
        ; A disk event. If the high word of the message is 0, there is a new disk in the drive. If
        ; not, the disk driver found the eject signal of the drive.
        TST.W     evtMessage(A3)
        BEQ.S     SendRunMsg.newDisk            ; a new disk
        MOVEA.L   JDoEject,A0
        MOVE.W    evtMessage+2(A3),D1           ; drive number
        MOVEQ     #kEjectFromKeyboard,D2        ; 1: the same value as for the eject keys
        JSR       (A0)                          ; DoEject
        BRA.S     DoneSysEvt
SendRunMsg.newDisk:
        SUBA.W    #$18,SP                       ; parameter block on the stack
        MOVEA.L   SP,A0
        MOVE.W    evtMessage+2(A3),ioDrvNum(A0)
        _MountVol
        ADDA.W    #$18,SP
        MOVE.W    D0,evtMessage(A3)             ; the application finds the error from _MountVol here
        BRA.W     DoneSEvt                      ; the event also goes to the application

;---------------------------------------------------------------------------------------------------
; SystemClick                                                                               $01506A
;
; Does the work for a mouse click in a window of a DA. The window definition procedure tells the
; part of the window. A click in the title bar moves the window, and a click in the close box closes
; the DA. A click in the content goes to the DA if its window is in front. If not, the window comes
; to the front.
;
; The application can also call it with no window, for a click on the desktop. Then the routine
; calls the procedure in DeskHook.
;
; PROCEDURE SystemClick(theEvent: EventRecord; theWindow: WindowPtr)
;
; In:    8(SP).L  address of the event record
;        4(SP).L  the window, or 0
;        A5.L  the globals of the program, for the rectangle of the main screen (screenBits)
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routines in DeskHook,
;        CloseOrnHook and DragHook, an FKEY resource, ResErrProc, EjectNotify, the grafProcs of the
;        port and the JGNEFilter procedure change, but not D3, D4, A3 and A4
; Apple: Toolbox/DeskMgr/DeskMgr.a:473-637
;---------------------------------------------------------------------------------------------------
SystemClick:
        MOVEM.L   D0/D3-D4/A3-A4,-(SP)          ; the position of D0 is the space for the port
        MOVE.L    SP,-(SP)                      ; _GetPort writes into the position of D0
        _GetPort
        MOVEA.L   $18(SP),A4                    ; A4 = the window
        MOVEA.L   windowDef(A4),A3              ; A3 = handle of the window definition procedure
        MOVE.L    $1C(SP),D4                    ; D4 = the event
        MOVE.L    A4,D0
        BEQ.W     SystemClick.CheckDeskHook     ; a click on the desktop
        MOVEA.L   A4,A0
        BSR.W     SearchWindow
        BNE.S     SystemClick.DoneSClick        ; not a window of a DA
        ; A bug: D3 keeps the address of the device control entry, not its handle. The calls below
        ;        can move the entry, because the entry of a driver without dNeedLock has no lock
        ;        here. The patches and the 1994 source of Apple keep the handle
        ;        (DeskMgrPatches.a:98-137, DeskMgr.a:489).
        MOVE.L    A1,D3
        ; The window definition procedure tells in which part of the window the mouse is.
        MOVEQ     #0,D0
        MOVE.B    windowDef(A4),D0              ; the variation code is the high byte of the handle
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D0,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.W    #wHitMsg,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        ; A bug: the handle on the stack keeps the variant in its high byte. CallWindow ($00FF48)
        ;        and CallControl clear this byte before the same call. The Resource Manager compares
        ;        all 32 bits. If the variant is not 0 and the procedure is not in memory,
        ;        _LoadResource gives resNotFound, and the JSR goes to address 0. The patch for
        ;        _LoadResource removes the byte (ResourceMgrPatches.a:581-590). Only a procedure
        ;        from a file has this fault, because the 2 in the ROM always stay in memory.
        MOVE.L    A3,-(SP)
        _LoadResource                           ; load it again, if it is not in memory
        MOVEA.L   A3,A0
        _HLock
        MOVEA.L   (A3),A0
        JSR       (A0)
        MOVEA.L   A3,A0
        _HUnlock
        MOVE.L    (SP)+,D0
        BEQ.S     SystemClick.DoneSClick        ; 0: in no part
        SUBQ.W    #2,D0
        BEQ.S     SystemClick.DragClick         ; 2: in the title bar
        SUBQ.W    #2,D0
        BEQ.S     SystemClick.GoAwayClick       ; 4: in the close box
        ; In the content, the size box or the zoom box: for the DA, if its window is in front.
        CLR.L     -(SP)
        _FrontWindow
        MOVE.L    (SP)+,D0
        CMP.L     A4,D0
        BNE.S     SystemClick.NotFrontMost
        MOVEA.L   D4,A3                         ; the event
        MOVEA.L   D3,A1
        BSR.W     SendDrvrMsg
SystemClick.DoneSClick:
        _SetPort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
        ; A click on the desktop. The hook gets the full desktop without the windows as its clip
        ; region.
SystemClick.CheckDeskHook:
        TST.L     DeskHook
        BEQ.S     SystemClick.DoneSClick        ; no hook
        MOVE.L    WMgrPort,-(SP)
        _SetPort
        MOVE.L    GrayRgn,-(SP)
        _SetClip
        CLR.L     -(SP)                         ; 0: all windows are above
        _ClipAbove
        MOVEA.L   D4,A0                         ; A0 = the event
        MOVEA.L   DeskHook,A1
        MOVEQ     #-1,D0                        ; -1 tells the hook that this is a click, not a draw request
        JSR       (A1)
        BRA.S     SystemClick.DoneSClick
SystemClick.NotFrontMost:
        MOVE.L    A4,-(SP)
        _SelectWindow
        BRA.S     SystemClick.DoneSClick
SystemClick.DragClick:
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals of the application
        PEA       screenBits+6(A0)              ; screenBits.bounds, the main screen. DragTheRgn then uses the desktop of all screens
        _DragWindow
        BRA.S     SystemClick.DoneSClick
SystemClick.GoAwayClick:
        CLR.W     -(SP)
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        _TrackGoAway
        TST.B     (SP)+
        BEQ.S     SystemClick.DoneSClick        ; the user released the button at a different position
        MOVEA.L   D3,A1
        MOVE.L    CloseOrnHook,D0
        BNE.S     SystemClick.DoCloseHook       ; a special close procedure
        MOVE.W    dCtlRefNum(A1),-(SP)
        _CloseDeskAcc
        BRA.S     SystemClick.DoneSClick
SystemClick.DoCloseHook:
        MOVEA.L   D0,A0                         ; A1 = the device control entry
        JSR       (A0)
        BRA.S     SystemClick.DoneSClick

;---------------------------------------------------------------------------------------------------
; SystemTask                                                                                $01513E
;
; Gives time to the DAs and other drivers. An application calls it in its event loop. The DA in
; front can change the cursor. Then each open driver that has bit dNeedTime set gets the accRun
; call, when its interval is at its end. A driver that is busy gets no call.
;
; PROCEDURE SystemTask
;
; In:    TaskLock.7  1: a call of SystemTask is in progress
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/DeskMgr/DeskMgr.a:671-750
;---------------------------------------------------------------------------------------------------
SystemTask:
        MOVEM.L   D3/A3,-(SP)
        BSET      #7,TaskLock                   ; a DA can call SystemTask again, for example through ModalDialog
        BNE.W     SystemTask.TaskDone           ; a call is in progress: no work
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        CLR.L     -(SP)
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     SystemTask.NotSWindow         ; no window
        MOVEA.L   D0,A0
        BSR.W     SearchWindow
        BNE.S     SystemTask.NotSWindow         ; not a window of a DA
        BTST      #7,dCtlFlags+1(A1)            ; bit 7: the driver is busy
        BNE.S     SystemTask.NotSWindow
        MOVEQ     #accCursor,D0
        BSR.W     SendDCommon
        ; Look at all entries of the unit table.
SystemTask.NotSWindow:
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3                ; D3 = number of entries
SystemTask.SysTLoop:
        MOVE.L    (A3)+,D0
        BEQ.S     SystemTask.NextTSys           ; no driver in this entry
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        MOVE.W    dCtlFlags(A1),D0
        ; There are 3 tests at the same time: the driver wants time (bit 13), is open (bit 5), and
        ; is not busy (bit 7).
        ANDI.W    #$20A0,D0
        CMPI.W    #$2020,D0
        BNE.S     SystemTask.NextTSys
        MOVEQ     #0,D0
        MOVE.W    dCtlDelay(A1),D0              ; the interval in ticks
        BEQ.S     SystemTask.DoItNow            ; 0: call it each time
        ADD.L     dCtlCurTicks(A1),D0           ; time of the last call
        CMP.L     Ticks,D0
        BGT.S     SystemTask.NextTSys           ; not at this time
        MOVE.L    Ticks,dCtlCurTicks(A1)
SystemTask.DoItNow:
        BSR.W     SendRunMsg
SystemTask.NextTSys:
        SUBQ.W    #1,D3
        BGT.S     SystemTask.SysTLoop
        _SetPort
        CLR.B     TaskLock
SystemTask.TaskDone:
        MOVEM.L   (SP)+,D3/A3
        RTS

;---------------------------------------------------------------------------------------------------
; SystemMenu                                                                                $0151BA
;
; Gives a menu selection to the driver that has the menu. MenuSelect and MenuKey call it for a menu
; with a negative ID, or if MBarEnable is negative.
;
; PROCEDURE SystemMenu(menuResult: LONGINT)
;
; In:    4(SP).L  menu number in the high word, item in the low word
;        MBarEnable  0, or the menu number of the DA that has the full menu bar
; Out:   none. If no driver has the menu, there is no call.
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/DeskMgr/DeskMgr.a:815-851
;---------------------------------------------------------------------------------------------------
SystemMenu:
        MOVEM.L   A2-A3,-(SP)
        MOVE.L    $C(SP),D1
        SWAP      D1                            ; D1 = menu number
        MOVE.W    MBarEnable,D0
        BEQ.S     SystemMenu.find               ; the menu bar is of the application
        MOVE.W    D0,D1                         ; a DA has the menu bar: all menus are for it
SystemMenu.find:
        MOVEA.L   UTableBase,A2
        MOVE.W    UnitNtryCnt,D2                ; number of entries in the unit table
SystemMenu.SMLoop:
        MOVE.L    (A2)+,D0
        BEQ.S     SystemMenu.NextSM             ; no driver in this entry
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        BTST      #dOpened,dCtlFlags+1(A1)      ; the driver is open
        BEQ.S     SystemMenu.NextSM
        CMP.W     dCtlMenu(A1),D1
        BNE.S     SystemMenu.NextSM
        MOVEA.L   $C(SP),A3                     ; the argument: the menu result
        MOVEQ     #accMenu,D0
        BSR.W     SendDCommon
        BRA.S     SystemMenu.DoneSM
SystemMenu.NextSM:
        SUBQ.W    #1,D2
        BGT.S     SystemMenu.SMLoop
SystemMenu.DoneSM:
        MOVEM.L   (SP)+,A2-A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; SystemEdit                                                                                $015202
;
; Gives a command of the Edit menu to the DA in front.
;
; FUNCTION SystemEdit(editCmd: INTEGER): BOOLEAN
;
; In:    4(SP).W  0 = Undo, 2 = Cut, 3 = Copy, 4 = Paste, 5 = Clear
; Out:   6(SP).B  1: the DA got the command, 0: the front window is not of a DA, or there is none
; Uses:  D0, A0, A1
; Apple: Toolbox/DeskMgr/DeskMgr.a:861-886
;---------------------------------------------------------------------------------------------------
SystemEdit:
        CLR.W     6(SP)
        SUBQ.W    #8,SP                         ; space for the window and for the port
        PEA       4(SP)
        _GetPort
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     SystemEdit.DoneSEdit          ; no window
        MOVEA.L   D0,A0
        BSR.W     SearchWindow
        BNE.S     SystemEdit.DoneSEdit          ; not a window of a DA
        MOVE.W    8(SP),D0
        ADDI.W    #accUndo,D0                   ; the control codes have the same order as the commands
        BSR.W     SendDCommon
        ADDQ.B    #1,$A(SP)
SystemEdit.DoneSEdit:
        _SetPort
        BRA.S     twoByteExit                   ; remove 1 word of arguments

;---------------------------------------------------------------------------------------------------
; OpenDeskAcc                                                                               $015230
;
; Opens a DA and shows its window in front. A DA is a driver, thus the routine only calls _Open with
; the name.
;
; FUNCTION OpenDeskAcc(theAcc: Str255): INTEGER
;
; In:    4(SP).L  address of the name
; Out:   8(SP).W  the driver reference number, or 0 after an error
; Uses:  D0-D2, A0, A1, and what the window definition functions, the routine in DeskHook,
;        ResErrProc and the grafProcs of the port change
; Apple: Toolbox/DeskMgr/DeskMgr.a:893-931
;---------------------------------------------------------------------------------------------------
OpenDeskAcc:
        CLR.W     8(SP)                         ; result: error
        SUBA.W    #$20,SP                       ; parameter block on the stack
        MOVE.L    $24(SP),ioNamePtr(SP)
        CLR.W     ioVRefNum(SP)
        MOVE.W    #$40,ioFileType(SP)           ; ioPermssn = $40: a mark of OpenDeskAcc (DeskMgr.a:899)
        CLR.L     ioMix(SP)
        MOVEA.L   SP,A0
        _Open
        BNE.S     OpenDeskAcc.DoneOpenDAcc      ; no such driver, or error
        MOVE.W    ioRefNum(SP),D0
        MOVE.W    D0,$28(SP)
        NOT.W     D0                            ; unit number
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A1
        MOVEA.L   0(A1,D0.W),A1                 ; handle of the device control entry
        MOVEA.L   (A1),A1
        MOVE.L    dCtlWindow(A1),D0
        BEQ.S     OpenDeskAcc.DoneOpenDAcc      ; the DA has no window
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        _SelectWindow
        _ShowWindow
OpenDeskAcc.DoneOpenDAcc:
        ADDA.W    #$20,SP
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; CloseDeskAcc                                                                              $01527E
;
; Closes the driver of a DA.
;
; PROCEDURE CloseDeskAcc(refNum: INTEGER)
;
; In:    4(SP).W  the driver reference number
; Out:   none. The error of _Close stays in D0.
; Uses:  D0, A0
; Apple: Toolbox/DeskMgr/DeskMgr.a:936-946
;---------------------------------------------------------------------------------------------------
CloseDeskAcc:
        MOVE.W    4(SP),D0
        SUBA.W    #$1E,SP                       ; parameter block on the stack
        MOVE.W    D0,ioRefNum(SP)
        MOVEA.L   SP,A0
        _Close
        ADDA.W    #$1E,SP
twoByteExit:
        MOVEA.L   (SP)+,A0                      ; SystemEdit also ends here
        ADDQ.W    #2,SP
        JMP       (A0)
