; TimerCode.s
; The timer of the Sound Manager
; $004FD6-$0050C0
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SndTimerInt has a fault.

;---------------------------------------------------------------------------------------------------
; TimerCode                                                                                 $004FD6
;
; Starts the clock of the Sound Manager. Timer 1 of VIA1 makes an interrupt each half millisecond,
; which is the time unit of the sound commands. The timer repeats without help from the software.
; Its interrupt goes to SndTimerInt.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime = 0
; Uses:  D1, A0
; Doc:   Inside Macintosh V, The Sound Manager: durations are in half milliseconds
;---------------------------------------------------------------------------------------------------
TimerCode:
        LEA       SndTimerInt(PC),A0
        MOVE.L    A0,Lvl1DT+24                  ; entry 6 of the table: timer 1 of VIA1
        MOVEA.L   SMGlobals,A0
        CLR.L     smTime(A0)
        MOVEA.L   VIA,A0
        MOVE.B    vACR(A0),D1
        ANDI.B    #$3F,D1                       ; keep the other bits
        ORI.B     #$40,D1                       ; bits 7 and 6 = 01: timer 1 repeats, and has no output on PB7
        MOVE.B    D1,vACR(A0)
        ; The latch gets $0188 = 392. At the 783.36 kHz of the VIA clock, 392 counts are about 0.5
        ; ms.
        MOVE.B    #$88,vT1C(A0)                 ; low byte of the latch
        MOVE.B    #1,vT1CH(A0)                  ; the high byte starts the timer
        MOVE.B    #$C0,vIER(A0)                 ; bit 7 = set: permit the interrupt of timer 1
        RTS

;---------------------------------------------------------------------------------------------------
; SndTimerInt                                                                               $00500E
;
; The interrupt routine of the Sound Manager clock, at level 1. It counts the half milliseconds, and
; calls OnTimeInterrupt when the alarm time comes.
;
; There is a fault: the routine always adds 1. If the interrupts are off for more than one period,
; the periods between do not count, and all waits become longer. The Portable reads the timer and
; adds the missed periods.
;
; Name:  ours
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime + 1. At the alarm time, OnTimeInterrupt sets smTime and smAlarm
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
SndTimerInt:
        MOVEA.L   VIA,A0
        MOVE.B    #$40,vIFR(A0)                 ; clear the interrupt flag of timer 1
        MOVEA.L   SMGlobals,A0
        MOVE.L    smTime(A0),D0
        ADDQ.L    #1,D0
        MOVE.L    D0,smTime(A0)
        MOVE.L    smAlarm(A0),D1
        BMI.S     SndTimerInt.exit              ; no alarm
        CMP.L     D0,D1
        BGT.S     SndTimerInt.exit              ; not yet
        MOVE.L    #-1,smAlarm(A0)               ; the alarm works once
        JSR       OnTimeInterrupt(PC)           ; send the commands that are due
SndTimerInt.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; StopSndTimer                                                                              $00503E
;
; Stops the interrupts of timer 1. It continues into InitTimer, and thus the next alarm
; starts the timer again.
;
; Name:  ours
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime = smAlarm = -1
; Uses:  A0
;---------------------------------------------------------------------------------------------------
StopSndTimer:
        MOVEA.L   VIA,A0
        MOVE.B    #$40,vIER(A0)                 ; bit 7 = 0: disable the interrupt of timer 1

;---------------------------------------------------------------------------------------------------
; InitTimer                                                                                 $005048
;
; Records that the timer is off and that no alarm waits. It does not touch the VIA.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime = smAlarm = -1
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitTimer:
        MOVEA.L   SMGlobals,A0
        MOVE.L    #-1,smAlarm(A0)               ; no alarm
        MOVE.L    #-1,smTime(A0)                ; the timer is off
        RTS

;---------------------------------------------------------------------------------------------------
; WriteMinTimer                                                                             $00505E
;
; Sets the alarm, but only if the new time comes before the alarm that waits now.
;
; In:    4(SP).L  the new alarm, in half milliseconds from the last ReadTimer. -1 = no alarm
; Out:   smAlarm is the earlier of the two times. If no alarm waits and the new time is negative,
;        the timer stops
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
WriteMinTimer:
        MOVEA.L   SMGlobals,A0
        MOVE.L    4(SP),D0
        MOVE.W    SR,-(SP)
        ; The two instructions set the interrupt level to 2, also if it was higher. This keeps the
        ; VIA1 and VIA2 interrupts out.
        ORI.W     #$700,SR
        ANDI.W    #$FAFF,SR
        CMP.L     smAlarm(A0),D0                ; without a sign, -1 is later than each time
        BLS.S     SetSndAlarm                   ; earlier or equal: set it. If the two are -1, this stops the timer
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; WriteTimer                                                                                $00507A
;
; Sets the alarm to a new time, and starts the timer if it is off. A negative time stops the timer.
; No code of this ROM calls the entry WriteTimer. WriteMinTimer uses its second part.
;
; In:    4(SP).L  the new alarm, in half milliseconds from the last ReadTimer. Negative = stop
; Out:   smAlarm
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
WriteTimer:
        MOVEA.L   SMGlobals,A0
        MOVE.L    4(SP),D0
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; interrupt level 2, as in WriteMinTimer
        ANDI.W    #$FAFF,SR
SetSndAlarm:
        TST.L     D0
        BPL.S     WriteTimer.set
        BSR.S     StopSndTimer                  ; negative: stop the timer
        BRA.S     WriteTimer.done
WriteTimer.set:
        MOVE.L    D0,smAlarm(A0)
        TST.L     smTime(A0)
        BPL.S     WriteTimer.done               ; the timer runs
        BSR.W     TimerCode
WriteTimer.done:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; ReadTimer                                                                                 $0050A6
;
; Gives the time since the last call, and starts the count again from 0.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   D0.L  half milliseconds since the last call. -1 = the timer was off
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
ReadTimer:
        MOVEA.L   SMGlobals,A0
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; interrupt level 2, as in WriteMinTimer
        ANDI.W    #$FAFF,SR
        MOVE.L    smTime(A0),D0
        CLR.L     smTime(A0)
        MOVE.W    (SP)+,SR
        RTS
