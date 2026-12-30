; TimerCode.s
; The timer of the Sound Manager
; $00ED70-$00EED6
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TimerCode                                                                                 $00ED70
;
; Starts the clock of the Sound Manager. Its time unit is a half millisecond, as in the sound
; commands. Timer 1 of the VIA makes the interrupt, and SndTimerInt handles it.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime = 0
; Uses:  D1, A0
; Doc:   Inside Macintosh V, The Sound Manager: durations are in half milliseconds
;---------------------------------------------------------------------------------------------------
TimerCode:
        LEA       SndTimerInt(PC),A0
        MOVE.L    A0,Lvl1DT+24                  ; entry 6 of the table: timer 1 of the VIA
        MOVEA.L   SMGlobHndl(PC),A0
        MOVEA.L   (A0),A0
        CLR.L     smTime(A0)
        MOVEA.L   VIA,A0
        MOVE.B    vACR(A0),D1
        ANDI.B    #$3F,D1                       ; keep the other bits
        ORI.B     #$40,D1                       ; bits 7 and 6 = 01: timer 1 repeats, and has no output on PB7
        MOVE.B    D1,vACR(A0)
        BRA.S     StartTimerHalfMs              ; load timer 1

;---------------------------------------------------------------------------------------------------
; StartTimer8ms                                                                             $00ED98
;
; Starts timer 1 for 16 half milliseconds. No code of this ROM calls it. The second entry,
; StartTimerHalfMs, is the end of TimerCode: it starts the timer for one half millisecond.
;
; In:    A0  the address of the VIA
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
StartTimer8ms:
        ; The first time is $1880 = 6272 counts, 16 * 392.
        MOVE.B    #$80,vT1C(A0)                 ; low byte
        MOVE.B    #$18,vT1CH(A0)                ; the high byte starts the timer
        BRA.S     StartTimer8ms.latch
StartTimerHalfMs:
        ; The first time is $0188 = 392 counts. At the 783.36 kHz of the VIA clock, this is 0.5 ms.
        MOVE.B    #$88,vT1C(A0)
        MOVE.B    #1,vT1CH(A0)
        ; The latch gets $FFFE. Thus the timer continues from $FFFE after its interrupt.
        ; SndTimerInt reads there how long the interrupt waited.
StartTimer8ms.latch:
        MOVE.B    #$FE,vT1L(A0)
        MOVE.B    #$FF,vT1LH(A0)
        MOVE.B    #$C0,vIER(A0)                 ; bit 7 = set: permit the interrupt of timer 1
        RTS

;---------------------------------------------------------------------------------------------------
; SndTimerInt                                                                               $00EDC6
;
; The interrupt routine of the Sound Manager clock, at level 1. It counts the half milliseconds
; since the last interrupt and starts the timer again. This includes the time that the interrupt
; waited. The routine of the Mac II adds only 1. The work continues in CountHalfMs.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime. At the alarm time, OnTimeInterrupt sets smTime and smAlarm
; Uses:  D0-D2, A0, A1 and what a synthesizer, a modifier or a call-back routine changes
; Name:  ours
;---------------------------------------------------------------------------------------------------
SndTimerInt:
        MOVEQ     #-1,D0                        ; the high word stays $FFFF, thus D0 is negative
        MOVEA.L   VIA,A0
        ; Read the 2 bytes of the counter. If the high byte changes between them, try again.
SndTimerInt.read:
        MOVE.B    vT1CH(A0),D0
        MOVE.B    vT1C(A0),D1                   ; the read also clears the interrupt flag of timer 1
        CMP.B     vT1CH(A0),D0
        BNE.S     SndTimerInt.read
        LSL.W     #8,D0
        OR.B      D1,D0                         ; D0 = the counter - $10000: the counts since the interrupt, negative
        BRA.S     CountHalfMs

;---------------------------------------------------------------------------------------------------
; Timer8msInt                                                                               $00EDE0
;
; The end of an interrupt routine for StartTimer8ms. It does the same as CountHalfMs, but the timer
; makes an interrupt after 16 half milliseconds. No code of this ROM calls it.
;
; In:    D0.L  the counts since the interrupt, negative
;        A0    the address of the VIA
; Out:   smTime. At the alarm time, OnTimeInterrupt sets smTime and smAlarm
; Uses:  D0-D2, A0, A1 and what a synthesizer, a modifier or a call-back routine changes
; Name:  ours
;---------------------------------------------------------------------------------------------------
Timer8msInt:
        MOVEQ     #$10,D1                       ; the time is 16 units
        CMPI.L    #-$1860,D0                    ; 16 * 390 counts
        BGT.S     Timer8msInt.next              ; less than one more period
        DIVS.W    #-$186,D0                     ; whole half milliseconds
        ADD.W     D0,D1                         ; add them to the time
        SWAP      D0                            ; the remainder, 0 or negative
Timer8msInt.next:
        ADDI.W    #$1860,D0                     ; the next interrupt comes at the end of the period
        BRA.S     Timer8msInt.load
CountHalfMs:
        ; CountHalfMs: D1 = the half milliseconds since the last interrupt. It is 1, and more if the
        ; interrupt waited 390 counts or more.
        MOVEQ     #1,D1
        CMPI.L    #-$186,D0                     ; $186 = 390 counts: one half millisecond
        BGT.S     Timer8msInt.nextHalf          ; the interrupt did not wait so long
        DIVS.W    #-$186,D0                     ; whole half milliseconds
        ADD.W     D0,D1
        SWAP      D0                            ; the remainder, 0 or negative
        ; The counts to the next interrupt: 390 less the counts that are over. The counts between
        ; the read and this write are not in the calculation.
Timer8msInt.nextHalf:
        ADDI.W    #$186,D0
Timer8msInt.load:
        MOVE.B    D0,vT1C(A0)                   ; low byte
        LSR.W     #8,D0
        MOVE.B    D0,vT1CH(A0)                  ; the high byte starts the timer
        MOVE.B    #$FE,vT1L(A0)                 ; the latch gets $FFFE again
        MOVE.B    #$FF,vT1LH(A0)
        MOVEA.L   SMGlobHndl(PC),A0
        MOVEA.L   (A0),A0
        MOVE.L    smTime(A0),D0
        ADD.L     D1,D0
        MOVE.L    D0,smTime(A0)
        MOVE.L    smAlarm(A0),D1
        BMI.S     Timer8msInt.exit              ; no alarm
        CMP.L     D0,D1
        BGT.S     Timer8msInt.exit              ; not yet
        MOVE.L    #-1,smAlarm(A0)               ; the alarm works once
        JSR       OnTimeInterrupt(PC)           ; send the commands that are due
Timer8msInt.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; StopSndTimer                                                                              $00EE4C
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
; InitTimer                                                                                 $00EE56
;
; Records that the timer is off and that no alarm waits. It does not touch the VIA.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   smTime = smAlarm = -1
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitTimer:
        MOVEA.L   SMGlobHndl(PC),A0
        MOVEA.L   (A0),A0
        MOVE.L    #-1,smAlarm(A0)               ; no alarm
        MOVE.L    #-1,smTime(A0)                ; the timer is off
        RTS

;---------------------------------------------------------------------------------------------------
; WriteMinTimer                                                                             $00EE6E
;
; Sets the alarm, but only if the new time comes before the alarm that waits now.
;
; In:    4(SP).L  the new alarm, in half milliseconds from the last ReadTimer. -1 = no alarm
; Out:   smAlarm is the first of the 2 times. If no alarm waits and the new time is negative, the
;        timer stops
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
WriteMinTimer:
        MOVEA.L   SMGlobHndl(PC),A0
        MOVEA.L   (A0),A0
        MOVE.L    4(SP),D0
        MOVE.W    SR,-(SP)
        ; The two instructions set the interrupt level to 2, also if it was higher. This keeps out
        ; the interrupts of the VIA, the serial chip and the sound chip.
        ORI.W     #$700,SR
        ANDI.W    #$FAFF,SR
        CMP.L     smAlarm(A0),D0                ; without a sign, -1 is later than each time
        BLS.S     SetSndAlarm                   ; before it or equal: set it. If both are -1, this stops the timer
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; WriteTimer                                                                                $00EE8C
;
; Sets the alarm to a new time, and starts the timer if it is off. A negative time stops the timer.
; No code of this ROM calls the entry WriteTimer. WriteMinTimer uses its second part, SetSndAlarm.
;
; In:    4(SP).L  the new alarm, in half milliseconds from the last ReadTimer. Negative = stop
; Out:   smAlarm
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
WriteTimer:
        MOVEA.L   SMGlobHndl(PC),A0
        MOVEA.L   (A0),A0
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
; ReadTimer                                                                                 $00EEBA
;
; Gives the time since the last call, and starts the count again from 0.
;
; In:    SMGlobals.L  the globals of the Sound Manager
; Out:   D0.L  half milliseconds since the last call. -1 = the timer was off
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
ReadTimer:
        MOVEA.L   SMGlobHndl(PC),A0
        MOVEA.L   (A0),A0
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; interrupt level 2, as in WriteMinTimer
        ANDI.W    #$FAFF,SR
        MOVE.L    smTime(A0),D0
        CLR.L     smTime(A0)
        MOVE.W    (SP)+,SR
        RTS
