; VIATimerEnables.s
; Enables the interrupts of the clock and of the vertical retrace
; $00054E-$000562
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VIATimerEnables                                                                           $00054E
;
; Enables the interrupts of the clock and of the vertical retrace. The processor does not accept
; them before BootRetry changes SR.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
VIATimerEnables:
        MOVEA.L   #VBase,A0
        ANDI.B    #$F0,vPCR(A0)                 ; CA1 and CA2 interrupt when the signal falls
        MOVE.B    #$83,vIER(A0)                 ; CA2: the clock, CA1: the vertical retrace
        RTS
