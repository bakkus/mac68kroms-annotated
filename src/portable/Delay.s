; Delay.s
; Glue for C: calls _Delay
; $0173E8-$0173F4
;
; The start of _FC2X.s also tells about this file.
;
; FAULTS. Delay has a fault.

;---------------------------------------------------------------------------------------------------
; Delay                                                                                     $0173E8
;
; Glue for C: calls _Delay.
;
; FAULT: the time goes over the second argument on the stack, and not to its address. Thus the
;        caller does not get it. NMFILTER, the only caller, does not use the time.
;
; Map:   Delay
; In:    4(SP).L  the number of ticks to wait
;        8(SP).L  address for the time after the wait. Not used
; Out:   8(SP).L  Ticks after the wait
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
Delay:
        MOVEA.L   4(SP),A0
        _Delay
        MOVE.L    D0,8(SP)                      ; FAULT: over the address, not to it
        RTS
