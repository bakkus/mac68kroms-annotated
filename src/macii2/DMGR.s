; DMGR.s
; Dialog Manager (Toolbox/DialogMgr/DialogMgr.a)
; $01382E-$014902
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
;     iconItem                           data: ID of the icon      handle: a color icon or an 'ICON'
;     picItem                            data: ID of the 'PICT'    handle: the 'PICT'
;     userItem                           data: none                "handle": the draw procedure
;
; For each item with a handle of 0, NewDialog makes the object and writes its handle into the list.
; Thus GetNewDialog and the alerts give it a copy of the 'DITL'. A userItem has no object: SetDItem
; gives it a draw procedure. The list has no flag for a hidden item: HideDItem moves the item $4000
; points to the right.
; The internal routines count the items from 0, and the traps count them from 1. Only FindDItem
; gives a number from 0 to the program.
;
; COLOR. These resources give color to a dialog. GetNewDialog and the alerts look for the first 3,
; and each dialog with an icon looks for a 'cicn':
;
;     'dctb'    ID of the 'DLOG'    the colors of a dialog window
;     'actb'    ID of the 'ALRT'    the colors of an alert window
;     'ictb'    ID of the 'DITL'    the colors and the text styles of the items
;     'cicn'    ID of the icon      a color icon, in place of the 'ICON' with this ID
;
; With a 'dctb' or 'actb', DlgOpenColor makes a window with a color port. The window is invisible
; until it has its colors. Without this table, the port is black and white, and the 'ictb' has no
; effect. The trap _NewCDialog also makes a color port, but the program sets the colors.
;
; The auxiliary record of the window (WMGR.s) has the handle of a copy of the 'ictb' in its field
; dialogCItem. The 'ictb' starts with 4 bytes for each item. The word at 2 is the offset of more
; data in the 'ictb':
;
;     control     0: the length of a color table for _SetCtlColor     2: offset of this table
;     text        0: flags, which tell the fields to use              2: offset of a text style
;
; A text style has the font, the face, the size, the 2 colors and the mode. Before TextEdit works
; on an item, DlgSetUpText writes the fields with a flag into the port. The font, the face, the size
; and the mode also go into the TextEdit record. After the work, DlgRestoreTE gives the record and
; the port the values of before, but it has a fault in the part for the port. Thus items with
; different styles can use the same TextEdit record.
;
; ONE TEXTEDIT RECORD is sufficient for all editText items. The active item puts its text handle and
; its rectangle there, and TextEdit works directly on the text of the item (DlgSetItNew).
; DlgDrawItem draws all other text with TextBox, from a copy. In the copy of a statText item, it
; replaces ^0 to ^3 with the 4 texts of ParamText.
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
;     DispSw      CloseDialog: release the texts and the color icons
;     LoadLockSw  CouldDialog, CouldAlert: read the resources and prevent a purge
;     FreeSw      FreeDialog, FreeAlert: permit the purge again, if a resource has resPurgeable
;
; EVENTS. ModalDialog is a loop. It gets an event and gives it to the filter of the program, or to
; DlgDefaultFilter, which looks for the Return and Enter keys. If the filter does not end the loop,
; IsDialogEvent examines the event. An event for a dialog goes to DialogSelect. The loop ends when
; the filter or DialogSelect gives an item. An event that is not for a dialog has no effect, but a
; click calls the sound procedure in DABeeper. A program can also call IsDialogEvent and
; DialogSelect in its event loop.
; DlgHandleEvent does the work of DialogSelect:
;
;     update         _BeginUpDate, _DrawDialog, _EndUpDate
;     activate       show or remove the selection in the active text
;     key            Tab selects the next editText item. All other keys go to the active text
;     mouse down     _TrackControl for a control, _TEClick for an editText item
;     all others     _TEIdle, if there is an active text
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
; again. The same is true for the icon of the alert. A dialog that is not an alert does not get this
; frame.
;
; FAULTS. DlgDefaultFilter, Alert, CloseDialog, GetNewDialog, IsDialogEvent, DialogSelect,
; DlgGetColors, DlgScanAndWDEF, SetIText, SelIText, DlgLoadCDEF, DlgDrawItem, DlgSetUpText and
; DlgRestoreTE have faults.

DMGR:
        ; The rectangle of the icon in an alert box, 32 by 32 points. The Dialog Manager starts
        ; here:
        ; only its alert routine uses this rectangle and the string after it. Apple's map of the ROM
        ; names this address DMGR and IAPPEND.
        DC.W      10,20,42,52                   ; top, left, bottom, right
AlertNoTitle:
        ; The title of an alert box: an empty string. The byte after the length has no function.
        DC.B      0,0

;---------------------------------------------------------------------------------------------------
; InitDialogs                                                                               $013838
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
; Zounds                                                                                    $013866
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
        MOVE.W    #3,-(SP)                      ; the duration, which SystemBeep does not read
        _SysBeep
        MOVEA.W   #6,A0                         ; 100 ms without sound
        _Delay
        SUBQ.W    #1,D2                         ; its condition codes go to the BEQ
        BRA.S     Zounds.beep
Zounds.done:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; DlgDefaultFilter                                                                          $01387E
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
        ; dialog also when it has itemDisable. Inside Macintosh gives only an enabled item.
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
; StopAlert                                                                                 $0138EE
;
; Shows an alert with the stop icon. This is 'cicn' 0, or 'ICON' 0 if there is no 'cicn'. See
; CmnAlert.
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
; NoteAlert                                                                                 $0138F2
;
; Shows an alert with the note icon. This is 'cicn' 1, or 'ICON' 1 if there is no 'cicn'. See
; CmnAlert.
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
; CautionAlert                                                                              $0138F6
;
; Shows an alert with the caution icon. This is 'cicn' 2, or 'ICON' 2 if there is no 'cicn'. See
; CmnAlert.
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
; Alert                                                                                     $0138FA
;
; Shows an alert without an icon. The code continues into CmnAlert. The alert gets color if there
; is an 'actb' resource with the ID of the 'ALRT'. The icon has color if there is a 'cicn' resource
; with its ID.
;
; In:    4(SP).L  event filter for ModalDialog, or 0
;        8(SP).W  ID of the 'ALRT' template
; Out:   $A(SP).W  the item that ModalDialog returns, or -1 if there was no box
; Uses:  D0-D2, A0, A1, and what the event filter, the window and control definitions, the
;        actionProc, the grafProcs, an FKEY resource, DragHook, DeskHook, ResErrProc, EjectNotify
;        and JGNEFilter change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:525-678
;---------------------------------------------------------------------------------------------------
Alert:
        MOVEQ     #-1,D0                        ; no icon
CmnAlert:
        BSR.W     DlgStdEntry
        MOVE.W    #-1,ABResult(A6)              ; the result if there is no box
        MOVE.W    D0,D3                         ; the icon
        ; Read the template and find the stage.
        MOVE.W    IDNumber(A6),D0
        BSR.W     GetAHndl                      ; A2 = its handle, locked, A1 = its address. Its color table goes to dmWinColors
        BEQ.W     Alert.exit                    ; no 'ALRT', or an error of its load: the result is -1
        MOVE.W    ACount,D0
        MOVE.W    IDNumber(A6),D1
        CMP.W     ANumber,D1                    ; the same alert as the last time?
        BEQ.S     Alert.stage                   ; yes: ACount is the stage
        MOVE.W    D1,ANumber
        MOVEQ     #0,D0                         ; a new alert starts at 0
Alert.stage:
        MOVE.W    D0,ACount
        MOVE.W    aStages(A1),D4                ; 4 bits for each stage, the first in the low bits
Alert.shift:
        SUBQ.W    #1,D0
        BLT.S     Alert.stageReady              ; the low bits of D4 are the correct ones
        LSR.W     #4,D4
        BRA.S     Alert.shift
Alert.stageReady:
        ANDI.W    #$F,D4
        ; Make the sound. Sound without a box is possible.
        MOVE.L    D4,D0
        ANDI.W    #3,D0                         ; bits 0 and 1: the sound number
        BSR.W     CallSound
        BTST      #dmAlertBoxBit,D4
        BEQ.W     Alert.unlock
        ; Remove the clicks and keys that the user made before the alert. The mask has events 0 to
        ; 8, but FlEvtMask in _FlushEvents does not let it remove disk events.
        MOVE.L    #FEMask,D0
        _FlushEvents
        ; Open the box. If it has colors, it is first invisible, and DlgOpenColor shows it
        ; after it sets the colors.
        MOVE.W    aItems(A1),D0
        BSR.W     GetILCopy                     ; A0 = a copy of the item list, and a copy of its 'ictb'
        BEQ.W     Alert.unlock                  ; no 'DITL', or no memory
        MOVEA.L   (A2),A1                       ; GetILCopy changes A1: get the address again
        SUBQ.W    #4,SP
        CLR.L     -(SP)                         ; NewDialog allocates the window record
        PEA       (A1)                          ; bounds
        PEA       AlertNoTitle(PC)              ; an empty title
        MOVE.B    -dmNoColors(A6),-(SP)         ; visible, but not if it has colors
        MOVE.W    #dBoxProc,-(SP)
        MOVE.L    MinusOne,-(SP)                ; in front of all windows
        CLR.W     -(SP)                         ; no close box
        CLR.L     -(SP)                         ; refCon
        MOVE.L    A0,-(SP)                      ; the item list
        TST.B     -dmNoColors(A6)
        BNE.S     Alert.noColors                ; no colors
        ST        -dmShowLater(A6)              ; an alert is always visible
        BSR.W     DlgOpenColor                  ; the result is on the stack, as from the trap
        BRA.S     Alert.opened
Alert.noColors:
        _NewDialog
Alert.opened:
        MOVEA.L   (SP),A4                       ; A4 = the dialog. It stays on the stack for SetPort
        PEA       -dmOldPort(A6)
        _GetPort
        _SetPort
        ; Draw the icon, in color if possible. Fault: GetCIcon makes a new block for each call, and
        ; no code releases it. Each alert with a 'cicn' leaves this block in the heap.
        ; The source of 1994 has a DisposeCIcon here (DialogMgr.a:615-623).
        TST.W     D3
        BMI.S     Alert.makeDefault             ; no icon
        SUBQ.W    #4,SP
        MOVE.W    D3,-(SP)                      ; icon ID
        _GetCIcon
        MOVE.L    (SP)+,D0
        BEQ.S     Alert.plainIcon               ; no 'cicn', or no memory for it
        PEA       DMGR(PC)
        MOVE.L    D0,-(SP)
        _PlotCIcon
        BRA.S     Alert.makeDefault
Alert.plainIcon:
        SUBQ.W    #4,SP
        MOVE.W    D3,-(SP)                      ; icon ID
        _GetIcon
        MOVE.L    (SP)+,D0
        BEQ.S     Alert.makeDefault             ; no icon from GetIcon: continue without it
        PEA       DMGR(PC)                      ; the same rectangle
        MOVE.L    D0,-(SP)
        _PlotIcon
        ; Find the default button and draw a thick frame around it. DialogSelect does not draw this
        ; frame again after an update.
Alert.makeDefault:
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
Alert.unlock:
        MOVEA.L   A2,A0
        _HUnlock
        MOVE.W    ACount,D1
        ADDQ.W    #1,D1
        CMPI.W    #4,D1
        BLT.S     Alert.setStage                ; the stage was 0, 1 or 2
        MOVEQ     #3,D1                         ; stay at the maximum
Alert.setStage:
        MOVE.W    D1,ACount
Alert.exit:
        MOVEQ     #6,D0                         ; size of the arguments
        BRA.W     DlgStdExit

;---------------------------------------------------------------------------------------------------
; GetILCopy                                                                                 $013A1C
;
; Makes a copy of a 'DITL'. The Dialog Manager changes the list while the dialog is open, because it
; puts handles in the items. The 'DITL' in memory must stay the same for the next dialog. It also
; copies the 'ictb' with the same ID, which has the colors and the text styles of the items.
;
; Name:  Apple, DialogMgr.a:692
; In:    D0.W  ID of the 'DITL'
;        A6  the frame of DlgStdEntry
; Out:   A0  handle of the copy
;        -dmItemColors(A6).L  handle of the copy of the 'ictb', or 0
;        condition EQ  the 'DITL' does not load, or there is no memory for the copy
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:692-715
;---------------------------------------------------------------------------------------------------
GetILCopy:
        SUBQ.W    #4,SP
        MOVE.L    #'DITL',-(SP)
        MOVE.W    D0,-(SP)
        BSR.W     DlgGetIctb                    ; reads the 'ictb'. The arguments for GetResource stay below it on the stack
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0
        BEQ.S     GetILCopy.exit                ; no 'DITL', or an error of its load
        _HandToHand                             ; A0 = the copy
        TST.W     D0                            ; the error code
        SEQ       D0                            ; $FF = no error
        TST.B     D0                            ; thus EQ is the error, as for a 'DITL' that is not there
GetILCopy.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CallSound                                                                                 $013A42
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
; GetNewDialog                                                                              $013A58
;
; Makes a dialog window from a 'DLOG' template and its 'DITL' item list. It pushes the fields of the
; template as arguments and calls NewDialog. If there is a 'dctb' resource with the ID of the
; 'DLOG', it makes a dialog with a color port.
;
; In:    4(SP).L  the window that will be in front of this one, or -1 for the front
;        8(SP).L  memory for the dialog record, or 0
;        $C(SP).W  ID of the 'DLOG'
; Out:   $E(SP).L  the dialog, or 0 if the 'DLOG' or the 'DITL' does not load, or if there is no
;                 memory for the copy of the 'DITL'
; Uses:  D0-D7, A0-A4, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change. D3-D7 and A2-A4 change only if GetILCopy gives EQ
; Apple: Toolbox/DialogMgr/DialogMgr.a:746-788
;---------------------------------------------------------------------------------------------------
GetNewDialog:
        BSR.W     DlgStdEntry
        CLR.L     gndResult(A6)                 ; the result if a resource is not there
        ; Read the template and its color table.
        MOVE.W    gndID(A6),D0
        BSR.W     DlgGetDHndl                   ; A2 = the handle of the template, locked, A1 = its address
        BEQ.S     GetNewDialog.exit             ; no 'DLOG', or an error of its load
        SUBQ.W    #4,SP
        MOVE.L    gndStorage(A6),-(SP)          ; wStorage
        MOVE.L    A1,-(SP)                      ; dBounds is the first field
        PEA       dTitle(A1)
        ADDQ.L    #dWindProc,A1
        ; The template has these fields in the order of the stack. One long move pushes 2 arguments.
        MOVE.L    (A1)+,-(SP)                   ; procID and the visible flag
        TST.B     -dmNoColors(A6)
        BNE.S     GetNewDialog.restOfArgs       ; no colors
        MOVE.B    2(SP),-dmShowLater(A6)        ; the visible flag of the template
        CLR.W     2(SP)                         ; make it invisible until the colors are there
GetNewDialog.restOfArgs:
        MOVE.L    gndBehind(A6),-(SP)
        MOVE.W    (A1)+,-(SP)                   ; goAway
        MOVE.L    (A1)+,-(SP)                   ; refCon
        MOVE.W    (A1)+,D0                      ; dItems: the ID of the item list
        BSR.S     GetILCopy                     ; A0 = the copy
        ; Fault: if GetILCopy gives no list, the arguments stay on the stack. This occurs if the
        ; 'DITL' does not load, or if its copy gets no memory. DlgStdExit loads D3-D7 and A2-A4
        ; from them. Only SP and A6 come back correctly. The template stays locked.
        BEQ.S     GetNewDialog.exit             ; no list
        MOVE.L    A0,-(SP)
        ; Without a 'dctb', the code uses the usual trap. It then ignores the 'ictb', and no code
        ; releases the copy of the 'ictb'.
        TST.B     -dmNoColors(A6)
        BNE.S     GetNewDialog.noColors
        BSR.S     DlgOpenColor                  ; the result is on the stack, as from the trap
        BRA.S     GetNewDialog.opened
GetNewDialog.noColors:
        _NewDialog
GetNewDialog.opened:
        MOVEA.L   A2,A0
        _HUnlock
        MOVE.L    (SP)+,gndResult(A6)
GetNewDialog.exit:
        MOVEQ     #$A,D0                        ; size of the arguments
DlgExitHop1:
        ; DlgStdExit is too far for a short branch. No code uses the labels DlgExitHop1 to
        ; DlgExitHop10: each branch goes directly to DlgStdExit.
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; DlgOpenColor                                                                              $013AB4
;
; Makes a dialog window with a color port for Alert and GetNewDialog, sets its colors, and shows it.
; The caller asks for an invisible window. Thus the user does not see it in the wrong colors.
;
; Name:  ours, setUpCDialog in DialogMgr.a:791
; In:    (SP)  the return address, and above it the arguments of NewDialog
;        A6  the frame of the caller, with dmWinColors, dmItemColors and dmShowLater
; Out:   (SP).L  the dialog
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:791-817
;---------------------------------------------------------------------------------------------------
DlgOpenColor:
        MOVE.L    (SP)+,-dmReturn(A6)           ; the next routine must find the arguments at the top of the stack
        MOVE.L    A6,D1                         ; not 0: DlgNewCommon finds the color tables in this frame
        BSR.S     DlgNewCommon
        TST.B     -dmShowLater(A6)
        BEQ.S     DlgOpenColor.exit             ; the template has an invisible window
        MOVE.L    (SP),-(SP)                    ; one for the trap, one for the result
        ; The long at 8(A6) is gndBehind for GetNewDialog. For Alert it is the event filter, thus an
        ; alert usually gets ShowHide.
        MOVEQ     #-1,D0
        CMP.L     gndBehind(A6),D0
        BEQ.S     DlgOpenColor.front            ; the window is in front of all others
        ST        -(SP)                         ; TRUE = show it
        _ShowHide
        BRA.S     DlgOpenColor.exit
DlgOpenColor.front:
        _ShowWindow
DlgOpenColor.exit:
        MOVEA.L   -dmReturn(A6),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; NEWCDIALOG                                                                                $013ADA
;
; Makes a dialog window with a color port. The arguments are those of NewDialog. The program sets
; the colors itself.
;
; In:    as NewDialog
; Out:   as NewDialog
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:838-840
; Map:   NEWCDIALOG
;---------------------------------------------------------------------------------------------------
NEWCDIALOG:
        MOVEQ     #-1,D1                        ; a call from a program: there is no frame with color tables
        BRA.S     DlgNewCommon

;---------------------------------------------------------------------------------------------------
; NewDialog                                                                                 $013ADE
;
; Makes a dialog window with a black and white port. The code continues into DlgNewCommon.
;
; In:    4(SP).L  handle of the item list
;        8(SP).L  refCon
;        $C(SP).B  TRUE = the window has a close box
;        $E(SP).L  the window that will be in front of this one, or -1 for the front
;        $12(SP).W  the window definition ID (procID)
;        $14(SP).B  TRUE = visible
;        $16(SP).L  address of the title
;        $1A(SP).L  address of the rectangle, in global coordinates
;        $1E(SP).L  memory for the dialog record, or 0
; Out:   $22(SP).L  the dialog
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:841-842
; Map:   NEWDIALOG
;---------------------------------------------------------------------------------------------------
NewDialog:
        MOVEQ     #0,D1                         ; no color

;---------------------------------------------------------------------------------------------------
; DlgNewCommon                                                                              $013AE0
;
; Makes the window of a dialog, its TextEdit record and its items. NewDialog, NewCDialog and
; DlgOpenColor share it.
;
; Name:  ours, newDialogCommon in DialogMgr.a:843
; In:    the stack arguments of NewDialog
;        D1.L  0 = a black and white port, -1 = a color port for a program. For DlgOpenColor, the
;              frame of Alert or GetNewDialog
; Out:   $22(SP).L  the dialog
; Uses:  D0-D2, A0, A1, and what the window definition functions, ResErrProc and the grafProcs of
;        the port change, but not D3-D7 and A2-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:843-918
;---------------------------------------------------------------------------------------------------
DlgNewCommon:
        BSR.W     DlgStdEntry
        MOVE.L    D1,D5                         ; keep it. It also gives the condition codes below
        TST.L     nwdStorage(A6)
        BNE.S     DlgNewCommon.haveMemory       ; the caller gives the memory
        MOVE.L    #dWindLen,D0
        _NewPtr
        MOVE.L    A0,nwdStorage(A6)             ; as if the caller had given it
        ; NewWindow has the same arguments without the item list, thus one BlockMove copies them all
        ; to the stack.
DlgNewCommon.haveMemory:
        LEA       nwdRefCon(A6),A0              ; from refCon to wStorage
        MOVEQ     #$1E,D0                       ; the arguments without the item list, and the result space
        SUBA.L    D0,SP
        MOVEA.L   SP,A1
        _BlockMove
        TST.L     D5
        BEQ.S     DlgNewCommon.plainWindow      ; black and white
        ; Make a window with a color port. For Alert and GetNewDialog, give it the colors from the
        ; resources.
        _NewCWindow
        TST.L     D5
        BMI.S     DlgNewCommon.haveWindow       ; NewCDialog: the program sets the colors
        MOVE.L    A6,-(SP)                      ; keep the frame of this routine
        MOVEA.L   D5,A6                         ; the frame of Alert or GetNewDialog, with the 2 color tables
        MOVEA.L   4(SP),A0                      ; the window
        SUBQ.W    #6,SP                         ; for GetAuxWin: 2 bytes for the result, 4 for the handle
        MOVE.L    A0,-(SP)
        PEA       6(SP)                         ; the 4 bytes for the handle
        ; The arguments of GetAuxWin stay on the stack below those of SetWinColor. SetWinColor makes
        ; the AuxWinRec, thus it must be first.
        MOVE.L    A0,-(SP)
        MOVE.L    -dmWinColors(A6),-(SP)
        _SetWinColor
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the result
        MOVEA.L   (SP)+,A0                      ; the AuxWinRec of the window
        MOVEA.L   (A0),A0
        MOVE.L    -dmItemColors(A6),dialogCItem(A0) ; the Dialog Manager finds the item colors here
        MOVEA.L   (SP)+,A6                      ; the frame of this routine
        BRA.S     DlgNewCommon.haveWindow
DlgNewCommon.plainWindow:
        _NewWindow
DlgNewCommon.haveWindow:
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
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; ClaimEvent                                                                                $013B98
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
; IsDialogEvent                                                                             $013BB0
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
        ; $4080 there, and the result is 0. If a program puts a routine at $0002xxxx in the vector,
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
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; DialogSelect                                                                              $013BEC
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
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; ModalDialog                                                                               $013C2E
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
        MOVE.L    SP,-(SP)
        _GetPort
        SUBQ.W    #4,SP
        _FrontWindow
        MOVE.L    (SP),-(SP)
        _SetPort
        MOVEA.L   (SP)+,A0                      ; the dialog: the caller must have put it in front
        TST.W     editField(A0)
        BMI.S     ModalDialog.getEvent          ; no active editText item: no caret
        MOVE.W    editField(A0),D0
        BSR.W     DlgSetUpTE                    ; the font and the colors of this item from the 'ictb'
        MOVE.L    teHandle(A0),-(SP)
        _TEIdle                                 ; flash the caret
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
ModalDialog.getEvent:
        _SetPort
        ; Get an event. The code ignores the result: the filter also gets null events.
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
        BNE.W     ModalDialog.nextEvent         ; not a click: ignore it
        MOVEQ     #1,D0                         ; sound 1: one beep
        BSR.W     CallSound
        BRA.W     ModalDialog.nextEvent

;---------------------------------------------------------------------------------------------------
; DlgStdEntry                                                                               $013CC0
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
        LINK.W    A6,#-dmPortState              ; the size of the frame
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JMP       (A0)
DlgStdExit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address of the program
        ADDA.L    D0,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawDialog                                                                                $013CD8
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
        BSR.W     BeginInWind
        MOVE.L    A4,-(SP)
        _DrawControls                           ; the controls first: DlgScanItems does not draw them
        MOVEQ     #DrawSw,D4
        BSR.W     DlgScanItems
        BSR.W     DlgEndInWind
        BRA.S     DCExit                        ; its exit has the same argument size

;---------------------------------------------------------------------------------------------------
; UpdtDialog                                                                                $013CF2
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
; CloseDialog                                                                               $013D10
;
; Closes a dialog and releases its controls, the texts of its items, its color icons, its item color
; table and its TextEdit record. Black and white icons and pictures stay in memory. It does not
; release the item list and the dialog record. DisposDialog does.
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
        ; Release the table in dialogCItem: the copy of the 'ictb', or a table of the program.
        ; Fault: an 'ictb' resource of the program then has a free handle in the resource map.
        SUBQ.W    #6,SP                         ; 2 bytes for the result of GetAuxWin, 4 for the handle
        MOVE.L    A4,-(SP)
        PEA       6(SP)                         ; the 4 bytes for the handle
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the result
        MOVEA.L   (SP)+,A0                      ; the AuxWinRec, or the standard one if the window has no colors of its own
        MOVEA.L   (A0),A0
        MOVE.L    dialogCItem(A0),D0
        BEQ.S     CloseDialog.textEdit          ; none
        MOVEA.L   D0,A0
        _DisposHandle
CloseDialog.textEdit:
        MOVEA.L   teHandle(A4),A0
        _DisposHandle                           ; release the TextEdit record, not its text
        MOVE.L    A4,-(SP)
        _CloseWindow
DCExit:
        MOVEQ     #4,D0                         ; size of the argument
DlgExitHop6:
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; Begin2InWind                                                                              $013D50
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
; BeginInWind                                                                               $013D62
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
        ; D1 contains $1A when _NewDialog and _GetNewDialog return to the program. If there is a
        ; 'dctb', _GetNewDialog shows the window after this, and D1 can change. No code in this
        ; ROM uses it: only this module calls the Dialog Manager. Apple's source says that it repairs
        ; an error of MDS, the old development system, with GetNewDialog. All ROMs from the Plus to
        ; the Classic II have it. How MDS uses D1 is not known.
BeginInWind.exit:
        MOVEQ     #$1A,D1
        RTS

;---------------------------------------------------------------------------------------------------
; GetEditField                                                                              $013D7A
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
; DlgEndInWind                                                                              $013DA0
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
; DisposDialog                                                                              $013DAC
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
; GetLstD2                                                                                  $013DC4
;
; Reads the item list of a 'DLOG' template.
;
; Name:  Apple, DialogMgr.a:1502
; In:    A2  handle of the template
;        A6  the frame of DlgStdEntry
; Out:   A2  handle of the 'DITL', or 0
;        -dmItemColors(A6).L  handle of the copy of the 'ictb', or 0
; Uses:  D0-D2, A0-A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1502-1505
;---------------------------------------------------------------------------------------------------
GetLstD2:
        MOVEA.L   (A2),A0
        MOVE.W    dItems(A0),D0                 ; its ID
        BRA.S     GetLstCmn

;---------------------------------------------------------------------------------------------------
; GetLstA2                                                                                  $013DCC
;
; Reads the item list of an 'ALRT' template, and makes a copy of its 'ictb'.
;
; Name:  Apple, DialogMgr.a:1510
; In:    A2  handle of the template
;        A6  the frame of DlgStdEntry
; Out:   A2  handle of the 'DITL', or 0
;        D0.L  the same, with the condition codes
;        -dmItemColors(A6).L  handle of the copy of the 'ictb', or 0
; Uses:  D0-D2, A0-A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1510-1524
;---------------------------------------------------------------------------------------------------
GetLstA2:
        MOVEA.L   (A2),A0
        MOVE.W    aItems(A0),D0                 ; its ID
GetLstCmn:
        SUBQ.W    #4,SP
        MOVE.L    #'DITL',-(SP)
        MOVE.W    D0,-(SP)
        BSR.S     DlgGetIctb                    ; the 'ictb' with the same ID. It does not change the arguments on the stack
DlgGetRsrcA2:
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load
        _GetResource                            ; the arguments are on the stack
        MOVEA.L   (SP)+,A2
        MOVE.L    A2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DlgGetIctb                                                                                $013DEC
;
; Reads the item color table 'ictb' of a 'DITL' and makes a copy of it. DlgSetUpText changes the
; table, thus it cannot use the resource. Only Alert and GetNewDialog give the copy to a dialog.
; CouldAlert, CouldDialog, FreeAlert and FreeDialog also come here, and no code releases the copy
; after that.
;
; Name:  ours, getIctb in DialogMgr.a:1527
; In:    D0.W  ID of the 'DITL'
;        A6  the frame of DlgStdEntry
; Out:   -dmItemColors(A6).L  handle of the copy, or 0
;        A0  the same
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1527-1534
;---------------------------------------------------------------------------------------------------
DlgGetIctb:
        SUBQ.W    #4,SP
        MOVE.L    #'ictb',-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load
        _GetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   D0,A0                         ; MOVEA does not change the condition codes
        BEQ.S     DlgGetIctb.store              ; no 'ictb': A0 is 0
        _HandToHand                             ; there is no test for an error
DlgGetIctb.store:
        MOVE.L    A0,-dmItemColors(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; CouldDialog                                                                               $013E0C
;
; Reads into memory all the parts of a dialog, and prevents a purge of them. The program can then
; show the dialog when the disk is not in the drive. See CouldAlert for the code that they share.
;
; The routine does not read the procID of the template. It always uses 'WDEF' 0. This is not the
; same as in Inside Macintosh, which gives the window definition procedure of the dialog.
;
; In:    4(SP).W  ID of the 'DLOG'
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, CouldDialog
;---------------------------------------------------------------------------------------------------
CouldDialog:
        BSR.W     DlgStdEntry
        LEA       DlgGetDHndl(PC),A2            ; reads the template
        LEA       GetLstD2(PC),A4               ; finds its item list
        BRA.S     CouldCmn

;---------------------------------------------------------------------------------------------------
; CouldAlert                                                                                $013E1A
;
; Reads into memory all the parts of an alert, and prevents a purge of them. These are the template,
; the item list, the icons, pictures and controls of the items, and the window definition procedure
; 'WDEF' 0. A color icon does not stay in memory: DlgLoadCDEF has the reason. Each call also leaves
; copies of the 'actb' and of the 'ictb' in the heap (DlgGetColors, DlgGetIctb).
;
; In:    4(SP).W  ID of the 'ALRT'
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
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
        BEQ.W     DlgExitTwo                    ; no template, or an error of its load
        MOVEA.L   A2,A0
        _HUnlock
        _HNoPurge
        JSR       (A4)                          ; A2 = the item list
        BEQ.W     DlgExitTwo
        MOVEA.L   A2,A0
        _HNoPurge
        MOVEA.L   A2,A3
        MOVEQ     #LoadLockSw,D4
        BSR.W     DlgScanAndWDEF                ; each item, then A2 = the 'WDEF'
        MOVEA.L   A2,A0
        _HNoPurge
        BRA.W     DlgExitTwo

;---------------------------------------------------------------------------------------------------
; DlgGetColors                                                                              $013E50
;
; Reads the color table of an alert or a dialog, and takes it out of the resource map. The table
; then belongs to the dialog. CouldAlert, CouldDialog, FreeAlert and FreeDialog also come here. They
; do not use the table, and no code releases it after that. A second call reads a new table, because
; the first is not in the map.
; The dialog does not get a table with ctSize = -1, because SetGuts uses the default table. An
; alert without a box does not use its 'actb'. No code releases these tables.
;
; A fault: the block stays purgeable if the resource has the attribute resPurgeable. The Memory
; Manager can then remove the table, also while the dialog uses it, and no code can read it again.
; System 7 calls _HNoPurge here (DialogMgr.a:1579-1584).
;
; Name:  ours, doColorStuff in DialogMgr.a:1571
; In:    A0  'actb' or 'dctb'
;        D0.W  ID of the template
;        A6  the frame of DlgStdEntry
; Out:   -dmWinColors(A6).L  handle of the table, or 0
;        -dmNoColors(A6).B  $FF = there is no table, 0 = there is one
; Uses:  the high word of D0, A0, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1571-1589
;---------------------------------------------------------------------------------------------------
DlgGetColors:
        MOVE.W    D0,-(SP)                      ; keep the ID for the template
        SUBQ.W    #4,SP
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load
        _GetResource
        MOVE.L    (SP),-dmWinColors(A6)
        SEQ       -dmNoColors(A6)               ; the condition codes are still those of the handle
        BEQ.S     DlgGetColors.exit             ; no table
        MOVE.L    (SP),-(SP)
        _DetachResource
DlgGetColors.exit:
        ADDQ.W    #4,SP
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetAHndl                                                                                  $013E74
;
; Reads the template of an alert, and its color table.
;
; Name:  Apple, DialogMgr.a:1591
; In:    D0.W  ID of the 'ALRT'
;        A6  the frame of DlgStdEntry
; Out:   as DlgGetDHndl
; Uses:  D0, A0-A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1591-1595
;---------------------------------------------------------------------------------------------------
GetAHndl:
        MOVEA.L   #'actb',A0
        BSR.S     DlgGetColors
        MOVEA.L   #'ALRT',A0
        BRA.S     GetADHndl

;---------------------------------------------------------------------------------------------------
; DlgGetDHndl                                                                               $013E84
;
; Reads the template of a dialog, and its color table. GetAHndl uses the second part of it.
;
; Name:  ours, GetDHndl in DialogMgr.a:1597
; In:    D0.W  ID of the 'DLOG'
;        A6  the frame of DlgStdEntry
; Out:   A2  handle of the template, locked, or 0
;        A1  its address, if there is one
;        condition EQ  the template does not load
;        -dmWinColors(A6).L  handle of the color table, or 0
;        -dmNoColors(A6).B  $FF = there is no color table, 0 = there is one
; Uses:  D0, A0-A2, and what ResErrProc changes
; Apple: Toolbox/DialogMgr/DialogMgr.a:1597-1605, 1684-1692
;---------------------------------------------------------------------------------------------------
DlgGetDHndl:
        MOVEA.L   #'dctb',A0
        BSR.S     DlgGetColors
DlgGetDLOG:
        MOVEA.L   #'DLOG',A0
GetADHndl:
        SUBQ.W    #4,SP                         ; A0 = 'ALRT' or 'DLOG'
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    #-1,RomMapInsert              ; and TmpResLoad: look also in the ROM and load, for this call only
        _GetResource
        MOVE.L    (SP),D0                       ; one copy stays on the stack for the test at the end
        MOVEA.L   D0,A2
        BEQ.S     DlgGetDHndl.test              ; no template, or an error of its load
        MOVEA.L   D0,A0
        _HLock
        MOVEA.L   (A2),A1                       ; the address after the lock
DlgGetDHndl.test:
        TST.L     (SP)+                         ; EQ = no template
        RTS

;---------------------------------------------------------------------------------------------------
; FreeDialog                                                                                $013EB0
;
; Lets the Memory Manager purge the parts of a dialog again, after CouldDialog. See FreeAlert for
; the code that they share.
;
; In:    4(SP).W  ID of the 'DLOG'
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
; Doc:   Inside Macintosh I, The Dialog Manager, FreeDialog
;---------------------------------------------------------------------------------------------------
FreeDialog:
        BSR.W     DlgStdEntry
        LEA       DlgGetDHndl(PC),A2            ; reads the template
        LEA       GetLstD2(PC),A4               ; finds its item list
        BRA.S     FreeCmn

;---------------------------------------------------------------------------------------------------
; FreeAlert                                                                                 $013EBE
;
; Lets the Memory Manager purge the parts of an alert again, after CouldAlert.
;
; In:    4(SP).W  ID of the 'ALRT'
; Out:   none
; Uses:  D0-D2, A0, A1, and what ResErrProc changes, but not D3-D7 and A2-A4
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
        BEQ.S     DlgExitTwo
        BSR.W     DlgAllowPurge                 ; the item list
        MOVEA.L   A2,A3
        MOVEQ     #FreeSw,D4
        BSR.S     DlgScanAndWDEF                ; each item, then A2 = the 'WDEF'
        BSR.W     DlgAllowPurge
DlgExitTwo:
        MOVEQ     #2,D0                         ; size of the argument
DlgExitHop7:
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; DlgScanAndWDEF                                                                            $013EF2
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
        BRA.W     DlgGetRsrcA2                  ; GetResource, and the handle goes to A2

;---------------------------------------------------------------------------------------------------
; ParamText                                                                                 $013F12
;
; Sets the 4 texts that replace ^0, ^1, ^2 and ^3 when the Dialog Manager draws a statText item.
; If an
; address is 0, that text does not change.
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
        LEA       TEScrpLength,A1               ; DAStrings+16: after the last handle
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
; ErrorSound                                                                                $013F36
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
; GetDItem                                                                                  $013F3E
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
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; SetDItem                                                                                  $013F84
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
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; GetIText                                                                                  $013FBC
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
; SetIText                                                                                  $013FDC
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
        BSR.W     DlgSetUpText                  ; the font and the colors of this item from the 'ictb'
        MOVE.L    teHandle(A4),-(SP)
        _TECalText                              ; TextEdit must divide the new text into lines
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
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
        BRA.W     DlgStdExit                    ; to DlgStdExit

;---------------------------------------------------------------------------------------------------
; SelIText                                                                                  $014046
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
        BRA.W     DlgStdExit

;---------------------------------------------------------------------------------------------------
; GetRect                                                                                   $014070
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
; HideDItem                                                                                 $0140A2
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
        BRA.W     DlgStdExit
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
; ShowDItem                                                                                 $014100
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
; ShowHideCmn                                                                               $014154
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
; FindDItem                                                                                 $014174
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
; DlgScanItems                                                                              $0141A8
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
; GetHT                                                                                     $0141BA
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
        BEQ.W     DlgInitItem                   ; InitSw
        BGT.W     DlgDrawItem                   ; DrawSw
        ; The operation is LoadLockSw or FreeSw. Find the icon, the picture or the control
        ; procedure of the item.
        BTST      #bCtrlItem,D0
        BNE.S     GetHT.control
        ; One rotate tests 2 types: bit 5, iconItem, goes to the sign and bit 6, picItem, goes to
        ; the carry.
        ROXR.W    #7,D0
        BMI.S     DlgLoadIcon                   ; iconItem
        BCS.S     DlgLoadPict                   ; picItem
DlgLoadNone:
        RTS                                     ; no data to read for text and user items
GetHT.control:
        ANDI.W    #3,D0
        CMPI.W    #resCtrl,D0
        BNE.S     DlgLoadProc                   ; button, check box or radio button
        PEA       DlgLoadCDEF(PC)               ; after the template, continue at DlgLoadCDEF
        MOVE.L    #'CNTL',D1
        BRA.S     DlgLoadItemRes

;---------------------------------------------------------------------------------------------------
; DlgLoadCDEF                                                                               $014202
;
; Reads the resource of an item, and controls its purge. CouldDialog, CouldAlert, FreeDialog and
; FreeAlert use it. The
; entries are for a control definition, a black and white or color icon, a picture, and a control
; template.
; Fault: GetCIcon gives a new block each time, not the 'cicn' resource. Thus CouldDialog does not
;        keep a color icon in memory, and each call leaves a block in the heap.
;
; Name:  ours
; In:    A2  at DlgLoadCDEF, handle of the 'CNTL', or 0. At the entries for the icon, the picture
;            and the template, the item
;        D0.W  at DlgLoadProc and DlgLoadRes, the ID
;        D1.L  at DlgLoadItemRes and DlgLoadRes, the type of the resource
;        D4.W  LoadLockSw or FreeSw
; Out:   A2  the handle
; Uses:  D0-D2, A0-A2, and what ResErrProc changes
; Apple: not in Toolbox/DialogMgr/DialogMgr.a of 1994, where CouldDialog does nothing
;---------------------------------------------------------------------------------------------------
DlgLoadCDEF:
        MOVE.L    A2,D0
        BEQ.S     DlgLoadNone                   ; no 'CNTL', or an error of its load
        MOVEA.L   (A2),A1                       ; the 'CNTL'
        MOVE.W    citProcID(A1),D0
DlgLoadProc:
        ; Fault: the ID of a 'CDEF' is procID divided by 16, but the code uses procID. For a check
        ;        box it reads 'CDEF' 1, the scroll bar, and not 'CDEF' 0.
        MOVE.L    #'CDEF',D1
        BRA.S     DlgLoadRes
DlgLoadIcon:
        MOVEA.W   itmData+1(A2),A2              ; the ID of the icon
        SUBQ.W    #4,SP                         ; the place for the result of each of the 2 calls
        MOVE.W    A2,-(SP)
        _GetCIcon
        TST.L     (SP)
        BNE.S     DlgLoadCDEF.gotHandle         ; there is a 'cicn'
        MOVE.W    A2,-(SP)                      ; if not, use the 'ICON' with this ID
        _GetIcon
        BRA.S     DlgLoadCDEF.gotHandle
DlgLoadPict:
        SUBQ.W    #4,SP
        MOVE.W    itmData+1(A2),-(SP)
        _GetPicture
        BRA.S     DlgLoadCDEF.gotHandle
DlgLoadItemRes:
        MOVE.W    itmData+1(A2),D0
DlgLoadRes:
        SUBQ.W    #4,SP                         ; D0 = the ID
        MOVE.L    D1,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
DlgLoadCDEF.gotHandle:
        MOVEA.L   (SP)+,A2
        CMPI.W    #FreeSw,D4
        BEQ.S     DlgAllowPurge                 ; let the Memory Manager purge it
        MOVEA.L   A2,A0
        _HNoPurge
        RTS

;---------------------------------------------------------------------------------------------------
; DlgAllowPurge                                                                             $01424C
;
; Lets the Memory Manager purge a block again, if the block has the resPurgeable attribute in its
; file. For a handle that is not a resource, such as a color icon, _GetResAttrs does not
; write its result. The routine then tests a word that was on the stack before.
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
        BCS.S     DlgAllowPurge.getResource     ; picItem
        RTS                                     ; userItem: it has no data
DlgAllowPurge.text:
        LEA       itmData(A2),A0                ; a string in the item list
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                      ; its length
        _PtrToHand
        MOVE.L    A0,-(SP)
        BRA.W     DlgAllowPurge.store
DlgAllowPurge.icon:
        SUBQ.W    #4,SP
        MOVE.W    itmData+1(A2),-(SP)
        _GetCIcon
        TST.L     (SP)
        BNE.W     DlgAllowPurge.store           ; there is a 'cicn'
        MOVE.W    itmData+1(A2),-(SP)           ; if not, use the 'ICON' with this ID
        _GetIcon
        BRA.W     DlgAllowPurge.store
DlgAllowPurge.getResource:
        SUBQ.W    #4,SP
        MOVE.W    itmData+1(A2),-(SP)
        _GetPicture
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
        BRA.S     DlgAllowPurge.colors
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
        ; Give the control its colors. The 'ictb' starts with 4 bytes for each item. For a control,
        ; these are the length of its color table and the offset of this table in the 'ictb'.
DlgAllowPurge.colors:
        SUBQ.W    #6,SP                         ; for GetAuxWin: 2 bytes for the result, 4 for the handle
        MOVE.L    A4,-(SP)
        PEA       6(SP)                         ; the 4 bytes for the handle
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the result
        MOVE.L    (SP)+,D0
        BEQ.S     DlgAllowPurge.valid
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.L    dialogCItem(A0),D1
        BEQ.S     DlgAllowPurge.valid           ; the dialog has no 'ictb'
        MOVEA.L   D1,A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D0
        LEA       0(A0,D3.W*4),A1               ; the entry of this item
        MOVE.W    (A1)+,D0
        BLE.S     DlgAllowPurge.valid           ; no colors for this item
        ADDA.W    (A1),A0                       ; the color table
        _PtrToHand                              ; the control gets a copy
        TST.W     D0
        BNE.S     DlgAllowPurge.valid           ; no memory: use the standard colors
        MOVE.L    (SP),-(SP)                    ; the control
        MOVE.L    A0,-(SP)                      ; its color table
        _SetCtlColor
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
; DlgDrawItem                                                                               $01434A
;
; Draws one item of a dialog if it is in view. For a userItem, it calls the draw procedure also when
; the item is out of view. Controls are an exception: DrawControls or UpdtControls has drawn
; them before. It is also the operation DrawSw.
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
        BEQ.S     DlgDrawItem.userItem          ; userItem: call it also when it is out of view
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
        ; Call the draw procedure of the program. The code after it gives the port the font and the
        ; colors of before. Thus a change that this procedure makes to them does not stay.
        ; The 1994 source gives them back only if the dialog has an 'ictb' (DialogMgr.a:2390-2407).
DlgDrawItem.userItem:
        MOVE.L    A4,-(SP)
        _SetPort
        BSR.W     DlgSavePort                   ; keep the font and the colors
        MOVE.L    (A2),D0                       ; the draw procedure from SetDItem
        BEQ.S     DlgDrawItem.none              ; none
        MOVE.L    A4,-(SP)                      ; the dialog
        MOVE.W    D3,-(SP)
        ADDQ.W    #1,(SP)                       ; the item number, from 1
        MOVEA.L   D0,A0
        JSR       (A0)
        MOVE.L    A4,-(SP)                      ; the procedure can change the port
        _SetPort
        BSR.W     DlgRestorePort                ; the font and the colors of before
DlgDrawItem.none:
        RTS
DlgDrawItem.icon:
        PEA       -dmCurRect(A6)
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)                    ; one for LoadResource, one for PlotIcon
        _LoadResource                           ; the Memory Manager can have purged it
        ; An 'ICON' has 128 bytes. A color icon from GetCIcon has $52 bytes, the mask and the black
        ; and white icon.
        MOVEA.L   (SP),A0
        _GetHandleSize
        TST.L     D0                            ; no data, or an error
        BLE.S     DlgDrawItem.nothing
        ; Fault: the test looks at the low word only, thus all sizes from 128 to 255 are an 'ICON'
        ;        for it. A color icon of 16 by 16 pixels has 146 bytes, and PlotIcon then draws a
        ;        bad image.
        ROR.L     #7,D0                         ; 128 becomes 1
        SUBQ.W    #1,D0
        BEQ.S     DlgDrawItem.plainIcon         ; black and white
        _PlotCIcon                              ; it removes the handle and the rectangle
        RTS
DlgDrawItem.nothing:
        ADDQ.W    #8,SP                         ; the handle and the rectangle
        RTS
DlgDrawItem.plainIcon:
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
DlgDrawItem.text:
        SMI       D6                            ; $FF for statText, 0 for editText
        CMP.W     editField(A4),D3
        BNE.S     DlgDrawItem.drawCopy          ; not the active item
        ; This is the active editText item: TextEdit draws it.
        BSR.W     DlgSetUpText                  ; the font and the colors of this item from the 'ictb'
        PEA       -dmCurRect(A6)
        MOVE.L    (SP),-(SP)                    ; one for EraseRect, one for TEUpdate
        _EraseRect
        MOVE.L    teHandle(A4),-(SP)
        _TEUpdate
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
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
        ; Text that is not active: draw a copy of it. In statText, replace ^0 to ^3 in the copy. The
        ; code also uses a ^ that is byte 2 of a character with 2 bytes
        ; (DialogMgrPatches.a:701-728).
        ; Fault: the call of TextBox always has left alignment. If TESysJust is negative, the text
        ;        goes from right to left. The active editText is then at the right side, but other
        ;        text of only one line is at the left side. The 1994 source gives TextBox the
        ;        teJust of the dialog (DialogMgr.a:2512-2518).
DlgDrawItem.drawCopy:
        BSR.W     DlgSetUpStat                  ; the font and the colors of this item, only in the port
        MOVEM.L   D2-D6/A2-A4,-(SP)
        MOVEA.L   (A2),A0
        _HandToHand                             ; a copy: the text of the item must not change
        MOVEA.L   A0,A2                         ; A2 = the copy
        TST.B     D6
        BEQ.S     DlgDrawItem.drawIt            ; editText: do not replace the ^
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
DlgDrawItem.drawIt:
        MOVEA.L   A2,A0
        _HLock                                  ; TextBox can move the memory
        MOVE.L    (A2),-(SP)                    ; the text
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,-(SP)                      ; its length
        PEA       -dmCurRect(A6)
        CLR.W     -(SP)                         ; left alignment
        _TextBox
        BSR.W     DlgRestorePort                ; back to the font and the colors of before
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
        ; Operation DispSw: release the text handle or the color icon of an item. Pictures and black
        ; and white icons stay for the Resource Manager. The handle becomes 0, if it is no control.
        ROR.W     #3,D0                         ; bit 2, ctrlItem, goes to the carry
        BCS.W     DlgDrawItem.control           ; a control: CloseWindow releases it
        ROXR.W    #2,D0
        BCS.S     DlgDrawItem.disposeText       ; editText
        BMI.S     DlgDrawItem.disposeText       ; statText
        ROXR.W    #2,D0
        BPL.S     DlgDrawItem.clear             ; a picture or a userItem
        ; The test of the size is that of DlgDrawItem, with the same fault: a color icon with less
        ; than 256 bytes stays in the heap.
        _GetHandleSize
        TST.L     D0
        BLE.S     DlgDrawItem.clear             ; no data, or an error
        ROR.L     #7,D0
        SUBQ.W    #1,D0
        BEQ.S     DlgDrawItem.clear             ; an 'ICON': it is a resource
        MOVE.L    A0,-(SP)                      ; a color icon
        _DisposCIcon
DlgDrawItem.clear:
        CLR.L     (A2)                          ; itmHndl
        RTS
DlgDrawItem.disposeText:
        _DisposHandle
        BRA.S     DlgDrawItem.clear
        ; No code comes here. These instructions release a control, but the branch at $01448A goes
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
        MOVE.W    editField(A0),-(SP)
        MOVE.L    A0,-(SP)
        _SetPort
        MOVE.W    (SP)+,D0
        BSR.W     DlgSetUpTE                    ; the font and the colors of this item
        BTST      #activeFlag,-dmEvtMods+1(A6)
        BEQ.S     DlgDrawItem.deactivate
        _TEActivate                             ; show the selection or the caret
        BRA.S     DlgDrawItem.activated
DlgDrawItem.deactivate:
        _TEDeactivate
DlgDrawItem.activated:
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
        MOVE.L    A4,-(SP)                      ; the same window as before
        _SetPort
        BRA.S     DlgNoItemHit                  ; the result: no item

;---------------------------------------------------------------------------------------------------
; DlgHandleEvent                                                                            $0144EA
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
        MOVE.W    editField(A4),D0
        BSR.W     DlgSetUpTE                    ; the font and the colors of this item from the 'ictb'
        MOVE.L    teHandle(A4),-(SP)
        _TEIdle                                 ; a different event: flash the caret
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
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
        BSR.W     DlgSetUpText                  ; the font and the colors of this item
        MOVE.W    D1,-(SP)
        MOVE.L    teHandle(A4),-(SP)
        _TEKey
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
        BRA.W     DlgHandleEvent.hit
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
        BRA.W     DlgHandleEvent.hit
DlgHandleEvent.endOfList:
        TST.W     D5
        BMI.S     DlgNoItemHit                  ; the end of cycle 2
        MOVEQ     #-1,D5                        ; cycle 2: start again at item 0
        MOVEQ     #-1,D3
        TST.W     editField(A4)                 ; without an active item, cycle 1 examined the full list
        BPL.S     DlgHandleEvent.nextField
        BRA.S     DlgNoItemHit
        ; Click: find the item at this point.
DlgHandleEvent.mouse:
        MOVE.L    -dmEvtMouse(A6),-dmLocalPoint(A6)
        PEA       -dmLocalPoint(A6)
        _GlobalToLocal
        MOVEQ     #-1,D3                        ; start before item 0
DlgHandleEvent.nextItem:
        BSR.W     NxtItem                       ; A2 = the item, dmCurRect = its rectangle
        BEQ.W     DlgNoItemHit                  ; the point is not in an item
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
        BEQ.W     DlgNoItemHit                  ; in the rectangle, but not in an active control
        SUBQ.W    #2,SP
        MOVE.L    -dmWhichCtrl(A6),-(SP)
        MOVE.L    -dmLocalPoint(A6),-(SP)
        MOVE.L    MinusOne,-(SP)                ; -1: use the action procedure of the control
        _TrackControl
        TST.W     (SP)+
        BEQ.W     DlgNoItemHit                  ; the user released the button out of the part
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
        MOVE.W    editField(A4),D0
        BSR.W     DlgSetUpTE                    ; the font and the colors of this item
        MOVE.L    -dmLocalPoint(A6),-(SP)
        BTST      #1,-dmEvtMods(A6)             ; the high byte: the Shift key
        SNE       -(SP)                         ; with Shift, the click extends the selection
        MOVE.L    teHandle(A4),-(SP)
        _TEClick
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
        ; The item did its work. Its number goes to the program if itemDisable is clear.
DlgHandleEvent.hit:
        BTST      #bItemDisable,itmType(A2)
        BNE.W     DlgNoItemHit                  ; itemDisable: do not tell the program
        ADDQ.W    #1,D3                         ; the program counts from 1
        RTS

;---------------------------------------------------------------------------------------------------
; DlgChangeField                                                                            $014632
;
; Makes a different editText item the active one. All editText items of a dialog use one TextEdit
; record. Thus the routine first puts the record back to its initial state.
;
; Name:  ours, ChangeField in DialogMgr.a:2818
; In:    A2  the new item, or the item that was active if D3 is -1. Its handle must not be 0
;        D3.W  its number, from 0, or -1 for no active item
;        D2.L  the selection: start in the high word, end in the low word
;        A4  the dialog, which is thePort
;        -dmCurRect(A6)  the rectangle of the new item
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:2818-2849
;---------------------------------------------------------------------------------------------------
DlgChangeField:
        TST.W     editField(A4)
        BMI.S     DlgChangeField.setNew         ; no active item
        MOVE.W    editField(A4),D0
        BSR.W     DlgSetUpTE                    ; the font and the colors of the item from the 'ictb'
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
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
DlgChangeField.setNew:
        BSR.S     DlgSetItNew
        TST.W     editField(A4)
        BMI.S     DlgFieldDone                  ; no new item
        MOVE.W    editField(A4),D0
        BSR.S     DlgSetUpTE                    ; the font and the colors of the new item
        MOVE.L    teHandle(A4),-(SP)
        _TEActivate                             ; show the caret or the highlight
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
DlgFieldDone:
        RTS

;---------------------------------------------------------------------------------------------------
; DlgSetNewEdit                                                                             $01467C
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
        BEQ.S     DlgFieldDone                  ; it is active

;---------------------------------------------------------------------------------------------------
; DlgSetItNew                                                                               $014682
;
; Puts the text, the rectangle and the selection of an editText item in the TextEdit record of the
; dialog.
;
; Name:  ours, SetItNew in DialogMgr.a:2866
; In:    A2  the item
;        D3.W  its number, from 0, or -1 for no active item
;        D2.L  the selection: start in the high word, end in the low word, or -2 to keep the
;              selection
;        A4  the dialog, which is thePort
;        -dmCurRect(A6)  the rectangle of the item
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:2866-2912
;---------------------------------------------------------------------------------------------------
DlgSetItNew:
        MOVE.L    (A2),D0                       ; itmHndl: the text
        BLE.S     DlgFieldDone                  ; there is no text
        MOVE.W    D3,editField(A4)
        BMI.S     DlgFieldDone                  ; -1: no item is active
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
        ; see. If TESysJust is negative, the width stays. The text is then at the right side of the
        ; destRect. In a wide destRect, a text that is not wider than the item is out of the
        ; viewRect.
        LEA       (A1),A0                       ; teDestRect
        MOVEQ     #2,D0                         ; a margin of 2 pixels
        ADD.W     (A0)+,D0                      ; top
        ADD.W     teLineHite(A1),D0             ; the bottom of the first text row
        MOVE.W    (A0)+,D1                      ; left
        CMP.W     (A0)+,D0                      ; bottom
        BLT.S     DlgSetItNew.wrap              ; the item is higher: keep the width
        TST.W     TESysJust
        BMI.S     DlgSetItNew.wrap              ; text from right to left
        SUB.W     (A0),D1                       ; left - right, which is minus the width
        SUB.W     D1,(A0)                       ; right side + width
DlgSetItNew.wrap:
        BSR.S     DlgSetUpText                  ; the font and the colors of this item from the 'ictb'
        ST        -(SP)                         ; on
        MOVE.L    teHandle(A4),-(SP)
        _TEAutoView
        MOVE.L    teHandle(A4),-(SP)
        _TECalText                              ; divide the text into lines
        BSR.W     DlgRestoreTE                  ; back to the font and the colors of before
        RTS

;---------------------------------------------------------------------------------------------------
; DlgSetUpTE                                                                                $0146E6
;
; Gives the port and the TextEdit record the font and the colors of an item. It is DlgSetUpText for
; a caller that has the item number in D0.
;
; Name:  ours, SetUpTE in DialogMgr.a:2930
; In:    D0.W  the item, from 0
;        A6  the frame of DlgStdEntry
; Out:   as DlgSetUpText
; Uses:  none, and what ResErrProc changes, but not D0-D5, A0-A2 and A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:2930-2935
;---------------------------------------------------------------------------------------------------
DlgSetUpTE:
        MOVE.L    D3,-(SP)
        MOVE.W    D0,D3                         ; the item for DlgSetUpText
        BSR.S     DlgSetUpText
        MOVE.L    (SP)+,D3
        RTS

;---------------------------------------------------------------------------------------------------
; DlgSetUpStat                                                                              $0146F0
;
; Gives the port the font and the colors of an item, for text that TextEdit does not have. It is
; DlgSetUpText without the change of the TextEdit record.
;
; Name:  ours, SetUpStatText in DialogMgr.a:2937
; In:    D3.W  the item, from 0
;        A6  the frame of DlgStdEntry
;        thePort  the dialog
; Out:   as DlgSetUpText, but the TextEdit record does not change
; Uses:  none, and what ResErrProc changes, but not D0-D5, A0-A2 and A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:2937-2940
;---------------------------------------------------------------------------------------------------
DlgSetUpStat:
        MOVEM.L   D0-D5/A0-A2/A4,-(SP)
        SF        D5                            ; do not change the TextEdit record
        BRA.S     DlgSetUpCmn

;---------------------------------------------------------------------------------------------------
; DlgSetUpText                                                                              $0146F8
;
; Gives the port and the TextEdit record the font, the size, the style and the colors that the
; 'ictb' has for an item. Each TextEdit operation after _TENew has this call before it, and
; DlgRestoreTE after it. The 'ictb' starts with 4 bytes for each item. For text these are flags and
; the offset of a text style in the 'ictb'. Only the fields with a flag change, and a txSize of 0:
;
;        bit 0  the font        bit 4   add the size to that of the port
;        bit 1  the face        bit 13  the background color
;        bit 2  the size        bit 14  the transfer mode
;        bit 3  the text color  bit 15  the font number is the offset of a name
;
; Name:  ours, SetUpText in DialogMgr.a:2942
; In:    D3.W  the item, from 0
;        A6  the frame of DlgStdEntry
;        (A5).L  address of the QuickDraw globals
;        thePort  the dialog
; Out:   -dmForeRGB(A6), -dmBackRGB(A6), -dmPortState(A6), -dmTEState(A6)  the initial state, also
;                                                                          if there is no 'ictb'
; Uses:  none, and what ResErrProc changes, but not D0-D5, A0-A2 and A4
; Apple: Toolbox/DialogMgr/DialogMgr.a:2942-3042
;---------------------------------------------------------------------------------------------------
DlgSetUpText:
        MOVEM.L   D0-D5/A0-A2/A4,-(SP)
        ST        D5                            ; change the TextEdit record too
DlgSetUpCmn:
        ; In Apple's source this is setupcommon (DialogMgr.a:2945).
        BSR.W     DlgSavePort
        MOVEA.L   (A5),A0                       ; the globals of QuickDraw
        MOVEA.L   (A0),A4                       ; thePort: the dialog
        ; Find the style of the item in the 'ictb'.
        SUBQ.W    #6,SP                         ; for GetAuxWin: 2 bytes for the result, 4 for the handle
        MOVE.L    A4,-(SP)
        PEA       6(SP)                         ; the 4 bytes for the handle
        _GetAuxWin
        ADDQ.W    #2,SP                         ; ignore the result
        MOVE.L    (SP)+,D0
        BEQ.W     DlgSetUpText.exit
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.L    dialogCItem(A0),D0
        BEQ.W     DlgSetUpText.exit             ; the dialog has no 'ictb'
        MOVEA.L   D0,A2
        MOVEA.L   (A2),A0
        MOVEQ     #0,D0
        LEA       0(A0,D3.W*4),A1               ; the entry of the item
        MOVE.W    (A1),D4                       ; its flags
        ADDA.W    2(A1),A0                      ; the text style
        MOVE.L    A0,-(SP)                      ; stays on the stack until the end
        ; Replace the offset of a font name by the number of the font. This occurs only one time:
        ; the flag is then clear in the 'ictb'. This is the reason that the dialog has a copy of the
        ; resource.
        BCLR      #ictNameBit,(A1)
        BEQ.S     DlgSetUpText.fontNumber       ; it is a number
        MOVEA.W   (A0),A1
        ADDA.L    (A2),A1                       ; the font name
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)                      ; GetFNum writes the number in the text style
        MOVEA.L   A2,A0
        _HLock                                  ; the name and the style must not move
        _GetFNum
        MOVEA.L   A2,A0
        _HUnlock
        MOVEA.L   (SP),A0                       ; the text style
DlgSetUpText.fontNumber:
        MOVEA.L   teHandle(A4),A2
        MOVEA.L   (A2),A2
        MOVE.W    D4,D3                         ; the shifts read flags 0, 1, 2 and 3 from D3
        ASR.W     #1,D3
        BCC.S     DlgSetUpText.face
        MOVE.W    (A0),txFont(A4)
        TST.B     D5
        BEQ.S     DlgSetUpText.face
        MOVE.W    (A0),teFont(A2)
DlgSetUpText.face:
        ASR.W     #1,D3
        BCC.S     DlgSetUpText.size
        MOVE.W    ictFace(A0),txFace(A4)
        TST.B     D5
        BEQ.S     DlgSetUpText.size
        MOVE.W    ictFace(A0),teFace(A2)
DlgSetUpText.size:
        TST.W     txSize(A4)
        BNE.S     DlgSetUpText.haveSize
        MOVE.B    FMDefaultSize,txSize+1(A4)    ; size 0 is the default size of the font
        ; Fault: with flag 4, the code does not do the shift for flag 2. The shift at $0147BE then
        ;        gives flag 2, not flag 3. Thus the item gets its text color only if flag 2 is also
        ;        set.
DlgSetUpText.haveSize:
        BTST      #addSizeBit,D4
        BNE.S     DlgSetUpText.addSize
        ASR.W     #1,D3
        BCC.S     DlgSetUpText.mode
        CLR.W     txSize(A4)                    ; the size replaces that of the port: add it to 0
DlgSetUpText.addSize:
        MOVE.W    ictSize(A0),D0
        ADD.W     D0,txSize(A4)
        TST.B     D5
        BEQ.S     DlgSetUpText.mode
        MOVE.W    txSize(A4),teSize(A2)
DlgSetUpText.mode:
        BTST      #ictModeBit,D4
        BEQ.S     DlgSetUpText.textColor
        MOVE.W    ictMode(A0),txMode(A4)
        TST.B     D5
        BEQ.S     DlgSetUpText.textColor
        MOVE.W    ictMode(A0),teMode(A2)
DlgSetUpText.textColor:
        ASR.W     #1,D3                         ; flag 3, but see the fault above
        BCC.S     DlgSetUpText.background
        PEA       ictForeRGB(A0)
        _RGBForeColor
DlgSetUpText.background:
        BTST      #ictBackBit,D4
        BEQ.S     DlgSetUpText.done
        MOVEA.L   (SP),A0                       ; the text style: RGBForeColor changed A0
        PEA       ictBackRGB(A0)
        _RGBBackColor
DlgSetUpText.done:
        ADDQ.W    #4,SP                         ; the address of the text style
DlgSetUpText.exit:
        MOVEM.L   (SP)+,D0-D5/A0-A2/A4
        RTS

;---------------------------------------------------------------------------------------------------
; DlgSavePort                                                                               $0147DE
;
; Keeps the colors and the text fields of the dialog port, and the text fields of its TextEdit
; record.
;
; Name:  ours, SavePort in DialogMgr.a:3044
; In:    thePort  the dialog
;        A6  the frame of DlgStdEntry
;        (A5).L  address of the QuickDraw globals
; Out:   -dmForeRGB(A6), -dmBackRGB(A6), -dmPortState(A6), -dmTEState(A6)  the state
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a:3044-3062
;---------------------------------------------------------------------------------------------------
DlgSavePort:
        PEA       -dmForeRGB(A6)
        _GetForeColor
        PEA       -dmBackRGB(A6)
        _GetBackColor
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    teHandle(A0),D1
        LEA       txFont(A0),A0
        LEA       -dmPortState(A6),A1
        MOVE.L    (A0)+,(A1)+                   ; txFont and txFace
        MOVE.L    (A0)+,(A1)+                   ; txMode and txSize
        MOVEA.L   D1,A0
        MOVEA.L   (A0),A0
        LEA       teFont(A0),A0
        LEA       -dmTEState(A6),A1
        MOVE.L    (A0)+,(A1)+                   ; teFont and teFace
        MOVE.L    (A0)+,(A1)+                   ; teMode and teSize
        RTS

;---------------------------------------------------------------------------------------------------
; DlgRestoreTE                                                                              $014810
;
; Gives the TextEdit record and the port the state from before DlgSetUpText. The code continues in
; DlgRestorePort.
; Fault: the port gets the text fields of the TextEdit record, not its initial ones. A1 must go back
;        16 bytes to dmPortState, but it goes back 8 bytes to dmTEState. The source of 1994 has 16
;        (DialogMgr.a:3074). Thus a font, size, style or mode that the program sets in the port does
;        not stay after the next event. This occurs if an editText item is active.
;
; Name:  ours, RestoreTE in DialogMgr.a:3064
; In:    thePort  the dialog
;        A6  the frame of DlgStdEntry, with the state from DlgSavePort
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  none
; Apple: Toolbox/DialogMgr/DialogMgr.a:3064-3075
;---------------------------------------------------------------------------------------------------
DlgRestoreTE:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVEA.L   teHandle(A0),A0
        MOVEA.L   (A0),A0
        LEA       teFont(A0),A0
        LEA       -dmTEState(A6),A1
        MOVE.L    (A1)+,(A0)+                   ; teFont and teFace
        MOVE.L    (A1)+,(A0)+                   ; teMode and teSize
        SUBQ.W    #8,A1                         ; the fault: at dmTEState again
        BRA.S     DlgRestoreCmn

;---------------------------------------------------------------------------------------------------
; DlgRestorePort                                                                            $01482E
;
; Gives the port of the dialog the colors and the text fields that DlgSavePort kept.
;
; Name:  ours, RestorePort in DialogMgr.a:3077
; In:    thePort  the dialog
;        A6  the frame of DlgStdEntry, with the state from DlgSavePort
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  none
; Apple: Toolbox/DialogMgr/DialogMgr.a:3077-3091
;---------------------------------------------------------------------------------------------------
DlgRestorePort:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        LEA       -dmPortState(A6),A1
DlgRestoreCmn:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       txFont(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; txFont and txFace
        MOVE.L    (A1)+,(A0)+                   ; txMode and txSize
        PEA       -dmBackRGB(A6)
        _RGBBackColor
        PEA       -dmForeRGB(A6)
        _RGBForeColor
        MOVEM.L   (SP)+,D0-D2/A0-A1
DlgEditDone:
        RTS

;---------------------------------------------------------------------------------------------------
; IsVisItem                                                                                 $014854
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
; IsVisThing                                                                                $014858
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
; FrameOut                                                                                  $014882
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
; StrToHandle                                                                               $0148A4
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
; NxtItem                                                                                   $0148B4
;
; Finds the next item in an item list. Each item has a different length, thus the routine starts
; from the position of the last item, in D7.
;
; Name:  Apple, DialogMgr.a:3201
; In:    D3.W  the last item, from 0, or -1 to start
;        D7.W  its offset in the list. If D3 is -1, the routine sets D7
;        A3  the item list, locked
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
; GetDLItem                                                                                 $0148BE
;
; Finds an item in an item list by its number, and copies its rectangle to dmCurRect. An item has a
; handle, a rectangle, a type byte, and data with a length byte. The length of all this is always
; even.
;
; In:    D3.W  the item, from 0
;        A3  the item list, locked
;        A6  the frame of DlgStdEntry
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
; GetCurRect                                                                                $0148F4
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
