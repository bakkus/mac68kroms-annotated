; VIATimerEnables.s
; Starts the 60 Hz signal and enables the interrupts of the clock and of the 60 Hz signal
; $00074C-$000780
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VIATimerEnables                                                                           $00074C
;
; Starts the 60 Hz signal and enables the interrupts of the clock and of the 60 Hz signal. Timer 1
; of VIA2 makes the signal on its pin PB7, which goes to an input of VIA1. The screens are not part
; of this: each video card has its own interrupt.
;
; Out:   none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
VIATimerEnables:
        MOVEA.L   #$50F02000,A0                 ; VIA2
        ORI.B     #$C0,vACR(A0)                 ; timer 1 starts again by itself, and changes PB7 each time
        BSET      #v2VBL,vDIRB(A0)              ; PB7 is an output
        MOVE.W    #$196E,D0                     ; 6510 + 2 pulses of 783.36 kHz for half a cycle: 60.15 Hz
        MOVE.B    D0,vT1C(A0)                   ; the low byte
        ROR.W     #8,D0
        MOVE.B    D0,vT1CH(A0)                  ; the high byte starts the timer
        MOVEA.L   #$50F00000,A0                 ; VIA1
        ANDI.B    #$F0,vPCR(A0)                 ; CA1 and CA2 interrupt when the signal falls
        MOVE.B    #$83,vIER(A0)                 ; CA2: the clock, CA1: the 60 Hz signal
        RTS
