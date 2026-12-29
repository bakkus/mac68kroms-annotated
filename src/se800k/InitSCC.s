; InitSCC.s
; Resets the serial chip (SCC), and sets its channels from SCCInitTable
; $000578-$0005BA
;
; The start of MYROM.s also tells about this file.

SCCInitTable:
; The values for the SCC: the number of a write register, then its value. First channel B.
        DC.B      9,$40                         ; reset channel B
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      2,0                           ; interrupt vector 0
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,$08                        ; interrupt when the DCD input changes
        DC.B      0,$10                         ; clear the interrupts from the inputs
        DC.B      0,$10                         ; 2 times, because the chip can hold 2 of them
        DC.B      1,$01                         ; enable the interrupts from the inputs
; Channel A.
        DC.B      9,$80                         ; reset channel A
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,$08                        ; interrupt when the DCD input changes
        DC.B      0,$10                         ; clear the interrupts from the inputs
        DC.B      0,$10                         ; the second time
        DC.B      1,$01                         ; enable the interrupts from the inputs
        DC.B      9,$0A                         ; enable the interrupts of the chip. It gives no vector

;---------------------------------------------------------------------------------------------------
; InitSCC                                                                                   $000598
;
; Resets the serial chip (SCC), and sets its channels from SCCInitTable. Only a change of an input
; can cause an interrupt after this.
;
; Out:   none
; Uses:  D1, D2, A0-A2
; Doc:   SCC User's Manual (Zilog, 1992), pages 5-2 to 5-20, for each value of SCCInitTable
;---------------------------------------------------------------------------------------------------
InitSCC:
        MOVEA.L   #SCCWBase,A0                  ; the control register of channel B
        MOVEA.L   #SCCRBase,A1
        ; A read of an odd address in the read space of the SCC resets the full chip (Inside
        ; Macintosh III, the hardware chapter).
        TST.B     -1(A1)
        LEA       SCCInitTable(PC),A2
        MOVEQ     #$10,D1                       ; 16 bytes for channel B
        BSR.S     WriteSCC
        ADDQ.L    #2,A0                         ; the addresses of channel A
        ADDQ.L    #2,A1
        MOVEQ     #$10,D1                       ; 16 bytes for channel A
        BSR.S     WriteSCC
        RTS
