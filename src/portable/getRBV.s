; getRBV.s
; Selector 'rbv ': the address of the RBV chip
; $016C1C-$016C4A
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getRBV                                                                                    $016C1C
;
; Selector 'rbv ': the address of the RBV chip. Only a machine with bit 2 of 'hdwr' has it, thus the
; result is an error here.
;
; Map:   getRBV. The 1994 source does not have this function
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0 and the address $50F26000, or gestaltUnknownErr
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
getRBV:
        MOVE.L    #'hdwr',D0
        _Gestalt
        MOVE.L    A0,D0
        ANDI.L    #4,D0
        BEQ.S     getRBV.noRBV                  ; no RBV: always so in this machine
        MOVEA.L   4(SP),A0
        MOVE.L    #$50F26000,(A0)
        CLR.W     $C(SP)                        ; no error
        BRA.S     getRBV.done
getRBV.noRBV:
        MOVE.W    #gestaltUnknownErr,$C(SP)
getRBV.done:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
