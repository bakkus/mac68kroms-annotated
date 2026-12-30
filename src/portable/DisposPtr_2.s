; DisposPtr_2.s
; Glue for C: calls _DisposPtr
; $017354-$017360
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DisposPtr_017354                                                                          $017354
;
; Glue for C: calls _DisposPtr.
;
; Map:   DisposPtr. The map has this name for 2 addresses, here and at $00EEEA. A label must be
;        unique, thus this one has its address at the end
; In:    4(SP).L  the address of the block
; Out:   MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
DisposPtr_017354:
        MOVEA.L   4(SP),A0
        _DisposPtr
        MOVE.W    D0,MemErr
        RTS
