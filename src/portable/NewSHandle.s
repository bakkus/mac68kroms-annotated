; NewSHandle.s
; Glue for C: makes a relocatable block in the system heap
; $0172CC-$0172DA
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewSHandle                                                                                $0172CC
;
; Glue for C: makes a relocatable block in the system heap.
;
; Map:   NewSHandle
; In:    4(SP).L  the size
; Out:   D0.L  the handle, or 0: no memory
;        MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewSHandle:
        MOVE.L    4(SP),D0
        _NewHandle +$400                        ; SYS
        MOVE.W    D0,MemErr
        MOVE.L    A0,D0
        RTS
