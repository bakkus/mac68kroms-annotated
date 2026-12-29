; NewPtr.s
; Glue for the C code of the Sound Manager: calls _NewPtr for a block of zeros in the current heap
; zone
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewPtr
;
; Glue for the C code of the Sound Manager: calls _NewPtr for a block of zeros in the current heap
; zone.
;
; In:    4(SP).L  size
; Out:   D0.L  the block, or 0. MemErr has the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewPtr:
        MOVE.L    4(SP),D0
        _NewPtrClear
        MOVE.L    A0,D0
        RTS
