; QSTUFF.s
; Enqueue and Dequeue
; $000B20-$000B94
;
; The OS queue primitives. A queue header is 10 bytes:
;
;     0      qFlags, a word. Enqueue and Dequeue do not change it. The vertical-blank
;            handler uses bit 6 of the first byte as its busy flag.
;     2      qHead, a long. The first element, or nil when the queue is empty.
;     6      qTail, a long. The last element, or nil when the queue is empty.
;
; Each element starts with qLink, a long, the next element or nil. Enqueue and Dequeue
; disable interrupts at level 3, then return with RTE. The status word pushed on entry
; sits above the return address of the JSR that called them, so RTE restores that
; status, including the previous interrupt mask, and returns to the caller. The
; condition codes are the saved ones. Dequeue's result is in D0.
;
; Doc:   Inside Macintosh Vol II, OS Utilities, Queue Manipulation
; Apple: OS/Queue.a. The later source restores SR and returns with RTS

;---------------------------------------------------------------------------------------------------
; Enqueue                                                                                   $000B20
;
; Appends the element in A0 to the queue headed by A1. The new element's qLink is nil.
; An empty queue gets the element as both head and tail. Otherwise the old tail's qLink
; points at the new element, and qTail moves to it.
;
; In:    A0  the element
;        A1  the queue header
; Out:   A1  the queue header, as on entry
; Uses:  none
; Doc:   Inside Macintosh Vol II, OS Utilities, Queue Manipulation
; Apple: OS/Queue.a
;---------------------------------------------------------------------------------------------------
Enqueue:
        MOVE.W    SR,-(SP)
        ADDQ.W    #2,A1                         ; A1 = qHead
        ORI.W     #$0300,SR                     ; interrupt mask 3: no VIA or SCC interrupt
        CLR.L     (A0)                          ; the new element is the tail
        TST.L     (A1)+                         ; empty? A1 then = qTail
        BNE.S     ENQ_APPEND_TAIL
        MOVE.L    A0,(A1)                       ; qTail
        MOVE.L    A0,-(A1)                      ; qHead
        BRA.S     ENQ_DONE
ENQ_APPEND_TAIL:
        MOVE.L    A2,-(SP)
        MOVEA.L   (A1),A2                       ; the old tail
        MOVE.L    A0,(A2)                       ; its qLink
        MOVE.L    A0,(A1)                       ; qTail
        MOVEA.L   (SP)+,A2
        SUBQ.W    #4,A1                         ; back to qHead
ENQ_DONE:
        SUBQ.W    #2,A1                         ; back to the header
        RTE

;---------------------------------------------------------------------------------------------------
; Dequeue                                                                                   $000B44
;
; Removes the element in A0 from the queue headed by A1. The removed element's qLink is
; left as it was, so a walker can read the next element after the call. The vertical-blank
; handler does that. An element that is not in the queue, including an empty queue, returns
; qErr.
;
; In:    A0    the element
;        A1    the queue header
; Out:   D0.L  noErr, or qErr (-1) if the element is not in the queue
;        A1    unchanged
; Uses:  D0
; Doc:   Inside Macintosh Vol II, OS Utilities, Queue Manipulation
; Apple: OS/Queue.a
;---------------------------------------------------------------------------------------------------
Dequeue:
        MOVE.W    SR,-(SP)
        MOVEM.L   A2-A3,-(SP)
        ORI.W     #$0300,SR                     ; interrupt mask 3
        MOVEA.L   qHead(A1),A2
        MOVEA.L   A2,A3                         ; A3 = this element, A2 = the one before it
DEQ_SEARCH_LOOP:
        CMPA.L    A3,A0
        BEQ.S     DEQ_UNLINK
        MOVEA.L   A3,A2
        MOVEA.L   (A2),A3                       ; next qLink
        CMPA.L    qTail(A1),A2                  ; that was the last element
        BNE.S     DEQ_SEARCH_LOOP
        MOVEQ     #-1,D0                        ; qErr
        BRA.S     DEQ_RETURN
DEQ_UNLINK:
        CMPA.L    A2,A3                         ; head: the search started with A2 = A3
        BNE.S     DEQ_UNLINK_MID
        MOVE.L    (A2),qHead(A1)
        BNE.S     DEQ_SUCCESS                   ; the queue still has an element
        CLR.L     qTail(A1)
DEQ_SUCCESS:
        MOVEQ     #0,D0                         ; noErr
DEQ_RETURN:
        MOVEM.L   (SP)+,A2-A3
        RTE
DEQ_UNLINK_MID:
        MOVE.L    (A3),(A2)                     ; previous qLink skips the element
        CMPA.L    qTail(A1),A3
        BNE.S     DEQ_SUCCESS
        MOVE.L    A2,qTail(A1)                  ; the previous element is the new tail
        BRA.S     DEQ_SUCCESS

;---------------------------------------------------------------------------------------------------
; InitQueuePrim                                                                             $000B8A
;
; Makes a queue header empty: qFlags, qHead and qTail are zero. Not a trap. The trap
; _InitQueue is the File Manager's FInitQueue. Boot calls this for the VBL queue.
;
; In:    A1  the queue header
; Out:   A1  the queue header, as on entry
; Uses:  none
; Apple: OS/Queue.a
;---------------------------------------------------------------------------------------------------
InitQueuePrim:
        CLR.W     (A1)+                         ; qFlags
        CLR.L     (A1)+                         ; qHead
        CLR.L     (A1)                          ; qTail
        SUBQ.W    #6,A1
        RTS
