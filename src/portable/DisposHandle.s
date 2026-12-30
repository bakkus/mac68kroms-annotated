; DisposHandle.s
; Glue for C: calls _DisposHandle
; $017360-$01736C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DisposHandle                                                                              $017360
;
; Glue for C: calls _DisposHandle.
;
; Map:   DisposHandle
; In:    4(SP).L  the handle
; Out:   MemErr  the error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
DisposHandle:
        MOVEA.L   4(SP),A0
        _DisposHandle
        MOVE.W    D0,MemErr
        RTS
