; DTCORE.s
; The trap _DTInstall, and VDISPTCH, which does the tasks in the queue DTQueue
; $00528A-$0052E4
;
; The start of IntHnd.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DTINSTALL                                                                                 $00528A
;
; The trap _DTInstall ($A082): puts a deferred task at the end of the queue DTQueue. The end of an
; interrupt routine calls these tasks, when all interrupts are possible again.
;
; Map:   DTINSTALL and DTCORE
; In:    A0.L  the element: qType = 7, dtAddr, dtParm
; Out:   D0.L  0 or vTypErr
; Uses:  D0, A1
; Apple: OS/DeferredTaskMgr.a:102-127 (without the test of SR in the file of 1994)
; Doc:   Inside Macintosh V, The Deferred Task Manager
;---------------------------------------------------------------------------------------------------
DTINSTALL:
DTCORE:
        CMPI.W    #dtQType,qType(A0)
        BNE.S     DTINSTALL.TypeErr
        LEA       DTQueue,A1
        JSR       ENQUEUE(PC)                   ; _Enqueue
        MOVEQ     #0,D0
        RTS
DTINSTALL.TypeErr:
        MOVEQ     #vTypErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DisptchTsk                                                                                $0052A2
;
; Jumps to the routine in JDisptch, which calls the deferred tasks. In this ROM it is VDISPTCH. The
; variable lets the system replace it.
;
; Name:  Apple, DeferredTaskMgr.a:138
; In:    JDisptch.L  the routine
; Out:   as VDISPTCH
; Uses:  D0, A0-A2, and what a deferred task changes
;---------------------------------------------------------------------------------------------------
DisptchTsk:
        MOVE.L    JDisptch,-(SP)                ; a jump that does not change a register
        RTS

;---------------------------------------------------------------------------------------------------
; VDISPTCH                                                                                  $0052A8
;
; Calls all tasks in the queue of deferred tasks, with all interrupts on, and removes each one
; before it runs. The interrupt routines come here when the interrupted code has level 0. The
; routine returns at once during the VBL tasks or during another deferred task. A subsequent
; interrupt then calls the tasks. The queue has no task left when the flag inDTQ goes to 0, because
; the interrupts are off for the last test. A task can thus put its element into the queue again.
; The Mac II has two errors here that this code corrects. The routine is also the trap $A0B9.
; JDisptch is the entry of this trap in OSTable.
;
; In:    DTQueue  the queue of deferred tasks
; Out:   the interrupt mask is 3 if the routine looked at the queue
; Uses:  D0, A0-A2, and what a deferred task changes
; Apple: OS/DeferredTaskMgr.a:141-159
;---------------------------------------------------------------------------------------------------
VDISPTCH:
        BTST      #inVbl,VBLQueue               ; do VBL tasks operate at this time?
        BNE.S     VDISPTCH.exit                 ; yes: the tasks wait
        BSET      #inDTQ,DTQueue                ; does this routine operate already?
        BEQ.S     VDISPTCH.DspStart             ; no: look at the queue
VDISPTCH.exit:
        RTS
VDISPTCH.DspLoop:
        MOVEA.L   D0,A0
        LEA       DTQueue,A1
        JSR       DEQUEUE(PC)
        MOVEA.L   dtAddr(A0),A2
        MOVEA.L   dtParm(A0),A1                 ; the task gets its parameter in A1
        ANDI.W    #$F8FF,SR                     ; all interrupts on
        JSR       (A2)
VDISPTCH.DspStart:
        ORI.W     #hiIntMask,SR                 ; is there one more task?
        MOVE.L    DTskQHdr,D0
        BNE.S     VDISPTCH.DspLoop              ; the next task
        BCLR      #inDTQ,DTQueue                ; the queue is empty, and the interrupts are off
        RTS
