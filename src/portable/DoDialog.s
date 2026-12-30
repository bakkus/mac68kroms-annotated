; DoDialog.s
; Step 4 of a request: an alert with its text and an OK button
; $0161F4-$0163DC
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DoDialog                                                                                  $0161F4
;
; Step 4 of a request: an alert with its text and an OK button. The routine waits until the user
; closes the alert, or until _NMRemove removes the request.
;
; ModalDialog calls SystemTask, and thus NMTASK can call this routine again for another request. The
; flag nmfInAlert in the queue prevents a second alert. The other request gets a lock, and NMTASK
; then ignores it. At the end of the first alert, the routine unlocks one request with such a lock.
;
; The routine does not use the request while the alert is on the screen, because _NMRemove can
; remove it. The flag nmfAlertOff tells this.
;
; There is no test for a System file without the 'DLOG' resource 1.
;
; Name:  Apple, NotificationMgr.c:695
; In:    4(SP).L  the request (NMRec)
;        8(SP).L  the interrupt level before NMTASK
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port, the window definition functions,
;        DragHook, DeskHook and ResErrProc change, but not D3-D7 and A2-A4
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:691-767 (a later version: the Window Manager
;        puts the window in the center)
;---------------------------------------------------------------------------------------------------
DoDialog:
        LINK.W    A6,#-$118
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVE.L    $C(A6),D5                     ; D5 = the interrupt level
        MOVEA.L   8(A6),A0
        TST.L     nmStr(A0)
        BNE.S     DoDialog.haveText
        MOVEA.L   8(A6),A0
        ORI.W     #nmfAlertUp+nmfAlertDone,nmFlags(A0) ; no text: this step is done
        BRA.W     DoDialog.done
DoDialog.haveText:
        MOVEA.L   BNMQHd,A0
        MOVE.W    qFlags(A0),D0
        BTST      #nmfInAlertBit,D0
        BEQ.S     DoDialog.start                ; no other alert
        MOVEA.L   8(A6),A0
        ORI.W     #nmfLocked,nmFlags(A0)        ; wait for the end of the other alert
        BRA.W     DoDialog.done
DoDialog.start:
        MOVEA.L   BNMQHd,A0
        ORI.W     #nmfInAlert,qFlags(A0)
        MOVEA.L   8(A6),A0
        ORI.W     #nmfAlertUp+nmfLocked,nmFlags(A0) ; NMTASK ignores the request while the alert is up
        MOVEA.L   8(A6),A0
        ; Copy the text while the interrupts are off: _NMRemove can remove the request after this.
        MOVE.L    nmStr(A0),-(SP)
        PEA       -nmdText(A6)
        JSR       COPYSTRING(PC)
        MOVE.L    D5,-(SP)
        JSR       spl(PC)
        _InitCursor
        PEA       -nmdPort(A6)
        _GetPort
        SUBQ.L    #2,SP
        _CurResFile
        MOVE.W    (SP)+,D6                      ; D6 = the resource file of the program
        MOVEQ     #0,D0                         ; 0: the system file
        MOVE.W    D0,-(SP)
        _UseResFile
        SUBQ.L    #4,SP                         ; space for the dialog
        MOVEQ     #1,D0                         ; 'DLOG' 1
        MOVE.W    D0,-(SP)
        MOVEQ     #0,D1                         ; 0: the Dialog Manager makes the memory
        MOVE.L    D1,-(SP)
        MOVEQ     #-1,D0                        ; -1: in front of all windows
        MOVE.L    D0,-(SP)
        _GetNewDialog
        MOVEA.L   (SP)+,A3                      ; A3 = the dialog
        MOVE.W    D6,-(SP)
        _UseResFile
        ; Item 2 is a user item: it draws the frame of the default button.
        MOVE.L    A3,-(SP)
        MOVEQ     #2,D0
        MOVE.W    D0,-(SP)
        PEA       -nmdType(A6)
        PEA       -nmdItem(A6)
        PEA       -nmdBox(A6)
        _GetDItem
        MOVE.L    A3,-(SP)
        MOVEQ     #2,D0
        MOVE.W    D0,-(SP)
        MOVE.W    -nmdType(A6),-(SP)
        PEA       DEFBUTPROC(PC)
        PEA       -nmdBox(A6)
        _SetDItem
        ; Item 3 is the text.
        MOVE.L    A3,-(SP)
        MOVEQ     #3,D0
        MOVE.W    D0,-(SP)
        PEA       -nmdType(A6)
        PEA       -nmdItem(A6)
        PEA       -nmdBox(A6)
        _GetDItem
        MOVE.L    -nmdItem(A6),-(SP)
        PEA       -nmdText(A6)
        _SetIText
        ; Put the window at the center of the screen from left to right, and at 1/4 of the free
        ; height below the menu bar.
        MOVEA.L   WMgrPort,A0
        LEA       portRect(A0),A0
        MOVE.L    A0,-nmdRect(A6)
        MOVE.W    (A0),D0
        EXT.L     D0
        TST.W     ROM85                         ; bit 15 = 1: the ROM of 64 KB, which has no MBarHeight. Never in this machine
        ADDQ.L    #4,SP                         ; the argument of spl
        BGE.S     DoDialog.haveBar
        MOVEQ     #$14,D1                       ; 20 points
        BRA.S     DoDialog.barHeight
DoDialog.haveBar:
        MOVE.W    MBarHeight,D1
        EXT.L     D1
DoDialog.barHeight:
        MOVE.L    D1,D7                         ; D7 = the first line below the menu bar
        ADD.L     D0,D7
        LEA       portRect(A3),A4               ; A4 = the rectangle of the dialog
        MOVE.L    A3,-(SP)                      ; the window for _MoveWindow
        MOVEA.L   -nmdRect(A6),A0
        MOVEA.L   -nmdRect(A6),A1
        MOVE.W    left(A1),D0
        ADD.W     right(A0),D0
        SUB.W     right(A4),D0
        MOVE.W    left(A4),D1
        ADD.W     D0,D1                         ; screen left + right - width of the dialog
        EXT.L     D1
        ASR.L     #1,D1                         ; half of it: the horizontal position
        MOVE.W    D1,-(SP)
        MOVEA.L   -nmdRect(A6),A0
        MOVE.W    bottom(A0),D0
        SUB.W     D7,D0
        SUB.W     bottom(A4),D0
        MOVE.W    top(A4),D1
        ADD.W     D0,D1                         ; the height that is free
        EXT.L     D1
        ASR.L     #2,D1                         ; 1/4 of it
        EXT.L     D7
        ADD.L     D7,D1                         ; from the menu bar: the vertical position
        MOVE.W    D1,-(SP)
        MOVEQ     #0,D0                         ; FALSE: it is in front already
        MOVE.B    D0,-(SP)
        _MoveWindow
        MOVE.L    A3,-(SP)
        _ShowWindow
        PEA       NMFILTER(PC)                  ; it closes the alert if _NMRemove removes the request
        PEA       -nmdHit(A6)                   ; the routine does not read this item number
        _ModalDialog
        ; The alert is closed, by the user or by _NMRemove. The interrupts are off for the flags.
        JSR       disable(PC)
        MOVE.L    D0,D5
        MOVEA.L   BNMQHd,A0
        MOVEQ     #nmfAlertOff,D0
        AND.W     qFlags(A0),D0
        BNE.S     DoDialog.removed              ; _NMRemove removed the request: do not write to it
        MOVEA.L   8(A6),A0
        ORI.W     #nmfAlertDone,nmFlags(A0)
        MOVEA.L   8(A6),A0
        ANDI.W    #$FFFF-nmfLocked,nmFlags(A0)  ; NMTASK can do the next step
        BRA.S     DoDialog.unlockNext
DoDialog.removed:
        MOVEA.L   BNMQHd,A0
        ANDI.W    #$FFFF-nmfAlertOff,qFlags(A0)
        ; Unlock the first request that waited for this alert.
DoDialog.unlockNext:
        MOVEA.L   BNMQHd,A0
        MOVE.L    qHead(A0),8(A6)
        BRA.S     DoDialog.test
DoDialog.look:
        MOVEA.L   8(A6),A0
        MOVE.W    #nmfAlertUp+nmfLocked,D0
        AND.W     nmFlags(A0),D0
        CMPI.W    #nmfLocked,D0                 ; a lock without an alert
        BNE.S     DoDialog.next
        MOVEA.L   8(A6),A0
        ANDI.W    #$FFFF-nmfLocked,nmFlags(A0)
        BRA.S     DoDialog.close                ; only one: the end of its alert unlocks the next
DoDialog.next:
        MOVEA.L   8(A6),A0
        MOVE.L    (A0),8(A6)
DoDialog.test:
        TST.L     8(A6)
        BNE.S     DoDialog.look
DoDialog.close:
        MOVE.L    D5,-(SP)
        JSR       spl(PC)
        MOVE.L    A3,-(SP)
        _DisposDialog
        MOVE.L    -nmdPort(A6),-(SP)
        _SetPort
        MOVEA.L   BNMQHd,A0
        ANDI.W    #$FFFF-nmfInAlert,qFlags(A0)  ; the next alert can come
        ADDQ.L    #4,SP
DoDialog.done:
        MOVEM.L   -$12C(A6),D5-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+8,'DoDialog',0            ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
