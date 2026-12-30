; NewCPtr.s
; Glue for C: makes a block in the current heap that does not move
; $0172B0-$0172BE
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewCPtr                                                                                   $0172B0
;
; Glue for C: makes a block in the current heap that does not move. All its bytes are 0. No code of
;             this ROM calls it.
;
; Map:   NewCPtr
; In:    4(SP).L  the size
; Out:   D0.L  the address, or 0: no memory
;        MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewCPtr:
        MOVE.L    4(SP),D0
        _NewPtrClear
        MOVE.W    D0,MemErr
        MOVE.L    A0,D0
        RTS
