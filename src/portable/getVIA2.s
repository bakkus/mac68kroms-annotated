; getVIA2.s
; Selector 'via2': the address of the second VIA
; $016C5C-$016C8A
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getVIA2                                                                                   $016C5C
;
; Selector 'via2': the address of the second VIA. Only a machine with bit 1 of 'hdwr' has it, thus
; the result is an error here.
;
; Map:   getVIA2. The 1994 source does not have this function
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0 and the address $50F02000, or gestaltUnknownErr
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
getVIA2:
        MOVE.L    #'hdwr',D0
        _Gestalt
        MOVE.L    A0,D0
        ANDI.L    #2,D0
        BEQ.S     getVIA2.noVIA2                ; no VIA2: always so in this machine
        MOVEA.L   4(SP),A0
        MOVE.L    #$50F02000,(A0)
        CLR.W     $C(SP)                        ; no error
        BRA.S     getVIA2.done
getVIA2.noVIA2:
        MOVE.W    #gestaltUnknownErr,$C(SP)
getVIA2.done:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
