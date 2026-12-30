; GetHandleSize.s
; Glue for C: calls _GetHandleSize
; $017394-$01739C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetHandleSize                                                                             $017394
;
; Glue for C: calls _GetHandleSize. It does not write MemErr.
;
; Map:   GetHandleSize
; In:    4(SP).L  the handle
; Out:   D0.L  the size, or a negative error
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
GetHandleSize:
        MOVEA.L   4(SP),A0
        _GetHandleSize
        RTS
