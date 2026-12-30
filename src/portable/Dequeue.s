; Dequeue.s
; Glue for C: calls _Dequeue
; $0173DC-$0173E8
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; Dequeue                                                                                   $0173DC
;
; Glue for C: calls _Dequeue.
;
; Map:   Dequeue
; In:    4(SP).L  the element
;        8(SP).L  the queue
; Out:   D0.W  0, or qErr: the element is not in the queue
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
Dequeue:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        _Dequeue
        RTS
