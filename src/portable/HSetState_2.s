; HSetState_2.s
; Glue for C: calls _HSetState
; $0173B8-$0173C8
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HSetState_0173B8                                                                          $0173B8
;
; Glue for C: calls _HSetState.
;
; Map:   HSetState. The map has this name for 2 addresses, here and at $00EF0A. A label must be
;        unique, thus this one has its address at the end
; In:    4(SP).L  the handle
;        8(SP).L  the flags of the master pointer, in the low byte
; Out:   MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HSetState_0173B8:
        MOVEA.L   4(SP),A0
        MOVE.L    8(SP),D0
        _HSetState
        MOVE.W    D0,MemErr
        RTS
