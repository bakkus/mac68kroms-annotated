; IdleMind.s
; IdleMind of the Power Manager: starts sleep, and sets the idle speed (OS/PowerMgr/PowerMgr.a)
; $0157FE-$015902
;
; IdleMind is the last work of each _SystemTask. It looks at the battery and at the time since the
; last activity. Then it starts sleep, stops the internal hard disk, or sets the idle speed, if this
; is necessary. INITPMGRVARS.s makes the variables of the Power Manager, and
; POWERMNGR.s has its other routines.
;
; FAULTS. IdleMind has a fault.

;---------------------------------------------------------------------------------------------------
; IdleMind                                                                                  $0157FE
;
; Starts sleep, stops the internal hard disk, or sets the idle speed, by the battery and by the time
; since the last activity. SystemTask calls it at the end of each call. Thus this work stops while a
; program does not call SystemTask.
;
; The sequence is:
;  1. The last battery alert was for level 4, and BATWATCH counted more than 10 seconds after it:
;     sleep without a question.
;  2. The disk had no work for its time (HDTime): the routine in HDvector stops it.
;  3. No activity for the time to sleep (SleepTime): ask for sleep.
;  4. No activity for 15 seconds: go to the idle speed.
;
; The times are in units of 15 seconds. Steps 2 and 3 do not occur if the charger is connected and
; ChargeSleep in SleepFlags is 1.
;
; FAULT: the watch cursor does not prevent the idle speed. The branch after the test of MBState has
;        the wrong condition. The code sees activity only if the mouse button is down and the watch
;        cursor is on the screen at the same time. In a later source each of the two is enough
;        (PowerMgrPrimitives.a:2938-2942).
;
; Name:  Apple, PowerMgr.a:1801
; In:    PmgrBase  the variables of the Power Manager
; Out:   SaveSpeedo  1 = idle speed, $10 = full speed
;        LastAct   Ticks, after a call of _Sleep, or if the button is down with the watch cursor
; Uses:  none
; Apple: OS/PowerMgr/PowerMgr.a:1786-1847 and OS/IoPrimitives/PowerMgrPrimitives.a:2826-2964 (a
;        later version: it has a routine for each step, and more tests)
;---------------------------------------------------------------------------------------------------
IdleMind:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVEA.L   PmgrBase,A2                   ; A2 = the variables of the Power Manager for the full routine
        MOVE.B    #CPUSpeed16MHz,SaveSpeedo(A2)
        TST.W     Clock16M                      ; a read at this address gives the full speed
        ST        SysTaskFlag(A2)               ; BATWATCH does its work only after the first SystemTask
        ; Step 1. LastLevel is the level of the last battery alert, and 4 is the lowest one. After
        ; that alert, BATWATCH counts each second, also at the levels 0 to 3.
        CMPI.B    #4,LastLevel(A2)
        BNE.S     IdleMind.batteryOK            ; not so low
        CMPI.B    #SleepWait,Level4Cnt(A2)
        BLS.S     IdleMind.batteryOK            ; the user has more time to save the work
        MOVEQ     #6,D0                         ; sleep now: the sleep queue gets no question
        BRA.W     IdleMind.sleep
IdleMind.batteryOK:
        TST.B     TOdirtyFlag(A2)
        BNE.W     IdleMind.fullSpeed            ; BATWATCH must first read new times from the parameter RAM: only set full speed
        ; Step 2: the internal hard disk.
        MOVE.L    LastHd(A2),D0                 ; Ticks at its last work
        BEQ.S     IdleMind.sleepTest            ; 0: the disk does not turn
        BTST      #HasCharger,Charger(A2)
        BEQ.S     IdleMind.diskTime             ; on the battery
        BTST      #ChargeSleep,SleepFlags(A2)
        BNE.S     IdleMind.sleepTest            ; connected, and the user does not want sleep then
IdleMind.diskTime:
        MOVEQ     #0,D0
        MOVE.B    HDTime(A2),D0
        BNE.S     IdleMind.hdTOok
        MOVE.B    #DfltHDTime,D0                ; 0: use 4 minutes
IdleMind.hdTOok:
        MULU.W    #pram2ticks,D0                ; 15 seconds in ticks
        MOVE.L    Ticks,D1
        SUB.L     LastHd(A2),D1                 ; D1 = the time without work
        CMP.L     D0,D1
        BCS.S     IdleMind.sleepTest            ; not at this time
        TST.L     HDvector(A2)
        BEQ.S     IdleMind.sleepTest            ; no routine
        MOVEA.L   HDvector(A2),A0
        JSR       (A0)                          ; DoSpinDown: switches the power of the disk off
        ; Step 3: sleep.
IdleMind.sleepTest:
        MOVE.L    LastAct(A2),D0
        CMP.L     Ticks,D0
        BHI.S     IdleMind.fullSpeed            ; a time after this moment: only set full speed
        BTST      #HasCharger,Charger(A2)
        BEQ.S     IdleMind.OnBattery
        BTST      #ChargeSleep,SleepFlags(A2)
        BNE.S     IdleMind.idleTest             ; no sleep with the charger, but look at the idle speed
IdleMind.OnBattery:
        MOVEQ     #0,D0
        MOVE.B    SleepTime(A2),D0
        BNE.S     IdleMind.slpTOok
        MOVE.B    #DfltSlpTime,D0               ; 0: use 8 minutes
IdleMind.slpTOok:
        MULU.W    #pram2ticks,D0
        ADD.L     LastAct(A2),D0                ; D0 = the time to go to sleep
        CMP.L     Ticks,D0
        BCC.S     IdleMind.idleTest             ; not at this time
        MOVEQ     #1,D0                         ; a request: AppleTalk or an element of the sleep queue can refuse it
IdleMind.sleep:
        _Sleep                                  ; returns after the wake-up, or if there is no sleep
        MOVE.L    Ticks,D0
        MOVE.L    D0,LastAct(A2)                ; the time starts again. After a refusal, the next request comes after the full time
        BRA.S     IdleMind.fullSpeed
        ; Step 4: the idle speed.
IdleMind.idleTest:
        MOVE.L    Ticks,D0
        TST.B     MBState
        BNE.S     IdleMind.idleAllowed          ; the button is not down. FAULT: this jumps over the test of the watch cursor
        TST.B     watchCrsr(A2)
        BEQ.S     IdleMind.idleAllowed          ; not the watch cursor
        MOVE.L    D0,LastAct(A2)                ; button down and watch cursor: activity
        BRA.S     IdleMind.fullSpeed
IdleMind.idleAllowed:
        BTST      #IdleBit,SleepFlags(A2)
        BNE.S     IdleMind.fullSpeed            ; the user does not want the idle speed
        TST.B     IdleFlagCnt(A2)               ; _IdleState counts here
        BNE.S     IdleMind.fullSpeed            ; a program or a driver disabled it
        SUB.L     LastAct(A2),D0
        CMPI.L    #pram2ticks,D0                ; 15 seconds
        BCS.S     IdleMind.fullSpeed            ; less than this time without activity
        MOVE.B    #idlespeed,SaveSpeedo(A2)     ; an interrupt handler looks here for the speed to go back to
        TST.W     Clock1M                       ; a read at this address gives the slow speed
        BRA.S     IdleMind.CommonOut
IdleMind.fullSpeed:
        MOVE.B    #CPUSpeed16MHz,SaveSpeedo(A2)
        TST.W     Clock16M
IdleMind.CommonOut:
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS
