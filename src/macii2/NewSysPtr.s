; NewSysPtr.s
; Glue for C: calls _NewPtr for a block of zeros in the system heap
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewSysPtr
;
; Glue for C: calls _NewPtr for a block of zeros in the system heap.
;
; In:    4(SP).L  size
; Out:   D0.L  the block, or 0. MemErr has the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NewSysPtr:
        MOVE.L    4(SP),D0
        _NewPtrSysClear
        MOVE.L    A0,D0
        RTS
