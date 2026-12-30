; VIATimerEnables.s
; Enables the 2 interrupts of the VIA that count time
; $0007C0-$0007D4
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VIATimerEnables                                                                           $0007C0
;
; Enables the 2 interrupts of the VIA that count time. CA1 is the 60 Hz signal, for the VBL tasks.
; CA2 is the pulse of each second, for the clock. The power chip makes this pulse.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
VIATimerEnables:
        MOVEA.L   #$F70000,A0
        MOVE.B    #$22,vPCR(A0)                 ; all control lines interrupt at the falling edge. A read of the data port does not clear CA2 or CB2
        MOVE.B    #$83,vIER(A0)                 ; bit 7 = 1: enable. Bit 0 = CA2, bit 1 = CA1
        RTS
