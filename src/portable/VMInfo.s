; VMInfo.s
; Selector 'vm  ': virtual memory
; $016C8A-$016C9A
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VMInfo                                                                                    $016C8A
;
; Selector 'vm  ': virtual memory. The ROM has none, thus the answer is 0. A System with virtual
; memory must replace the function.
;
; Name:  Apple, GestaltFunction.a:986
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0
; Apple: OS/Gestalt/GestaltFunction.a:986-987
;---------------------------------------------------------------------------------------------------
VMInfo:
        MOVEA.L   4(SP),A0
        CLR.L     (A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
