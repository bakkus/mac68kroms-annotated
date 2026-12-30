; POWERMNGR.s
; Power Manager: the power chip, battery, idle, sleep and wake-up (OS/PowerMgr/PowerMgr.a)
; $004014-$004A18
;
; The Portable has a second processor, the power chip. It controls the power of the other chips. It
; also has the clock, the parameter RAM and the ADB, and the 68000 uses these only with commands to
; this chip. The module sends the commands, examines the battery, and starts and ends the sleep.
;
; THE TRAPS. Bits 9 and 10 of the trap word select the routine, in PMGROP and in GOTOSLEEP.
;
;     $A085 _PMgrOp         send one command to the power chip, and get its reply
;     $A285 _IdleUpdate     write Ticks into LastAct: a program or a device operates
;     $A485 _IdleState      prevent the idle state, permit it again, or give the speed
;     $A685 _SerialPower    power for a serial port or the modem
;     $A08A _Sleep          put the computer to sleep
;     $A28A _SleepQInstall  put an element into the queue for _Sleep
;     $A48A _SleepQRemove   remove it
;     $A05B _PowerOff       a _Sleep that ends with a new start of the computer
;
; THE HANDSHAKE. Port A of the VIA is a bus of 8 bits between the 2 processors. Port B has one line
; for each side: vPMreq from the 68000 and vPMack from the chip. A command is one byte, then the
; number of data bytes, then these bytes. If bit 3 of the command is 1, the chip sends a reply in
; the same form. _PMgrOp waits until the chip can accept a command, with the interrupts of the
; caller. After that, the interrupt levels 1 to 3 are off to the end of the command. Each wait has a
; limit and an error number. POWERMNGR and PMGRsend make the parameter block for the other routines
; of this module. The self-test has no traps, thus it has its own form of _PMgrOp, QUASIPWRMGR.
;
; THE INTERRUPT. The chip also interrupts the 68000, through the VIA. PMGRINT asks for the cause: a
; device of the ADB, the battery, or the environment. For the battery and the environment, it calls
; the routines in vBatInt and vEnvInt.
;
; THE VARIABLES. PmgrBase points to a block of 158 bytes, which INITPMGRVARS makes at the start.
; These are the fields that other modules or the text below use:
;
;     $00  SleepTime     the time before a SleepRequest, in units of 15 seconds. 0 = 8 minutes
;     $01  HDTime        the time before the internal hard disk stops, as SleepTime. 0 = 4 minutes
;     $02  SleepQHdr     the header of the queue for _Sleep
;     $0D  LastLevel     the level of the last alert, or -1 = good
;     $0E  SaveSpeedo    the speed of the 68000: 1 = idle, $10 = full
;     $0F  Charger       bit 0 = 1 with the charger
;     $10  SleepFlags    bit 0 = no idle state, bit 1 = no SleepRequest with the charger
;     $12  WakeVector    the address of the code that WAKEUP uses
;     $16  HDvector      the address of the routine that stops the disk
;     $1A  LastAct       the Ticks of the last _IdleUpdate
;     $1E  LastHd        the Ticks of the last work of the disk
;     $48  BatQ          the last 8 values of the power chip
;     $51  IdleFlagCnt   the number of calls that prevent the idle state
;     $60  SleepNetHook  a routine that _Sleep calls first
;
; THE REGULAR WORK. No single routine does all of it. IdleMind is in IdleMind.s.
;
;     BATWATCH   a VBL task, each second: the battery. It waits for the first _SystemTask
;     SNDWATCH   a VBL task, each 10 seconds: no sound since the last time, thus no power for it
;     IdleMind   at each _SystemTask: the disk, the _Sleep and the idle state
;
; THE BATTERY. GetLevel changes the average of 8 values into a level: -1 is good, 0 is between good
; and low, and 1 to 4 are low. If the level goes up to a new number from 1 to 4, BATWATCH sends a
; request to the Notification Manager. The ROM has no texts for these alerts: a System must write
; their addresses into the variables. BATWATCH counts the seconds after the alert for level 4. After
; more than 10 of them, IdleMind calls _Sleep with SleepNow.
;
; THE IDLE STATE. If the last _IdleUpdate was 15 seconds before or more, IdleMind makes the 68000
; slow. It writes 1 into SaveSpeedo and reads the address Clock1M. SleepFlags and IdleFlagCnt can
; prevent this. _IdleUpdate sets full speed again. The handlers of the interrupt levels 1 and 2
; operate at full speed, and then go back to the idle speed. Thus, after an _IdleUpdate in a
; handler, the full speed comes with the next IdleMind.
;
; HOW THE SLEEP STARTS. D0 has the type: SleepRequest (1), SleepDemand (2) or SleepNow (6). IdleMind
; uses SleepRequest after SleepTime. GOTOSLEEP does these steps:
;
;     1. call the routine in SleepNetHook
;     2. close AppleTalk, if port B is in use for it (CheckAppleTalk). This can stop the procedure
;     3. call the elements of the queue (DoQueue). They can prevent a SleepRequest only
;     4. put the registers of the VIA and the sound chip on the stack, and SP into the last long of
;        the screen RAM
;     5. send the command sleepReq, write 'SARA' into WarmStart, and wait until the power goes off
;
; FindStartupDevice, which looks for a startup disk, sends this command without the other steps.
;
; HOW THE SLEEP ENDS. The 68000 starts at the first instructions of the ROM. With 'SARA' in
; WarmStart, they go to WAKEUP. It gets SP back, and writes the registers of the VIA and the sound
; chip. Then it starts the SCSI chip, reads the clock and calls the queue. At its end it returns
; from the _Sleep. If WarmStart is 0, GOTOSLEEP does not write 'SARA', and the computer starts as
; new. POWEROFF does this.
;
; THE QUEUE. An element has qType 16 at offset 4 and the address of its routine at 6. The routine
; gets the element in A0 and a number in D0:
;
;     1  SleepRequest   the routine gives 0 in D0 if it agrees
;     2  SleepDemand    the computer stops now
;     3  SleepWakeUp    the computer operates again
;     4  SleepUnlock    an element did not agree
;     6  SleepNow       as 2
;
; The SCSI Manager and the floppy disk driver each have an element there. Each open serial port also
; has one.
;
; FAULTS. BATINT, BATWATCH, GetLevel, PMGROP, SendByte, GOTOSLEEP, WAKEUP, DoQueue, CheckAppleTalk
; and POWEROFF have faults.

;---------------------------------------------------------------------------------------------------
; POWERMNGR                                                                                 $004014
;
; Gets data from the power chip (PMGRrecv of Apple): the command has no data to send. It continues
; in PMGRsend.
;
; In:    D0.W  command
;        A0.L  address for the reply
; Out:   D0.W  0 or an error, and the condition codes for it
; Uses:  D0, D1
; Apple: PMGRrecv, OS/PowerMgr/PowerMgrPatches.a:140 gives this address
;---------------------------------------------------------------------------------------------------
POWERMNGR:
        MOVEQ     #0,D1

;---------------------------------------------------------------------------------------------------
; PMGRsend                                                                                  $004016
;
; Sends a command with data to the power chip. If the command has a reply, the reply goes into the
; same buffer. The routine makes the parameter block of _PMgrOp on the stack, from its last field to
; its first one.
;
; Name:  Apple, PowerMgrPatches.a:141
; In:    D0.W  command
;        D1.W  number of bytes to send
;        A0.L  address of the bytes, and also the address for the reply
; Out:   D0.W  0 or an error, and the condition codes for it
; Uses:  D0
;---------------------------------------------------------------------------------------------------
PMGRsend:
        MOVE.L    A0,-(SP)                      ; pmRBuffer
        MOVE.L    A0,-(SP)                      ; pmSBuffer
        MOVE.W    D1,-(SP)                      ; pmLength
        MOVE.W    D0,-(SP)                      ; pmCommand
        MOVEA.L   SP,A0
        _PMgrOp
        ; LEA and MOVEA do not change the condition codes. The caller gets the result of the trap in
        ; them.
        LEA       8(SP),SP
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; PMGRINT                                                                                   $00402A
;
; The interrupt of the power chip, from the input CB1 of the VIA. The routine asks the chip for the
; cause and calls the routine for it. If there is more than one cause, only the first one of this
; list gets its routine: data of the ADB, the battery, the environment.
;
; The commands to the chip read and write port B of the VIA. This also clears the interrupt flag of
; CB1.
;
; In:    A1.L  the VIA
; Out:   none
; Uses:  D0, D1, A0 and what the called routine changes: FDBShiftInt, or the routine in vBatInt or
;        vEnvInt
; Apple: OS/PowerMgr/PowerMgr.a:1479-1546 has the same work in a later form
;---------------------------------------------------------------------------------------------------
PMGRINT:
        SUBQ.W    #4,SP
        MOVEA.L   SP,A0
        MOVEQ     #readINT,D0
        BSR.S     POWERMNGR
        MOVE.B    (A0),D1                       ; the causes
        ADDQ.W    #4,SP
        TST.W     D0
        BNE.S     PMGRINT.done                  ; no answer from the chip
        BTST      #adbIntFlag,D1
        BNE.S     PMGRINT.adb
        BTST      #batIntFlag,D1
        BNE.S     PMGRINT.battery
        BTST      #envIntFlag,D1
        BNE.S     PMGRINT.environment
PMGRINT.done:
        RTS
        ; The entry of the ADB in the table for the VIA. The VIA has no interrupt for it.
PMGRINT.adb:
        MOVE.L    Lvl1DT+8,D0
        BEQ.S     PMGRINT.done
        MOVEA.L   D0,A0
        JMP       (A0)
PMGRINT.battery:
        MOVEA.L   PmgrBase,A0
        MOVE.L    vBatInt(A0),D0                ; BATINT
        BEQ.S     PMGRINT.done
        MOVEA.L   D0,A0
        JMP       (A0)
PMGRINT.environment:
        MOVEA.L   PmgrBase,A0
        MOVE.L    vEnvInt(A0),D0                ; ENVINT
        BEQ.S     PMGRINT.done
        MOVEA.L   D0,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ENVINT                                                                                    $004074
;
; The interrupt for the environment. The routine reads the state of the battery and does not use it.
; The command also ends the interrupt. No instruction of the power chip gives this cause.
;
; Out:   none
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
ENVINT:
        SUBQ.W    #4,SP
        MOVEA.L   SP,A0
        MOVEQ     #batteryRead,D0
        BSR.S     POWERMNGR
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; BATINT                                                                                    $004080
;
; The interrupt for the battery. It keeps the state of the battery and the charger. After a change
; of the charger, it makes BATWATCH read the times for sleep and for the disk again.
;
; Out:   Charger, and TOdirtyFlag = $FF if the charger came or went
; Uses:  D0, D1, A0, A2
;---------------------------------------------------------------------------------------------------
BATINT:
        MOVEA.L   PmgrBase,A2
        SUBQ.W    #4,SP
        MOVEA.L   SP,A0
        MOVEQ     #batteryRead,D0
        BSR.S     POWERMNGR
        ; The routine does not test the result. If the chip did not answer, this byte is from the
        ; stack.
        MOVE.B    (A0),Charger(A2)              ; the first byte of the reply
        ADDQ.W    #4,SP
        BTST      #ChrgState,Charger(A2)
        BEQ.S     BATINT.done                   ; no change of the charger
        ST        TOdirtyFlag(A2)
BATINT.done:
        RTS

;---------------------------------------------------------------------------------------------------
; BATWATCH                                                                                  $0040A0
;
; Looks at the battery each second, and shows an alert if it becomes low. It is a VBL task. GetLevel
; gives the level of the battery: -1 = good, 1 to 4 = low, 4 = the lowest. If the level goes up to a
; new number, the routine removes the alert and shows the one for the new level. At level 4 it also
; starts to count seconds. After more than 10 of them, SYSTEMTASK puts the computer to sleep
; (IdleMind). The count continues at the levels 0 to 3: only level -1 stops it. Before the first
; _SystemTask the routine does no work, because the Notification Manager cannot show an alert. If
; TOdirtyFlag is set, the routine also reads the times for sleep and for the disk again.
;
; Out:   LastLevel, Level4Cnt, and SleepTime, HDTime and SleepFlags if TOdirtyFlag was set
; Uses:  D0-D3, A0-A2
; Apple: OS/PowerMgr/PowerMgr.a:1306-1399 has the same work in a later form
;---------------------------------------------------------------------------------------------------
BATWATCH:
        MOVEA.L   PmgrBase,A2
        TST.B     SysTaskFlag(A2)
        BNE.S     BATWATCH.didsystask
        LEA       BatVBLTask(A2),A0
        MOVE.W    #BatFreq,vblCount(A0)         ; try again in 60 ticks
        RTS
BATWATCH.didsystask:
        BSR.W     GetLevel                      ; D0 = the level
        ; The code always goes to the branch: GetLevel does not end before the first byte of BatQ
        ; has a value.
        BNE.S     BATWATCH.valid
        MOVE.B    #$FF,LastLevel(A2)            ; never
        BRA.S     BATWATCH.BatWatchOut
BATWATCH.valid:
        TST.B     D0
        BPL.S     BATWATCH.positive             ; 0 to 4
        BSR.S     RemoveMsg                     ; -1: the battery is good, thus no alert
        MOVE.B    D0,LastLevel(A2)
        BRA.S     BATWATCH.BatWatchOut
BATWATCH.positive:
        BEQ.S     BATWATCH.lesser               ; 0: between good and low, no new alert
        TST.B     LastLevel(A2)
        BMI.S     BATWATCH.newmsg               ; it was good before
        CMP.B     LastLevel(A2),D0
        BLS.S     BATWATCH.lesser               ; not lower than before
BATWATCH.newmsg:
        BSR.S     RemoveMsg                     ; the previous alert
        BSR.S     InstallMsg
        CLR.B     Level4Cnt(A2)
        MOVE.B    D0,LastLevel(A2)
        BRA.S     BATWATCH.BatWatchOut
BATWATCH.lesser:
        CMPI.B    #4,LastLevel(A2)              ; was the last alert the one for level 4?
        BNE.S     BATWATCH.BatWatchOut
        ADDQ.B    #1,Level4Cnt(A2)              ; yes: one second more
BATWATCH.BatWatchOut:
        LEA       BatVBLTask(A2),A0
        MOVE.W    #BatFreq,vblCount(A0)
        ; New values in the parameter RAM? The start, BATINT and GetLevel set the flag.
        TST.B     TOdirtyFlag(A2)
        BEQ.S     BATWATCH.exit
        CLR.B     TOdirtyFlag(A2)
        ; This is an interrupt, and Scratch20 can be in use by a program. The 8 bytes replace its
        ; data there. A subsequent System uses the stack for them (PowerMgrPatches.a:46-48,
        ; 298-306).
        LEA       Scratch20,A0
        MOVE.L    #$80070,D0                    ; 8 bytes from address $70
        _ReadXPRam
        MOVE.B    7(A0),SleepFlags(A2)          ; byte $77
        MOVE.W    (A0),(A2)                     ; the bytes $70 and $71: SleepTime and HDTime
        _IdleUpdate                             ; count the time without activity from now
BATWATCH.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; RemoveMsg                                                                                 $004124
;
; Removes the alert for the low battery, if there is one.
;
; Name:  Apple, PowerMgr.a:1415
; In:    A2.L  the variables at PmgrBase
; Out:   none
; Uses:  A0
; Apple: OS/PowerMgr/PowerMgr.a:1415-1427
;---------------------------------------------------------------------------------------------------
RemoveMsg:
        TST.B     lpMSGvalid(A2)
        BEQ.S     RemoveMsg.nomsg               ; no alert
        MOVE.L    D0,-(SP)
        LEA       BNmQEntry(A2),A0
        _NMRemove
        MOVE.L    (SP)+,D0
        CLR.B     lpMSGvalid(A2)
RemoveMsg.nomsg:
        RTS

;---------------------------------------------------------------------------------------------------
; InstallMsg                                                                                $00413A
;
; Shows the alert for a low battery, with the Notification Manager: an icon, the system beep and a
; text. Each of the 4 levels has its own address for a text. No instruction of this ROM writes these
; 4 addresses or the handle of the icon: they are 0 until a System writes them. Without them there
; is only the beep.
;
; Name:  Apple, PowerMgr.a:1443
; In:    D0.W  the level, 1 to 4
;        A2.L  the variables at PmgrBase
; Out:   lpMSGvalid = $FF
; Uses:  D2, A0, A1
; Apple: OS/PowerMgr/PowerMgr.a:1443-1462
;---------------------------------------------------------------------------------------------------
InstallMsg:
        MOVE.L    D0,-(SP)
        LEA       BNmQEntry(A2),A0
        MOVE.W    #nmType,qType(A0)
        MOVEQ     #-1,D2
        MOVE.L    D2,nmSound(A0)                ; -1: the system beep
        MOVEQ     #0,D2
        MOVE.W    D2,nmMark(A0)                 ; no mark in the menu
        ; The routine for the reply is only an RTS. The element stays in the queue until RemoveMsg.
        LEA       InstallMsg.nmproc(PC),A1
        MOVE.L    A1,nmResp(A0)
        MOVE.L    lpSICNHndl(A2),nmIcon(A0)
        MOVE.W    D0,D2                         ; the text for the level: lpSTR0Ptr for level 1
        SUBQ.W    #1,D2
        LSL.W     #2,D2
        MOVE.L    lpSTR0Ptr(A2,D2.W),nmStr(A0)
        _NMInstall
        MOVE.L    (SP)+,D0
        ST        lpMSGvalid(A2)
InstallMsg.nmproc:
        RTS                                     ; the routine for nmResp

;---------------------------------------------------------------------------------------------------
; GetLevel                                                                                  $004176
;
; Reads the battery and changes its voltage into a level. The level comes from the average of the
; last 8 values. The limits come from the voltage for the warning (LowWarn) and the lowest voltage
; (Cutoff), and divide the space between them into 4 equal parts. With the values that the start
; writes into the parameter RAM, the levels are:
;      -1   above 5.98 V                  2   to 5.86 V
;       0   to 5.98 V                     3   to 5.82 V
;       1   to 5.90 V, LowWarn            4   to 5.78 V. Cutoff is 5.74 V
;
; A value of the chip is (volts - 5.12) * 100. Below Cutoff, the power chip can stop the 68000
; without a command, if it does not find external power. The routines in the queue of _Sleep do not
; get a call then.
;
; Name:  Apple, PowerMgrPatches.a:136
; In:    A2.L  the variables at PmgrBase
; Out:   D0.L  the level, -1 to 4
;        the condition code NE, always. For BATWATCH, EQ is 'no level'
;        BatAvg, Charger, and TOdirtyFlag = $FF if the charger came or went
; Uses:  D0-D3, A0
; Doc:   Inside Macintosh VI, The Power Manager (the voltage)
;---------------------------------------------------------------------------------------------------
GetLevel:
        SUBQ.W    #4,SP
        MOVEA.L   SP,A0
        MOVEQ     #batteryNow,D0
        BSR.W     POWERMNGR
        MOVEQ     #0,D3
        MOVE.B    (A0)+,Charger(A2)             ; the state
        MOVE.B    (A0),D3                       ; the voltage
        ADDQ.W    #4,SP
        BTST      #ChrgState,Charger(A2)
        BEQ.S     GetLevel.noChange
        ST        TOdirtyFlag(A2)               ; the charger came or went
        ; Put the value into the ring of 8 bytes.
GetLevel.noChange:
        SUBQ.B    #1,BatQIndex(A2)
        BPL.S     GetLevel.put
        MOVE.B    #7,BatQIndex(A2)              ; start again at the end of the ring
GetLevel.put:
        MOVEQ     #0,D0
        MOVE.B    BatQIndex(A2),D0
        MOVE.B    D3,BatQ(A2,D0.W)
        ; The first place of the ring gets its value last. While it is 0, read the battery again:
        ; thus the first call, and the first one after a wake-up, read 8 values. The loop does not
        ; end if the chip gives 0 as the value for this place each time.
        TST.B     BatQ(A2)
        BEQ.S     GetLevel
        ; The sum of the 8 values, divided by 2, is 4 times the average.
        MOVEQ     #0,D3
        MOVE.B    BatQ(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+1(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+2(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+3(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+4(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+5(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+6(A2),D0
        ADD.W     D0,D3
        MOVE.B    BatQ+7(A2),D0
        ADD.W     D0,D3
        LSR.W     #1,D3                         ; D3 = 4 * the average
        ; D1 is a limit * 4. It goes up by the difference LowWarn - Cutoff, which is thus one
        ; quarter of it.
        MOVEQ     #0,D2
        MOVE.B    LowWarn(A2),D2
        MOVEQ     #0,D1
        MOVE.B    Cutoff(A2),D1
        SUB.W     D1,D2                         ; D2 = the difference
        ASL.W     #2,D1
        MOVEQ     #4,D0                         ; level 4: the first quarter above Cutoff
        ADD.W     D2,D1
        CMP.W     D1,D3
        BLS.S     GetLevel.foundlevel
        MOVEQ     #3,D0                         ; level 3
        ADD.W     D2,D1
        CMP.W     D1,D3
        BLS.S     GetLevel.foundlevel
        MOVEQ     #2,D0                         ; level 2
        ADD.W     D2,D1
        CMP.W     D1,D3
        BLS.S     GetLevel.foundlevel
        MOVEQ     #1,D0                         ; level 1: to LowWarn
        ADD.W     D2,D1
        CMP.W     D1,D3
        BLS.S     GetLevel.foundlevel
        MOVEQ     #0,D0                         ; level 0: 2 quarters above LowWarn
        ADD.W     D2,D1
        ADD.W     D2,D1
        CMP.W     D1,D3
        BLS.S     GetLevel.foundlevel
        MOVEQ     #-1,D0                        ; the battery is good
GetLevel.foundlevel:
        LSR.W     #2,D3                         ; the average
        MOVE.B    D3,BatAvg(A2)
        TST.B     BatQ(A2)                      ; not 0
        RTS

;---------------------------------------------------------------------------------------------------
; SNDWATCH                                                                                  $00422E
;
; Sets the power of the sound circuit to off after 10 seconds without sound. It is a VBL task, each
; 600 ticks. The power chip has a latch that keeps an access to the sound chip. If the latch is 1,
; the routine clears it. The power stays on, or goes on if it was off. If not, there was no sound
; since the last look.
;
; Out:   none
; Uses:  D0-D2, A0, A2
; Doc:   Developer Note of the Macintosh Portable, 4.4
;---------------------------------------------------------------------------------------------------
SNDWATCH:
        MOVEA.L   PmgrBase,A2                   ; the variables of the Power Manager
        LEA       SwVBLTask(A2),A0
        MOVE.W    #SndWFreq,vblCount(A0)
        SUBQ.W    #4,SP
        MOVEA.L   SP,A0
        MOVE.W    #soundRead,D0
        BSR.W     POWERMNGR
        MOVE.B    (A0),D2                       ; bit 0 = the power, bit 1 = the latch
        BEQ.S     SNDWATCH.noSound              ; no power, and no access to the sound chip: end
        BTST      #1,D2                         ; was there sound?
        BNE.S     SNDWATCH.sndActive
        CLR.B     (A0)                          ; soundOff: no sound, the power goes off
        MOVEQ     #1,D1
        MOVE.W    #soundSet,D0
        BSR.W     PMGRsend
        BRA.S     SNDWATCH.noSound
SNDWATCH.sndActive:
        MOVE.B    #sndOnClrLtch,(A0)            ; the power goes on or stays on, and the latch goes to 0
        MOVEQ     #1,D1
        MOVE.W    #soundSet,D0
        BSR.W     PMGRsend
        _IdleUpdate                             ; sound is activity: no idle state
SNDWATCH.noSound:
        ADDQ.W    #4,SP                         ; also after the sound power changes
        RTS

;---------------------------------------------------------------------------------------------------
; PMGROP                                                                                    $004274
;
; This is 4 traps of the Power Manager. Bits 9 and 10 of the trap word select one of them. _PMgrOp
; ($A085) sends a command to the power chip and gets its reply. _IdleUpdate ($A285) sets the time of
; the last activity to now. _IdleState ($A485) lets the idle state occur, prevents it, or gives the
; speed. _SerialPower ($A685) switches the power for a serial port or the modem.
;
; The handshake with the power chip. Port A of the VIA is an 8-bit bus between the 2 processors.
; Port B has 2 lines for it, and 0 is the active state: vPMreq from the 68000, vPMack from the chip.
; To send a byte: put it on the bus, make vPMreq 0, wait for vPMack = 0, make vPMreq 1, wait for
; vPMack = 1. To receive a byte: wait for vPMack = 0, because the byte is on the bus then. Make
; vPMreq 0 and read the byte. Wait for vPMack = 1, and make vPMreq 1. Each wait has a limit, and
; each limit has an error. _PMgrOp sends the command, the number of data bytes, and these bytes. If
; bit 3 of the command is 1, the chip sends back a byte, the number of data bytes, and these bytes.
;
; In:    D1.W  the trap word
;        _PMgrOp: A0.L  the parameter block:
;          0 pmCommand (word)      the command
;          2 pmLength (word)       how many bytes to send
;          4 pmSBuffer (long)      address of these bytes
;          8 pmRBuffer (long)      address for the reply. There is no limit for its length
;        _IdleState: D0.L  above 0 = no idle state, 0 = let it occur again, below 0 = give the speed
;        _SerialPower: D0.B  bit 7 = power off, bit 2 = port A (the modem port), bit 0 = ignore the
;                            modem
; Out:   _PMgrOp: D0.L  0 or an error, pmBusyErr to pmRecvEndErr. For a command with a reply, the
;          low byte of pmCommand has the first byte of the reply, and pmLength has the number of
;          data bytes
;        _IdleUpdate: D0.L  LastAct
;        _IdleState: D0.L  the speed (1 = idle, $10 = full), or the number of calls that prevent the
;                          idle state
;        _SerialPower: D0.L  0, also after an error of the chip
; Uses:  _PMgrOp: D0
;        _IdleUpdate: D0, A1
;        _IdleState: D0, D1, A1
;        _SerialPower: D0-D4, A0, A1. The trap gives D1, D2, A0 and A1 back. D3 and D4 stay changed
; Doc:   Inside Macintosh VI, The Power Manager
;---------------------------------------------------------------------------------------------------
PMGROP:
        ANDI.W    #$600,D1
        BEQ.W     PMGROP.PMgrTrap               ; $A085
        CMPI.W    #$400,D1
        BEQ.S     PMGROP.idleState              ; $A485
        BCS.S     PMGROP.idleUpdate             ; $A285
        BRA.S     PMGROP.serialPower            ; $A685
        ; _IdleState. IdleFlagCnt counts the calls that prevent the idle state.
PMGROP.idleState:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVE.L    D0,D1
        MOVEA.L   PmgrBase,A1
        MOVEQ     #0,D0
        TST.L     D1
        BPL.S     PMGROP.notSpeed
        MOVE.B    SaveSpeedo(A1),D0             ; below 0: the speed
        MOVE.W    (SP)+,SR
        RTS
PMGROP.notSpeed:
        BNE.S     PMGROP.prevent                ; above 0
        SUBQ.B    #1,IdleFlagCnt(A1)            ; 0: one call less
        BPL.S     PMGROP.count
        CLR.B     IdleFlagCnt(A1)               ; not below 0
        BRA.S     PMGROP.count
PMGROP.prevent:
        ADDQ.B    #1,IdleFlagCnt(A1)
PMGROP.count:
        MOVE.B    IdleFlagCnt(A1),D0
        MOVE.W    (SP)+,SR
        RTS
        ; _IdleUpdate. The computer is in use: full speed, and the 15 seconds before the idle state
        ; start again.
PMGROP.idleUpdate:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        TST.W     Clock16M
        MOVEA.L   PmgrBase,A1
        MOVE.L    LastAct(A1),D0
        CMP.L     Ticks,D0
        BHI.S     PMGROP.full                   ; the time is after the present time: keep it
        MOVE.L    Ticks,LastAct(A1)
PMGROP.full:
        MOVE.B    #$10,SaveSpeedo(A1)
        MOVE.L    LastAct(A1),D0
        MOVE.W    (SP)+,SR
        RTS
        ; _SerialPower. A port has the usual connector or the modem in the machine. The connector
        ; needs the clock of the SCC, -5 V and the driver chips. The modem needs the clock of the
        ; SCC, -5 V and its power.
PMGROP.serialPower:
        BCLR      #SerialOff,D0
        BNE.W     PMGROP.powerOff
        MOVE.W    D0,D1                         ; D1 = the port and the modem bit
        MOVEQ     #0,D2                         ; the bits of the power command
        MOVEQ     #0,D3
        MOVEQ     #0,D4
        LEA       -pmBlkSize(SP),SP
        LEA       pmData(SP),A0
        MOVE.L    A0,pmRBuffer(SP)
        MOVE.L    A0,pmSBuffer(SP)
        BCLR      #BypassModem,D1
        BNE.S     PMGROP.connector              ; the caller wants no modem
        ; Step 1. Is there a modem, does the user want it, and is it for this port?
        MOVE.W    #modemRead,(SP)
        CLR.W     pmLength(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        MOVE.B    pmData(A0),D3                 ; its state
        BTST      #ModemInstalled,D3
        BEQ.S     PMGROP.connector
        ; The byte replaces the command in the block, because A0 has its address. The next command
        ; writes the field again.
        MOVE.L    #$10077,D0                    ; 1 byte: the flags at address $77
        _ReadXPRam
        BTST      #UseIntrnlModem,(A0)          ; 1 = do not use the modem
        BNE.S     PMGROP.connector
        MOVE.B    D3,D0
        ANDI.B    #1<<ModemAorB,D0              ; the port of the modem
        LSL.B     #1,D0                         ; as bit 2, the bit of a port in D0
        CMP.B     D0,D1
        BEQ.S     PMGROP.power                  ; the modem has this port
PMGROP.connector:
        ORI.B     #serOn,D2                     ; the driver chips
        MOVEQ     #0,D3                         ; no modem
PMGROP.power:
        ORI.B     #$C2,D2                       ; on: the clock of the SCC and -5 V
        MOVE.W    #powerCntl,(SP)
        MOVE.W    #1,pmLength(SP)
        MOVE.B    D2,pmData(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        TST.B     D3
        BEQ.S     PMGROP.doneOn                 ; no modem
        ; The modem gets its power after 8 ticks. _Delay also sets the SR to $2000: all interrupts
        ; are on.
        MOVEQ     #8,D0
        MOVEA.L   D0,A0
        _Delay
        MOVE.B    #modemOn,pmData(SP)
        MOVE.W    #1,pmLength(SP)
        MOVE.W    #powerCntl,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
PMGROP.doneOn:
        LEA       pmBlkSize(SP),SP
        MOVEQ     #0,D0                         ; no error, also if the chip did not answer
        RTS
        ; Power off. The other port and the modem can keep some of the power on.
PMGROP.powerOff:
        ANDI.W    #1<<PortAorB,D0
        MOVE.W    D0,D1                         ; D1 = 4 for port A, 0 for port B
        MOVEQ     #0,D2                         ; no power bits
        LEA       -pmBlkSize(SP),SP
        LEA       pmData(SP),A0
        MOVE.L    A0,pmRBuffer(SP)
        MOVE.L    A0,pmSBuffer(SP)
        MOVE.W    #modemRead,(SP)
        CLR.W     pmLength(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        MOVE.B    pmData(A0),D3                 ; the state of the modem
        LEA       PortAUse,A1
        TST.B     D1
        BEQ.S     PMGROP.otherPort
        TST.B     (A1)+                         ; port A: go to PortBUse
PMGROP.otherPort:
        TST.B     (A1)                          ; the use of the other port
        BMI.S     PMGROP.bothFree               ; negative: it is free
        BTST      #ModemPwr,D3
        BEQ.S     PMGROP.doneOff                ; the modem is off, thus the other port uses the SCC and the driver chips: all stays on
        ANDI.B    #1<<ModemAorB,D3
        LSL.B     #1,D3
        CMP.B     D3,D1
        BEQ.S     PMGROP.modemOff               ; the modem has this port: only the modem goes off
        MOVE.B    #serOff,D2                    ; the modem has the other port: only the driver chips go off
        BRA.S     PMGROP.sendOff
PMGROP.bothFree:
        MOVE.B    #sccOff+serOff+minus5Off,D2
        MOVE.B    pmData(A0),D3
        BTST      #ModemPwr,D3
        BEQ.S     PMGROP.sendOff                ; the modem has no power
PMGROP.modemOff:
        MOVE.B    #modemOff,pmData(SP)
        MOVE.W    #1,pmLength(SP)
        MOVE.W    #powerCntl,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        TST.B     D2
        BEQ.S     PMGROP.doneOff                ; no more to do
        MOVEQ     #$21,D0                       ; 33 ticks after the modem, also with all interrupts on
        MOVEA.L   D0,A0
        _Delay
PMGROP.sendOff:
        TST.B     D2
        BEQ.S     PMGROP.doneOff
        MOVE.B    D2,pmData(SP)
        MOVE.W    #1,pmLength(SP)
        MOVE.W    #powerCntl,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
PMGROP.doneOff:
        LEA       pmBlkSize(SP),SP
        MOVEQ     #0,D0
        RTS
        ; _PMgrOp. Step 1: stop the interrupt of the chip, and go to full speed.
PMGROP.PMgrTrap:
        MOVEM.L   D1-D4/A0-A2,-(SP)
        MOVE.W    SR,-(SP)                      ; 2(SP) from $00442E on
        MOVEA.L   VIA,A1
        MOVE.B    vIER(A1),D4
        ANDI.B    #1<<ifCB1,D4                  ; was the interrupt of the chip on?
        MOVE.B    #1<<ifCB1,vIER(A1)            ; off
        SUBQ.L    #2,SP                         ; a word for the speed
        MOVEA.L   PmgrBase,A2                   ; -1: before $00032A the Power Manager has no variables
        CMPA.W    #-1,A2
        BEQ.S     PMGROP.speed
        MOVE.B    SaveSpeedo(A2),D3
        MOVE.W    D3,(SP)
        MOVE.B    #$10,SaveSpeedo(A2)           ; full, for the interrupts
PMGROP.speed:
        TST.W     Clock16M
        MOVE.B    #$FF,vDIRA(A1)                ; port A is an output
        ; The high word of D2 must keep the byte on port A. But the MOVEQ at $004494 also clears the
        ; high word.
        ; Thus $004520 usually writes 0. This has no known effect, because port A is only the bus to
        ; the chip.
        MOVE.B    vBufA(A1),D2
        SWAP      D2
        MOVEQ     #7,D3                         ; 8 times
        ; Step 2: wait until the chip can accept a byte: vPMack = 1 and $FF on the bus. The minimum
        ;         time is 4 ms, and the interrupts of the caller are possible.
PMGROP.CmdRetry:
        CLR.B     vDIRA(A1)                     ; port A is an input
        MOVE.W    2(SP),SR                      ; the SR of the caller
        MOVE.W    TimeSCSIDBHc,D2               ; the number of loops in 1 ms
        LSL.W     #2,D2
PMGROP.waitReady:
        BTST      #vPMack,(A1)
        BEQ.S     PMGROP.busy
        MOVE.B    vBufA(A1),D0
        CMPI.B    #$FF,D0
        BEQ.S     PMGROP.ready
PMGROP.busy:
        DBF       D2,PMGROP.waitReady
        MOVE.L    #pmBusyErr,D0
        BRA.W     PMGROP.PMgrOpExit
        ; Step 3: send the command. From here to the end, no interrupt of the levels 1 to 3 is
        ;         possible. Thus the serial ports also wait.
PMGROP.ready:
        ORI.W     #hiIntMask,SR
        TST.W     Clock16M
        LEA       1(A0),A2                      ; the low byte of pmCommand
        MOVEQ     #$40,D2                       ; the limit: 65 loops
        BSR.W     SendByte
        BEQ.S     PMGROP.SendCount
        MOVEQ     #$40,D2                       ; the chip did not accept it
PMGROP.spin:
        MOVE.W    2(SP),SR                      ; a short time with interrupts, and try again
        DBF       D2,PMGROP.spin
        DBF       D3,PMGROP.CmdRetry
        BRA.S     PMGROP.PMgrOpExit             ; 8 times: the error of the last one
        ; Step 4: send the number of bytes, and the bytes.
PMGROP.SendCount:
        MOVEQ     #0,D1
        LEA       pmLength+1(A0),A2
        MOVE.B    (A2),D1
        BSR.W     SendDataByte
        BNE.S     PMGROP.PMgrOpExit
        SUBQ.W    #1,D1
        BMI.S     PMGROP.reply                  ; no data
        MOVEA.L   pmSBuffer(A0),A2
PMGROP.SendData:
        BSR.W     SendDataByte
        BNE.S     PMGROP.PMgrOpExit
        DBF       D1,PMGROP.SendData
        ; Step 5: the reply, if the command has one.
PMGROP.reply:
        MOVE.B    pmCommand+1(A0),D0
        BTST      #3,D0                         ; bit 3 = 1: a command that reads
        BEQ.S     PMGROP.good
        MOVEA.L   A0,A2
        ADDQ.L    #1,A2                         ; the low byte of pmCommand
        MOVE.W    TimeSCSIDBHc,D2               ; the minimum is 1 ms
PMGROP.waitReply:
        BTST      #vPMack,(A1)
        BEQ.S     PMGROP.receive                ; the chip starts
        DBF       D2,PMGROP.waitReply
        MOVE.L    #pmReplyTOErr,D0
        BRA.S     PMGROP.PMgrOpExit
PMGROP.receive:
        CLR.L     (A0)                          ; pmCommand and pmLength
        BSR.W     ReceiveByte                   ; the first byte, into pmCommand
        BNE.S     PMGROP.PMgrOpExit
        ADDQ.L    #1,A2                         ; to the low byte of pmLength
        BSR.W     ReceiveByte                   ; the number of bytes
        BNE.S     PMGROP.PMgrOpExit
        MOVE.W    pmLength(A0),D1
        MOVEA.L   pmRBuffer(A0),A2
        SUBQ.W    #1,D1
        BMI.S     PMGROP.good                   ; no data
PMGROP.ReplyData:
        BSR.W     ReceiveByte
        BNE.S     PMGROP.PMgrOpExit
        DBF       D1,PMGROP.ReplyData
PMGROP.good:
        MOVEQ     #0,D0                         ; no error
        ; Step 6: put back port A, the speed, the interrupt of the chip and the SR.
PMGROP.PMgrOpExit:
        MOVE.B    #$FF,vDIRA(A1)
        SWAP      D2
        MOVE.B    D2,vBufA(A1)
        CLR.B     vDIRA(A1)                     ; port A is an input again
        MOVEA.L   PmgrBase,A2
        CMPA.W    #-1,A2
        BEQ.S     PMGROP.noSlow                 ; no variables: no speed to put back
        MOVE.W    (SP),D3
        MOVE.B    D3,SaveSpeedo(A2)
        CMPI.B    #$10,D3
        BEQ.S     PMGROP.noSlow                 ; it was the full speed
        TST.W     Clock1M                       ; it was idle: slow again
PMGROP.noSlow:
        ADDQ.L    #2,SP
        BSET      #7,D4                         ; bit 7 = 1: set the bits that are 1
        MOVE.B    D4,vIER(A1)
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D1-D4/A0-A2
        TST.W     D0                            ; the condition codes for BSR calls. The trap makes them again
        RTS

;---------------------------------------------------------------------------------------------------
; SendDataByte                                                                              $004558
;
; Sends the number of bytes or a data byte. It is SendByte with a longer limit: 1,025 loops, because
; the chip has a command to work on. It continues in SendByte.
;
; Name:  ours
; In:    A1.L  the VIA
;        A2.L  address of the byte
; Out:   as SendByte
; Uses:  D0, D2, A2
;---------------------------------------------------------------------------------------------------
SendDataByte:
        MOVE.W    #$400,D2

;---------------------------------------------------------------------------------------------------
; SendByte                                                                                  $00455C
;
; Sends one byte to the power chip, with the handshake of PMGROP.
;
; Name:  Apple, PowerMgr.a:2725
; In:    A1.L  the VIA
;        A2.L  address of the byte
;        D2.W  the limit for the start of the handshake, in loops - 1
; Out:   D0.L  0, pmSendStartErr or pmSendEndErr, and the condition codes for it
;        A2.L  the byte after it
; Uses:  D0, D2, A2
; Apple: OS/PowerMgr/PowerMgr.a:2725-2739 has the same handshake
;---------------------------------------------------------------------------------------------------
SendByte:
        MOVEQ     #0,D0
        MOVE.B    #$FF,vDIRA(A1)                ; port A is an output
        MOVE.B    (A2)+,vBufA(A1)
        BCLR      #vPMreq,(A1)                  ; there is a byte
SendByte.waitTaken:
        BTST      #vPMack,(A1)
        BEQ.S     SendByte.taken
        DBF       D2,SendByte.waitTaken
        MOVE.L    #pmSendStartErr,D0
        BRA.S     SendRcvDone
SendByte.taken:
        MOVEQ     #$40,D2                       ; the limit: 65 loops
        BSET      #vPMreq,(A1)
SendByte.waitEnd:
        BTST      #vPMack,(A1)
        BNE.S     SendRcvDone                   ; the end: D0 = 0
        DBF       D2,SendByte.waitEnd
        MOVE.L    #pmSendEndErr,D0
SendRcvDone:
        ; ReceiveByte ends here too: vPMreq = 1 and port A is an input.
        BSET      #vPMreq,(A1)
        CLR.B     vDIRA(A1)
        TST.L     D0
        RTS

;---------------------------------------------------------------------------------------------------
; ReceiveByte                                                                               $0045A0
;
; Gets one byte from the power chip, with the handshake of PMGROP. It ends in SendByte.
;
; Name:  Apple, PowerMgr.a:2650
; In:    A1.L  the VIA
;        A2.L  address for the byte
; Out:   D0.L  0, pmRecvStartErr or pmRecvEndErr, and the condition codes for it
;        A2.L  the byte after it
; Uses:  D0, D2, A2
; Apple: OS/PowerMgr/PowerMgr.a:2650-2702 has the same handshake
;---------------------------------------------------------------------------------------------------
ReceiveByte:
        MOVEQ     #0,D0
        CLR.B     vDIRA(A1)                     ; port A is an input
        MOVEQ     #$40,D2                       ; the limit: 65 loops
ReceiveByte.waitByte:
        BTST      #vPMack,(A1)
        BEQ.S     ReceiveByte.there
        DBF       D2,ReceiveByte.waitByte
        MOVE.L    #pmRecvStartErr,D0
        BRA.S     SendRcvDone
ReceiveByte.there:
        BCLR      #vPMreq,(A1)                  ; the byte is on the bus
        MOVEQ     #$40,D2
        MOVE.B    vBufA(A1),(A2)+
ReceiveByte.waitEnd:
        BTST      #vPMack,(A1)
        BNE.S     SendRcvDone                   ; the end: D0 = 0
        DBF       D2,ReceiveByte.waitEnd
        MOVE.L    #pmRecvEndErr,D0
        BRA.S     SendRcvDone

;---------------------------------------------------------------------------------------------------
; GOTOSLEEP                                                                                 $0045D6
;
; _Sleep ($A08A) puts the computer to sleep. It returns after the wake-up. Bits 9 and 10 of the trap
; word select 2 other traps: _SleepQInstall ($A28A) and _SleepQRemove ($A48A), at the end of
; KbdReset.
;
; First comes the routine in SleepNetHook, then AppleTalk, then the sleep queue. Each of the last 2
; can prevent the sleep. Then the routine puts the registers of the VIA and of the sound chip on the
; stack. The address of the stack goes into the last long of the screen RAM. The routine sends
; the command for sleep and then writes 'SARA' into WarmStart.
; The power chip keeps the RAM and the screen
; RAM on. At the wake-up it resets the 68000. The first instructions of the ROM see 'SARA' ($00007C)
; and go to WAKEUP, and WAKEUP returns from this trap with the saved registers. If WarmStart is 0,
; the routine does not write 'SARA', and the wake-up is a new start of the computer. POWEROFF does
; this.
;
; In:    D0.W  SleepRequest, SleepDemand or SleepNow. With other values, no sleep
;        D1.W  the trap word
; Out:   D0.L  0 after a sleep. If the computer did not sleep, D0.W does not change. But after a no
;              of the queue, D0.W is not the type, because DoQueue changes D2
; Uses:  D0. The trap for the sleep queue also uses A1
; Doc:   Developer Note of the Macintosh Portable, 6.4
;---------------------------------------------------------------------------------------------------
GOTOSLEEP:
        BTST      #9,D1
        BNE.W     SlpQInstall                   ; $A28A
        BTST      #$A,D1
        BNE.W     SlpQRemove                    ; $A48A
        MOVE.W    SR,-(SP)
        MOVEM.L   D1-A6,-(SP)
        MOVE.W    D0,D1
        MOVE.W    D0,D2                         ; D2 keeps the type
        CMPI.B    #SleepRequest,D0
        BEQ.S     GOTOSLEEP.validselector
        CMPI.B    #SleepDemand,D0
        BEQ.S     GOTOSLEEP.validselector
        CMPI.B    #SleepNow,D0
        BNE.S     GOTOSLEEP.AbortSleep
GOTOSLEEP.validselector:
        MOVEA.L   PmgrBase,A0
        ; The hook gets the type in D0. It must keep D0 and D2, because the code uses them after it.
        ; It cannot prevent the sleep: no code tests its result.
        MOVE.L    SleepNetHook(A0),D3
        BEQ.S     GOTOSLEEP.closeAT
        MOVEA.L   D3,A1
        JSR       (A1)
GOTOSLEEP.closeAT:
        BSR.W     CheckAppleTalk                ; also after the hook
        BNE.S     GOTOSLEEP.AbortSleep          ; AppleTalk does not permit it
        ; If CheckAppleTalk closed AppleTalk and the queue then prevents the sleep, AppleTalk stays
        ; closed.
        MOVE.W    D2,D0
        BSR.W     DoQueue
        BEQ.S     GOTOSLEEP.sleep               ; all agree
GOTOSLEEP.AbortSleep:
        MOVE.W    D2,D0                         ; no sleep: the type. After a no of the queue it is a different value, because DoQueue changes D2
        MOVEM.L   (SP)+,D1-A6
        MOVE.W    (SP)+,SR
        RTS
        ; Step 2: save the state of the machine on the stack.
GOTOSLEEP.sleep:
        ORI.W     #$700,SR
        MOVE.L    $0004,-(SP)                   ; the reset vector in RAM, see $0046B6
        MOVEA.L   VIA,A0
        MOVE.B    #$FF,vDIRA(A0)
        MOVE.B    (A0),D0
        MOVE.B    vDIRB(A0),D1
        MOVE.B    vBufA(A0),D2
        MOVE.B    vIER(A0),D3
        MOVE.B    vACR(A0),D4
        MOVE.B    vPCR(A0),D5
        MOVEM.W   D0-D5,-(SP)
        CLR.B     vDIRA(A0)
        MOVEA.L   ASCBase,A0
        LEA       chipMode(A0),A0               ; the registers 1 to 7 of the sound chip
        MOVEQ     #6,D0                         ; 7 bytes, each in a word of the stack
GOTOSLEEP.soundReg:
        MOVE.B    (A0)+,-(SP)
        DBF       D0,GOTOSLEEP.soundReg
        MOVE.L    SP,$FAFFFC                    ; WAKEUP finds the stack here
        ; Step 3: the address for the wake-up. A program can put a different one into WakeVector.
        MOVEA.L   PmgrBase,A2
        MOVEA.L   WakeVector(A2),A3
        MOVE.L    A3,D0
        BNE.S     GOTOSLEEP.haveVector
        LEA       WakeUpRestore(PC),A3          ; none: the usual one
GOTOSLEEP.haveVector:
        SUBQ.W    #4,SP
        ; Step 4: wait while the modem gets a ring signal, if this signal can end a sleep.
GOTOSLEEP.ringing:
        MOVEA.L   SP,A0
        MOVEQ     #modemRead,D0
        BSR.W     POWERMNGR
        MOVE.B    (A0),D0
        BTST      #RingWakeEnable,D0
        BEQ.S     GOTOSLEEP.send
        BTST      #RingDetect,D0
        BNE.S     GOTOSLEEP.ringing
        ; Step 5: the command, with 'MATT' as a protection against an error.
GOTOSLEEP.send:
        MOVEA.L   SP,A0
        MOVE.L    #sleepSig,(A0)
        MOVEQ     #4,D1
        MOVEQ     #sleepReq,D0
        BSR.W     PMGRsend
        ADDQ.W    #4,SP
        ; The chip has the command, but the power of the 68000 is on for a short time more.
        TST.L     WarmStart                     ; is this POWEROFF?
        BEQ.S     GOTOSLEEP.off                 ; yes: the wake-up is a new start
        MOVE.L    #$53415241,WarmStart          ; 'SARA'. The start of the ROM looks for it
        MOVE.L    A3,$0004
        MOVE.L    A3,WakeVector(A2)
GOTOSLEEP.off:
        BRA.S     GOTOSLEEP.off                 ; until the power goes off

;---------------------------------------------------------------------------------------------------
; WAKEUP                                                                                    $0046C0
;
; Continues after a sleep. The code at $00008E goes here if it finds 'SARA' in WarmStart. The
; routine puts the memory controller, the sound chip and the VIA back into their state. It starts
; the SCSI chip, reads the clock and calls the sleep queue. Then it returns from the _Sleep that put
; the computer to sleep. The interrupts stay off to the end, unless a called routine sets the SR.
;
; In:    the long at $FAFFFC  the stack of GOTOSLEEP
; Out:   D0.L  0. The other registers have the values from before the _Sleep
; Uses:  D0
;---------------------------------------------------------------------------------------------------
WAKEUP:
        MOVE.W    #$2700,SR                     ; no interrupts
        MOVEA.L   PmgrBase,A2
        MOVE.L    WakeVector(A2),D0
        BEQ.S     WakeUpRestore                 ; no address
        ; GOTOSLEEP always writes an address, thus the usual procedure also uses this jump.
        MOVEA.L   D0,A2
        JMP       (A2)
WakeUpRestore:
        MOVE.L    #wmStConst,WarmStart
        MOVEA.L   $FAFFFC,SP
        MOVE.W    #6,RAMconfigBase              ; as at the start ($000074)
        MOVEA.L   PmgrBase,A2
        ; The battery: no alert, and GetLevel must read 8 new values.
        BSR.W     RemoveMsg
        CLR.B     Level4Cnt(A2)
        MOVE.B    #$FF,LastLevel(A2)
        CLR.L     BatQ(A2)
        CLR.L     BatQ+4(A2)
        MOVE.B    #8,BatQIndex(A2)
        MOVEA.L   ASCBase,A0                    ; the sound chip
        LEA       chipMode+7(A0),A0
        MOVEQ     #6,D0
WAKEUP.soundReg:
        MOVE.B    (SP)+,-(A0)                   ; from register 7 down to register 1
        DBF       D0,WAKEUP.soundReg
        ; A0 has the address of register 1 ($801) here, thus this instruction reads the chip at
        ; $1005 and not its register $804. The read of $804 clears the interrupt of the chip, thus a
        ; waiting interrupt stays.
        TST.B     $804(A0)
        MOVEA.L   VIA,A0
        MOVEM.W   (SP)+,D0-D5                   ; the VIA
        MOVE.B    D0,(A0)
        MOVE.B    D1,vDIRB(A0)
        MOVE.B    D2,vBufA(A0)
        MOVE.B    D3,vIER(A0)                   ; bit 7 is 1 in a read, thus this sets the interrupts that were on
        MOVE.B    D4,vACR(A0)
        MOVE.B    D5,vPCR(A0)
        ; Start timer 2 and timer 1 again.
        MOVE.B    vT2CH(A0),vT2CH(A0)
        MOVE.B    vT1CH(A0),vT1CH(A0)
        MOVE.L    (SP)+,$0004
        JSR       InitSCSI(PC)
        LEA       Time,A0
        MOVEQ     #timeRead,D0                  ; the 4 bytes of the clock go into Time
        BSR.W     POWERMNGR
        MOVEQ     #SleepWakeUp,D0               ; tell the sleep queue
        BSR.S     DoQueue
        ; With more than 2 devices on the ADB, find them all again.
        _CountADBs
        CMPI.B    #2,D0                         ; the number of ADB devices
        BHI.S     WAKEUP.moreADB
        BSR.W     KbdReset                      ; no key is down
        BRA.S     WAKEUP.done
WAKEUP.moreADB:
        _ADBReInit
WAKEUP.done:
        MOVEQ     #0,D0
        MOVEM.L   (SP)+,D1-A6
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; DoQueue                                                                                   $004776
;
; Calls the elements of the sleep queue. For a request, each element can say no. If all agree, the
; routine calls all of them again with SleepDemand. If one does not agree, it calls all of them with
; SleepUnlock, also those that did not get the request. For the other types it calls each element
; one time, and does not look at the result. An element gets the type in D0.W and its address in A0.
; It returns 0 in D0.L for yes. It must keep D7. SleepNow goes to the elements as 6. In Developer
; Note 6.4 they get SleepDemand, and a patch of the System does this (PatchPortableROM.a:232-234).
;
; Name:  Apple, PowerMgr.a:4203
; In:    D0.W  the type
; Out:   D0.L  0, or SleepDeny if an element did not agree, and the condition codes for it
; Uses:  D0, D2, D7, A0-A2 and what an element of the sleep queue changes
; Apple: OS/PowerMgr/PowerMgr.a:4203-4271
;---------------------------------------------------------------------------------------------------
DoQueue:
        CMPI.W    #SleepNow,D0
        BEQ.S     DoQueue.mustsleep
        CMPI.W    #SleepDemand,D0
        BEQ.S     DoQueue.mustsleep
        CMPI.W    #SleepWakeUp,D0
        BEQ.S     DoQueue.mustsleep
        ; A request, or SleepUnlock after a no.
DoQueue.startreq:
        MOVE.L    D0,D7
        MOVEA.L   PmgrBase,A1
        MOVEA.L   SlpQHead(A1),A0
        MOVE.L    A0,D2
        BEQ.W     DoQueue.noentries             ; no elements: yes
DoQueue.getreq:
        MOVEA.L   SleepqProc(A0),A2
        MOVE.L    A2,D2
        BEQ.S     DoQueue.nextreq               ; no routine
        MOVE.W    D7,D0
        MOVEM.L   A0-A1,-(SP)
        JSR       (A2)
        MOVEM.L   (SP)+,A0-A1
        TST.L     D0
        BEQ.S     DoQueue.nextreq               ; yes
        CMPI.W    #SleepUnlock,D7
        BEQ.S     DoQueue.nextreq               ; the result has no use here
        MOVEQ     #SleepUnlock,D0               ; no: tell all, from the first element
        MOVE.L    D0,D7
        BRA.S     DoQueue.startreq
DoQueue.nextreq:
        CMPA.L    SlpQTail(A1),A0
        BEQ.S     DoQueue.checkreq
        MOVEA.L   (A0),A0
        BRA.S     DoQueue.getreq
DoQueue.checkreq:
        MOVEQ     #SleepDemand,D0               ; all agree
        CMPI.W    #SleepUnlock,D7
        BNE.S     DoQueue.mustsleep
        MOVEQ     #SleepDeny,D0
        RTS
        ; The types that need no answer.
DoQueue.mustsleep:
        MOVE.W    D0,D7
        MOVEA.L   PmgrBase,A1
        MOVEA.L   SlpQHead(A1),A0
        MOVE.L    A0,D2
        BEQ.S     DoQueue.noentries
DoQueue.getdemand:
        MOVEA.L   SleepqProc(A0),A2
        MOVE.L    A2,D2
        BEQ.S     DoQueue.nextdemand            ; no routine
        MOVE.W    D7,D0
        MOVEM.L   A0-A1,-(SP)
        JSR       (A2)
        MOVEM.L   (SP)+,A0-A1
DoQueue.nextdemand:
        CMPA.L    SlpQTail(A1),A0
        BEQ.S     DoQueue.noentries
        MOVEA.L   (A0),A0
        BRA.S     DoQueue.getdemand
DoQueue.noentries:
        MOVEQ     #0,D0                         ; also after the last element
        RTS

;---------------------------------------------------------------------------------------------------
; CheckAppleTalk                                                                            $004802
;
; Finds if the use of AppleTalk prevents the sleep, and closes AppleTalk. If port B is not in use
; for AppleTalk, the answer is yes. Bit 6 (noATChg) of ChooserBits is 0 if a program must have
; AppleTalk all the time, for example for a server. Bit 5 of PortBUse is 1 if .XPP is open.
;
;   Type           noATChg = 0             1, .XPP closed          1, .XPP open
;   SleepRequest   no                      closes .MPP             closes .XPP and .MPP, no if .XPP
;                                                                  cannot close
;   SleepDemand    alert -16388, closes    alert -16387, closes    closes .XPP, alert -16387, closes
;                  all                     .MPP                    .MPP. If .XPP cannot close: alert
;                                                                  -16386, closes all
;   SleepNow       closes all              closes all              closes all
;
; With the charger, a SleepRequest gets a no too. One button of the alerts is for no. WakeWarn gets
; a number for the parts that this routine closed. No instruction of this ROM reads it.
;
; Name:  Apple, PowerMgr.a:3783
; In:    D0.B  the type
; Out:   D0.W  0 = yes, and the condition codes for it
; Uses:  D0
; Apple: OS/PowerMgr/PowerMgr.a:3783-3897 has the same tests in a later form
;---------------------------------------------------------------------------------------------------
CheckAppleTalk:
        MOVEM.L   D1-D2/A0-A3,-(SP)
        SUBA.W    #$32,SP                       ; a parameter block for the drivers
        MOVEA.L   SP,A3
        MOVEA.L   PmgrBase,A2
        MOVEQ     #$F,D1
        AND.B     PortBUse,D1                   ; bits 0 to 3 are the use of the port
        CMPI.B    #useATalk,D1
        BNE.W     CheckAppleTalk.okexit         ; no AppleTalk: yes
        MOVE.W    D0,D1                         ; not in use after this
        CMPI.B    #SleepRequest,D0
        BNE.S     CheckAppleTalk.dmndcase
        BTST      #noATChg,ChooserBits
        BEQ.W     CheckAppleTalk.done           ; a program must have it. D0 = 1: no
        BTST      #HasCharger,Charger(A2)
        BNE.W     CheckAppleTalk.done           ; the battery gets power, thus sleep is not necessary: no
        BTST      #xppLoadedBit,PortBUse
        BNE.S     CheckAppleTalk.reqcase1
        BSR.W     MPPClose_POWERMNGR
        MOVE.B    #ClosedMPP,WakeWarn(A2)
        BRA.W     CheckAppleTalk.okexit
CheckAppleTalk.reqcase1:
        BSR.W     XPPClose_POWERMNGR
        BNE.W     CheckAppleTalk.done           ; for example, a server is in use: no
        BSR.W     MPPClose_POWERMNGR
        MOVE.B    #ClosedXPP,WakeWarn(A2)
        BRA.W     CheckAppleTalk.okexit
CheckAppleTalk.dmndcase:
        CMPI.B    #SleepDemand,D0
        BNE.S     CheckAppleTalk.nowcase
        BTST      #noATChg,ChooserBits
        BNE.S     CheckAppleTalk.dmndcase1
        BSR.W     HarshWarn
        BNE.S     CheckAppleTalk.done           ; the user does not want the sleep
        BSR.W     AllClose
        MOVE.B    #ClearedChsr,WakeWarn(A2)
        BSET      #noATChg,ChooserBits          ; no program must have AppleTalk
        BRA.S     CheckAppleTalk.okexit
CheckAppleTalk.dmndcase1:
        BTST      #xppLoadedBit,PortBUse
        BNE.S     CheckAppleTalk.dmndcase2
        BSR.S     WimpyWarn
        BNE.S     CheckAppleTalk.done           ; the user does not want the sleep
        BSR.W     MPPClose_POWERMNGR
        MOVE.B    #ClosedMPP,WakeWarn(A2)
        BRA.S     CheckAppleTalk.okexit
        ; .XPP closes before the alert. If the user does not want the sleep then, .XPP stays closed.
CheckAppleTalk.dmndcase2:
        BSR.W     XPPClose_POWERMNGR
        BNE.S     CheckAppleTalk.dmndcase3
        BSR.S     WimpyWarn
        BNE.S     CheckAppleTalk.done           ; the user does not want the sleep
        BSR.S     MPPClose_POWERMNGR
        MOVE.B    #ClosedXPP,WakeWarn(A2)
        BRA.S     CheckAppleTalk.okexit
CheckAppleTalk.dmndcase3:
        BSR.S     StrongWarn
        BNE.S     CheckAppleTalk.done           ; the user does not want the sleep
        BSR.W     AllClose
        MOVE.B    #ClosedSvr,WakeWarn(A2)
        BRA.S     CheckAppleTalk.okexit
        ; SleepNow: no alert. The code finds only the number for WakeWarn, then all goes.
CheckAppleTalk.nowcase:
        MOVE.B    #ClearedChsr,WakeWarn(A2)
        BSET      #noATChg,ChooserBits
        BEQ.S     CheckAppleTalk.nowcase4       ; the bit was 0
        MOVE.B    #ClosedMPP,WakeWarn(A2)
        BTST      #xppLoadedBit,PortBUse
        ; This branch is incorrect: it must go only if .XPP is closed. With .XPP open, WakeWarn
        ; stays ClosedMPP.
        ; The code below runs only for a closed .XPP.
        BNE.S     CheckAppleTalk.nowcase4
        MOVE.B    #ClosedXPP,WakeWarn(A2)
        BSR.S     XPPClose_POWERMNGR
        BEQ.S     CheckAppleTalk.nowcase4
        MOVE.B    #ClosedSvr,WakeWarn(A2)
CheckAppleTalk.nowcase4:
        BSR.S     AllClose
CheckAppleTalk.okexit:
        MOVEQ     #0,D0
CheckAppleTalk.done:
        ADDA.W    #$32,SP
        MOVEM.L   (SP)+,D1-D2/A0-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; StrongWarn                                                                                $004904
;
; Shows alert -16386: a server is in use, and the sleep breaks the connection.
;
; Name:  Apple, PowerMgr.a:3928
; Out:   D0.W  0 = the user wants the sleep, and the condition codes for it
; Uses:  D0-D2, A0, A1
; Apple: OS/PowerMgr/PowerMgr.a:3928-3942. The numbers of the buttons are not the same there
;---------------------------------------------------------------------------------------------------
StrongWarn:
        MOVE.W    #-$4002,D0
        BRA.S     Warn_POWERMNGR

;---------------------------------------------------------------------------------------------------
; WimpyWarn                                                                                 $00490A
;
; Shows alert -16387: AppleTalk is open, and the sleep closes it.
;
; Name:  Apple, PowerMgr.a:3931
; Out:   D0.W  0 = the user wants the sleep, and the condition codes for it
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
WimpyWarn:
        MOVE.W    #-$4003,D0
        BRA.S     Warn_POWERMNGR

;---------------------------------------------------------------------------------------------------
; HarshWarn                                                                                 $004910
;
; Shows alert -16388: a program must have AppleTalk all the time.
;
; Name:  Apple, PowerMgr.a:3934
; Out:   D0.W  0 = the user wants the sleep, and the condition codes for it
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
HarshWarn:
        MOVE.W    #-$4004,D0
Warn_POWERMNGR:
        CLR.W     -(SP)                         ; space for the result
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; no filter
        _Alert
        MOVE.W    (SP)+,D0                      ; the number of the button
        SUBQ.W    #2,D0                         ; button 2 is the one for sleep
        RTS

;---------------------------------------------------------------------------------------------------
; MPPClose_POWERMNGR                                                                        $004922
;
; Closes .MPP, the driver of AppleTalk.
;
; Name:  Apple, PowerMgr.a:3944 (MPPClose)
; In:    A3.L  a parameter block
; Out:   D0.W  0 or the error, and the condition codes for it
; Uses:  D0, A0
; Apple: OS/PowerMgr/PowerMgr.a:3944-3948
;---------------------------------------------------------------------------------------------------
MPPClose_POWERMNGR:
        MOVEA.L   A3,A0
        MOVE.W    #-$A,ioRefNum(A0)             ; .MPP
        _Close
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XPPClose_POWERMNGR                                                                        $004930
;
; Closes .XPP, the driver for sessions with a server. It opens the driver first, to get its number.
; The driver does not close if a session is open.
;
; Name:  Apple, PowerMgr.a:3950 (XPPClose)
; In:    A3.L  a parameter block
; Out:   D0.W  0 or the error, and the condition codes for it
; Uses:  D0, A0, A1
; Apple: OS/PowerMgr/PowerMgr.a:3950-3957
;---------------------------------------------------------------------------------------------------
XPPClose_POWERMNGR:
        MOVEA.L   A3,A0
        LEA       XPPDrvrName(PC),A1
        MOVE.L    A1,ioFileName(A0)
        CLR.B     ioPermssn(A0)
        _Open
        _Close
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; AllClose                                                                                  $004946
;
; Ends all sessions with servers, and closes .XPP and .MPP.
;
; Name:  Apple, PowerMgr.a:3959
; In:    A3.L  a parameter block
; Out:   D0.W  0 or the error of .MPP, and the condition codes for it
; Uses:  D0, A0, A1
; Apple: OS/PowerMgr/PowerMgr.a:3959-3970
;---------------------------------------------------------------------------------------------------
AllClose:
        MOVEA.L   A3,A0
        LEA       XPPDrvrName(PC),A1
        MOVE.L    A1,ioFileName(A0)
        CLR.B     ioPermssn(A0)
        _Open
        MOVE.W    #closeAll,csCode(A0)
        _Control
        _Close
        MOVE.W    #-$A,ioRefNum(A0)             ; .MPP
        _Close
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; KbdReset                                                                                  $00496C
;
; Sets all keys to 'not down': the bits in KeyMap, and the bits that the driver of each keyboard
; keeps. A key that was down at the start of the sleep thus cannot stay down. SlpQInstall and
; SlpQRemove come after it.
;
; Name:  Apple, PowerMgr.a:4278
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: OS/PowerMgr/PowerMgr.a:4278-4300
;---------------------------------------------------------------------------------------------------
KbdReset:
        JSR       RSetKMap(PC)
ResetKeyBits:
        ; The loop looks at 17 entries, but the table has 16. The 17th is the first entry of the
        ; command queue of the ADB Manager. Its second byte has no use and is 0, thus the loop finds
        ; no keyboard there.
        MOVEQ     #numFDBAdr,D1
        MOVEA.L   ADBBase,A1
        BRA.S     KbdReset.look
KbdReset.loop:
        ADDA.W    #fRecSize,A1
KbdReset.look:
        MOVEQ     #2,D0                         ; 2 = a keyboard
        CMP.B     fDBOAddr(A1),D0
        BNE.S     KbdReset.notkbd
        MOVEA.L   fDBOpData(A1),A0              ; the data of its driver
        LEA       4(A0),A0
        MOVEQ     #0,D0
        MOVE.L    D0,(A0)+                      ; 128 bits, one for each key
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
KbdReset.notkbd:
        DBF       D1,KbdReset.loop
        RTS
SlpQInstall:
        ; _SleepQInstall ($A28A): puts the element at A0 into the sleep queue. D0 = 0 or SlpTypeErr.
        ; It changes A1.
        CMPI.W    #slpQType,qType(A0)
        BNE.S     KbdReset.SlpQErr
        MOVEA.L   PmgrBase,A1
        LEA       SleepQHdr(A1),A1
        _Enqueue
        MOVEQ     #0,D0
        RTS
KbdReset.SlpQErr:
        MOVEQ     #SlpTypeErr,D0
        RTS
SlpQRemove:
        ; _SleepQRemove ($A48A): removes the element at A0. D0 = 0, also if it was not in the queue,
        ; or SlpTypeErr. It changes A1.
        CMPI.W    #slpQType,qType(A0)
        BNE.S     KbdReset.badType2
        MOVEA.L   PmgrBase,A1
        LEA       SleepQHdr(A1),A1
        _Dequeue
        MOVEQ     #0,D0
        RTS
KbdReset.badType2:
        MOVEQ     #SlpTypeErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; POWEROFF                                                                                  $0049D0
;
; The computer goes off. This is a sleep without a return, not a different state of the power chip.
; With 0 in WarmStart, GOTOSLEEP does not write 'SARA', and the wake-up is a new start of the
; computer.
;
; Out:   does not return
; Uses:  all
;---------------------------------------------------------------------------------------------------
POWEROFF:
        SUBQ.W    #4,SP
        MOVEA.L   SP,A0
        MOVE.B    #modemOff,(A0)
        MOVEQ     #1,D1
        MOVEQ     #powerCntl,D0
        BSR.W     PMGRsend
        MOVEA.W   #$3C,A0                       ; 60 ticks for the modem
        _Delay
        MOVEA.L   SP,A0
        MOVE.B    #iwmOff+sccOff+modemOff+serOff+minus5Off,(A0) ; the disk and the sound stay as they are
        MOVEQ     #1,D1
        MOVEQ     #powerCntl,D0
        BSR.W     PMGRsend
        MOVEA.L   SP,A0
        CLR.L     (A0)
        MOVEQ     #0,D1
        MOVEQ     #pMgrADBoff,D0                ; no more polls of the ADB
        BSR.W     PMGRsend
        ADDQ.W    #4,SP
        _HideCursor
        CLR.L     WarmStart                     ; the next start is new
        MOVE.W    #SleepNow,D0
        _Sleep
        JMP       StartBoot(PC)                 ; only if the sleep did not start
XPPDrvrName:
        ; The name of the driver, for XPPClose_POWERMNGR and AllClose.
        DC.B      4,'.XPP'
        DC.B      $00                           ; makes the length even
