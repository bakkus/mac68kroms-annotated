; getSCCWr.s
; Selector 'sccw': the address to write to the SCC, from SCCWr
; $016C0A-$016C1C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getSCCWr                                                                                  $016C0A
;
; Selector 'sccw': the address to write to the SCC, from SCCWr. It is $FD8000 here.
;
; Map:   getSCCWr. The 1994 source does not have this function
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0
;---------------------------------------------------------------------------------------------------
getSCCWr:
        MOVEA.L   4(SP),A0
        MOVE.L    SCCWr,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
