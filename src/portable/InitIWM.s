; InitIWM.s
; Sets the mode of the disk chip
; $000754-$000794
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIWM                                                                                   $000754
;
; Sets the mode of the disk chip. The chip is a SWIM. It has 2 sets of registers, and the routine
; selects those of the IWM. It writes the mode again and again until the status has a 1 for each
; 1 in IWMInitMode. It does not examine bit 3, the fast mode.
; The chip accepts a new mode only when no drive is on, thus the routine waits for this. It has no
; time limit: if the chip is bad, the boot stops here.
;
; Out:   none
; Uses:  D0, D2, A0
; Apple: OS/StartMgr/StartInit.a:4202-4222
; Doc:   IWM Specification, rev. 19, pages 13 to 15 (registers, mode, status)
;---------------------------------------------------------------------------------------------------
InitIWM:
        MOVEA.L   #$F6E1FF,A0
        MOVEQ     #IWMInitMode,D0               ; the clock of 15.7 MHz divided by 8, no motor timer, asynchronous, latch
        ; In the SWIM set, wZeroes clears those bits of the mode register that are 1 in the byte.
        ; The first byte switches the motor and the 2 drives off. The second one has bit 6, which
        ; selects the IWM set.
        ; In the IWM set, the same address only clears the signal PH3 of the drive.
InitIWM.wait:
        MOVE.B    #$BE,wZeroes(A0)
        MOVE.B    #$F8,wZeroes(A0)
        TST.B     q7L(A0)                       ; no write mode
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
