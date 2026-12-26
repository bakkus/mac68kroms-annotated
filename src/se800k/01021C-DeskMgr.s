; 01021C-DeskMgr.s
; Desk Manager, and calls that get objects from resources (Toolbox/DeskMgr/DeskMgr.a, GetMgr.a)
; $01021C-$0106E4
;
; The first part of this module, up to CloseDeskAcc, is the Desk Manager. It lets a desk accessory
; (DA) operate in the program that is open. The second part starts at GetPattern.
;
; A DA IS A DRIVER. OpenDeskAcc calls _Open with its name, and CloseDeskAcc calls _Close. The window
; of a DA has the reference number of the driver in windowKind. This number is negative, and
; windowKind of a program window is not. SearchWindow uses this to find the device control entry
; (DCE) of the DA in the unit table. 002DBA-DeviceMgr.s has more on these records.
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
; WHO GETS AN EVENT. GetNextEvent gives its events to SystemEvent, if SEvtEnb is not 0. The type
; selects the path:
;
;     key, mouse up, network, driver    to the DA in front, if dCtlEMask of its DCE has the type
;     update, activate                  to the DA that has the window, without a look at dCtlEMask
;     new disk                          _MountVol. The program also gets the event, with the error
;                                       in the high word of the message
;     eject signal of a drive           JDoEject. The program does not get the event
;     all others                        to the program
;
; A mouse-down event goes to the program. FindWindow tells it that the window is a system window,
; and the program then calls SystemClick. The program must also call SystemTask in its event loop.
; SystemTask gives time to each open driver with the flag dNeedTime, not only to DAs. MenuSelect and
; MenuKey in 00C94A-MenuMgr.s call SystemMenu. The program calls SystemEdit for its Edit menu.
;
; OBJECTS FROM RESOURCES. GetPattern and the 4 routines after it only call _GetResource with their
; type. The other routines do more:
;
;     GetNewWindow, GetNewControl    give the fields of a template to _NewWindow or _NewControl.
;                                    Then they release the template
;     GetMenu                        puts the handle of the menu definition procedure into the menu.
;                                    The resource has the ID of the procedure in that position
;     GetNewMBar                     makes a menu list from the IDs in an 'MBAR' resource
;
; FAULTS. SystemEvent, SystemClick and GetMenu have faults.

;---------------------------------------------------------------------------------------------------
; SystemEvent                                                                               $01021C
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
; Apple: Toolbox/DeskMgr/DeskMgr.a:148-193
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
        BCC.S     deskDoneSEvt                  ; types 12 to 15 are for the application
        ADD.W     D0,D0
        LEA       deskEvtTable(PC),A0
        ADDA.W    0(A0,D0.W),A0
deskEvtJump:
        JMP       (A0)
deskEvtTable:
        DC.W    deskDoneSEvt-deskEvtTable       ; 0 null event: no work
        DC.W    deskDoneSEvt-deskEvtTable       ; 1 mouse down: FindWindow and SystemClick do this
        DC.W    deskIfTopWants-deskEvtTable     ; 2 mouse up
        DC.W    deskIfTopWants-deskEvtTable     ; 3 key down
        DC.W    deskIfTopWants-deskEvtTable     ; 4 key up
        DC.W    deskIfTopWants-deskEvtTable     ; 5 auto-key
        DC.W    deskSysUpdate-deskEvtTable      ; 6 update
        DC.W    deskDiskHandler-deskEvtTable    ; 7 disk inserted
        DC.W    deskSysUpdate-deskEvtTable      ; 8 activate
        DC.W    deskDoneSEvt-deskEvtTable       ; 9 not used: no work
        DC.W    deskIfTopWants-deskEvtTable     ; 10 network
        DC.W    deskIfTopWants-deskEvtTable     ; 11 device driver

;---------------------------------------------------------------------------------------------------
; DoneSysEvt                                                                                $010258
;
; Ends SystemEvent with the result 1. The entry after it, deskDoneSEvt, keeps the result as it is.
; The part deskIfTopWants gives the key, mouse-up, network (type 10) and driver events to the DA in
; front.
;
; In:    A3.L  the event
;        the stack of SystemEvent
; Out:   the end of SystemEvent
; Uses:  A0, A3. A3 gets the value of the caller of SystemEvent
; Name:  Apple, DeskMgr.a:194
; Apple: Toolbox/DeskMgr/DeskMgr.a:194-225
;---------------------------------------------------------------------------------------------------
DoneSysEvt:
        ADDQ.B    #1,$10(SP)                    ; result: the system used the event
deskDoneSEvt:
        _SetPort                                ; the port from the start of SystemEvent
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
deskIfTopWants:
        ; Keys and equivalent events: for the front window, if it is the window of a DA.
        ; A bug: there is no test for no window. A0 is then 0, and SearchWindow reads the word at
        ;        $6C, a part of an interrupt vector. This word is positive for an address of the ROM
        ;        or RAM, thus the result is correct, but only because of this value. A patch of
        ;        Apple has the test (DeskMgrPatches.a:43-55).
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A0
        BSR.S     SearchWindow
        BNE.S     deskDoneSEvt                  ; no DA
        MOVE.W    (A3),D0
        MOVE.W    dCtlEMask(A1),D1              ; the events that the driver wants
        BTST      D0,D1
        BEQ.S     deskDoneSEvt                  ; not this one: it is for the application
        BSR.S     SendDrvrMsg
        BRA.S     DoneSysEvt

;---------------------------------------------------------------------------------------------------
; SearchWindow                                                                              $01027C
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
        BPL.S     SearchWindow.notFound         ; a window of the application
        NOT.W     D0
        ASL.W     #2,D0                         ; unit number * 4
        MOVEA.L   UTableBase,A0
        MOVEA.L   0(A0,D0.W),A0                 ; handle from the unit table
        MOVEA.L   (A0),A1
        MOVEQ     #0,D0                         ; Z set: found
        RTS
SearchWindow.notFound:
        MOVEQ     #-1,D0                        ; Z clear
        RTS

;---------------------------------------------------------------------------------------------------
; SendDrvrMsg                                                                               $010298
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
; SendDCommon                                                                               $01029A
;
; Sends a control call to a DA. The call is immediate: the Device Manager does not put it in a
; queue, thus it also gets to a driver that is busy.
;
; In:    D0.W  control code: accEvent, accRun, accCursor, accMenu, or accUndo to accClear
;        A1.L  device control entry of the driver
;        A3.L  argument: for accEvent the event record, for accMenu the menu result, for the others
;        of no use
; Out:   none. The caller does not get the error.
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
        DC.W      $A204                         ; _Control, immediate
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; SendRunMsg                                                                                $0102B4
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
deskSysUpdate:
        ; Update and activate events. The event has the window, thus the window does not have to be
        ; in front.
        MOVEA.L   evtMessage(A3),A0             ; the window
        BSR.S     SearchWindow
        BNE.S     deskDoneSEvt                  ; a window of the application
        BSR.S     SendDrvrMsg
        BRA.S     DoneSysEvt
deskDiskHandler:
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
        BRA.W     deskDoneSEvt                  ; the event also goes to the application

;---------------------------------------------------------------------------------------------------
; SystemClick                                                                               $0102F2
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
        BEQ.W     SystemClick.desktop           ; a click on the desktop
        MOVEA.L   A4,A0
        BSR.W     SearchWindow
        BNE.S     SystemClick.done              ; not a window of a DA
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
        ; A bug: the handle on the stack keeps the variant in its high byte. CallWindow ($00C092)
        ;        and CallControl clear this byte before the same call. The Resource Manager
        ;        compares all 32 bits. If the variant is not 0 and the procedure is not in memory,
        ;        _LoadResource gives resNotFound, and the JSR goes to address 0. The patch for
        ;        _LoadResource removes the byte (ResourceMgrPatches.a:581-590). Only a procedure
        ;        from a file has this fault, because the 2 in the ROM always stay in memory.
        MOVE.L    A3,-(SP)
        _LoadResource                           ; load it again, if it is not in memory
        MOVEA.L   (A3),A0
        BSET      #7,(A3)                       ; lock it: bit 7 of the master pointer
        JSR       (A0)
        BCLR      #7,(A3)                       ; unlock it
        MOVE.L    (SP)+,D0
        BEQ.S     SystemClick.done              ; 0: in no part
        SUBQ.W    #2,D0
        BEQ.S     SystemClick.drag              ; 2: in the title bar
        SUBQ.W    #2,D0
        BEQ.S     SystemClick.closeBox          ; 4: in the close box
        ; In the content, the size box or the zoom box: for the DA, if its window is in front.
        CLR.L     -(SP)
        _FrontWindow
        MOVE.L    (SP)+,D0
        CMP.L     A4,D0
        BNE.S     SystemClick.notInFront
        MOVEA.L   D4,A3                         ; the event
        MOVEA.L   D3,A1
        BSR.W     SendDrvrMsg
SystemClick.done:
        _SetPort
        MOVEM.L   (SP)+,D3-D4/A3-A4
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
        ; A click on the desktop. The hook gets the full desktop without the windows as its clip
        ; region.
SystemClick.desktop:
        TST.L     DeskHook
        BEQ.S     SystemClick.done              ; no hook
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
        BRA.S     SystemClick.done
SystemClick.notInFront:
        MOVE.L    A4,-(SP)
        _SelectWindow
        BRA.S     SystemClick.done
SystemClick.drag:
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals of the application
        PEA       screenBits+6(A0)              ; screenBits.bounds, the limit for the mouse
        _DragWindow
        BRA.S     SystemClick.done
SystemClick.closeBox:
        CLR.W     -(SP)
        MOVE.L    A4,-(SP)
        MOVEA.L   D4,A0
        MOVE.L    evtMouse(A0),-(SP)
        _TrackGoAway
        TST.B     (SP)+
        BEQ.S     SystemClick.done              ; the user released the button at a different position
        MOVEA.L   D3,A1
        MOVE.L    CloseOrnHook,D0
        BNE.S     SystemClick.callHook          ; a special close procedure
        MOVE.W    dCtlRefNum(A1),-(SP)
        _CloseDeskAcc
        BRA.S     SystemClick.done
SystemClick.callHook:
        MOVEA.L   D0,A0                         ; A1 = the device control entry
        JSR       (A0)
        BRA.S     SystemClick.done

;---------------------------------------------------------------------------------------------------
; SystemTask                                                                                $0103C6
;
; Gives time to the DAs and other drivers. An application calls it in its event loop. The DA in
; front can change the cursor. Then each open driver that has bit dNeedTime set gets the accRun
; call, when its interval is at its end.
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
        BNE.W     SystemTask.done               ; a call is in progress: no work
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        CLR.L     -(SP)
        _FrontWindow
        MOVE.L    (SP)+,D0
        BEQ.S     SystemTask.allDrivers         ; no window
        MOVEA.L   D0,A0
        BSR.W     SearchWindow
        BNE.S     SystemTask.allDrivers         ; not a window of a DA
        BTST      #7,dCtlFlags+1(A1)            ; bit 7: the driver is busy
        BNE.S     SystemTask.allDrivers
        MOVEQ     #accCursor,D0
        BSR.W     SendDCommon
        ; Look at all entries of the unit table.
SystemTask.allDrivers:
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D3                ; D3 = number of entries
SystemTask.nextDriver:
        MOVE.L    (A3)+,D0
        BEQ.S     SystemTask.skip               ; no driver in this entry
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        MOVE.W    dCtlFlags(A1),D0
        ; There are 3 tests at the same time: the driver wants time (bit 13), is open (bit 5), and
        ; is not busy (bit 7).
        ANDI.W    #$20A0,D0
        CMPI.W    #$2020,D0
        BNE.S     SystemTask.skip
        MOVEQ     #0,D0
        MOVE.W    dCtlDelay(A1),D0              ; the interval in ticks
        BEQ.S     SystemTask.run                ; 0: call it each time
        ADD.L     dCtlCurTicks(A1),D0           ; time of the last call
        CMP.L     Ticks,D0
        BGT.S     SystemTask.skip               ; not at this time
        MOVE.L    Ticks,dCtlCurTicks(A1)
SystemTask.run:
        BSR.W     SendRunMsg
SystemTask.skip:
        SUBQ.W    #1,D3
        BGT.S     SystemTask.nextDriver
        _SetPort
        CLR.B     TaskLock
SystemTask.done:
        MOVEM.L   (SP)+,D3/A3
        RTS

;---------------------------------------------------------------------------------------------------
; SystemMenu                                                                                $010442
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
SystemMenu.nextDriver:
        MOVE.L    (A2)+,D0
        BEQ.S     SystemMenu.skip               ; no driver in this entry
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A1
        BTST      #dOpened,dCtlFlags+1(A1)      ; the driver is open
        BEQ.S     SystemMenu.skip
        CMP.W     dCtlMenu(A1),D1
        BNE.S     SystemMenu.skip
        MOVEA.L   $C(SP),A3                     ; the argument: the menu result
        MOVEQ     #accMenu,D0
        BSR.W     SendDCommon
        BRA.S     SystemMenu.done
SystemMenu.skip:
        SUBQ.W    #1,D2
        BGT.S     SystemMenu.nextDriver
SystemMenu.done:
        MOVEM.L   (SP)+,A2-A3
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; SystemEdit                                                                                $01048A
;
; Gives a command of the Edit menu to the DA in front.
;
; FUNCTION SystemEdit(editCmd: INTEGER): BOOLEAN
;
; In:    4(SP).W  0 = Undo, 2 = Cut, 3 = Copy, 4 = Paste, 5 = Clear
; Out:   6(SP).B  1: the DA got the command, 0: the front window is of the application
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
        BEQ.S     SystemEdit.done               ; no window
        MOVEA.L   D0,A0
        BSR.W     SearchWindow
        BNE.S     SystemEdit.done               ; not a window of a DA
        MOVE.W    8(SP),D0
        ADDI.W    #accUndo,D0                   ; the control codes have the same order as the commands
        BSR.W     SendDCommon
        ADDQ.B    #1,$A(SP)
SystemEdit.done:
        _SetPort
        BRA.S     twoByteExit                   ; remove 1 word of arguments

;---------------------------------------------------------------------------------------------------
; OpenDeskAcc                                                                               $0104B8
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
        BNE.S     OpenDeskAcc.done              ; no such driver, or error
        MOVE.W    ioRefNum(SP),D0
        MOVE.W    D0,$28(SP)
        NOT.W     D0                            ; unit number
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A1
        MOVEA.L   0(A1,D0.W),A1                 ; handle of the device control entry
        MOVEA.L   (A1),A1
        MOVE.L    dCtlWindow(A1),D0
        BEQ.S     OpenDeskAcc.done              ; the DA has no window
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        _SelectWindow
        _ShowWindow
OpenDeskAcc.done:
        ADDA.W    #$20,SP
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; CloseDeskAcc                                                                              $010506
;
; Closes the driver of a DA.
;
; PROCEDURE CloseDeskAcc(refNum: INTEGER)
;
; In:    4(SP).W  the driver reference number
; Out:   none. The caller does not get the error.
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
getResCommon:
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
; Gets a cursor ('CURS') by its ID. The work is in getResCommon.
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
        BRA.S     getResCommon

;---------------------------------------------------------------------------------------------------
; GetString                                                                                 $010542
;
; Gets a string ('STR ') by its ID. The work is in getResCommon.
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
        BRA.S     getResCommon

;---------------------------------------------------------------------------------------------------
; GetIcon                                                                                   $01054A
;
; Gets an icon ('ICON') by its ID. The work is in getResCommon.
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
        BRA.S     getResCommon

;---------------------------------------------------------------------------------------------------
; GetPicture                                                                                $010552
;
; Gets a picture ('PICT') by its ID. The work is in getResCommon.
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
        BRA.S     getResCommon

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
; Out:   14(SP).L  the window, or 0 if there is no template
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:188-315 (the 1994 code is much longer)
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
        BEQ.S     GetNewWindow.done             ; no template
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
GetNewWindow.done:
        MOVEA.L   (SP)+,A3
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
; Out:   10(SP).L  the control, or 0 if there is no template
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
        BEQ.S     GetNewControl.done            ; no template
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
GetNewControl.done:
        MOVEA.L   (SP)+,A3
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
; Uses:  D0-D2, A0, A1, and what the menu definition procedure and ResErrProc change, but not A3
; Apple: Toolbox/GetMgr/GetMgr.a:454-541
;---------------------------------------------------------------------------------------------------
GetMenu:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVE.W    ResLoad,-(SP)                 ; for the exit
        MOVEQ     #0,D0                         ; do not load it
        BSR.S     DoTheGet
        BEQ.S     GetMenu.done                  ; no such menu
        MOVE.L    (A3),D0
        BEQ.S     GetMenu.load                  ; not in memory
        CLR.L     -(SP)                         ; space for the type
        MOVEA.L   (A3),A0
        MOVE.L    menuDefHandle(A0),-(SP)       ; a handle, or an ID in the high word
        CLR.L     -(SP)                         ; the ID is not necessary
        PEA       8(SP)                         ; the type goes into the space above
        CLR.L     -(SP)                         ; the name is not necessary
        _GetResInfo
        MOVE.L    (SP)+,D0
        CMPI.L    #'MDEF',D0
        BEQ.S     GetMenu.done                  ; the menu is complete
        BRA.S     GetMenu.getMDEF
GetMenu.load:
        MOVEQ     #1,D0                         ; load it
        BSR.S     DoTheGet
        BEQ.S     GetMenu.done
        ; Put the handle of the definition procedure into the menu.
GetMenu.getMDEF:
        SUBQ.W    #4,SP
        MOVE.L    #'MDEF',-(SP)
        MOVEA.L   (A3),A0
        MOVE.W    menuDefHandle(A0),-(SP)       ; the ID
        MOVE.W    #-1,RomMapInsert              ; look in the ROM resources also, and load the resource
        _GetResource
        MOVEA.L   (A3),A0                       ; read the address again: the menu can be at a new position
        MOVE.L    (SP)+,menuDefHandle(A0)
        MOVE.L    A3,-(SP)
        _CalcMenuSize
GetMenu.done:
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
;        Z     set: no such menu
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
        BEQ.S     GetNewMBar.restore            ; no such ID
        MOVEQ     #0,D3                         ; D3 = index of the menu
        ; The loop puts in at least 1 menu. It does not look for a count of 0.
GetNewMBar.nextMenu:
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
        BLT.S     GetNewMBar.nextMenu
        SUBQ.W    #4,SP
        _GetMenuBar
        MOVE.L    (SP)+,gmbResult(A6)           ; the result: a copy of the new list
        MOVE.L    A3,-(SP)
        _ReleaseResource
GetNewMBar.restore:
        MOVE.L    (SP),-(SP)                    ; put the first list back
        _SetMenuBar
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)
