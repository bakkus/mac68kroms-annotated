; StripAddress.s
; Glue for C: calls _StripAddress, which removes the high byte
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StripAddress
;
; Glue for C: calls _StripAddress, which removes the high byte.
;
; In:    4(SP).L  address
; Out:   D0.L  the address without its flags
; Uses:  D0
;---------------------------------------------------------------------------------------------------
StripAddress:
        MOVE.L    4(SP),D0
        _StripAddress
        RTS
