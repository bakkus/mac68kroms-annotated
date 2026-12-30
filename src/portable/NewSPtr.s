; NewSPtr.s
; Glue for C: makes a block in the system heap that does not move
; $0172A2-$0172B0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewSPtr                                                                                   $0172A2
;
; Glue for C: makes a block in the system heap that does not move. No code of this ROM calls it.
;
; Map:   NewSPtr
; In:    4(SP).L  the size
; Out:   D0.L  the address, or 0: no memory
;        MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewSPtr:
        MOVE.L    4(SP),D0
        _NewPtrSys
        MOVE.W    D0,MemErr
        MOVE.L    A0,D0
        RTS
