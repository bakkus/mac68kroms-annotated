; MemError.s
; Glue for C: gives the error of the last call of the Memory Manager
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MemError
;
; Glue for C: gives the error of the last call of the Memory Manager.
;
; In:    MemErr.W
; Out:   D0.L  the error in the low word. The high word is 0, thus the long is not negative
; Uses:  D0
;---------------------------------------------------------------------------------------------------
MemError:
        MOVEQ     #0,D0
        MOVE.W    MemErr,D0
        RTS
