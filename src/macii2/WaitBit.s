; WaitBit.s
; Waits until a flag of a word is 1
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; WaitBit
;
; Waits until a flag of a word is 1. If the flag is 0, an interrupt sets it later. Thus this loop
; then has no end if the interrupts of the timer are off.
;
; In:    4(SP).L  address of the word
;        8(SP).L  mask, in the low word
; Out:   none
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
WaitBit:
        MOVEA.L   4(SP),A0
        MOVE.L    8(SP),D0
WaitBit.wait:
        MOVE.W    (A0),D1
        AND.W     D0,D1
        BEQ.S     WaitBit.wait                  ; the flag is still 0
        RTS
