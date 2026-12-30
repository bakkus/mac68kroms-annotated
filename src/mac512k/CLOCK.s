; CLOCK.s
; Real-time clock chip
; $005032-$00509A
;
; ClkRW bit-bangs one command to the real-time clock on VIA port B. The VIA base in this routine
; is the immediate $EFE1FE, which is vBufB. vDIRB is $400(A1). Three port B bits are used: bit 0
; is the data line, bit 1 is the clock, and bit 2 is the enable. Callers in SYSUTIL.s pass a
; one-byte command in D1 and, for a write, the data byte in D2.
;
; Bit 7 of D1 selects the direction. Clear: the command byte is sent, then the data byte. Set:
; the command byte is sent, then one byte is received into D2. Each byte goes high bit first.
; The routine does not build a command. It shifts the bytes it was given.
;
; Enable (bit 2) is cleared before the bytes and set again before the return. The clock (bit 1)
; is clear in the port image for each bit, then set on the VIA after the data bit is written.
; A read makes data an input on vDIRB for the eight bits only.
;
; Doc:   Guide to the Macintosh Family Hardware, the real-time clock
; Apple: Clock.a. The later source leaves the bit loops in a routine that does not use the stack
;

;---------------------------------------------------------------------------------------------------
; ClkRW                                                                                     $005032
;
; Sends one command byte and then writes or reads one data byte. The status register is pushed
; before anything else, and the caller's return address is already under it, so RTE restores both
; the interrupt mask and the return. D1, D3-D5, and A1 are restored. D2 is not: a read returns
; the byte in D2, and a write leaves D2 as the caller passed it.
;
; The interrupt mask is raised to 3 for the transfer, so no level-1, level-2, or level-3 interrupt
; runs while D3 is the image the loop writes back.
;
; In:    D1.B  command. Bit 7 set: read. Bit 7 clear: write
;        D2.B  the byte to write. Ignored on a read
; Out:   D2.B  the byte read, if bit 7 was set
;        SR    the status register from entry, including the interrupt mask
; Uses:  D2 on a read. D1, D3-D5, and A1 are saved
; Doc:   Guide to the Macintosh Family Hardware, the real-time clock
; Apple: Clock.a, ClkRW. The later source can send a two-byte command. This routine always sends
;        the one command byte in D1 and then one data byte
;---------------------------------------------------------------------------------------------------
ClkRW:
        MOVE.W    SR,-(SP)                      ; RTE restores this mask and the return address
        MOVEM.L   D1/D3-D5/A1,-(SP)
        MOVEA.L   #$EFE1FE,A1                   ; VIA base, vBufB
        ORI.W     #$0300,SR                     ; interrupt mask 3
        MOVE.B    vBufB(A1),D3
        MOVEQ     #1,D4                         ; bit 1, the clock line
        ANDI.B    #$F9,D3                       ; clear bit 1 (clock) and bit 2 (enable)
        TST.B     D1
        BMI.S     CLKRW_READ                    ; bit 7 set: read
        BSR.S     WRITE_RTC_BYTE                ; command
        MOVE.W    D2,D1                         ; data byte
        BSR.S     WRITE_RTC_BYTE
        BRA.S     CLKRW_EXIT
CLKRW_READ:
        BSR.S     WRITE_RTC_BYTE                ; command
        BSR.S     READ_RTC_BYTE                 ; data into D2
CLKRW_EXIT:
        BSET.B    #2,vBufB(A1)                  ; bit 2 set: end of the transfer
        MOVEM.L   (SP)+,D1/D3-D5/A1
        RTE

;---------------------------------------------------------------------------------------------------
; WRITE_RTC_BYTE                                                                            $005064
;
; Sends the byte in D1, high bit first. D3 is the port image with clock and enable clear. The
; three rotates put the next high bit of D1 into bit 0 of D3 and leave bit 1 clear. That image is
; written, then bit 1 is set on the VIA. The set is not copied into D3, so the next write clears
; the clock again. Eight bits.
;
; In:    D1.B  the byte
;        D3.B  port B image, bits 1 and 2 clear
;        D4    1, the clock bit
;        A1.L  vBufB
; Out:   D3.B  the image with the last data bit in bit 0
; Uses:  D1, D3, D5
;---------------------------------------------------------------------------------------------------
WRITE_RTC_BYTE:
        MOVEQ     #7,D5                         ; eight bits
WRITE_RTC_BIT_LOOP:
        ROR.B     #1,D3                         ; bit 0 rotates out of the data position
        ROXL.B    #1,D1                         ; X = the high bit of D1
        ROXL.B    #1,D3                         ; that bit becomes bit 0, the data line
        MOVE.B    D3,vBufB(A1)                  ; clock still clear
        BSET.B    D4,vBufB(A1)                  ; set bit 1, the clock
        DBF       D5,WRITE_RTC_BIT_LOOP
        RTS

;---------------------------------------------------------------------------------------------------
; READ_RTC_BYTE                                                                             $005076
;
; Receives one byte into D2, high bit first. Bit 0 of vDIRB is cleared so the data line is an
; input, and set again before the return. D4 becomes the port image with bit 1 set. Each bit
; writes D3 (clock clear) and then D4 (clock set), samples vBufB, and shifts bit 0 into D2
; through X. The first bit sampled ends in bit 7.
;
; In:    D3.B  port B image, bits 1 and 2 clear
;        A1.L  vBufB
; Out:   D2.B  the byte
; Uses:  D1, D2, D4, D5
;---------------------------------------------------------------------------------------------------
READ_RTC_BYTE:
        MOVEQ     #7,D5
        BCLR.B    #0,vDIRB(A1)                  ; bit 0 of the direction register: data is an input
        MOVE.B    D3,D4
        BSET.B    #1,D4                         ; D4 = D3 with the clock set
READ_RTC_BIT_LOOP:
        MOVE.B    D3,vBufB(A1)                  ; clock clear
        MOVE.B    D4,vBufB(A1)                  ; clock set
        MOVE.B    vBufB(A1),D1
        LSR.B     #1,D1                         ; X = bit 0, the data line
        ROXL.B    #1,D2                         ; into D2, high bit first
        DBF       D5,READ_RTC_BIT_LOOP
        BSET.B    #0,vDIRB(A1)                  ; data is an output again
        RTS
