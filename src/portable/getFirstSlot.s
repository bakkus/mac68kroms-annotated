; getFirstSlot.s
; Selector 'slt1': the number that the first slot has on the case of a machine with NuBus slots
; $016C9A-$016CEA
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getFirstSlot                                                                              $016C9A
;
; Selector 'slt1': the number that the first slot has on the case of a machine with NuBus slots.
; This machine has no NuBus slot, thus the result is an error here.
;
; Map:   getFirstSlot. The 1994 source does not have this function
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0 and the answer 1 or 4, or gestaltUnknownErr
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
getFirstSlot:
        MOVE.L    #'slot',D0
        _Gestalt
        MOVE.L    A0,D0
        ANDI.L    #2,D0                         ; bit 1: NuBus slots
        BEQ.S     getFirstSlot.noNuBus          ; none: always so in this machine
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        CMPI.W    #gestaltMacIIci,gesMachine(A0)
        BEQ.S     getFirstSlot.four
        CMPI.W    #$E,gesMachine(A0)            ; types 14 to 16
        BLT.S     getFirstSlot.one
        CMPI.W    #$10,gesMachine(A0)
        BGT.S     getFirstSlot.one
getFirstSlot.four:
        MOVEQ     #4,D0
        BRA.S     getFirstSlot.store
getFirstSlot.one:
        MOVEQ     #1,D0
getFirstSlot.store:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        BRA.S     getFirstSlot.done
getFirstSlot.noNuBus:
        MOVE.W    #gestaltUnknownErr,$C(SP)
getFirstSlot.done:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
