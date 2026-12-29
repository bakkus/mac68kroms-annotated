; HGetState.s
; Glue for C: calls _HGetState
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HGetState
;
; Glue for C: calls _HGetState.
;
; In:    4(SP).L  the handle
; Out:   D0.B  the flags of the master pointer
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HGetState:
        MOVEA.L   4(SP),A0
        _HGetState
        RTS
