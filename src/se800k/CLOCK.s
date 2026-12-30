; CLOCK.s
; The clock chip and its parameter RAM (OS/Clock.a)
;
; The start of SYSUTIL.s also tells about this file.
;
; FAULTS. WriteXPRAM has a fault.

;---------------------------------------------------------------------------------------------------
; ClkRW
;
; Reads or writes one byte of the clock chip. It is for callers that have a stack. It saves the
; registers and the interrupt mask, and then it goes to ClkNoMem through the vector JClkNoMem.
;
; In:    D1.W  the command. Bit 7 = 1: read. If the command has 2 bytes, byte 2 is the high byte.
;        D2.B  the byte to write
; Out:   D2.B  the byte from the chip, for a read command. A write command does not change D2.
; Uses:  D2
; Map:   CLKRW, and CLOCK, the name of the module
;---------------------------------------------------------------------------------------------------
ClkRW:
CLOCK:
        MOVE.W    SR,-(SP)                      ; ClkNoMem changes the interrupt mask
        MOVEM.L   D1/D3-D6/A0-A1/A5-A6,-(SP)
        ; JClkNoMem is the entry of the trap $A053 in the trap table. ClkNoMem returns through A5,
        ; because it does not use the stack.
        LEA       ClkRW.back(PC),A5             ; the return address
        MOVEA.L   JClkNoMem,A0
        JMP       (A0)
ClkRW.back:
        MOVEM.L   (SP)+,D1/D3-D6/A0-A1/A5-A6
        MOVE.W    (SP)+,SR                      ; also the interrupt mask
        RTS

;---------------------------------------------------------------------------------------------------
; XPRAMSetUp
;
; Puts the parts of the input of ReadXPRAM and WriteXPRAM into registers.
;
; Name:  ours
; In:    A0.L  the buffer
;        D0.L  the number of bytes in the high word, the first address in the low word
; Out:   A1.L  the buffer
;        D3.W  2, the loop count for the three high bits of the address
;        D4.W  the first address
;        D5.W  the number of bytes - 1
; Uses:  D0, D3-D5, A1
;---------------------------------------------------------------------------------------------------
XPRAMSetUp:
        MOVEA.L   A0,A1
        MOVEQ     #2,D3
        MOVE.W    D0,D4
        SWAP      D0
        MOVE.W    D0,D5
        SUBQ.W    #1,D5
        RTS

;---------------------------------------------------------------------------------------------------
; ReadXPRAM
;
; Reads bytes of the extended parameter RAM, the 256 bytes of the newer clock chip. It continues in
; the code of WriteXPRAM.
;
; In:    A0.L  the buffer
;        D0.L  the number of bytes in the high word, the first address in the low word
; Out:   D0.L  0, or prWrErr if the clock chip has only 20 bytes
; Uses:  D0
; Apple: OS/Clock.a:255-276 has the same entry and the same test of the chip
;---------------------------------------------------------------------------------------------------
ReadXPRAM:
        MOVEM.L   D1-D5/A1,-(SP)
        BSR.S     XPRAMSetUp
        MOVEQ     #$17,D0                       ; binary 10111: the start of a read command
        BRA.S     rwXCommon

;---------------------------------------------------------------------------------------------------
; WriteXPRAM
;
; Writes bytes to the extended parameter RAM. From rwXCommon on, ReadXPRAM uses the same code.
;
; The command has 16 bits: r0111aaa 0aaaaa00. The bit r is 1 for a read, and the 8 bits a are the
; address. The routine builds it one time and then adds 1 to the address part for each byte. A count
; of 0 transfers 65536 bytes, because the loop tests the count at its end.
;
; In:    A0.L  the buffer
;        D0.L  the number of bytes in the high word, the first address in the low word
; Out:   D0.L  0, or prWrErr if the clock chip has only 20 bytes
; Uses:  D0
; Apple: OS/Clock.a:255-276 has the same entry and the same test of the chip
;---------------------------------------------------------------------------------------------------
WriteXPRAM:
        MOVEM.L   D1-D5/A1,-(SP)
        BSR.S     XPRAMSetUp
        JSR       WPOFF(PC)                     ; before the test of the chip, see below
        MOVEQ     #7,D0                         ; binary 00111: the start of a write command
rwXCommon:
        BTST      #6,HWCfgFlags                 ; hwCbClock: does the chip have 256 bytes?
        BEQ.S     WriteXPRAM.rwXPRAMErr         ; an old chip
        ; Put the three high bits of the address after the start of the command. Then come a 0, the
        ; five low bits and two zeros.
WriteXPRAM.highBits:
        LSL.B     #1,D4
        ROXL.W    #1,D0
        DBF       D3,WriteXPRAM.highBits
        LSL.W     #1,D0                         ; the 0 in bit 7
        MOVEQ     #7-1,D3
WriteXPRAM.lowBits:
        LSL.B     #1,D4
        ROXL.W    #1,D0
        DBF       D3,WriteXPRAM.lowBits
        ; Read or write one byte.
WriteXPRAM.nextByte:
        MOVE.W    D0,D1
        ROR.W     #8,D1                         ; the first byte of the command goes to D1.B
        MOVE.B    (A1),D2                       ; the byte to write; a read ignores it
        BSR.S     ClkRW
        MOVE.B    D2,(A1)+                      ; a write stores the same byte again
        ; Add 1 to the address, which is in two parts with bit 7 between them. Bit 7 becomes 1, so
        ; that a carry goes through it from the low part to the high part. A carry out of the high
        ; part goes to the bits 11-14, and the two masks put 0111 there again.
        ; Thus address $00 comes after $FF. If there is no carry, bit 7 stays 1 in the next command.
        ORI.B     #$80,D0
        ADDQ.W    #4,D0                         ; 1 in the address part
        ANDI.W    #$BFFF,D0
        ORI.W     #$3800,D0
        DBF       D5,WriteXPRAM.nextByte
        ; The read also ends with this write to the chip. The chapter on the hardware in Inside
        ; Macintosh III tells you to do this after a read:
        ; if not, the chip can use more power from the battery.
        JSR       WPON(PC)
        MOVEQ     #0,D0
WriteXPRAM.exit:
        MOVEM.L   (SP)+,D1-D5/A1
        RTS
        ; An error in the ROM: if the chip is an old one, WriteXPRAM has removed the write
        ; protection and this path does not set it again. The SE and the Mac II do not come here,
        ; because their start code sets the flag of the new chip.
WriteXPRAM.rwXPRAMErr:
        MOVEQ     #prWrErr,D0                   ; the same code for a read
        BRA.S     WriteXPRAM.exit

;---------------------------------------------------------------------------------------------------
; ClkNoMem
;
; Sends a command to the clock chip, and then sends or receives one byte. It uses no stack and no
; variables, thus code that runs before the RAM is good can use it. The return addresses are in A5
; and A6.
;
; The chip has three lines at port B of the VIA (VIA1 in the Mac II): data (bit 0), clock (bit 1)
; and enable (bit 2, 0 = on). The routine makes the signals with software.
;
; In:    D1.W  the command. Bit 7 = 1: read. If bits 3-6 are 0111, the high byte is the second byte
;        of the command.
;        D2.B  the byte to write
;        A5.L  the return address
; Out:   D2.B  the byte from the chip, for a read command
;        SR    interrupt mask 3 or more: the caller must put the old mask back
; Uses:  D1-D6, A1, A6
; Apple: OS/IoPrimitives/ClockPRAMPrimitives.a:534-565, RTCClkNoMem, is a later form with the same
;        steps
; Doc:   Inside Macintosh III, chapter 2
;---------------------------------------------------------------------------------------------------
ClkNoMem:
        ORI.W     #hiIntMask,SR                 ; no interrupt in the middle of a command
        MOVEA.L   #VBase+vBufB,A1
        MOVE.B    (A1),D3
        MOVEQ     #vRTCClk,D4                   ; for the BSET in SendToClk
        ; D3 = the contents of port B with clock and enable 0. The routine writes this copy again
        ; and again. Thus no other code is permitted to change port B before the end.
        ANDI.B    #$F9,D3
        MOVE.W    D1,D6
        ANDI.W    #$78,D6
        CMPI.W    #$38,D6                       ; does the command have two bytes?
        BNE.S     ClkNoMem.NotExtended          ; no
        MOVE.W    D1,D6                         ; SendToClk changes D1
        LEA       ClkNoMem.secondByte(PC),A6    ; the return address, because there is no stack
        JMP       SendToClk(PC)
ClkNoMem.secondByte:
        LSR.W     #8,D1
        TST.B     D6                            ; the first byte has the read bit
        BRA.S     ClkNoMem.lastByte
ClkNoMem.NotExtended:
        TST.B     D1                            ; a command of 1 byte
ClkNoMem.lastByte:
        BMI.S     ClkNoMem.ItsRead              ; read command
        ; Write: send the command and then the byte.
        LEA       ClkNoMem.sendData(PC),A6
        JMP       SendToClk(PC)
ClkNoMem.sendData:
        MOVE.W    D2,D1
        LEA       ClkNoMem.sent(PC),A6
        JMP       SendToClk(PC)
ClkNoMem.sent:
        BRA.S     ClkNoMem.done
        ; Read: send the command and then receive the byte.
ClkNoMem.ItsRead:
        LEA       ClkNoMem.receive(PC),A6
        JMP       SendToClk(PC)
ClkNoMem.receive:
        LEA       ClkNoMem.done(PC),A6
        JMP       ReadFrClk(PC)
ClkNoMem.done:
        BSET      #vRTCEnb,(A1)                 ; end of the command
        JMP       (A5)                          ; return

;---------------------------------------------------------------------------------------------------
; SendToClk
;
; Sends one byte to the clock chip, the high bit first.
;
; Name:  Apple, OS/IoPrimitives/ClockPRAMPrimitives.a:583
; In:    D1.B  the byte
;        D3.B  the contents of port B, with clock and enable 0
;        D4    1, the number of the clock bit
;        A1.L  port B of the VIA
;        A6.L  the return address
; Out:   D3.B  the same, with the last bit in bit 0
; Uses:  D1, D3, D5
; Apple: OS/IoPrimitives/ClockPRAMPrimitives.a:583-595 has the same trick
;---------------------------------------------------------------------------------------------------
SendToClk:
        MOVEQ     #8-1,D5
        ; These three instructions put the next bit of D1 into bit 0 of D3, through the X flag. The
        ; old bit 0 of D3 goes into D1.
SendToClk.ShiftLoop:
        ROR.B     #1,D3                         ; remove the old data bit
        ROXL.B    #1,D1                         ; X = the high bit of D1
        ROXL.B    #1,D3                         ; X goes into bit 0 of D3
        MOVE.B    D3,(A1)                       ; the data bit, and the clock at 0
        BSET      D4,(A1)                       ; clock to 1: the chip takes the bit
        DBF       D5,SendToClk.ShiftLoop
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ReadFrClk
;
; Receives one byte from the clock chip, the high bit first. The data line is an input only during
; this routine.
;
; Name:  Apple, OS/IoPrimitives/ClockPRAMPrimitives.a:612
; In:    D3.B  the contents of port B, with clock and enable 0
;        A1.L  port B of the VIA
;        A6.L  the return address
; Out:   D2.B  the byte
; Uses:  D1, D2, D4, D5
; Apple: OS/IoPrimitives/ClockPRAMPrimitives.a:612-623 does the same
;---------------------------------------------------------------------------------------------------
ReadFrClk:
        MOVEQ     #8-1,D5
        BCLR      #vRTCData,vDIRB(A1)           ; the data line is an input
        MOVE.B    D3,D4
        BSET      #vRTCClk,D4                   ; D4 = D3 with the clock at 1
ReadFrClk.ShiftLoop:
        MOVE.B    D3,(A1)                       ; clock to 0
        MOVE.B    D4,(A1)                       ; clock to 1
        MOVE.B    (A1),D1
        LSR.B     #1,D1                         ; X = the data bit
        ROXL.B    #1,D2
        DBF       D5,ReadFrClk.ShiftLoop
        BSET      #vRTCData,vDIRB(A1)           ; an output again
        JMP       (A6)
