; QSTUFF.s
; The traps _Enqueue and _Dequeue, and InitQueue (OS/Queue.a)
; $004D3E-$004DB6
;
; These are the routines for the queues of the OS. The file system, the list of volumes, the events,
; the VBL tasks, the deferred tasks and the Device Manager use them. The Power Manager uses them for
; its queue through the traps.
;
; A queue header has the flags in a word, then qHead at 2 and qTail at 6. The first long of an
; element is qLink, the address of the next one, and 0 in the last one. _Enqueue and _Dequeue keep
; out the interrupt levels 1 to 3 while they change a queue. InitQueue, which has no trap, makes an
; empty header.

;---------------------------------------------------------------------------------------------------
; ENQUEUE                                                                                   $004D3E
;
; The trap _Enqueue: adds an element at the end of a queue of the OS.
;
; In:    A0  the element
;        A1  the queue header
; Out:   none
; Uses:  none
; Apple: OS/Queue.a:60-85
; Map:   ENQUEUE and QSTUFF. VectorTable.a:462 puts QSTUFF in queue.a, without a routine
;---------------------------------------------------------------------------------------------------
ENQUEUE:
QSTUFF:
        MOVE.W    SR,-(SP)
        ADDQ.W    #2,A1                         ; A1 = the address of qHead
        ORI.W     #hiIntMask,SR                 ; no interrupts: an interrupt handler can use the same queue
        CLR.L     (A0)                          ; the new element is the last one
        TST.L     (A1)+                         ; is the queue empty? A1 = the address of qTail
        BNE.S     ENQUEUE.DOQINSERT             ; no
        MOVE.L    A0,(A1)                       ; qTail
        MOVE.L    A0,-(A1)                      ; qHead
        BRA.S     ENQUEUE.ENQDONE
ENQUEUE.DOQINSERT:
        MOVE.L    A2,-(SP)
        MOVEA.L   (A1),A2                       ; the last element until this time
        MOVE.L    A0,(A2)                       ; its qLink
        MOVE.L    A0,(A1)                       ; qTail
        MOVEA.L   (SP)+,A2
        SUBQ.W    #4,A1
ENQUEUE.ENQDONE:
        SUBQ.W    #2,A1                         ; the header again
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; DEQUEUE                                                                                   $004D64
;
; The trap _Dequeue: removes an element from a queue of the OS. The link of the removed element does
; not change. The VBL handler at $00534A uses this: it removes an element and then continues with
; its link.
;
; In:    A0    the element
;        A1    the queue header
; Out:   D0.L  noErr, or qErr if the element is not in the queue
; Uses:  D0
; Apple: OS/Queue.a:143-187
; Map:   DEQUEUE
;---------------------------------------------------------------------------------------------------
DEQUEUE:
        MOVE.W    SR,-(SP)
        MOVEM.L   A2-A3,-(SP)
        ORI.W     #hiIntMask,SR                 ; no interrupts: an interrupt handler can use the same queue
        MOVEA.L   qHead(A1),A2
        MOVEA.L   A2,A3                         ; A3 = this element, A2 = the one before it
DEQUEUE.QDELSRCH:
        CMPA.L    A3,A0
        BEQ.S     DEQUEUE.GODEL                 ; found
        MOVEA.L   A3,A2
        MOVEA.L   (A2),A3
        CMPA.L    qTail(A1),A2                  ; was that the last element? An empty queue also ends here, with qTail 0
        BNE.S     DEQUEUE.QDELSRCH
        MOVEQ     #-1,D0                        ; qErr: that was the last element, thus the element is not in the queue
        BRA.S     DEQUEUE.QDONE1
DEQUEUE.GODEL:
        CMPA.L    A2,A3
        BNE.S     DEQUEUE.QUNLINK               ; it is not the first element
        MOVE.L    (A2),qHead(A1)                ; remove the first element
        BNE.S     DEQUEUE.QDELDONE              ; there are more elements
        CLR.L     qTail(A1)                     ; the queue is empty
DEQUEUE.QDELDONE:
        MOVEQ     #noErr,D0
DEQUEUE.QDONE1:
        MOVEM.L   (SP)+,A2-A3
        MOVE.W    (SP)+,SR
        RTS
DEQUEUE.QUNLINK:
        MOVE.L    (A3),(A2)                     ; the element before it points to the element after it
        CMPA.L    qTail(A1),A3
        BNE.S     DEQUEUE.QDELDONE              ; it is not the last element
        MOVE.L    A2,qTail(A1)
        BRA.S     DEQUEUE.QDELDONE

;---------------------------------------------------------------------------------------------------
; InitQueue                                                                                 $004DAC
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
