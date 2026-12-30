; IntHnd.s
; Interrupt handlers, _PowerOff, and VDISPTCH for the deferred tasks (OS/InterruptHandlers.a)
; $00607C-$006344
;
; This introduction is about the 2 files IntHnd.s and VBLCORE.s.
;
; The interrupts of the 2 VIAs, the serial chip (SCC) and the power switch come here. The code finds
; the source of the interrupt and calls the handler for it. It has the handlers for the clock, the
; 60 Hz signal and the slots. It also has the queues of VBL tasks and the loop that calls the
; deferred tasks. InitXVectTables puts the first values into the vectors and into the tables of
; handlers.
;
; LEVELS.
;
;     1      VIA1                   IntHnd, with the table Lvl1DT
;     2      VIA2                   VIA2INT, with the table VIA2DT
;     3      no source              VIA2INT
;     4      SCC                    LVL2INT, with the table Lvl2DT
;     5      no source              SPURIOUS, only an RTE
;     6      power switch           POWEROFF. Only early machines have this interrupt
;     7      programmer's switch    NMIEXCP in GenExcps.s: system error 19
;
; The names LVL2INT and Lvl2DT come from machines in which the SCC has level 2. POWEROFF is also a
; trap, $A05B, with which software switches the power off.
;
; 24 BITS. An interrupt can occur in 32-bit mode, for example while code uses a card above its first
; 1 MB. The handlers and the tasks operate with 24-bit addresses. Thus IntHnd, VIA2INT and LVL2INT
; have the same steps. They save D0-D3, A0-A3 and MMU32bit, and go to 24-bit mode through JSwapMMU,
; if this is necessary. At the end they go back to the saved mode. A handler can use the saved
; registers, and returns with an RTS.
;
; THE VIAS. Each table has one handler for each bit of the interrupt register of its VIA. The ROM
; installs these handlers:
;
;     VIA1  bit 0    one second            OneSecInt
;           bit 1    60 Hz, from VIA2      VBLInt
;           bit 2    shift register, ADB   FDBShiftInt in KBDMNGR.s
;           bit 5    timer 2               Timer2Int, the Time Manager, in TIMEMGR.s
;           bit 6    timer 1               SndTimerInt, the Sound Manager, in TimerCode.s
;     VIA2  bit 1    all 6 slots           SLOTINT
;
; All other entries are LVL1RTS, an empty handler. In VIA2, bits 0 and 3 are for the SCSI chip and
; bit 4 is for the sound chip. The ROM does not enable these 3 interrupts. One interrupt calls one
; handler. If more than one source waits, the lowest bit goes first, and the interrupt occurs again
; for the others.
;
; THE SCC. Lvl2DT has 4 handlers for channel B, the printer port, and then 4 for channel A, the
; modem port. Their order is transmit, external/status, receive and special condition. The serial
; drivers and the AppleTalk driver .MPP put their handlers there. The first handlers for
; external/status are ExtBInt and ExtAInt. They find the bits that changed, and use one more table,
; ExtStsDT.
;
; THE SLOTS. Each NuBus slot has one interrupt line. The 6 lines are bits 0-5 of port A of VIA2, for
; slots $9 to $E, and 0 is an interrupt. SLOTINT examines them in the sequence of SlotPrTbl, the
; table of priorities. SlotQDT has a queue of routines for each slot. SLOTINT calls the routines of
; the queue until one returns a D0.W that is not 0. If no routine does this, the result is the
; system error dsBadSlotInt. The traps for these queues are in SINTCORE.s.
;
; 2 KINDS OF VBL. Each screen is on a video card, and each video card has its VBL interrupt. The 60
; Hz interrupt comes from a timer of VIA2 and not from a screen. Thus there are 7 queues:
;
;     VBLQueue    the 60 Hz queue, for _VInstall and _VRemove. VBLInt calls its tasks
;     SlotVBLQ    a table of 6 queues, one for each slot, for _SlotVInstall and _SlotVRemove. The
;                 interrupt routine of the card calls DOVBLTASK through JVBLTask. Then SLOTVBLINT
;                 calls the tasks. SlotTICKS has a count for each slot
;
; VBLInt adds 1 to Ticks and examines the stack, but it does not move the cursor. SLOTVBLINT does
; this, and only for the slot that _AttachVBL selected. ScrnVBLPtr points to the queue of this slot.
;
; The elements of all 7 queues have the same fields:
;
;     0      vblink, the next task
;     4      qType, always vType
;     6      vblAddr, the routine
;     $A     vblCount, the number of interrupts until the call
;     $C     vblPhase, which moves the calls to a different interrupt
;
; A task operates when its count becomes 0. It must write a new count. If it does not, the ROM
; removes it from the queue. Interrupts are on while VBLInt calls its tasks. If VBLInt starts again
; before their end, it only adds 1 to Ticks. The tasks of a slot operate at the level of the slot
; interrupt.
;
; DEFERRED TASKS. An interrupt of a card has level 2, and long work there stops the clock, the ADB
; and the other slots. With _DTInstall, a handler can put this work into the queue DTQueue. The 3
; interrupt routines examine this queue after their handler. If the level before the interrupt was
; 0, they call VDISPTCH through JDisptch, which is the entry of trap $A0B9 in OSTable. It calls the
; tasks with all interrupts on, in 24-bit mode. The tasks wait if a task of VBLQueue or of DTQueue
; operates at this time.
;
; OTHER MODULES. InitQueue, Enqueue and Dequeue are in QSTUFF.s. OneSecInt counts the seconds in
; Time. The traps that read and set the date are in SYSUTIL.s.
;
; FAULTS. POWEROFF and VDISPTCH have faults.

;---------------------------------------------------------------------------------------------------
; IntHnd                                                                                    $00607C
;
; The level 1 interrupt: VIA1. Its sources are the 1-second clock, the 60 Hz signal, the ADB, and
; its timers. The routine calls the handler of one source from the table Lvl1DT. If more than one
; source waits, the lowest bit goes first, and the interrupt occurs again for the others. At the end
; it calls the deferred tasks, if the interrupted code has level 0. The handlers operate in 24-bit
; mode. The mode of the interrupted code comes back at the end.
;
; Map:   INTHND and LVL1INT
; In:    (SP)  the exception frame
; Out:   to the handler: A1 = VIA1. The handler can use D0-D3 and A0-A3
; Uses:  none, and what a handler or a deferred task changes, but not D0-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
IntHnd:
LVL1INT:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        MOVE.B    MMU32bit,-(SP)                ; the mode of the interrupted code
        BEQ.S     IntHnd.mode24                 ; 24 bits: no change
        MOVEQ     #0,D0                         ; to 24-bit mode
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)
IntHnd.mode24:
        LEA       Lvl1DT-4,A0                   ; the loop adds 4 before it looks at a bit
        MOVEA.L   VIA,A1
        MOVE.B    vIFR(A1),D0                   ; the sources that wait
        AND.B     vIER(A1),D0                   ; only the enabled ones
        BSET      #7,D0                         ; an end for the loop. Entry 7 has an empty handler
IntHnd.nextBit:
        ADDQ.L    #4,A0                         ; the next handler
        LSR.B     #1,D0                         ; the next source
        BCC.S     IntHnd.nextBit                ; it does not wait
        MOVEA.L   (A0),A0
        JSR       (A0)
        TST.L     DTskQHdr
        BEQ.S     IntHnd.restoreMode            ; no deferred task
        MOVE.W    32+2(SP),D0                   ; SR in the frame, above the 8 registers and the mode
        ANDI.W    #$700,D0
        BNE.S     IntHnd.restoreMode            ; the interrupted code has a higher level: not now
        BSR.W     DisptchTsk
IntHnd.restoreMode:
        MOVE.B    (SP)+,D0
        BEQ.S     IntHnd.exit                   ; it was 24-bit mode
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)
IntHnd.exit:
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTE

;---------------------------------------------------------------------------------------------------
; LVL2INT                                                                                   $0060D0
;
; The level 4 interrupt: the serial chip (SCC). The chip gives the number of the source, and the
; routine calls its handler from the table Lvl2DT. The names LVL2INT and Lvl2DT come from machines
; in which the SCC has level 2. In the Mac II, level 2 goes to VIA2INT.
;
; In:    (SP)  the exception frame
; Out:   to the handler: A0 = the read address of the channel, A1 = the write address of the
;        channel. The handler can use D0-D3 and A0-A3
; Uses:  none, and what a handler or a deferred task changes, but not D0-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
LVL2INT:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        MOVE.B    MMU32bit,-(SP)                ; the mode of the interrupted code
        BEQ.S     LVL2INT.mode24                ; 24 bits: no change
        MOVEQ     #0,D0                         ; to 24-bit mode
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)
LVL2INT.mode24:
        MOVEA.L   SCCRd,A0
        MOVE.B    (A0),D0                       ; this read only makes sure that the next write selects a register
        MOVEA.L   SCCWr,A1
        MOVE.B    #2,(A1)                       ; select register 2, the interrupt vector
        LEA       Lvl2DT,A2
        ; Bits 1 to 3 of the vector are the source. Sources 0 to 3 are for channel B, and 4 to 7 for
        ; channel A: transmit, external/status, receive and special condition.
        MOVEQ     #$E,D0
        AND.B     (A0),D0
        CMPI.B    #8,D0                         ; channel A?
        BLT.S     LVL2INT.GoLvl2                ; no: B
        ADDQ.W    #2,A0                         ; the addresses of channel A are 2 higher
        ADDQ.W    #2,A1
LVL2INT.GoLvl2:
        ADD.W     D0,D0                         ; 2 times the source becomes 4 times, for a table of longs
        MOVEA.L   0(A2,D0.W),A2
        JSR       (A2)
        TST.L     DTskQHdr
        BEQ.S     LVL2INT.restoreMode           ; no deferred task
        MOVE.W    32+2(SP),D0                   ; SR in the frame, above the 8 registers and the mode
        ANDI.W    #$700,D0
        BNE.S     LVL2INT.restoreMode           ; the interrupted code has a higher level: not now
        BSR.W     DisptchTsk
LVL2INT.restoreMode:
        MOVE.B    (SP)+,D0
        BEQ.S     LVL2INT.exit                  ; it was 24-bit mode
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)
        ; The code continues into SPURIOUS, which has the RTE. SPURIOUS is also the vector of level
        ; 5.
LVL2INT.exit:
        MOVEM.L   (SP)+,D0-D3/A0-A3
SPURIOUS:
        RTE

;---------------------------------------------------------------------------------------------------
; ExtBInt                                                                                   $00612E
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
; Map:   EXTBINT
;---------------------------------------------------------------------------------------------------
ExtBInt:
        MOVE.B    (A0),D0
        LEA       SCCBSts,A3                    ; the last status
        LEA       ExtStsDT,A2                   ; the entry of channel B
        BRA.S     ExtABInt

;---------------------------------------------------------------------------------------------------
; ExtAInt                                                                                   $00613A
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
; Map:   EXTAINT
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
; OneSecInt                                                                                 $006158
;
; The 1-second interrupt of the clock chip. It counts the seconds in Time. If the user set an alarm
; and its time is here, it starts the flash of the Apple menu. Other code does the flash.
;
; In:    A1  VIA1
; Out:   none
; Uses:  D0
; Apple: OS/Clock.a:153-167
; Map:   ONESECINT
;---------------------------------------------------------------------------------------------------
OneSecInt:
        ADDQ.L    #1,Time
        MOVE.B    #1,vIFR(A1)                   ; clear the interrupt (bit ifCA2)
        BCLR      #5,AlarmState                 ; a signal for the flash code, each second
        TST.B     SPVolCtl                      ; bit 7 = the alarm is on
        BPL.S     LVL1RTS                       ; off
        MOVE.L    SPAlarm,D0
        BEQ.S     LVL1RTS                       ; no alarm time
        CMP.L     Time,D0
        BHI.S     LVL1RTS                       ; the alarm time is in the future
        BCLR      #1,AlarmState                 ; 0 = start the flash
LVL2RTS:
LVL1RTS:
        RTS

;---------------------------------------------------------------------------------------------------
; VBLInt                                                                                    $006182
;
; The 60 Hz interrupt of VIA1. Timer 1 of VIA2 makes the signal, and it is not the vertical blank of
; a screen. The routine counts Ticks, examines the stack, and calls the tasks in the VBL queue when
; their time is here. The cursor moves in SLOTVBLINT, at the vertical blank of the primary screen.
; Interrupts are on while the tasks operate. If the next interrupt comes before they are complete,
; the routine counts only Ticks.
;
; In:    A1  VIA1
; Out:   none
; Uses:  D0, A0, A1, and what the tasks change. IntHnd saves the registers that a task can use
; Apple: OS/VerticalRetraceMgr.a:199-262
; Map:   VBLINT
;---------------------------------------------------------------------------------------------------
VBLInt:
        ADDQ.L    #1,Ticks
        MOVE.B    #1<<ifCA1,vIFR(A1)            ; clear the interrupt
        MOVE.W    #$2000,SR                     ; level 1 on: a slow task does not stop Ticks, the clock and the ADB
        BSET      #inVbl,VBLQueue               ; do tasks from the last time continue to operate?
        BNE.S     LVL1RTS                       ; yes: only count
        ; Examine the stack. It becomes larger in the direction of the application heap. StkLowPt
        ; holds its lowest address. If StkLowPt is 0, the routine does not examine the stack.
        MOVE.L    StkLowPt,D0
        BEQ.S     VBLInt.StackOk
        CMPA.L    D0,SP
        BCC.S     VBLInt.CheckStack             ; not lower than before
        MOVE.L    SP,StkLowPt
VBLInt.CheckStack:
        MOVEA.L   ApplZone,A1
        CMPA.L    (A1),SP                       ; bkLim, the end of the application heap
        BCC.S     VBLInt.StackOk                ; the stack is above it: good
        MOVEQ     #dsStknHeap,D0                ; the stack is in the heap. The heap can be bad at this time
        _SysError
        ; Examine each task in the queue.
VBLInt.StackOk:
        MOVE.L    VBLQueue+qHead,D0
        BEQ.S     VBLInt.VBLDone                ; the queue is empty
VBLInt.nextTask:
        MOVEA.L   D0,A0
        SUBQ.W    #1,vblCount(A0)               ; count one tick
        BNE.S     VBLInt.link                   ; its time is not here
        MOVE.L    A0,-(SP)
        MOVEA.L   vblAddr(A0),A1
        JSR       (A1)                          ; call the task. A0 = its queue element
        MOVEA.L   (SP)+,A0
        ; A task that must operate again puts a new number in vblCount. If it does not, remove it
        ; from the queue.
        TST.W     vblCount(A0)
        BNE.S     VBLInt.link
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)
VBLInt.link:
        MOVE.L    (A0),D0                       ; this link is good also after Dequeue
        BNE.S     VBLInt.nextTask
VBLInt.VBLDone:
        BCLR      #inVbl,VBLQueue
        RTS

;---------------------------------------------------------------------------------------------------
; SLOTVBLINT                                                                                $0061E4
;
; Does the work of one VBL of a screen card. It counts the VBLs of the slot in SlotTICKS and calls
; the tasks in the VBL queue of that slot. If the card has the primary screen, the routine also
; moves the cursor. The tasks operate at the level of the slot interrupt.
;
; In:    A1.L  VBL queue header of the slot
;        D0.L  (slot number less 9) * 4
; Out:   none
; Uses:  D0-D3, A0, A3, and what a VBL task changes
; Apple: OS/VerticalRetraceMgr.a:384-404, 229-262
;---------------------------------------------------------------------------------------------------
SLOTVBLINT:
        MOVEA.L   SlotTICKS,A0
        ADDQ.L    #1,0(A0,D0.L)                 ; one more VBL of this slot
        MOVE.L    A1,-(SP)
        MOVEA.L   ScrnVBLPtr,A0                 ; the queue that _AttachVBL selected
        CMPA.L    A0,A1
        BNE.S     SLOTVBLINT.cursorDone         ; not the primary screen
        MOVE.L    JCrsrTask,D0
        BEQ.S     SLOTVBLINT.cursorDone         ; no cursor task
        MOVEA.L   D0,A0
        JSR       (A0)                          ; move the cursor
SLOTVBLINT.cursorDone:
        MOVEA.L   (SP)+,A1
        MOVE.L    qHead(A1),D0
        BEQ.S     SLOTVBLINT.done               ; no tasks
SLOTVBLINT.nextTask:
        MOVEA.L   D0,A0
        SUBQ.W    #1,vblCount(A0)
        BNE.S     SLOTVBLINT.link               ; its time is not here
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   vblAddr(A0),A1
        JSR       (A1)                          ; A0 = the queue element
        MOVEM.L   (SP)+,A0-A1
        ; A task that must operate again puts a new number in vblCount. If it does not, remove it
        ; from the queue.
        TST.W     vblCount(A0)
        BNE.S     SLOTVBLINT.link
        JSR       Dequeue(PC)
SLOTVBLINT.link:
        MOVE.L    vblink(A0),D0                 ; this link is good also after Dequeue
        BNE.S     SLOTVBLINT.nextTask
SLOTVBLINT.done:
        RTS

;---------------------------------------------------------------------------------------------------
; VIA2INT                                                                                   $00622E
;
; The level 2 interrupt: VIA2. Its sources are the slots, the SCSI chip, the sound chip, and its
; timers. The routine calls the handler of one source from the table VIA2DT. The rest of the routine
; has the same steps as IntHnd. The vector of level 3 comes here too.
;
; In:    (SP)  the exception frame
; Out:   to the handler: A1 = VIA2. The handler can use D0-D3 and A0-A3
; Uses:  none, and what a handler or a deferred task changes, but not D0-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
VIA2INT:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        MOVE.B    MMU32bit,-(SP)                ; the mode of the interrupted code
        BEQ.S     VIA2INT.mode24                ; 24 bits: no change
        MOVEQ     #0,D0                         ; to 24-bit mode
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)
VIA2INT.mode24:
        LEA       VIA2DT-4,A0                   ; the loop adds 4 before it looks at a bit
        MOVEA.L   #$50F02000,A1                 ; VIA2
        MOVE.B    vIFR(A1),D0                   ; the sources that wait
        AND.B     vIER(A1),D0                   ; only the enabled ones
        BSET      #7,D0                         ; an end for the loop
VIA2INT.nextBit:
        ADDQ.L    #4,A0                         ; the next handler
        LSR.B     #1,D0                         ; the next source
        BCC.S     VIA2INT.nextBit               ; it does not wait
        MOVEA.L   (A0),A0
        JSR       (A0)
        TST.L     DTskQHdr
        BEQ.S     VIA2INT.restoreMode           ; no deferred task
        MOVE.W    32+2(SP),D0                   ; SR in the frame, above the 8 registers and the mode
        ANDI.W    #$700,D0
        BNE.S     VIA2INT.restoreMode           ; the interrupted code has a higher level: not now
        BSR.W     DisptchTsk
VIA2INT.restoreMode:
        MOVE.B    (SP)+,D0
        BEQ.S     VIA2INT.exit                  ; it was 24-bit mode
        MOVEA.L   JSwapMMU,A0
        JSR       (A0)
VIA2INT.exit:
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTE

;---------------------------------------------------------------------------------------------------
; SLOTINT                                                                                   $006284
;
; The handler for the interrupts of the NuBus slots. Port A of VIA2 has one bit for each slot, 0 =
; this slot interrupts. The routine goes through the slots in the sequence of SlotPrTbl. For each
; slot that interrupts, it calls the routines in the slot queue, until one gives a D0 that is not 0.
; If no routine takes the interrupt, the system stops with the error dsBadSlotInt.
;
; In:    A1.L  VIA2
; Out:   to the routine of the card: A1 = sqParm
; Uses:  D0-D2, A0, A2 and what the routines of the cards change
; Apple: OS/SlotMgr/SlotInterrupts.a:278-288, 379-423 (new code)
;---------------------------------------------------------------------------------------------------
SLOTINT:
        MOVEQ     #0,D0
        MOVE.B    vBufA(A1),D0
SLOTINT.again:
        MOVEA.L   SlotPrTbl,A0
        MOVEQ     #5,D1                         ; 6 slots
SLOTINT.slot:
        MOVE.L    (A0)+,D2                      ; the low word is the slot number less 9
        BTST      D2,D0                         ; BTST uses only the low 5 bits of D2
        BEQ.S     SLOTINT.found                 ; 0 = an interrupt
SLOTINT.nextSlot:
        DBF       D1,SLOTINT.slot
        ; All slots use one flag of VIA2. Clear it and read the slots again: a slot that still
        ; interrupts makes no new edge on the input.
        MOVE.B    #1<<ifCA1,vIFR(A1)
        MOVE.B    vBufA(A1),D0
        ORI.B     #$C0,D0                       ; bits 7 and 6 are not slots
        MOVE.B    D0,D1
        NOT.B     D1
        BNE.S     SLOTINT.again                 ; one more slot interrupts
        RTS
SLOTINT.found:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        LSL.W     #2,D2
        MOVEA.L   SlotQDT,A2
        MOVEA.L   0(A2,D2.W),A2
        MOVE.L    qHead(A2),D0
        BEQ.S     SLOTINT.notFound              ; no routine for this slot
SLOTINT.routine:
        MOVEA.L   D0,A2
        MOVEA.L   sqAddr(A2),A0
        MOVEA.L   sqParm(A2),A1
        MOVE.L    A2,-(SP)
        JSR       (A0)
        MOVEA.L   (SP)+,A2
        TST.W     D0                            ; not 0: this routine did the work
        BNE.S     SLOTINT.handled
        MOVE.L    sqLink(A2),D0
        BNE.S     SLOTINT.routine
SLOTINT.notFound:
        MOVEQ     #dsBadSlotInt,D0
        _SysError
SLOTINT.handled:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        BRA.S     SLOTINT.nextSlot

;---------------------------------------------------------------------------------------------------
; POWEROFF                                                                                  $0062E6
;
; The level 6 interrupt: the power switch. The routine waits, switches the power supply off through
; VIA2, and then stays in a loop until the power is gone. The wait gives a disk drive the time to
; eject its disk (OS/InterruptHandlers.a:350-352, 366-367).
; A fault: the routine does not examine if the user still holds the switch. Then the power comes on
; again (Patches/PatchIIROM.a:1882-1888). System 4.1 waits until the user releases it.
; The routine is also the trap _PowerOff ($A05B).
;
; In:    none
; Out:   does not return
; Uses:  D0, A0
; Doc:   Guide to the Macintosh Family Hardware, chapter 4, VIA2 data register B
;---------------------------------------------------------------------------------------------------
POWEROFF:
        MOVEQ     #$10,D0                       ; D0 = $100000
        SWAP      D0
POWEROFF.wait:
        SUBQ.L    #1,D0
        BNE.S     POWEROFF.wait
        MOVEA.L   #$50F02000,A0                 ; VIA2
        BCLR      #v2PowerOff,vBufB(A0)         ; 0 = power off
        BSET      #v2PowerOff,vDIRB(A0)         ; make the pin an output
POWEROFF.loop:
        BRA.S     POWEROFF.loop

;---------------------------------------------------------------------------------------------------
; DisptchTsk                                                                                $006300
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
; VDISPTCH                                                                                  $006306
;
; Calls all tasks in the deferred task queue, with all interrupts on, and removes them from the
; queue. The interrupt routines come here when the interrupted code has level 0. It does nothing
; during the VBL tasks or during another deferred task. The tasks then wait for the end of a later
; interrupt. Apple corrected two errors of this code in a patch. The routine calls a task before it
; removes it. If the last task of the queue installs its element again, its link points to the
; element, and the loop has no end. If a task before the last one does this, the queue becomes
; empty, and the tasks after it do not operate. Also, a task that an interrupt installs after the
; last Dequeue stays in the queue until the next interrupt. The routine is also the trap $A0B9.
; JDisptch is the entry of this trap in OSTable.
;
; In:    DTQueue  the queue of deferred tasks
; Out:   the interrupt level is 0 if there was a task
; Uses:  D0, A0-A2, and what a deferred task changes
; Apple: OS/DeferredTaskMgr.a:141-159 (the corrected code), Patches/PatchIIROM.a:2940-2989 (the
;        patch for this ROM)
;---------------------------------------------------------------------------------------------------
VDISPTCH:
        BTST      #inVbl,VBLQueue               ; do VBL tasks operate at this time?
        BNE.S     VDISPTCH.exit                 ; yes: the tasks wait
        BSET      #inDTQ,DTQueue                ; does this routine operate already?
        BNE.S     VDISPTCH.exit                 ; yes: it takes the new tasks too
        MOVE.L    DTskQHdr,D0
        BEQ.S     VDISPTCH.clear                ; the queue is empty
        ANDI.W    #$F8FF,SR                     ; all interrupts on
VDISPTCH.task:
        MOVEA.L   D0,A0
        MOVEA.L   dtAddr(A0),A2
        MOVEA.L   dtParm(A0),A1
        MOVE.L    A0,-(SP)                      ; the task is still in the queue
        JSR       (A2)
        MOVEA.L   (SP)+,A0
        LEA       DTQueue,A1
        JSR       Dequeue(PC)
        MOVE.L    dtLink(A0),D0                 ; the link stays after Dequeue
        BNE.S     VDISPTCH.task
VDISPTCH.clear:
        BCLR      #inDTQ,DTQueue
VDISPTCH.exit:
        RTS
