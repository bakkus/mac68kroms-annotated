; DMGR.s
; Dialog Manager
; $00E436-$00EE32
;
; The traps that build a dialog, draw its items, and run a modal
; loop. A dialog is a window. The Window Manager, the Control
; Manager and TextEdit do the drawing and the tracking.
;
; THE RECORD. It begins with a window record. Four fields follow:
;
;     items      $9C  the item list
;     teHandle   $A0  one TextEdit record for every editText item
;     editField  $A4  the active editText item, from 0, or -1
;     aDefItem   $A8  the default button, from 1
;
; windowKind is 2. txFont of the port is copied from DlgFont.
;
; THE ITEM LIST. A 'DITL', or a copy of one. The first word is the
; number of items minus 1. An item starts on a word:
;
;     0    the handle. It is 0 in the resource
;     4    itmRect
;     12   itmType. Bit 7 is itemDisable
;     13   itmData, the length byte, and then the bytes
;
; The low seven bits of the type choose the object. Bit 2 is a
; control, and its low two bits are the variation: 3 means a
; 'CNTL' resource, and the others are a button, a check box and
; a radio button. Bit 3 is statText. Bit 4 is editText. Bit 5 is
; an icon. Bit 6 is a picture. None of those bits is a userItem,
; and its handle is the draw procedure. The traps number items
; from 1. The scan numbers them from 0.
;
; ONE TEXTEDIT RECORD serves every editText item. The active item
; stores its text handle and its rectangle there. statText, and an
; editText item that is not active, is drawn with TextBox. The
; tokens ^0 ^1 ^2 ^3 are replaced from the four handles ParamText
; keeps at $AA0.
;
; A CALL. MODALDIALOG_CONT_3 makes one frame, and 8(A6) is the last
; argument. MODALDIALOG_CONT_4 drops the frame and D0 bytes of
; arguments. DRAWDIALOG_CONT_2 saves the port, sets the dialog's
; port and locks the list. CLOSEDIALOG_NO_2_CONT_2 unlocks the
; list and puts the old port back.
;
; THE SCAN. FINDDITEM_CONT walks the list. D4 selects the work:
; 0 builds the objects, 1 draws them, 2 releases text handles,
; -1 allows a purge and -2 reads the resources and keeps them.
;
; EVENTS. ModalDialog takes an event and calls the filter. The
; filter receives the front window, the event and the item word.
; Its boolean is the word underneath. The standard filter treats
; Return and Enter as a click on the default button. IsDialogEvent
; and DialogSelect then see an event the filter did not take. A
; click outside the dialog beeps once.
;
; ALERTS. StopAlert, NoteAlert, CautionAlert and Alert share one
; body. ACount is the stage of the next alert with the ID in
; ANumber. The same ID advances the stage, up to the fourth. A
; new ID starts over. Each stage is a nibble of aStages, and the
; first stage is the low nibble: bits 0 and 1 are the sound, bit 2
; shows the box, and bit 3 chooses item 2 as the default button.
;
; Doc:   Inside Macintosh Vol I, The Dialog Manager
; Apple: Toolbox/DialogMgr/DialogMgr.a

ALERT_ICON_RECT:                            ; 32 by 32 icon, at (20, 10)
        DC.W      $000A,$0014,$002A,$0034
ALERT_EMPTY_TITLE:                          ; an empty Pascal title
        DC.W      $0000
;---------------------------------------------------------------------------------------------------
; InitDialogs                                                                               $00E440
;
; Stores the procedure that Resume uses, and clears the alert
; stage. The sound procedure is the one below. The four ParamText
; handles, which follow DABeeper, are cleared. DlgFont is the
; system font.
;
; In:    8(A6).L  the resume procedure, or 0
; Out:   RestProc, ACount, ANumber, DABeeper, the four handles, DlgFont
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, The Dialog Manager, InitDialogs
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
InitDialogs:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.L    indResume(A6),RestProc    ; Resume in the system error box jumps here
        CLR.W     ACount                    ; the next alert with this ID starts at this stage
        ST.B      ANumber                   ; the high byte is $FF: no alert ID is current
        LEA       DABeeper,A0
        LEA       RMVERESOURCE_CONT_4_CONT_5(PC),A1  ; DABeeper, then the four ParamText handles
        MOVE.L    A1,(A0)+                  ; the standard sound procedure
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.W     DlgFont                   ; system font
        MOVEQ     #4,D0                     ; the resume procedure
        BRA.W     MODALDIALOG_CONT_4
;---------------------------------------------------------------------------------------------------
; RMVERESOURCE_CONT_4_CONT_5                                                                $00E46E
;
; The sound procedure InitDialogs installs. The sound number is
; the number of beeps. The return address stays in A1, and the
; count stays in D2: this ROM's SysBeep and Delay preserve both.
; A count of 0 returns at once. The same JMP (A1) returns from
; the standard filter.
;
; In:    4(SP).W  the sound number
; Out:   none
; Uses:  D2, A0, A1
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
RMVERESOURCE_CONT_4_CONT_5:
        MOVEA.L   (SP)+,A1                  ; return address
        MOVE.W    (SP)+,D2                  ; the sound number. 0 falls through to the return
INITDIALOGS_LOOP:
        BEQ.S     INITDIALOGS_DONE
        MOVE.W    #3,-(SP)                  ; duration
        _SysBeep
        MOVEA.W   #6,A0                     ; six ticks between beeps
        _Delay
        SUBQ.W    #1,D2
        BRA.S     INITDIALOGS_LOOP
;---------------------------------------------------------------------------------------------------
; INITDIALOGS_LOOP_EXIT                                                                     $00E484
;
; The filter ModalDialog uses when the caller passes none. Return
; and Enter report aDefItem and stop the loop. The button is not
; flashed, and the item is not checked. ModalDialog has already
; pushed the dialog, the event and the item address, and it left
; a word under them for this boolean.
;
; In:    the stack holds the return, the item address, the event and the dialog
; Out:   the item word, when the key matches. The boolean at (SP) on return
; Uses:  D1, D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Dialog Manager, ModalDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
INITDIALOGS_LOOP_EXIT:
        MOVEM.L   (SP)+,D1-D2/A0-A1         ; return, item address, event, dialog
        CLR.W     (SP)                      ; the boolean is the word under those four longs
        CMPI.W    #3,(A0)                   ; keyDwnEvt
        BNE.S     INITDIALOGS_LOOP_CONT_2   ; not a key: the boolean stays clear
        CMPI.B    #3,5(A0)                  ; Enter, the low byte of the message
        BEQ.S     INITDIALOGS_LOOP_CONT
        CMPI.B    #$0D,5(A0)                ; Return
        BNE.S     INITDIALOGS_LOOP_CONT_2
INITDIALOGS_LOOP_CONT:
        MOVEA.L   D2,A0                     ; the item word
        MOVE.W    aDefItem(A1),(A0)         ; aDefItem of the front dialog
        ADDQ.B    #1,(SP)                   ; the boolean lives in the high byte
INITDIALOGS_LOOP_CONT_2:
        MOVEA.L   D1,A1
INITDIALOGS_DONE:
        JMP       (A1)
;---------------------------------------------------------------------------------------------------
; StopAlert                                                                                 $00E4AC
;
; Shows an alert with the stop icon, 'ICON' 0. The body is ALERT_CONT.
;
; In:    8(A6).L  the filter for ModalDialog, or 0
;        IDNumber(A6).W  the 'ALRT'
; Out:   ABResult(A6).W  the item, or -1 when the stage draws no box
; Uses:  D0-D2, A0, A1, and what the filter, the window and the controls change
; Doc:   Inside Macintosh Vol I, The Dialog Manager, StopAlert
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
StopAlert:
        MOVEQ     #0,D0                     ; 'ICON' 0
        BRA.S     ALERT_CONT
;---------------------------------------------------------------------------------------------------
; NoteAlert                                                                                 $00E4B0
;
; Shows an alert with the note icon, 'ICON' 1. See ALERT_CONT.
;
; In:    8(A6).L  the filter, or 0
;        IDNumber(A6).W  the 'ALRT'
; Out:   ABResult(A6).W  the item, or -1
; Uses:  D0-D2, A0, A1, and what the filter, the window and the controls change
; Doc:   Inside Macintosh Vol I, The Dialog Manager, NoteAlert
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
NoteAlert:
        MOVEQ     #1,D0                     ; 'ICON' 1
        BRA.S     ALERT_CONT
;---------------------------------------------------------------------------------------------------
; CautionAlert                                                                              $00E4B4
;
; Shows an alert with the caution icon, 'ICON' 2. See ALERT_CONT.
;
; In:    8(A6).L  the filter, or 0
;        IDNumber(A6).W  the 'ALRT'
; Out:   ABResult(A6).W  the item, or -1
; Uses:  D0-D2, A0, A1, and what the filter, the window and the controls change
; Doc:   Inside Macintosh Vol I, The Dialog Manager, CautionAlert
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
CautionAlert:
        MOVEQ     #2,D0                     ; 'ICON' 2
        BRA.S     ALERT_CONT
;---------------------------------------------------------------------------------------------------
; Alert                                                                                     $00E4B8
;
; Shows an alert with no icon. D0 is -1, and the body follows.
;
; In:    8(A6).L  the filter, or 0
;        IDNumber(A6).W  the 'ALRT'
; Out:   ABResult(A6).W  the item, or -1
; Uses:  D0-D2, A0, A1, and what the filter, the window and the controls change
; Doc:   Inside Macintosh Vol I, The Dialog Manager, Alert
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
Alert:
        MOVEQ     #-1,D0                    ; no icon
;---------------------------------------------------------------------------------------------------
; ALERT_CONT                                                                                $00E4BA
;
; Shows the alert for the icon number in D0. The same ID advances
; ACount, and a new ID starts at stage 0. The stage's nibble is
; shifted out of aStages. Bits 0 and 1 are the sound. Bit 2 shows
; the box. Bit 3 chooses item 2 as the default button, or item 1
; when it is clear. The box is a dialog with an empty title, and
; ModalDialog waits for an item. The thick frame is drawn once,
; around the default button.
;
; In:    D0.W  0, 1, 2, or -1 for no icon
;        the arguments of Alert
; Out:   ABResult(A6).W  the item, or -1
; Uses:  D0-D4, A0-A4
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
ALERT_CONT:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    D0,D3                     ; 0, 1, 2, or -1
        MOVE.W    IDNumber(A6),D0
        BSR.W     COULDALERT_CONT_2         ; the 'ALRT'
        MOVE.W    ACount,D0                 ; stage saved for this ID
        MOVE.W    IDNumber(A6),D1
        CMP.W     ANumber,D1
        BEQ.S     ALERT_OK
        MOVE.W    D1,ANumber
        MOVEQ     #0,D0                     ; a different alert starts at stage 0
ALERT_OK:
        MOVE.W    D0,ACount
        MOVE.W    aStages(A1),D4            ; four nibbles, the first stage in the low one
ALERT_CONT_2:
        SUBQ.W    #1,D0
        BLT.S     ALERT_CONT_3              ; the next nibble is the next stage
        LSR.W     #4,D4
        BRA.S     ALERT_CONT_2
ALERT_CONT_3:
        ANDI.W    #$000F,D4                 ; this stage
        MOVE.L    D4,D0
        ANDI.W    #3,D0                     ; bits 0-1, the sound number
        BSR.W     ALERT_CONT_6
        BTST.B    #2,D4                     ; bit 2: show the box
        BNE.S     ALERT_CONT_4
        MOVE.W    MinusOne,ABResult(A6)     ; no box
        BRA.W     ALERT_SKIP_2
ALERT_CONT_4:
        MOVE.L    #$1FF,D0                  ; events 0 to 8
        _FlushEvents
        MOVE.W    aItems(A1),D0             ; the 'DITL' ID, aItems
        BSR.W     ALERT_CONT_5
        MOVEA.L   (A2),A1
        SUBQ.W    #4,SP                     ; the bounds, the first field of the template
        CLR.L     -(SP)
        PEA       (A1)
        PEA       ALERT_EMPTY_TITLE(PC)     ; no title
        ST.B      -(SP)                     ; visible
        MOVE.W    #1,-(SP)                  ; dBoxProc
        MOVE.L    MinusOne,-(SP)            ; in front
        CLR.W     -(SP)
        CLR.L     -(SP)
        MOVE.L    A0,-(SP)
        _NewDialog
        MOVEA.L   (SP),A4
        PEA       -dmOldPort(A6)            ; the caller's port
        _GetPort
        _SetPort
        TST.W     D3
        BMI.S     ALERT_SKIP
        SUBQ.W    #4,SP
        MOVE.W    D3,-(SP)                  ; the icon number
        _GetIcon
        MOVE.L    (SP)+,D0
        BEQ.S     ALERT_SKIP
        PEA       ALERT_ICON_RECT(PC)       ; top 10, left 20, bottom 42, right 52
        MOVE.L    D0,-(SP)
        _PlotIcon
ALERT_SKIP:
        ASR.W     #3,D4                     ; bit 3 of the nibble
        ADDQ.W    #1,D4                     ; 0 becomes item 1, 1 becomes item 2
        MOVE.W    D4,aDefItem(A4)
        MOVE.L    A4,-(SP)
        MOVE.W    D4,-(SP)
        PEA       -dmScratch(A6)
        MOVE.L    (SP),-(SP)
        PEA       -dmCurRect(A6)
        _GetDItem
        LEA       -dmCurRect(A6),A0         ; the default button
        MOVEQ     #3,D0                     ; pen
        MOVEQ     #16,D1                    ; the inset that follows the frame
        MOVEQ     #4,D2                     ; oval, and how far the rect grows first
        BSR.W     ENTRY_4
        MOVE.L    ABAction(A6),-(SP)
        PEA       ABResult(A6)
        _ModalDialog
        MOVE.L    -dmOldPort(A6),-(SP)
        _SetPort
        MOVE.L    A4,-(SP)
        _DisposDialog
ALERT_SKIP_2:
        BCLR.B    #7,(A2)                   ; unlock the template
        MOVE.W    ACount,D1
        ADDQ.W    #1,D1
        CMPI.W    #4,D1                     ; four stages, then stay on the last
        BLT.S     ALERT_OK_2
        MOVEQ     #3,D1
ALERT_OK_2:
        MOVE.W    D1,ACount
        MOVEQ     #6,D0                     ; ID and filter
        BRA.S     GETNEWDIALOG_CONT
;---------------------------------------------------------------------------------------------------
; ALERT_CONT_5                                                                              $00E5AC
;
; Reads a 'DITL' and returns a copy. The dialog owns the copy.
;
; In:    D0.W  the resource ID
; Out:   A0.L  the copy. The original handle is released by HandToHand
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
ALERT_CONT_5:
        SUBQ.W    #4,SP
        MOVE.L    #$4449544C,-(SP)          ; 'DITL'
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        _HandToHand                         ; the dialog keeps its own copy
        RTS
;---------------------------------------------------------------------------------------------------
; ALERT_CONT_6                                                                              $00E5BE
;
; Calls the procedure in DABeeper with the sound number. A NIL
; procedure is skipped. The caller's registers come back.
;
; In:    D0.W  the sound number
; Out:   none
; Uses:  what the procedure changes, apart from D0-D2 and A0-A2
;---------------------------------------------------------------------------------------------------
ALERT_CONT_6:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.L    DABeeper,D1               ; 0 means there is no procedure
        BEQ.S     ALERT_SKIP_3
        MOVE.W    D0,-(SP)                  ; the sound number
        MOVEA.L   D1,A0                     ; the procedure
        JSR       (A0)
ALERT_SKIP_3:
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS
;---------------------------------------------------------------------------------------------------
; GetNewDialog                                                                              $00E5D4
;
; Builds a dialog from a 'DLOG'. The template's fields are already
; in the order NewDialog wants, so one long move pushes procID and
; the visible flag. The item list is a copy of the 'DITL'.
;
; In:    gndBehind(A6).L  the window in front, or -1
;        gndStorage(A6).L  memory for the record, or 0
;        gndID(A6).W  the 'DLOG'
; Out:   gndResult(A6).L  the dialog
; Uses:  D0-D2, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, GetNewDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
GetNewDialog:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    gndID(A6),D0
        BSR.W     COULDALERT_CONT_3         ; the 'DLOG'
        SUBQ.W    #4,SP
        MOVE.L    gndStorage(A6),-(SP)
        MOVE.L    A1,-(SP)                  ; bounds
        PEA       dTitle(A1)
        ADDQ.L    #8,A1                     ; skip the bounds. The next long is procID and visible
        MOVE.L    (A1)+,-(SP)
        MOVE.L    gndBehind(A6),-(SP)
        MOVE.W    (A1)+,-(SP)               ; goAway
        MOVE.L    (A1)+,-(SP)               ; refCon
        MOVE.W    (A1)+,D0                  ; the 'DITL' ID
        BSR.S     ALERT_CONT_5
        MOVE.L    A0,-(SP)
        _NewDialog
        BCLR.B    #7,(A2)                   ; unlock the template
        MOVE.L    (SP)+,gndResult(A6)
        MOVEQ     #10,D0                    ; behind, storage and ID
GETNEWDIALOG_CONT:
        BRA.S     NEWDIALOG_CONT
;---------------------------------------------------------------------------------------------------
; NewDialog                                                                                 $00E60C
;
; Opens the window, keeps one TextEdit record for every editText
; item, and builds the objects in the item list. A visible control
; is drawn by NewControl. The other items wait for an update.
;
; In:    nwdItems(A6).L  the item list
;        nwdRefCon(A6).L  refCon
;        then goAway, the window behind, procID, visible, the title,
;        the bounds, the storage, and the result at nwdResult(A6)
; Out:   nwdResult(A6).L  the dialog
; Uses:  D0-D2, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, NewDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
NewDialog:
        BSR.W     MODALDIALOG_CONT_3
        TST.L     nwdStorage(A6)
        BNE.S     NEWDIALOG_OK
        MOVE.L    #$AA,D0                   ; a dialog record is 170 bytes
        _NewPtr
        MOVE.L    A0,nwdStorage(A6)
NEWDIALOG_OK:
        LEA       nwdRefCon(A6),A0
        MOVEQ     #30,D0                    ; NewWindow's arguments, from refCon through the result
        SUBA.L    D0,SP
        MOVEA.L   SP,A1
        _BlockMove
        _NewWindow
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,nwdResult(A6)
        MOVEA.L   nwdItems(A6),A3
        MOVE.W    #2,windowKind(A4)         ; dialogKind
        MOVE.L    A3,items(A4)
        MOVE.W    MinusOne,editField(A4)    ; no editText item is active yet
        MOVE.W    DlgFont,txFont(A4)
        SUBQ.W    #4,SP
        MOVE.L    SP,-(SP)
        _GetPort
        MOVE.L    A4,-(SP)
        _SetPort
        MOVE.W    #1,aDefItem(A4)
        SUBQ.W    #4,SP
        PEA       portRect(A4)              ; destRect and viewRect. TextEdit replaces them later
        MOVE.L    (SP),-(SP)
        _TENew
        MOVE.L    (SP),teHandle(A4)
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A2
        MOVEA.L   teTextH(A2),A0            ; the empty text from TENew
        _DisposHandle
        _SetPort
        BSR.W     DRAWDIALOG_CONT_2
        MOVEQ     #0,D4                     ; make the objects. D4 is 0
        BSR.W     FINDDITEM_CONT
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #30,D0                    ; NewWindow's arguments
NEWDIALOG_CONT:
        BRA.S     ISDIALOGEVENT_CONT
;---------------------------------------------------------------------------------------------------
; NEWDIALOG_CONT_2                                                                          $00E68C
;
; The window an event belongs to. An update or an activate carries
; the window in its message. Anything else belongs to the front
; window.
;
; In:    A2  the event
; Out:   A4  the window
; Uses:  D0, D3, A0, A4
;---------------------------------------------------------------------------------------------------
NEWDIALOG_CONT_2:
        MOVE.W    (A2),D3                   ; evtNum
        SUBQ.W    #6,D3                     ; updatEvt is 6
        BEQ.S     NEWDIALOG_OK_2
        SUBQ.W    #2,D3                     ; activateEvt is 8
        BEQ.S     NEWDIALOG_OK_2
        SUBQ.W    #4,SP
        _FrontWindow
        MOVEA.L   (SP)+,A4
        RTS
NEWDIALOG_OK_2:
        MOVEA.L   2(A2),A4                  ; the window is in the message
        RTS
;---------------------------------------------------------------------------------------------------
; IsDialogEvent                                                                             $00E6A4
;
; True when the event's window is a dialog. A click counts only
; in the content of that dialog.
;
; In:    IDEvent(A6).L  the event
; Out:   IDResult(A6).B  1 or 0, in the high byte
; Uses:  D0, D2, D3, A0-A2, A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, IsDialogEvent
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
IsDialogEvent:
        BSR.W     MODALDIALOG_CONT_3
        CLR.W     IDResult(A6)
        MOVEA.L   IDEvent(A6),A2
        BSR.S     NEWDIALOG_CONT_2
        CMPI.W    #2,windowKind(A4)         ; dialogKind
        BNE.S     ISDIALOGEVENT_SKIP
        MOVE.W    (A2),D3
        SUBQ.W    #1,D3                     ; mButDwnEvt
        BNE.S     ISDIALOGEVENT_NO
        SUBQ.W    #2,SP
        MOVE.L    evtMouse(A2),-(SP)
        PEA       -dmWhichWindow(A6)
        _FindWindow
        SUBQ.W    #3,(SP)+                  ; inContent is 3
        BNE.S     ISDIALOGEVENT_SKIP
        CMPA.L    -dmWhichWindow(A6),A4
        BNE.S     ISDIALOGEVENT_SKIP
ISDIALOGEVENT_NO:
        ADDQ.B    #1,IDResult(A6)           ; the boolean is the high byte
ISDIALOGEVENT_SKIP:
        MOVEQ     #4,D0                     ; the event
ISDIALOGEVENT_CONT:
        BRA.S     DIALOGSELECT_CONT
;---------------------------------------------------------------------------------------------------
; DialogSelect                                                                              $00E6DE
;
; Gives an event to the dialog it belongs to. The item word is
; filled in either way. The boolean is 1 when an item was hit.
; The number is from 1, and it is -1 when nothing was hit.
;
; In:    DSItemHit(A6).L  address of the item word
;        DSWindow(A6).L  address of the dialog pointer
;        DSEvent(A6).L  the event
; Out:   DSResult(A6).B  1 when an item was hit
; Uses:  D0-D3, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, DialogSelect
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
DialogSelect:
        BSR.W     MODALDIALOG_CONT_3
        CLR.W     DSResult(A6)
        MOVEA.L   DSWindow(A6),A3
        CLR.L     (A3)
        MOVEA.L   DSEvent(A6),A2
        BSR.S     NEWDIALOG_CONT_2
        MOVE.L    A4,(A3)
        BSR.W     DRAWDIALOG_CONT_2
        MOVEA.L   DSEvent(A6),A0
        LEA       -dmTheEvent(A6),A1
        MOVEQ     #16,D0                    ; an event record
        _BlockMove
        BSR.W     RETURNS_15
        TST.W     D3
        BMI.S     DIALOGSELECT_NO
        ADDQ.B    #1,DSResult(A6)
DIALOGSELECT_NO:
        MOVEA.L   DSItemHit(A6),A0
        MOVE.W    D3,(A0)
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #12,D0                    ; event, dialog and item
DIALOGSELECT_CONT:
        BRA.S     MODALDIALOG_CONT_2
;---------------------------------------------------------------------------------------------------
; ModalDialog                                                                               $00E71E
;
; The loop for a dialog that is in front. Each pass gives time to
; desk accessories, then takes an event. The filter sees the front
; window, the event and the item word. A filter result of 1 ends
; the loop. Otherwise IsDialogEvent and DialogSelect see the
; event. A click that is not for the dialog beeps once.
;
; In:    MDitemAdd(A6).L  address of the item word
;        MDfilterProc(A6).L  the filter, or 0
; Out:   the item word
; Uses:  D0-D3, A0, A1
; Doc:   Inside Macintosh Vol I, The Dialog Manager, ModalDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
ModalDialog:
        BSR.W     MODALDIALOG_CONT_3
MODALDIALOG_NEXT:
        _SystemTask
        SUBQ.W    #6,SP                     ; the dialog pointer, and the filter's boolean
        MOVE.W    #$01FF,-(SP)              ; events 0 through 8
        PEA       -dmTheEvent(A6)           ; GetNextEvent's boolean is overwritten by FrontWindow
        _GetNextEvent
        MOVE.L    MDfilterProc(A6),D3
        BNE.S     MODALDIALOG_CONT
        LEA       INITDIALOGS_LOOP_EXIT(PC),A0  ; the standard filter
        MOVE.L    A0,D3
MODALDIALOG_CONT:
        _FrontWindow                        ; the result of FrontWindow stays: it is the dialog argument
        PEA       -dmTheEvent(A6)
        MOVE.L    MDitemAdd(A6),-(SP)
        MOVEA.L   D3,A0
        JSR       (A0)
        TST.B     (SP)+
        BNE.S     MODALDIALOG_EXIT
        SUBQ.W    #2,SP
        PEA       -dmTheEvent(A6)
        _IsDialogEvent
        TST.W     (SP)+
        BEQ.S     MODALDIALOG_NO
        SUBQ.W    #2,SP
        PEA       -dmTheEvent(A6)
        PEA       -dmLocalPoint(A6)
        MOVE.L    MDitemAdd(A6),-(SP)
        _DialogSelect
        TST.W     (SP)+
        BLE.S     MODALDIALOG_NEXT
MODALDIALOG_EXIT:
        MOVEQ     #8,D0
MODALDIALOG_CONT_2:
        BRA.S     MODALDIALOG_CONT_4
MODALDIALOG_NO:
        MOVE.W    -dmTheEvent(A6),D0        ; evtNum
        SUBQ.W    #1,D0                     ; mButDwnEvt
        BNE.S     MODALDIALOG_NEXT
        MOVEQ     #1,D0                     ; one beep
        BSR.W     ALERT_CONT_6
        BRA.S     MODALDIALOG_NEXT
;---------------------------------------------------------------------------------------------------
; MODALDIALOG_CONT_3                                                                        $00E782
;
; The entry of almost every trap here. After it, 8(A6) is the last
; argument. The fields below A6 are dmOldPort, dmCurRect and
; dmTheEvent.
;
; In:    the return address of the BSR on the stack
; Out:   A6  the frame. D3-D7 and A2-A4 are saved
; Uses:  A0, A6
;---------------------------------------------------------------------------------------------------
MODALDIALOG_CONT_3:
        MOVEA.L   (SP)+,A0                  ; the return of this routine
        LINK.W    A6,#-$4C                  ; 76 bytes: the port, the item rect, the event
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; MODALDIALOG_CONT_4                                                                        $00E78E
;
; The matching exit. D0 is the number of argument bytes to drop.
; A function result, if there is one, is left at (SP).
;
; In:    D0.L  the size of the arguments
; Out:   D3-D7 and A2-A4 restored
; Uses:  A0, A6
;---------------------------------------------------------------------------------------------------
MODALDIALOG_CONT_4:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                  ; the return to the program
        ADDA.L    D0,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; DrawDialog                                                                                $00E79A
;
; Draws the controls, then the other items.
;
; In:    8(A6).L  the dialog
; Out:   none
; Uses:  D0-D4, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, DrawDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
DrawDialog:
        BSR.S     MODALDIALOG_CONT_3
        MOVEA.L   8(A6),A4
        BSR.S     DRAWDIALOG_CONT_2
        MOVE.L    A4,-(SP)
        _DrawControls
        MOVEQ     #1,D4                     ; draw. D4 is 1
        BSR.W     FINDDITEM_CONT
        BSR.S     CLOSEDIALOG_NO_2_CONT_2
        BRA.S     CLOSEDIALOG_CONT
;---------------------------------------------------------------------------------------------------
; CloseDialog                                                                               $00E7B0
;
; Releases the text of the items and the TextEdit record, then
; closes the window. The dialog record stays allocated.
; DisposDialog frees it.
;
; In:    8(A6).L  the dialog
; Out:   none
; Uses:  D0-D4, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, CloseDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
CloseDialog:
        BSR.S     MODALDIALOG_CONT_3
        MOVEA.L   8(A6),A4
        BSR.S     DRAWDIALOG_CONT_2
        MOVE.L    clipRgn(A4),-(SP)
        _SetEmptyRgn                        ; empty the clip before the window goes away
        MOVEQ     #2,D4                     ; release the text handles. D4 is 2
        BSR.W     FINDDITEM_CONT
        BSR.S     CLOSEDIALOG_NO_2_CONT_2
        MOVEA.L   teHandle(A4),A0           ; these two loads are replaced by the next one
        MOVEA.L   (A0),A0
        MOVEA.L   teHandle(A4),A0
        _DisposHandle
        MOVE.L    A4,-(SP)
        _CloseWindow
CLOSEDIALOG_CONT:
        MOVEQ     #4,D0
CLOSEDIALOG_CONT_2:
        BRA.S     MODALDIALOG_CONT_4
;---------------------------------------------------------------------------------------------------
; DRAWDIALOG_CONT_2                                                                         $00E7DA
;
; Saves the port, makes the dialog the port, and locks the item
; list. An editField of -1 selects the first editText item. An
; editField that is already set is left as it is: the walk stops
; on that item, and ENTRY_3 sees that it is already active.
;
; In:    A4  the dialog. A6  the frame
; Out:   A3  the item list, locked
;        -dmOldPort(A6).L  the previous port
; Uses:  D0-D3, A0-A3
;---------------------------------------------------------------------------------------------------
DRAWDIALOG_CONT_2:
        PEA       -dmOldPort(A6)
        _GetPort
        MOVE.L    A4,-(SP)
        _SetPort
        MOVEA.L   items(A4),A3
        BSET.B    #7,(A3)                   ; lock the item list
        MOVEQ     #-1,D3
        MOVE.W    editField(A4),D2          ; no active item: find the first editText
        BMI.S     CLOSEDIALOG_NO_2
DRAWDIALOG_LOOP:
        BSR.W     DLGMGR_NEXT_4
        DBF       D2,DRAWDIALOG_LOOP        ; DBF runs editField+1 times, so A2 lands on that item
        BRA.S     CLOSEDIALOG_NO_2_CONT
CLOSEDIALOG_NO_2:
        BSR.W     DLGMGR_NEXT_4
        BEQ.S     CLOSEDIALOG_NO_2_CONT_3
        BTST.B    #4,itmType(A2)            ; editText, bit 4
        BEQ.S     CLOSEDIALOG_NO_2
CLOSEDIALOG_NO_2_CONT:
        MOVEQ     #-2,D2                    ; -2 tells the TextEdit record to keep its selection
        BRA.W     ENTRY_3
CLOSEDIALOG_NO_2_CONT_2:
        BCLR.B    #7,(A3)                   ; unlock the list
        MOVE.L    -dmOldPort(A6),-(SP)
        _SetPort
CLOSEDIALOG_NO_2_CONT_3:
        RTS
;---------------------------------------------------------------------------------------------------
; DisposDialog                                                                              $00E81E
;
; Closes the dialog, frees the item list, and frees the record.
; There is no frame. The argument is still on the stack after
; CloseDialog returns.
;
; In:    4(SP).L  the dialog
; Out:   none
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, The Dialog Manager, DisposDialog
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
DisposDialog:
        MOVEA.L   4(SP),A0
        MOVE.L    items(A0),-(SP)           ; the item list, freed after CloseDialog
        MOVE.L    A0,-(SP)                  ; the dialog
        _CloseDialog
        MOVEA.L   (SP)+,A0
        _DisposHandle
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0                  ; the dialog record
        _DisposPtr
        JMP       (A1)
;---------------------------------------------------------------------------------------------------
; DISPOSEDIALOG_CONT_4                                                                      $00E836
;
; Reads the 'DITL' named by an 'ALRT'. The ID is aItems.
;
; In:    A2  the template handle
; Out:   A2  the 'DITL' handle. (A2) is not dereferenced here
; Uses:  A0, A2
;---------------------------------------------------------------------------------------------------
DISPOSEDIALOG_CONT_4:
        MOVEA.L   (A2),A0
        SUBQ.W    #4,SP
        MOVE.L    #$4449544C,-(SP)
        MOVE.W    aItems(A0),-(SP)          ; aItems of an 'ALRT'
DISPOSEDIALOG_EXIT:
        _GetResource
        MOVEA.L   (SP)+,A2
        RTS
;---------------------------------------------------------------------------------------------------
; CouldAlert                                                                                $00E84A
;
; Reads an alert's 'DITL', its icons and its pictures, and clears
; the purge bit on those resources. The 'WDEF' 0 resource is
; included, and its purge bit is cleared too.
;
; In:    cfTemplateID(A6).W  the 'ALRT'
; Out:   none. A missing template leaves ResErr from GetResource
; Uses:  D0, D4, A0-A3
; Doc:   Inside Macintosh Vol I, The Dialog Manager, CouldAlert
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
CouldAlert:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    cfTemplateID(A6),D0
        BSR.S     COULDALERT_CONT_2
        BEQ.S     FREEALERT_ERR
        ANDI.B    #$3F,(A2)                 ; clear the lock and purge bits of the master pointer
        BSR.S     DISPOSEDIALOG_CONT_4
        BCLR.B    #6,(A2)                   ; the 'DITL'
        MOVEA.L   A2,A3
        MOVEQ     #-2,D4                    ; read the resources and keep them. D4 is -2
        BSR.S     FREEALERT_CONT_3
        BCLR.B    #6,(A2)
        BRA.S     FREEALERT_ERR
;---------------------------------------------------------------------------------------------------
; COULDALERT_CONT_2                                                                         $00E86C
;
; Reads an 'ALRT'. COULDALERT_CONT_3 reads a 'DLOG'. Both lock the
; resource and return the master pointer in A1.
;
; In:    D0.W  the ID
; Out:   A2  the handle, locked. A1  the template. Z when the handle is NIL
; Uses:  A0-A2
;---------------------------------------------------------------------------------------------------
COULDALERT_CONT_2:
        MOVEA.L   #$414C5254,A0             ; 'ALRT'
        BRA.S     COULDALERT_CONT_4
COULDALERT_CONT_3:
        MOVEA.L   #$444C4F47,A0             ; 'DLOG'
COULDALERT_CONT_4:
        SUBQ.W    #4,SP
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP),A2
        BSET.B    #7,(A2)                   ; lock the resource
        MOVEA.L   (A2),A1
        TST.L     (SP)+
        RTS
;---------------------------------------------------------------------------------------------------
; FreeAlert                                                                                 $00E88E
;
; The opposite of CouldAlert. Resources that were marked purgeable
; get that bit back. The text of the items is not freed: the list
; still belongs to the resource.
;
; In:    cfTemplateID(A6).W  the 'ALRT'
; Out:   none
; Uses:  D0, D4, A0-A3
; Doc:   Inside Macintosh Vol I, The Dialog Manager, FreeAlert
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
FreeAlert:
        BSR.W     MODALDIALOG_CONT_3
        MOVE.W    cfTemplateID(A6),D0
        BSR.S     COULDALERT_CONT_2
        BEQ.S     FREEALERT_ERR
        BCLR.B    #7,(A2)                   ; unlock
        BSR.W     DLGMGR_CONT_8
        BSR.S     DISPOSEDIALOG_CONT_4
        BSR.W     DLGMGR_CONT_8
        MOVEA.L   A2,A3
        MOVEQ     #-1,D4                    ; permit a purge. D4 is -1
        BSR.S     FREEALERT_CONT_3
        BSR.W     DLGMGR_CONT_8
FREEALERT_ERR:
        MOVEQ     #2,D0
FREEALERT_CONT_2:
        BRA.W     CLOSEDIALOG_CONT_2
;---------------------------------------------------------------------------------------------------
; FREEALERT_CONT_3                                                                          $00E8B8
;
; Locks the item list, runs the scan selected by D4, and then reads
; 'WDEF' 0 so the caller can set or clear its purge bit.
;
; In:    A3  the item list. D4.W  -2 or -1
; Out:   A2  the 'WDEF' handle
; Uses:  D0-D7, A0-A4
;---------------------------------------------------------------------------------------------------
FREEALERT_CONT_3:
        BSET.B    #7,(A3)                   ; lock the list for the scan
        BSR.W     FINDDITEM_CONT
        BCLR.B    #7,(A3)
        SUBQ.W    #4,SP
        MOVE.L    #$57444546,-(SP)          ; 'WDEF' 0, then the same purge test as a resource of an item
        CLR.W     -(SP)
        BRA.W     DISPOSEDIALOG_EXIT
;---------------------------------------------------------------------------------------------------
; ParamText                                                                                 $00E8D2
;
; Replaces the four strings that ^0 ^1 ^2 ^3 draw. A NIL argument
; leaves that string alone. The handles sit at $AA0, $AA4, $AA8
; and $AAC, just after DABeeper. There is no frame: each pass
; drops one argument.
;
; In:    4(SP).L  ^3, then ^2, ^1 and ^0, each a Pascal string or NIL
; Out:   the four handles
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, The Dialog Manager, ParamText
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
ParamText:
        LEA       ($0AB0).W,A1              ; one past the fourth ParamText handle
        MOVEQ     #3,D2
PARAMTEXT_LOOP:
        MOVE.L    4(SP),D1                  ; NIL from the caller leaves the old text
        MOVEA.L   -(A1),A0
        BEQ.S     PARAMTEXT_SKIP
        MOVE.L    A0,D0
        BEQ.S     PARAMTEXT_NO              ; no previous handle
        _DisposHandle
PARAMTEXT_NO:
        MOVEA.L   D1,A0
        BSR.W     ENTRY_5
        MOVE.L    A0,(A1)
PARAMTEXT_SKIP:
        MOVE.L    (SP)+,(SP)                ; drop this argument. The return address stays on top
        DBF       D2,PARAMTEXT_LOOP
        RTS
;---------------------------------------------------------------------------------------------------
; ErrorSound                                                                                $00E8F6
;
; Replaces the procedure alerts call.
;
; In:    4(SP).L  the procedure
; Out:   DABeeper
; Uses:  A0
; Doc:   Inside Macintosh Vol I, The Dialog Manager, ErrorSound
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
ErrorSound:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,DABeeper            ; the new procedure
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; GetDItem                                                                                  $00E8FE
;
; Copies one item's type, handle and rectangle. The item number
; is from 1. A number past the end copies nothing.
;
; In:    gdiRect(A6).L  address of a rectangle, or it may be read
;        gdiHandle(A6).L  address of a long
;        gdiType(A6).L  address of a word
;        gdiItem(A6).W  the item
;        gdiDialog(A6).L  the dialog
; Out:   the three records, when the item exists
; Uses:  D0, D3, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, GetDItem
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
GetDItem:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   gdiDialog(A6),A4
        BSR.W     DRAWDIALOG_CONT_2
        MOVE.W    gdiItem(A6),D3
        SUBQ.W    #1,D3                     ; items are numbered from 1
        BSR.W     ENTRY_5_CONT
        BEQ.S     GETDITEM_SKIP
        LEA       itmRect(A2),A0
        MOVEA.L   gdiRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEM.L   gdiHandle(A6),A0-A1
        MOVE.L    (A2),(A0)
        MOVEQ     #0,D0
        MOVE.B    itmType(A2),D0            ; the low byte is the type. The high byte stays 0
        MOVE.W    D0,(A1)
GETDITEM_SKIP:
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #18,D0                    ; dialog, item, type, handle and rect
GETDITEM_CONT:
        BRA.W     FREEALERT_CONT_2
;---------------------------------------------------------------------------------------------------
; SetDItem                                                                                  $00E93C
;
; Writes one item's type, handle and rectangle. The type is the
; low byte of the word.
;
; In:    sdiRect(A6).L  address of the rectangle
;        sdiHandle(A6).L  the handle, or a draw procedure
;        sdiType(A6).W  the type
;        sdiItem(A6).W  the item, from 1
;        sdiDialog(A6).L  the dialog
; Out:   the item, when it exists
; Uses:  D0, D3, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, SetDItem
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
SetDItem:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   sdiDialog(A6),A4
        BSR.W     DRAWDIALOG_CONT_2
        MOVE.W    sdiItem(A6),D3
        SUBQ.W    #1,D3
        BSR.W     ENTRY_5_CONT
        BEQ.S     SETDITEM_SKIP
        MOVEA.L   sdiRect(A6),A0
        LEA       itmRect(A2),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    sdiHandle(A6),(A2)
        MOVE.B    sdiType+1(A6),itmType(A2)  ; the low byte of the type word
SETDITEM_SKIP:
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #16,D0                    ; dialog, item, handle, rect and type
SETDITEM_CONT:
        BRA.S     GETDITEM_CONT
;---------------------------------------------------------------------------------------------------
; GetIText                                                                                  $00E972
;
; Copies the text of an item into a Pascal string. The copy stops
; at 255 bytes.
;
; In:    gitString(A6).L  the string
;        gitHandle(A6).L  the text handle
; Out:   the string
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Dialog Manager, GetIText
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
GetIText:
        MOVEQ     #0,D1
        SUBQ.B    #1,D1                     ; the low byte is 255
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   gitString(A6),A1
        MOVEA.L   gitHandle(A6),A0
        _GetHandleSize
        CMP.L     D1,D0
        BLE.S     GETITEXT_OK
        MOVE.L    D1,D0
GETITEXT_OK:
        MOVE.B    D0,(A1)+
        MOVEA.L   (A0),A0
        _BlockMove
        BRA.S     SETITEXT_CONT
;---------------------------------------------------------------------------------------------------
; SetIText                                                                                  $00E992
;
; Replaces the text of an item. Every dialog in WindowList is
; checked. The dialog that owns the handle erases the item and
; draws it again. The active editText item also recalculates its
; lines.
;
; In:    sitString(A6).L  the new Pascal string
;        sitHandle(A6).L  the text handle
; Out:   the handle's contents
; Uses:  D0, D3, D6, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, SetIText
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
SetIText:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   sitString(A6),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        MOVEA.L   sitHandle(A6),A1
        MOVE.L    A1,D6
        _PtrToXHand
        MOVEA.L   WindowList,A4             ; the front window
SETITEXT_NEXT:
        CMPI.W    #2,windowKind(A4)         ; dialogKind
        BNE.S     SETITEXT_SKIP
        BSR.W     DRAWDIALOG_CONT_2
        MOVEQ     #-1,D3
SETITEXT_NEXT_2:
        BSR.W     DLGMGR_NEXT_4
        BEQ.S     SETITEXT_DONE
        CMP.L     (A2),D6                   ; this item holds the text that changed
        BNE.S     SETITEXT_NEXT_2
        CMP.W     editField(A4),D3
        BNE.S     SETITEXT_NO
        MOVE.L    teHandle(A4),-(SP)        ; the active editText item shows it through TextEdit
        _TECalText
SETITEXT_NO:
        PEA       -dmCurRect(A6)
        MOVE.L    (SP),-(SP)
        _EraseRect
        BSR.W     DLGMGR_CONT_18
        _ValidRect
SETITEXT_DONE:
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
SETITEXT_SKIP:
        MOVEA.L   nextWindow(A4),A4         ; the next window
        MOVE.L    A4,D0
        BNE.S     SETITEXT_NEXT
SETITEXT_CONT:
        MOVEQ     #8,D0
SETITEXT_CONT_2:
        BRA.S     SETDITEM_CONT
;---------------------------------------------------------------------------------------------------
; SelIText                                                                                  $00E9EC
;
; Makes an editText item active and sets its selection. The two
; selection words arrive as one long, with the end in the high
; word.
;
; In:    SITEnd(A6).W  the end, and the start in the next word
;        SITitem(A6).W  the item, from 1
;        SITDialog(A6).L  the dialog
; Out:   editField, and the TextEdit selection
; Uses:  D0-D3, A0-A4
; Doc:   Inside Macintosh Vol I, The Dialog Manager, SelIText
; Apple: Toolbox/DialogMgr/DialogMgr.a
;---------------------------------------------------------------------------------------------------
SelIText:
        BSR.W     MODALDIALOG_CONT_3
        MOVEA.L   SITDialog(A6),A4
        BSR.W     DRAWDIALOG_CONT_2
        MOVE.W    SITitem(A6),D3
        SUBQ.W    #1,D3
        BSR.W     ENTRY_5_CONT
        MOVE.L    SITEnd(A6),D2             ; endSel in the high word, strtSel in the low word
        SWAP      D2                        ; TextEdit wants the start in the high word
        BSR.W     ENTRY_2
        BSR.W     CLOSEDIALOG_NO_2_CONT_2
        MOVEQ     #10,D0                    ; dialog, item and the two selection words
        BRA.S     SETITEXT_CONT_2
;---------------------------------------------------------------------------------------------------
; FINDDITEM_CONT                                                                            $00EA14
;
; Walks the item list. D4 chooses the work, and ENTRY does it.
; The caller's registers are restored, including D4 and A4.
;
; In:    A3  the item list. A4  the dialog. D4.W  the operation
;        A6  the frame
; Out:   the items, changed as D4 says
; Uses:  none of the caller's registers
;---------------------------------------------------------------------------------------------------
FINDDITEM_CONT:
        MOVEM.L   D0-D7/A0-A4,-(SP)
        MOVEQ     #-1,D3
FINDDITEM_EXIT_2:
        BSR.W     DLGMGR_NEXT_4             ; the next item. D3 starts at -1
        BNE.S     ENTRY
        MOVEM.L   (SP)+,D0-D7/A0-A4
        RTS
;---------------------------------------------------------------------------------------------------
; FINDDITEM_CONT_2                                                                          $00EA26
;
; The handle and the type byte of the current item.
;
; In:    A2  the item
; Out:   A0  the handle. D0.B  itmType
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
FINDDITEM_CONT_2:
        MOVEA.L   (A2),A0
        MOVE.B    itmType(A2),D0
        RTS
;---------------------------------------------------------------------------------------------------
; ENTRY                                                                                     $00EA2E
;
; One item. D4 selects the pass:
;
;     0   build the object, when the handle is still NIL
;     1   draw it
;     2   release a text handle
;    -1   set the purge bit when the resource allows it
;    -2   read the resource and clear the purge bit
;
; A control is not drawn here and not disposed here. DrawControls
; and CloseWindow do that.
;
; In:    A2  the item. D4.W  the pass. D3.W  the item, from 0
; Out:   the item
; Uses:  D0, D1, A0-A2
;---------------------------------------------------------------------------------------------------
ENTRY:
        BSR.S     FINDDITEM_CONT_2
        PEA       FINDDITEM_EXIT_2(PC)      ; back here for the next item
        CMPI.W    #1,D4
        BGT.W     DLGMGR_CONT_24            ; above 1 releases the objects
        BEQ.W     DLGMGR_CONT_18
        TST.W     D4
        BEQ.S     DLGMGR_CONT_9
        BTST.B    #2,D0                     ; ctrlItem, bit 2
        BNE.S     DLGMGR_CONT
        ROXR.W    #7,D0                     ; iconItem comes out in N, picItem in C
        BMI.S     DLGMGR_CONT_4
        BCS.S     DLGMGR_CONT_5
        RTS
DLGMGR_CONT:
        ANDI.W    #3,D0                     ; the variation. 3 is a 'CNTL'
        CMPI.W    #3,D0
        BNE.S     DLGMGR_CONT_3
        PEA       DLGMGR_CONT_2(PC)
        MOVE.L    #$434E544C,D1             ; 'CNTL'
        BRA.S     DLGMGR_CONT_6
DLGMGR_CONT_2:
        MOVEA.L   (A2),A1
        MOVE.W    $10(A1),D0                ; procID in the control template
DLGMGR_CONT_3:
        MOVE.L    #$43444546,D1             ; 'CDEF'
        BRA.S     DLGMGR_CONT_7
DLGMGR_CONT_4:
        MOVE.L    #$49434F4E,D1             ; 'ICON'
        BRA.S     DLGMGR_CONT_6
DLGMGR_CONT_5:
        MOVE.L    #$50494354,D1             ; 'PICT'
DLGMGR_CONT_6:
        MOVE.W    itmData+1(A2),D0          ; the ID is the first word of the item data
DLGMGR_CONT_7:
        SUBQ.W    #4,SP
        MOVE.L    D1,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A2
        CMPI.W    #$FFFF,D4                 ; a purge is allowed only on the free pass
        BEQ.S     DLGMGR_CONT_8
        BCLR.B    #6,(A2)                   ; not purgeable
        RTS
DLGMGR_CONT_8:
        SUBQ.W    #2,SP
        MOVE.L    A2,-(SP)
        _GetResAttrs
        MOVE.W    (SP)+,D0
        BTST.B    #5,D0                     ; resPurgeable, bit 5 of the resource attributes
        BEQ.S     DLGMGR_NO
        BSET.B    #6,(A2)                   ; the purge bit of the master pointer
DLGMGR_NO:
        RTS
;---------------------------------------------------------------------------------------------------
; DLGMGR_CONT_9                                                                             $00EAB2
;
; Builds one object. A handle that is already there is left alone.
; Text is copied into a handle. An icon or a picture is read. A
; control whose variation is 3 comes from a 'CNTL'. The other
; controls are built from the item's title.
;
; In:    A0  the handle from the item. D0.B  the type. A2  the item
; Out:   (A2)  the new handle, when one is made
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
DLGMGR_CONT_9:
        MOVE.L    A0,D1                     ; the object already exists
        BEQ.S     DLGMGR_EMPTY
        RTS
DLGMGR_EMPTY:
        BTST.B    #2,D0                     ; ctrlItem
        BNE.S     DLGMGR_CONT_14
        ROXR.W    #5,D0                     ; bit 4 is editText and comes out in C. Bit 3 is statText and comes out in N
        BCS.S     DLGMGR_CONT_10
        BMI.S     DLGMGR_CONT_10
        ROXR.W    #2,D0                     ; iconItem comes out in N, picItem in C
        BMI.S     DLGMGR_CONT_11
        BCS.S     DLGMGR_CONT_12
        RTS
DLGMGR_CONT_10:
        LEA       itmData(A2),A0            ; the text starts after the length byte
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        _PtrToHand
        MOVE.L    A0,-(SP)
        BRA.S     DLGMGR_CONT_16
DLGMGR_CONT_11:
        MOVE.L    #$49434F4E,D0             ; 'ICON'
        BRA.S     DLGMGR_CONT_13
DLGMGR_CONT_12:
        MOVE.L    #$50494354,D0             ; 'PICT'
DLGMGR_CONT_13:
        SUBQ.W    #4,SP
        MOVE.L    D0,-(SP)
        MOVE.W    itmData+1(A2),-(SP)
        _GetResource
        BRA.S     DLGMGR_CONT_16
DLGMGR_CONT_14:
        ANDI.W    #3,D0
        CMPI.W    #3,D0
        BNE.S     DLGMGR_NO_2
        SUBQ.W    #4,SP
        MOVE.W    itmData+1(A2),-(SP)       ; the 'CNTL' ID
        MOVE.L    A4,-(SP)
        _GetNewControl
        MOVE.L    (SP),-(SP)
        MOVE.L    itmRect(A2),-(SP)         ; the template's rect may not be the item's rect
        _MoveControl
        BRA.S     DLGMGR_CONT_15
DLGMGR_NO_2:
        SUBQ.W    #4,SP
        MOVE.L    A4,-(SP)
        PEA       -dmCurRect(A6)
        PEA       itmData(A2)               ; the title
        ST.B      -(SP)                     ; visible
        CLR.L     -(SP)                     ; value and min are 0
        MOVE.W    #1,-(SP)                  ; max
        MOVE.W    D0,-(SP)                  ; procID: button, check box or radio button
        CLR.L     -(SP)                     ; refCon
        _NewControl
DLGMGR_CONT_15:
        PEA       -dmCurRect(A6)
        _ValidRect
DLGMGR_CONT_16:
        MOVE.L    (SP)+,(A2)
        RTS
;---------------------------------------------------------------------------------------------------
; DLGMGR_CONT_18                                                                            $00EB36
;
; Draws one item that is not a control. A userItem is called with
; the dialog and the item number from 1. An active editText item
; is drawn by TextEdit, and the others go through TextBox after
; ^0 ^1 ^2 ^3 are replaced. statText gets no frame. editText gets
; a one-pixel round frame.
;
; In:    A2  the item. D0.B  the type. D3.W  the item, from 0
; Out:   the pixels
; Uses:  D0-D7, A0-A4
;---------------------------------------------------------------------------------------------------
DLGMGR_CONT_18:
        BSR.W     FINDDITEM_CONT_2          ; draw
        BTST.B    #2,D0                     ; a control is drawn by DrawControls
        BNE.S     DLGMGR_SKIP_2
        ROXR.W    #5,D0                     ; the same split as the build
        BCS.S     DLGMGR_CONT_22
        BMI.S     DLGMGR_CONT_22
        ROXR.W    #2,D0
        BMI.S     DLGMGR_CONT_20
        BCS.S     DLGMGR_CONT_21
        MOVE.L    (A2),D0                   ; a userItem. The handle is the procedure
        BEQ.S     DLGMGR_SKIP
        MOVE.L    A4,-(SP)
        MOVE.W    D3,-(SP)
        ADDQ.W    #1,(SP)                   ; items are numbered from 1 for the procedure
        MOVEA.L   D0,A0
        JSR       (A0)
DLGMGR_SKIP:
        RTS
DLGMGR_CONT_20:
        PEA       -dmCurRect(A6)
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)
        _LoadResource                       ; an icon
        _PlotIcon
        RTS
DLGMGR_CONT_21:
        MOVE.L    (A2),-(SP)
        MOVE.L    (SP),-(SP)
        _LoadResource
        PEA       -dmCurRect(A6)
        _DrawPicture                        ; a picture
DLGMGR_SKIP_2:
        RTS
DLGMGR_CONT_22:
        SMI.B     D7                        ; N is set for statText
        CMP.W     editField(A4),D3          ; the active editText item
        BNE.S     DLGMGR_NO_3
        PEA       -dmCurRect(A6)
        MOVE.L    (SP),-(SP)
        _EraseRect
        MOVE.L    teHandle(A4),-(SP)
        _TEUpdate
DLGMGR_CONT_23:
        TST.B     D7
        BNE.S     DLGMGR_SKIP_3
        LEA       -dmCurRect(A6),A0
        MOVEQ     #1,D0                     ; pen 1
        MOVEQ     #1,D1                     ; inset after the frame
        MOVEQ     #3,D2                     ; three points outside the text
        BSR.W     ENTRY_4
DLGMGR_SKIP_3:
        RTS
DLGMGR_NO_3:
        MOVEM.L   D2-D7/A3-A4,-(SP)
        MOVEA.L   (A2),A0
        _HandToHand                         ; a private copy, so the item's text stays as it is
        MOVE.L    A0,D7
        MOVEQ     #2,D5                     ; each token is two bytes
        LEA       ($0AA0).W,A3              ; the four ParamText handles, at $AA0
        LEA       DLGMGR_CONT_22_CONT_6(PC),A4  ; the four tokens
        MOVEQ     #3,D6
DLGMGR_CONT_22_LOOP:
        MOVEQ     #0,D3
DLGMGR_CONT_22_CONT_3:
        MOVEQ     #0,D0
        MOVE.L    (A3),D4
        BEQ.S     DLGMGR_CONT_22_CONT_4
        MOVEA.L   D4,A0
        _HLock
        MOVEA.L   (A0),A0
        MOVE.B    (A0)+,D0
DLGMGR_CONT_22_CONT_4:
        SUBQ.W    #4,SP
        MOVE.L    D7,-(SP)
        MOVE.L    D3,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    D0,-(SP)
        _Munger
        MOVE.L    (SP)+,D3
        BPL.S     DLGMGR_CONT_22_CONT_3
        TST.L     D4
        BEQ.S     DLGMGR_CONT_22_CONT_5
        MOVEA.L   D4,A0
        _HUnlock
DLGMGR_CONT_22_CONT_5:
        ADDQ.W    #2,A4
        ADDQ.W    #4,A3
        DBF       D6,DLGMGR_CONT_22_LOOP
        MOVEA.L   D7,A0
        BSET.B    #7,(A0)
        MOVE.L    (A0),-(SP)
        _GetHandleSize
        MOVE.L    D0,-(SP)
        PEA       -dmCurRect(A6)
        CLR.W     -(SP)
        _TextBox
        MOVEA.L   D7,A0
        _DisposHandle
        MOVEM.L   (SP)+,D2-D7/A3-A4
        BRA.S     DLGMGR_CONT_23
DLGMGR_CONT_22_CONT_6:
        DC.B      '^0^1^2^3'                ; '^0' then '^1', '^2' and '^3'
;---------------------------------------------------------------------------------------------------
; DLGMGR_CONT_24                                                                            $00EC12
;
; Releases one item. A control is skipped. statText and editText
; dispose their handles. An icon, a picture or a userItem only
; clears the handle slot.
;
; In:    A2  the item. D0.B  the type. A0  the handle
; Out:   (A2) cleared, and a text handle freed
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
DLGMGR_CONT_24:
        ROR.W     #3,D0                     ; bit 2, a control, is left for CloseWindow
        BCS.W     DLGMGR_SKIP_2
        ROXR.W    #2,D0                     ; statText and editText. Their handles belong to the dialog
        BCS.S     DLGMGR_CONT_26
        BMI.S     DLGMGR_CONT_26
DLGMGR_CONT_25:
        CLR.L     (A2)                      ; icon, picture and userItem: drop the handle, keep the resource
        RTS
DLGMGR_CONT_26:
        _DisposHandle
        BRA.S     DLGMGR_CONT_25
        MOVE.L    A0,-(SP)                  ; nothing reaches these three instructions
        _DisposControl
        BRA.S     DLGMGR_CONT_25
;---------------------------------------------------------------------------------------------------
; DLGMGR_CONT_28                                                                            $00EC2C
;
; An activate event for the dialog in the message. The active
; editText item shows or hides its selection. The port is the
; dialog for that call, then the previous port returns.
;
; In:    the event at -dmTheEvent(A6). A4  the port to restore
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
DLGMGR_CONT_28:
        MOVEA.L   evtMessage-dmTheEvent(A6),A0  ; an activate event: the window is in the message
        TST.W     editField(A0)
        BMI.S     DLGMGR_EXIT
        MOVE.L    teHandle(A0),-(SP)
        MOVE.L    A0,-(SP)
        _SetPort
        BTST.B    #0,1-dmEvtMods(A6)        ; activeFlag, the low byte of the modifiers
        BEQ.S     DLGMGR_NO_4
        _TEActivate
        BRA.S     DLGMGR_SKIP_5
DLGMGR_NO_4:
        _TEDeactivate
DLGMGR_SKIP_5:
        MOVE.L    A4,-(SP)
        _SetPort
        BRA.S     DLGMGR_EXIT
;---------------------------------------------------------------------------------------------------
; RETURNS_15                                                                                $00EC52
;
; DialogSelect's event. D3 comes back as the item number from 1,
; or -1 when nothing was hit. A mouse-down, a Tab and a key each
; reach the itemDisable test, which adds 1 for an enabled item.
; Update, activate and an idle event return -1.
;
;     mouse down    a control is tracked. An enabled item is a hit
;     key or auto   Tab selects the next editText item. Any other
;                   character goes to TEKey when one is active
;     update        DrawDialog inside BeginUpdate
;     activate      the selection appears or disappears
;     anything else TEIdle, when an editText item is active
;
; In:    the event at -dmTheEvent(A6). A4  the dialog
;        A2  the item DRAWDIALOG_CONT_2 left
; Out:   D3.W  the item from 1, or -1
; Uses:  D0-D3, A0-A2
;---------------------------------------------------------------------------------------------------
RETURNS_15:
        MOVE.W    -dmTheEvent(A6),D0        ; evtNum
        SUBQ.W    #1,D0                     ; mButDwnEvt
        BEQ.W     DLGMGR_CONT_32
        SUBQ.W    #2,D0                     ; keyDwnEvt is 3
        BEQ.S     DLGMGR_CONT_30
        SUBQ.W    #2,D0                     ; autoKey is 5
        BEQ.S     DLGMGR_CONT_30
        SUBQ.W    #1,D0                     ; updatEvt is 6
        BEQ.S     DLGMGR_CONT_29
        SUBQ.W    #2,D0                     ; activateEvt is 8
        BEQ.S     DLGMGR_CONT_28
        TST.W     editField(A4)
        BMI.S     DLGMGR_EXIT
        MOVE.L    teHandle(A4),-(SP)
        _TEIdle
DLGMGR_EXIT:
        MOVEQ     #-1,D3
        RTS
DLGMGR_CONT_29:
        MOVE.L    A4,-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        _BeginUpDate
        BSR.W     DrawDialog
        _EndUpDate
        BRA.S     DLGMGR_EXIT
DLGMGR_CONT_30:
        MOVE.B    -dmEvtChar(A6),D1         ; the character
        CMPI.B    #9,D1                     ; Tab
        BEQ.S     DLGMGR_NEXT_2
        MOVE.W    editField(A4),D3
        BMI.S     DLGMGR_EXIT
        MOVE.W    D1,-(SP)
        MOVE.L    teHandle(A4),-(SP)
        _TEKey
        BRA.S     DLGMGR_EXIT_2             ; an enabled editText item is still returned
DLGMGR_NEXT_2:
        MOVE.W    editField(A4),D3
DLGMGR_SKIP_6:
        BSR.S     DLGMGR_NEXT_4
        BEQ.S     DLGMGR_CONT_31
        CMP.W     editField(A4),D3
        BEQ.S     DLGMGR_EXIT
        BTST.B    #4,itmType(A2)            ; editText
        BEQ.S     DLGMGR_SKIP_6
        MOVE.L    #$7FFF,D2                 ; select to the end
        BSR.W     ENTRY_2
DLGMGR_EXIT_2:
        BRA.S     DLGMGR_EXIT_4
DLGMGR_CONT_31:
        MOVEQ     #-1,D3
        TST.W     editField(A4)
        BPL.S     DLGMGR_SKIP_6
DLGMGR_EXIT_3:
        BRA.S     DLGMGR_EXIT
;---------------------------------------------------------------------------------------------------
; DLGMGR_NEXT_4                                                                             $00ECD2
;
; The next item. D3 advances from its current value. The first
; call after D3 is set to -1 returns item 0.
;
; In:    A3  the item list. D3.W  the previous item, or -1
; Out:   A2  the item. Z at the end. The rect is at -dmCurRect(A6)
; Uses:  D0, D1, A0-A2
;---------------------------------------------------------------------------------------------------
DLGMGR_NEXT_4:
        ADDQ.W    #1,D3
        BSR.W     ENTRY_5_CONT              ; the next item, from 0 in D3
        RTS
DLGMGR_CONT_32:
        MOVE.L    -dmEvtMouse(A6),-dmLocalPoint(A6)
        PEA       -dmLocalPoint(A6)
        _GlobalToLocal
        MOVEQ     #-1,D3
DLGMGR_NEXT_3:
        BSR.S     DLGMGR_NEXT_4
        BEQ.S     DLGMGR_EXIT_3
        SUBQ.W    #2,SP
        MOVE.L    -dmLocalPoint(A6),-(SP)
        PEA       -dmCurRect(A6)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     DLGMGR_NEXT_3
        BTST.B    #2,itmType(A2)            ; ctrlItem
        BEQ.S     DLGMGR_NO_5
        SUBQ.W    #2,SP
        MOVE.L    -dmLocalPoint(A6),-(SP)
        MOVE.L    A4,-(SP)
        PEA       -dmWhichCtrl(A6)
        _FindControl
        MOVE.W    (SP)+,D0
        BEQ.S     DLGMGR_EXIT_3
        SUBQ.W    #2,SP
        MOVE.L    -dmWhichCtrl(A6),-(SP)
        MOVE.L    -dmLocalPoint(A6),-(SP)
        MOVE.L    MinusOne,-(SP)
        _TrackControl
        TST.W     (SP)+                     ; the part is 0: the mouse missed the control
        BEQ.S     DLGMGR_EXIT_3
DLGMGR_EXIT_4:
        BRA.S     DLGMGR_EXIT_5
DLGMGR_NO_5:
        BTST.B    #4,itmType(A2)            ; editText
        BEQ.S     DLGMGR_EXIT_5
        CMP.W     editField(A4),D3
        BEQ.S     DLGMGR_OK
        MOVEQ     #0,D2                     ; an insertion point
        BSR.S     ENTRY_2
DLGMGR_OK:
        TST.W     editField(A4)
        BMI.S     DLGMGR_EXIT_5
        MOVE.L    -dmLocalPoint(A6),-(SP)
        BTST.B    #1,-dmEvtMods(A6)         ; shift is bit 1 of the high byte of the modifiers
        SNE.B     -(SP)
        MOVE.L    teHandle(A4),-(SP)
        _TEClick
DLGMGR_EXIT_5:
        BTST.B    #7,itmType(A2)            ; itemDisable
        BNE.W     DLGMGR_EXIT_3
        ADDQ.W    #1,D3                     ; the trap numbers items from 1
        RTS
;---------------------------------------------------------------------------------------------------
; ENTRY_2                                                                                   $00ED64
;
; Makes the editText item in A2 the active one. The selection in
; D2 is used as ENTRY_3 describes. The old item's selection is
; hidden first, and the new one is shown after.
;
; In:    A2  the item. D2.L  the selection, or -2. D3.W  the item
;        A4  the dialog
; Out:   editField
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
ENTRY_2:
        TST.W     editField(A4)
        BMI.S     DLGMGR_SKIP_7
        MOVE.L    teHandle(A4),-(SP)
        _TEDeactivate
DLGMGR_SKIP_7:
        BSR.S     DLGMGR_CONT_33
        TST.W     editField(A4)
        BMI.S     DLGMGR_SKIP_8
        MOVE.L    teHandle(A4),-(SP)
        _TEActivate
DLGMGR_SKIP_8:
        RTS
;---------------------------------------------------------------------------------------------------
; ENTRY_3                                                                                   $00ED80
;
; Puts an editText item into the dialog's TextEdit record. D2 of
; -2 keeps the selection that is already there. Any other D2 is
; stored at teSelStart, the end in the low word. A NIL handle, or
; a D3 that is negative, does nothing. teClikLoc is set to -2
; before the lines are recalculated.
;
; In:    A2  the item. D3.W  the item, from 0. D2.L  the selection
;        A4  the dialog
; Out:   the TextEdit record, and editField
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
ENTRY_3:
        CMP.W     editField(A4),D3
        BEQ.S     DLGMGR_EXIT_6
DLGMGR_CONT_33:
        MOVE.L    (A2),D0                   ; NIL, or a handle with the high bit set
        BLE.S     DLGMGR_EXIT_6
        MOVE.W    D3,editField(A4)
        BMI.S     DLGMGR_EXIT_6
        MOVEA.L   teHandle(A4),A0
        MOVEA.L   (A0),A1
        MOVE.L    D0,teTextH(A1)
        MOVEQ     #-2,D0                    ; -2 means the selection stays
        CMP.L     D0,D2
        BEQ.S     DLGMGR_SKIP_9
        MOVE.L    D2,teSelStart(A1)
DLGMGR_SKIP_9:
        LEA       (A1),A0
        MOVE.L    -dmCurRect(A6),(A0)+      ; destRect, then viewRect, both copies of the item rect
        MOVE.L    4-dmCurRect(A6),(A0)+
        MOVE.L    -dmCurRect(A6),(A0)+
        MOVE.L    4-dmCurRect(A6),(A0)+
        MOVE.W    D0,teClikLoc(A1)          ; D0 is still -2
        MOVE.L    teHandle(A4),-(SP)
        _TECalText
DLGMGR_EXIT_6:
        RTS
;---------------------------------------------------------------------------------------------------
; ENTRY_4                                                                                   $00EDC2
;
; A round frame around the rect in A0. The pen is D0 by D0. The
; rect grows by D2, the frame is drawn with that oval, and the
; rect is then inset by D1. The alert's default button uses a pen
; of 3 and a growth of 4. editText uses a pen of 1 and a growth
; of 3.
;
; In:    A0  the rect. D0.W  the pen. D1.W  the final inset. D2.W  the oval
; Out:   the frame. The rect is inset by D1 after the growth is undone
; Uses:  D0, D2, A0
;---------------------------------------------------------------------------------------------------
ENTRY_4:
        MOVE.L    A0,-(SP)
        MOVE.W    D2,-(SP)                  ; FrameRoundRect's rect and oval
        MOVE.W    D2,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.W    D1,-(SP)                  ; the inset applied after the frame
        MOVE.W    D1,-(SP)
        MOVE.L    A0,-(SP)
        NEG.W     D2
        MOVE.W    D2,-(SP)                  ; grow by D2 before the frame
        MOVE.W    D2,-(SP)
        MOVE.W    D0,-(SP)                  ; the pen
        MOVE.W    D0,-(SP)
        _PenSize
        _InsetRect
        _FrameRoundRect
        _InsetRect
        RTS
;---------------------------------------------------------------------------------------------------
; ENTRY_5                                                                                   $00EDE4
;
; A relocatable copy of a Pascal string.
;
; In:    A0  the string
; Out:   A0  the handle. D0 is not restored
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
ENTRY_5:
        MOVEM.L   D0-D2/A1-A2,-(SP)
        MOVE.L    A0,-(SP)
        _NewString                          ; a relocatable copy of a Pascal string
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D1-D2/A1-A2
        RTS
;---------------------------------------------------------------------------------------------------
; ENTRY_5_CONT                                                                              $00EDF4
;
; Finds an item by the 0-based index in D3 and copies its rect
; into the frame. The first word of the list is the count minus
; one. Each item is 14 bytes plus its data, rounded up to a word.
;
; In:    A3  the item list. D3.W  the index, or negative to fail
; Out:   A2  the item, or 0. Z when there is no such item
;        -dmCurRect(A6)  the rect
; Uses:  D0, D1, A0-A2
;---------------------------------------------------------------------------------------------------
ENTRY_5_CONT:
        MOVE.L    A3,D0
        BEQ.S     ENTRY_5_CONT_2
        MOVE.L    D0,-(SP)
        _LoadResource
        MOVEA.L   (A3),A2                   ; the count is one less than the number of items
        MOVE.W    (A2)+,D0
        TST.W     D3
        BLT.S     ENTRY_5_CONT_2            ; past the end
        CMP.W     D3,D0
        BLT.S     ENTRY_5_CONT_2
        MOVE.W    D3,D0
ENTRY_5_LOOP:
        TST.W     D0
        BEQ.S     ENTRY_5_CONT_3
        MOVEQ     #14,D1                    ; 14 bytes of header, plus the data, plus the length byte
        ADD.B     itmData(A2),D1
        ADDQ.W    #1,D1                     ; a word boundary
        ANDI.W    #$FFFE,D1
        ADDA.W    D1,A2
        DBF       D0,ENTRY_5_LOOP
ENTRY_5_CONT_2:
        SUBA.L    A2,A2
ENTRY_5_CONT_3:
        LEA       itmRect(A2),A0            ; the rect follows the handle
        LEA       -dmCurRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    A2,D0
        RTS
