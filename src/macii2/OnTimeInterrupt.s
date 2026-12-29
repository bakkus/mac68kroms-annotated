; OnTimeInterrupt.s
; Does the work of the Sound Manager at interrupt level
; $00565C-$005746
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. OnTimeInterrupt has faults.

;---------------------------------------------------------------------------------------------------
; OnTimeInterrupt                                                                           $00565C
;
; Does the work of the Sound Manager at interrupt level. In each channel it sends a tickleCmd to the
; modifiers that wait no longer. Then it sends the next commands of the queue. At the end it sets
; the alarm to the first time at which a channel has more work.
;
; There are 3 faults. All times start at the last alarm, and not at the command. A channel can be
; free while a different channel or a modifier keeps the timer on. Its first waitCmd is then too
; short by the time since the last alarm. The time for a tickleCmd has the same fault if the
; wakeUpCmd or howOftenCmd comes from _SndDoImmediate.
;
; The second fault: a modifier can answer the tickleCmd of a wakeUpCmd with a new wakeUpCmd. The
; routine then sets msCount to 0, and the new wakeUpCmd has no effect. The Portable has a test for
; this.
;
; The third fault: the routine adds the period of a howOftenCmd to msCount, also if the modifier
; set msCount in this tickleCmd. The next tickleCmd then comes one period late.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smAlarm
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
OnTimeInterrupt:
        MOVEM.L   D2-D3/A2-A3,-(SP)
        JSR       ReadTimer(PC)
        MOVE.L    D0,D3                         ; D3 = half milliseconds since the last time
        MOVE.L    #$7FFFFFFF,D2                 ; D2 = the first next time, $7FFFFFFF = none
        MOVEA.L   SMGlobals,A0
        MOVEA.L   (A0),A3                       ; the first channel
        BRA.W     OnTimeInterrupt.checkChannel
        ; The modifiers of the channel: count their time down.
OnTimeInterrupt.channel:
        MOVEA.L   firstMod(A3),A2
        BRA.W     OnTimeInterrupt.checkStub
OnTimeInterrupt.stub:
        TST.L     msCount(A2)
        BGT.W     OnTimeInterrupt.countDown
        TST.L     msEvery(A2)
        BLE.S     OnTimeInterrupt.nextStub      ; the modifier did not ask for a tickleCmd
OnTimeInterrupt.countDown:
        MOVE.L    D3,D0
        SUB.L     D0,msCount(A2)
        BRA.S     OnTimeInterrupt.checkCount
OnTimeInterrupt.tickle:
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       tickleModifier(PC)
        TST.L     msEvery(A2)
        ADDQ.L    #8,SP
        BLE.S     OnTimeInterrupt.clearCount    ; it was a wakeUpCmd: only one tickleCmd
        MOVE.L    msEvery(A2),D0
        ADD.L     D0,msCount(A2)                ; count from the planned time: the period is exact
        BRA.S     OnTimeInterrupt.checkCount
OnTimeInterrupt.clearCount:
        CLR.L     msCount(A2)
        BRA.S     OnTimeInterrupt.minStub
OnTimeInterrupt.checkCount:
        TST.L     msCount(A2)
        BLE.W     OnTimeInterrupt.tickle        ; the time is over: send a tickleCmd, and one for each more period that is over
OnTimeInterrupt.minStub:
        TST.L     msCount(A2)
        BLE.S     OnTimeInterrupt.nextStub
        CMP.L     msCount(A2),D2
        BGT.S     OnTimeInterrupt.setMinStub
        BRA.S     OnTimeInterrupt.nextStub
OnTimeInterrupt.setMinStub:
        MOVE.L    msCount(A2),D2                ; the first alarm until now
OnTimeInterrupt.nextStub:
        MOVEA.L   msNext(A2),A2
OnTimeInterrupt.checkStub:
        MOVE.L    A2,D0
        BNE.W     OnTimeInterrupt.stub
        ; The commands of the channel: send them until one makes the channel wait.
        MOVE.L    D3,D0
        SUB.L     D0,sndWait(A3)
        BRA.S     OnTimeInterrupt.checkWait
OnTimeInterrupt.command:
        MOVE.L    A3,-(SP)
        JSR       processNextCommand(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     OnTimeInterrupt.checkWait     ; one command went out, try the next
        MOVE.L    A3,-(SP)
        JSR       sendEmptyCommand(PC)          ; the queue is empty
        ADDQ.L    #4,SP
        BRA.S     OnTimeInterrupt.minWait
OnTimeInterrupt.checkWait:
        TST.L     sndWait(A3)
        BGT.S     OnTimeInterrupt.minWait       ; the channel waits
        MOVE.W    sndFlags(A3),D0
        EXT.L     D0
        MOVEQ     #sfPause+sfSync,D1
        AND.L     D1,D0
        BEQ.W     OnTimeInterrupt.command       ; no pauseCmd and no syncCmd stops the channel
OnTimeInterrupt.minWait:
        TST.L     sndWait(A3)
        BLE.S     OnTimeInterrupt.clearWait
        CMP.L     sndWait(A3),D2
        BGT.S     OnTimeInterrupt.setMinWait
        BRA.S     OnTimeInterrupt.toNext
OnTimeInterrupt.setMinWait:
        MOVE.L    sndWait(A3),D2                ; the first alarm until now
OnTimeInterrupt.toNext:
        BRA.S     OnTimeInterrupt.nextChannel
OnTimeInterrupt.clearWait:
        CLR.L     sndWait(A3)                   ; the next command starts from 0
OnTimeInterrupt.nextChannel:
        MOVEA.L   nextChan(A3),A3
OnTimeInterrupt.checkChannel:
        MOVE.L    A3,D0
        BNE.W     OnTimeInterrupt.channel
        ; With no more work, the -1 stops the timer. If a command set an alarm during this routine,
        ; that alarm stays.
        CMPI.L    #$7FFFFFFF,D2
        BNE.S     OnTimeInterrupt.setAlarm
        MOVE.L    #-1,-(SP)
        BRA.S     OnTimeInterrupt.write
OnTimeInterrupt.setAlarm:
        MOVE.L    D2,-(SP)
OnTimeInterrupt.write:
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
        MOVEM.L   (SP)+,D2-D3/A2-A3
        RTS
