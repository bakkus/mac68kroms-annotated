; NewSCPtr.s
; Glue for C: makes a block in the system heap that does not move
; $0172BE-$0172CC
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewSCPtr                                                                                  $0172BE
;
; Glue for C: makes a block in the system heap that does not move. All its bytes are 0.
;
; Map:   NewSCPtr
; In:    4(SP).L  the size
; Out:   D0.L  the address, or 0: no memory
;        MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewSCPtr:
        MOVE.L    4(SP),D0
        _NewPtrSysClear
        MOVE.W    D0,MemErr
        MOVE.L    A0,D0
        RTS
