; SetHandleSize.s
; Glue for C: calls _SetHandleSize
; $017384-$017394
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetHandleSize                                                                             $017384
;
; Glue for C: calls _SetHandleSize.
;
; Map:   SetHandleSize
; In:    4(SP).L  the handle
;        8(SP).L  the new size
; Out:   MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SetHandleSize:
        MOVEA.L   4(SP),A0
        MOVE.L    8(SP),D0
        _SetHandleSize
        MOVE.W    D0,MemErr
        RTS
