; IntHnd.s
; VIA and SCC interrupt handlers
; $000B94-$000CEA
;
; Level 1 is the VIA, autovector AutoInt1 at $64. Level 2 is the SCC, autovector AutoInt2
; at $68. Level 3 is both at once, autovector $6C, and boot points it at the RTE below.
;
; THE VIA. Lvl1DT has one long for each bit of the interrupt flag register. The scan
; starts at KeyThresh, four bytes before Lvl1DT, and adds 4 before it tests a bit, so
; bit 0 calls the first long. It calls only the lowest bit that is set and enabled.
; Boot fills the table with an RTS, then stores the two handlers in this file:
;
;     bit 0   ifCA2    one-second clock, OneSecInt_VIA. Cleared by writing 1 to vIFR.
;     bit 1   ifCA1    vertical blank, VBLInt_VIA. Cleared by writing 2 to vIFR.
;     bit 2   ifSR     the keyboard shift register. InitKeyboard stores its handler
;                      at Lvl1DT+8. The other bits stay an RTS.
;
; A handler may use D0-D3 and A0-A3. It returns with RTS. A1 is the VIA.
;
; THE SCC. Lvl2DT has eight longs. The handler reads RR2 and uses bits 3 to 1: transmit,
; external/status, receive, and special condition, first for channel B and then for
; channel A. Bit 3 set means channel A, and the read and write pointers move up by 2.
; The serial drivers replace the entries they own. The external/status handlers in this
; file are ExtBInt and ExtAInt. Each keeps the last RR0 in SCCBSts or SCCASts and calls
; one of two longs. The second long, four bytes on, is only for a change of bit 3 alone,
; data carrier detect. Boot points those DCD entries at the mouse routines in CRSRCORE.s.
; Channel A DCD is the horizontal quadrature, channel B DCD the vertical.
;
; THE VERTICAL BLANK. Sixty times a second, on the original Macintosh. VBLInt counts
; Ticks, watches the stack, runs the cursor task, and walks VBLQueue. A task element is
; qLink, qType, vblAddr, vblCount, vblPhase, as in VBLCORE.s. The count is decremented.
; At 0 the task runs. If it does not store a new count, it is removed. Its qLink is left
; intact, so the walk continues. While the tasks run, the interrupt mask is 0. If the
; next blank arrives first, the handler only counts Ticks.
;
; Doc:   Guide to the Macintosh Family Hardware, interrupts; Inside Macintosh Vol III,
;        the VIA and the SCC
; Apple: OS/InterruptHandlers.a and OS/VerticalRetraceMgr.a. The later handlers add the
;        alarm, the Time Manager and the ADB

;---------------------------------------------------------------------------------------------------
; Lvl1Int_VIA                                                                               $000B94
;
; The level-1 autovector. Reads the VIA interrupt flag register, keeps the bits that are
; enabled, and calls one handler from Lvl1DT.
;
; In:    the exception frame
; Out:   to the handler: A1 = the VIA. The handler may use D0-D3 and A0-A3
; Uses:  none, besides what the handler changes
;---------------------------------------------------------------------------------------------------
Lvl1Int_VIA:
        MOVEM.L   D0-D3/A0-A3,-(SP)
VIA_DISPATCH:
        LEA       KeyThresh,A0                  ; four bytes before Lvl1DT; the loop steps first
        MOVEA.L   VIA,A1
        MOVE.B    vIFR(A1),D0
        AND.B     vIER(A1),D0                   ; flags that are enabled
        BSET.B    #7,D0                         ; a stop for the scan. Slot 7 is an RTS
VIA_SCAN_NEXT:
        ADDQ.L    #4,A0
        LSR.B     #1,D0                         ; next flag into the carry, lowest bit first
        BCC.S     VIA_SCAN_NEXT
        MOVEA.L   (A0),A0
        JSR       (A0)
LVL1_RETURN:
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTE

;---------------------------------------------------------------------------------------------------
; Lvl2Int_SCC                                                                               $000BBC
;
; The level-2 autovector. The first read drops whatever register was selected and puts the
; pointer back at register 0. Writing 2 then reads RR2. Bits 3 to 1, times 4, are the
; long in Lvl2DT. A value of 8 or more is channel A.
;
; In:    the exception frame
; Out:   to the handler: A0 = SCC read, A1 = SCC write, of the channel that interrupted
; Uses:  none, besides what the handler changes
;---------------------------------------------------------------------------------------------------
Lvl2Int_SCC:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        MOVEA.L   SCCRd,A0                      ; read base, channel B, $9FFFF8
        MOVE.B    (A0),D0                       ; discarded; the register pointer returns to 0
        MOVEA.L   SCCWr,A1                      ; write base, channel B, $BFFFF9
        MOVE.B    #2,(A1)                       ; WR0 selects register 2
        LEA       Lvl2DT,A2
        MOVEQ     #14,D0                        ; bits 3 to 1
        AND.B     (A0),D0                       ; RR2, and the pointer returns to 0
        CMPI.B    #8,D0                         ; bit 3: channel A
        BLT.S     SCC_DISPATCH_JMP
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
SCC_DISPATCH_JMP:
        ADD.W     D0,D0                         ; bits 3 to 1 are already even; times 2 is a long
        MOVEA.L   0(A2,D0.W),A2
        JSR       (A2)
        MOVEM.L   (SP)+,D0-D3/A0-A3

;---------------------------------------------------------------------------------------------------
; Spurious_IntVIAandSCC                                                                     $000BEC
;
; Boot stores this address at $6C, the level-3 autovector. A level-2 interrupt also returns
; through it: the handler above falls into this RTE.
;
; In:    the exception frame
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
Spurious_IntVIAandSCC:
        RTE

;---------------------------------------------------------------------------------------------------
; ExtBInt_StatusChngSCC                                                                     $000BEE
;
; External/status interrupt on SCC channel B, the printer port. Shares the compare below.
; The two longs at ExtStsDT are the ordinary change and, four bytes later, DCD alone.
;
; In:    A0  SCC read, channel B
;        A1  SCC write, channel B
; Out:   as ExtAInt
; Uses:  D0, D1, A2, A3
;---------------------------------------------------------------------------------------------------
ExtBInt_StatusChngSCC:
        LEA       SCCBSts,A3                    ; previous RR0
        LEA       ExtStsDT,A2
        BRA.S     EXTSTATUS_DISPATCH

;---------------------------------------------------------------------------------------------------
; ExtAInt_StatusChngSCC                                                                     $000BF8
;
; External/status interrupt on SCC channel A, the modem port. The changed bits are the
; exclusive-or of the new RR0 and the saved one. Writing $10 is the SCC command that
; resets the external/status interrupt. If the only changed bit is bit 3, data carrier
; detect, the handler is the next long. Boot puts the mouse routines there.
;
; In:    A0  SCC read of this channel
;        A1  SCC write of this channel
; Out:   to the handler: D0.B = the new RR0, D1.B = the bits that changed
; Uses:  D0, D1, A2, A3
;---------------------------------------------------------------------------------------------------
ExtAInt_StatusChngSCC:
        LEA       SCCASts,A3
        LEA       ($02C6).W,A2                  ; channel A pair, eight bytes after ExtStsDT
EXTSTATUS_DISPATCH:
        MOVE.B    (A0),D0                       ; RR0, register pointer is 0
        MOVE.B    (A3),D1
        EOR.B     D0,D1                         ; bits that changed
        MOVE.B    D0,(A3)
        MOVE.B    #$10,(A1)                     ; reset external/status interrupts
        CMPI.B    #8,D1                         ; only bit 3, DCD
        BNE.S     EXTSTATUS_RESET
        ADDQ.W    #4,A2
EXTSTATUS_RESET:
        MOVEA.L   (A2),A2
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; OneSecInt_VIA                                                                             $000C18
;
; The one-second interrupt, VIA CA2. Counts Time and clears the flag.
;
; In:    A1  the VIA
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
OneSecInt_VIA:
        ADDQ.L    #1,Time
        MOVE.B    #1,vIFR(A1)                   ; clear ifCA2, bit 0
ONESEC_DONE:
        RTS

;---------------------------------------------------------------------------------------------------
; VBLInt_VIA                                                                                $000C24
;
; The vertical-blank interrupt, VIA CA1. Counts Ticks, then drops the interrupt mask to 0
; so a long task does not block the clock, the SCC, or the next blank. Bit 6 of the first
; byte of VBLQueue is the busy flag. If it is already set, the handler only counts.
;
; The stack grows down toward the application heap. StkLowPt is the lowest stack address
; seen, and 0 means the check is off. If the stack pointer is below the zone's bkLim, the
; first long of ApplZone, the stack has entered the heap and the handler calls _SysError
; with dsStknHeap (28).
;
; JCrsrTask runs on every blank. The mouse button is read on even ticks only, from VIA
; port B bit 3 at $EFE1FE. That bit is 0 when the button is down. A press or a release
; posts mouse-down (1) or mouse-up (2) after at least three ticks, and the elapsed ticks
; are added to RndSeed. Every 32 ticks, if JKybdTask is not nil, the keyboard task runs.
;
; In:    A1  the VIA, until the heap check reuses it
; Out:   none
; Uses:  D0-D3, A0, A1, and what the tasks change
; Doc:   Inside Macintosh Vol II, Vertical Retrace Manager
;---------------------------------------------------------------------------------------------------
VBLInt_VIA:
        ADDQ.L    #1,Ticks
        MOVE.B    #2,vIFR(A1)                   ; clear ifCA1, bit 1
        MOVE.W    #$2000,SR                     ; supervisor, interrupt mask 0
        BSET.B    #6,VBLQueue                   ; already inside a blank?
        BNE.S     ONESEC_DONE
        MOVE.L    StkLowPt,D0
        BEQ.S     VBL_CURSOR_TASK               ; 0: do not watch the stack
        CMPA.L    D0,SP
        BCC.W     VBL_CHECK_HEAP                ; not lower than the mark
        MOVE.L    SP,StkLowPt
VBL_CHECK_HEAP:
        MOVEA.L   ApplZone,A1
        CMPA.L    (A1),SP                       ; bkLim, the end of the application heap
        BCC.W     VBL_CURSOR_TASK
        MOVEQ     #28,D0                        ; dsStknHeap
        _SysError
VBL_CURSOR_TASK:
        MOVEA.L   JCrsrTask,A0
        JSR       (A0)
        BTST.B    #0,Ticks+3                    ; low byte of Ticks: odd blanks skip the button
        BNE.S     VBL_TASK_QUEUE
        MOVEQ     #1,D0                         ; mouse-down, if port B bit 3 is 0
        MOVE.B    ($00EFE1FE).L,D2              ; VIA port B. Bit 3 is the mouse button
        ASL.B     #4,D2                         ; bit 3 into the sign bit
        BPL.S     VBL_CHECK_BTN_CHG             ; button down
        MOVEQ     #2,D0                         ; button up: mouse-up
VBL_CHECK_BTN_CHG:
        MOVE.B    MBState,D1
        EOR.B     D2,D1
        BPL.S     VBL_BTN_DONE                  ; the sign bit did not change
        MOVE.L    Ticks,D1
        SUB.L     MBTicks,D1
        CMPI.L    #$3,D1                        ; ignore a change sooner than three ticks
        BLT.S     VBL_BTN_DONE
        ADD.L     D1,RndSeed
        MOVE.L    Ticks,MBTicks
        ANDI.B    #$80,D2
        MOVE.B    D2,MBState                    ; bit 7 set = button up
        MOVEA.L   D0,A0                         ; PostEvent takes the event code in A0
        MOVEQ     #0,D0                         ; and the message in D0
        _PostEvent
VBL_BTN_DONE:
        MOVE.B    Ticks+3,D0
        ANDI.B    #$1F,D0                       ; once each 32 ticks
        BNE.S     VBL_TASK_QUEUE
        MOVE.L    JKybdTask,D0
        BEQ.S     VBL_TASK_QUEUE
        MOVEA.L   D0,A0
        JSR       (A0)
VBL_TASK_QUEUE:
        MOVE.L    VBLQueue+qHead,D0
        BEQ.S     VBL_TASKS_DONE
VBL_TASK_LOOP:
        MOVEA.L   D0,A0
        SUBQ.W    #1,vblCount(A0)
        BNE.S     VBL_TASK_NEXT
        MOVE.L    A0,-(SP)
        MOVEA.L   vblAddr(A0),A1
        JSR       (A1)
        MOVEA.L   (SP)+,A0
        TST.W     vblCount(A0)                  ; the task stores a new count if it stays queued
        BNE.S     VBL_TASK_NEXT
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)                   ; qLink of A0 is left in place
VBL_TASK_NEXT:
        MOVE.L    (A0),D0
        BNE.S     VBL_TASK_LOOP
VBL_TASKS_DONE:
        BCLR.B    #6,VBLQueue
        RTS
