; 009BD8-SysUtil.s
; Strings, parameter RAM, date and other utilities (OS/SysUtil.a, Clock.a)
; $009BD8-$00A352
;
; This module has 3 parts: the string compare, the clock chip with its parameter RAM, and small
; traps such as _Delay. AsyncPatch is an empty hook for the serial driver.
;
; COPIES IN LOW MEMORY. The system uses copies of the data in the clock chip. At the start, GetPRAM
; in 000048-StartInit.s calls InitUtil. It reads the time into Time, and 20 bytes of parameter RAM
; into SysParam. Then OneSecInt in 002B24-Interrupts.s adds 1 to Time each second. ReadParam copies
; only from SysParam. To change a value, a program writes it into SysParam and calls WriteParam,
; which writes all 20 bytes to the chip.
;
; THE PARAMETER RAM. The chip of the SE has 256 bytes. ReadXPRAM and WriteXPRAM use all of them. The
; routines for SysParam use the shorter commands of the first chip, which has only 20 bytes. The ROM
; uses these addresses:
;
;     $01         the wait for the internal hard disk (000C8E-StartSearch.s)
;     $02         the SCSI ID of the Macintosh (01A19C-SCSIMgr.s)
;     $08-$0B     bytes 16 to 19 of SysParam
;     $0C-$0F     'Bugs', the sign of good data for the 256 bytes
;     $10-$1F     bytes 0 to 15 of SysParam. Byte 0 is $A8, the sign for the 20 bytes
;     $78-$7B     the default startup disk (000C8E-StartSearch.s)
;     $F0-$FB     the result of a test, if a program asks for it (001BDE-SelfTest.s)
;
; Only the ROM of the Classic uses these addresses too. Its network start is in 01D91C-NetBoot.s,
; and its ROM disk is in 03E1BE-EDisk.s. They use some addresses for different data. Thus the data
; of one replaces the data of the other.
;
;     $04-$07     network start: system, protocol, last error, flags
;     $20-$3F     network start: the end of the hash value, the start of the user name
;                 ROM disk: name of the user
;     $40-$5A     ROM disk: name of the volume
;     $5C-$66     ROM disk: password, and the log-on method in the last byte
;     $67-$6A     ROM disk: folder of the start-up application
;     $80         brightness of the screen (03E000-Screen.s)
;     $8B-$AA     network start: the end of the user name, the password, number of the server
;                 ROM disk: name of the server
;     $AB-$AD     network start: times for the search of a server, first byte of the hash value
;     $BC         network start: second byte of the hash value
;     $BD-$DC     ROM disk: name of the zone
;     $C8-$DF     plan and results of the burn-in (03E9F6-BurnIn.s)
;     $E0-$E3     the selected network (0218A2-ATBootLoad.s)
;     $F0-$FF     ROM disk: name of the start-up application
;
; If $A8 is not there, InitUtil writes the default values of the table PRAMInit to SysParam and to
; the chip. If 'Bugs' is not there, it writes 'Bugs' and clears the bytes $00-$07 and $20-$FF.
;
; A CALL TO THE CHIP. All routines of this module use ClkRW, which transfers one byte. ClkRW goes to
; ClkNoMem through the vector JClkNoMem. ClkNoMem uses no stack: its return addresses are in A5 and
; A6. SendToClk and ReadFrClk move the 8 bits through port B of the VIA. Before a write, WPOFF
; removes the write protection of the chip. After it, WPON sets the protection again.
;
; STRINGS. The trap word selects how the 3 string routines use letters. The trap dispatcher puts it
; into D1. Canonizer changes each character with these tables:
;
;     bit 9 = 1     StripTab removes the mark of a letter
;     bit 10 = 0    UpperTab changes a small letter to a capital letter
;
; Then the compare uses the weights from CmpTab. They put a letter with a mark near its base letter.
; CmpString only tells if 2 strings are equal. The ROM uses it, for example, for the names of
; drivers, resources and volumes. RelString also tells which string comes first. It gives the order
; of the names in the catalog of an HFS disk (007B12-Catalog.s). Thus the 2 tables UpperTab and
; CmpTab are a part of the format of the disk.
;
; FAULTS. Delay and UprString have faults.

;---------------------------------------------------------------------------------------------------
; AsyncPatch                                                                                $009BD8
;
; The trap $A0BE, which Apple calls _AsyncPatch. It is a hook for a patch of the serial driver. This
; routine is empty. The serial driver calls the hook at 6 places, through vAsyncPatch.
;
; In:    none
; Out:   none
; Uses:  none
; Apple: OS/SysUtil.a:217-218. The name of the trap: Internal/C/SerialHALEqu.h:289
; Map:   ASYNCPATCH, SYSUTIL, the name of the module, and SGLDREND, the end label of the module before
;---------------------------------------------------------------------------------------------------
AsyncPatch:
SGLDREND:
SYSUTIL:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadParam                                                                                 $009BDA
;
; Copies selected bytes of SysParam, the copy of the parameter RAM in low memory. It does not read
; the clock chip. A mask in D0 selects the bytes, and the routine packs them one after the other in
; the buffer.
;
; In:    A0.L  the buffer, with space for one byte for each 1 bit in the mask
;        D0.L  the mask: bit n selects byte n of SysParam, for n from 0 to 19
; Out:   D0.L  0, always
; Uses:  D0, D2, A0, A1
; Apple: OS/SysUtil.a:233-236
;---------------------------------------------------------------------------------------------------
ReadParam:
        LEA       SysParam,A1                   ; the 20 bytes in low memory
        BSR.S     XferPRam
        MOVEQ     #0,D0                         ; there is no possible error
        RTS

;---------------------------------------------------------------------------------------------------
; XferPRam                                                                                  $009BE4
;
; Copies the selected bytes of a block of 20 bytes. ReadParam is its only caller.
;
; In:    A0.L  the buffer
;        A1.L  the block of 20 bytes
;        D0.L  the mask: bit n selects byte n
; Out:   A0.L  the address after the last byte in the buffer
; Uses:  D0, D2, A0, A1
; Apple: OS/SysUtil.a:238-245
;---------------------------------------------------------------------------------------------------
XferPRam:
        MOVEQ     #20-1,D2
XferPRam.next:
        LSR.L     #1,D0                         ; the next bit of the mask goes to the carry
        BCC.S     XferPRam.skip                 ; 0: do not copy this byte
        MOVE.B    (A1),(A0)+
XferPRam.skip:
        ADDQ.L    #1,A1                         ; the source moves on for each bit
        DBF       D2,XferPRam.next
        RTS

;---------------------------------------------------------------------------------------------------
; WriteParam                                                                                $009BF4
;
; Writes SysParam, the copy of the parameter RAM in low memory, to the clock chip. Then it reads the
; chip again and compares the bytes. The routine does not use its input registers: the source is
; always SysParam.
;
; In:    SysParam  the 20 bytes to write
; Out:   D0.L  0, or prWrErr if the chip does not have the same bytes after the write
;        GetParam  the 20 bytes that the routine read from the chip
; Uses:  D0, D2, A0, A1
; Apple: OS/SysUtil.a:256-272. That version also keeps A0 and A1
;---------------------------------------------------------------------------------------------------
WriteParam:
        BSR.W     WriteSysParam
        LEA       GetParam,A1                   ; a work area of 20 bytes
        BSR.W     ReadPRAM                      ; read the chip again
        LEA       SysParam,A0
        MOVEQ     #prWrErr,D0                   ; the result if a longword is different
        MOVEQ     #20/4-1,D2
WriteParam.compare:
        CMPM.L    (A0)+,(A1)+
        BNE.S     WriteParam.done               ; different: prWrErr
        DBF       D2,WriteParam.compare
        MOVEQ     #0,D0
WriteParam.done:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadDateTime                                                                              $009C14
;
; Reads the time from the clock chip into the variable Time, and gives it to the caller.
;
; In:    A0.L  a longword for the time
; Out:   D0.L  0, or clkRdErr if the chip does not give a stable time
;        (A0).L  the time, in seconds since 1904-01-01T00:00:00
;        Time  the same value
; Uses:  D0
; Apple: OS/SysUtil.a:284-287
; Doc:   Inside Macintosh II, page 378
;---------------------------------------------------------------------------------------------------
ReadDateTime:
        BSR.W     ReadTime
        MOVE.L    Time,(A0)                     ; also after an error
        RTS

;---------------------------------------------------------------------------------------------------
; SetDateTime                                                                               $009C1E
;
; Sets the variable Time and the clock chip.
;
; In:    D0.L  the time, in seconds since 1904-01-01T00:00:00
; Out:   D0.L  0, clkRdErr, or clkWrErr if the chip does not have the new time after 2 tries
; Uses:  D0
; Apple: OS/SysUtil.a:299-301
;---------------------------------------------------------------------------------------------------
SetDateTime:
        MOVE.L    D0,Time
        BRA.W     WriteTime                     ; and return from there with its result

;---------------------------------------------------------------------------------------------------
; Delay                                                                                     $009C26
;
; Waits for a number of ticks. 60 ticks are 1 second.
;
; Ticks increases only if interrupts are on. Thus the routine sets the interrupt mask to 0, and it
; does not put the initial mask back. The trap dispatcher also does not put it back: after the trap,
; interrupts are on.
;
; In:    A0.L  the number of ticks
; Out:   D0.L  the value of Ticks that ends the wait. Ticks can be larger at the return.
;        SR    supervisor mode, interrupt mask 0
; Uses:  D0
; Apple: OS/SysUtil.a:314-320
;---------------------------------------------------------------------------------------------------
Delay:
        MOVE.W    #$2000,SR                     ; interrupts on, or Ticks does not change
        MOVE.L    Ticks,D0
        ADD.L     A0,D0                         ; D0 = the value of Ticks at the end
Delay.wait:
        CMP.L     Ticks,D0
        ; The branch is for signed numbers. If the end time goes above $7FFFFFFF, it is negative,
        ; and the wait ends at the first compare.
        ; In Apple's source of 1994, it is BHI.
        BGT.S     Delay.wait
        RTS

;---------------------------------------------------------------------------------------------------
; CmpString                                                                                 $009C38
;
; Tells if 2 strings are equal. Strings with different lengths are not equal, thus the routine
; compares the lengths first.
;
; In:    A0.L  the text of string 1
;        A1.L  the text of string 2
;        D0.L  the length of string 1 in the high word, of string 2 in the low word
;        D1.W  the trap word. Bit 9 = 1: ignore the marks on letters. Bit 10 = 1: small letters and
;        capital letters are different.
; Out:   D0.L  0 = equal, 1 = not equal
; Uses:  D0-D2, A0, A1
; Apple: OS/SysUtil.a:402-415
;---------------------------------------------------------------------------------------------------
CmpString:
        MOVE.W    D0,D2
        SWAP      D0
        CMP.W     D0,D2
        BNE.S     CmpString.different           ; different lengths: not equal
        SWAP      D0                            ; put the lengths back in order
        BSR.S     RelString
        BPL.S     CmpString.done                ; 0 or 1 is the result: the flags show it
        NEG.L     D0                            ; -1 becomes 1
CmpString.done:
        RTS
CmpString.different:
        MOVEQ     #1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; RelString                                                                                 $009C4E
;
; Compares 2 strings and tells which one comes first. The order is that of the table CmpTab, which
; puts each letter with a mark (for example, $8E) next to its base letter. If one string is the
; start of the other, the shorter string comes first.
;
; In:    A0.L  the text of string 1
;        A1.L  the text of string 2
;        D0.L  the length of string 1 in the high word, of string 2 in the low word
;        D1.W  the trap word. Bit 9 = 1: ignore the marks on letters. Bit 10 = 1: small letters and
;        capital letters are different.
; Out:   D0.L  -1 = string 1 comes first, 0 = equal, 1 = string 2 comes first
;        CCR   agrees with D0
; Uses:  D0-D2, A0, A1
; Apple: OS/SysUtil.a:434-487
;---------------------------------------------------------------------------------------------------
RelString:
        BSR.S     EntString
        ; D4 = the result if all bytes of the shorter string are equal. D0 = the shorter length.
        MOVEQ     #0,D4                         ; same length: equal
        MOVE.W    D0,D2
        SWAP      D0
        CMP.W     D0,D2                         ; length 2 - length 1
        BEQ.S     RelString.test
        BHI.S     RelString.secondLonger
        MOVEQ     #1,D4                         ; string 1 is longer
        MOVE.W    D2,D0
        CMP.W     D4,D4                         ; only to set Z: the loop starts with its test
        BRA.S     RelString.test
RelString.secondLonger:
        MOVEQ     #-1,D4
        CMP.W     D4,D4                         ; only to set Z
        BRA.S     RelString.test
        ; Compare the weights of the next byte of each string. A weight is a word: the base letter
        ; is in the high byte.
RelString.next:
        MOVEQ     #0,D2                         ; D2 must be a full index
        MOVE.B    (A0)+,D2
        BSR.S     Canonizer
        ADD.W     D2,D2                         ; a table of words
        MOVE.W    0(A3,D2.W),D3                 ; D3 = the weight from string 1
        MOVEQ     #0,D2
        MOVE.B    (A1)+,D2
        BSR.S     Canonizer
        ADD.W     D2,D2
        CMP.W     0(A3,D2.W),D3
RelString.test:
        DBNE      D0,RelString.next             ; stop at a difference or at the end
        ; DBNE does not change the flags, thus they show the last compare.
        BEQ.S     RelString.lengths             ; no difference: the lengths give the result
        BHI.S     RelString.firstLarger         ; string 1 has the larger weight
        MOVEQ     #-1,D0
        BRA.S     RelString.exit
RelString.firstLarger:
        MOVEQ     #1,D4
RelString.lengths:
        MOVE.L    D4,D0                         ; sets N and Z for the caller
RelString.exit:
        BRA.S     ExtString

;---------------------------------------------------------------------------------------------------
; Canonizer                                                                                 $009C94
;
; Changes one character before the compare: first it removes the mark, and then it makes a capital
; letter. The 2 bits that select this are in sign bits of D1, thus one TST examines each.
;
; In:    D2.W  the character, with the high byte 0
;        D1.W  the trap word, with the bits in their new positions. Bit 15 = 1: remove the mark. Bit
;        7 = 1: keep small letters.
;        A2.L  UpperTab
; Out:   D2.W  the new character
; Uses:  D2
; Apple: OS/SysUtil.a:497-508
;---------------------------------------------------------------------------------------------------
Canonizer:
        TST.W     D1
        BPL.S     Canonizer.case                ; keep the mark
        MOVE.B    StripTab(PC,D2.W),D2
Canonizer.case:
        TST.B     D1
        BMI.S     Canonizer.done                ; do not change small letters
        MOVE.B    0(A2,D2.W),D2
Canonizer.done:
        RTS

;---------------------------------------------------------------------------------------------------
; EntString                                                                                 $009CA6
;
; The start of the string routines. It saves registers for its caller, gets the addresses of the
; tables, and moves 2 bits of the trap word. The code at $009CBC is the end for these routines.
;
; In:    D1.W  the trap word
; Out:   D1.W  the same bits in other positions: bit 9 goes to bit 15, and bit 10 goes to bit 7
;        D2.L  0
;        A2.L  UpperTab
;        A3.L  CmpTab
;        (SP)  D3, D4, A2 and A3 of the caller
; Uses:  D1, D2, A2, A3
; Apple: OS/SysUtil.a:519-531
;---------------------------------------------------------------------------------------------------
EntString:
        ; The registers must be on the stack after the return, but the return address is at the top.
        ; The routine pops it into D2 and pushes it again as the first register of the MOVEM. RTS
        ; then uses it, and the 4 registers stay on the stack.
        MOVE.L    (SP)+,D2
        MOVEM.L   D2-D4/A2-A3,-(SP)
        LEA       UpperTab(PC),A2
        LEA       CmpTab(PC),A3
        ROL.W     #6,D1                         ; bit 9 to bit 15, bit 10 to bit 0
        ROR.B     #1,D1                         ; bit 0 to bit 7
        MOVEQ     #0,D2                         ; the high byte of the index is 0
        RTS

;---------------------------------------------------------------------------------------------------
; ExtString                                                                                 $009CBC
;
; The string routines branch here at their end. The code puts back the registers that they saved on
; the stack, and returns to the caller of the trap routine. The condition codes do not change.
;
; Name:  Apple, SysUtil.a:533
; In:    (SP)  D3, D4, A2 and A3, then the return address
; Out:   none
; Uses:  D3, D4, A2, A3. They get the values of the caller again
; Apple: OS/SysUtil.a:533-535
;---------------------------------------------------------------------------------------------------
ExtString:
        MOVEM.L   (SP)+,D3-D4/A2-A3
        RTS

;---------------------------------------------------------------------------------------------------
; UprString                                                                                 $009CC2
;
; Changes the small letters of a string to capital letters, in the same memory. It can also remove
; the marks on letters.
;
; In:    A0.L  the text
;        D0.W  the length
;        D1.W  the trap word. Bit 9 = 1: remove the marks on letters. Bit 10 = 1: keep small
;        letters.
; Out:   D0.L  0, always
; Uses:  D0-D2, A0
; Apple: OS/SysUtil.a:339-361
;---------------------------------------------------------------------------------------------------
UprString:
        BSR.S     EntString
        BRA.S     UprString.test                ; a length of 0 is possible
UprString.next:
        MOVE.B    (A0),D2                       ; the high byte of D2 stays 0
        BSR.S     Canonizer
        MOVE.B    D2,(A0)+
UprString.test:
        DBF       D0,UprString.next
        MOVEQ     #0,D0                         ; not an error code
        BRA.S     ExtString
StripTab:
        ; Each character without its mark. Only the codes from $80 change, and a small letter stays
        ; small.
        DC.B      $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F
        DC.B      $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F
        DC.B      $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F ; space to /
        DC.B      $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$3A,$3B,$3C,$3D,$3E,$3F ; 0 to ?
        DC.B      $40,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; @ to O
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; P to _
        DC.B      $60,$61,$62,$63,$64,$65,$66,$67,$68,$69,$6A,$6B,$6C,$6D,$6E,$6F ; ` to o
        DC.B      $70,$71,$72,$73,$74,$75,$76,$77,$78,$79,$7A,$7B,$7C,$7D,$7E,$7F ; p to DEL
        DC.B      $41,$41,$43,$45,$4E,$4F,$55,$61,$61,$61,$61,$61,$61,$63,$65,$65 ; A, C, E, N, O, U, then a, c and e, all with marks
        DC.B      $65,$65,$69,$69,$69,$69,$6E,$6F,$6F,$6F,$6F,$6F,$75,$75,$75,$75 ; e, i, n, o and u with marks
        DC.B      $A0,$A1,$A2,$A3,$A4,$A5,$A6,$A7,$A8,$A9,$AA,$AB,$AC,$AD,$AE,$4F ; only $AF changes: O slash to O
        DC.B      $B0,$B1,$B2,$B3,$B4,$B5,$B6,$B7,$B8,$B9,$BA,$61,$6F,$BD,$BE,$6F ; $BB to a, $BC and $BF to o
        DC.B      $C0,$C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$41,$41,$4F,$CE,$CF ; $CB and $CC to A, $CD to O
        DC.B      $D0,$D1,$D2,$D3,$D4,$D5,$D6,$D7,$79,$D9,$DA,$DB,$DC,$DD,$DE,$DF ; $D8 to y
        DC.B      $E0,$E1,$E2,$E3,$E4,$E5,$E6,$E7,$E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF
        DC.B      $F0,$F1,$F2,$F3,$F4,$F5,$F6,$F7,$F8,$F9,$FA,$FB,$FC,$FD,$FE,$FF
UpperTab:
        ; The capital letter for each small letter. A letter with a mark changes only if the
        ; character set has its capital letter. If not, the small letter stays.
        DC.B      $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F
        DC.B      $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F
        DC.B      $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F ; space to /
        DC.B      $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$3A,$3B,$3C,$3D,$3E,$3F ; 0 to ?
        DC.B      $40,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; @ to O
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; P to _
        ; An error in the ROM: the first byte of this row is $61, thus the code $60 (`) becomes a
        ; small a. If small and capital letters are equal in a compare, ` comes between A and B, and
        ; not after Z. The catalog of an HFS disk has this order. Thus Apple's source of 1994 keeps the
        ; error (SysUtil.a:612-613). A patch for the SE corrected it, but Apple removed that patch
        ; again (PatchSEROM.a:242-252).
        DC.B      $61,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; ` is incorrect, then a to o
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$7B,$7C,$7D,$7E,$7F ; p to z change, the others do not
        DC.B      $80,$81,$82,$83,$84,$85,$86,$87,$CB,$89,$80,$CC,$81,$82,$83,$8F ; $88, $8A, $8B, $8C, $8D and $8E change
        DC.B      $90,$91,$92,$93,$94,$95,$84,$97,$98,$99,$85,$CD,$9C,$9D,$9E,$86 ; $96, $9A, $9B and $9F change
        DC.B      $A0,$A1,$A2,$A3,$A4,$A5,$A6,$A7,$A8,$A9,$AA,$AB,$AC,$AD,$AE,$AF
        DC.B      $B0,$B1,$B2,$B3,$B4,$B5,$B6,$B7,$B8,$B9,$BA,$BB,$BC,$BD,$AE,$AF ; $BE and $BF change to $AE and $AF
        DC.B      $C0,$C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$CB,$CC,$CD,$CE,$CE ; $CF changes to $CE
        DC.B      $D0,$D1,$D2,$D3,$D4,$D5,$D6,$D7,$D8,$D9,$DA,$DB,$DC,$DD,$DE,$DF
        DC.B      $E0,$E1,$E2,$E3,$E4,$E5,$E6,$E7,$E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF
        DC.B      $F0,$F1,$F2,$F3,$F4,$F5,$F6,$F7,$F8,$F9,$FA,$FB,$FC,$FD,$FE,$FF
CmpTab:
        ; The weight of each byte. The high byte is the base letter, thus a letter and its marks
        ; come before the next letter.
        ; The low byte puts these in order. It is 0 for the capital letter with no mark, and $80 for
        ; the small letter with no mark.
        DC.W      $0000,$0100,$0200,$0300,$0400,$0500,$0600,$0700
        DC.W      $0800,$0900,$0A00,$0B00,$0C00,$0D00,$0E00,$0F00
        DC.W      $1000,$1100,$1200,$1300,$1400,$1500,$1600,$1700
        DC.W      $1800,$1900,$1A00,$1B00,$1C00,$1D00,$1E00,$1F00
        DC.W      $2000,$2100,$2200,$2300,$2400,$2500,$2600,$2700 ; space to '
        DC.W      $2800,$2900,$2A00,$2B00,$2C00,$2D00,$2E00,$2F00
        DC.W      $3000,$3100,$3200,$3300,$3400,$3500,$3600,$3700 ; 0 to 7
        DC.W      $3800,$3900,$3A00,$3B00,$3C00,$3D00,$3E00,$3F00
        DC.W      $4000,$4100,$4200,$4300,$4400,$4500,$4600,$4700 ; @ to G
        DC.W      $4800,$4900,$4A00,$4B00,$4C00,$4D00,$4E00,$4F00
        DC.W      $5000,$5100,$5200,$5300,$5400,$5500,$5600,$5700
        DC.W      $5800,$5900,$5A00,$5B00,$5C00,$5D00,$5E00,$5F00 ; X to _
        ; The small letters: the weight of the capital letter + $80.
        DC.W      $6100,$4180,$4280,$4380,$4480,$4580,$4680,$4780 ; ` to g
        DC.W      $4880,$4980,$4A80,$4B80,$4C80,$4D80,$4E80,$4F80
        DC.W      $5080,$5180,$5280,$5380,$5480,$5580,$5680,$5780
        DC.W      $5880,$5980,$5A80,$7B00,$7C00,$7D00,$7E00,$7F00 ; x, y and z, then the low byte is 0 again
        DC.W      $4108,$410C,$4310,$4502,$4E0A,$4F08,$5508,$4182 ; $80 to $87: A, C, E, N, O, U and a with marks
        DC.W      $4184,$4186,$4188,$418A,$418C,$4390,$4582,$4584
        DC.W      $4586,$4588,$4982,$4984,$4986,$4988,$4E8A,$4F82
        DC.W      $4F84,$4F86,$4F88,$4F8A,$5582,$5584,$5586,$5588
        DC.W      $A000,$A100,$A200,$A300,$A400,$A500,$A600,$5382 ; $A7 (ss in German) is near S
        DC.W      $A800,$A900,$AA00,$AB00,$AC00,$AD00,$4114,$4F0E ; $AE is near A, $AF is near O
        DC.W      $B000,$B100,$B200,$B300,$B400,$B500,$B600,$B700
        DC.W      $B800,$B900,$BA00,$4192,$4F92,$BD00,$4194,$4F8E ; $BB and $BE are near a, $BC and $BF near o
        DC.W      $C000,$C100,$C200,$C300,$C400,$C500,$C600,$2206 ; $C7: a quotation mark, near "
        DC.W      $2208,$C900,$2000,$4104,$410A,$4F0A,$4F14,$4F94 ; $C8 is also near ". $CA is equal to a space
        DC.W      $D000,$D100,$2202,$2204,$2702,$2704,$D600,$D700 ; $D2 to $D5: quotation marks, near " and '
        DC.W      $5988,$D900,$DA00,$DB00,$DC00,$DD00,$DE00,$DF00 ; $D8 is near Y
        DC.W      $E000,$E100,$E200,$E300,$E400,$E500,$E600,$E700
        DC.W      $E800,$E900,$EA00,$EB00,$EC00,$ED00,$EE00,$EF00
        DC.W      $F000,$F100,$F200,$F300,$F400,$F500,$F600,$F700
        DC.W      $F800,$F900,$FA00,$FB00,$FC00,$FD00,$FE00,$FF00

;---------------------------------------------------------------------------------------------------
; ReadPRAM                                                                                  $00A0D4
;
; Reads the 20 bytes of the first parameter RAM from the clock chip. In a chip with 256 bytes these
; are the bytes $10-$1F and $08-$0B, as Apple's source of 1994 shows. The chip also obeys the
; one-byte commands of the first Macintosh for them.
;
; In:    A1.L  a buffer of 20 bytes
; Out:   (A1)  the 20 bytes, in the order of SysParam
; Uses:  none
; Apple: OS/SysUtil.a:965-980 has the same routine, but with ReadXPRAM
; Doc:   Inside Macintosh III, chapter 2
;---------------------------------------------------------------------------------------------------
ReadPRAM:
        MOVEM.L   D1-D2/D5/A1,-(SP)
        MOVEQ     #$FFFFFFC1,D1                 ; command: read byte 0
        MOVEQ     #16-1,D5
        BSR.S     ReadPRAMRun
        MOVEQ     #$FFFFFFA1,D1                 ; command: read byte 16
        MOVEQ     #4-1,D5
        BSR.S     ReadPRAMRun                   ; A1 moves on from the first call
        MOVEM.L   (SP)+,D1-D2/D5/A1
        RTS

;---------------------------------------------------------------------------------------------------
; ReadPRAMRun                                                                               $00A0EA
;
; Reads bytes from the clock chip at addresses that follow each other, and puts them in a buffer.
;
; Name:  ours
; In:    D1.B  the command to read the first byte
;        D5.W  the number of bytes - 1
;        A1.L  the buffer
; Out:   A1.L  the address after the last byte
; Uses:  D1, D2, D5, A1
;---------------------------------------------------------------------------------------------------
ReadPRAMRun:
        JSR       ClkRW(PC)
        MOVE.B    D2,(A1)+
        ADDQ.B    #4,D1                         ; bits 2-5 of the command are the address
        DBF       D5,ReadPRAMRun
        RTS
PRAMInit:
        ; The default contents of the first 20 bytes. The meaning of each byte is from Apple's
        ; source, OS/SysUtil.a:1073-1117.
        DC.B      $A8                           ; SPValid: the sign of good data
        DC.B      0,0                           ; the node numbers for AppleTalk
        DC.B      0                             ; the use of the serial ports: none
        DC.W      $CC0A,$CC0A                   ; port A, port B: 9600 baud, 8 bits, 2 stop bits, no parity
        DC.L      0                             ; the alarm time
        DC.W      2                             ; the number of the application font - 1 (Geneva)
        DC.B      $63                           ; keys: 24 ticks to the first repeat, then 6 ticks
        DC.B      0                             ; the printer is at the printer port
        DC.B      3                             ; the sound volume
        DC.B      $88                           ; double click and caret: 32 ticks each
        DC.B      0                             ; the cache size
        DC.B      $4C                           ; mouse speed change on, 3 flashes of a menu item, no disk cache

;---------------------------------------------------------------------------------------------------
; InitUtil                                                                                  $00A10C
;
; Reads the parameter RAM and the time from the clock chip into low memory at startup. If the chip
; has no good data, it writes the default values to memory and to the chip.
;
; The first 20 bytes have the sign of good data $A8. A chip with 256 bytes also has the longword
; 'Bugs' at $0C.
;
; In:    HWCfgFlags  bit 6 of the first byte = 1: the clock chip has 256 bytes of parameter RAM
; Out:   D0.L  0, or prInitErr if the routine had to write default values
;        SysParam  the 20 bytes of the first parameter RAM
;        Time  the time from the chip
;        HWCfgFlags  bit 5 of the first byte = 1: the parameter RAM was good
; Uses:  D0-D2, A0, A1
; Apple: OS/SysUtil.a:996-1068, a later form: 'NuMc' in place of 'Bugs', and more default values
;---------------------------------------------------------------------------------------------------
InitUtil:
        CLR.W     -(SP)                         ; the result: no error
        ; Set the test register of the chip to 0, its usual value.
        BSR.W     WPOFF
        MOVEQ     #clkTestReg,D1
        CLR.B     D2
        JSR       ClkRW(PC)
        BSR.W     WPON
        LEA       SysParam,A1
        BSR.S     ReadPRAM
        BSR.S     ReadTime                      ; the routine ignores an error here
        MOVEQ     #0,D0
        ; Examine the first 20 bytes.
        CMPI.B    #$A8,(A1)                     ; the sign of good data
        BEQ.S     InitUtil.extended             ; good
        MOVE.W    #prInitErr,(SP)
        MOVEQ     #20/4-1,D1
        LEA       PRAMInit(PC),A0
InitUtil.copyDefaults:
        MOVE.L    (A0)+,(A1)+
        DBF       D1,InitUtil.copyDefaults
        BSR.W     WriteSysParam                 ; and to the chip
        ; Examine the other bytes, if the chip has them.
InitUtil.extended:
        BTST      #6,HWCfgFlags                 ; hwCbClock: does the chip have 256 bytes?
        BEQ.S     InitUtil.done                 ; a chip with 20 bytes
        LEA       GetParam,A0                   ; a work area
        MOVE.L    #$4000C,D0                    ; 4 bytes from address $0C
        _ReadXPRam
        MOVE.L    #'Bugs',D1                    ; in newer ROMs it is 'NuMc'
        CMP.L     (A0),D1
        BEQ.S     InitUtil.done                 ; good
        MOVE.W    #prInitErr,(SP)
        MOVE.L    D1,(A0)
        MOVE.L    #$4000C,D0                    ; write the sign
        _WriteXPRam
        ; Clear the bytes from $20 to $FF, and then from $00 to $07. The byte addition in D1 makes
        ; the address go from $FC to $00.
        ; The bytes from $08 to $1F stay: they are the sign and the first 20 bytes.
        MOVEQ     #$20,D1
InitUtil.clear:
        MOVEQ     #4,D0                         ; 4 bytes
        SWAP      D0
        MOVE.W    D1,D0                         ; at the address in D1
        CLR.L     (A0)                          ; D0 and the buffer are new for each write
        _WriteXPRam
        ADDQ.B    #4,D1
        CMPI.B    #8,D1
        BNE.S     InitUtil.clear
InitUtil.done:
        MOVE.W    (SP)+,D0
        BNE.S     InitUtil.exit                 ; there were default values: the bit stays 0
        BSET      #5,HWCfgFlags                 ; the parameter RAM was good
InitUtil.exit:
        EXT.L     D0                            ; error codes are longwords
        RTS

;---------------------------------------------------------------------------------------------------
; ReadTime                                                                                  $00A190
;
; Reads the time from the clock chip into Time. The time has 4 bytes, and it can change between 2
; reads. Thus the routine reads the time 2 times and accepts it only if the values are equal. It
; tries this 2 times.
;
; Name:  Apple, SysUtil.a:1152
; In:    none
; Out:   D0.L  0, or clkRdErr if the values were different in the 2 tries
;        CCR   agrees with D0
;        Time  the first of the 2 values of the last try, also after an error
;        GetParam  8 bytes: the 2 values
; Uses:  D0
; Doc:   Inside Macintosh III, chapter 2: read the time until you get the same value twice
;---------------------------------------------------------------------------------------------------
ReadTime:
        MOVEM.L   D1-D2/D4-D5/A2-A3,-(SP)
        MOVEQ     #2-1,D4                       ; 2 tries
        MOVEQ     #0,D0
        ; One loop of 8 bytes reads the 2 values, from the high byte to the low byte. The commands
        ; go from $9D down to $81.
        ; The chapter gives only $8D-$81 for the time. From $9D to $91, bit 4 is also 1, and this
        ; code uses the result as the same 4 bytes.
ReadTime.try:
        MOVEQ     #$FFFFFF9D,D1
        MOVEQ     #8-1,D5
        LEA       GetParam,A2
        MOVEA.L   A2,A3
ReadTime.nextByte:
        JSR       ClkRW(PC)
        MOVE.B    D2,(A2)+
        SUBQ.B    #4,D1                         ; the next lower byte of the time
        DBF       D5,ReadTime.nextByte
        CMPM.L    (A3)+,(A3)+                   ; compare the 2 values
        BEQ.S     ReadTime.done                 ; equal: good
        DBF       D4,ReadTime.try
        MOVEQ     #clkRdErr,D0
ReadTime.done:
        MOVE.L    GetParam,Time                 ; good or bad
        MOVEM.L   (SP)+,D1-D2/D4-D5/A2-A3
        TST.L     D0
        RTS

;---------------------------------------------------------------------------------------------------
; WriteTime                                                                                 $00A1C6
;
; Writes Time to the clock chip and reads it again to make sure. It tries 2 times.
;
; Name:  Apple, SysUtil.a:1183
; In:    Time  the new time
; Out:   D0.L  0, clkRdErr, or clkWrErr if the chip does not have the new time after 2 tries
;        Time  the time that the routine read from the chip
; Uses:  D0
; Doc:   Inside Macintosh III, chapter 2
;---------------------------------------------------------------------------------------------------
WriteTime:
        MOVEM.L   D1-D5,-(SP)
        BSR.S     WPOFF
        MOVE.L    Time,D3                       ; ReadTime changes Time, thus keep the value
        MOVEQ     #2-1,D5                       ; 2 tries
        ; The low byte goes first. If the clock counts between 2 writes, the carry goes to a byte
        ; that the routine writes next.
WriteTime.try:
        MOVE.L    D3,D2
        MOVEQ     #clkTimeLow,D1
        MOVEQ     #4-1,D4
WriteTime.nextByte:
        JSR       ClkRW(PC)                     ; D2.B = the byte to write
        ADDQ.B    #4,D1
        LSR.L     #8,D2
        DBF       D4,WriteTime.nextByte
        BSR.S     ReadTime
        BNE.S     WriteTime.done                ; the chip does not give a stable time
        CMP.L     Time,D3
        BEQ.S     WriteTime.done                ; correct
        DBF       D5,WriteTime.try
        MOVEQ     #clkWrErr,D0
WriteTime.done:
        BSR.S     WPON
        MOVEM.L   (SP)+,D1-D5
        RTS

;---------------------------------------------------------------------------------------------------
; WPON                                                                                      $00A1FC
;
; Sets the write protection of the clock chip. After this, the chip ignores all other writes, until
; WPOFF.
;
; In:    none
; Out:   none
; Uses:  D1, D2
; Doc:   Inside Macintosh III, chapter 2
;---------------------------------------------------------------------------------------------------
WPON:
        MOVEQ     #clkWProtReg,D1
        MOVEQ     #$FFFFFFD5,D2                 ; bit 7 = 1: no writes
        JMP       ClkRW(PC)

;---------------------------------------------------------------------------------------------------
; WPOFF                                                                                     $00A204
;
; Removes the write protection of the clock chip. Each write to the chip must start with this and
; end with WPON.
;
; In:    none
; Out:   none
; Uses:  D1, D2
; Doc:   Inside Macintosh III, chapter 2
;---------------------------------------------------------------------------------------------------
WPOFF:
        MOVEQ     #clkWProtReg,D1
        MOVEQ     #$55,D2                       ; bit 7 = 0: writes are possible
        JMP       ClkRW(PC)

;---------------------------------------------------------------------------------------------------
; WriteSysParam                                                                             $00A20C
;
; Writes the 20 bytes of SysParam to the clock chip. It does not read them again: WriteParam does
; that.
;
; Name:  ours. This is WritePram in Apple's source of 1994, which uses WriteXPRAM.
; In:    SysParam  the 20 bytes
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
WriteSysParam:
        MOVEM.L   D1-D3/A2,-(SP)
        BSR.S     WPOFF
        LEA       SysParam,A2
        MOVE.B    #$41,D1                       ; command: write byte 0
        MOVEQ     #16-1,D3
        BSR.S     WritePRAMRun
        MOVE.B    #$21,D1                       ; command: write byte 16
        MOVEQ     #4-1,D3
        BSR.S     WritePRAMRun
        BSR.S     WPON
        MOVEM.L   (SP)+,D1-D3/A2
        RTS

;---------------------------------------------------------------------------------------------------
; WritePRAMRun                                                                              $00A22E
;
; Writes bytes to the clock chip at addresses that follow each other. The caller removes the write
; protection.
;
; Name:  ours
; In:    A2.L  the bytes
;        D1.B  the command to write the first byte
;        D3.W  the number of bytes - 1
; Out:   A2.L  the address after the last byte
; Uses:  D1-D3, A2
;---------------------------------------------------------------------------------------------------
WritePRAMRun:
        MOVE.B    (A2)+,D2
        JSR       ClkRW(PC)
        ADDQ.B    #4,D1                         ; bits 2-5 of the command are the address
        DBF       D3,WritePRAMRun
        RTS

;---------------------------------------------------------------------------------------------------
; ClkRW                                                                                     $00A23C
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
; XPRAMSetUp                                                                                $00A254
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
; ReadXPRAM                                                                                 $00A262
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
; WriteXPRAM                                                                                $00A26C
;
; Writes bytes to the extended parameter RAM. From $00A278 on, ReadXPRAM uses the same code.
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
        BEQ.S     WriteXPRAM.oldChip            ; an old chip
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
        ; protection and this path does not set it again. The SE does not come here, because its
        ; start code sets the flag of the new chip.
WriteXPRAM.oldChip:
        MOVEQ     #prWrErr,D0                   ; the same code for a read
        BRA.S     WriteXPRAM.exit

;---------------------------------------------------------------------------------------------------
; ClkNoMem                                                                                  $00A2C0
;
; Sends a command to the clock chip, and then sends or receives one byte. It uses no stack and no
; variables, thus code that runs before the RAM is good can use it. The return addresses are in A5
; and A6.
;
; The chip has three lines at port B of the VIA: data (bit 0), clock (bit 1) and enable (bit 2, 0 =
; on). The routine makes the signals with software.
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
        ORI.W     #$300,SR                      ; no interrupt in the middle of a command
        MOVEA.L   #AVBufB,A1
        MOVE.B    (A1),D3
        MOVEQ     #vRTCClk,D4                   ; for the BSET in SendToClk
        ; D3 = the contents of port B with clock and enable 0. The routine writes this copy again
        ; and again. Thus no other code is permitted to change port B before the end.
        ANDI.B    #$F9,D3
        MOVE.W    D1,D6
        ANDI.W    #$78,D6
        CMPI.W    #$38,D6                       ; does the command have two bytes?
        BNE.S     ClkNoMem.oneByte              ; no
        MOVE.W    D1,D6                         ; SendToClk changes D1
        LEA       ClkNoMem.secondByte(PC),A6    ; the return address, because there is no stack
        JMP       SendToClk(PC)
ClkNoMem.secondByte:
        LSR.W     #8,D1
        TST.B     D6                            ; the first byte has the read bit
        BRA.S     ClkNoMem.lastByte
ClkNoMem.oneByte:
        TST.B     D1
ClkNoMem.lastByte:
        BMI.S     ClkNoMem.read                 ; read command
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
ClkNoMem.read:
        LEA       ClkNoMem.receive(PC),A6
        JMP       SendToClk(PC)
ClkNoMem.receive:
        LEA       ClkNoMem.done(PC),A6
        JMP       ReadFrClk(PC)
ClkNoMem.done:
        BSET      #vRTCEnb,(A1)                 ; end of the command
        JMP       (A5)                          ; return

;---------------------------------------------------------------------------------------------------
; SendToClk                                                                                 $00A31C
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
SendToClk.nextBit:
        ROR.B     #1,D3                         ; remove the old data bit
        ROXL.B    #1,D1                         ; X = the high bit of D1
        ROXL.B    #1,D3                         ; X goes into bit 0 of D3
        MOVE.B    D3,(A1)                       ; the data bit, and the clock at 0
        BSET      D4,(A1)                       ; clock to 1: the chip takes the bit
        DBF       D5,SendToClk.nextBit
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ReadFrClk                                                                                 $00A32E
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
ReadFrClk.nextBit:
        MOVE.B    D3,(A1)                       ; clock to 0
        MOVE.B    D4,(A1)                       ; clock to 1
        MOVE.B    (A1),D1
        LSR.B     #1,D1                         ; X = the data bit
        ROXL.B    #1,D2
        DBF       D5,ReadFrClk.nextBit
        BSET      #vRTCData,vDIRB(A1)           ; an output again
        JMP       (A6)
