; DisposPtr.s
; Glue for C: calls _DisposPtr
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DisposPtr
;
; Glue for C: calls _DisposPtr.
;
; In:    4(SP).L  the block
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
DisposPtr:
        MOVEA.L   4(SP),A0
        _DisposPtr
        RTS
