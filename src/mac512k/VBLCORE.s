; VBLCORE.s
; Vertical retrace tasks, VInstall and VRemove
; $000CEA-$000D38

VInstall:
        CMPI.W    #1,4(A0)
        BEQ.S     VINSTALL_SYNC
VINSTALL_TYPERR:
        MOVEQ     #-2,D0
        RTS
VINSTALL_SYNC:
        MOVE.W    $A(A0),D1
        BEQ.S     VINSTALL_ENQUEUE
        MOVE.L    Ticks,D0
        DIVU.W    D1,D0
        SWAP      D0
        MOVE.W    $C(A0),D1
        BEQ.S     VINSTALL_ENQUEUE
        SUB.W     D1,D0
        ADDQ.W    #1,D0
        BPL.S     VINSTALL_PHASE_OK
        NEG.W     D0
VINSTALL_PHASE_OK:
        ADD.W     D0,$A(A0)
VINSTALL_ENQUEUE:
        LEA       VBLQueue,A1
        JSR       Enqueue(PC)
        MOVEQ     #0,D0
        RTS
VRemove:
        CMPI.W    #1,4(A0)
        BNE.S     VINSTALL_TYPERR
        MOVE.L    A1,-(SP)
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)
        MOVEA.L   (SP)+,A1
        RTS
