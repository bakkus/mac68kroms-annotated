; IntHnd.s
; Interrupt handlers, and the trap _DebugUtil (OS/InterruptHandlers.a)
; $004FC6-$00528A
;
; This introduction is about the 3 files from IntHnd.s to VBLCORE.s.
;
; The interrupts of the VIA, the serial chip (SCC) and the sound chip come here. The code finds the
; source of the interrupt and calls the handler for it. It also has the queue of deferred tasks and
; the queue of VBL tasks. INITINTHANDLER puts the first values into the vectors and into the tables
; of handlers.
;
; LEVELS.
;
;     1      VIA                    Lvl1VIAInt, with the table Lvl1DT
;     2      SCC or sound chip      Lvl2SCCInt, with the table Lvl2DT and one entry of VIA2DT
;     3      no source              IntHnd, only an RTE
;     4-7    programmer's switch    IRQEXCEPTION in GenExcps.s. The switch has level 4
;
; SPEED. In the idle state the processor is slow. The handlers of levels 1 and 2 first read the
; address Clock16M, which gives the full speed. If the byte SaveSpeedo of the Power Manager is 1,
; the machine was idle, and the handler reads Clock1M at its end. It is then slow again.
;
; THE VIA. Lvl1DT has one entry for each bit of the interrupt register of the VIA.
;
;     bit 0      one second, CA2       OneSecInt in CLOCK.s
;     bit 1      60 Hz, CA1            VBLInt
;     bit 2      data of the ADB       FDBShiftInt in KBDMNGR.s
;     bit 4      power chip, CB1       PMGRINT in POWERMNGR.s
;     bit 5      timer 2               Timer2Int in TIMEMGR.s
;     bit 6      timer 1               SndTimerInt in TimerCode.s
;     3, 7       no handler            an RTS
;
; The VIA makes no interrupt for bit 2 here. The data of the ADB comes from the power chip, and
; PMGRINT calls the entry. One interrupt calls one handler, which returns with an RTS. If more than
; one source waits, the lowest bit goes first, and the interrupt occurs again for the others. A
; handler can use D0-D3 and A0-A3.
;
; THE SCC. Lvl2DT has 4 handlers for channel B, the printer port, and then 4 for channel A, the
; modem port. Their order is transmit, external/status, receive and special condition. The serial
; driver and the AppleTalk driver .MPP put their handlers there. The 2 entries for external/status
; stay in IntHnd.s: ExtBInt and ExtAInt find the bits that changed, and use one more table,
; ExtStsDT. If the SCC has no interrupt, the source is the sound chip. Its handler is at offset $10
; of VIA2DT. The name is from the Mac II: this machine has no second VIA.
;
; DEFERRED TASKS. An interrupt handler can move long work to a deferred task (_DTInstall). At the
; end of an interrupt of level 1 or 2, VDISPTCH calls the tasks with all interrupts on. It does this
; only if the interrupted code had level 0, and no VBL task or other deferred task operates.
;
;     0      qLink, the next task
;     4      qType, always dtQType
;     8      dtAddr, the routine
;     $C     dtParm, which the routine gets in A1
;
; VBL TASKS. A VBL task is an element of the queue VBLQueue.
;
;     0      qLink, the next task
;     4      qType, always vType
;     6      vblAddr, the routine
;     $A     vblCount, the number of ticks until the call
;     $C     vblPhase, which moves the calls to a different tick
;
; At each 60 Hz interrupt, VBLInt adds 1 to Ticks, examines the stack and moves the cursor. Then it
; subtracts 1 from the count of each task, and calls a task when its count is 0. The task must write
; a new count. If it does not, VBLInt removes it from the queue. Interrupts are on while the tasks
; operate. If VBLInt starts again before their end, it only adds 1 to Ticks. The signal is not the
; frame of the display.
;
; OTHER FILES. ENQUEUE and DEQUEUE, which change the queues, are in QSTUFF.s.

;---------------------------------------------------------------------------------------------------
; IntHnd                                                                                    $004FC6
;
; The interrupt handler of level 3, which has no source in this machine. It only returns.
;
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
IntHnd:
        RTE

;---------------------------------------------------------------------------------------------------
; Lvl2SCCInt                                                                                $004FC8
;
; The interrupt of level 2: the serial chip (SCC), or the sound chip if the SCC has no interrupt.
; The SCC gives the number of its source, and the handler for it is in Lvl2DT. The common part at
; IntCommon (in Lvl1VIAInt) calls the code at SCCDispatch.
;
; In:    (SP)  the exception frame
; Out:   to a handler of the SCC: A0 = the read address of the channel, A1 = the write address. A
;        handler can use D0-D3 and A0-A3
; Uses:  none, and what a handler changes, but not D0-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
Lvl2SCCInt:
        TST.W     Clock16M                      ; full speed first
        MOVEM.L   D0-D3/A0-A3,-(SP)
        LEA       SCCDispatch(PC),A3
        BRA.S     IntCommon

;---------------------------------------------------------------------------------------------------
; Lvl1VIAInt                                                                                $004FD8
;
; The interrupt of level 1: the VIA. The routine calls the handler in Lvl1DT for the source that has
; the lowest bit. If there is more than one source, the interrupt comes again immediately after the
; RTE. IntCommon is also for level 2. It makes sure that a handler runs at full speed. After the
; handler, it calls the deferred tasks, but only if the interrupted code had no interrupt level. If
; the processor was in the idle state, SaveSpeedo is $10 during the handler. At the end it is 1
; again, and the processor is slow again. Thus an interrupt does not end the idle state. A key or
; the mouse sets LastAct (_IdleUpdate), and IdleMind ends the idle state at the next _SystemTask.
;
; In:    (SP)  the exception frame
; Out:   to a handler: A1 = the VIA. A handler can use D0-D3 and A0-A3
; Uses:  none, and what a handler changes, but not D0-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
Lvl1VIAInt:
        TST.W     Clock16M                      ; full speed first
        MOVEM.L   D0-D3/A0-A3,-(SP)
        LEA       Lvl1VIAInt.viaSource(PC),A3
IntCommon:
        MOVEA.L   PmgrBase,A0
        CMPI.B    #1,SaveSpeedo(A0)             ; 1 = the idle state
        BEQ.S     Lvl1VIAInt.wasIdle
        JSR       (A3)
        TST.L     DTskQHdr                      ; deferred tasks?
        BEQ.S     Lvl1VIAInt.NoDTasks
        MOVEQ     #7,D0                         ; the 8 registers, then the SR: its interrupt level
        AND.B     $20(SP),D0
        BNE.S     Lvl1VIAInt.NoDTasks           ; the code had an interrupt level: later
        MOVEA.L   JDisptch,A0                   ; VDISPTCH
        JSR       (A0)
Lvl1VIAInt.NoDTasks:
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTE
Lvl1VIAInt.wasIdle:
        MOVE.B    #$10,SaveSpeedo(A0)           ; the handlers see full speed
        TST.W     Clock16M
        JSR       (A3)
        TST.L     DTskQHdr
        BEQ.S     Lvl1VIAInt.idleAgain
        MOVEQ     #7,D0
        AND.B     $20(SP),D0
        BNE.S     Lvl1VIAInt.idleAgain
        MOVEA.L   JDisptch,A0
        JSR       (A0)
Lvl1VIAInt.idleAgain:
        MOVEA.L   PmgrBase,A0
        MOVE.B    #1,SaveSpeedo(A0)
        MOVEM.L   (SP)+,D0-D3/A0-A3
        TST.W     Clock1M                       ; after the registers: only the RTE is slow
        RTE
Lvl1VIAInt.viaSource:
        MOVEA.L   VIA,A1
        MOVEQ     #$7F,D0
        AND.B     vIFR(A1),D0                   ; the sources that wait
        AND.B     vIER(A1),D0                   ; only the enabled ones
        ADD.W     D0,D0                         ; a word for each entry
        MOVEA.W   Lvl1VIAInt.table(PC,D0.W),A0
        MOVEA.L   (A0),A0
        JMP       (A0)
        ; For each value of the 7 flags, the address of the entry in Lvl1DT for the lowest bit that
        ; is 1.
Lvl1VIAInt.table:
        DC.W      Lvl1DT+28,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT ; no source: entry 7, an RTS
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+16,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+20,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+16,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+24,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+16,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+20,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+16,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
        DC.W      Lvl1DT+12,Lvl1DT,Lvl1DT+4,Lvl1DT,Lvl1DT+8,Lvl1DT,Lvl1DT+4,Lvl1DT
SCCDispatch:
        ; The SCC. The read of register 3 gives its waiting interrupts, but only in channel A.
        ; Channel B always gives 0 there. If it does not give 0, the chip has no clock or does not
        ; answer.
        MOVEA.L   SCCRd,A0
        MOVE.B    (A0),D0                       ; a read makes sure that the next write selects a register
        MOVEA.L   SCCWr,A1
        MOVE.B    #3,(A1)                       ; register 3 of channel B
        MOVE.B    (A0),D0
        BNE.S     Lvl1VIAInt.soundChip          ; not 0: no SCC
        MOVE.B    #3,aCtl(A1)                   ; register 3 of channel A
        MOVE.B    #$3F,D0                       ; the 6 sources
        AND.B     aCtl(A0),D0
        BNE.S     Lvl1VIAInt.SccDecodeCommon
        ; No interrupt of the SCC: the sound chip. The table has only this entry (see
        ; INITINTHANDLER).
Lvl1VIAInt.soundChip:
        MOVEA.L   VIA2DT+16,A0
        JMP       (A0)
Lvl1VIAInt.SccDecodeCommon:
        MOVE.B    #2,(A1)                       ; register 2 of channel B: the number of the source
        LEA       Lvl2DT,A2
        MOVEQ     #$E,D0                        ; bits 1 to 3
        AND.B     (A0),D0
        CMPI.B    #8,D0                         ; 0, 2, 4, 6 = channel B
        BLT.S     Lvl1VIAInt.GoLvl2
        ADDQ.W    #2,A0                         ; channel A
        ADDQ.W    #2,A1
Lvl1VIAInt.GoLvl2:
        ADD.W     D0,D0                         ; 4 bytes for each entry
        MOVEA.L   0(A2,D0.W),A2
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; ExtBInt                                                                                   $0051A4
;
; The handler for an external/status interrupt of SCC channel B: a status line of the printer port
; changed. It shares the code of ExtAInt.
;
; In:    A0  the read address of channel B
;        A1  the write address of channel B
; Out:   as ExtAInt
; Uses:  D0-D3, A0-A3, and what the driver, the completion routines, the protocol handlers and the
;        hooks in AtalkHk1 and AtalkHk2 change
; Apple: OS/InterruptHandlers.a:1965-1968
; Name:  Apple, InterruptHandlers.a:1965
;---------------------------------------------------------------------------------------------------
ExtBInt:
        MOVE.B    (A0),D0
        LEA       SCCBSts,A3                    ; the last status
        LEA       ExtStsDT,A2                   ; the entry of channel B
        BRA.S     ExtABInt

;---------------------------------------------------------------------------------------------------
; ExtAInt                                                                                   $0051B0
;
; The handler for an external/status interrupt of SCC channel A: a status line of the modem port
; changed. It finds the bits that changed and calls the handler of the channel in ExtStsDT: offset 8
; for channel A, offset 0 for channel B. ExtStsDT has 2 entries for each channel, but this routine
; uses only the first one, also for a change of bit 3 (data carrier detect).
;
; In:    A0    the read address of the channel
;        A1    the write address of the channel
; Out:   to the handler: D0.B = the new status, D1.B = the enabled bits that changed, A0 and A1 as
;        before
; Uses:  D0-D2, A0-A3, and what the driver and the completion routine change
; Apple: OS/InterruptHandlers.a:1971-1984
; Name:  Apple, InterruptHandlers.a:1971
;---------------------------------------------------------------------------------------------------
ExtAInt:
        MOVE.B    (A0),D0                       ; register 0, the status
        LEA       SCCASts,A3                    ; the last status
        LEA       ExtStsDT+8,A2                 ; the entry of channel A
ExtABInt:
        MOVE.B    #$F,(A1)                      ; select register 15, the mask of the enabled bits
        MOVE.B    (A3),D1
        MOVE.B    D0,(A3)                       ; keep the new status for the next time
        EOR.B     D0,D1                         ; the bits that changed
        AND.B     (A0),D1                       ; only the enabled ones
        MOVE.B    #$10,(A1)                     ; command: reset the external/status interrupt
        MOVEA.L   (A2),A2
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; INITINTHANDLER                                                                            $0051CE
;
; Fills the tables for the interrupts, and the vectors of levels 1 to 3. Level 1 is the VIA. Level 2
; is the serial chip (SCC) and the sound chip. Level 3 gets only an RTE. Each table has a routine
; for each source. First the code fills all entries with an RTS. Thus a source without a routine
; does nothing. The vectors of levels 4 to 7 do not change here: they keep the error handler of
; SysErrInit.
;
; Out:   none
; Uses:  D0, A0-A2
;---------------------------------------------------------------------------------------------------
INITINTHANDLER:
        LEA       Lvl1DT,A0
        LEA       INITINTHANDLER.3(PC),A1
        MOVEA.L   A0,A2
        MOVEQ     #$F,D0                        ; the 8 entries of Lvl1DT, then the 8 entries of Lvl2DT after it
INITINTHANDLER.fill:
        MOVE.L    A1,(A0)+
        DBF       D0,INITINTHANDLER.fill
        ; First the VIA, with the signal of each second and the 60 Hz signal. INITPMGRVARS,
        ; InitADBVars and INITTIMEMGR add the entries for the power chip, the ADB and timer 2.
        LEA       OneSecInt(PC),A0
        MOVE.L    A0,Lvl1DT
        LEA       VBLInt(PC),A0
        MOVE.L    A0,Lvl1DT+4
        ; The SCC: a change of an input signal.
        LEA       Lvl2DT+4,A2                   ; entry 1: channel B
        LEA       ExtBInt(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtAInt(PC),A0
        MOVE.L    A0,$10(A2)                    ; entry 5: channel A
        ; ExtAInt and ExtBInt use one more table, with 4 entries. They call only the entries at the
        ; offsets 0 and 8.
        LEA       ExtStsDT,A2
        LEA       INITINTHANDLER.3(PC),A0
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        ; This machine has no second VIA. Lvl2SCCInt uses only the entry at offset $10 of this
        ; table, when the SCC has no interrupt: it is for the sound chip.
        LEA       VIA2DT,A2
        MOVEQ     #7,D0                         ; 8 entries
INITINTHANDLER.fill2:
        MOVE.L    A0,(A2)+                      ; A0 = the RTS
        DBF       D0,INITINTHANDLER.fill2
        ; The vectors of the processor.
        LEA       AutoInt1,A2
        LEA       Lvl1VIAInt(PC),A0
        MOVE.L    A0,(A2)+                      ; level 1: the VIA
        LEA       Lvl2SCCInt(PC),A0
        MOVE.L    A0,(A2)+                      ; level 2: the SCC and the sound chip
        LEA       IntHnd(PC),A0
        MOVE.L    A0,(A2)+                      ; level 3: only an RTE
INITINTHANDLER.3:
        RTS

;---------------------------------------------------------------------------------------------------
; DEBUGUTIL                                                                                 $005236
;
; The trap _DebugUtil ($A08D): help for a debugger, which operates with the interrupts off. The
; Portable has the first 4 functions:
;   0  the highest number of a function
;   1  the debugger starts: no work here
;   2  the debugger stops: no work here
;   3  look for data of the ADB without an interrupt
;
; In:    D0.L  the number of the function
; Out:   D0.L  the result, 0, or paramErr if there is no such function
; Uses:  D0, A0, A1 and what the routine in Lvl1DT+16 changes (PMGRINT), but not D3 and A3
; Apple: OS/InterruptHandlers.a:780-818
; Doc:   Inside Macintosh: Memory (1992), the virtual memory extensions for debuggers
;---------------------------------------------------------------------------------------------------
DEBUGUTIL:
        LEA       table_DEBUGUTIL(PC),A0
        CMP.L     (A0)+,D0
        BHI.S     DEBUGUTIL.tooBig
        ADD.W     D0,D0
        ADDA.W    0(A0,D0.W),A0
        JMP       (A0)
DEBUGUTIL.tooBig:
        MOVEQ     #paramErr,D0
        RTS
table_DEBUGUTIL:
        DC.L      3                             ; the highest number
first_DEBUGUTIL: DC.W      getMax-first_DEBUGUTIL,DebugEnter-first_DEBUGUTIL,DebugExit-first_DEBUGUTIL,DebugPoll-first_DEBUGUTIL

;---------------------------------------------------------------------------------------------------
; getMax                                                                                    $005256
;
; Function 0 of _DebugUtil: the highest number of a function.
;
; Name:  Apple, InterruptHandlers.a:817
; Out:   D0.L  3
; Uses:  D0
;---------------------------------------------------------------------------------------------------
getMax:
        MOVE.L    table_DEBUGUTIL(PC),D0
        RTS

;---------------------------------------------------------------------------------------------------
; DebugEnter                                                                                $00525C
;
; Function 1 of _DebugUtil: the debugger starts. The Portable has no work for it.
;
; Name:  Apple, InterruptHandlers.a:821
; Out:   D0.L  0
; Uses:  D0
;---------------------------------------------------------------------------------------------------
DebugEnter:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DebugExit                                                                                 $005260
;
; Function 2 of _DebugUtil: the debugger stops. The Portable has no work for it.
;
; Name:  Apple, InterruptHandlers.a:824
; Out:   D0.L  0
; Uses:  D0
;---------------------------------------------------------------------------------------------------
DebugExit:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DebugPoll                                                                                 $005264
;
; Function 3 of _DebugUtil. If the power chip has an interrupt that waits, the routine calls its
; handler. Thus a debugger gets the keys while the interrupts are off.
;
; Name:  Apple, InterruptHandlers.a:827
; Out:   D0.L  0
; Uses:  D0-D2, A0-A2
; Apple: OS/IoPrimitives/ADBPrimitives.a:756-763 (PMgrDebugPoll)
;---------------------------------------------------------------------------------------------------
DebugPoll:
        MOVEA.L   VIA,A1
        BTST      #ifCB1,vIFR(A1)
        BEQ.S     DebugPoll.done
        BSR.S     PollPowerChip
DebugPoll.done:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; PollPowerChip                                                                             $005276
;
; Calls the interrupt handler of the power chip (PMGRINT) for DebugPoll.
;
; Name:  ours
; Out:   none
; Uses:  D0-D2, A0-A2 and what the routine in Lvl1DT+16 changes, but not D3 and A3
;---------------------------------------------------------------------------------------------------
PollPowerChip:
        MOVEM.L   D3/A3,-(SP)
        MOVEA.L   VIA,A1                        ; the handler gets the VIA in A1
        MOVEA.L   Lvl1DT+16,A0
        JSR       (A0)
        MOVEM.L   (SP)+,D3/A3
        RTS
