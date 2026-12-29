; InitIWM.s
; Prepares the disk chip (IWM)
; $0006AA-$0006E8
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitIWM                                                                                   $0006AA
;
; Prepares the disk chip (IWM). It writes the mode again and again, until the chip gives the same
; mode back. The chip accepts a mode only when no drive is on.
;
; Out:   none
; Uses:  D0, D2, A0
;---------------------------------------------------------------------------------------------------
InitIWM:
        MOVE.L    #$50F1C000,D0                 ; before revision 8
        BSR.W     REV8CHK
        BNE.S     InitIWM.haveAddress
        MOVE.L    #$50F16000,D0                 ; revision 8 or later
InitIWM.haveAddress:
        MOVEA.L   D0,A0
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
