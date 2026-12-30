; VBLCORE.s
; The traps _VInstall and _VRemove, and the 60 Hz interrupt (OS/VerticalRetraceMgr.a)
; $0052E4-$0053B8
;
; The start of IntHnd.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VInstall                                                                                  $0052E4
;
; The trap _VInstall ($A033): adds a task to the VBL queue. The caller can give a phase. Tasks with
; equal counts can then operate in different ticks.
;
; Map:   VINSTALL and VBLCORE
; In:    A0    the queue element: vblAddr, vblCount and vblPhase
; Out:   D0.L  noErr, or vTypErr if qType is not vType
; Uses:  D0-D2, A1
; Apple: OS/VerticalRetraceMgr.a:87-157
;---------------------------------------------------------------------------------------------------
VInstall:
VBLCORE:
        LEA       VBLQueue,A1
        CMPI.W    #vType,qType(A0)
        BNE.S     VTypeError
        MOVE.W    vblCount(A0),D1
        BEQ.S     VInstall.QueueIt              ; count 0: ignore the phase
        TST.W     vblPhase(A0)
        BEQ.S     VInstall.QueueIt              ; no phase: the first time is after vblCount ticks
        ; Calculate Ticks MOD vblCount. The quotient can be more than 16 bits, thus 2 divisions are
        ; necessary. The first divides the high word. The next one divides the remainder together
        ; with the low word.
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVE.L    Ticks-VBLQueue(A1),D0         ; Ticks is 10 bytes after the queue header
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
        ; Ticks MOD vblCount is the phase. For this, the phase must be less than vblCount, and the
        ; task must write the same count again each time.
        SUB.W     vblPhase(A0),D0
        NEG.W     D0
        BPL.S     VInstall.PhaseDone            ; not negative
        ADD.W     D1,D0                         ; add one full count
VInstall.PhaseDone:
        ADD.W     D0,vblCount(A0)
        MOVE.W    (SP)+,SR
VInstall.QueueIt:
        JSR       ENQUEUE(PC)                   ; _Enqueue
        MOVEQ     #noErr,D0
        RTS
VTypeError:
        ; _VRemove also comes here for a wrong type.
        MOVEQ     #vTypErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; VRemove                                                                                   $005334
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
        JSR       DEQUEUE(PC)
        MOVEA.L   (SP)+,A1
AnRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; VBLInt                                                                                    $00534A
;
; The 60 Hz interrupt, from the input CA1 of the VIA. It is not the frame of the display. It counts
; Ticks, examines the stack, moves the cursor, and calls the tasks in the VBL queue when their time
; is here. Interrupts are on while the tasks operate. If the next interrupt comes before they are
; complete, it counts only Ticks.
;
; In:    A1  the VIA
; Out:   none
; Uses:  D0-D3, A0, A1, and what the tasks change. Lvl1VIAInt saves the registers that a task can
;        use
; Apple: OS/VerticalRetraceMgr.a:199-262. There, DoVBLTask calls JCrsrTask (line 394)
;---------------------------------------------------------------------------------------------------
VBLInt:
        ADDQ.L    #1,Ticks
        MOVE.B    #1<<ifCA1,vIFR(A1)            ; clear the interrupt
        BSET      #inVbl,VBLQueue               ; do tasks from the last time continue to operate?
        BNE.S     AnRTS                         ; yes: only count
        MOVE.W    #$2000,SR                     ; all interrupts on
        ; Examine the stack. It becomes larger in the direction of the application heap. StkLowPt
        ; holds its lowest address. If StkLowPt is 0, the routine does not examine the stack.
        MOVE.L    StkLowPt,D0
        BEQ.S     VBLInt.stackOK
        CMPA.L    D0,SP
        BCC.S     VBLInt.CheckStack             ; not lower than before
        MOVE.L    SP,StkLowPt
VBLInt.CheckStack:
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
VBLInt.tasks:
        LEA       VBLQueue,A1
        LEA       qHead(A1),A0
VBLInt.VBLloop:
        MOVE.L    (A0),D0
        BEQ.S     VBLInt.VBLDone                ; the queue is empty
        MOVEA.L   D0,A0
        SUBQ.W    #1,vblCount(A0)               ; count one tick
        BNE.S     VBLInt.VBLloop                ; its time is not here
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)
        MOVEA.L   vblAddr(A0),A1
        JSR       (A1)                          ; call the task. A0 = its queue element
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        ; A task that must operate again puts a new number in vblCount. If it does not, remove it
        ; from the queue.
        TST.W     vblCount(A0)
        BNE.S     VBLInt.VBLloop
        JSR       DEQUEUE(PC)
        BRA.S     VBLInt.VBLloop
VBLInt.VBLDone:
        BCLR      #inVbl,(A1)
        RTS
