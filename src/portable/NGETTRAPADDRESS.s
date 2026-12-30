; NGETTRAPADDRESS.s
; Gets the address of a trap routine from the table for the Toolbox or for the operating system
; $01733C-$017354
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NGETTRAPADDRESS                                                                           $01733C
;
; Gets the address of a trap routine from the table for the Toolbox or for the operating system.
;
; In:    4(SP).B  1 = Toolbox, 0 = operating system
;        6(SP).W  the trap
; Out:   8(SP).L  address of its routine
; Uses:  D0, D1, A0, A1
; Name:  Apple, NGetTrapAddress
; Apple: Libs/InterfaceSrcs/OSTraps.a:839-851
;---------------------------------------------------------------------------------------------------
NGETTRAPADDRESS:
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D1
        MOVE.W    (SP)+,D0
        MOVE.L    A1,-(SP)
        TST.B     D1
        BEQ.S     NGETTRAPADDRESS.system
        _GetToolTrapAddress
        BRA.S     NGETTRAPADDRESS.done
NGETTRAPADDRESS.system:
        _GetOSTrapAddress
NGETTRAPADDRESS.done:
        MOVE.L    A0,4(SP)
        RTS
