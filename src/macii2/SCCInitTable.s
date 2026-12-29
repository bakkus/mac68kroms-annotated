; SCCInitTable.s
; Resets the serial chip (SCC), and sets its channels from SCCInitTable
; $000796-$0007D6
;
; The start of MYROM.s also tells about this file.

SCCInitTable:
        ; The values for the SCC: the number of a write register, then its value. First channel B.
        DC.B      9,$40                         ; reset channel B
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      2,0                           ; interrupt vector 0
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,0                          ; no interrupts from the inputs
        DC.B      0,$10                         ; clear the interrupts from the inputs
        DC.B      0,$10                         ; 2 times, because the chip can hold 2 of them
        DC.B      1,0                           ; no interrupts
        ; Channel A.
        DC.B      9,$80                         ; reset channel A
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      3,$C0                         ; 8 bits of data, the receiver is off
        DC.B      15,0                          ; no interrupts from the inputs
        DC.B      0,$10                         ; clear the interrupts from the inputs
        DC.B      0,$10                         ; the second time
        DC.B      1,0                           ; no interrupts

;---------------------------------------------------------------------------------------------------
; InitSCC                                                                                   $0007B4
;
; Resets the serial chip (SCC), and sets its channels from SCCInitTable. The chip causes no
; interrupts after this. The driver of a port enables them.
;
; Out:   none
; Uses:  D1, D2, A0-A2
;---------------------------------------------------------------------------------------------------
InitSCC:
        MOVEA.L   #$50F04000,A0                 ; the write address of channel B
        MOVEA.L   #$50F04000,A1                 ; the read address, which is the same
        ; In the SE, a read of an odd address below this one resets the chip. Here the byte at
        ; $50F03FFF is in the space of VIA2: the read gets port A and changes nothing. The resets in
        ; the table do the work.
        TST.B     -1(A1)
        LEA       SCCInitTable(PC),A2
        MOVEQ     #$10,D1                       ; 16 bytes for channel B
        BSR.S     WriteSCC
        ADDQ.L    #2,A0                         ; the addresses of channel A
        ADDQ.L    #2,A1
        MOVEQ     #$E,D1                        ; 14 bytes for channel A
        BSR.S     WriteSCC
        RTS
