; InitIWM.s
; Sets the mode of the floppy disk chip
; $0004F0-$000520
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIWM                                                                                   $0004F0
;
; Sets the mode of the floppy disk chip, an IWM or a SWIM that operates as an IWM. An access to one
; of its addresses sets or clears one of its control signals. The chip accepts a new mode only when
; no drive is on: if a drive is on, the same write goes to the data register. Thus the routine
; waits, and then writes the mode again and again until the status has a 1 for each 1 in
; IWMInitMode. The routine does not examine bit 3, the fast mode. If the timer of the chip is
; active, a drive stays on for 0.5 seconds after the motor signal goes off. The routine has no time
; limit: if the chip is bad, the boot stops here.
;
; Out:   none
; Uses:  D0, D2, A0
; Apple: OS/StartMgr/StartInit.a:4202-4222
; Doc:   IWM Specification, rev. 19, pages 13 to 15 (registers, mode, status)
;---------------------------------------------------------------------------------------------------
InitIWM:
        MOVEA.L   #$DFE1FF,A0
        MOVEQ     #IWMInitMode,D0               ; the clock of 15.7 MHz divided by 8, no motor timer, asynchronous, latch
InitIWM.wait:
        TST.B     mtrOff(A0)                    ; the motor off
        TST.B     q6H(A0)                       ; the next read gets the status
        MOVE.B    q7L(A0),D2                    ; the status, with the mode in the low 5 bits
        BTST      #5,D2
        BNE.S     InitIWM.wait                  ; a drive is on: wait
        AND.B     D0,D2
        CMP.B     D0,D2
        BEQ.S     InitIWM.ready                 ; the mode is correct
        MOVE.B    D0,q7H(A0)                    ; write the mode
        TST.B     q7L(A0)
        BRA.S     InitIWM.wait
InitIWM.ready:
        TST.B     q6L(A0)                       ; back to the read mode
        RTS
