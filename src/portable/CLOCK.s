; CLOCK.s
; Clock and parameter RAM (OS/Clock.a)
; $0061AE-$0063A2
;
; The power chip has the clock and the parameter RAM of this machine. There is no clock chip on the
; VIA. OneSecInt is the handler for the interrupt of each second: it adds 1 to Time and looks for
; the time of the alarm. The traps that read and set the date, and the routines for the first 20
; bytes of the parameter RAM, are in SYSUTIL.s.
;
; THE PARAMETER RAM has 128 bytes. _ReadXPRam and _WriteXPRam use the addresses of the SE, which has
; 256 bytes, and MapXPRamAddr changes them with a table:
;
;     $00-$1F    $00 in the power chip
;     $40-$5F    $20
;     $70-$8F    $40, with the bytes of the Power Manager from $70 on
;     $E0-$FF    $60
;
; If a call includes a different address up to $FF, the result is the error -87, and no byte moves.
; The self-test sends its commands directly to the power chip. It uses the address in the chip.
;
; OLD ROUTINES. ClkRW and the trap $A053 are for the clock chip of the SE. In this ROM the trap goes
; to ClkNoMem, which only returns.
;
; FAULTS. MapXPRamAddr has a fault.

;---------------------------------------------------------------------------------------------------
; OneSecInt                                                                                 $0061AE
;
; The interrupt of each second, from the input CA2 of the VIA. The power chip makes the signal. The
; routine counts the seconds in Time. If the user set an alarm and its time is here, it clears bit 1
; of AlarmState. If bit 0 is also 0, NMGNEFILTER then makes a notification with an icon and the
; system beep. The name is that of the module in the map.
;
; Map:   ONESECINT and CLOCK
; In:    A1  the VIA
; Out:   none
; Uses:  D0
; Apple: OS/Clock.a:153-167
;---------------------------------------------------------------------------------------------------
OneSecInt:
CLOCK:
        MOVE.B    #1<<ifCA2,vIFR(A1)            ; clear the interrupt
        ADDQ.L    #1,Time
        BCLR      #5,AlarmState                 ; in the older ROMs, the signal for a flash each second. NMGNEFILTER does not look at it
        TST.B     SPVolCtl                      ; bit 7 = the alarm is on
        BPL.S     done_CLOCK                    ; off
        MOVE.L    SPAlarm,D0
        BEQ.S     done_CLOCK                    ; no alarm time
        CMP.L     Time,D0
        BHI.S     done_CLOCK                    ; the alarm time is not here
        BCLR      #1,AlarmState                 ; 0 = the alarm time is here
done_CLOCK:
        RTS

;---------------------------------------------------------------------------------------------------
; ClkRW                                                                                     $0061D8
;
; Reads or writes one byte of the clock chip in the SE. The Portable has no such chip: the power
; chip has the clock and the parameter RAM. The routine goes to the trap $A053 through JClkNoMem,
; and the ROM has only a return there (ClkNoMem). Thus this routine has no effect, unless a program
; puts a different routine into that vector.
;
; In:    D1.W  the command. Bit 7 = 1: read. If the command has 2 bytes, byte 2 is the high byte.
;        D2.B  the byte to write
; Out:   none
; Uses:  D2, only if the routine in JClkNoMem changes it
; Map:   CLKRW
;---------------------------------------------------------------------------------------------------
ClkRW:
        MOVE.W    SR,-(SP)                      ; in the SE, ClkNoMem changes the interrupt mask
        MOVEM.L   D1/D3-D6/A0-A1/A5-A6,-(SP)
        MOVEA.L   VIA,A1
        ; JClkNoMem is the entry of the trap $A053 in the trap table. ClkNoMem returns through A5,
        ; because it does not use the stack.
        LEA       ClkRW.back(PC),A5             ; the return address
        MOVEA.L   JClkNoMem,A0
        JMP       (A0)
ClkRW.back:
        MOVEM.L   (SP)+,D1/D3-D6/A0-A1/A5-A6
        MOVE.W    (SP)+,SR                      ; also the interrupt mask
        RTS
XPRamMap:
        ; The parameter RAM. The power chip has 128 bytes, and the SE has 256. The table gives the
        ; address in the chip for each address of the SE. $AA has bit 7 = 1: the Portable does not
        ; have this byte.
        DC.B      $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F ; $00
        DC.B      $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F ; $10
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $20
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $30
        DC.B      $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F ; $40
        DC.B      $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$3A,$3B,$3C,$3D,$3E,$3F ; $50
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $60
        DC.B      $40,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; $70: the bytes of the Power Manager
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; $80
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $90
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $A0
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $B0
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $C0
        DC.B      $AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA,$AA ; $D0
        DC.B      $60,$61,$62,$63,$64,$65,$66,$67,$68,$69,$6A,$6B,$6C,$6D,$6E,$6F ; $E0
        DC.B      $70,$71,$72,$73,$74,$75,$76,$77,$78,$79,$7A,$7B,$7C,$7D,$7E,$7F ; $F0

;---------------------------------------------------------------------------------------------------
; MapXPRamAddr                                                                              $0062F4
;
; Changes an address of the parameter RAM of the SE into the address in the power chip, for
; _ReadXPRam and _WriteXPRam. All bytes of the call must be there. Bytes that are in sequence in the
; SE are also in sequence in the chip.
;
; Name:  ours
; In:    D0.L  high word = the number of bytes, low word = the first address
; Out:   D0.L  high word = the number of bytes, low byte = the address in the chip, if EQ
;        the condition codes: EQ = correct, NE = an address is not there, or the number is 0
; Uses:  D0-D2, A1
;---------------------------------------------------------------------------------------------------
MapXPRamAddr:
        MOVEQ     #1,D2                         ; not 0: an error
        MOVE.L    D0,D1                         ; the low word is the address
        LEA       XPRamMap(PC),A1
        ADDA.W    D1,A1
        SWAP      D1                            ; the number of bytes
        SUBQ.W    #1,D1
        BMI.S     MapXPRamAddr.result           ; no bytes
MapXPRamAddr.test:
        TST.B     (A1)+
        BMI.S     MapXPRamAddr.result           ; not in this machine
        DBF       D1,MapXPRamAddr.test
        LEA       XPRamMap(PC),A1               ; all are there
        ADDA.W    D0,A1
        MOVE.B    (A1),D0                       ; the address in the chip
        MOVEQ     #0,D2
MapXPRamAddr.result:
        TST.L     D2
        RTS

;---------------------------------------------------------------------------------------------------
; ReadXPRAM                                                                                 $00631A
;
; The trap _ReadXPRam ($A051): reads bytes of the parameter RAM, with one command to the power chip.
;
; In:    D0.L  high word = the number of bytes, low word = the first address
;        A0.L  address for the bytes
; Out:   D0.L  0, an error of _PMgrOp, or -87 (prWrErr) if the machine does not have all these
;              bytes. Then no byte is read. A number of 0 also gives -87
; Uses:  D0
;---------------------------------------------------------------------------------------------------
ReadXPRAM:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        BSR.S     MapXPRamAddr
        BNE.S     XPRamNotThere                 ; not in this machine
        LEA       -pmBlkSize(SP),SP
        LEA       pmData(SP),A1                 ; the message: address and number
        MOVE.L    A0,pmRBuffer(SP)              ; the bytes go directly to the caller
        MOVE.L    A1,pmSBuffer(SP)
        MOVE.B    D0,(A1)+
        SWAP      D0
        MOVE.B    D0,(A1)
        MOVE.W    #2,pmLength(SP)
        MOVE.W    #xPramRead,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        LEA       pmBlkSize(SP),SP
        MOVEM.L   (SP)+,D1-D2/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; WriteXPRAM                                                                                $006350
;
; The trap _WriteXPRam ($A052): writes bytes of the parameter RAM. The message is on the stack: the
; address, the number, and the bytes.
;
; In:    D0.L  high word = the number of bytes, low word = the first address
;        A0.L  address of the bytes
; Out:   D0.L  0, an error of _PMgrOp, or -87 (prWrErr) if the machine does not have all these
;              bytes. Then no byte is written. A number of 0 also gives -87
; Uses:  D0
;---------------------------------------------------------------------------------------------------
WriteXPRAM:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        BSR.S     MapXPRamAddr
        BNE.S     XPRamNotThere                 ; not in this machine
        MOVE.L    D0,D1
        SWAP      D1
        ADDI.W    #pmData+2+3,D1                ; the block, the 2 bytes, the data, and up to an even number
        BCLR      #0,D1
        SUBA.W    D1,SP
        LEA       pmData(SP),A1
        MOVE.L    A1,pmRBuffer(SP)
        MOVE.L    A1,pmSBuffer(SP)
        MOVE.B    D0,(A1)+                      ; the address in the chip
        SWAP      D0
        MOVE.B    D0,(A1)+                      ; the number of bytes
        MOVE.W    D0,pmLength(SP)
        ADDQ.W    #2,pmLength(SP)               ; with the address and the number
        SUBQ.W    #1,D0
WriteXPRAM.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D0,WriteXPRAM.copy
        MOVE.W    #xPramWrite,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        ADDA.W    D1,SP
        MOVEM.L   (SP)+,D1-D2/A0-A1
        RTS
XPRamNotThere:
        ; The end of the 2 traps for an address that the machine does not have.
        MOVEQ     #prWrErr,D0
        MOVEM.L   (SP)+,D1-D2/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; ClkNoMem                                                                                  $0063A0
;
; The trap $A053, which reads and writes the clock chip of the SE without RAM. Here it only returns
; to the address in A5, because the power chip has the clock and the parameter RAM.
;
; In:    A5.L  the return address
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
ClkNoMem:
        JMP       (A5)
