; MFSQueue.s
; File system queue
; $0038D4-$0039B8

FSQUEUE_CLR_OFFLINE:
        BCLR.B    #$0A,D1
FSQUEUE_SETUP:
        MOVE.L    ($03E2).W,D2
        BLE.S     FSCall
        MOVEA.L   D2,A1
        JSR       (A1)
FSCall:
        MOVE.W    #1,$10(A0)
        MOVE.W    D1,6(A0)
        MOVE.L    (SP)+,8(A0)
        MOVE.W    #5,4(A0)
        BTST.B    #$0A,D1
        BEQ.S     FSCALL_CONT
        TST.B     ($0349).W
        BEQ.S     FSQUEUE_ENQUEUE
        BRA.S     FSQUEUE_FCALL_NOCMD
FSCALL_CONT:
        CLR.L     $C(A0)
FSQUEUE_FCALL_NOCMD:
        MOVE.L    A0,-(SP)
        BSR.S     FSQUEUE_ENQUEUE
        MOVEA.L   (SP)+,A0
FSCALL_WAIT:
        MOVE.W    $10(A0),D0
        BGT.S     FSCALL_WAIT
        CMPI.W    #$FFCB,D0
        BNE.S     FSQUEUE_WAIT_NODSKHOOK
        MOVE.L    ($03EA).W,-(SP)
        BGT.S     FSQUEUE_WAIT_NODSKHOOK
        ADDQ.W    #4,SP
FSQUEUE_WAIT_NODSKHOOK:
        RTS
FSQUEUE_ENQUEUE:
        LEA       ($0360).W,A1
        JSR       Enqueue(PC)
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
FSQUEUE_TRY_LOCK:
        BSET.B    #0,($0360).W
        BEQ.S     FSQUEUE_DISPATCH
        MOVEQ     #0,D0
        RTE
FSQUEUE_DISPATCH:
        MOVE.W    (SP)+,SR
        MOVEA.L   ($0362).W,A0
        MOVEA.L   8(A0),A1
        MOVEM.L   D3-D7/A2-A6,-(SP)
        JSR       (A1)
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
FSQUEUE_DONE:
        MOVE.L    ($03E6).W,D2
        BLE.S     FSQUEUE_DEQUEUE
        MOVEA.L   D2,A1
        JSR       (A1)
FSQUEUE_DEQUEUE:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        CLR.W     ($0360).W
        MOVEA.L   ($0362).W,A0
        CMPI.W    #5,4(A0)
        BNE.W     LG2PHYS_ERR
        MOVE.L    (A0),($0362).W
        BNE.S     FSQUEUE_RESTORED_SR
        CLR.L     ($0366).W
FSQUEUE_RESTORED_SR:
        MOVE.W    (SP)+,SR
        MOVE.W    D0,$10(A0)
        MOVE.L    $C(A0),D1
        BEQ.S     FSQUEUE_COMPLETE
        MOVEA.L   D1,A1
        TST.W     D0
        JSR       (A1)
FSQUEUE_COMPLETE:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        TST.L     ($0362).W
        BNE.S     FSQUEUE_TRY_LOCK
        RTE
InitQueue:
FInitQueue:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVE.L    ($0362).W,D0
        BEQ.S     FSQUEUE_CHK_MORE
        MOVEA.L   D0,A0
        CLR.L     (A0)
        MOVE.L    A0,($0366).W
FSQUEUE_CHK_MORE:
        MOVEQ     #0,D0
        RTE
