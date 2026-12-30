; QSTUFF.s
; Enqueue and Dequeue
; $000B20-$000B94

Enqueue:
        MOVE.W    SR,-(SP)
        ADDQ.W    #2,A1
        ORI.W     #$0300,SR
        CLR.L     (A0)
        TST.L     (A1)+
        BNE.S     ENQ_APPEND_TAIL
        MOVE.L    A0,(A1)
        MOVE.L    A0,-(A1)
        BRA.S     ENQ_DONE
ENQ_APPEND_TAIL:
        MOVE.L    A2,-(SP)
        MOVEA.L   (A1),A2
        MOVE.L    A0,(A2)
        MOVE.L    A0,(A1)
        MOVEA.L   (SP)+,A2
        SUBQ.W    #4,A1
ENQ_DONE:
        SUBQ.W    #2,A1
        RTE
Dequeue:
        MOVE.W    SR,-(SP)
        MOVEM.L   A2-A3,-(SP)
        ORI.W     #$0300,SR
        MOVEA.L   2(A1),A2
        MOVEA.L   A2,A3
DEQ_SEARCH_LOOP:
        CMPA.L    A3,A0
        BEQ.S     DEQ_UNLINK
        MOVEA.L   A3,A2
        MOVEA.L   (A2),A3
        CMPA.L    6(A1),A2
        BNE.S     DEQ_SEARCH_LOOP
        MOVEQ     #-1,D0
        BRA.S     DEQ_RETURN
DEQ_UNLINK:
        CMPA.L    A2,A3
        BNE.S     DEQ_UNLINK_MID
        MOVE.L    (A2),2(A1)
        BNE.S     DEQ_SUCCESS
        CLR.L     6(A1)
DEQ_SUCCESS:
        MOVEQ     #0,D0
DEQ_RETURN:
        MOVEM.L   (SP)+,A2-A3
        RTE
DEQ_UNLINK_MID:
        MOVE.L    (A3),(A2)
        CMPA.L    6(A1),A3
        BNE.S     DEQ_SUCCESS
        MOVE.L    A2,6(A1)
        BRA.S     DEQ_SUCCESS
InitQueuePrim:
        CLR.W     (A1)+
        CLR.L     (A1)+
        CLR.L     (A1)
        SUBQ.W    #6,A1
        RTS
