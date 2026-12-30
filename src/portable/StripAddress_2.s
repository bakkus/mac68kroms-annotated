; StripAddress_2.s
; Glue for C: calls _StripAddress, which removes the high byte
; $0173C8-$0173D0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StripAddress_0173C8                                                                       $0173C8
;
; Glue for C: calls _StripAddress, which removes the high byte.
;
; Map:   StripAddress. The map has this name for 2 addresses, here and at $00EF1E. A label must be
;        unique, thus this one has its address at the end
; In:    4(SP).L  address
; Out:   D0.L  the address without its flags
; Uses:  D0
;---------------------------------------------------------------------------------------------------
StripAddress_0173C8:
        MOVE.L    4(SP),D0
        _StripAddress
        RTS
