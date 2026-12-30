; NewCHandle.s
; Glue for C: makes a relocatable block in the current heap
; $0172DA-$0172E8
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewCHandle                                                                                $0172DA
;
; Glue for C: makes a relocatable block in the current heap. All its bytes are 0. No code of this
;             ROM calls it.
;
; Map:   NewCHandle
; In:    4(SP).L  the size
; Out:   D0.L  the handle, or 0: no memory
;        MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewCHandle:
        MOVE.L    4(SP),D0
        _NewHandleClear
        MOVE.W    D0,MemErr
        MOVE.L    A0,D0
        RTS
