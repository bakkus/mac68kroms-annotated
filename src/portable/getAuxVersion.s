; getAuxVersion.s
; Selector 'a/ux': the version of A/UX, if A/UX runs
; $01689A-$0168C0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getAuxVersion                                                                             $01689A
;
; Selector 'a/ux': the version of A/UX, if A/UX runs. The start of this machine clears the bit
; hwCbAUX in HWCfgFlags ($C500), thus the result is an error here.
;
; Name:  Apple, GestaltFunction.a:475
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0 and the answer $0110 (version 1.1) with A/UX, else gestaltUnknownErr
; Uses:  D0, A0
; Apple: OS/Gestalt/GestaltFunction.a:475-480
;---------------------------------------------------------------------------------------------------
getAuxVersion:
        BTST      #hwCbAUX-8,HWCfgFlags
        BEQ.S     getAuxVersion.noAUX           ; no A/UX
        MOVE.W    #$110,D0
        MOVEA.L   4(SP),A0
        MOVE.W    D0,2(A0)
        CLR.W     $C(SP)
        BRA.S     getAuxVersion.done
getAuxVersion.noAUX:
        MOVE.W    #gestaltUnknownErr,$C(SP)
getAuxVersion.done:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
