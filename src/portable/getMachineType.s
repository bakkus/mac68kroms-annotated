; getMachineType.s
; Selector 'mach': the type of the machine, from the variables of Gestalt
; $0168C0-$0168DC
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getMachineType                                                                            $0168C0
;
; Selector 'mach': the type of the machine, from the variables of Gestalt. It is 10
; (gestaltPortable) here, because BoxFlag is 4.
;
; Name:  Apple, GestaltFunction.a:487
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0, A1
; Apple: OS/Gestalt/GestaltFunction.a:487-491
;---------------------------------------------------------------------------------------------------
getMachineType:
        MOVEA.L   ExpandMem,A1
        MOVEA.L   emGestalt(A1),A1
        MOVEA.L   4(SP),A0
        MOVE.W    gesMachine(A1),2(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
