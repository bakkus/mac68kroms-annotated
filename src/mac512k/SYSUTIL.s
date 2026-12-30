; SYSUTIL.s
; Parameter RAM, dates, and OS utilities
; $004DA8-$005032
;
; The 20-byte parameter RAM and the clock longword. The clock chip is reached only through ClkRW
; in CLOCK.s. A copy of the 20 bytes is kept in low memory from SPValid ($01F8) through PCDeskPat
; ($020B). The bytes are SPValid, the byte at $01F9, SPATalkB, SPConfig, SPPortA, SPPortB,
; SPAlarm, SPFont, SPKbd, SPVolCtl, SPClikCaret, the byte at $020A, and PCDeskPat. Time ($020C)
; is the next longword, not one of the 20. This file does not convert Time to a date record.
;
; ReadParam copies chosen bytes of that low-memory image. It does not touch the chip. WriteParam
; merges chosen bytes from the caller's buffer into the image, writes all 20 bytes to the chip,
; and reads them back. Bit 0 of the mask is the first byte.
;
; A command byte to the chip has bit 7 set for a read and clear for a write. The other bits stay
; in the values this file loads, and a run of bytes adds or subtracts 4 for each next byte.
; The 20 bytes are 16 commands from $41 (write) or $C1 (read), then 4 from $21 or $A1. The time
; is written as four bytes from command $01, low byte first. It is read as eight bytes from $9D
; down to $81. InitUtil also writes 0 with command $31. Write protection is command $35 with data
; $55 (off) or $D5 (on).
;
; MYROM.s calls InitUtil while the machine is starting. _Delay waits on Ticks. CmpString and
; UprString share STRING_XLATE. The dispatch slot for _UprString ($A054) is also _FontDispatch
; ($A854), so both labels are on that routine.
;
; Doc:   Inside Macintosh Vol II, Operating System Utilities. Delay waits on Ticks
; Apple: SysUtil.a. The 1994 WriteParam does not take a mask or a buffer, and its InitUtil also
;        checks a signature in the 256-byte parameter RAM. The routines here use one-byte commands
;        only
;

;---------------------------------------------------------------------------------------------------
; ReadParam                                                                                 $004DA8
;
; _ReadParam. Copies bytes from the low-memory parameter RAM into the caller's buffer. The chip
; is not read. Bit n of D0 selects byte n, starting at SPValid. Only the first 20 bits are used.
; Selected bytes are packed together in the buffer.
;
; In:    A0.L  the buffer, one byte for each 1 bit in the mask
;        D0.L  the mask
; Out:   D0.L  0
;        A0.L  the address after the last byte copied
; Uses:  D0, D2, A0, A1
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
ReadParam:
        LEA       SPValid,A1
        BSR.S     READPARAM_CONT
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; READPARAM_CONT                                                                            $004DB2
;
; Copies the selected bytes of a 20-byte block. ReadParam passes the low-memory image as the
; source. WriteParam exchanges the registers first, so the source is the caller's buffer and the
; destination is the low-memory image.
;
; In:    A1.L  source, 20 bytes
;        A0.L  destination
;        D0.L  mask. Bit 0 selects the first byte
; Out:   A0.L  just past the last byte written
;        A1.L  just past the source block
; Uses:  D0, D2, A0, A1
;---------------------------------------------------------------------------------------------------
READPARAM_CONT:
        MOVEQ     #19,D2                        ; 20 bytes
READPARAM_LOOP:
        LSR.L     #$1,D0                        ; bit 0 into the carry, then the next bit
        BCC.S     READPARAM_SKIP
        MOVE.B    (A1),(A0)+
READPARAM_SKIP:
        ADDQ.L    #1,A1                         ; the source advances for a 0 bit as well
        DBF       D2,READPARAM_LOOP
        RTS

;---------------------------------------------------------------------------------------------------
; WriteParam                                                                                $004DC2
;
; _WriteParam. Merges the caller's bytes into the low-memory image, writes all 20 bytes to the
; chip, reads them into Scratch20, and compares the five longwords. A difference returns prWrErr.
;
; In:    A0.L  the bytes to merge, one per 1 bit in the mask
;        D0.L  the mask, as for ReadParam
; Out:   D0.L  0, or prWrErr (-87) if the chip did not read back the same 20 bytes
; Uses:  D0-D2, A0, A1, and what ClkRW uses. Scratch20 is overwritten
; Doc:   Inside Macintosh Vol II, Operating System Utilities
; Apple: SysUtil.a. The 1994 WriteParam does not take a mask or a buffer
;---------------------------------------------------------------------------------------------------
WriteParam:
        LEA       SPValid,A1
        EXG       A0,A1                         ; source = caller, destination = low memory
        BSR.S     READPARAM_CONT
        BSR.W     WPOFF_CONT                    ; all 20 bytes, not only the merged ones
        LEA       Scratch20,A1
        BSR.W     ReadPRAM
        LEA       SPValid,A0
        MOVEQ     #-87,D0                       ; prWrErr
        MOVEQ     #4,D2                         ; five longwords
WRITEPARAM_LOOP:
        CMPM.L    (A0)+,(A1)+
        BNE.S     WRITEPARAM_ERR
        DBF       D2,WRITEPARAM_LOOP
        MOVEQ     #0,D0
WRITEPARAM_ERR:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadDateTime                                                                              $004DEA
;
; _ReadDateTime. Reads the clock into Time and copies that longword to the caller. The value is
; kept even when the two copies on the chip did not match. D0 is then 0 or clkRdErr.
;
; In:    A0.L  where the longword goes
; Out:   D0.L  0, or clkRdErr (-85)
;        (A0).L  Time, seconds since 1904-01-01 00:00:00
;        Time  the same longword
; Uses:  D0, and what INITUTIL_CONT uses
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
ReadDateTime:
        BSR.W     INITUTIL_CONT
        MOVE.L    Time,(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; SetDateTime                                                                               $004DF4
;
; _SetDateTime. Stores D0 in Time and writes it to the chip. The result is the result of that
; write: 0, clkRdErr, or clkWrErr.
;
; In:    D0.L  seconds since 1904-01-01 00:00:00
; Out:   D0.L  0, clkRdErr (-85), or clkWrErr (-86)
;        Time  the longword read back, which is not D0 if the write failed
; Uses:  D0, and what INITUTIL_CONT_2 uses
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
SetDateTime:
        MOVE.L    D0,Time
        BRA.W     INITUTIL_CONT_2

;---------------------------------------------------------------------------------------------------
; Delay                                                                                     $004DFC
;
; _Delay. Waits until Ticks reaches the sum of its value now and the count in A0. Ticks changes
; only while interrupts are enabled, so the status register is set to $2000 (supervisor, mask 0)
; and the previous mask is not restored.
;
; The compare is signed. If the sum has the high bit set and Ticks does not, the wait ends on the
; first test.
;
; In:    A0.L  how many ticks to wait. 60 ticks are one second
; Out:   D0.L  the tick value that ends the wait. Ticks may already be past it
;        SR    supervisor, interrupt mask 0
; Uses:  D0
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
Delay:
        MOVE.W    #$2000,SR                     ; interrupts on, or Ticks stays still
        MOVE.L    Ticks,D0
        ADD.L     A0,D0
DELAY_LOOP:
        CMP.L     Ticks,D0
        BGT.S     DELAY_LOOP                    ; signed: a negative target does not wait
        RTS

;---------------------------------------------------------------------------------------------------
; CmpString                                                                                 $004E0E
;
; _CmpString. Compares two strings of bytes, not Pascal strings: the lengths are in D0, and A0
; and A1 point at the first byte. Different lengths are not equal. Equal lengths are compared
; after STRING_XLATE. A length of 0 does not enter the loop, so two empty strings are equal.
;
; The label UPRSTRING_XLATE_BASE is on the length compare because that address is $80 bytes before
; UPRSTRING_TBL. STRING_XLATE indexes the mark table from here.
;
; Restoring D3 replaces the flags. D0 is still 0 or 1. The trap dispatcher tests D0 on the way out.
;
; In:    A0.L  first string
;        A1.L  second string
;        D0.L  length of the first string in the high word, of the second in the low word
;        D1.W  the trap word. Bit 9 set: strip marks. Bit 10 set: do not fold case
; Out:   D0.L  0 if equal, 1 if not
; Uses:  D0-D2, A0, A1. D3 is saved
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
CmpString:
        MOVE.L    D3,-(SP)
        MOVE.W    D0,D2                         ; length of the string at A1
        SWAP      D0                            ; length of the string at A0
UPRSTRING_XLATE_BASE:
        CMP.W     D0,D2
        BNE.S     CMPSTRING_NEQ
        MOVEQ     #0,D2                         ; STRING_XLATE indexes with D2.W
        BRA.S     CMPSTRING_NEXT                ; DBF first: a length of 0 compares equal
CMPSTRING_LOOP:
        MOVE.B    (A1)+,D2
        BSR.S     STRING_XLATE
        MOVE.B    D2,D3
        MOVE.B    (A0)+,D2
        BSR.S     STRING_XLATE
        CMP.B     D2,D3
        BNE.S     CMPSTRING_NEQ
CMPSTRING_NEXT:
        DBF       D0,CMPSTRING_LOOP
        MOVEQ     #0,D0
        BRA.S     CMPSTRING_EXIT
CMPSTRING_NEQ:
        MOVEQ     #1,D0
CMPSTRING_EXIT:
        MOVE.L    (SP)+,D3
        RTS

;---------------------------------------------------------------------------------------------------
; STRING_XLATE                                                                              $004E38
;
; Folds the byte in D2. Bit 9 of D1 set: bytes $80 through $CD are replaced from UPRSTRING_TBL.
; The index is UPRSTRING_XLATE_BASE plus the byte, which is the table plus the byte minus $80.
; Bit 9 clear: the byte is not changed by that table.
;
; Bit 10 of D1 clear: fold to upper case. Bytes $61 through $9F come from the second part of the
; table, at STRING_XLATE_DONE+1 plus the byte. Bytes $BE and $BF lose $10, becoming $AE and $AF.
; Byte $CF loses 1, becoming $CE. Bit 10 set: the case is left as it is.
;
; In:    D2.W  the byte in the low 8 bits. The high byte must be 0
;        D1.W  the trap word, bits 9 and 10 as above
; Out:   D2.B  the folded byte
; Uses:  D2
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
STRING_XLATE:
        BTST.B    #9,D1                         ; set: strip marks
        BEQ.S     STRING_XLATE_LOWER
        CMPI.B    #$80,D2
        BCS.S     STRING_XLATE_LOWER
        CMPI.B    #$CD,D2
        BHI.S     STRING_XLATE_LOWER
        MOVE.B    UPRSTRING_XLATE_BASE(PC,D2.W),D2 ; table byte (D2-$80)
STRING_XLATE_LOWER:
        BTST.B    #$0A,D1                       ; set: keep the case
        BNE.S     STRING_XLATE_DONE
        CMPI.B    #$61,D2                       ; 'a'
        BCS.S     STRING_XLATE_DONE
        CMPI.B    #$9F,D2
        BHI.S     STRING_XLATE_AC
        MOVE.B    STRING_XLATE_DONE+1(PC,D2.W),D2 ; second table, index D2-$61
        BRA.S     STRING_XLATE_DONE
STRING_XLATE_AC:
        CMPI.B    #$BE,D2
        BCS.S     STRING_XLATE_DONE
        CMPI.B    #$BF,D2
        BHI.S     STRING_XLATE_AE
        SUBI.B    #$10,D2                       ; $BE->$AE, $BF->$AF
        BRA.S     STRING_XLATE_DONE
STRING_XLATE_AE:
        CMPI.B    #$CF,D2
        BNE.S     STRING_XLATE_DONE
        SUBQ.B    #1,D2                         ; $CF->$CE
STRING_XLATE_DONE:
        RTS

;---------------------------------------------------------------------------------------------------
; UprString                                                                                 $004E82
;
; _UprString. Rewrites each byte of the string through STRING_XLATE. A length of 0 writes nothing.
; FontDispatch is the same address: _FontDispatch ($A854) and _UprString ($A054) are one dispatch
; slot, and the instructions here are the case fold.
;
; For an OS trap, D1 is the trap word. Bit 9 set strips marks. Bit 10 set leaves the case alone,
; which means a call with neither bit set folds case and keeps marks.
;
; In:    A0.L  the bytes
;        D0.W  how many
;        D1.W  the trap word, as for STRING_XLATE
; Out:   D0.L  0
;        the bytes at A0, folded
; Uses:  D0-D2, A0
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
UprString:
FontDispatch:
        MOVEQ     #0,D2
        BRA.S     UPRSTRING_LOOP_2
UPRSTRING_LOOP:
        MOVE.B    (A0),D2
        BSR.S     STRING_XLATE
        MOVE.B    D2,(A0)+
UPRSTRING_LOOP_2:
        DBF       D0,UPRSTRING_LOOP
        MOVEQ     #0,D0
        RTS
; UPRSTRING_TBL, 142 bytes at $004E94. The first 78 bytes ($80 through $CD) are the mark table:
; UPRSTRING_XLATE_BASE(PC,D2) lands here when D2 is $80. The next 63 bytes are the upper-case
; table for $61 through $9F: STRING_XLATE_DONE+1(PC,D2) lands on the 'A' after 'AO' when D2 is
; $61. The last $00 is padding so ReadPRAM is even. $9F maps to the $86 before that pad.
; $BE, $BF, and $CF are folded in STRING_XLATE, not by this second table.
UPRSTRING_TBL:
        DC.B      'AACENOUaaaaaaceeeeiiiinooooouuuu' ; $80-$9F, base letters
        DC.W      $A0A1,$A2A3,$A4A5,$A6A7,$A8A9,$AAAB,$ACAD,$AE4F ; $A0-$AF, $AF->$4F
        DC.W      $B0B1,$B2B3,$B4B5,$B6B7,$B8B9,$BA61,$6FBD,$BE6F ; $B0-$BF
        DC.W      $C0C1,$C2C3,$C4C5,$C6C7,$C8C9,$CA41 ; $C0-$CB
        DC.B      'AOABCDEFGHIJKLMNOPQRSTUVWXYZ{|}~' ; $CC 'A', $CD 'O', then 'A'..'~' for $61 up
        DC.W      $7F80,$8182,$8384,$8586,$87CB,$8980,$CC81,$8283
        DC.W      $8F90,$9192,$9394,$9584,$9798,$9985,$CD9C,$9D9E
        DC.W      $8600                          ; $9F->$86, then the pad

;---------------------------------------------------------------------------------------------------
; ReadPRAM                                                                                  $004F22
;
; Reads the 20 parameter bytes from the chip into the buffer at A1. The first 16 commands start
; at $C1 and the next 4 at $A1. Each step adds 4. $C1 and $A1 are the read form (bit 7 set) of
; the write commands $41 and $21.
;
; In:    A1.L  a buffer of 20 bytes
; Out:   the buffer. A1 is restored to the address that was passed
; Uses:  none. D1, D2, D5, and A1 are saved. D2 is the byte ClkRW returns
; Doc:   Guide to the Macintosh Family Hardware, the parameter RAM
;---------------------------------------------------------------------------------------------------
ReadPRAM:
        MOVEM.L   D1-D2/D5/A1,-(SP)
        MOVEQ     #-63,D1                       ; $C1, read the first byte
        MOVEQ     #15,D5                        ; 16 bytes
        BSR.S     READPRAM_LOOP
        MOVEQ     #-95,D1                       ; $A1, read byte 16
        MOVEQ     #3,D5                         ; 4 bytes
        BSR.S     READPRAM_LOOP
        MOVEM.L   (SP)+,D1-D2/D5/A1
        RTS

;---------------------------------------------------------------------------------------------------
; READPRAM_LOOP                                                                             $004F38
;
; Reads D5+1 clock bytes into A1. D1 is the first command. Bit 7 of a command from ReadPRAM is
; set, so ClkRW reads.
;
; In:    D1.B  first command
;        D5.W  count minus 1
;        A1.L  buffer
; Out:   A1.L  just past the last byte
; Uses:  D1, D2, D5, A1
;---------------------------------------------------------------------------------------------------
READPRAM_LOOP:
        BSR.W     ClkRW
        MOVE.B    D2,(A1)+
        ADDQ.B    #4,D1                         ; next command
        DBF       D5,READPRAM_LOOP
        RTS
; Twenty default bytes, written to SPValid and to the chip when SPValid is not $A8.
; $A8 is SPValid. Then $00 at $01F9, SPATalkB $00, SPConfig $00, SPPortA $CC0A, SPPortB $CC0A,
; SPAlarm 0, SPFont 2, SPKbd $6300, SPVolCtl 3, SPClikCaret $88, $00 at $020A, PCDeskPat $4C.
READPRAM_CONT:
        DC.W      $A800,$0000,$CC0A,$CC0A,$0000,$0000,$0002,$6300
        DC.W      $0388,$004C

;---------------------------------------------------------------------------------------------------
; InitUtil                                                                                  $004F5A
;
; _InitUtil. Called from MYROM.s at startup. Turns write protection off, writes 0 with command
; $31, turns protection on, reads the 20 bytes into SPValid, and reads the time into Time. If the
; first byte is not $A8, the default table is copied over the 20 bytes, written to the chip, and
; D0 is prInitErr. A clock read error is not kept: D0 is set again after INITUTIL_CONT.
;
; In:    none
; Out:   D0.L  0, or prInitErr (-88) if the defaults were written
;        SPValid  the 20 bytes
;        Time  the longword read from the chip
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol II, Operating System Utilities
; Apple: SysUtil.a. The later InitUtil also checks the 256-byte area
;---------------------------------------------------------------------------------------------------
InitUtil:
        MOVEQ     #0,D0
        BSR.W     WPOff
        MOVEQ     #49,D1                        ; command $31
        CLR.B     D2                            ; data 0
        BSR.W     ClkRW
        BSR.W     WPOn
        LEA       SPValid,A1
        BSR.S     ReadPRAM                      ; A1 comes back still at SPValid
        BSR.S     INITUTIL_CONT
        MOVEQ     #0,D0
        CMPI.B    #$A8,(A1)                     ; SPValid
        BEQ.S     INITUTIL_OK
        MOVEQ     #-88,D0                       ; prInitErr
        MOVEQ     #4,D1                         ; five longwords
        LEA       READPRAM_CONT(PC),A0
INITUTIL_LOOP:
        MOVE.L    (A0)+,(A1)+
        DBF       D1,INITUTIL_LOOP
        BSR.S     WPOFF_CONT
INITUTIL_OK:
        RTS

;---------------------------------------------------------------------------------------------------
; INITUTIL_CONT                                                                             $004F8E
;
; Reads eight clock bytes into Scratch20 and accepts them when the first longword equals the
; second. The commands run from $9D down to $81, subtracting 4 each time. The first four of those
; commands are the last four with bit 4 set. The first longword is stored in Time either way.
; One retry. The flags on return follow D0.
;
; In:    none
; Out:   D0.W  0, or clkRdErr (-85). Z follows D0
;        Time  the first four bytes of the last try
;        Scratch20  the eight bytes
; Uses:  D0. D1, D2, D4, D5, A2, and A3 are saved
; Doc:   Inside Macintosh Vol II, Operating System Utilities. The hardware guide says to read the
;        time until two reads agree
;---------------------------------------------------------------------------------------------------
INITUTIL_CONT:
        MOVEM.L   D1-D2/D4-D5/A2-A3,-(SP)
        MOVEQ     #1,D4                         ; two tries
        MOVEQ     #0,D0
INITUTIL_LOOP_2:
        MOVEQ     #-99,D1                       ; $9D
        MOVEQ     #7,D5                         ; eight bytes
        LEA       Scratch20,A2
        MOVEA.L   A2,A3
INITUTIL_LOOP_3:
        BSR.W     ClkRW
        MOVE.B    D2,(A2)+
        SUBQ.B    #4,D1
        DBF       D5,INITUTIL_LOOP_3
        CMPM.L    (A3)+,(A3)+                   ; first four bytes against the next four
        BEQ.S     INITUTIL_FOUND
        DBF       D4,INITUTIL_LOOP_2
        MOVEQ     #-85,D0                       ; clkRdErr
INITUTIL_FOUND:
        MOVE.L    Scratch20,Time
        MOVEM.L   (SP)+,D1-D2/D4-D5/A2-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; INITUTIL_CONT_2                                                                           $004FC4
;
; Writes Time to the chip and reads it back. Write protection is off for the whole routine.
; Each try writes four bytes, low byte first: command $01, then $05, $09, and $0D, and the data
; shifts right eight bits after each byte. INITUTIL_CONT then reads. A read error is returned as
; it is. If the longword read back equals the value that was written, D0 is 0. Otherwise the
; write is tried once more, and clkWrErr is returned if it still differs.
;
; ClkRW returns with RTE, so the flags at the end of this routine are not D0. The dispatcher
; tests D0.
;
; In:    Time  the longword to write
; Out:   D0.L  0, clkRdErr (-85), or clkWrErr (-86)
;        Time  the longword read back
; Uses:  D0. D1-D5 are saved
; Doc:   Inside Macintosh Vol II, Operating System Utilities
;---------------------------------------------------------------------------------------------------
INITUTIL_CONT_2:
        MOVEM.L   D1-D5,-(SP)
        BSR.S     WPOff
        MOVE.L    Time,D3                       ; the read stores into Time
        MOVEQ     #1,D5                         ; two tries
INITUTIL_LOOP_4:
        MOVE.L    D3,D2
        MOVEQ     #1,D1                         ; command $01, write the low byte
        MOVEQ     #3,D4                         ; four bytes
INITUTIL_LOOP_5:
        BSR.S     ClkRW                         ; bit 7 clear: a write of D2.B
        ADDQ.B    #4,D1
        LSR.L     #$8,D2                        ; next higher byte
        DBF       D4,INITUTIL_LOOP_5
        BSR.S     INITUTIL_CONT
        BNE.S     INITUTIL_ERR_2                ; the read failed
        CMP.L     Time,D3
        BEQ.S     INITUTIL_ERR_2                ; the chip has the value that was written
        DBF       D5,INITUTIL_LOOP_4
        MOVEQ     #-86,D0                       ; clkWrErr
INITUTIL_ERR_2:
        BSR.S     WPOn
        MOVEM.L   (SP)+,D1-D5
        RTS

;---------------------------------------------------------------------------------------------------
; WPOn                                                                                      $004FF8
;
; Turns on write protection. Command $35, data $D5. Bit 7 of the data is set; WPOff sends $55.
;
; In:    none
; Out:   none
; Uses:  D1, D2, and what ClkRW uses
; Doc:   Guide to the Macintosh Family Hardware, the real-time clock
;---------------------------------------------------------------------------------------------------
WPOn:
        MOVEQ     #53,D1                        ; command $35
        MOVEQ     #-43,D2                       ; data $D5
        BRA.S     ClkRW

;---------------------------------------------------------------------------------------------------
; WPOff                                                                                     $004FFE
;
; Turns off write protection. Command $35, data $55. A write to the chip is done between WPOff
; and WPOn.
;
; In:    none
; Out:   none
; Uses:  D1, D2, and what ClkRW uses
; Doc:   Guide to the Macintosh Family Hardware, the real-time clock
;---------------------------------------------------------------------------------------------------
WPOff:
        MOVEQ     #53,D1                        ; command $35
        MOVEQ     #85,D2                        ; data $55
        BRA.S     ClkRW

;---------------------------------------------------------------------------------------------------
; WPOFF_CONT                                                                                $005004
;
; Writes the 20 low-memory bytes to the chip. Protection is off only for the write. Sixteen bytes
; start at command $41 and four at command $21. Bit 7 is clear, so each ClkRW writes.
;
; In:    SPValid  the 20 bytes
; Out:   none
; Uses:  none. D1-D3 and A2 are saved
; Doc:   Guide to the Macintosh Family Hardware, the parameter RAM
;---------------------------------------------------------------------------------------------------
WPOFF_CONT:
        MOVEM.L   D1-D3/A2,-(SP)
        BSR.S     WPOff
        LEA       SPValid,A2
        MOVE.B    #$41,D1                       ; write the first byte
        MOVEQ     #15,D3                        ; 16 bytes
        BSR.S     WPOFF_LOOP
        MOVE.B    #$21,D1                       ; write byte 16
        MOVEQ     #3,D3                         ; 4 bytes
        BSR.S     WPOFF_LOOP
        BSR.S     WPOn
        MOVEM.L   (SP)+,D1-D3/A2
        RTS

;---------------------------------------------------------------------------------------------------
; WPOFF_LOOP                                                                                $005026
;
; Writes D3+1 bytes from A2. D1 is the first command and increases by 4.
;
; In:    A2.L  the bytes
;        D1.B  first command, bit 7 clear
;        D3.W  count minus 1
; Out:   A2.L  just past the last byte
; Uses:  D1-D3, A2
;---------------------------------------------------------------------------------------------------
WPOFF_LOOP:
        MOVE.B    (A2)+,D2
        BSR.S     ClkRW
        ADDQ.B    #4,D1
        DBF       D3,WPOFF_LOOP
        RTS
