; getAddrMode.s
; Selector 'addr': the mode of the addresses
; $016B2A-$016B46
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getAddrMode                                                                               $016B2A
;
; Selector 'addr': the mode of the addresses. Bit 0 = the machine uses 32-bit addresses now, bit 1 =
; the system heap is correct for them. The bits in SystemInfo have the inverse meaning. The start
; fills the variables with $FF, thus the answer is 0 here: 24-bit addresses.
;
; Name:  Apple, GestaltFunction.a:928
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D1, A0
; Apple: OS/Gestalt/GestaltFunction.a:928-951 (a later version)
;---------------------------------------------------------------------------------------------------
getAddrMode:
        MOVE.B    SystemInfo,D1
        NOT.B     D1
        ANDI.L    #3,D1
        MOVEA.L   4(SP),A0
        MOVE.L    D1,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
