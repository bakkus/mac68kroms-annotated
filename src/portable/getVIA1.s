; getVIA1.s
; Selector 'via1': the address of the VIA, from the variable VIA
; $016C4A-$016C5C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getVIA1                                                                                   $016C4A
;
; Selector 'via1': the address of the VIA, from the variable VIA. It is $F70000 here.
;
; Map:   getVIA1. The 1994 source does not have this function
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0
;---------------------------------------------------------------------------------------------------
getVIA1:
        MOVEA.L   4(SP),A0
        MOVE.L    VIA,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
