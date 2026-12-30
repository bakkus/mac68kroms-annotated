; HLock_2.s
; Glue for C: calls _HLock
; $01736C-$017378
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HLock_01736C                                                                              $01736C
;
; Glue for C: calls _HLock.
;
; Map:   HLock. The map has this name for 2 addresses, here and at $00EEF2. A label must be unique,
;        thus this one has its address at the end
; In:    4(SP).L  the handle
; Out:   MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
HLock_01736C:
        MOVEA.L   4(SP),A0
        _HLock
        MOVE.W    D0,MemErr
        RTS
