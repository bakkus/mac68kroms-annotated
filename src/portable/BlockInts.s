; BlockInts.s
; Sets the interrupt level to 1, and gives the old status register
; $00EF76-$00EF82
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. BlockInts has a fault.

;---------------------------------------------------------------------------------------------------
; BlockInts                                                                                 $00EF76
;
; Sets the interrupt level to 1, and gives the old status register. Level 1 keeps the timer of the
; Sound Manager out. The two instructions set the level to 1 also if it was higher.
;
; In:    none
; Out:   D0.W  the old status register, for UnBlockInts
; Uses:  D0
;---------------------------------------------------------------------------------------------------
BlockInts:
        MOVE.W    SR,D0
        ORI.W     #$700,SR
        ANDI.W    #$F9FF,SR
        RTS
