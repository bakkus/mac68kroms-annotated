; Enqueue.s
; Glue for C: calls _Enqueue
; $0173D0-$0173DC
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; Enqueue                                                                                   $0173D0
;
; Glue for C: calls _Enqueue.
;
; Map:   Enqueue
; In:    4(SP).L  the element
;        8(SP).L  the queue
; Out:   none
; Uses:  A0, A1
;---------------------------------------------------------------------------------------------------
Enqueue:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        _Enqueue
        RTS
