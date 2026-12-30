; HGetState_2.s
; Glue for C: calls _HGetState
; $0173B0-$0173B8
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HGetState_0173B0                                                                          $0173B0
;
; Glue for C: calls _HGetState.
;
; Map:   HGetState. The map has this name for 2 addresses, here and at $00EF02. A label must be
;        unique, thus this one has its address at the end
; In:    4(SP).L  the handle
; Out:   D0.B  the flags of the master pointer
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HGetState_0173B0:
        MOVEA.L   4(SP),A0
        _HGetState
        RTS
