; TIMEMGR.s
; Time Manager (OS/TimeMgr/TimeMgr.a)
; $005EC2-$0061AE
;
; The Time Manager calls a routine after a time. A program prepares a task with _InsTime or
; _InsXTime, and _PrimeTime starts its time. When the time ends, the interrupt of timer 2 of the VIA
; calls the routine. _RmvTime stops a task and gives the remaining time. The disk driver also has a
; task.
;
; A TASK.
;
;     0      qLink, the next task of the list
;     4      qType, bit 7 of the high byte: the task waits. Bit 6: a task of _InsXTime
;     6      tmAddr, the routine, or 0
;     $A     tmCount, the time. In the list: the time after the task before it
;     $E     tmWakeUp, only for _InsXTime: when the task must operate, 0 = no time
;
; UNITS. Timer 2 counts 783,360 ticks each second. The unit of the module is 16 ticks, 20.4
; microseconds. _PrimeTime gets milliseconds as a positive number, or microseconds as a negative
; one. MultAndMerge multiplies the number by a constant to change the unit.
;
; VARIABLES. TimeVars points to 16 bytes.
;
;     0      tmvActive, the first task of the list
;     4      tmvAdjust, the ticks that a new start of the timer uses
;     6      tmvRetry, the ticks to add if a time is too short for the timer
;     8      tmvNow, the time since the start, in units
;     $C     tmvBackLog, how late the list is, in units
;
; THE LIST has only the tasks that wait, in the order of their times. The timer operates for the
; first one. It can count 84 ms, thus a longer time needs more than one interrupt. Each change of
; the list is between FreezeTime and ThawTime. FreezeTime reads the timer, and corrects tmvNow and
; the first task. ThawTime starts the timer again and subtracts the ticks that the work used. Thus
; the time stays accurate. The timer also operates without a task, for tmvNow.
;
; EXTENDED TASKS. tmWakeUp of a task of _InsXTime has the end of its last time. The next time starts
; there, and not at the call of _PrimeTime. A task that starts again and again thus keeps an
; accurate frequency. If the new end is before tmvNow, the task operates immediately, and tmvBackLog
; gets the difference.

;---------------------------------------------------------------------------------------------------
; RmvTime                                                                                   $005EC2
;
; The trap _RmvTime ($A059): takes a task away from the Time Manager. If the task waits for its
; time, tmCount gets the time that is left: negative microseconds, or positive milliseconds if the
; number is too large. If the time is complete, tmCount gets 0. It continues in InsTime, which makes
; the task inactive.
;
; The Time Manager uses timer 2 of the VIA, which counts 783,360 ticks each second. Its unit is 16
; ticks, 20.4 microseconds. tmvActive is the start of a list of the tasks that wait, in the order of
; their times. In the list, tmCount is the time between a task and the one before it. The routines
; read and change the list between FreezeTime and ThawTime, while the timer does not control an
; interrupt.
;
; Map:   RMVTIME and TIMEMGR
; In:    A0.L  the task
; Out:   D0.L  0
;        tmCount  the time that is left
; Uses:  D0-D2, A1, A2
; Apple: OS/TimeMgr/TimeMgr.a:249-325
;---------------------------------------------------------------------------------------------------
RmvTime:
TIMEMGR:
        MOVE.L    D3,-(SP)
        BSR.W     FreezeTime                    ; A2 = the variables
        MOVEQ     #0,D2                         ; the time up to the task
        LEA       (A2),A1                       ; the link is the first long, in the variables too
RmvTime.SearchLoop:
        MOVE.L    (A1),D0
        BEQ.S     RmvTime.NotActive             ; not in the list: D0 = 0
        EXG       D0,A1                         ; A1 = the next task, D0 = the one before it
        MOVE.L    tmCount(A1),D1
        ADD.L     D1,D2
        CMPA.L    A0,A1                         ; this one?
        BNE.S     RmvTime.SearchLoop
        MOVEA.L   D0,A1
        MOVE.L    (A0),D0
        MOVE.L    D0,(A1)                       ; the task before it points to the task after it
        BEQ.S     RmvTime.Removed               ; it was the last one
        MOVEA.L   D0,A1
        ADD.L     D1,tmCount(A1)                ; the task after it must wait for this time too
RmvTime.Removed:
        MOVE.L    D2,D0                         ; the time from tmvNow to the time of the task
RmvTime.NotActive:
        SUB.L     tmvBackLog(A2),D0             ; less the time that the list is late
        BCC.S     RmvTime.GotRemaining
        MOVEQ     #0,D0                         ; its time is complete
RmvTime.GotRemaining:
        BSR.W     ThawTime
        MOVEA.L   D0,A1
        ; To microseconds: * 16000000 / 783360, with 27 bits after the point.
        BSR.S     MultAndMerge
        DC.L      $A36610BC,$F8000000           ; the constant, and the mask for the 5 bits
        ROL.L     #5,D0                         ; bits 27 to 31 of the low part are bits 0 to 4 of the result
        NEG.L     D0
        BMI.S     RmvTime.ConvertDone           ; it fits
        MOVE.L    A1,D0
        ; Too large: to milliseconds, * 16000 / 783360, as a part of $100000000.
        BSR.S     MultAndMerge
        DC.L      $053A8FE6,$00000000           ; the constant, and no mask
RmvTime.ConvertDone:
        MOVE.L    D0,tmCount(A0)
        MOVE.L    (SP)+,D3
        MOVEQ     #0,D1                         ; no flag bits for InsTime

;---------------------------------------------------------------------------------------------------
; InsTime                                                                                   $005F1E
;
; The trap _InsTime ($A058): prepares a task. The list has only tasks that wait, thus this trap does
; not put the task into the list: PrimeTime does. The trap _InsXTime ($A458) is the same with bit 10
; of the trap word: it sets tmExtendedBit.
;
; In:    A0.L  the task
;        D1.W  the trap word
; Out:   D0.L  0
; Uses:  D0, D1
; Apple: OS/TimeMgr/TimeMgr.a:347-355
;---------------------------------------------------------------------------------------------------
InsTime:
        MOVEQ     #$1F,D0                       ; without the 3 flag bits
        AND.B     qType(A0),D0
        ANDI.W    #$600,D1
        LSR.W     #4,D1                         ; bits 9 and 10 become bits 5 and 6 of the byte
        OR.B      D1,D0
        MOVE.B    D0,qType(A0)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MultAndMerge                                                                              $005F34
;
; Multiplies D0 by a constant, as a number with a binary point. The 8 bytes after the BSR are the
; constant and a mask. The product has 64 bits. The result is its high long, with those bits of the
; low long that the mask selects. The caller rotates the result to put them into their positions. If
; these positions are not free in the high long, the number is too large, and the result is all
; ones.
;
; Name:  Apple, TimeMgr.a:426
; In:    D0.L  the number
;        (SP).L  address of the constant and the mask, as the return address. The routine returns to
;                the instruction after them
; Out:   D0.L  the result
; Uses:  D0-D3, A2
; Apple: OS/TimeMgr/TimeMgr.a:358-451
;---------------------------------------------------------------------------------------------------
MultAndMerge:
        MOVEA.L   (SP)+,A2                      ; A2 = the constant
        MOVE.L    (A2)+,D1                      ; D1 = C:D, and D0 = A:B, with 16 bits each
        MOVE.L    D4,-(SP)
        MOVE.L    D1,D2
        MOVE.L    D1,D3
        MULU.W    D0,D1                         ; B * D
        SWAP      D1
        SWAP      D3
        MULU.W    D0,D3                         ; B * C
        SWAP      D0
        EXT.L     D0                            ; D0.W = A
        MOVE.W    D0,D4
        BEQ.S     MultAndMerge.ShortMul         ; A = 0: 2 products are sufficient
        MULU.W    D2,D4                         ; A * D
        SWAP      D2
        MULU.W    D2,D0                         ; A * C
        ADD.L     D4,D3
        CLR.W     D4
        ADDX.W    D4,D4                         ; the carry
MultAndMerge.ShortMul:
        ADD.W     D3,D1                         ; the 2 center products go into the center
        SWAP      D1                            ; D1 = the low long
        MOVE.W    D4,D3
        SWAP      D3
        ADDX.L    D3,D0                         ; D0 = the high long
        MOVE.L    (SP)+,D4
        MOVE.L    (A2)+,D2                      ; the mask
        BEQ.S     MultAndMerge.done             ; no bits of the low long
        AND.L     D2,D1                         ; the bits that the result gets
        ADD.L     D0,D2                         ; a carry if the positions are not free
        SUBX.L    D2,D2                         ; then D2 = -1
        OR.L      D2,D0
        OR.L      D1,D0
MultAndMerge.done:
        JMP       (A2)                          ; after the 2 constants

;---------------------------------------------------------------------------------------------------
; PrimeTime                                                                                 $005F76
;
; The trap _PrimeTime ($A05A): starts the time of a task. If the task waits for its time, it does
; not change. For a task of _InsXTime, the new time starts at the last time in tmWakeUp, not at
; tmvNow. Thus a task that starts again and again keeps an accurate frequency, also if its routine
; starts late. If the last time plus the new time is before tmvNow, the task is late. Then its time
; is 0, and tmvBackLog gets the difference.
;
; In:    A0.L  the task
;        D0.L  the time: milliseconds, or negative microseconds. The maximum is about 1 day
; Out:   D0.L  0
; Uses:  D0-D2, A1, A2
; Apple: OS/TimeMgr/TimeMgr.a:454-584. The later routine has more code at its start, against a large
;        tmvBackLog
;---------------------------------------------------------------------------------------------------
PrimeTime:
        MOVE.L    D3,-(SP)
        TST.L     D0
        BPL.S     PrimeTime.msec
        NEG.L     D0
        BSR.S     MultAndMerge
        DC.L      $0C88A47F,$00000000           ; microseconds: * 783360 / 16000000, as a part of $100000000
        BRA.S     PrimeTime.ConvertDone
PrimeTime.msec:
        BSR.S     MultAndMerge                  ; * 783360 / 16000, with 26 bits after the point
        DC.L      $C3D70A3E,$FC000000           ; the constant, and the mask for the 6 bits
        ROL.L     #6,D0
PrimeTime.ConvertDone:
        BSR.W     FreezeTime                    ; D0 = the time in units of 20.4 microseconds
        BSET      #tmActiveBit,qType(A0)
        BNE.S     PrimeTime.AlreadyActive       ; it waits for its time
        BTST      #tmExtendedBit,qType(A0)
        BEQ.S     PrimeTime.AddToActive         ; a task without tmWakeUp
        ; The task has the field tmWakeUp, the time when it must operate. 0 is for no time.
        MOVE.L    tmvNow(A2),D2
        MOVE.L    tmWakeUp(A0),D1
        BEQ.S     PrimeTime.SetNewWakeTime      ; the first time: start at tmvNow
        SUB.L     D2,D1
        BPL.S     PrimeTime.WakeInFuture        ; the last time is after tmvNow
        ADD.L     D1,D0
        BCS.S     PrimeTime.SetNewWakeTime      ; the last time + the new time is after tmvNow
        ; The new time is before tmvNow. D0 is negative.
        ADD.L     D0,D2
        BNE.S     PrimeTime.WakeupInPast        ; 0 is for no time, thus use 1
        MOVEQ     #1,D2
PrimeTime.WakeupInPast:
        MOVE.L    D2,tmWakeUp(A0)
        MOVE.L    D0,D1
        SUB.L     D0,tmvBackLog(A2)             ; the list is late by this time
        MOVEQ     #0,D0                         ; the task is the first one, with no time to wait
        LEA       (A2),A1
        MOVE.L    (A1),D2
        BEQ.S     PrimeTime.insert              ; the list is empty
        EXG       D2,A1
        SUB.L     D1,tmCount(A1)                ; the next task keeps its time
        EXG       D2,A1
        BRA.S     PrimeTime.insert
PrimeTime.WakeInFuture:
        ADD.L     D1,D0                         ; from tmvNow to the last time, and then the new time
PrimeTime.SetNewWakeTime:
        ADD.L     D0,D2
        BNE.S     PrimeTime.StoreWakeup         ; 0 is not permitted
        MOVEQ     #1,D2
PrimeTime.StoreWakeup:
        MOVE.L    D2,tmWakeUp(A0)
        ; Find the position in the list. D0 becomes the time after the task before it.
PrimeTime.AddToActive:
        ADD.L     tmvBackLog(A2),D0             ; the tasks that wait too long come first
        LEA       (A2),A1
PrimeTime.SearchLoop:
        MOVE.L    (A1),D2
        BEQ.S     PrimeTime.insert              ; the end of the list
        EXG       D2,A1
        MOVE.L    tmCount(A1),D1
        SUB.L     D1,D0
        BCC.S     PrimeTime.SearchLoop          ; the new task comes after this one
        ADD.L     D1,D0                         ; too far: one step back
        SUB.L     D0,D1                         ; the time from the new task to the next one
        MOVE.L    D1,tmCount(A1)
        EXG       D2,A1
PrimeTime.insert:
        MOVE.L    D2,(A0)
        MOVE.L    D0,tmCount(A0)
        MOVE.L    A0,(A1)
PrimeTime.AlreadyActive:
        BSR.W     ThawTime
        MOVE.L    (SP)+,D3
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; FreezeTime                                                                                $00601A
;
; Stops the use of timer 2, and corrects the list of tasks for the time since the last start of the
; timer. The interrupts go off, and the processor goes to full speed, because the slow speed makes
; the time of the next steps too long. The timer counts down, and continues through 0 to $FFFF:
; after that its value is a negative number.
;
; Name:  Apple, TimeMgr.a:931
; Out:   A2.L  the variables of the Time Manager
;        D3.L  for ThawTime: high word = the SR, low byte = the timer, as full units
; Uses:  D1-D3, A1, A2
; Apple: OS/TimeMgr/TimeMgr.a:931-1045
;---------------------------------------------------------------------------------------------------
FreezeTime:
        MOVE.W    SR,D3
        SWAP      D3
        MOVE.W    #$F0,D3                       ; the mask for full units of 16 ticks
        MOVEA.L   VIA,A1
        LEA       vT2CH(A1),A1
        MOVEA.L   TimeVars,A2
        ORI.W     #hiIntMask,SR
        TST.W     Clock16M
        ; Read the timer. It can change between its 2 bytes, thus read the high byte 2 times.
        MOVE.B    (A1),D2                       ; the high byte
        MOVEQ     #1<<ifT2,D1
        AND.B     vIFR-vT2CH(A1),D1             ; did the timer go through 0?
        NEG.L     D1                            ; then D1 = a negative number
        MOVE.B    D2,-(SP)                      ; a byte on the stack is the high byte of a word
        MOVE.W    (SP)+,D1
        MOVE.B    vT2C-vT2CH(A1),D1             ; the low byte. This read also clears the interrupt
        SUB.B     (A1),D2
        BEQ.S     FreezeTime.timeOK             ; the high byte did not change
        SUBX.L    D2,D2                         ; -1 if it went through 0 between the 2 reads
        OR.L      D2,D1
        MOVE.B    (A1),-(SP)                    ; read the 2 bytes again
        MOVE.W    (SP)+,D1
        MOVE.B    vT2C-vT2CH(A1),D1
FreezeTime.timeOK:
        MOVEQ     #$F,D2                        ; count a part of a unit as a full unit that is left
        ADD.L     D2,D1
        AND.B     D1,D3                         ; the low byte in full units
        ASR.L     #4,D1                         ; D1 = the units that are left, or a negative number
        SUB.L     D1,tmvNow(A2)                 ; ThawTime added the full time
        MOVE.L    (A2),D2
        BEQ.S     FreezeTime.UpdateBacklog      ; no task
        ; Give the time that is left back to the first task, and remove tmvBackLog.
        MOVEA.L   D2,A1
        MOVEQ     #0,D2
        SUB.L     tmvBackLog(A2),D1
        BPL.S     FreezeTime.early
        ADD.L     tmCount(A1),D1
        BCS.S     FreezeTime.UpdateHead         ; the task must wait
        SUB.L     D1,D2                         ; no: D2 = how late it is
        MOVEQ     #0,D1
FreezeTime.UpdateHead:
        MOVE.L    D1,tmCount(A1)
FreezeTime.UpdateBacklog:
        MOVE.L    D2,tmvBackLog(A2)
        RTS
FreezeTime.early:
        ADD.L     tmCount(A1),D1
        BRA.S     FreezeTime.UpdateHead

;---------------------------------------------------------------------------------------------------
; Timer2Int                                                                                 $00608E
;
; The interrupt of timer 2. If the time of the first task is complete, the routine removes the task
; from the list. Then it starts the timer for the next task, and calls the routine of this one. If
; there is more time to wait, because the timer cannot count more than 84 ms, it only starts the
; timer again.
;
; Name:  Apple, TimeMgr.a:611
; In:    the interrupt of the VIA
; Out:   to the routine of the task: A0 = the routine, A1 = the task
; Uses:  D0-D3, A0-A2, and what a Time Manager task changes. Lvl1VIAInt saves D0-D3 and A0-A3
; Apple: OS/TimeMgr/TimeMgr.a:585-630
;---------------------------------------------------------------------------------------------------
Timer2Int:
        BSR.S     FreezeTime
        MOVE.L    (A2),D0
        BEQ.S     ThawTime                      ; no task
        MOVEA.L   D0,A0
        TST.L     tmCount(A0)
        BNE.S     ThawTime                      ; its time is not here
        MOVE.L    (A0),(A2)                     ; the next task is the first one
        BCLR      #tmActiveBit,qType(A0)
        BSR.S     ThawTime
        MOVE.L    tmAddr(A0),D0
        BEQ.S     Timer2Int.NoHandler           ; the task only looks at tmActiveBit
        MOVEA.L   A0,A1
        MOVEA.L   D0,A0
        JMP       (A0)
Timer2Int.NoHandler:
        RTS

;---------------------------------------------------------------------------------------------------
; ThawTime                                                                                  $0060B4
;
; Starts timer 2 for the first task of the list, and gives the interrupts back. The timer has 16
; bits: the maximum is $FFF units, 84 ms. For a longer time, the remaining time stays in tmCount,
; and Timer2Int starts the timer again. Without a task, the timer also gets the maximum, for tmvNow.
; The routine subtracts the ticks since FreezeTime read the timer. Thus the time stays accurate.
;
; Name:  Apple, TimeMgr.a:651
; In:    A2.L  the variables of the Time Manager
;        D3.L  from FreezeTime
; Out:   the SR has the value from before FreezeTime
; Uses:  D1-D3, A1, A2
; Apple: OS/TimeMgr/TimeMgr.a:633-734
;---------------------------------------------------------------------------------------------------
ThawTime:
        MOVE.L    #$FFF,D2                      ; the maximum
        ADD.B     tmvAdjust(A2),D3              ; the ticks that the start of the timer uses
        MOVE.L    (A2),D1
        BEQ.S     ThawTime.StartTimer           ; no task
        MOVEA.L   D1,A1
        MOVE.L    tmCount(A1),D1
        SUB.L     tmvBackLog(A2),D1
        BCC.S     ThawTime.NoBackLog
        NEG.L     D1
        MOVE.L    D1,tmvBackLog(A2)             ; it continues to be late
        MOVEQ     #0,D1                         ; immediately
        BRA.S     ThawTime.FindMax
ThawTime.NoBackLog:
        CLR.L     tmvBackLog(A2)
ThawTime.FindMax:
        CMP.L     D2,D1
        BCC.S     ThawTime.useMax               ; the maximum
        MOVE.L    D1,D2
ThawTime.useMax:
        SUB.L     D2,D1                         ; the remaining time
        MOVE.L    D1,tmCount(A1)
ThawTime.StartTimer:
        MOVEA.L   VIA,A1
        LEA       vT2C(A1),A1
        MOVE.W    D3,D1                         ; the low byte of the timer, with the adjustment
ThawTime.retry:
        ADD.L     D2,tmvNow(A2)                 ; the time at the end of this period
        LSL.W     #4,D2                         ; to ticks
        LEA       vT2CH-vT2C(A1),A2
        SUB.B     (A1),D3                       ; how many ticks since FreezeTime?
        SUB.W     D3,D2                         ; the ticks for the timer
        BLS.S     ThawTime.Underflow            ; not one tick left
        ; The first write is only a protection. In some VIA chips, a write in the tick when the
        ; counter goes through 0 prevents the next interrupt (TimeMgr.a:685-692). The second write
        ; has the correct value.
        MOVE.B    D1,(A2)                       ; not 0
        MOVE.B    D2,(A1)                       ; the low byte
        MOVE.W    D2,-(SP)
        MOVE.B    (SP)+,(A2)                    ; the high byte: the timer starts
        MOVEA.L   PmgrBase,A2
        CMPI.B    #1,SaveSpeedo(A2)             ; was the processor in the idle state?
        BNE.S     ThawTime.RemainFast
        TST.W     Clock1M                       ; yes: slow again
ThawTime.RemainFast:
        SWAP      D3
        MOVE.W    D3,SR
        RTS
        ; The time is too short for the timer. Add 40 ticks and note that the list is late by that
        ; time.
ThawTime.Underflow:
        ADD.W     D2,D3
        SUB.B     D3,D1
        NEG.W     D2
        MOVEA.L   TimeVars,A2
        ADD.W     tmvRetry(A2),D2
        LSR.W     #4,D2
        ADD.L     D2,tmvBackLog(A2)
        MOVE.W    D1,D3
        BRA.S     ThawTime.retry

;---------------------------------------------------------------------------------------------------
; INITTIMEMGR                                                                               $00613A
;
; Starts the Time Manager. The routine also measures how many ticks a new start of timer 2 uses,
; because this is different for each processor speed. It starts timer 1 and timer 2 with the same
; high byte, starts timer 2 again with ThawTime, and compares them.
;
; Out:   TimeVars, the entry of timer 2 in Lvl1DT
; Uses:  none
; Apple: OS/TimeMgr/TimeMgr.a:1064-1151
;---------------------------------------------------------------------------------------------------
INITTIMEMGR:
        MOVEM.L   D0-D5/A0-A4,-(SP)
        MOVEQ     #tmvSize,D0
        _NewPtrSysClear
        MOVE.L    A0,TimeVars
        MOVEA.L   A0,A2
        MOVE.W    #8+2*16,tmvRetry(A2)          ; one half of a unit, and 2 units more
        LEA       Timer2Int(PC),A1              ; the interrupt of timer 2
        MOVE.L    A1,Lvl1DT+20
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVEA.L   VIA,A4
        LEA       vT2C(A4),A1
        LEA       vT1C(A4),A3
        LEA       vACR(A4),A4
        MOVEQ     #$A0-$100,D1                  ; bit 7 = set, bit 5 = timer 2
        MOVE.B    D1,vIER-vT2C(A1)
        MOVEQ     #-$21,D5                      ; bit 5 = 0: timer 2 counts time, not pulses
        AND.B     (A4),D5
        MOVEQ     #$3F,D0                       ; bits 6 and 7 = 0: timer 1 counts one time
        AND.B     D5,D0
        MOVE.B    D0,(A4)
        MOVEQ     #0,D3
        MOVE.W    SR,D3
        SWAP      D3                            ; the SR for ThawTime
        MOVE.B    D1,vT1CH-vT1C(A3)             ; start the 2 timers, one after the other
        MOVE.B    D1,vT2CH-vT2C(A1)
        MOVE.B    (A1),D0                       ; the difference before
        SUB.B     (A3),D0
        BSR.W     ThawTime                      ; it starts timer 2 again, with the maximum
        MOVE.B    (A1),D1                       ; the difference after
        SUB.B     (A3),D1
        SUB.B     D0,D1                         ; the ticks that ThawTime used
        SUBI.W    #-$10,D1                      ; one unit more
        MOVE.B    D1,tmvAdjust(A0)
        MOVE.B    D5,(A4)
        ST        vT2CH-vT2C(A1)                ; start timer 2 with the correct mode
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D0-D5/A0-A4
        RTS
