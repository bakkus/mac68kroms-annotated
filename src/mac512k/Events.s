; Events.s
; Operating System Event Manager
; $00377C-$0038D4

PostEvent:
        MOVE.W    SysEvtMask,D2
        MOVE.W    A0,D1
        BTST.L    D1,D2
        BNE.S     POSTEVENT_CONT
        MOVEQ     #1,D0
        RTS
POSTEVENT_CONT:
        MOVE.W    SR,-(SP)
        MOVE.L    D0,-(SP)
        MOVE.W    A0,-(SP)
        MOVEA.L   SysEvtBuf,A0
        ADDQ.L    #6,A0
        MOVEQ     #22,D0
        MOVEQ     #-1,D1
        SUBA.W    D0,A0
        MOVE.W    EvtBufCnt,D2
        ORI.W     #$0100,SR
POSTEVENT_SCAN_LOOP:
        ADDA.W    D0,A0
        CMP.W     (A0),D1
        DBEQ      D2,POSTEVENT_SCAN_LOOP
        LEA       EventQueue,A1
        BEQ.S     POSTEVENT_FILL
        MOVEA.L   2(A1),A0
        MOVE.L    (A0),2(A1)
        ADDQ.L    #6,A0
POSTEVENT_FILL:
        MOVE.W    (SP)+,(A0)
        MOVE.L    (SP)+,2(A0)
        BSR.S     FILL_EVENT_FIELDS
        SUBQ.L    #6,A0
        MOVE.W    #4,4(A0)
        JSR       Enqueue(PC)
        MOVE.W    (SP)+,SR
        MOVEQ     #0,D0
        RTS
FILL_EVENT_FIELDS:
        MOVE.L    Ticks,6(A0)
        MOVE.L    Mouse,$A(A0)
        MOVE.W    ($017A).W,D1
        ROL.W     #1,D1
        MOVE.B    D1,$E(A0)
        MOVE.B    MBState,$F(A0)
        RTS
OSEventAvail:
        LEA       EventQueue,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$0100,SR
        MOVE.L    2(A1),D1
        BEQ.S     OSEVENT_NOMATCH
OSEVENT_WALK:
        MOVEA.L   D1,A1
        MOVE.W    6(A1),D1
        BTST.L    D1,D0
        BNE.S     OSEVENT_RETURN
        MOVE.L    (A1),D1
        BNE.S     OSEVENT_WALK
OSEVENT_NOMATCH:
        AND.W     SysEvtMask,D0
        TST.W     KeyLast
        BEQ.S     OSEVENT_NONE
        BTST.B    #5,D0
        BEQ.S     OSEVENT_NONE
        MOVE.L    Ticks,D1
        MOVE.L    D1,D2
        SUB.L     KeyTime,D1
        CMP.W     KeyThresh,D1
        BLT.S     OSEVENT_NONE
        SUB.L     KeyRepTime,D2
        CMP.W     KeyRepThresh,D2
        BLT.S     OSEVENT_NONE
        MOVE.L    Ticks,KeyRepTime
        MOVE.L    A0,-(SP)
        MOVEA.W   #5,A0
        MOVEQ     #0,D0
        MOVE.W    KeyLast,D0
        BSR.W     PostEvent
        MOVEA.L   A0,A1
        MOVEA.L   (SP)+,A0
OSEVENT_RETURN:
        MOVE.W    (SP)+,SR
        MOVEQ     #4,D0
        MOVEM.L   A0-A1,-(SP)
        ADDQ.L    #6,A1
OSEVENT_COPY_LOOP:
        MOVE.L    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BNE.S     OSEVENT_COPY_LOOP
        MOVEM.L   (SP)+,A0-A1
        RTS
OSEVENT_NONE:
        BSR.W     FILL_EVENT_FIELDS
        MOVE.W    (SP)+,SR
        CLR.W     (A0)
        CLR.L     2(A0)
        MOVEQ     #-1,D0
        RTS
GetOSEvent:
        BSR.W     OSEventAvail
        BNE.S     GETOSEVENT_DONE
        MOVEA.L   A1,A0
        LEA       EventQueue,A1
        BSR.S     DEQUEUE_INVALIDATE
        MOVEQ     #0,D0
GETOSEVENT_DONE:
        RTS
DEQUEUE_INVALIDATE:
        JSR       Dequeue(PC)
        MOVE.W    #$FFFF,6(A0)
        RTS
FlushEvents:
        MOVE.W    SR,-(SP)
        MOVEM.L   D3-D4,-(SP)
        MOVE.L    D0,D1
        SWAP      D1
        MOVE.W    D0,D4
        LEA       EventQueue,A1
        ORI.W     #$0100,SR
        MOVE.L    2(A1),D3
        BEQ.S     FLUSH_QUEUE_EMPTY
FLUSH_WALK_LOOP:
        MOVEA.L   D3,A0
        MOVE.L    (A0),D3
        MOVE.W    6(A0),D2
        BTST.L    D2,D1
        BNE.S     FLUSH_EXIT
        BTST.L    D2,D4
        BEQ.S     FLUSH_NEXT_ENTRY
        BSR.S     DEQUEUE_INVALIDATE
FLUSH_NEXT_ENTRY:
        TST.L     D3
        BNE.S     FLUSH_WALK_LOOP
FLUSH_QUEUE_EMPTY:
        MOVEQ     #0,D2
FLUSH_EXIT:
        MOVEM.L   (SP)+,D3-D4
        MOVE.W    D2,D0
        RTE
