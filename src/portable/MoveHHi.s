; MoveHHi.s
; Glue for C: calls _MoveHHi, which moves a relocatable block to the top of its heap zone
; $00EEFA-$00EF02
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MoveHHi                                                                                   $00EEFA
;
; Glue for C: calls _MoveHHi, which moves a relocatable block to the top of its heap zone. The
;             callers do this before they lock the block.
;
; In:    4(SP).L  the handle
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
MoveHHi:
        MOVEA.L   4(SP),A0
        _MoveHHi
        RTS
