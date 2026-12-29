; DMGR.s
; Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
; $00EECA-$00FBB6
;
; The Dialog Manager makes a window with items in it: buttons, text, icons and pictures. The window
; gets its content from a list. Programs call this module through traps. The other parts of this ROM
; do not call it. The Window Manager, the Control Manager and TextEdit do most of the work.
;
; THE DIALOG RECORD. It starts with a window record, thus a pointer to a dialog is also a pointer to
; a window. These fields come after the window record:
;
;     items      $9C  handle of the item list
;     teHandle   $A0  the TextEdit record
;     editField  $A4  the active editText item, from 0, or -1 if there is none
;     aDefItem   $A8  the default button, from 1
;
; THE ITEM LIST is a 'DITL' resource or a copy of it. Its first word is the number of items minus 1.
; Each item starts at an even offset:
;
;     0   long       a handle, 0 in the resource
;     4   rectangle  its position in the window
;     12  byte       the type. Bit 7 = itemDisable: the program does not get the item number
;     13  byte       the length of the data, and then the data
;
; The type gives the meaning of the data and the handle:
;
;     button, check box, radio button    data: the title           handle: the control
;     control from a resource            data: ID of the 'CNTL'    handle: the control
;     statText, editText                 data: the first text      handle: a block with the text
;     iconItem, picItem                  data: ID of the resource  handle: the 'ICON' or 'PICT'
;     userItem                           data: none                "handle": the draw procedure
;
; NewDialog makes these objects and writes their handles into the list. Thus GetNewDialog and the
; alerts give it a copy of the 'DITL'. SetDItem gives a userItem its draw procedure. The list has no
; flag for a hidden item: HideDItem moves the item $4000 points to the right.
; The internal routines count the items from 0, and the traps count them from 1. Only FindDItem
; gives a number from 0 to the program.
;
; ONE TEXTEDIT RECORD is sufficient for all editText items. The active item puts its text handle and
; its rectangle there, and TextEdit works directly on the text of the item (DlgSetItNew).
; DlgDrawItem draws all other text with TextBox. It puts the 4 texts of ParamText in a copy of it.
;
; HOW A CALL WORKS. DlgStdEntry makes the same stack frame for almost all traps, and DlgStdExit
; removes it. BeginInWind sets the port of the dialog and locks the item list. If no editText item
; is active, it makes the first one in view active. DlgEndInWind sets the port of the caller again
; and unlocks the list. NxtItem and GetDLItem find an item and copy its rectangle into the frame.
; For an operation on all items, DlgScanItems goes through the list. D4 selects the operation:
;
;     InitSw      NewDialog: make the objects of the items
;     DrawSw      DrawDialog: draw the items
;     UpdateSw    UpdtDialog: draw only the items that touch a region
;     DispSw      CloseDialog: release the texts
;     LoadLockSw  CouldDialog, CouldAlert: read the resources and prevent a purge
;     FreeSw      FreeDialog, FreeAlert: permit the purge again
;
; EVENTS. ModalDialog is a loop. It gets an event and gives it to the filter of the program, or to
; DlgDefaultFilter, which looks for the Return and Enter keys. If the filter does not end the loop,
; IsDialogEvent examines the event. An event for a dialog goes to DialogSelect. The loop ends when
; the filter or DialogSelect gives an item. An event that is not for a dialog has no effect, but a
; click makes a beep. A program can also call IsDialogEvent and DialogSelect in its event loop.
; DlgHandleEvent does the work of DialogSelect:
;
;     update         _BeginUpDate, _DrawDialog, _EndUpDate
;     activate       show or remove the selection in the active text
;     key            Tab selects the next editText item. TextEdit gets all other keys
;     mouse down     _TrackControl for a control, _TEClick for an editText item
;     all others     _TEIdle
;
; ALERTS. An alert is a dialog that CmnAlert makes from an 'ALRT' template, shows with ModalDialog,
; and removes. An alert has 4 stages. If the last alert had the same ID, the stage increases, up to
; the last one. ANumber keeps the ID, and ACount has the stage of the next alert with this ID. The
; template has 4 bits for each stage, and the first stage is in the low bits:
;
;     bits 0-1    the sound number for the procedure in DABeeper. InitDialogs puts Zounds there
;     bit 2       1 = show the box
;     bit 3       the default button: 0 = item 1, 1 = item 2
;
; CmnAlert draws the thick frame of the default button only one time, and an update does not draw it
; again. A dialog that is not an alert does not get this frame.
;
; WHERE TO START. Read NewDialog, BeginInWind, DlgScanItems with DlgItemAction, and GetDLItem. Then
; read ModalDialog, DialogSelect and DlgHandleEvent.
;
; FAULTS. IsDialogEvent, DialogSelect, CouldDialog, CouldAlert, DlgScanAndWDEF, ParamText, SetIText,
; DlgDrawItem and DlgSetItNew have faults. GetHT, DlgDefaultFilter, CmnAlert, GetILCopy,
; SelIText and GetNewDialog have faults too.

AlertIconBox:
DMGR:
        ; The rectangle of the icon in an alert box, 32 by 32 points. The Dialog Manager starts here:
        ; only its alert routine uses this rectangle and the string after it. Apple's map of the ROM
        ; names this address DMGR and IAPPEND.
        DC.W      10,20,42,52                   ; top, left, bottom, right
AlertNoTitle:
        ; The title of an alert box: an empty string. The byte after the length has no function.
        DC.B      0,0

;---------------------------------------------------------------------------------------------------
; InitDialogs                                                                               $00EED4
;
; Gives the variables of the Dialog Manager their start values. There is no last alert, the alert
; sound is the standard one, and the 4 texts of ParamText are empty.
;
; In:    4(SP).L  the procedure that "Resume" in the system error box starts, or 0
; Out:   RestProc  this procedure
;        ANumber, ACount  no last alert, and the count is 0
;        DABeeper  the address of Zounds
;        DAStrings  0 in each of the 4 longs: no texts
;        DlgFont  0, the system font
; Uses:  D0, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:417-438
;---------------------------------------------------------------------------------------------------
InitDialogs:
        BSR.W     DlgStdEntry
        MOVE.L    indResume(A6),RestProc        ; "Resume" in the system error box jumps there
        CLR.W     ACount
        ST        ANumber                       ; $FF in the high byte: an alert ID that is not in use
        ; DABeeper and the 4 handles of DAStrings are one after the other. Thus one pointer sets all
        ; 5.
        LEA       DABeeper,A0
        LEA       Zounds(PC),A1
        MOVE.L    A1,(A0)+
        CLR.L     (A0)+                         ; DAStrings: the texts for ^0 to ^3
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.W     DlgFont
        MOVEQ     #4,D0                         ; size of the argument
        BRA.W     DlgStdExit

;---------------------------------------------------------------------------------------------------
; Zounds                                                                                    $00EF02
;
; The standard sound procedure for alerts. The sound number is the number of beeps. 0 is silent.
;
; Name:  Apple, DialogMgr.a:446
; In:    4(SP).W  the sound number, 0 to 3
; Out:   none
; Uses:  D0, D2, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:446-459
;---------------------------------------------------------------------------------------------------
Zounds:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVE.W    (SP)+,D2                      ; number of beeps. The move also sets the condition for the BEQ
Zounds.beep:
        BEQ.S     Zounds.done                   ; no more beeps
        ; The loop keeps its count in D2 and its return address in A1. A trap can change these
        ; registers, but SystemBeep in this ROM saves them. A new SystemBeep must save them too. The
        ; Zounds of 1994 keeps the 2 values on the stack (DialogMgrPatches.a:89-128).
        MOVE.W    #3,-(SP)                      ; duration of the beep
        _SysBeep
        MOVEA.W   #6,A0                         ; 100 ms without sound
        _Delay
        SUBQ.W    #1,D2                         ; its condition codes go to the BEQ
        BRA.S     Zounds.beep
Zounds.done:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; DlgDefaultFilter                                                                          $00EF1A
;
; The event filter of ModalDialog when the caller gives none. The Return key and the Enter key
; operate the default button. The button flashes, and the filter returns its item number. The effect
; is the same as a click, but the routine does not test if the button is active and in view. After
; the flash, the button is active. There is also no test for a default item that is not in the list.
; The filter then returns its number too, for example 0.
;
; Name:  ours
; In:    4(SP).L  address of a word for the item number
;        8(SP).L  the event record
;        $C(SP).L  the dialog
; Out:   $10(SP).B  1 = ModalDialog must stop with this item, 0 = continue with the event
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change, but not D3-D7 and
;        A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, ModalDialog
;---------------------------------------------------------------------------------------------------
DlgDefaultFilter:
        BSR.W     DlgStdEntry
        MOVEA.L   dfDialog(A6),A4
        BSR.W     BeginInWind                   ; set its port and lock its item list
        CLR.W     dfResult(A6)                  ; the result is 0: continue
        MOVEA.L   dfEvent(A6),A0
        CMPI.W    #keyDwnEvt,(A0)               ; evtNum. An autoKey event does not count
        BNE.S     DlgDefaultFilter.done         ; not a key
        CMPI.B    #$03,evtMessage+3(A0)         ; the Enter key
        BEQ.S     DlgDefaultFilter.defaultKey
        CMPI.B    #$D,evtMessage+3(A0)          ; the Return key
        BNE.S     DlgDefaultFilter.done         ; a different key
DlgDefaultFilter.defaultKey:
        MOVE.W    aDefItem(A4),D3
        MOVEA.L   dfItem(A6),A1
        MOVE.W    D3,(A1)                       ; return its number
        SUBQ.W    #1,D3                         ; the item list counts from 0
        BSR.W     GetDLItem                     ; A2 = the item
        BSR.W     GetHT                         ; D0 = its type, A0 = its handle
        ANDI.W    #7,D0                         ; remove itemDisable and the other type bits
        CMPI.W    #ctrlItem,D0                  ; ctrlItem and btnCtrl, which is 0
        BNE.S     DlgDefaultFilter.hit          ; not a button: no flash
        ; The test of itemDisable is only for buttons. A default item of a different type ends the
        ; dialog also when it has itemDisable. Inside Macintosh gives only an
        ; enabled item.
        MOVE.B    itmType(A2),D0
        BMI.S     DlgDefaultFilter.done         ; itemDisable: the filter does not use the key
        ; The code pushes the arguments of 2 HiliteControl calls together. The first call removes
        ; its set, and the button becomes dark. The other set stays on the stack for the last call:
        ; the same control, part 0.
        MOVE.L    A0,-(SP)
        CLR.W     -(SP)
        MOVE.L    A0,-(SP)
        MOVE.W    #inButton,-(SP)
        _HiliteControl
        MOVEA.W   #8,A0                         ; 133 ms
        _Delay
        _HiliteControl                          ; part 0: no highlight
DlgDefaultFilter.hit:
        ADDQ.B    #1,dfResult(A6)               ; the result is 1: stop
DlgDefaultFilter.done:
        BSR.W     DlgEndInWind                  ; set the old port and unlock the list
        MOVEQ     #$C,D0                        ; size of the arguments
        BRA.W     DlgStdExit

;---------------------------------------------------------------------------------------------------
; StopAlert                                                                                 $00EF8A
;
; Shows an alert with the stop icon, 'ICON' 0. See CmnAlert.
;
; In:    4(SP).L  event filter for ModalDialog, or 0
;        8(SP).W  ID of the 'ALRT' template
; Out:   $A(SP).W  the item that ModalDialog returns, or -1 if there was no box
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:473-475
;---------------------------------------------------------------------------------------------------
StopAlert:
        MOVEQ     #stopIcon,D0
        BRA.S     CmnAlert

;---------------------------------------------------------------------------------------------------
; NoteAlert                                                                                 $00EF8E
;
; Shows an alert with the note icon, 'ICON' 1. See CmnAlert.
;
; In:    4(SP).L  event filter for ModalDialog, or 0
;        8(SP).W  ID of the 'ALRT' template
; Out:   $A(SP).W  the item that ModalDialog returns, or -1 if there was no box
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:486-488
;---------------------------------------------------------------------------------------------------
NoteAlert:
        MOVEQ     #noteIcon,D0
        BRA.S     CmnAlert

;---------------------------------------------------------------------------------------------------
; CautionAlert                                                                              $00EF92
;
; Shows an alert with the caution icon, 'ICON' 2. See CmnAlert.
;
; In:    4(SP).L  event filter for ModalDialog, or 0
;        8(SP).W  ID of the 'ALRT' template
; Out:   $A(SP).W  the item that ModalDialog returns, or -1 if there was no box
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:499-501
;---------------------------------------------------------------------------------------------------
CautionAlert:
        MOVEQ     #cautionIcon,D0
        BRA.S     CmnAlert

;---------------------------------------------------------------------------------------------------
; Alert                                                                                     $00EF96
;
; Shows an alert without an icon. The code continues into CmnAlert.
;
; In:    4(SP).L  event filter for ModalDialog, or 0
;        8(SP).W  ID of the 'ALRT' template
; Out:   $A(SP).W  the item that ModalDialog returns, or -1 if there was no box
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:525-526
;---------------------------------------------------------------------------------------------------
Alert:
        MOVEQ     #-1,D0                        ; no icon

;---------------------------------------------------------------------------------------------------
; CmnAlert                                                                                  $00EF98
;
; Shows an alert box and waits until ModalDialog gives an item. An alert has 4 stages. The stage
; increases each time that the same alert occurs one after the other. The stage controls the sound,
; the box and the default button.
;
; Name:  Apple, DialogMgr.a:527
; In:    D0.W  ID of the 'ICON', or -1 for no icon
;        4(SP).L  event filter for ModalDialog, or 0
;        8(SP).W  ID of the 'ALRT' template
; Out:   $A(SP).W  the item that ModalDialog returns, or -1 if there was no box
;        ANumber, ACount  this alert and the next value of its count, 1 to 3
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:527-678
; Doc:   Inside Macintosh I, The Dialog Manager, Alerts
;---------------------------------------------------------------------------------------------------
CmnAlert:
        BSR.W     DlgStdEntry
        MOVE.W    D0,D3                         ; the icon
        ; Read the template and find the stage. If there is no such 'ALRT', A1 comes from address 0:
        ; there is no test for this error.
        MOVE.W    IDNumber(A6),D0
        BSR.W     GetAHndl                      ; A2 = its handle, locked, A1 = its address
        MOVE.W    ACount,D0
        MOVE.W    IDNumber(A6),D1
        CMP.W     ANumber,D1                    ; the same alert as the last time?
        BEQ.S     CmnAlert.stage                ; yes: ACount is the stage
        MOVE.W    D1,ANumber
        MOVEQ     #0,D0                         ; a new alert starts at 0
CmnAlert.stage:
        MOVE.W    D0,ACount
        MOVE.W    aStages(A1),D4                ; 4 bits for each stage, the first in the low bits
CmnAlert.shift:
        SUBQ.W    #1,D0
        BLT.S     CmnAlert.stageReady           ; the low bits of D4 are the correct ones
        LSR.W     #4,D4
        BRA.S     CmnAlert.shift
CmnAlert.stageReady:
        ANDI.W    #$F,D4
        ; Make the sound. Sound without a box is possible.
        MOVE.L    D4,D0
        ANDI.W    #3,D0                         ; bits 0 and 1: the sound number
        BSR.W     CallSound
        BTST      #dmAlertBoxBit,D4
        BNE.S     CmnAlert.box
        MOVE.W    MinusOne,ABResult(A6)         ; no box: the result is -1
        BRA.W     CmnAlert.unlock
        ; Remove the clicks and keys that the user made before the alert. The mask has events 0 to
        ; 8, but FlEvtMask in _FlushEvents does not let it remove disk events.
CmnAlert.box:
        MOVE.L    #FEMask,D0
        _FlushEvents
        ; Open the box.
        MOVE.W    aItems(A1),D0
        BSR.W     GetILCopy                     ; A0 = a copy of the item list
        MOVEA.L   (A2),A1                       ; GetILCopy changes A1: get the address again
        SUBQ.W    #4,SP
        CLR.L     -(SP)                         ; NewDialog allocates the window record
        PEA       (A1)                          ; bounds
        PEA       AlertNoTitle(PC)              ; an empty title
        ST        -(SP)                         ; show it
        MOVE.W    #dBoxProc,-(SP)
        MOVE.L    MinusOne,-(SP)                ; in front of all windows
        CLR.W     -(SP)                         ; no close box
        CLR.L     -(SP)                         ; refCon
        MOVE.L    A0,-(SP)                      ; the item list
        _NewDialog
        MOVEA.L   (SP),A4                       ; A4 = the dialog. It stays on the stack for SetPort
        PEA       -dmOldPort(A6)
        _GetPort
        _SetPort
        ; Draw the icon.
        TST.W     D3
        BMI.S     CmnAlert.makeDefault          ; no icon
        SUBQ.W    #4,SP
        MOVE.W    D3,-(SP)                      ; icon ID
        _GetIcon
        MOVE.L    (SP)+,D0
        BEQ.S     CmnAlert.makeDefault          ; no such icon: continue without it
        PEA       DMGR(PC)                      ; the icon rectangle: top 10, left 20, bottom 42, right 52
        MOVE.L    D0,-(SP)
        _PlotIcon
        ; Find the default button and draw a thick frame around it. DialogSelect does not draw this
        ; frame again after an update.
CmnAlert.makeDefault:
        ASR.W     #dmAlertDefBit,D4             ; 0 or 1
        ADDQ.W    #1,D4                         ; 1 = OK, 2 = Cancel
        MOVE.W    D4,aDefItem(A4)
        MOVE.L    A4,-(SP)
        MOVE.W    D4,-(SP)
        PEA       -dmScratch(A6)
        MOVE.L    (SP),-(SP)                    ; the type and the handle go to the same location: not used
        PEA       -dmCurRect(A6)
        _GetDItem
        LEA       -dmCurRect(A6),A0
        MOVEQ     #3,D0                         ; pen size
        MOVEQ     #$10,D1                       ; width of the circular corners
        MOVEQ     #4,D2                         ; the frame is 4 pixels out of the button
        BSR.W     FrameOut
        ; Wait for a button, then remove the box.
        MOVE.L    ABAction(A6),-(SP)            ; the event filter
        PEA       ABResult(A6)                  ; the result of the alert
        _ModalDialog
        MOVE.L    -dmOldPort(A6),-(SP)
        _SetPort
        MOVE.L    A4,-(SP)
        _DisposDialog
        ; If the next alert has the same ID, it uses the increased count.
CmnAlert.unlock:
        MOVEA.L   A2,A0
        _HUnlock
        MOVE.W    ACount,D1
        ADDQ.W    #1,D1
        CMPI.W    #4,D1
        BLT.S     CmnAlert.setStage             ; the stage was 0, 1 or 2
        MOVEQ     #3,D1                         ; stay at the maximum
CmnAlert.setStage:
        MOVE.W    D1,ACount
        MOVEQ     #6,D0                         ; size of the arguments
        BRA.S     DlgExitHop1

;---------------------------------------------------------------------------------------------------
; GetILCopy                                                                                 $00F08A
;
; Makes a copy of a 'DITL'. The Dialog Manager changes the list while the dialog is open, because it
; puts handles in the items. The 'DITL' in memory must stay the same for the next dialog.
;
; Name:  Apple, DialogMgr.a:692
; In:    D0.W  ID of the 'DITL'
; Out:   A0  handle of the copy
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:692-715
;---------------------------------------------------------------------------------------------------
GetILCopy:
        SUBQ.W    #4,SP
        MOVE.L    #'DITL',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        _HandToHand                             ; A0 = a copy. There is no test for an error
        RTS

;---------------------------------------------------------------------------------------------------
; CallSound                                                                                 $00F09C
;
; Calls the sound procedure with a sound number. If the program has removed the procedure, there is
; no sound.
;
; In:    D0.W  the sound number, 0 to 3
; Out:   none
; Uses:  none
; Apple: Toolbox/DialogMgr/DialogMgr.a:723-732
;---------------------------------------------------------------------------------------------------
CallSound:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.L    DABeeper,D1
        BEQ.S     CallSound.done                ; no procedure: silent
        MOVE.W    D0,-(SP)                      ; its argument. The procedure removes it
        MOVEA.L   D1,A0
        JSR       (A0)
CallSound.done:
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; GetNewDialog                                                                              $00F0B2
;
; Makes a dialog window from a 'DLOG' template and its 'DITL' item list. It pushes the fields of the
; template as arguments and calls NewDialog.
;
; In:    4(SP).L  the window that will be in front of this one, or -1 for the front
;        8(SP).L  memory for the dialog record, or 0
;        $C(SP).W  ID of the 'DLOG'
; Out:   $E(SP).L  the dialog
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:746-788
;---------------------------------------------------------------------------------------------------
GetNewDialog:
        BSR.W     DlgStdEntry
        ; If there is no such 'DLOG', A1 comes from address 0: there is no test for this error.
        MOVE.W    gndID(A6),D0
        BSR.W     GetDHndl                      ; A2 = the handle of the template, locked, A1 = its address
        SUBQ.W    #4,SP
        MOVE.L    gndStorage(A6),-(SP)          ; wStorage
        MOVE.L    A1,-(SP)                      ; dBounds is the first field
        PEA       dTitle(A1)
        ADDQ.L    #dWindProc,A1
        ; The template has these fields in the order of the stack. One long move pushes 2 arguments.
        MOVE.L    (A1)+,-(SP)                   ; procID and the visible flag
        MOVE.L    gndBehind(A6),-(SP)
        MOVE.W    (A1)+,-(SP)                   ; goAway
        MOVE.L    (A1)+,-(SP)                   ; refCon
        MOVE.W    (A1)+,D0                      ; dItems: the ID of the item list
        BSR.S     GetILCopy
        MOVE.L    A0,-(SP)
        _NewDialog
        MOVEA.L   A2,A0
        _HUnlock
        MOVE.L    (SP)+,gndResult(A6)
        MOVEQ     #$A,D0                        ; size of the arguments
DlgExitHop1:
        ; DlgStdExit is too far for a short branch. The code goes there through a chain of short
        ; branches at the ends of the routines. Each one is 2 bytes shorter than a long branch.
        BRA.S     DlgExitHop2                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; NewDialog                                                                                 $00F0EA
;
; Makes a dialog: it opens the window, adds one empty TextEdit record for all the editText items,
; and prepares the items of the list. NewControl draws the controls in a visible window.
; DialogSelect draws the other items when it gets the update event.
;
; In:    4(SP).L  the item list
;        8(SP).L  refCon
;        $C(SP).B  1 = the window has a close box
;        $E(SP).L  the window that will be in front of this one, or -1 for the front
;        $12(SP).W  procID
;        $14(SP).B  1 = show the window
;        $16(SP).L  title
;        $1A(SP).L  bounds rectangle
;        $1E(SP).L  memory for the dialog record, or 0
; Out:   $22(SP).L  the dialog
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:841-920
;---------------------------------------------------------------------------------------------------
NewDialog:
        BSR.W     DlgStdEntry
        TST.L     nwdStorage(A6)
        BNE.S     NewDialog.haveMemory          ; the caller gives the memory
        MOVE.L    #dWindLen,D0
        _NewPtr
        MOVE.L    A0,nwdStorage(A6)             ; as if the caller had given it
        ; NewWindow has the same arguments without the item list, thus one BlockMove copies them all
        ; to the stack.
NewDialog.haveMemory:
        LEA       nwdRefCon(A6),A0              ; from refCon to wStorage
        MOVEQ     #$1E,D0                       ; the arguments without the item list, and the result space
        SUBA.L    D0,SP
        MOVEA.L   SP,A1
        _BlockMove
        _NewWindow
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,nwdResult(A6)
        ; Set the fields of the dialog part of the record.
        MOVEA.L   nwdItems(A6),A3               ; the item list
        MOVE.W    #dialogKind,windowKind(A4)
        MOVE.L    A3,items(A4)
        MOVE.W    MinusOne,editField(A4)        ; -1: no editText item is active
        MOVE.W    DlgFont,txFont(A4)
        ; Make the TextEdit record in the port of the dialog. It gets its font from this port. This
        ; is the reason to set txFont first.
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)                      ; GetPort writes the port in this space
        _GetPort
        MOVE.L    A4,-(SP)
        _SetPort
        MOVE.W    #1,aDefItem(A4)               ; item 1
        SUBQ.W    #4,SP
        PEA       portRect(A4)                  ; destRect and viewRect: TextEdit does not use them now
        MOVE.L    (SP),-(SP)
        _TENew
        MOVE.L    (SP),teHandle(A4)             ; the result of TENew
        ; Release the text of the new record. DlgSetNewEdit puts the text handle of the active item
        ; there.
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A2
        MOVEA.L   teTextH(A2),A0
        _DisposHandle
        _SetPort                                ; the port of the caller
        ; Prepare the items: read the pictures and icons, make the controls and the text handles. A
        ; new editText item has no handle in BeginInWind. Thus only a subsequent call can make it
        ; active.
        BSR.W     BeginInWind
        MOVEQ     #InitSw,D4
        BSR.W     DlgScanItems
        BSR.W     DlgEndInWind
        MOVEQ     #$1E,D0                       ; size of the arguments
DlgExitHop2:
        BRA.S     DlgExitHop3                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; ClaimEvent                                                                                $00F16A
;
; Finds the window that an event is for. Update and activate events have the window in their
; message. All other events are for the front window.
;
; In:    A2  the event record
; Out:   A4  the window, or 0 if no window is visible
; Uses:  D0, D3, A0, A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:931-947
;---------------------------------------------------------------------------------------------------
ClaimEvent:
        MOVE.W    (A2),D3                       ; evtNum
        SUBQ.W    #updatEvt,D3
        BEQ.S     ClaimEvent.inMessage
        SUBQ.W    #2,D3                         ; activateEvt, which is updatEvt + 2
        BEQ.S     ClaimEvent.inMessage
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A4
        RTS
ClaimEvent.inMessage:
        MOVEA.L   evtMessage(A2),A4
        RTS

;---------------------------------------------------------------------------------------------------
; IsDialogEvent                                                                             $00F182
;
; Tells if an event is for a dialog. A click counts only if it is in the content of the front
; dialog.
;
; In:    4(SP).L  the event record
; Out:   8(SP).B  1 = send the event to DialogSelect, 0 = not for a dialog
; Uses:  D0, D2, A0, A1, and what the window definition functions and ResErrProc change, but not D1,
;        D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:963-1053
;---------------------------------------------------------------------------------------------------
IsDialogEvent:
        BSR.W     DlgStdEntry
        CLR.W     IDResult(A6)                  ; the result is 0
        MOVEA.L   IDEvent(A6),A2
        BSR.S     ClaimEvent                    ; A4 = the window of the event
        ; Fault: there is no test for "no window". Then A4 is 0, and the code compares the word at
        ; address $6C, the high word of the vector of interrupt level 3. The vector of this ROM has
        ; $0040 there, and the result is 0. If a program puts a routine at $0002xxxx in the vector,
        ; the result is 1, but not for a click. The 1994 source has the test (DialogMgr.a:988-989).
        CMPI.W    #dialogKind,windowKind(A4)
        BNE.S     IsDialogEvent.exit            ; not a dialog
        MOVE.W    (A2),D3
        SUBQ.W    #mButDwnEvt,D3
        BNE.S     IsDialogEvent.yes             ; not a click: good
        SUBQ.W    #2,SP
        MOVE.L    evtMouse(A2),-(SP)
        PEA       -dmWhichWindow(A6)
        _FindWindow
        SUBQ.W    #inContent,(SP)+
        BNE.S     IsDialogEvent.exit            ; in the title bar, the menu bar or a different part
        CMPA.L    -dmWhichWindow(A6),A4
        BNE.S     IsDialogEvent.exit            ; in a different window
IsDialogEvent.yes:
        ADDQ.B    #1,IDResult(A6)               ; the result is 1
IsDialogEvent.exit:
        MOVEQ     #4,D0                         ; size of the argument
DlgExitHop3:
        BRA.S     DlgExitHop4                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; DialogSelect                                                                              $00F1BC
;
; Processes one event for a dialog. It draws, follows the mouse in a control, or puts a character in
; the text. It also tells if the user selected an enabled item.
;
; In:    4(SP).L  address of a word for the item number
;        8(SP).L  address of a long for the dialog
;        $C(SP).L  the event record
; Out:   $10(SP).B  1 = the user selected an enabled item
; Uses:  D0-D2, A0, A1, and what the window and control definitions, the actionProc, the
;        grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify and JGNEFilter
;        change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1074-1157
;---------------------------------------------------------------------------------------------------
DialogSelect:
        BSR.W     DlgStdEntry
        CLR.W     DSResult(A6)                  ; the result is 0
        MOVEA.L   DSWindow(A6),A3
        CLR.L     (A3)                          ; no dialog at the start
        MOVEA.L   DSEvent(A6),A2
        BSR.S     ClaimEvent                    ; A4 = the window of the event
        ; Fault: there is no test for "no window". Then the routine uses the low memory as a dialog.
        ; The 1994 source has the test: the result is 0 and the item is -1 (DialogMgr.a:1091-1092).
        MOVE.L    A4,(A3)                       ; tell the caller which dialog
        BSR.W     BeginInWind
        ; Copy the event record, because DlgHandleEvent changes the copy.
        MOVEA.L   DSEvent(A6),A0
        LEA       -dmTheEvent(A6),A1
        MOVEQ     #evtBlkSize,D0
        _BlockMove
        BSR.W     DlgHandleEvent                ; D3 = the item number, or a negative number
        TST.W     D3
        BMI.S     DialogSelect.exit             ; no enabled item
        ADDQ.B    #1,DSResult(A6)               ; the result is 1
DialogSelect.exit:
        MOVEA.L   DSItemHit(A6),A0
        MOVE.W    D3,(A0)                       ; also when the number is negative
        BSR.W     DlgEndInWind
        MOVEQ     #$C,D0                        ; size of the arguments
DlgExitHop4:
        BRA.S     DlgExitHop5                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; ModalDialog                                                                               $00F1FC
;
; Keeps control while a dialog is in front. It gets events and sends them through the filter to
; DialogSelect, until the filter or DialogSelect gives an item. A click out of the content of the
; dialog makes a beep.
;
; In:    4(SP).L  address of a word for the item number
;        8(SP).L  event filter, or 0 for DlgDefaultFilter
; Out:   the item number in the word of the caller
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1178-1288
; Doc:   Inside Macintosh I, The Dialog Manager, ModalDialog
;---------------------------------------------------------------------------------------------------
ModalDialog:
        BSR.W     DlgStdEntry
ModalDialog.nextEvent:
        _SystemTask                             ; give time to the DAs
        ; Flash the caret in the active text.
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A0                      ; the dialog: the caller must have put it in front
        TST.W     editField(A0)
        BMI.S     ModalDialog.getEvent          ; no active editText item: no caret
        MOVE.L    teHandle(A0),-(SP)
        _TEIdle                                 ; flash the caret
        ; Get an event. The code ignores the result: the filter also gets null events.
ModalDialog.getEvent:
        SUBQ.W    #6,SP                         ; 2 bytes for the result here, 4 more for the filter call
        MOVE.W    #$17F,-(SP)                   ; events 0 to 8, but not disk events
        PEA       -dmTheEvent(A6)
        _GetNextEvent
        MOVE.L    MDfilterProc(A6),D3           ; the filter of the caller
        BNE.S     ModalDialog.callFilter        ; there is one
        LEA       DlgDefaultFilter(PC),A0       ; use the standard one
        MOVE.L    A0,D3
        ; Call the filter. FrontWindow writes its result on top of the result of GetNextEvent. The
        ; last 2 bytes of the space are for the result of the filter. Thus the code makes space for
        ; 6 bytes above.
ModalDialog.callFilter:
        _FrontWindow
        PEA       -dmTheEvent(A6)
        MOVE.L    MDitemAdd(A6),-(SP)           ; address for the item number
        MOVEA.L   D3,A0
        JSR       (A0)
        TST.B     (SP)+                         ; the result of the filter
        BNE.S     ModalDialog.exit              ; it has an item
        ; The filter did not use the event. Send it to the dialog.
        SUBQ.W    #2,SP
        PEA       -dmTheEvent(A6)
        _IsDialogEvent
        TST.W     (SP)+
        BEQ.S     ModalDialog.notDialog         ; not for the dialog
        SUBQ.W    #2,SP
        PEA       -dmTheEvent(A6)
        PEA       -dmLocalPoint(A6)             ; DialogSelect writes the dialog here: not used
        MOVE.L    MDitemAdd(A6),-(SP)           ; address for the item number
        _DialogSelect
        TST.W     (SP)+
        BLE.S     ModalDialog.nextEvent         ; no item: continue
ModalDialog.exit:
        MOVEQ     #8,D0                         ; size of the arguments
DlgExitHop5:
        BRA.S     DlgStdExit
ModalDialog.notDialog:
        MOVE.W    -dmTheEvent(A6),D0            ; evtNum
        SUBQ.W    #mButDwnEvt,D0
        BNE.S     ModalDialog.nextEvent         ; not a click: ignore it
        MOVEQ     #1,D0                         ; sound 1: one beep
        BSR.W     CallSound
        BRA.S     ModalDialog.nextEvent

;---------------------------------------------------------------------------------------------------
; DlgStdEntry                                                                               $00F272
;
; Starts almost all trap routines here. It makes the stack frame and saves the registers
; that a Toolbox routine must keep. After it, 8(A6) is the last argument. The names dmOldPort,
; dmCurRect and so on are fields in the frame.
;
; Name:  ours, StdEntry in DialogMgr.a:1295
; In:    none
; Out:   A6  the stack frame
; Uses:  A0, A6
; Apple: Toolbox/DialogMgr/DialogMgr.a:1295-1299
;---------------------------------------------------------------------------------------------------
DlgStdEntry:
        MOVEA.L   (SP)+,A0                      ; the return address of this routine
        LINK.W    A6,#-dmFrameSize
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DlgStdExit                                                                                $00F27E
;
; Ends each routine that calls DlgStdEntry. It restores the registers, removes the frame and the
; arguments, and returns to the program.
;
; Name:  ours, StdExit in DialogMgr.a:1305
; In:    D0.L  size of the arguments
;        A6  the frame that DlgStdEntry made
; Out:   the function result, if there is one, is at (SP) for the program
; Uses:  D3-D7, A0, A2-A4, A6. All but A0 get the values that DlgStdEntry saved
; Apple: Toolbox/DialogMgr/DialogMgr.a:1305-1310
;---------------------------------------------------------------------------------------------------
DlgStdExit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address of the program
        ADDA.L    D0,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawDialog                                                                                $00F28A
;
; Draws all the items of a dialog. A program calls it only if it does not give the update event to
; DialogSelect.
;
; In:    4(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1319-1329
;---------------------------------------------------------------------------------------------------
DrawDialog:
        BSR.S     DlgStdEntry
        MOVEA.L   drdDialog(A6),A4
        BSR.S     BeginInWind
        MOVE.L    A4,-(SP)
        _DrawControls                           ; the controls first: DlgScanItems does not draw them
        MOVEQ     #DrawSw,D4
        BSR.W     DlgScanItems
        BSR.W     DlgEndInWind
        BRA.S     DCExit                        ; its exit has the same argument size

;---------------------------------------------------------------------------------------------------
; UpdtDialog                                                                                $00F2A2
;
; Draws only the items of a dialog that touch a region. The program calls BeginUpdate before it.
;
; In:    4(SP).L  the region
;        8(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1338-1350
;---------------------------------------------------------------------------------------------------
UpdtDialog:
        BSR.S     DlgStdEntry
        MOVEA.L   updDialog(A6),A4
        BSR.S     BeginInWind
        MOVE.L    A4,-(SP)
        MOVE.L    updRgn(A6),-(SP)              ; the region
        _UpdtControl
        MOVEQ     #UpdateSw,D4
        BSR.W     DlgScanItems
        BSR.W     DlgEndInWind
        BRA.W     TwoLongExit                   ; remove 8 bytes of arguments

;---------------------------------------------------------------------------------------------------
; CloseDialog                                                                               $00F2C0
;
; Closes a dialog and releases its controls, the texts of its items, and its TextEdit record. Icons
; and pictures stay in memory. It does not release the item list and the dialog record.
; DisposDialog does.
;
; In:    4(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window and control definition functions, the routine in
;        DeskHook, ResErrProc and the grafProcs of the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1373-1402
;---------------------------------------------------------------------------------------------------
CloseDialog:
        BSR.S     DlgStdEntry
        MOVEA.L   cldDialog(A6),A4
        BSR.S     BeginInWind
        MOVE.L    clipRgn(A4),-(SP)
        _SetEmptyRgn                            ; an empty clipRgn: the next steps do not draw
        MOVEQ     #DispSw,D4
        BSR.W     DlgScanItems
        BSR.S     DlgEndInWind                  ; set the old port and unlock the list
        ; The first 2 instructions have no effect: instruction 3 puts the handle in A0 again. The
        ; text is already free: DlgDisposeItem or NewDialog released it. This is correct for the
        ; TextEdit of this ROM. The TextEdit of System 6.0.8 has more blocks for each record. Thus
        ; the patch of that System calls _TEDispose (DialogMgrPatches.a:326-350).
        MOVEA.L   teHandle(A4),A0
        MOVEA.L   (A0),A0
        MOVEA.L   teHandle(A4),A0
        _DisposHandle                           ; release the TextEdit record, not its text
        MOVE.L    A4,-(SP)
        _CloseWindow
DCExit:
        MOVEQ     #4,D0                         ; size of the argument
DlgExitHop6:
        BRA.S     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; Begin2InWind                                                                              $00F2EA
;
; Finds the item list of a dialog and locks it. If the Memory Manager purged the list, the routine
; reads it again from the file.
;
; In:    A4  the dialog
; Out:   A3  the item list, locked
; Uses:  D0, A0, A3, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1410-1421
;---------------------------------------------------------------------------------------------------
Begin2InWind:
        MOVEA.L   items(A4),A3
        TST.L     (A3)
        BNE.S     Begin2InWind.inMemory         ; it is in memory
        MOVE.L    A3,-(SP)
        _LoadResource
Begin2InWind.inMemory:
        MOVEA.L   A3,A0
        _HLock
        RTS

;---------------------------------------------------------------------------------------------------
; BeginInWind                                                                               $00F2FC
;
; Prepares the work on a dialog: it saves the port, sets the port of the dialog, and locks the item
; list. If no editText item is active, it makes the first one in view active. DlgEndInWind sets the
; port of the caller again and unlocks the list.
;
; In:    A4  the dialog
;        A6  the frame of DlgStdEntry
; Out:   A3  the item list, locked
;        D3.W  the active editText item, from 0. If no editText item is in view, the number of items
;        -dmOldPort(A6).L  the port of the caller
;        D1.L  $1A
; Uses:  D0-D3, D7, A0-A3, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1428-1441
;---------------------------------------------------------------------------------------------------
BeginInWind:
        PEA       -dmOldPort(A6)
        _GetPort
        MOVE.L    A4,-(SP)
        _SetPort
        BSR.S     Begin2InWind
        BSR.S     GetEditField
        BEQ.S     BeginInWind.exit              ; no editText item is active or in view
        BSR.W     DlgSetNewEdit                 ; give its text to the TextEdit record
        ; D1 contains $1A when _NewDialog and _GetNewDialog return to the program. No code in this
        ; ROM uses it: only this module calls the Dialog Manager. Apple's source says that it
        ; repairs an error of MDS, the old development system, with GetNewDialog. All ROMs from the
        ; Plus to the Classic II have it. How MDS uses D1 is not known.
BeginInWind.exit:
        MOVEQ     #$1A,D1
        RTS

;---------------------------------------------------------------------------------------------------
; GetEditField                                                                              $00F314
;
; Finds the active editText item of a dialog. If no item is active, it finds the first editText item
; that the user can see.
;
; In:    A3  the item list
;        A4  the dialog
;        A6  the frame of DlgStdEntry
; Out:   D3.W  the item, from 0. If no editText item is in view, the number of items
;        A2  the item in the list
;        D2.L  -2, which tells DlgSetNewEdit to keep the selection
;        condition EQ  no editText item is active or in view
; Uses:  D0-D3, D7, A0-A2
; Apple: Toolbox/DialogMgr/DialogMgr.a:1445-1465
;---------------------------------------------------------------------------------------------------
GetEditField:
        MOVE.W    editField(A4),D3
        BMI.S     GetEditField.find             ; no item is active
        BSR.W     GetDLItem
        BRA.S     GetEditField.found
GetEditField.find:
        MOVEQ     #-1,D3                        ; start before item 0
GetEditField.next:
        BSR.W     NxtItem                       ; A2 = the next item
        BEQ.S     GetEditField.exit             ; end of the list
        BTST      #bEditText,itmType(A2)
        BEQ.S     GetEditField.next             ; not editText
        BSR.W     IsVisItem
        BEQ.S     GetEditField.next             ; the program moved it out of view with HideDItem
GetEditField.found:
        MOVEQ     #-2,D2                        ; the selection does not change
GetEditField.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DlgEndInWind                                                                              $00F33A
;
; Ends the work on a dialog. It sets the port of the caller again and unlocks the item list.
; BeginInWind does the opposite.
;
; Name:  ours, EndInWind in DialogMgr.a:1357
; In:    A3  the item list
;        -dmOldPort(A6).L  the port of the caller
; Out:   none
; Uses:  D0, A0
; Apple: Toolbox/DialogMgr/DialogMgr.a:1357-1364
;---------------------------------------------------------------------------------------------------
DlgEndInWind:
        MOVE.L    -dmOldPort(A6),-(SP)
        _SetPort
        MOVEA.L   A3,A0
        _HUnlock
        RTS

;---------------------------------------------------------------------------------------------------
; DisposDialog                                                                              $00F346
;
; Closes a dialog and releases its item list and its record. If the program supplied the memory for
; the record, it must call CloseDialog.
;
; In:    4(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what the window and control definition functions, the routine in
;        DeskHook, ResErrProc and the grafProcs of the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1486-1497
;---------------------------------------------------------------------------------------------------
DisposDialog:
        MOVEA.L   4(SP),A0
        MOVE.L    items(A0),-(SP)               ; keep the item list until after CloseDialog
        MOVE.L    A0,-(SP)
        _CloseDialog
        MOVEA.L   (SP)+,A0                      ; the item list, usually a copy from GetILCopy
        _DisposHandle
        MOVEA.L   (SP)+,A1                      ; return address
        MOVEA.L   (SP)+,A0                      ; the dialog: the argument of the caller
        _DisposPtr
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; GetLstD2                                                                                  $00F35E
;
; Reads the item list of a 'DLOG' template.
;
; Name:  Apple, DialogMgr.a:1502
; In:    A2  handle of the template
; Out:   A2  handle of the 'DITL', or 0
; Uses:  D0, A0, A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1502-1505
;---------------------------------------------------------------------------------------------------
GetLstD2:
        MOVEA.L   (A2),A0
        MOVE.W    dItems(A0),D0                 ; its ID
        BRA.S     GetLstCmn

;---------------------------------------------------------------------------------------------------
; GetLstA2                                                                                  $00F366
;
; Reads the item list of an 'ALRT' template.
;
; Name:  Apple, DialogMgr.a:1510
; In:    A2  handle of the template
; Out:   A2  handle of the 'DITL', or 0
; Uses:  D0, A0, A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1510-1525. That version also reads the 'ictb'.
;---------------------------------------------------------------------------------------------------
GetLstA2:
        MOVEA.L   (A2),A0
        MOVE.W    aItems(A0),D0                 ; its ID
GetLstCmn:
        SUBQ.W    #4,SP
        MOVE.L    #'DITL',-(SP)
        MOVE.W    D0,-(SP)
GetCmn:
        _GetResource                            ; the arguments are on the stack
        MOVEA.L   (SP)+,A2
        RTS

;---------------------------------------------------------------------------------------------------
; CouldDialog                                                                               $00F37C
;
; Reads into memory all the parts of a dialog, and prevents a purge of them. The program can then
; show the dialog when the disk is not in the drive. See CouldAlert for the code that they share.
;
; The routine does not read the procID of the template. It always uses 'WDEF' 0. This is not the
; same as in Inside Macintosh, which gives the window definition procedure of the dialog.
;
; In:    4(SP).W  ID of the 'DLOG'
; Out:   none
; Uses:  D0, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, CouldDialog
;---------------------------------------------------------------------------------------------------
CouldDialog:
        BSR.W     DlgStdEntry
        LEA       GetDHndl(PC),A2               ; reads the template
        LEA       GetLstD2(PC),A4               ; finds its item list
        BRA.S     CouldCmn

;---------------------------------------------------------------------------------------------------
; CouldAlert                                                                                $00F38A
;
; Reads into memory all the parts of an alert, and prevents a purge of them. These are the template,
; the item list, the icons, pictures and controls of the items, and the window definition procedure
; 'WDEF' 0.
;
; In:    4(SP).W  ID of the 'ALRT'
; Out:   none
; Uses:  D0, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, CouldAlert
;---------------------------------------------------------------------------------------------------
CouldAlert:
        BSR.W     DlgStdEntry
        LEA       GetAHndl(PC),A2               ; reads the template
        LEA       GetLstA2(PC),A4               ; finds its item list
CouldCmn:
        ; CouldDialog comes here also. A2 and A4 have the 2 routines for this type of template. Each
        ; of them returns a handle in A2.
        MOVE.W    cfTemplateID(A6),D0
        JSR       (A2)                          ; A2 = the template, locked
        BEQ.S     DlgExitTwo                    ; no template, or an error of its load
        MOVEA.L   A2,A0
        _HUnlock
        _HNoPurge
        JSR       (A4)                          ; A2 = the item list
        MOVEA.L   A2,A0
        _HNoPurge
        MOVEA.L   A2,A3
        MOVEQ     #LoadLockSw,D4
        BSR.S     DlgScanAndWDEF                ; each item, then A2 = the 'WDEF'
        MOVEA.L   A2,A0
        _HNoPurge
        BRA.S     DlgExitTwo

;---------------------------------------------------------------------------------------------------
; GetAHndl                                                                                  $00F3B6
;
; Reads an 'ALRT' template and locks it.
;
; Name:  Apple, DialogMgr.a:1591
; In:    D0.W  its ID
; Out:   A2  its handle
;        A1  its address
;        condition EQ  the template does not load
; Uses:  D0, A0-A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1591-1595. That version also reads the 'actb'.
;---------------------------------------------------------------------------------------------------
GetAHndl:
        MOVEA.L   #'ALRT',A0
        BRA.S     GetADHndl

;---------------------------------------------------------------------------------------------------
; GetDHndl                                                                                  $00F3BE
;
; Reads a 'DLOG' template and locks it.
;
; Name:  Apple, DialogMgr.a:1597
; In:    D0.W  its ID
; Out:   A2  its handle
;        A1  its address
;        condition EQ  the template does not load
; Uses:  D0, A0-A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1597-1692. That version also reads the 'dctb',
;        and changes a template that has a window position.
;---------------------------------------------------------------------------------------------------
GetDHndl:
        MOVEA.L   #'DLOG',A0
GetADHndl:
        SUBQ.W    #4,SP                         ; A0 = 'ALRT' or 'DLOG'
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load, for this call only
        _GetResource
        MOVEA.L   (SP),A2
        MOVEA.L   A2,A0
        _HLock
        MOVEA.L   (A2),A1                       ; if the handle is 0, this reads address 0
        TST.L     (SP)+                         ; EQ = no template
        RTS

;---------------------------------------------------------------------------------------------------
; FreeDialog                                                                                $00F3DE
;
; Lets the Memory Manager purge the parts of a dialog again, after CouldDialog. See FreeAlert for
; the code that they share.
;
; In:    4(SP).W  ID of the 'DLOG'
; Out:   none
; Uses:  D0, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, FreeDialog
;---------------------------------------------------------------------------------------------------
FreeDialog:
        BSR.W     DlgStdEntry
        LEA       GetDHndl(PC),A2               ; reads the template
        LEA       GetLstD2(PC),A4               ; finds its item list
        BRA.S     FreeCmn

;---------------------------------------------------------------------------------------------------
; FreeAlert                                                                                 $00F3EC
;
; Lets the Memory Manager purge the parts of an alert again, after CouldAlert.
;
; In:    4(SP).W  ID of the 'ALRT'
; Out:   none
; Uses:  D0, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, FreeAlert
;---------------------------------------------------------------------------------------------------
FreeAlert:
        BSR.W     DlgStdEntry
        LEA       GetAHndl(PC),A2               ; reads the template
        LEA       GetLstA2(PC),A4               ; finds its item list
FreeCmn:
        ; FreeDialog comes here also, with its 2 routines in A2 and A4.
        MOVE.W    cfTemplateID(A6),D0
        JSR       (A2)                          ; A2 = the template, locked
        BEQ.S     DlgExitTwo                    ; no template, or an error of its load
        MOVEA.L   A2,A0
        _HUnlock
        BSR.W     DlgAllowPurge                 ; the template
        JSR       (A4)                          ; A2 = the item list
        BSR.W     DlgAllowPurge                 ; the item list
        MOVEA.L   A2,A3
        MOVEQ     #FreeSw,D4
        BSR.S     DlgScanAndWDEF                ; each item, then A2 = the 'WDEF'
        BSR.W     DlgAllowPurge
DlgExitTwo:
        MOVEQ     #2,D0                         ; size of the argument
DlgExitHop7:
        BRA.W     DlgExitHop6                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; DlgScanAndWDEF                                                                            $00F41E
;
; Does one operation on all items of a list and then reads the standard window definition procedure.
; CouldDialog, CouldAlert, FreeDialog and FreeAlert use it.
;
; Name:  ours
; In:    A3  the item list
;        A6  the frame of DlgStdEntry
;        D4.W  the operation, LoadLockSw or FreeSw
; Out:   A2  handle of 'WDEF' 0
; Uses:  D0, A0, A2, and what ResErrProc changes
;---------------------------------------------------------------------------------------------------
DlgScanAndWDEF:
        MOVEA.L   A3,A0
        _HLock
        BSR.W     DlgScanItems
        MOVEA.L   A3,A0
        _HUnlock
        SUBQ.W    #4,SP
        MOVE.L    #'WDEF',-(SP)
        CLR.W     -(SP)                         ; ID 0: the procedure that draws dialog boxes
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load
        BRA.W     GetCmn                        ; GetResource, and the handle goes to A2

;---------------------------------------------------------------------------------------------------
; ParamText                                                                                 $00F43E
;
; Sets the 4 texts that replace ^0, ^1, ^2 and ^3 when the Dialog Manager draws a statText item. It
; also replaces them in an editText item that is not active. If an address is 0, that text does not
; change.
;
; In:    4(SP).L  text for ^3
;        8(SP).L  text for ^2
;        $C(SP).L  text for ^1
;        $10(SP).L  text for ^0
; Out:   DAStrings  handles of the copies
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:1729-1750
;---------------------------------------------------------------------------------------------------
ParamText:
        LEA       $0AB0,A1                      ; DAStrings+16: after the last handle
        MOVEQ     #3,D2                         ; 4 texts, ^3 first
ParamText.nextText:
        MOVE.L    4(SP),D1                      ; its address
        MOVEA.L   -(A1),A0                      ; MOVEA does not change the condition codes
        BEQ.S     ParamText.keep                ; the address in D1 is 0: keep the text
        MOVE.L    A0,D0
        BEQ.S     ParamText.copyText            ; there was no text
        _DisposHandle
ParamText.copyText:
        MOVEA.L   D1,A0
        BSR.W     StrToHandle
        MOVE.L    A0,(A1)
        ; Move the return address to the location of the argument. The next argument is then at
        ; 4(SP) again, and at the end only the return address stays.
ParamText.keep:
        MOVE.L    (SP)+,(SP)
        DBF       D2,ParamText.nextText
        RTS

;---------------------------------------------------------------------------------------------------
; ErrorSound                                                                                $00F462
;
; Sets the sound procedure for alerts. If it is 0, alerts are silent.
;
; In:    4(SP).L  the procedure. It gets the sound number, 0 to 3, as a word on the stack
; Out:   DABeeper  the procedure
; Uses:  A0
; Apple: Toolbox/DialogMgr/DialogMgr.a:1759-1762
;---------------------------------------------------------------------------------------------------
ErrorSound:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,DABeeper
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetDItem                                                                                  $00F46A
;
; Gives the type, the handle and the rectangle of one item of a dialog. If there is no such item,
; the variables of the caller stay the same.
;
; In:    4(SP).L  address of a rectangle for the item, or 0
;        8(SP).L  address of a long for the handle
;        $C(SP).L  address of a word for the type
;        $10(SP).W  item number, from 1
;        $12(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1777-1811
;---------------------------------------------------------------------------------------------------
GetDItem:
        BSR.W     DlgStdEntry
        MOVEA.L   gdiDialog(A6),A4
        BSR.W     BeginInWind
        MOVE.W    gdiItem(A6),D3
        SUBQ.W    #1,D3                         ; the list counts from 0
        BSR.W     GetDLItem                     ; A2 = the item
        BEQ.S     GetDItem.exit                 ; no such item
        MOVE.L    gdiRect(A6),D0
        BEQ.S     GetDItem.type                 ; the caller does not want the rectangle
        LEA       itmRect(A2),A0
        MOVEA.L   D0,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
GetDItem.type:
        MOVEA.L   gdiType(A6),A0
        MOVEQ     #0,D0
        MOVE.B    itmType(A2),D0
        MOVE.W    D0,(A0)
        MOVE.L    (A2),D5                       ; itmHndl
        MOVEA.L   gdiHandle(A6),A0
        MOVE.L    D5,(A0)
GetDItem.exit:
        BSR.W     DlgEndInWind
        MOVEQ     #$12,D0                       ; size of the arguments
DlgExitHop8:
        BRA.W     DlgExitHop7                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; SetDItem                                                                                  $00F4B0
;
; Changes the type, the handle and the rectangle of one item of a dialog. It does not draw.
;
; In:    4(SP).L  the new rectangle
;        8(SP).L  the new handle, or the draw procedure for a userItem
;        $C(SP).W  the new type
;        $E(SP).W  item number, from 1
;        $10(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1823-1843
;---------------------------------------------------------------------------------------------------
SetDItem:
        BSR.W     DlgStdEntry
        MOVEA.L   sdiDialog(A6),A4
        BSR.W     BeginInWind
        MOVE.W    sdiItem(A6),D3
        SUBQ.W    #1,D3                         ; the list counts from 0
        BSR.W     GetDLItem                     ; A2 = the item
        BEQ.S     SetDItem.exit                 ; no such item
        MOVEA.L   sdiRect(A6),A0
        LEA       itmRect(A2),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    sdiHandle(A6),(A2)            ; itmHndl
        MOVE.B    sdiType+1(A6),itmType(A2)     ; the low byte of the type word
SetDItem.exit:
        BSR.W     DlgEndInWind
        MOVEQ     #$10,D0                       ; size of the arguments
DlgExitHop9:
        BRA.S     DlgExitHop8                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; GetIText                                                                                  $00F4E6
;
; Copies the text of an item to a string. The maximum length is 255.
;
; In:    4(SP).L  address of the string
;        8(SP).L  handle of the text
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:1851-1867
;---------------------------------------------------------------------------------------------------
GetIText:
        MOVEQ     #0,D1
        SUBQ.B    #1,D1                         ; D1 = 255: MOVEQ cannot do this, because it extends the sign
        BSR.W     DlgStdEntry
        MOVEA.L   gitString(A6),A1
        MOVEA.L   gitHandle(A6),A0
        _GetHandleSize
        CMP.L     D1,D0
        BLE.S     GetIText.length               ; the text is not too long
        MOVE.L    D1,D0
GetIText.length:
        MOVE.B    D0,(A1)+                      ; length byte of the string
        MOVEA.L   (A0),A0
        _BlockMove
        BRA.S     TwoLongExit

;---------------------------------------------------------------------------------------------------
; SetIText                                                                                  $00F506
;
; Sets the text of an item and draws the item. The caller gives only the text handle, not the
; dialog. Thus the routine examines all dialogs in the window list to find items with this handle.
;
; In:    4(SP).L  the new text, a string
;        8(SP).L  handle of the text
; Out:   none
; Uses:  D0-D2, A0, A1, and what the procedure of a userItem, ResErrProc and the grafProcs of the
;        port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1878-1927
;---------------------------------------------------------------------------------------------------
SetIText:
        BSR.W     DlgStdEntry
        MOVEA.L   sitString(A6),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                      ; its length
        MOVEA.L   sitHandle(A6),A1
        MOVE.L    A1,D6                         ; the handle to find
        _PtrToXHand                             ; change the text in the handle
        MOVEA.L   WindowList,A4
SetIText.nextWindow:
        CMPI.W    #dialogKind,windowKind(A4)
        BNE.S     SetIText.skipWindow           ; not a dialog
        BSR.W     BeginInWind                   ; A3 = the item list
        MOVEQ     #-1,D3                        ; start before item 0
SetIText.nextItem:
        BSR.W     NxtItem                       ; A2 = the next item
        BEQ.S     SetIText.doneWindow           ; no such item in this dialog
        CMP.L     (A2),D6                       ; itmHndl
        BNE.S     SetIText.nextItem
        ; Find the item in this dialog, and draw it if the window is on the screen. If 2 items of
        ; one dialog have the same handle, only the first changes on the screen.
        CMP.W     editField(A4),D3              ; the active item?
        BNE.S     SetIText.draw                 ; no: TextEdit does not use this text
        MOVE.L    teHandle(A4),-(SP)
        _TECalText                              ; TextEdit must divide the new text into lines
SetIText.draw:
        TST.B     wVisible(A4)
        BEQ.S     SetIText.doneWindow
        PEA       -dmCurRect(A6)
        MOVE.L    (SP),-(SP)                    ; 2 times: for EraseRect and for ValidRect
        _EraseRect
        ; Error in this ROM: DlgDrawItem changes the low byte of D6, the handle to find. Thus the
        ; routine can miss the item in the other dialogs. Apple's source of 1994 sets D6 again for
        ; each window.
        BSR.W     DlgDrawItem
        _ValidRect                              ; no update is necessary for the item
SetIText.doneWindow:
        BSR.W     DlgEndInWind
SetIText.skipWindow:
        MOVEA.L   nextWindow(A4),A4
        MOVE.L    A4,D0
        BNE.S     SetIText.nextWindow           ; more windows
TwoLongExit:
        MOVEQ     #8,D0                         ; size of the arguments
DlgExitHop10:
        BRA.W     DlgExitHop9                   ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; SelIText                                                                                  $00F568
;
; Makes an editText item the active item and selects a part of its text.
;
; In:    4(SP).W  end of the selection
;        6(SP).W  start of the selection
;        8(SP).W  item number, from 1
;        $A(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1942-1957
;---------------------------------------------------------------------------------------------------
SelIText:
        BSR.W     DlgStdEntry
        MOVEA.L   SITDialog(A6),A4
        BSR.W     BeginInWind
        MOVE.W    SITitem(A6),D3
        SUBQ.W    #1,D3                         ; the list counts from 0
        BSR.W     GetDLItem                     ; A2 = the item. There is no test for an incorrect number
        ; With an incorrect number, A2 is 0. This has an effect if the long at address 0 is above 0.
        ; For a number after the last item, this long is the text handle. For 0 to -32767, no item
        ; stays active.
        MOVE.L    SITEnd(A6),D2                 ; D2 = end and start
        SWAP      D2                            ; start in the high word, end in the low word
        BSR.W     DlgChangeField
        BSR.W     DlgEndInWind
        MOVEQ     #$A,D0                        ; size of the arguments
        BRA.S     DlgExitHop10

;---------------------------------------------------------------------------------------------------
; GetRect                                                                                   $00F590
;
; Finds the rectangle that an item covers on the screen, with its frame. An editText item has a
; frame 3 pixels out of its rectangle. The default button can have a frame 4 pixels out of it.
;
; In:    A2  the item
;        D3.W  its number, from 0
;        A4  the dialog
; Out:   (SP)  the rectangle: 8 bytes that the caller must remove
; Uses:  D0, D1, D7, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:1964-1984
;---------------------------------------------------------------------------------------------------
GetRect:
        MOVEQ     #-3,D7
        MOVE.B    itmType(A2),D1
        BTST      #bEditText,D1
        BNE.S     GetRect.makeRect
        MOVEQ     #-4,D7
        MOVE.W    aDefItem(A4),D0
        SUBQ.W    #1,D0                         ; from 0
        CMP.W     D0,D3
        BEQ.S     GetRect.makeRect
        MOVEQ     #0,D7                         ; a different item: no frame
GetRect.makeRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    itmRect+4(A2),-(SP)
        MOVE.L    itmRect(A2),-(SP)
        MOVE.L    A0,-(SP)                      ; the return address goes below the result
        PEA       4(SP)                         ; the rectangle
        MOVE.W    D7,-(SP)
        MOVE.W    D7,-(SP)
        _InsetRect                              ; a negative inset makes it larger
        RTS

;---------------------------------------------------------------------------------------------------
; HideDItem                                                                                 $00F5C2
;
; Hides an item of a dialog. The item list has no flag for this. The routine adds $4000 to the left
; and right sides of the item, and the item is then far to the right of the window.
;
; In:    4(SP).W  item number, from 1
;        6(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:1995-2046
;---------------------------------------------------------------------------------------------------
HideDItem:
        BSR.W     DlgStdEntry
        MOVEA.L   hsiDialog(A6),A4
        BSR.W     BeginInWind
        MOVE.W    hsiItem(A6),D3
        SUBQ.W    #1,D3                         ; the list counts from 0
        BSR.W     GetDLItem                     ; A2 = the item
        BEQ.S     HideDItem.exit                ; no such item
        MOVE.W    itmRect+left(A2),D0
        CMPI.W    #dmHideLimit,D0
        BLT.S     HideDItem.hide                ; the item is in view: hide it
HideDItem.exit:
        BSR.W     DlgEndInWind
        MOVEQ     #6,D0                         ; size of the arguments
        BRA.W     DlgExitHop10
HideDItem.hide:
        BSR.S     GetRect                       ; puts 8 bytes on the stack
        ; If the item is the active one, remove it from TextEdit.
        CMP.W     editField(A4),D3
        BNE.S     HideDItem.erase               ; not the active item
        MOVEQ     #-1,D3                        ; no item
        BSR.W     DlgChangeField
HideDItem.erase:
        MOVE.L    SP,-(SP)                      ; the rectangle on the stack
        _EraseRect
        ; Move the item. A control has its own rectangle, thus the Control Manager must move it
        ; also.
        ADDI.W    #dmHideOffset,itmRect+left(A2)
        ADDI.W    #dmHideOffset,itmRect+right(A2)
        BSR.S     ShowHideCmn
        BEQ.S     InvalExit                     ; not a control
        MOVE.L    (A2),-(SP)                    ; the control
        MOVE.L    itmRect(A2),-(SP)             ; its new position
        _MoveControl
InvalExit:
        MOVE.L    SP,-(SP)                      ; the rectangle on the stack
        _InvalRect                              ; the update event draws all that is there
        ADDQ.W    #8,SP                         ; remove the rectangle
DlgHideExit:
        BRA.S     HideDItem.exit

;---------------------------------------------------------------------------------------------------
; ShowDItem                                                                                 $00F620
;
; Shows an item that HideDItem removed from view. It moves the item back to its first position. The
; update event draws it.
;
; In:    4(SP).W  item number, from 1
;        6(SP).L  the dialog
; Out:   none
; Uses:  D0-D2, A0, A1, and what the control definition, ResErrProc and the grafProcs of the port
;        change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:2055-2098
;---------------------------------------------------------------------------------------------------
ShowDItem:
        BSR.W     DlgStdEntry
        MOVEA.L   hsiDialog(A6),A4
        BSR.W     BeginInWind
        MOVE.W    hsiItem(A6),D3
        SUBQ.W    #1,D3                         ; the list counts from 0
        BSR.W     GetDLItem                     ; A2 = the item
        BEQ.S     DlgHideExit                   ; no such item
        MOVE.W    itmRect+left(A2),D0
        CMPI.W    #dmHideLimit,D0
        BLT.S     DlgHideExit                   ; the item is in view
        SUBI.W    #dmHideOffset,itmRect+left(A2)
        SUBI.W    #dmHideOffset,itmRect+right(A2)
        BSR.W     GetRect                       ; puts 8 bytes on the stack
        BSR.S     ShowHideCmn
        BEQ.S     ShowDItem.invalidate          ; not a control
        ; Clear contrlVis while the control moves. If not, MoveControl draws the control, and then
        ; the update event draws it again.
        MOVEA.L   (A2),A0
        MOVEA.L   (A0),A1
        MOVE.B    contrlVis(A1),-(SP)
        CLR.B     contrlVis(A1)
        MOVE.L    A0,-(SP)
        MOVE.L    itmRect(A2),-(SP)             ; its first position
        _MoveControl
        MOVEA.L   (A2),A0                       ; the control record can have a new address
        MOVEA.L   (A0),A1
        MOVE.B    (SP)+,contrlVis(A1)
ShowDItem.invalidate:
        BRA.S     InvalExit

;---------------------------------------------------------------------------------------------------
; ShowHideCmn                                                                               $00F674
;
; Ends a change of an item in HideDItem and ShowDItem. If no editText item is active, it makes the
; first one in view active.
;
; Name:  Apple, DialogMgr.a:2101
; In:    A2  the item that changed
;        A3  the item list
;        A4  the dialog
;        A6  the frame of DlgStdEntry
; Out:   condition NE  the item in A2 is a control
; Uses:  D0-D3, D7, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:2101-2119
;---------------------------------------------------------------------------------------------------
ShowHideCmn:
        TST.W     editField(A4)
        BPL.S     ShowHideCmn.type              ; an item is active
        MOVE.L    A2,-(SP)
        BSR.W     GetEditField                  ; D3 = the item, A2 = its address
        BEQ.S     ShowHideCmn.restore           ; no editText item in view
        MOVEQ     #0,D2                         ; caret at the start
        BSR.W     DlgChangeField
ShowHideCmn.restore:
        MOVEA.L   (SP)+,A2
ShowHideCmn.type:
        MOVE.B    itmType(A2),D1
        BTST      #bCtrlItem,D1
        RTS

;---------------------------------------------------------------------------------------------------
; FindDItem                                                                                 $00F694
;
; Finds the item at a point in a dialog. If 2 items have the point, the first in the list is the
; result.
;
; In:    4(SP).L  the point, in the coordinates of the window
;        8(SP).L  the dialog
; Out:   $C(SP).W  the item, from 0, or -1. All other traps count items from 1
; Uses:  D0, D1, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:2129-2151
;---------------------------------------------------------------------------------------------------
FindDItem:
        BSR.W     DlgStdEntry
        MOVEA.L   fdiDialog(A6),A4
        BSR.W     Begin2InWind                  ; A3 = the item list, locked. The port does not change
        MOVEQ     #-1,D3                        ; start before item 0
        MOVE.W    D3,fdiResult(A6)              ; the result if there is no item
FindDItem.next:
        BSR.W     NxtItem                       ; A2 = the item, dmCurRect = its rectangle
        BEQ.S     FindDItem.exit                ; end of the list
        SUBQ.W    #2,SP
        MOVE.L    fdiPoint(A6),-(SP)
        PEA       -dmCurRect(A6)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     FindDItem.next                ; the point is out of this item
        MOVE.W    D3,fdiResult(A6)
FindDItem.exit:
        MOVEA.L   A3,A0
        _HUnlock
        BRA.W     TwoLongExit

;---------------------------------------------------------------------------------------------------
; DlgScanItems                                                                              $00F6C8
;
; Does one operation on each item of a dialog. It calls the routine for the operation as a
; subroutine, and that routine returns to the loop.
;
; Name:  ours, ScanAD in DialogMgr.a:2187
; In:    A3  the item list, locked
;        A4  the dialog
;        D4.W  the operation: InitSw, DrawSw, DispSw, UpdateSw, LoadLockSw or FreeSw
;        A6  the frame of DlgStdEntry. For UpdateSw, 8(A6) is the region
; Out:   none
; Uses:  none, and what ResErrProc changes, but not D0-D7 and A0-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:2187-2198
;---------------------------------------------------------------------------------------------------
DlgScanItems:
        MOVEM.L   D0-A4,-(SP)
        MOVEQ     #-1,D3                        ; start before item 0
DlgScanLoop:
        BSR.W     NxtItem                       ; A2 = the next item
        BNE.S     DlgItemAction                 ; there is one: go to DlgItemAction
        MOVEM.L   (SP)+,D0-A4
        RTS

;---------------------------------------------------------------------------------------------------
; GetHT                                                                                     $00F6DA
;
; Reads the handle and the type of an item.
;
; Name:  Apple, DialogMgr.a:2205
; In:    A2  the item
; Out:   A0  its handle
;        D0.B  its type
; Uses:  D0, A0
; Apple: Toolbox/DialogMgr/DialogMgr.a:2205-2220. There, LoadLockSw and FreeSw do nothing.
;---------------------------------------------------------------------------------------------------
GetHT:
        MOVEA.L   (A2),A0                       ; itmHndl
        MOVE.B    itmType(A2),D0
        RTS
DlgItemAction:
        ; The loop comes here for each item. A0 has the handle of the item, D0 its type, D4 the
        ; operation.
        BSR.S     GetHT
        PEA       DlgScanLoop(PC)               ; the routine for the operation returns to the loop
        CMPI.W    #DispSw,D4
        BGT.W     DlgUpdateItem                 ; UpdateSw
        BEQ.W     DlgDisposeItem
        TST.W     D4
        BEQ.S     DlgInitItem                   ; InitSw
        BGT.W     DlgDrawItem                   ; DrawSw
        ; The operation is LoadLockSw or FreeSw. Find the icon, the picture or the control
        ; procedure of the item.
        BTST      #bCtrlItem,D0
        BNE.S     GetHT.control
        ; One rotate tests 2 types: bit 5, iconItem, goes to the sign and bit 6, picItem, goes to
        ; the carry.
        ROXR.W    #7,D0
        BMI.S     GetHT.icon                    ; iconItem
        BCS.S     GetHT.picture                 ; picItem
        RTS                                     ; no data to read for text and user items
GetHT.control:
        ANDI.W    #3,D0
        CMPI.W    #resCtrl,D0
        BNE.S     GetHT.procedure               ; button, check box or radio button
        PEA       GetHT.template(PC)            ; after the template, continue at .template
        MOVE.L    #'CNTL',D1
        BRA.S     DlgLoadItemRes
GetHT.template:
        MOVEA.L   (A2),A1                       ; A2 = the 'CNTL'
        MOVE.W    citProcID(A1),D0              ; its procID
        ; Error in this ROM: the ID of a 'CDEF' is procID divided by 16, but the code uses procID.
        ; For a check box it reads 'CDEF' 1, the scroll bar, and not 'CDEF' 0.
GetHT.procedure:
        MOVE.L    #'CDEF',D1
        BRA.S     DlgLoadRes
GetHT.icon:
        MOVE.L    #'ICON',D1
        BRA.S     DlgLoadItemRes
GetHT.picture:
        MOVE.L    #'PICT',D1

;---------------------------------------------------------------------------------------------------
; DlgLoadItemRes                                                                            $00F73C
;
; Reads the icon, the picture or the control template of an item, and controls its purge.
; CouldDialog, CouldAlert, FreeDialog and FreeAlert use it.
;
; Name:  ours
; In:    A2  the item
;        D1.L  'ICON', 'PICT' or 'CNTL'
;        D4.W  LoadLockSw or FreeSw
; Out:   A2  the handle
; Uses:  D0, A0, A2, and what ResErrProc changes
;---------------------------------------------------------------------------------------------------
DlgLoadItemRes:
        MOVE.W    itmData+1(A2),D0
DlgLoadRes:
        SUBQ.W    #4,SP                         ; D0 = the ID
        MOVE.L    D1,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A2
        CMPI.W    #FreeSw,D4
        BEQ.S     DlgAllowPurge                 ; let the Memory Manager purge it
        MOVEA.L   A2,A0
        _HNoPurge
        RTS

;---------------------------------------------------------------------------------------------------
; DlgAllowPurge                                                                             $00F756
;
; Lets the Memory Manager purge a block again, if the block has the resPurgeable attribute in its
; file.
;
; Name:  ours
; In:    A2  the handle
;        A6  the frame of DlgStdEntry, for DlgInitItem and DlgUpdateItem
; Out:   none
; Uses:  D0, A0, and what ResErrProc changes
;---------------------------------------------------------------------------------------------------
DlgAllowPurge:
        SUBQ.W    #2,SP
        MOVE.L    A2,-(SP)
        _GetResAttrs
        MOVE.W    (SP)+,D0
        BTST      #resPurgeable,D0
        BEQ.S     DlgAllowPurge.exit            ; no such attribute: keep it
        MOVEA.L   A2,A0
        _HPurge
DlgAllowPurge.exit:
        RTS
DlgInitItem:
        ; Operation InitSw: D0 = the type of the item, A0 = its handle. Make or read the object of
        ; the item and put its handle in the list.
        MOVE.L    A0,D1                         ; itmHndl
        BEQ.S     DlgAllowPurge.new             ; 0: the item is new
        RTS                                     ; the program gave a handle: keep it
DlgAllowPurge.new:
        BTST      #bCtrlItem,D0
        BNE.S     DlgAllowPurge.control
        ; One rotate tests 2 types: bit 4, editText, goes to the carry and bit 3, statText, goes to
        ; the sign.
        ROXR.W    #5,D0
        BCS.S     DlgAllowPurge.text            ; editText
        BMI.S     DlgAllowPurge.text            ; statText
        ; The same for picItem in the carry and iconItem in the sign.
        ROXR.W    #2,D0
        BMI.S     DlgAllowPurge.icon            ; iconItem
        BCS.S     DlgAllowPurge.picture         ; picItem
        RTS                                     ; userItem: it has no data
DlgAllowPurge.text:
        LEA       itmData(A2),A0                ; a string in the item list
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                      ; its length
        _PtrToHand
        MOVE.L    A0,-(SP)
        BRA.S     DlgAllowPurge.store
DlgAllowPurge.icon:
        MOVE.L    #'ICON',D0
        BRA.S     DlgAllowPurge.getResource
DlgAllowPurge.picture:
        MOVE.L    #'PICT',D0
DlgAllowPurge.getResource:
        SUBQ.W    #4,SP
        MOVE.L    D0,-(SP)
        MOVE.W    itmData+1(A2),-(SP)
        _GetResource
        BRA.S     DlgAllowPurge.store
DlgAllowPurge.control:
        ANDI.W    #3,D0
        CMPI.W    #resCtrl,D0
        BNE.S     DlgAllowPurge.standard        ; button, check box or radio button
        SUBQ.W    #4,SP
        MOVE.W    itmData+1(A2),-(SP)           ; ID of the 'CNTL'
        MOVE.L    A4,-(SP)                      ; the window
        _GetNewControl
        MOVE.L    (SP),-(SP)                    ; one for MoveControl, one for the item
        MOVE.L    itmRect(A2),-(SP)             ; the item gives the position, the 'CNTL' gives the size
        _MoveControl
        BRA.S     DlgAllowPurge.valid
DlgAllowPurge.standard:
        SUBQ.W    #4,SP                         ; for the result
        MOVE.L    A4,-(SP)                      ; the window
        PEA       -dmCurRect(A6)
        PEA       itmData(A2)                   ; the title
        ST        -(SP)                         ; show it
        CLR.L     -(SP)                         ; value and minimum
        MOVE.W    #1,-(SP)                      ; maximum
        MOVE.W    D0,-(SP)                      ; procID: 0, 1 or 2, the same numbers as in the item type
        CLR.L     -(SP)                         ; refCon
        _NewControl
DlgAllowPurge.valid:
        PEA       -dmCurRect(A6)
        _ValidRect                              ; the control is on the screen: no update is necessary
DlgAllowPurge.store:
        MOVE.L    (SP)+,(A2)                    ; itmHndl
        RTS
DlgUpdateItem:
        ; Operation UpdateSw: draw the item only if it touches the region. The test uses a copy of
        ; the rectangle, 4 pixels larger on each side.
        MOVE.L    itmRect+4(A2),-(SP)
        MOVE.L    itmRect(A2),-(SP)
        MOVE.L    SP,-(SP)                      ; the copy on the stack
        MOVE.L    #-$30004,-(SP)                ; -4, -4: include the frame of the item
        _InsetRect
        SUBQ.W    #2,SP
        PEA       2(SP)                         ; the copy
        MOVE.L    updRgn(A6),-(SP)              ; the region from UpdtDialog
        _RectInRgn
        TST.B     (SP)+
        ADDQ.W    #8,SP                         ; ADDQ to SP does not change the condition codes
        BNE.S     DlgDrawVisible                ; it touches the region: draw it
        RTS

;---------------------------------------------------------------------------------------------------
; DlgDrawItem                                                                               $00F814
;
; Draws one item of a dialog if it is in view. For a userItem, it calls the draw procedure also when
; it is out of view. Controls are an exception: DrawControls or UpdtControls has drawn them before.
; It is also the operation DrawSw.
;
; Name:  ours, DrawItem in DialogMgr.a:2356
; In:    A2  the item
;        D3.W  its number, from 0
;        A4  the dialog
;        -dmCurRect(A6)  its rectangle
; Out:   none
; Uses:  D0-D2, D6, A0, A1, and what the procedure of a userItem, ResErrProc and the grafProcs of
;        the port change
; Apple: Toolbox/DialogMgr/DialogMgr.a:2356-2529
;---------------------------------------------------------------------------------------------------
DlgDrawItem:
        BSR.W     GetHT
        ANDI.B    #$7F,D0                       ; remove itemDisable
        BEQ.S     DlgDrawItem.user              ; userItem: call it also when it is out of view
        BSR.W     IsVisThing
        BEQ.S     DlgDrawItem.none              ; out of view
DlgDrawVisible:
        ; A0 = the handle of the item, D0 = its type. The rotates test 2 types each, as in
        ; DlgInitItem.
        BSR.W     GetHT
        BTST      #bCtrlItem,D0
        BNE.S     DlgDrawItem.control           ; control: no work
        ROXR.W    #5,D0
        BCS.S     DlgDrawItem.text              ; editText
        BMI.S     DlgDrawItem.text              ; statText
        ROXR.W    #2,D0
        BMI.S     DlgDrawItem.icon              ; iconItem
        BCS.S     DlgDrawItem.picture           ; picItem
DlgDrawItem.user:
        MOVE.L    (A2),D0                       ; the draw procedure from SetDItem
        BEQ.S     DlgDrawItem.none              ; none
        MOVE.L    A4,-(SP)                      ; the dialog
        MOVE.W    D3,-(SP)
        ADDQ.W    #1,(SP)                       ; the item number, from 1
        MOVEA.L   D0,A0
        JSR       (A0)
DlgDrawItem.none:
        RTS
DlgDrawItem.icon:
        PEA       -dmCurRect(A6)
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)                    ; one for LoadResource, one for PlotIcon
        _LoadResource                           ; the Memory Manager can have purged it
        _PlotIcon
        RTS
DlgDrawItem.picture:
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)                    ; one for LoadResource, one for DrawPicture
        _LoadResource
        PEA       -dmCurRect(A6)                ; the picture gets the size of the item
        _DrawPicture
DlgDrawItem.control:
        RTS
        ; statText and editText come here. TextEdit draws the active editText item.
DlgDrawItem.text:
        SMI       D6                            ; $FF for statText, 0 for editText
        CMP.W     editField(A4),D3
        BNE.S     DlgDrawItem.copyText          ; not the active item
        PEA       -dmCurRect(A6)
        MOVE.L    (SP),-(SP)                    ; one for EraseRect, one for TEUpdate
        _EraseRect
        MOVE.L    teHandle(A4),-(SP)
        _TEUpdate
DlgDrawItem.frame:
        TST.B     D6
        BNE.S     DlgDrawItem.exit              ; statText has no frame
        ; Draw the frame of an editText item.
        LEA       -dmCurRect(A6),A0
        MOVEQ     #1,D0                         ; pen size
        MOVEQ     #1,D1                         ; corners that are almost square
        MOVEQ     #3,D2                         ; the frame is 3 pixels out of the rectangle
        BSR.W     FrameOut
DlgDrawItem.exit:
        RTS
        ; Text that is not active: replace ^0 to ^3 in a copy of it, and draw the copy. The code
        ; does this for editText also. If the user types ^0, it changes into the ParamText text when
        ; the item is not active. Fault: ParamText is only for statText (Inside Macintosh I). The
        ; 1994 source does not change editText (DialogMgr.a:2490-2491). The code also uses a ^ that
        ; is byte 2 of a character with 2 bytes (DialogMgrPatches.a:701-728).
        ; Fault: the call of TextBox always has left alignment. If TESysJust is negative, the text
        ; goes from right to left. The active editText is then at the right side, but text of only
        ; one line is at the left side. The 1994 source gives TextBox the
        ; teJust of the dialog (DialogMgr.a:2512-2518).
DlgDrawItem.copyText:
        MOVEM.L   D2-D6/A2-A4,-(SP)
        MOVEA.L   (A2),A0
        _HandToHand                             ; a copy: the text of the item must not change
        MOVEA.L   A0,A2                         ; A2 = the copy
        MOVEQ     #0,D3                         ; D3 = offset in the copy
DlgDrawItem.rescan:
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVEA.L   (A0),A4
        ADDA.L    D3,A4                         ; A4 = the position in the text
        MOVE.L    D0,D5
        SUB.L     D3,D5                         ; D5 = the number of bytes after it
        BRA.S     DlgDrawItem.count
DlgDrawItem.character:
        CMPI.B    #'^',(A4)+
        BEQ.S     DlgDrawItem.caret
DlgDrawItem.next:
        ADDQ.W    #1,D3
DlgDrawItem.count:
        DBF       D5,DlgDrawItem.character
        ; The text is complete. Draw it and release the copy.
        MOVEA.L   A2,A0
        _HLock                                  ; TextBox can move the memory
        MOVE.L    (A2),-(SP)                    ; the text
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,-(SP)                      ; its length
        PEA       -dmCurRect(A6)
        CLR.W     -(SP)                         ; left alignment
        _TextBox
        MOVEA.L   A2,A0
        _DisposHandle
        MOVEM.L   (SP)+,D2-D6/A2-A4
        BRA.S     DlgDrawItem.frame             ; draw the frame of an editText item
        ; There is a ^. Compare the next byte with '0', '1', '2' and '3'.
        ; Fault: after a ^ at the end of the text, the next byte is not a part of the text. If the
        ; text is only ^ and this byte is '0' to '3', _Munger does not change it and the loop has no
        ; end.
DlgDrawItem.caret:
        LEA       DABeeper,A3                   ; 4 bytes before DAStrings
        MOVE.B    #'0'-1,D6
DlgDrawItem.digit:
        ADDQ.L    #4,A3                         ; the next text of ParamText
        ADDQ.W    #1,D6                         ; '0' to '3'
        CMPI.B    #'4',D6
        BEQ.S     DlgDrawItem.next              ; not ^0 to ^3: keep the ^
        CMP.B     (A4),D6
        BNE.S     DlgDrawItem.digit
        ; D4 = the handle of the text for this digit. Replace the 2 bytes with the text.
        MOVEQ     #0,D0                         ; length 0 if there is no text
        MOVE.L    (A3),D4
        BEQ.S     DlgDrawItem.replace
        MOVEA.L   D4,A0
        _HLock                                  ; Munger can move the memory
        MOVEA.L   (A0),A0
        MOVE.B    (A0)+,D0                      ; length byte
DlgDrawItem.replace:
        SUBQ.W    #4,SP
        MOVE.L    A2,-(SP)                      ; the copy
        MOVE.L    D3,-(SP)                      ; offset of the ^
        CLR.L     -(SP)                         ; no text to find: replace at the offset
        MOVE.L    #2,-(SP)                      ; the ^ and the digit
        MOVE.L    A0,-(SP)                      ; the new text
        MOVE.L    D0,-(SP)                      ; its length
        _Munger
        ; The loop starts again at the same offset, thus it also examines the new text. If the text
        ; for ^0 contains ^0, this loop has no end.
        MOVE.L    (SP)+,D0                      ; the code ignores the offset after the new text
        TST.L     D4
        BEQ.S     DlgDrawItem.rescan            ; there is no handle to unlock
        MOVEA.L   D4,A0
        _HUnlock
        BRA.S     DlgDrawItem.rescan
DlgDisposeItem:
        ; In Apple's source this is DispItem (DialogMgr.a:2536).
        ; Operation DispSw: release the text handle of an item. Icons and pictures stay in memory
        ; for the Resource Manager. The handle in the list becomes 0, if it is no control.
        ROR.W     #3,D0                         ; bit 2, ctrlItem, goes to the carry
        BCS.W     DlgDrawItem.control           ; a control: CloseWindow releases it
        ROXR.W    #2,D0
        BCS.S     DlgDrawItem.disposeText       ; editText
        BMI.S     DlgDrawItem.disposeText       ; statText
DlgDrawItem.clear:
        CLR.L     (A2)                          ; itmHndl
        RTS
DlgDrawItem.disposeText:
        _DisposHandle
        BRA.S     DlgDrawItem.clear
        ; No code comes here. These instructions release a control, but the branch at $00F91A goes
        ; to an RTS and not to them. Apple's source of 1994 gives the reason: some programs release
        ; their controls before they call DisposDialog, and a second release is an error.
        MOVE.L    A0,-(SP)
        _DisposControl
        BRA.S     DlgDrawItem.clear
DBActivate:
        ; DlgHandleEvent comes here for an activate event. The 2 SetPort calls have no effect:
        ; ClaimEvent read A4 from the same field, and BeginInWind made this window the port.
        MOVEA.L   -dmEvtMessage(A6),A0          ; the window
        TST.W     editField(A0)
        BMI.S     DlgNoItemHit                  ; no active editText item
        MOVE.L    teHandle(A0),-(SP)
        MOVE.L    A0,-(SP)
        _SetPort
        BTST      #activeFlag,-dmEvtMods+1(A6)
        BEQ.S     DlgDrawItem.deactivate
        _TEActivate                             ; show the selection or the caret
        BRA.S     DlgDrawItem.setPort
DlgDrawItem.deactivate:
        _TEDeactivate
DlgDrawItem.setPort:
        MOVE.L    A4,-(SP)                      ; the same window as before
        _SetPort
        BRA.S     DlgNoItemHit                  ; the result: no item

;---------------------------------------------------------------------------------------------------
; DlgHandleEvent                                                                            $00F958
;
; Processes one event for a dialog. It finds the item that the event is for, and lets TextEdit or
; the Control Manager do the work.
;
; Name:  ours, EventAD in DialogMgr.a:2627
; In:    -dmTheEvent(A6)  a copy of the event record
;        A2  the active editText item, if there is one
;        A3  the item list, locked
;        A4  the dialog
; Out:   D3.W  the item, from 1, or -1 if there is no item for the program
; Uses:  D0-D3, D5, D7, A0-A2, and what the window and control definitions, the actionProc, the
;        grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify and JGNEFilter
;        change
; Apple: Toolbox/DialogMgr/DialogMgr.a:2627-2806
;---------------------------------------------------------------------------------------------------
DlgHandleEvent:
        MOVE.W    -dmTheEvent(A6),D0
        SUBQ.W    #mButDwnEvt,D0
        BEQ.W     DlgHandleEvent.mouse
        SUBQ.W    #2,D0                         ; keyDwnEvt
        BEQ.S     DlgHandleEvent.key
        SUBQ.W    #2,D0                         ; autoKeyEvt
        BEQ.S     DlgHandleEvent.key
        SUBQ.W    #1,D0                         ; updatEvt
        BEQ.S     DlgHandleEvent.update
        SUBQ.W    #2,D0                         ; activateEvt
        BEQ.S     DBActivate
        TST.W     editField(A4)
        BMI.S     DlgNoItemHit                  ; no active editText item
        MOVE.L    teHandle(A4),-(SP)
        _TEIdle                                 ; a different event: flash the caret
DlgNoItemHit:
        MOVEQ     #-1,D3
        RTS
        ; Update event: draw all the items.
DlgHandleEvent.update:
        MOVE.L    A4,-(SP)                      ; 3 times: each trap removes one
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        _BeginUpDate                            ; the update region becomes the visRgn, thus only new parts change
        _DrawDialog
        _EndUpDate
        BRA.S     DlgNoItemHit
        ; Key event: give the key to TextEdit. The Tab key goes to the next editText item.
DlgHandleEvent.key:
        MOVE.B    -dmEvtChar(A6),D1
        CMPI.B    #9,D1                         ; the Tab key
        BEQ.S     DlgHandleEvent.tab
        MOVE.W    editField(A4),D3
        BMI.S     DlgNoItemHit                  ; no text to type in
        MOVE.W    D1,-(SP)
        MOVE.L    teHandle(A4),-(SP)
        _TEKey
        BRA.S     DlgHandleEvent.hitHop
        ; Tab key: examine the items from the active item to the end of the list, and then from the
        ;          start.
DlgHandleEvent.tab:
        CLR.W     D5                            ; cycle 1
        MOVE.W    editField(A4),D3
        BSR.W     GetDLItem                     ; D7 = the position of the active item in the list
DlgHandleEvent.nextField:
        BSR.W     NxtItem                       ; A2 = the item after it
        BEQ.S     DlgHandleEvent.endOfList      ; end of the list
        CMP.W     editField(A4),D3
        BEQ.S     DlgNoItemHit                  ; back at the active item: no other one is in view
        BTST      #bEditText,itmType(A2)
        BEQ.S     DlgHandleEvent.nextField
        BSR.W     IsVisItem
        BEQ.S     DlgHandleEvent.nextField      ; out of view
        MOVE.L    #$7FFF,D2                     ; from 0 to 32767: select all
        BSR.W     DlgChangeField
DlgHandleEvent.hitHop:
        BRA.S     DlgHandleEvent.hitHop2
DlgHandleEvent.endOfList:
        TST.W     D5
        BMI.S     DlgNoItemHit                  ; the end of cycle 2
        MOVEQ     #-1,D5                        ; cycle 2: start again at item 0
        MOVEQ     #-1,D3
        TST.W     editField(A4)                 ; without an active item, cycle 1 examined the full list
        BPL.S     DlgHandleEvent.nextField
DlgHandleEvent.noItem:
        BRA.S     DlgNoItemHit
        ; Click: find the item at this point.
DlgHandleEvent.mouse:
        MOVE.L    -dmEvtMouse(A6),-dmLocalPoint(A6)
        PEA       -dmLocalPoint(A6)
        _GlobalToLocal
        MOVEQ     #-1,D3                        ; start before item 0
DlgHandleEvent.nextItem:
        BSR.W     NxtItem                       ; A2 = the item, dmCurRect = its rectangle
        BEQ.S     DlgHandleEvent.noItem         ; the point is not in an item
        SUBQ.W    #2,SP
        MOVE.L    -dmLocalPoint(A6),-(SP)
        PEA       -dmCurRect(A6)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     DlgHandleEvent.nextItem       ; not in this item
        BTST      #bCtrlItem,itmType(A2)
        BEQ.S     DlgHandleEvent.notControl     ; not a control
        ; A click in a control: follow the mouse until the user releases the button.
        SUBQ.W    #2,SP
        MOVE.L    -dmLocalPoint(A6),-(SP)
        MOVE.L    A4,-(SP)
        PEA       -dmWhichCtrl(A6)
        _FindControl
        MOVE.W    (SP)+,D0
        BEQ.S     DlgHandleEvent.noItem         ; in the rectangle, but not in an active control
        SUBQ.W    #2,SP
        MOVE.L    -dmWhichCtrl(A6),-(SP)
        MOVE.L    -dmLocalPoint(A6),-(SP)
        MOVE.L    MinusOne,-(SP)                ; -1: use the action procedure of the control
        _TrackControl
        TST.W     (SP)+
        BEQ.S     DlgHandleEvent.noItem         ; the user released the button out of the part
DlgHandleEvent.hitHop2:
        BRA.S     DlgHandleEvent.hit
        ; A click in text: make the item active and give the click to TextEdit.
DlgHandleEvent.notControl:
        BTST      #bEditText,itmType(A2)
        BEQ.S     DlgHandleEvent.hit            ; icon, picture, statText or userItem: a click is sufficient
        CMP.W     editField(A4),D3
        BEQ.S     DlgHandleEvent.clickText      ; it is the active item
        MOVEQ     #0,D2                         ; caret at the start: TEClick then moves it
        BSR.S     DlgChangeField
DlgHandleEvent.clickText:
        TST.W     editField(A4)
        BMI.S     DlgHandleEvent.hit
        MOVE.L    -dmLocalPoint(A6),-(SP)
        BTST      #1,-dmEvtMods(A6)             ; the high byte: the Shift key
        SNE       -(SP)                         ; with Shift, the click extends the selection
        MOVE.L    teHandle(A4),-(SP)
        _TEClick
        ; The item did its work. Its number goes to the program if itemDisable is clear.
DlgHandleEvent.hit:
        BTST      #bItemDisable,itmType(A2)
        BNE.W     DlgHandleEvent.noItem         ; itemDisable: do not tell the program
        ADDQ.W    #1,D3                         ; the program counts from 1
        RTS

;---------------------------------------------------------------------------------------------------
; DlgChangeField                                                                            $00FA76
;
; Makes a different editText item the active one. All editText items of a dialog use one TextEdit
; record. Thus the routine first puts the record back to its initial state.
;
; Name:  ours, ChangeField in DialogMgr.a:2818
; In:    A2  the new item, or the item that was active if D3 is -1. Its handle must not be 0
;        D3.W  its number, from 0, or -1 for no active item
;        D2.L  the selection: start in the high word, end in the low word
;        A4  the dialog
;        -dmCurRect(A6)  the rectangle of the new item
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:2818-2849
;---------------------------------------------------------------------------------------------------
DlgChangeField:
        TST.W     editField(A4)
        BMI.S     DlgChangeField.setNew         ; no active item
        MOVEA.L   teHandle(A4),A0
        MOVEA.L   (A0),A0
        MOVE.L    teViewRect(A0),-(SP)
        MOVE.L    (A0),-(SP)                    ; teDestRect: its top left corner
        PEA       4(SP)                         ; the corner of teViewRect
        _SubPt                                  ; the difference stays on the stack for TEScroll
        MOVE.L    teHandle(A4),-(SP)
        _TEScroll                               ; the text is at its start again
        MOVE.L    teHandle(A4),-(SP)
        _TEDeactivate                           ; remove the caret or the highlight
DlgChangeField.setNew:
        BSR.S     DlgSetItNew
        TST.W     editField(A4)
        BMI.S     DlgChangeField.exit           ; no new item
        MOVE.L    teHandle(A4),-(SP)
        _TEActivate                             ; show the caret or the highlight
DlgChangeField.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DlgSetNewEdit                                                                             $00FAAA
;
; Gives an editText item to TextEdit, if it is not the active item.
;
; Name:  ours, SetNewEdit in DialogMgr.a:2861
; In:    the same as DlgSetItNew, which follows
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:2861-2864
;---------------------------------------------------------------------------------------------------
DlgSetNewEdit:
        CMP.W     editField(A4),D3
        BEQ.S     DlgEditDone                   ; it is active

;---------------------------------------------------------------------------------------------------
; DlgSetItNew                                                                               $00FAB0
;
; Puts the text, the rectangle and the selection of an editText item in the TextEdit record of the
; dialog.
;
; Name:  ours, SetItNew in DialogMgr.a:2866
; In:    A2  the item
;        D3.W  its number, from 0, or -1 for no active item
;        D2.L  the selection: start in the high word, end in the low word, or -2 to keep the
;        selection
;        A4  the dialog
;        -dmCurRect(A6)  the rectangle of the item
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:2866-2912
;---------------------------------------------------------------------------------------------------
DlgSetItNew:
        MOVE.L    (A2),D0                       ; itmHndl: the text
        BLE.S     DlgEditDone                   ; there is no text
        MOVE.W    D3,editField(A4)
        BMI.S     DlgEditDone                   ; -1: no item is active
        MOVEA.L   teHandle(A4),A0
        MOVEA.L   (A0),A1
        MOVE.L    D0,teTextH(A1)                ; TextEdit works directly on the text of the item
        MOVEQ     #-2,D0
        CMP.L     D0,D2
        BEQ.S     DlgSetItNew.rects             ; keep the selection
        MOVE.L    D2,teSelStart(A1)             ; and teSelEnd
DlgSetItNew.rects:
        LEA       (A1),A0                       ; teDestRect
        MOVE.L    -dmCurRect(A6),(A0)+
        MOVE.L    -dmCurRect+4(A6),(A0)+
        MOVE.L    -dmCurRect(A6),(A0)+          ; teViewRect
        MOVE.L    -dmCurRect+4(A6),(A0)+
        ST        teClikLoc(A1)                 ; no text offset is there: the next click cannot be a double click
        ; If the item is at most 2 pixels higher than a text row, make the destRect 2 times as wide.
        ; Long text then scrolls to the left. It does not continue on a row that the user cannot
        ; see. Fault: if TESysJust is negative, the text is at the right side of this wide destRect,
        ; thus out of the viewRect if it is not wider than the item. The user does not see it then.
        ; The 1994 source keeps the width of the item then (DialogMgr.a:2898-2899).
        LEA       (A1),A0                       ; teDestRect
        MOVEQ     #2,D0                         ; a margin of 2 pixels
        ADD.W     (A0)+,D0                      ; top
        ADD.W     teLineHite(A1),D0             ; the bottom of the first text row
        MOVE.W    (A0)+,D1                      ; left
        CMP.W     (A0)+,D0                      ; bottom
        BLT.S     DlgSetItNew.autoScroll        ; the item is higher: keep the width
        SUB.W     (A0),D1                       ; left - right, which is minus the width
        SUB.W     D1,(A0)                       ; right side + width
DlgSetItNew.autoScroll:
        ST        -(SP)                         ; on
        MOVE.L    teHandle(A4),-(SP)
        _TEAutoView
        MOVE.L    teHandle(A4),-(SP)
        _TECalText                              ; divide the text into lines
DlgEditDone:
        RTS

;---------------------------------------------------------------------------------------------------
; IsVisItem                                                                                 $00FB08
;
; Tells if an item is in view: its rectangle must touch the portRect of the window. HideDItem moves
; an item out of view.
;
; Name:  Apple, DialogMgr.a:3105
; In:    A2  the item
;        A4  the dialog
; Out:   condition NE  the item is in view
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:3105-3110
;---------------------------------------------------------------------------------------------------
IsVisItem:
        MOVEQ     #0,D0                         ; use the rectangle as it is
        BRA.S     DlgIsVis

;---------------------------------------------------------------------------------------------------
; IsVisThing                                                                                $00FB0C
;
; Tells if an item or its frame is in view. The test uses a rectangle that is 4 pixels larger on
; each side.
;
; In:    A2  the item
;        A4  the dialog
; Out:   condition NE  the item or its frame is in view
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:3112-3128
;---------------------------------------------------------------------------------------------------
IsVisThing:
        MOVE.L    #-$30004,D0                   ; -4, -4
DlgIsVis:
        MOVE.L    itmRect+4(A2),-(SP)
        MOVE.L    itmRect(A2),-(SP)
        MOVE.L    SP,-(SP)                      ; the copy on the stack
        MOVE.L    D0,-(SP)
        _InsetRect
        CLR.W     -(SP)                         ; for the result
        PEA       2(SP)                         ; the copy
        PEA       portRect(A4)
        PEA       $A(SP)                        ; the copy again: SectRect writes the intersection there
        _SectRect
        MOVE.B    (SP)+,D0
        ADDQ.W    #8,SP                         ; ADDQ to SP does not change the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; FrameOut                                                                                  $00FB36
;
; Draws an outline with circular corners around a rectangle.
;
; In:    A0  the rectangle. It is the same at the end
;        D0.W  pen size, which is the thickness of the frame
;        D1.W  width and height of the circular corners
;        D2.W  distance from the rectangle to the outer side of the frame
; Out:   the port has the new pen size
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/DialogMgr/DialogMgr.a:3136-3158
;---------------------------------------------------------------------------------------------------
FrameOut:
        ; The code pushes the arguments of 4 traps in the opposite order, and then calls the 4 traps
        ; one after the other.
        MOVE.L    A0,-(SP)                      ; for InsetRect 2: make it small again
        MOVE.W    D2,-(SP)
        MOVE.W    D2,-(SP)
        MOVE.L    A0,-(SP)                      ; for FrameRoundRect
        MOVE.W    D1,-(SP)
        MOVE.W    D1,-(SP)
        MOVE.L    A0,-(SP)                      ; for InsetRect 1: make it larger
        NEG.W     D2
        MOVE.W    D2,-(SP)
        MOVE.W    D2,-(SP)
        MOVE.W    D0,-(SP)                      ; for PenSize
        MOVE.W    D0,-(SP)
        _PenSize
        _InsetRect
        _FrameRoundRect
        _InsetRect
        RTS

;---------------------------------------------------------------------------------------------------
; StrToHandle                                                                               $00FB58
;
; Makes a copy of a string in a new handle.
;
; Name:  Apple, DialogMgr.a:3166
; In:    A0  the string
; Out:   A0  the handle, or 0 if there is no memory
; Uses:  D0, A0
; Apple: Toolbox/DialogMgr/DialogMgr.a:3166-3172
;---------------------------------------------------------------------------------------------------
StrToHandle:
        MOVEM.L   D0-D2/A1-A2,-(SP)             ; D0 is last on the stack
        ; A Pascal function has 4 bytes for its result above the argument. The code does not make
        ; them: the trap writes its result on the saved D0.
        MOVE.L    A0,-(SP)
        _NewString
        MOVEA.L   (SP)+,A0                      ; the result, which was the saved D0
        MOVEM.L   (SP)+,D1-D2/A1-A2             ; the other registers
        RTS

;---------------------------------------------------------------------------------------------------
; NxtItem                                                                                   $00FB68
;
; Finds the next item in an item list. Each item has a different length, thus the routine starts
; from the position of the last item, in D7.
;
; Name:  Apple, DialogMgr.a:3201
; In:    D3.W  the last item, from 0, or -1 to start
;        D7.W  its offset in the list. If D3 is -1, the routine sets D7
;        A3  the item list, locked
;        A6  the frame of DlgStdEntry
; Out:   D3.W  the item
;        D7.W  its offset
;        A2  the item, or 0 at the end of the list
;        -dmCurRect(A6)  its rectangle
;        condition EQ  end of the list
; Uses:  D0, D1, D3, D7, A0-A2
; Apple: Toolbox/DialogMgr/DialogMgr.a:3201-3207
;---------------------------------------------------------------------------------------------------
NxtItem:
        ADDQ.W    #1,D3
        BEQ.S     GetDLItem                     ; the first item: start at offset 0
        MOVE.L    D2,-(SP)
        MOVEQ     #1,D0                         ; go one item forward
        BRA.S     DlgItemCommon

;---------------------------------------------------------------------------------------------------
; GetDLItem                                                                                 $00FB72
;
; Finds an item in an item list by its number, and copies its rectangle to dmCurRect. An item has a
; handle, a rectangle, a type byte, and data with a length byte. The length of all this is always
; even.
;
; In:    D3.W  the item, from 0
;        A3  the item list, locked
;        A6  the frame of DlgStdEntry
; Out:   A2  the item, or 0
;        D7.W  its offset in the list, for NxtItem
;        -dmCurRect(A6)  its rectangle
;        condition EQ  there is no such item
; Uses:  D0, D1, D7, A0-A2
; Apple: Toolbox/DialogMgr/DialogMgr.a:3209-3240
;---------------------------------------------------------------------------------------------------
GetDLItem:
        MOVE.L    D2,-(SP)
        MOVEQ     #0,D7
        MOVE.W    D3,D0                         ; number of items before it
        BLT.S     GetDLItem.noItem              ; a negative number: no item
DlgItemCommon:
        MOVEQ     #0,D2                         ; the length byte becomes a word
        MOVE.L    A3,D1
        BEQ.S     GetDLItem.noItem              ; the dialog has no item list
        MOVEA.L   (A3),A2
        MOVE.W    (A2)+,D1                      ; the last item number, from 0
        CMP.W     D3,D1
        BGE.S     GetDLItem.count               ; the item is in the list
GetDLItem.noItem:
        SUBA.L    A2,A2                         ; 0
        BRA.S     GetDLItem.exit
GetDLItem.skip:
        MOVE.B    itmData(A2,D7.W),D2           ; the length byte
        ADD.W     D2,D7
        ADDI.W    #$F,D7                        ; 14 bytes before the data, and 1 for an odd length
        ANDI.W    #$FFFE,D7                     ; even
GetDLItem.count:
        DBF       D0,GetDLItem.skip
        ADDA.W    D7,A2                         ; A2 = the item
        BSR.S     GetCurRect
GetDLItem.exit:
        MOVE.L    (SP)+,D2
        MOVE.L    A2,D0                         ; EQ if there is no item
        RTS

;---------------------------------------------------------------------------------------------------
; GetCurRect                                                                                $00FBA8
;
; Copies the rectangle of an item to the stack frame.
;
; Name:  Apple, DialogMgr.a:3242
; In:    A2  the item
;        A6  the frame of DlgStdEntry
; Out:   -dmCurRect(A6)  the rectangle
; Uses:  A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:3242-3247
;---------------------------------------------------------------------------------------------------
GetCurRect:
        LEA       itmRect(A2),A0
        LEA       -dmCurRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        RTS
DMGREND:
