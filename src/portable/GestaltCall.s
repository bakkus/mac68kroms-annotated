; GestaltCall.s
; Glue for C, but with the Pascal form: the routine removes its arguments
; $00EF88-$00EF9C
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GestaltCall                                                                               $00EF88
;
; Glue for C, but with the Pascal form: the routine removes its arguments. It calls _Gestalt.
;
; In:    4(SP).L  the selector
;        8(SP).L  address of a long for the answer
; Out:   D0.W  0, or the error of _Gestalt
;        the long has the answer
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
GestaltCall:
        MOVE.L    4(SP),D0
        _Gestalt
        MOVEA.L   8(SP),A1
        MOVE.L    A0,(A1)
        MOVE.L    (SP),8(SP)                    ; the return address goes above the 2 arguments
        ADDQ.L    #8,SP
        RTS
