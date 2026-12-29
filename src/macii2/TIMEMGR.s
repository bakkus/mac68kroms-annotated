; TIMEMGR.s
; Time Manager (OS/TimeMgr/TimeMgr.a)
; $026D98-$026EE2
;
; The start of SCSISTUFF.s also tells about this file.
;
; FAULTS. RmvTime and PrimeTime have faults.

;---------------------------------------------------------------------------------------------------
; InsTime                                                                                   $026D98
;
; The trap _InsTime: puts a task into the queue of the Time Manager. PrimeTime starts its time.
;
; The queue has no sequence. tmCount of each task is the time in ms until its end. The value 0 tells
; that the task does not wait. VIA timer 2 operates for the task with the shortest time. When the
; timer ends, TimeTimer2Int subtracts its time from all tasks that wait. The Time Manager of 1988
; and after is a different program (TimeMgr.a:57-60).
;
; The routine does not set tmCount to 0. If the program did not do this, the task can start without
; a call of PrimeTime. tmCount is a long. The type INTEGER in Inside Macintosh IV is an error
; (TimeMgr.a:130). A record of that type is 2 bytes short, and PrimeTime writes into the 2 bytes
; after it.
;
; In:    A0.L  task: qLink, qType, tmAddr (routine), tmCount
; Out:   D0.L  0
; Uses:  D0, A1
; Map:   INSTIME, and TIMEMGR, the name of the module
; Doc:   Inside Macintosh: Processes, Time Manager: "you should set the tmCount field to 0"
;---------------------------------------------------------------------------------------------------
InsTime:
TIMEMGR:
        MOVEA.L   TimeVars,A1
        LEA       MSQueue(A1),A1
        _Enqueue
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; RmvTime                                                                                   $026DA6
;
; The trap _RmvTime: removes a task from the queue. The program gets no information about the time
; that the task did not use.
;
; An error: if the task is the one that the timer operates for, the routine starts the timer new for
;           the next task. But it does not subtract the time since the start of the timer. Thus all
;           other tasks end after the correct time, with a difference of 83 ms maximum. There is
;           also no result code: the value in D0 has no meaning.
;
; A second error: the interrupts stay on. If an interrupt routine calls PrimeTime while
; TimeSelectTask goes through the queue, TimeSelectTask then starts the timer for the task that it
; found before. The new task thus starts after the correct time.
;
; In:    A0.L  task
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
RmvTime:
        MOVEA.L   TimeVars,A1
        LEA       MSQueue(A1),A1
        _Dequeue
        MOVEA.L   TimeVars,A1
        MOVE.L    TTAppoint(A1),D0
        CMP.L     A0,D0
        BNE.S     RmvTime.exit                  ; the timer operates for a different task, or for none
        BSR.S     TimeSelectTask
RmvTime.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; PrimeTime                                                                                 $026DC0
;
; The trap _PrimeTime: starts the time of a task. When the time ends, the Time Manager calls the
; routine of the task at interrupt level.
;
; In:    A0.L  task, in the queue
;        D0.L  time in ms
; Out:   none. D0 is not a result code.
; Uses:  D0, D1, A1, and what the task routines change, but not D2, A0 and A2
;---------------------------------------------------------------------------------------------------
PrimeTime:
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR
        MOVE.L    D0,tmCount(A0)
        MOVE.L    A0,-(SP)                      ; keep the task
        MOVEA.L   TimeVars,A0
        MOVE.L    TTAppoint(A0),D1
        BEQ.S     PrimeTime.start               ; the timer does not operate
        ; The timer operates for a different task. If that task has a shorter time, or the same, do
        ; not change the timer. This has an error. The next interrupt subtracts the full time of the
        ; timer from the new task also, but a part of that time was before this call. Thus the new
        ; task ends before the correct time, with a difference of 83 ms maximum.
        ; If the task is the active one, the instruction above wrote the new time into its tmCount.
        ; The two values are then the same, and the routine does not change the timer. The new
        ; time starts at the last start of the timer, not at this call. If it is shorter than the
        ; time in TTInt, the task ends at the end of that time. With a time of 0, its routine
        ; does not start.
        MOVEA.L   D1,A1
        CMP.L     tmCount(A1),D0
        BGE.S     PrimeTime.taskOK              ; the new task has no shorter time
        ; The new task is the next one to end. Read the timer, high byte and low byte, and calculate
        ; the time since its start. Put this time into TTInt, as if the timer had that value and is
        ; at its end. Add it to the new task, because TimeTimer2Int subtracts it from that task.
        ; Then TimeTimer2Int starts the timer again. If the timer is already at its end, it
        ; continues from $FFFF, and its value has no use. This occurs while the interrupts are off.
        ; The interrupt flag of timer 2 shows it. Then the time until the end is 0. The SE does not
        ; have this test. There is a fault: the timer can end after this test and before the read of
        ; its value. D1 is then 83, and the time since the start is 83 ms too small, thus 0 or
        ; negative. All other tasks that wait end 83 ms after the correct time. If the new tmCount
        ; becomes 0, the new task does not start.
        MOVEQ     #0,D1                         ; 0 ms until the end of the timer
        MOVEA.L   VIA,A1
        MOVE.B    vIFR(A1),D0
        BTST      #5,D0                         ; bit 5 = the interrupt of timer 2
        BNE.S     PrimeTime.left                ; the timer is at its end
        MOVE.B    vT2CH(A1),D1
        ROR.W     #8,D1                         ; into bits 8 to 15
        MOVE.B    vT2C(A1),D1                   ; this read operation also clears the interrupt flag of timer 2
        DIVU.W    #tmPerMs,D1
        EXT.L     D1                            ; D1 = time in ms until the end of the timer
PrimeTime.left:
        SUB.L     D1,TTInt(A0)
        MOVE.L    TTInt(A0),D1                  ; D1 = time in ms since the start of the timer
        MOVEA.L   (SP)+,A0
        ADD.L     D1,tmCount(A0)
        BSR.W     TimeTimer2Int
        BRA.S     PrimeTime.exit
        ; Start the timer. If the time is 0, TimeSelectTask sees no task that waits. Then the Time
        ; Manager does not call the routine of the task.
PrimeTime.start:
        BSR.S     TimeSelectTask
PrimeTime.taskOK:
        MOVEA.L   (SP)+,A0
PrimeTime.exit:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; TimeSelectTask                                                                            $026E16
;
; Disables the interrupt of the timer, finds the task with the shortest time, and starts the timer
; for it.
;
; In:    none
; Out:   TTAppoint  that task, or 0
; Uses:  D0, D1, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeSelectTask:
        MOVEA.L   VIA,A1
        MOVE.B    #$20,vIER(A1)                 ; disable the interrupt: bit 5 = timer 2, bit 7 = 0
        MOVE.L    D2,-(SP)
        ; D2 = the shortest time. It starts as $7FFFFFFF, the largest positive number.
        MOVEQ     #-1,D2
        BCLR      #$1F,D2
        MOVEQ     #0,D1                         ; D1 = no task
        MOVEA.L   TimeVars,A1
        MOVE.L    MSQueue+qHead(A1),D0
        BEQ.S     TimeSelectTask.store          ; empty queue
TimeSelectTask.task:
        MOVEA.L   D0,A0
        TST.L     tmCount(A0)
        BEQ.S     TimeSelectTask.next           ; this task does not wait
        CMP.L     tmCount(A0),D2
        BLT.S     TimeSelectTask.next           ; longer
        MOVE.L    tmCount(A0),D2
        MOVE.L    A0,D1                         ; the shortest time until here
TimeSelectTask.next:
        MOVE.L    qLink(A0),D0
        BNE.S     TimeSelectTask.task
TimeSelectTask.store:
        MOVE.L    D1,TTAppoint(A1)
        MOVE.L    (SP)+,D2
        BSR.S     TimeStartTimer                ; a call and a return, where the next routine starts directly after this one
        RTS

;---------------------------------------------------------------------------------------------------
; TimeStartTimer                                                                            $026E56
;
; Loads VIA timer 2 with the time of a task. The timer has only 16 bits and counts for a maximum of
; 83 ms. A longer time uses the timer more than one time: TimeTimer2Int subtracts 83 ms, and no task
; ends.
;
; In:    D1.L  task, or 0 = do not start the timer
; Out:   TTInt  the time in ms
; Uses:  D0, D1, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeStartTimer:
        TST.L     D1
        BEQ.S     TimeStartTimer.exit           ; no task: the timer interrupt stays disabled
        MOVEA.L   D1,A1
        MOVE.L    tmCount(A1),D1
        MOVEQ     #tmMaxLoad,D0
        CMP.L     D0,D1
        BLE.S     TimeStartTimer.load
        MOVE.L    D0,D1
TimeStartTimer.load:
        MOVEA.L   TimeVars,A1
        MOVE.L    D1,TTInt(A1)
        MULU.W    #tmPerMs,D1                   ; D1 = timer cycles
        MOVEA.L   VIA,A1
        MOVE.B    D1,vT2C(A1)                   ; low byte
        ROR.W     #8,D1                         ; the high byte
        MOVE.B    D1,vT2CH(A1)                  ; this starts the timer
        MOVE.B    #$A0,vIER(A1)                 ; enable the interrupt: bit 7 = 1
        LEA       TimeTimer2Int(PC),A0          ; the code sets the vector at each start
        MOVE.L    A0,Lvl1DT+20                  ; the routine for interrupt 5 of the VIA, timer 2
TimeStartTimer.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; TimeTimer2Int                                                                             $026E90
;
; The interrupt routine of VIA timer 2. It subtracts the time of the timer from all tasks that wait,
; and starts the timer for the next task. Then it calls the routine of each task that is at its end.
; PrimeTime also calls it. In that case, the task routines operate with all interrupts disabled.
;
; The routine must not call a task while it goes through the queue, because a task can change the
; queue. Thus it puts the address of each routine on the stack, and calls them from there at the
; end. The last task in the queue is thus the first one to start.
;
; A task routine gets no pointer to its task, not in A1 and not in other registers. There is also no
; test for an address of 0. The Time Manager of 1988 has the pointer and the test
; (TimeMgr.a:145-151).
;
; In:    none
; Out:   none
; Uses:  none, and what the task routines change, but not D0-D2 and A0-A2
; Name:  ours (Apple: Timer2Int in the later source)
;---------------------------------------------------------------------------------------------------
TimeTimer2Int:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.W    SR,D2                         ; D2 = SR of the caller
        ORI.W     #$700,SR
        MOVEA.L   TimeVars,A1
        MOVE.L    MSQueue+qHead(A1),D0
        BEQ.S     TimeTimer2Int.noTasks         ; empty queue
        MOVE.L    TTInt(A1),D1                  ; D1 = the time since the start of the timer
        MOVEA.L   SP,A2                         ; A2 = the end of the list on the stack
TimeTimer2Int.task:
        MOVEA.L   D0,A0
        TST.L     tmCount(A0)
        BEQ.S     TimeTimer2Int.next            ; this task does not wait
        SUB.L     D1,tmCount(A0)
        BGT.S     TimeTimer2Int.next            ; not at its end
        CLR.L     tmCount(A0)                   ; it does not wait now
        MOVE.L    tmAddr(A0),-(SP)              ; put its routine on the list
TimeTimer2Int.next:
        MOVE.L    qLink(A0),D0
        BNE.S     TimeTimer2Int.task
        ; Start the timer first. Then the time of the task routines does not change the time of the
        ; other tasks. A task can also call PrimeTime again.
        BSR.W     TimeSelectTask
        MOVE.W    D2,SR
TimeTimer2Int.call:
        CMPA.L    A2,SP
        BEQ.S     TimeTimer2Int.noTasks         ; the list is empty
        MOVEA.L   (SP)+,A0
        MOVEM.L   D2/A2,-(SP)                   ; a task routine can change these registers
        JSR       (A0)
        MOVEM.L   (SP)+,D2/A2
        BRA.S     TimeTimer2Int.call
TimeTimer2Int.noTasks:
        MOVE.W    D2,SR                         ; also after the last task, because a task routine can change SR
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS
