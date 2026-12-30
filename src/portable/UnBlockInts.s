; UnBlockInts.s
; Puts the status register back that BlockInts gave
; $00EF82-$00EF88
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; UnBlockInts                                                                               $00EF82
;
; Puts the status register back that BlockInts gave.
;
; In:    4(SP).L  the status register, in the low word
; Out:   SR
; Uses:  none
;---------------------------------------------------------------------------------------------------
UnBlockInts:
        MOVE.W    6(SP),SR
        RTS
