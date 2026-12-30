; getFPUType.s
; Selector 'fpu ': the type of the floating-point chip: 0 = none, 1 = 68881, 2 = 68882
; $01692E-$01697C
;
; The start of _FC2X.s also tells about this file.
;
; FAULTS. getFPUType has a fault.

;---------------------------------------------------------------------------------------------------
; getFPUType                                                                                $01692E
;
; Selector 'fpu ': the type of the floating-point chip: 0 = none, 1 = 68881, 2 = 68882. The start of
; this machine clears the bit hwCbFPU in HWCfgFlags, thus the answer is 0 here.
;
; FAULT: for a different chip, the answer is gestaltUnknownErr, but the error is 0.
;
; Name:  Apple, GestaltFunction.a:582
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, A0
; Apple: OS/Gestalt/GestaltFunction.a:1810-1843 (a later version, at the start of the system)
;---------------------------------------------------------------------------------------------------
getFPUType:
        BTST      #hwCbFPU-8,HWCfgFlags
        BNE.S     getFPUType.haveFPU
        CLR.B     D0                            ; only the low byte. The rest of D0 is 0 from _HUnlock in getGestalt
        BRA.S     getFPUType.fpuExit
getFPUType.haveFPU:
        MOVEA.L   SP,A0
        FNOP                                    ; the chip must have a state for FSAVE
        FSAVE     -(SP)
        MOVE.W    (SP),D0                       ; the version and the size of the state
        MOVEA.L   A0,SP
        CMPI.W    #$1F18,D0                     ; the 2 states of a 68881
        BEQ.S     getFPUType.M68881
        CMPI.W    #$3F18,D0
        BEQ.S     getFPUType.M68881
        CMPI.W    #$3F38,D0                     ; the 2 states of a 68882
        BEQ.S     getFPUType.M68882
        CMPI.W    #$1F38,D0
        BEQ.S     getFPUType.M68882
        MOVE.L    #gestaltUnknownErr,D0         ; FAULT: this becomes the answer
        BRA.S     getFPUType.fpuExit
getFPUType.M68881:
        MOVEQ     #1,D0
        BRA.S     getFPUType.fpuExit
getFPUType.M68882:
        MOVEQ     #2,D0
getFPUType.fpuExit:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
