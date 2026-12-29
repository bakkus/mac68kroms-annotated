; HSetState.s
; Glue for C: calls _HSetState
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HSetState
;
; Glue for C: calls _HSetState.
;
; In:    4(SP).L  the handle
;        8(SP).L  the flags of the master pointer, in the low byte
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HSetState:
        MOVEA.L   4(SP),A0
        MOVE.L    8(SP),D0
        _HSetState
        RTS
