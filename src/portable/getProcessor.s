; getProcessor.s
; Selector 'proc': the processor, CPUFlag plus 1
; $0168DC-$0168F4
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getProcessor                                                                              $0168DC
;
; Selector 'proc': the processor, CPUFlag plus 1. The 68000 of this machine gives 1.
;
; Name:  Apple, GestaltFunction.a:498
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, A0
; Apple: OS/Gestalt/GestaltFunction.a:498-501
;---------------------------------------------------------------------------------------------------
getProcessor:
        MOVEQ     #0,D0
        MOVE.B    CPUFlag,D0
        ADDQ.W    #1,D0                         ; 1 = 68000, 2 = 68010, 3 = 68020, 4 = 68030
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
