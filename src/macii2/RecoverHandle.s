; RecoverHandle.s
; Glue for C: calls _RecoverHandle
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RecoverHandle
;
; Glue for C: calls _RecoverHandle.
;
; In:    4(SP).L  the start of a relocatable block
; Out:   D0.L  its handle
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
RecoverHandle:
        MOVEA.L   4(SP),A0
        _RecoverHandle
        MOVE.L    A0,D0
        RTS
