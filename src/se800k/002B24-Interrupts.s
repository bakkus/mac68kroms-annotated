; 002B24-Interrupts.s
; Interrupt handlers and VBL tasks (OS/InterruptHandlers.a, VerticalRetraceMgr.a)
; $002B24-$002CB6
;
; The interrupts of the VIA and of the serial chip (SCC) come here. The module finds the source of
; the interrupt and calls the handler for it. It has the handlers for the clock and for the vertical
; blank. It also has the traps _VInstall and _VRemove. InitXVectTables in 000048-StartInit.s puts
; the first values into the vectors and into the tables of handlers.
;
; LEVELS.
;
;     1      VIA                    IntHnd, with the table Lvl1DT
;     2      SCC                    LVL2INT, with the table Lvl2DT
;     3      VIA and SCC together   SPURIOUS, only an RTE
;     4-7    programmer's switch    IRQEXCEPTION in 001284-StartErr.s: system error 13
;
; The SCSI chip can also make an interrupt of level 1, but InitVIA stops this interrupt.
;
; THE VIA. Lvl1DT has one handler for each bit of the interrupt register of the VIA.
;
;     bit 0      one second            OneSecInt
;     bit 1      vertical blank        VBLInt
;     bit 2      shift register, ADB   FDBShiftInt in 003306-ADBMgr.s
;     bit 5      timer 2               TimeTimer2Int, the Time Manager, in 01A19C-SCSIMgr.s
;     3, 4, 6    no handler            LVL1RTS
;
; One interrupt calls one handler, which returns with an RTS. If more than one source waits, the
; lowest bit goes first, and the interrupt occurs again for the others. IntHnd and LVL2INT save
; D0-D3 and A0-A3, and a handler can use these registers.
;
; THE SCC. Lvl2DT has 4 handlers for channel B, the printer port, and then 4 for channel A, the
; modem port. Their order is transmit, external/status, receive and special condition. The serial
; drivers and the AppleTalk driver .MPP put their handlers there. The 2 entries for external/status
; stay in this module. ExtBInt and ExtAInt find the bits that changed, and use one more table,
; ExtStsDT.
;
; VBL TASKS. A VBL task is an element of the queue VBLQueue.
;
;     0      qLink, the next task
;     4      qType, always vType
;     6      vblAddr, the routine
;     $A     vblCount, the number of ticks until the call
;     $C     vblPhase, which moves the calls to a different tick
;
; At each vertical blank, VBLInt adds 1 to Ticks, examines the stack and moves the cursor. Then it
; subtracts 1 from the count of each task, and calls a task when its count is 0. The task must write
; a new count. If it does not, VBLInt removes it from the queue. Interrupts are on while the tasks
; operate. If VBLInt starts again before their end, it only adds 1 to Ticks.
;
; OTHER MODULES. InitQueue is here, but Enqueue and Dequeue are in 0029EA-BootBeep.s. OneSecInt
; counts the seconds in Time. The traps that read and set the date are in 009BD8-SysUtil.s.

;---------------------------------------------------------------------------------------------------
; InitQueue                                                                                 $002B24
;
; Makes a queue header empty.
;
; In:    A1  the queue header
; Out:   none. A1 does not change
; Uses:  none
; Apple: OS/Queue.a:198-204
; Map:   INITQUEUE
;---------------------------------------------------------------------------------------------------
InitQueue:
        CLR.W     (A1)+                         ; qFlags
        CLR.L     (A1)+                         ; qHead
        CLR.L     (A1)                          ; qTail
        SUBQ.W    #6,A1
        RTS

;---------------------------------------------------------------------------------------------------
; IntHnd                                                                                    $002B2E
;
; The level 1 interrupt: an interrupt from the VIA. The VIA has 7 sources: the 1-second clock, the
; vertical blank, the keyboard data, the timers and more. The routine calls the handler of one
; source from the table Lvl1DT. If more than one source waits, the lowest bit goes first, and the
; interrupt occurs again for the others.
;
; This ROM has no Deferred Task Manager: the trap _DTInstall ($A082) has no routine. System 7 adds it.
; For this, Apple's patch replaces IntHnd, LVL2INT and SPURIOUS (PatchSEROM.a:4542-5011). At the end
; of an interrupt, the new code calls the tasks in DTQueue.
;
; In:    (SP)  the exception frame
; Out:   to the handler: A1 = the VIA. The handler can use D0-D3 and A0-A3
; Uses:  none, and what the ADB completion routines and the routine in xppHook change, but not D0-D3
;        and A0-A3
; Map:   INTHND and LVL1INT
;---------------------------------------------------------------------------------------------------
IntHnd:
LVL1INT:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        LEA       Lvl1DT-4,A0                   ; the loop adds 4 before it looks at a bit
        MOVEA.L   VIA,A1
        MOVE.B    vIFR(A1),D0                   ; the sources that wait
        AND.B     vIER(A1),D0                   ; only the enabled ones
        BSET      #7,D0                         ; an end for the loop. Slot 7 has an empty handler
IntHnd.nextBit:
        ADDQ.L    #4,A0                         ; the next handler
        LSR.B     #1,D0                         ; the next source
        BCC.S     IntHnd.nextBit                ; it does not wait
        MOVEA.L   (A0),A0
        JSR       (A0)
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTE

;---------------------------------------------------------------------------------------------------
; LVL2INT                                                                                   $002B56
;
; The level 2 interrupt: an interrupt from the serial chip (SCC). The chip gives the number of the
; source. The routine calls its handler from the table Lvl2DT.
;
; In:    (SP)  the exception frame
; Out:   to the handler: A0 = the read address of the channel, A1 = the write address of the
;        channel. The handler can use D0-D3 and A0-A3
; Uses:  none, and what the routine in xppHook changes, but not D0-D3 and A0-A3
; Map:   LVL2INT
;---------------------------------------------------------------------------------------------------
LVL2INT:
        MOVEM.L   D0-D3/A0-A3,-(SP)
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
        BLT.S     LVL2INT.channelB              ; no: B
        ADDQ.W    #2,A0                         ; the addresses of channel A are 2 higher
        ADDQ.W    #2,A1
LVL2INT.channelB:
        ADD.W     D0,D0                         ; 2 times the source becomes 4 times, for a table of longs
        MOVEA.L   0(A2,D0.W),A2
        JSR       (A2)
        ; The code continues into SPURIOUS, which has the RTE.
        MOVEM.L   (SP)+,D0-D3/A0-A3

;---------------------------------------------------------------------------------------------------
; SPURIOUS                                                                                  $002B86
;
; The level 3 interrupt: the VIA and the SCC interrupt at the same time. The routine only returns.
; The interrupt then becomes one of level 2: while the SCC interrupts, the BBU chip removes the signal
; of the VIA. Thus level 3 occurs only for a very short time. LVL2INT also ends here.
;
; In:    (SP)  the exception frame
; Out:   none
; Uses:  none
; Doc:   Guide to the Macintosh Family Hardware, second edition, page 93, table 3-2
; Map:   SPURIOUS
;---------------------------------------------------------------------------------------------------
SPURIOUS:
        RTE

;---------------------------------------------------------------------------------------------------
; ExtBInt                                                                                   $002B88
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
        LEA       ExtStsDT,A2                   ; the 2 handlers for channel B
        BRA.S     ExtABInt

;---------------------------------------------------------------------------------------------------
; ExtAInt                                                                                   $002B94
;
; The handler for an external/status interrupt of SCC channel A: a status line of the modem port
; changed. It finds the bits that changed and calls one of 2 handlers in ExtStsDT. The handler at
; offset 4 is for a change of bit 3 only (data carrier detect). The handler at offset 0 is for all
; other changes.
;
; In:    A0    the read address of the channel
;        A1    the write address of the channel
; Out:   to the handler: D0.B = the new status, D1.B = the enabled bits that changed, A0 and A1 as
;        before
; Uses:  D0-D2, A0-A3, and what the driver and the completion routine change
; Apple: OS/InterruptHandlers.a:1971-1984. The source there has only one handler for each channel
; Map:   EXTAINT
;---------------------------------------------------------------------------------------------------
ExtAInt:
        MOVE.B    (A0),D0                       ; register 0, the status
        LEA       SCCASts,A3                    ; the last status
        LEA       ExtStsDT+8,A2                 ; the 2 handlers for channel A
ExtABInt:
        MOVE.B    #$F,(A1)                      ; select register 15, the mask of the enabled bits
        MOVE.B    (A3),D1
        MOVE.B    D0,(A3)                       ; keep the new status for the next time
        EOR.B     D0,D1                         ; the bits that changed
        AND.B     (A0),D1                       ; only the enabled ones
        CMPI.B    #8,D1                         ; only bit 3, data carrier detect?
        BNE.S     ExtAInt.call                  ; no: the handler at offset 0
        ADDQ.W    #4,A2
ExtAInt.call:
        MOVE.B    #$10,(A1)                     ; command: reset the external/status interrupt
        MOVEA.L   (A2),A2
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; OneSecInt                                                                                 $002BBA
;
; The 1-second interrupt of the clock chip. It counts the seconds in Time. If the user set an alarm
; and its time is here, it starts the flash of the Apple menu. Other code does the flash.
;
; In:    A1  the VIA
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

;---------------------------------------------------------------------------------------------------
; LVL1RTS                                                                                   $002BE2
;
; The empty handler. The start-up code puts it in the table Lvl1DT for the sources that have no
; handler. OneSecInt and VBLInt also return here.
;
; In:    none
; Out:   none
; Uses:  none
; Map:   LVL1RTS and LVL2RTS
;---------------------------------------------------------------------------------------------------
LVL1RTS:
LVL2RTS:
        RTS

;---------------------------------------------------------------------------------------------------
; VBLInt                                                                                    $002BE4
;
; The vertical blank interrupt, 60 times each second. It counts Ticks, examines the stack, moves the
; cursor, and calls the tasks in the VBL queue when their time is here. Interrupts are on while the
; tasks operate. If the next vertical blank comes before they are complete, it counts only Ticks.
;
; In:    A1  the VIA
; Out:   none
; Uses:  D0-D3, A0, A1, and what the tasks change. IntHnd saves the registers that a task can use
; Apple: OS/VerticalRetraceMgr.a:199-262. There, DoVBLTask calls JCrsrTask (line 394)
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
        BEQ.S     VBLInt.stackOK
        CMPA.L    D0,SP
        BCC.S     VBLInt.heap                   ; not lower than before
        MOVE.L    SP,StkLowPt
VBLInt.heap:
        MOVEA.L   ApplZone,A1
        CMPA.L    (A1),SP                       ; bkLim, the end of the application heap
        BCC.S     VBLInt.stackOK                ; the stack is above it: good
        MOVEQ     #dsStknHeap,D0                ; the stack is in the heap. The heap can be bad at this time
        _SysError
VBLInt.stackOK:
        MOVE.L    JCrsrTask,D0
        BEQ.S     VBLInt.tasks                  ; no cursor task
        MOVEA.L   D0,A0
        JSR       (A0)                          ; move the cursor
        ; Examine each task in the queue.
VBLInt.tasks:
        MOVE.L    VBLQueue+qHead,D0
        BEQ.S     VBLInt.done                   ; the queue is empty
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
VBLInt.done:
        BCLR      #inVbl,VBLQueue
        RTS

;---------------------------------------------------------------------------------------------------
; VInstall                                                                                  $002C50
;
; The trap _VInstall: adds a task to the VBL queue. The caller can give a phase. Tasks with equal
; counts can then operate in different ticks.
;
; In:    A0    the queue element: vblAddr, vblCount and vblPhase
; Out:   D0.L  noErr, or vTypErr if qType is not vType
; Uses:  D0-D2, A1
; Name:  Apple, VerticalRetraceMgr.a:118
; Map:   VINSTALL and VBLCORE
; Apple: OS/VerticalRetraceMgr.a:87-157
;---------------------------------------------------------------------------------------------------
VInstall:
VBLCORE:
        CMPI.W    #vType,qType(A0)
        BEQ.S     VInstall.typeOK
VTypeError:
        MOVEQ     #-2,D0                        ; vTypErr: this is not a VBL task
        RTS
VInstall.typeOK:
        MOVE.W    vblCount(A0),D1
        BEQ.S     VInstall.install              ; count 0: ignore the phase
        TST.W     vblPhase(A0)
        BEQ.S     VInstall.install              ; no phase: the first time is after vblCount ticks
        ; Calculate Ticks MOD vblCount. The quotient can be more than 16 bits, thus 2 divisions are
        ; necessary. The first divides the high word. The next one divides the remainder together
        ; with the low word.
        MOVE.W    SR,-(SP)
        ORI.W     #$100,SR                      ; no VBL interrupt while the routine changes the count
        MOVE.L    Ticks,D0
        SWAP      D0
        MOVEQ     #0,D2
        MOVE.W    D0,D2
        DIVU.W    D1,D2
        SWAP      D2                            ; the remainder of the high word
        MOVE.W    D2,D0                         ; goes above the low word
        SWAP      D0
        DIVU.W    D1,D0
        SWAP      D0                            ; D0.W = Ticks MOD vblCount
        ; Add the phase less this number to the count. The task then operates in those ticks where
        ; Ticks MOD vblCount is the phase.
        SUB.W     vblPhase(A0),D0
        NEG.W     D0
        BPL.S     VInstall.add                  ; not negative
        ADD.W     D1,D0                         ; add one full count
VInstall.add:
        ADD.W     D0,vblCount(A0)
        MOVE.W    (SP)+,SR
VInstall.install:
        LEA       VBLQueue,A1
        JSR       Enqueue(PC)
        MOVEQ     #noErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; VRemove                                                                                   $002CA0
;
; The trap _VRemove: removes a task from the VBL queue.
;
; In:    A0    the queue element
; Out:   D0.L  noErr, qErr if the element is not in the queue, or vTypErr if qType is not vType
; Uses:  D0
; Apple: OS/VerticalRetraceMgr.a:168-175
; Map:   VREMOVE
;---------------------------------------------------------------------------------------------------
VRemove:
        CMPI.W    #vType,qType(A0)
        BNE.S     VTypeError
        MOVE.L    A1,-(SP)
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)
        MOVEA.L   (SP)+,A1
CORESTUB:
        RTS
