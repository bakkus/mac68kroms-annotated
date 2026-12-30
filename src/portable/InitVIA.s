; InitVIA.s
; Prepares the VIA, and disables all interrupts of the chip
; $00079E-$0007C0
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitVIA                                                                                   $00079E
;
; Prepares the VIA. It sets the output pins to a safe state and disables all interrupts of the chip.
; Port A is the data bus to the power chip. Port B has the handshake with this chip, the control of
; the disk drives, the sound and the SCC clock, and 2 more inputs.
;
; Out:   none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
InitVIA:
        MOVEA.L   #$F70000,A0
        CLR.B     vBufA(A0)                     ; the data bus to the power chip: 0
        MOVE.B    #$FF,vDIRA(A0)                ; port A: 8 outputs. PMGROP and QUASIPWRMGR change this for a reply
        ; The outputs of port B: no request to the power chip (bit 0 = 1), the usual clock of the
        ; SCC (bit 3 = 1), the lower internal drive (bit 4 = 1).
        ; The head select line is 0 (bit 5), and the sound is off (bit 7 = 1).
        MOVE.B    #$DF,vBufB(A0)
        MOVE.B    #$B9,vDIRB(A0)                ; the inputs are bit 1 (answer of the power chip), bit 2 (test jumper) and bit 6 (stereo plug)
        MOVE.B    #$7F,vIER(A0)                 ; bit 7 = 0: disable the 7 interrupts
        RTS
