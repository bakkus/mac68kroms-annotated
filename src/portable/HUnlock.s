; HUnlock.s
; Glue for C: calls _HUnlock
; $017378-$017384
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HUnlock                                                                                   $017378
;
; Glue for C: calls _HUnlock.
;
; Map:   HUnlock
; In:    4(SP).L  the handle
; Out:   MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HUnlock:
        MOVEA.L   4(SP),A0
        _HUnlock
        MOVE.W    D0,MemErr
        RTS
