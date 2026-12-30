; NMTASK.s
; The work of the Notification Manager
; $0164F4-$0166F6
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NMTASK                                                                                    $0164F4
;
; The work of the Notification Manager. SystemTask calls it first in each call.
;
; A request has 5 steps: mark, icon, sound, alert, response. nmFlags has a bit for each step that is
; complete. Each call finds the first request without a lock, and does its next step. After the last
; step it locks the request. The request, its mark and its icon stay until _NMRemove.
;
; After this, each call keeps the menu bar correct:
;  1. If there is none, it adds a free record to the queue of marks and to the queue of icons.
;  2. It removes marks without a request. If there is a new Apple menu, all marks go into it.
;  3. After 60 ticks, it draws the next icon in place of the apple. After the icons of all requests
;     the apple comes again.
;
; The interrupts are off while the routine looks for the request, because an interrupt routine can
; change the queue. Each step gets the old level as an argument, and sets it when it can.
;
; Name:  Apple, NotificationMgr.c:827
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1, and what the response procedure, the grafProcs of the port, the window
;        definition functions, DragHook, DeskHook, ResErrProc and an MBDF of a program change, but
;        not D3-D7 and A2-A4
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:825-931 (a later version, with the Application
;        menu and color icons)
;---------------------------------------------------------------------------------------------------
NMTASK:
        LINK.W    A6,#-4
        MOVEM.L   D4-D7/A3-A4,-(SP)
        JSR       disable(PC)                   ; interrupts off. D7 = the old level
        MOVE.L    D0,D7
        MOVEA.L   BNMQHd,A0
        ; Find the first request without a lock.
        MOVEA.L   qHead(A0),A4
        BRA.S     NMTASK.test
NMTASK.next:
        MOVEA.L   (A4),A4
NMTASK.test:
        MOVE.L    A4,D0
        BEQ.S     NMTASK.found
        MOVE.W    #nmfLocked,D0
        AND.W     nmFlags(A4),D0
        BNE.S     NMTASK.next
NMTASK.found:
        MOVE.L    A4,D0
        BEQ.S     NMTASK.queues                 ; no request with a step to do
        ; Do its next step.
        MOVE.W    nmFlags(A4),D6
        MOVEQ     #nmfMarked,D0
        AND.W     D6,D0
        BNE.S     NMTASK.icon
        MOVE.L    D7,-(SP)
        MOVE.L    A4,-(SP)
        JSR       MarkItem(PC)
        ADDQ.L    #8,SP
        BRA.S     NMTASK.queues
NMTASK.icon:
        MOVEQ     #nmfIconIn,D0
        AND.W     D6,D0
        BNE.S     NMTASK.sound
        MOVE.L    D7,-(SP)
        MOVE.L    A4,-(SP)
        JSR       RotateIcon(PC)
        ADDQ.L    #8,SP
        BRA.S     NMTASK.queues
NMTASK.sound:
        MOVEQ     #nmfSoundDone,D0
        AND.W     D6,D0
        BNE.S     NMTASK.alert
        MOVE.L    D7,-(SP)
        MOVE.L    A4,-(SP)
        JSR       DoSound(PC)
        ADDQ.L    #8,SP
        BRA.S     NMTASK.queues
NMTASK.alert:
        MOVEQ     #nmfAlertUp,D0
        AND.W     D6,D0
        BNE.S     NMTASK.response
        MOVE.L    D7,-(SP)
        MOVE.L    A4,-(SP)
        JSR       DoDialog(PC)
        ADDQ.L    #8,SP
        BRA.S     NMTASK.queues
NMTASK.response:
        MOVEQ     #nmfRespDone,D0
        AND.W     D6,D0
        BNE.S     NMTASK.finished
        MOVE.L    D7,-(SP)
        MOVE.L    A4,-(SP)
        JSR       DoRespProc(PC)
        ADDQ.L    #8,SP
        BRA.S     NMTASK.queues
NMTASK.finished:
        ORI.W     #$8000+nmfLocked,nmFlags(A4)  ; all steps are complete. No code of this module reads the high bit
NMTASK.queues:
        MOVE.L    D7,-(SP)
        JSR       spl(PC)
        ; Add the free records, with the interrupts on.
        MOVEA.L   BNMQHd,A0
        PEA       nmhMarks(A0)
        MOVEQ     #nmxSize,D0
        MOVE.L    D0,-(SP)
        JSR       AddAuxRec(PC)
        MOVEA.L   BNMQHd,A0
        PEA       nmhIcons(A0)
        MOVEQ     #nmxSize,D0
        MOVE.L    D0,-(SP)
        JSR       AddAuxRec(PC)
        ; The marks in the Apple menu. A4 = the menu, A3 = a mark record.
        JSR       GetAppleMenu(PC)
        MOVEA.L   D0,A4
        MOVEA.L   BNMQHd,A0
        MOVEA.L   nmhMarks+qHead(A0),A3
        MOVE.L    A4,D0
        LEA       $14(SP),SP
        BEQ.S     NMTASK.testMark               ; no Apple menu
        MOVEA.L   BNMQHd,A0
        CMPA.L    nmhLastMenu(A0),A4
        BEQ.S     NMTASK.testMark               ; the same menu as at the last call
        MOVE.L    A4,-(SP)
        JSR       ClearMarks(PC)                ; a new menu: start without marks
        ADDQ.L    #4,SP
        BRA.S     NMTASK.testMark
NMTASK.markRec:
        MOVE.L    (A3),-4(A6)                   ; the next record, before Dequeue
        TST.W     qType(A3)
        BEQ.S     NMTASK.nextMark               ; the free record
        TST.W     nmxRefs(A3)
        BNE.S     NMTASK.inUse                  ; it has a request
        MOVE.L    A3,-(SP)
        MOVEQ     #diamondMark,D0               ; no request: remove the mark
        MOVE.W    D0,-(SP)
        MOVEQ     #noMark,D1
        MOVE.W    D1,-(SP)
        JSR       SWAPDAMARK(PC)
        MOVEA.L   BNMQHd,A0
        PEA       nmhMarks(A0)
        MOVE.L    A3,-(SP)
        JSR       Dequeue(PC)
        MOVE.L    A3,-(SP)
        JSR       DisposPtr_017354(PC)
        LEA       $C(SP),SP
        BRA.S     NMTASK.nextMark
NMTASK.inUse:
        MOVE.L    A4,D0
        BEQ.S     NMTASK.nextMark
        MOVEA.L   BNMQHd,A0
        CMPA.L    nmhLastMenu(A0),A4
        BEQ.S     NMTASK.nextMark               ; the same menu has this mark from before
        MOVE.L    A3,-(SP)
        MOVEQ     #noMark,D0
        MOVE.W    D0,-(SP)
        MOVEQ     #diamondMark,D1
        MOVE.W    D1,-(SP)
        JSR       SWAPDAMARK(PC)
NMTASK.nextMark:
        MOVEA.L   -4(A6),A3
NMTASK.testMark:
        MOVE.L    A3,D0
        BNE.S     NMTASK.markRec
        MOVEA.L   BNMQHd,A0
        MOVE.L    A4,nmhLastMenu(A0)
        ; The icon in the menu bar. D4 = the time now, D5 = the time since the last change.
        MOVE.L    Ticks,D4
        MOVEA.L   BNMQHd,A0
        MOVE.L    D4,D5
        SUB.L     nmhLastMove(A0),D5
        MOVEQ     #1,D0
        CMP.L     D5,D0
        BGT.W     NMTASK.done                   ; less than 1 tick
        MOVEA.L   BNMQHd,A0
        MOVEA.L   nmhCurIcon(A0),A3             ; A3 = the icon on the screen, 0 = the apple
        MOVEA.L   BNMQHd,A0
        TST.B     nmhUseNew(A0)
        BEQ.S     NMTASK.draw                   ; the MBDF did not complete the icon: the same icon again
        MOVEQ     #$3C,D0                       ; 60 ticks for each icon
        CMP.L     D5,D0
        BGT.S     NMTASK.done
        MOVE.L    A3,D0
        BEQ.S     NMTASK.first
        MOVE.L    qLink(A3),D0                  ; look from the next record on
        BRA.S     NMTASK.search
NMTASK.first:
        MOVEA.L   BNMQHd,A0
        MOVE.L    nmhIcons+qHead(A0),D0         ; after the apple comes the first icon
NMTASK.search:
        MOVE.L    D0,-(SP)
        JSR       ValidIconRec(PC)
        MOVEA.L   D0,A4
        CMPA.L    A4,A3
        ADDQ.L    #4,SP
        BEQ.S     NMTASK.done                   ; the same: there is no icon, and the apple stays
        MOVEA.L   A4,A3
        MOVEA.L   BNMQHd,A0
        MOVE.L    A3,nmhCurIcon(A0)
        MOVE.L    A3,D0
        BEQ.S     NMTASK.draw                   ; 0: the end of the queue, thus the apple
        ; Draw from a copy, because the program can dispose of its icon at any time.
        MOVEQ     #$20,D0                       ; the size of a small icon
        MOVE.L    D0,-(SP)
        MOVEA.L   BNMQHd,A0
        MOVEA.L   nmhCopyIcon(A0),A0
        MOVE.L    (A0),-(SP)
        MOVEA.L   nmxIcon(A3),A0
        MOVE.L    (A0),-(SP)
        JSR       BlockMove(PC)
        LEA       $C(SP),SP
NMTASK.draw:
        MOVEA.L   BNMQHd,A0
        MOVE.L    D4,nmhLastMove(A0)
        MOVE.L    A3,D0
        BEQ.S     NMTASK.apple
        MOVEA.L   BNMQHd,A0
        MOVEA.L   nmhCopyIcon(A0),A0
        BRA.S     NMTASK.call
NMTASK.apple:
        MOVEA.W   #0,A0                         ; 0: draw the apple
NMTASK.call:
        MOVE.L    A0,-(SP)
        MOVEQ     #0,D0                         ; the distance to move. 0 = the full icon at one time
        MOVE.L    D0,-(SP)
        MOVEQ     #$D,D1                        ; message 13 of the MBDF: a new icon in place of the apple
        MOVE.L    D1,-(SP)
        JSR       CallMBarProc(PC)
        MOVEA.L   BNMQHd,A0
        MOVE.B    D0,nmhUseNew(A0)              ; not 0: the icon is complete
        LEA       $C(SP),SP
NMTASK.done:
        MOVEM.L   -$1C(A6),D4-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+6,'NMTASK',0              ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
