; OnTimeInterrupt.s
; Does the work of the Sound Manager at interrupt level
; $00F6FA-$00F806
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. OnTimeInterrupt has faults.

;---------------------------------------------------------------------------------------------------
; OnTimeInterrupt                                                                           $00F6FA
;
; Does the work of the Sound Manager at interrupt level. In each channel it sends a tickleCmd to the
; modifiers that wait no longer. Then it sends the next commands of the queue. At the end it sets
; the alarm to the first time at which a channel has more work.
;
; There are 2 faults. All times start at the last alarm, and not at the command. A channel can be
; free while a different channel or a modifier keeps the timer on. Its first waitCmd is then too
; short by the time since the last alarm. The time for a tickleCmd has the same fault if the
; wakeUpCmd or howOftenCmd comes from _SndDoImmediate.
;
; The second fault: the routine adds the period of a howOftenCmd to msCount, also if the modifier
; set msCount in this tickleCmd. The next tickleCmd then comes one period late.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smAlarm
; Uses:  D0-D2, A0, A1 and what a synthesizer, a modifier or a call-back routine changes
;---------------------------------------------------------------------------------------------------
OnTimeInterrupt:
        LINK.W    A6,#0
        MOVEM.L   D3/D6-D7/A3-A4,-(SP)
        JSR       ReadTimer(PC)
        MOVE.L    D0,D6                         ; D6 = half milliseconds since the last time
        MOVE.L    #$7FFFFFFF,D7                 ; D7 = the first next time, $7FFFFFFF = none
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A4                       ; smFirstChan
        BRA.W     OnTimeInterrupt.checkChannels
        ; The modifiers of the channel: count their time down.
OnTimeInterrupt.nextChan:
        MOVEA.L   firstMod(A4),A3
        BRA.S     OnTimeInterrupt.checkStub
OnTimeInterrupt.stub:
        TST.L     msCount(A3)
        BGT.S     OnTimeInterrupt.countDown
        TST.L     msEvery(A3)
        BLE.S     OnTimeInterrupt.nextStub      ; the modifier did not ask for a tickleCmd
OnTimeInterrupt.countDown:
        SUB.L     D6,msCount(A3)
        BRA.S     OnTimeInterrupt.checkCount
OnTimeInterrupt.tickle:
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        JSR       tickleModifier(PC)
        TST.L     msEvery(A3)
        ADDQ.L    #8,SP
        BLE.S     OnTimeInterrupt.clearCount    ; it was a wakeUpCmd: only one tickleCmd
        MOVE.L    msEvery(A3),D0
        ADD.L     D0,msCount(A3)                ; count from the planned time: the period is exact
        BRA.S     OnTimeInterrupt.checkCount
OnTimeInterrupt.clearCount:
        TST.L     msCount(A3)
        BGT.S     OnTimeInterrupt.minStub       ; a wakeUpCmd set a new time during the tickleCmd
        MOVEQ     #0,D0
        MOVE.L    D0,msCount(A3)
        BRA.S     OnTimeInterrupt.minStub
OnTimeInterrupt.checkCount:
        TST.L     msCount(A3)
        BLE.S     OnTimeInterrupt.tickle        ; the time ended: send a tickleCmd, and one for each more period that ended
OnTimeInterrupt.minStub:
        TST.L     msCount(A3)
        BLE.S     OnTimeInterrupt.nextStub
        CMP.L     msCount(A3),D7                ; D7 = the first alarm until now
        BGT.S     OnTimeInterrupt.stubFirst
        MOVE.L    D7,D0
        BRA.S     OnTimeInterrupt.setMinStub
OnTimeInterrupt.stubFirst:
        MOVE.L    msCount(A3),D0
OnTimeInterrupt.setMinStub:
        MOVE.L    D0,D7
OnTimeInterrupt.nextStub:
        MOVEA.L   msNext(A3),A3
OnTimeInterrupt.checkStub:
        MOVE.L    A3,D0
        BNE.S     OnTimeInterrupt.stub
        ; The commands of the channel: send them until one makes the channel wait.
        SUB.L     D6,sndWait(A4)
        BRA.S     OnTimeInterrupt.checkWait
OnTimeInterrupt.command:
        MOVE.L    A4,-(SP)
        JSR       processNextCommand(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     OnTimeInterrupt.checkWait     ; one command went out, try the next
        MOVE.L    A4,-(SP)
        JSR       sendEmptyCommand(PC)          ; the queue is empty
        ADDQ.L    #4,SP
        BRA.S     OnTimeInterrupt.minWait
OnTimeInterrupt.checkWait:
        TST.L     sndWait(A4)
        BGT.S     OnTimeInterrupt.minWait       ; the channel waits
        MOVEQ     #sfPause+sfSync,D0
        AND.W     sndFlags(A4),D0
        BEQ.S     OnTimeInterrupt.command       ; no pauseCmd and no syncCmd stops the channel
OnTimeInterrupt.minWait:
        TST.L     sndWait(A4)
        BLE.S     OnTimeInterrupt.clearWait
        CMP.L     sndWait(A4),D7                ; D7 = the first alarm until now
        BGT.S     OnTimeInterrupt.waitFirst
        MOVE.L    D7,D0
        BRA.S     OnTimeInterrupt.setMinWait
OnTimeInterrupt.waitFirst:
        MOVE.L    sndWait(A4),D0
OnTimeInterrupt.setMinWait:
        MOVE.L    D0,D7
        BRA.S     OnTimeInterrupt.toNext
OnTimeInterrupt.clearWait:
        MOVEQ     #0,D0
        MOVE.L    D0,sndWait(A4)                ; the next command starts from 0
OnTimeInterrupt.toNext:
        MOVEA.L   nextChan(A4),A4
OnTimeInterrupt.checkChannels:
        MOVE.L    A4,D0
        BNE.W     OnTimeInterrupt.nextChan
        ; With no more work, the -1 stops the timer. If a command set an alarm during this routine,
        ; that alarm stays.
        CMPI.L    #$7FFFFFFF,D7
        BNE.S     OnTimeInterrupt.setAlarm
        MOVEQ     #-1,D0
        MOVE.L    D0,-(SP)
        JSR       WriteMinTimer(PC)             ; no more work
        ADDQ.L    #4,SP
        BRA.S     OnTimeInterrupt.done
OnTimeInterrupt.setAlarm:
        MOVE.L    D7,-(SP)
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
OnTimeInterrupt.done:
        MOVEM.L   -$14(A6),D3/D6-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $8F,'OnTimeInterrupt'         ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
