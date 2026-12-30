; GARY.s
; The table for InitSCC, and InitSCC, which resets the serial chip (SCC)
; $0007EA-$000826
;
; The start of MYROM.s also tells about this file.

GARY:
        ; The values for the SCC: the number of a write register, then its value. First channel B.
        DC.B      9,$40                         ; reset channel B
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      2,0                           ; interrupt vector 0
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,0                          ; no interrupts from the inputs
        DC.B      0,$10                         ; clear the interrupts from the inputs
        DC.B      0,$10                         ; 2 times, because the chip can hold 2 of them
        DC.B      1,0                           ; no interrupts
        ; Channel A: the same without the vector, which is for the full chip.
        DC.B      9,$80                         ; reset channel A
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,0                          ; no interrupts from the inputs
        DC.B      0,$10                         ; clear the interrupts from the inputs, 2 times
        DC.B      0,$10                         ; 2 times, because the chip can hold 2 of them
        DC.B      1,0                           ; no interrupts

;---------------------------------------------------------------------------------------------------
; InitSCC                                                                                   $000808
;
; Resets the serial chip (SCC), and sets its channels from the table GARY. The chip causes no
; interrupts after this. The driver of a port enables them.
;
; Out:   none
; Uses:  D1, D2, A0-A2
;---------------------------------------------------------------------------------------------------
InitSCC:
        MOVEA.L   #$FD8000,A0                   ; the write address of channel B
        MOVEA.L   #$FD0000,A1                   ; the read address of channel B
        LEA       GARY(PC),A2
        MOVEQ     #$10,D1                       ; 16 bytes for channel B
        BSR.S     WriteSCC
        ADDQ.L    #2,A0                         ; the addresses of channel A
        ADDQ.L    #2,A1
        MOVEQ     #$E,D1                        ; 14 bytes for channel A
        BSR.S     WriteSCC
        RTS
