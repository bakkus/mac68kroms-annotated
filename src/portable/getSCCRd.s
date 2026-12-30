; getSCCRd.s
; Selector 'sccr': the address to read the SCC, from SCCRd
; $016BF8-$016C0A
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getSCCRd                                                                                  $016BF8
;
; Selector 'sccr': the address to read the SCC, from SCCRd. It is $FD0000 here.
;
; Map:   getSCCRd. The 1994 source does not have this function
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0
;---------------------------------------------------------------------------------------------------
getSCCRd:
        MOVEA.L   4(SP),A0
        MOVE.L    SCCRd,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
