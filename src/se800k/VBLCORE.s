; VBLCORE.s
; The traps _VInstall and _VRemove (OS/VerticalRetraceMgr.a)
; $002C50-$002CB6
;
; The start of IntHnd.s also tells about this file.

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
        BEQ.S     VInstall.QueueIt              ; count 0: ignore the phase
        TST.W     vblPhase(A0)
        BEQ.S     VInstall.QueueIt              ; no phase: the first time is after vblCount ticks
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
