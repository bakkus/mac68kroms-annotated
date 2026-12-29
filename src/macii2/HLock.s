; HLock.s
; Glue for C: calls _HLock
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HLock
;
; Glue for C: calls _HLock.
;
; In:    4(SP).L  the handle
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HLock:
        MOVEA.L   4(SP),A0
        _HLock
        RTS
