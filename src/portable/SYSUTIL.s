; SYSUTIL.s
; Strings, parameter RAM, date and other utilities (OS/SysUtil.a)
; $007904-$007FC8
;
; This introduction is about the 2 files SYSUTIL.s and SYSENVIRONS.s.
;
; SYSUTIL.s has small traps for the parameter RAM, the time and _Delay. Then come the string
; routines with their tables, and the calls to the power chip. SYSENVIRONS.s has _SysEnvirons. The
; first routine of SYSUTIL.s is an empty hook for the serial driver.
;
; COPIES IN LOW MEMORY. The Portable has no clock chip. The power chip keeps the time and the
; parameter RAM, and _PMgrOp (POWERMNGR.s) gets them. The system uses copies. At the start, GetPRAM
; in GetPRAM.s calls InitUtil. It reads the time into Time, and 20 bytes of parameter RAM into
; SysParam. Then OneSecInt in CLOCK.s adds 1 to Time each second. After a sleep, WAKEUP reads the
; time from the power chip again. ReadParam copies only from SysParam. To change a value, a program
; writes it into SysParam and calls _WriteParam. This trap writes all 20 bytes to the power chip and
; reads them back.
;
; THE PARAMETER RAM. The power chip has 128 bytes. ReadPRAM and WritePRAM use the commands for the
; 20 bytes. The other bytes go through _ReadXPRam and _WriteXPRam in CLOCK.s. These use the
; addresses of a Macintosh with 256 bytes. The ROM uses these addresses:
;
;     $01             the wait for the internal hard disk (FindStartupDevice.s)
;     $02-$03         the SCSI IDs of the Macintosh and of the internal disk (SCSISTUFF.s)
;     $0C-$0F         'Bugs', the sign of good data
;     $70-$77         the Power Manager: times, battery, flags. $76 = the size of the RAM disk
;     $78-$7B         the default startup disk (FindStartupDevice.s)
;     $7C-$7D         the ID of the sound for _SysBeep (SystemBeep.s)
;     $7E-$7F         the 2 delays of submenus (MMGR.s)
;     $F0, $F8-$FF    a flag and results of the tests (STARTTEST.s)
;
; Byte 0 of SysParam is $A8, the sign for the 20 bytes. If it is not there, InitUtil writes the
; default values of the table PRAMInit. If 'Bugs' is not there, InitUtil writes it, and puts 0 in
; $00-$07 and $20-$FF. Then it also writes the 20 default values. The power chip does not have the
; addresses $20-$3F, $60-$6F and $90-$DF.
;
; STRINGS. The trap word selects how the 3 traps _UprString, _CmpString and _RelString use letters.
; The trap dispatcher puts it into D1. Canonizer uses these tables for each character:
;
;     bit 9 = 1     StripTab removes the mark of a letter
;     bit 10 = 0    UpperTab changes a small letter to a capital letter
;
; Then the compare uses the weights from CmpTab. They put a letter with a mark near its base letter.
; The 4 traps of LWRSTRING get different tables, from the resource 'itl2'.
;
; _SysEnvirons fills a record of 16 bytes. It tells the machine, the versions of the System and of
; AppleTalk, the processor and the keyboard. It also has flags for the FPU and for color. All these
; values come from _Gestalt. The last field is a working directory for the System folder.
;
; FAULTS. DELAY, LWRSTRING, Canonizer, ReadTime and WriteTime have faults.

;---------------------------------------------------------------------------------------------------
; AsyncPatch                                                                                $007904
;
; The trap $A0BE, which Apple calls _AsyncPatch. It is a hook for a patch of the serial driver. This
; routine is empty. The serial driver calls the hook at 6 places, through vAsyncPatch.
;
; In:    none
; Out:   none
; Uses:  none
; Apple: OS/SysUtil.a:217-218. The name of the trap: Internal/C/SerialHALEqu.h:289
; Map:   ASYNCPATCH, SYSUTIL, the name of the module, and SGLDREND, the end label of the module
;        before
;---------------------------------------------------------------------------------------------------
AsyncPatch:
SYSUTIL:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadParam                                                                                 $007906
;
; Copies selected bytes of SysParam, the copy of the parameter RAM in low memory. It does not read
; the power chip. A mask in D0 selects the bytes, and the routine packs them one after the other in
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
; XferPRam                                                                                  $007910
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
XferPRam.XPLoop:
        LSR.L     #1,D0                         ; the next bit of the mask goes to the carry
        BCC.S     XferPRam.skip                 ; 0: do not copy this byte
        MOVE.B    (A1),(A0)+
XferPRam.skip:
        ADDQ.L    #1,A1                         ; the source moves on for each bit
        DBF       D2,XferPRam.XPLoop
        RTS

;---------------------------------------------------------------------------------------------------
; WRITEPARAM                                                                                $007920
;
; The trap _WriteParam. It writes SysParam, the copy of the parameter RAM in low memory, to the
; power chip. Then it reads the bytes again and compares them. The routine does not use its input
; registers: the source is always SysParam.
;
; In:    SysParam  the 20 bytes to write
; Out:   D0.L  0, or prWrErr if the chip does not have the same bytes after the write
;        GetParam  the 20 bytes that the routine read from the chip
; Uses:  D0, D2, A0, A1
; Apple: OS/SysUtil.a:256-272. That version also keeps A0 and A1
;---------------------------------------------------------------------------------------------------
WRITEPARAM:
        LEA       SPValid,A0                    ; SPValid is the first byte of SysParam
WriteParam:
        BSR.W     WritePRAM
        LEA       GetParam,A1                   ; a work area of 20 bytes
        BSR.W     ReadPRAM                      ; read the chip again
        LEA       SysParam,A0
        MOVEQ     #prWrErr,D0                   ; the result if a longword is different
        MOVEQ     #20/4-1,D2
WRITEPARAM.compare:
        CMPM.L    (A0)+,(A1)+
        BNE.S     WRITEPARAM.done               ; different: prWrErr
        DBF       D2,WRITEPARAM.compare
        MOVEQ     #0,D0
WRITEPARAM.done:
        RTS

;---------------------------------------------------------------------------------------------------
; ReadDateTime                                                                              $007944
;
; Reads the time from the power chip into the variable Time, and gives it to the caller.
;
; In:    A0.L  a longword for the time
; Out:   D0.L  0, or clkRdErr if _PMgrOp gives an error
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
; SetDateTime                                                                               $00794E
;
; Sets the variable Time and the clock in the power chip.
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
; DELAY                                                                                     $007956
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
DELAY:
        MOVE.W    #$2000,SR                     ; interrupts on, or Ticks does not change
        MOVE.L    Ticks,D0
        ADD.L     A0,D0                         ; D0 = the value of Ticks at the end
DELAY.wait:
        CMP.L     Ticks,D0
        ; The branch is for signed numbers. If Ticks is below $80000000 and the end time is not, the
        ; end time is negative, and the wait ends at the first compare. In Apple's source of 1994,
        ; it is BHI.
        BGT.S     DELAY.wait
        RTS

;---------------------------------------------------------------------------------------------------
; LWRSTRING                                                                                 $007968
;
; The traps _LwrString, _StripText, _UpperText and _StripUpperText. Bits 9 and 10 of the trap word
; select one of the four. The routine changes the letters of a text in the same memory. It uses the
; tables of the resource 'itl2' of the script, thus the rules of the language apply.
;
; A table gives each character a class. For each class, a list has a number to add to the character.
; Characters that do not change have a class with the number 0.
;
; There are 2 errors. The routine does not know the characters of 2 bytes that some scripts have,
; and changes each byte alone. And it does not clear the flag IntlForce of the Script Manager before
; it asks for the resource. If the flag is on, it gets the tables of the system script. Patches of
; the System correct these 2 errors (PatchPortableROM.a:896-1027, 1821-1962).
;
; In:    A0.L  the text
;        D0.W  the number of characters
;        D1.W  the trap word. Bit 9: remove the marks on letters. Bit 10: change to capital letters.
;              The two bits at 0: change to small letters
; Out:   D0.L  0. If there is no 'itl2' with these tables, D0.W is resNotFound, and the text stays
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: Toolbox/ScriptMgr/ScriptMgrExtensions.a:1761-1824 (the end of NewLwrString, a later form)
; Doc:   Inside Macintosh, Volume VI, chapter 14, the 'itl2' resource
;---------------------------------------------------------------------------------------------------
LWRSTRING:
        MOVE.L    A2,-(SP)
        MOVEM.L   D0-D1/A0,-(SP)
        ; IUGetIntl(2): the handle of the resource 'itl2'.
        CLR.L     -(SP)                         ; space for the handle
        MOVE.W    #itl2Id,-(SP)
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
LWRSTRING.fromROMLwrString:
        MOVEA.L   (SP)+,A2
        MOVEM.L   (SP)+,D0-D1/A0
        MOVE.L    A2,D2
        BEQ.S     LWRSTRING.LwrError            ; no resource
        MOVEA.L   (A2),A2
        BTST      #0,itl2FlagsOffset+1(A2)      ; $FFFF here shows the form with the tables. An older one has code there
        BEQ.S     LWRSTRING.LwrError            ; the old form
        MOVEA.L   A2,A1
        MOVEQ     #0,D2
        MOVE.W    classArrayOffset(A2),D2
        ADDA.L    D2,A1                         ; A1 = the class of each character
        LSR.W     #8,D1                         ; bits 9 and 10 of the trap word become bits 1 and 2: the offset of a word in .LwrOffsetTable
        ANDI.W    #6,D1
        MOVE.W    LWRSTRING.LwrOffsetTable(PC,D1.W),D1 ; the field with the offset of the list
        MOVE.W    0(A2,D1.W),D2
        ADDA.L    D2,A2                         ; A2 = the list: one byte for each class
        MOVEQ     #0,D1
        BRA.S     LWRSTRING.LwrNext             ; for a length of 0
LWRSTRING.LwrLoop:
        MOVE.B    (A0),D1
        MOVE.B    0(A1,D1.W),D1                 ; its class
        MOVE.B    0(A2,D1.W),D1                 ; the number for this class
        ADD.B     D1,(A0)+                      ; add it. A carry has no effect
LWRSTRING.LwrNext:
        DBF       D0,LWRSTRING.LwrLoop
        MOVEQ     #0,D0
LWRSTRING.LwrExit2:
        MOVEA.L   (SP)+,A2
        RTS
LWRSTRING.LwrError:
        MOVE.W    #resNotFound,D0
        BRA.S     LWRSTRING.LwrExit2
LWRSTRING.LwrOffsetTable:
        DC.W      lowerListOffset               ; 0: small letters
        DC.W      noMarkListOffset              ; 2, bit 9: no marks
        DC.W      upperListOffset               ; 4, bit 10: capital letters
        DC.W      upperNoMarkListOffset         ; 6: capital letters without marks

;---------------------------------------------------------------------------------------------------
; UprString                                                                                 $0079D0
;
; Changes the small letters of a string to capital letters, in the same memory. It can also remove
; the marks on letters.
;
; In:    A0.L  the text
;        D0.W  the length
;        D1.W  the trap word. Bit 9 = 1: remove the marks on letters. Bit 10 = 1: keep small
;              letters.
; Out:   D0.L  0, always
; Uses:  D0-D2, A0
; Apple: OS/SysUtil.a:339-361
;---------------------------------------------------------------------------------------------------
UprString:
        BSR.W     EntString
        BRA.S     UprString.USLoopEntry         ; a length of 0 is possible
UprString.USLoopTop:
        MOVE.B    (A0),D2                       ; the high byte of D2 stays 0
        BSR.S     Canonizer
        MOVE.B    D2,(A0)+
UprString.USLoopEntry:
        DBF       D0,UprString.USLoopTop
        MOVEQ     #0,D0                         ; not an error code
        BRA.W     ExtString

;---------------------------------------------------------------------------------------------------
; CmpString                                                                                 $0079E6
;
; Tells if 2 strings are equal. Strings with different lengths are not equal, thus the routine
; compares the lengths first.
;
; In:    A0.L  the text of string 1
;        A1.L  the text of string 2
;        D0.L  the length of string 1 in the high word, of string 2 in the low word
;        D1.W  the trap word. Bit 9 = 1: ignore the marks on letters. Bit 10 = 1: small letters and
;              capital letters are different.
; Out:   D0.L  0 = equal, 1 = not equal
; Uses:  D0-D2, A0, A1
; Apple: OS/SysUtil.a:402-415
;---------------------------------------------------------------------------------------------------
CmpString:
        MOVE.W    D0,D2
        SWAP      D0
        CMP.W     D0,D2
        BNE.S     CmpString.CSQuickNE           ; different lengths: not equal
        SWAP      D0                            ; put the lengths back in order
        BSR.S     RelString
        BPL.S     CmpString.done                ; 0 or 1 is the result: the flags show it
        NEG.L     D0                            ; -1 becomes 1
CmpString.done:
        RTS
CmpString.CSQuickNE:
        MOVEQ     #1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; RelString                                                                                 $0079FC
;
; Compares 2 strings and tells which one comes first. The order is that of the table CmpTab, which
; puts each letter with a mark (for example, $8E) next to its base letter. If one string is the
; start of the other, the shorter string comes first.
;
; In:    A0.L  the text of string 1
;        A1.L  the text of string 2
;        D0.L  the length of string 1 in the high word, of string 2 in the low word
;        D1.W  the trap word. Bit 9 = 1: ignore the marks on letters. Bit 10 = 1: small letters and
;              capital letters are different.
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
        BEQ.S     RelString.ICLoopEntry
        BHI.S     RelString.ICStr1Long
        MOVEQ     #1,D4                         ; string 1 is longer
        MOVE.W    D2,D0
        CMP.W     D4,D4                         ; only to set Z: the loop starts with its test
        BRA.S     RelString.ICLoopEntry
RelString.ICStr1Long:
        MOVEQ     #-1,D4
        CMP.W     D4,D4                         ; only to set Z
        BRA.S     RelString.ICLoopEntry
        ; Compare the weights of the next byte of each string. A weight is a word: the base letter
        ; is in the high byte.
RelString.ICLoopTop:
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
RelString.ICLoopEntry:
        DBNE      D0,RelString.ICLoopTop        ; stop at a difference or at the end
        ; DBNE does not change the flags, thus they show the last compare.
        BEQ.S     RelString.ICEqual             ; no difference: the lengths give the result
        BHI.S     RelString.ICHigh              ; string 1 has the larger weight
        MOVEQ     #-1,D0
        BRA.S     RelString.ICExit
RelString.ICHigh:
        MOVEQ     #1,D4
RelString.ICEqual:
        MOVE.L    D4,D0                         ; sets N and Z for the caller
RelString.ICExit:
        BRA.S     ExtString

;---------------------------------------------------------------------------------------------------
; Canonizer                                                                                 $007A42
;
; Changes one character before the compare: first it removes the mark, and then it makes a capital
; letter. The 2 bits that select this are in sign bits of D1, thus one TST examines each.
;
; In:    D2.W  the character, with the high byte 0
;        D1.W  the trap word, with the bits in their new positions. Bit 15 = 1: remove the mark. Bit
;              7 = 1: keep small letters.
;        A2.L  UpperTab
; Out:   D2.W  the new character
; Uses:  D2
; Apple: OS/SysUtil.a:497-508
;---------------------------------------------------------------------------------------------------
Canonizer:
        TST.W     D1
        BPL.S     Canonizer.dontStrip           ; keep the mark
        MOVE.B    StripTab(PC,D2.W),D2
Canonizer.dontStrip:
        TST.B     D1                            ; change to a capital letter?
        BMI.S     Canonizer.dontUpper           ; do not change small letters
        MOVE.B    0(A2,D2.W),D2
Canonizer.dontUpper:
        RTS

;---------------------------------------------------------------------------------------------------
; EntString                                                                                 $007A54
;
; The start of the string routines. It saves registers for its caller, gets the addresses of the
; tables, and moves 2 bits of the trap word. The code at $007A6A is the end for these routines.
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
ExtString:
        MOVEM.L   (SP)+,D3-D4/A2-A3
        RTS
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
        DC.B      $E0,$E1,$E2,$E3,$E4,$E5,$E6,$E7,$E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF ; $E0 to $EF: no change
        DC.B      $F0,$F1,$F2,$F3,$F4,$F5,$F6,$F7,$F8,$F9,$FA,$FB,$FC,$FD,$FE,$FF ; $F0 to $FF: no change
UpperTab:
        ; The capital letter for each small letter. A letter with a mark changes only if the
        ; character set of 1985 has the two letters. If not, the small letter stays.
        ; The code $60 (`) also stays, and ` comes after Z in a compare. The ROMs of the Plus, SE,
        ; Mac II and Classic change it to $61, and ` then comes between A and B. The catalog of
        ; an HFS disk has that order. Thus a patch of Apple for this ROM uses a table with $61 again
        ; (PatchPortableROM.a:209-212, 1175-1197).
        DC.B      $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0C,$0D,$0E,$0F
        DC.B      $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F
        DC.B      $20,$21,$22,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2C,$2D,$2E,$2F ; space to /
        DC.B      $30,$31,$32,$33,$34,$35,$36,$37,$38,$39,$3A,$3B,$3C,$3D,$3E,$3F ; 0 to ?
        DC.B      $40,$41,$42,$43,$44,$45,$46,$47,$48,$49,$4A,$4B,$4C,$4D,$4E,$4F ; @ to O
        DC.B      $50,$51,$52,$53,$54,$55,$56,$57,$58,$59,$5A,$5B,$5C,$5D,$5E,$5F ; P to _
        DC.W      $6041,$4243,$4445,$4647,$4849,$4A4B,$4C4D,$4E4F ; `ABCDEFGHIJKLMNO
        DC.W      $5051,$5253,$5455,$5657,$5859,$5A7B,$7C7D,$7E7F ; PQRSTUVWXYZ{|}~.
        DC.W      $8081,$8283,$8485,$8687,$CB89,$80CC,$8182,$838F ; $88, $8A, $8B, $8C, $8D and $8E change
        DC.W      $9091,$9293,$9495,$8497,$9899,$85CD,$9C9D,$9E86 ; $96, $9A, $9B and $9F change
        DC.W      $A0A1,$A2A3,$A4A5,$A6A7,$A8A9,$AAAB,$ACAD,$AEAF ; $A0 to $AF: no change
        DC.W      $B0B1,$B2B3,$B4B5,$B6B7,$B8B9,$BABB,$BCBD,$AEAF ; $BE and $BF change to $AE and $AF
        DC.W      $C0C1,$C2C3,$C4C5,$C6C7,$C8C9,$CACB,$CCCD,$CECE ; $CF changes to $CE
        DC.W      $D0D1,$D2D3,$D4D5,$D6D7,$D8D9,$DADB,$DCDD,$DEDF ; $D0 to $DF: no change
        DC.W      $E0E1,$E2E3,$E4E5,$E6E7,$E8E9,$EAEB,$ECED,$EEEF ; $E0 to $EF: no change
        DC.W      $F0F1,$F2F3,$F4F5,$F6F7,$F8F9,$FAFB,$FCFD,$FEFF ; $F0 to $FF: no change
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
        DC.W      $2800,$2900,$2A00,$2B00,$2C00,$2D00,$2E00,$2F00 ; ( to /
        DC.W      $3000,$3100,$3200,$3300,$3400,$3500,$3600,$3700 ; 0 to 7
        DC.W      $3800,$3900,$3A00,$3B00,$3C00,$3D00,$3E00,$3F00 ; 8 to ?
        DC.W      $4000,$4100,$4200,$4300,$4400,$4500,$4600,$4700 ; @ to G
        DC.W      $4800,$4900,$4A00,$4B00,$4C00,$4D00,$4E00,$4F00 ; H to O
        DC.W      $5000,$5100,$5200,$5300,$5400,$5500,$5600,$5700 ; P to W
        DC.W      $5800,$5900,$5A00,$5B00,$5C00,$5D00,$5E00,$5F00 ; X to _
        ; The small letters: the weight of the capital letter + $80.
        DC.W      $6100,$4180,$4280,$4380,$4480,$4580,$4680,$4780 ; ` to g
        DC.W      $4880,$4980,$4A80,$4B80,$4C80,$4D80,$4E80,$4F80 ; h to o
        DC.W      $5080,$5180,$5280,$5380,$5480,$5580,$5680,$5780 ; p to w
        DC.W      $5880,$5980,$5A80,$7B00,$7C00,$7D00,$7E00,$7F00 ; x, y and z, then the low byte is 0 again
        DC.W      $4108,$410C,$4310,$4502,$4E0A,$4F08,$5508,$4182 ; $80 to $87: A, C, E, N, O, U and a with marks
        DC.W      $4184,$4186,$4188,$418A,$418C,$4390,$4582,$4584 ; $88 to $8F: a 5 times, c, and e 2 times, with marks
        DC.W      $4586,$4588,$4982,$4984,$4986,$4988,$4E8A,$4F82 ; $90 to $97: e 2 times, i 4 times, n and o, with marks
        DC.W      $4F84,$4F86,$4F88,$4F8A,$5582,$5584,$5586,$5588 ; $98 to $9F: o 4 times and u 4 times, with marks
        DC.W      $A000,$A100,$A200,$A300,$A400,$A500,$A600,$5382 ; $A7 (ss in German) is near S
        DC.W      $A800,$A900,$AA00,$AB00,$AC00,$AD00,$4114,$4F0E ; $AE is near A, $AF is near O
        DC.W      $B000,$B100,$B200,$B300,$B400,$B500,$B600,$B700 ; $B0 to $B7: the high byte is the code, the low byte is 0
        DC.W      $B800,$B900,$BA00,$4192,$4F92,$BD00,$4194,$4F8E ; $BB and $BE are near a, $BC and $BF near o
        DC.W      $C000,$C100,$C200,$C300,$C400,$C500,$C600,$2206 ; $C7: a quotation mark, near "
        DC.W      $2208,$C900,$2000,$4104,$410A,$4F0A,$4F14,$4F94 ; $C8 is also near ". $CA is equal to a space
        DC.W      $D000,$D100,$2202,$2204,$2702,$2704,$D600,$D700 ; $D2 to $D5: quotation marks, near " and '
        DC.W      $5988,$D900,$DA00,$DB00,$DC00,$DD00,$DE00,$DF00 ; $D8 is near Y
        DC.W      $E000,$E100,$E200,$E300,$E400,$E500,$E600,$E700 ; $E0 to $E7: the high byte is the code, the low byte is 0
        DC.W      $E800,$E900,$EA00,$EB00,$EC00,$ED00,$EE00,$EF00 ; $E8 to $EF: the high byte is the code, the low byte is 0
        DC.W      $F000,$F100,$F200,$F300,$F400,$F500,$F600,$F700 ; $F0 to $F7: the high byte is the code, the low byte is 0
        DC.W      $F800,$F900,$FA00,$FB00,$FC00,$FD00,$FE00,$FF00 ; $F8 to $FF: the high byte is the code, the low byte is 0

;---------------------------------------------------------------------------------------------------
; ReadPRAM                                                                                  $007E70
;
; Reads the first 20 bytes of the parameter RAM from the power chip, with one command.
;
; In:    A1.L  a buffer of 20 bytes
; Out:   (A1)  the 20 bytes, in the order of SysParam
;        D0.L  0, or an error of _PMgrOp. The callers do not look at it
; Uses:  D0
;---------------------------------------------------------------------------------------------------
ReadPRAM:
        MOVE.L    A0,-(SP)
        ; A block for _PMgrOp on the stack.
        LEA       -$10(SP),SP
        MOVE.L    A1,pmRBuffer(SP)
        MOVE.L    A1,pmSBuffer(SP)              ; no effect, because there are no bytes to send
        CLR.W     pmLength(SP)
        MOVE.W    #pramRead,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        LEA       $10(SP),SP
        MOVEA.L   (SP)+,A0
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
        DC.B      $13                           ; the sound volume 3, and the mouse speed 2
        DC.B      $88                           ; double click and caret: 32 ticks each
        DC.B      0                             ; the cache size
        DC.B      $4C                           ; mouse speed change on, 3 flashes of a menu item, no disk cache

;---------------------------------------------------------------------------------------------------
; InitUtil                                                                                  $007EA6
;
; Reads the parameter RAM and the time from the power chip into low memory at the start. If the chip
; has no good data, the routine writes default values to memory and to the chip.
;
; The first 20 bytes have the sign of good data $A8. The other bytes have the long 'Bugs' at address
; $0C. If the first 20 bytes are not good, only they get default values. If 'Bugs' is not there, the
; code also clears the other bytes, and writes the 20 default values, also over good ones.
;
; In:    HWCfgFlags  bit 6 of the first byte = 1: _ReadXPRam and _WriteXPRam operate
; Out:   D0.L  0, or prInitErr if the routine had to write default values
;        SysParam  the first 20 bytes
;        Time  the time from the chip
;        HWCfgFlags  bit 5 of the first byte = 1: the parameter RAM was good
; Uses:  D0, D1, A0, A1
; Apple: OS/SysUtil.a:996-1068, a later form: 'NuMc' in place of 'Bugs', and more default values
;---------------------------------------------------------------------------------------------------
InitUtil:
        CLR.W     -(SP)                         ; the result: no error
        LEA       SysParam,A1
        BSR.S     ReadPRAM
        BSR.W     ReadTime                      ; the routine ignores an error here
        MOVEQ     #0,D0
        ; Examine the first 20 bytes.
        CMPI.B    #$A8,(A1)                     ; the sign of good data
        BEQ.S     InitUtil.CkNewPram            ; good
        MOVE.W    #prInitErr,(SP)
        LEA       PRAMInit(PC),A0
        BSR.W     WritePRAM                     ; write them to the chip
        LEA       SysParam,A1
        BSR.S     ReadPRAM                      ; and read them into SysParam
        ; Examine the other bytes, if the chip has them.
InitUtil.CkNewPram:
        BTST      #6,HWCfgFlags                 ; hwCbClock: are there more than the first 20 bytes?
        BEQ.S     InitUtil.ClkXit               ; no
        LEA       GetParam,A0                   ; a work area
        MOVE.L    #$4000C,D0                    ; 4 bytes from address $0C
        _ReadXPRam
        MOVE.L    #'Bugs',D1                    ; in newer ROMs it is 'NuMc'
        CMP.L     (A0),D1
        BEQ.S     InitUtil.ClkXit               ; good
        MOVE.W    #prInitErr,(SP)
        MOVE.L    D1,(A0)
        MOVE.L    #$4000C,D0                    ; write the sign
        _WriteXPRam
        ; Clear the bytes from $20 to $FF, and then from $00 to $07. The byte addition in D1 makes
        ; the address go from $FC to $00. The bytes from $08 to $1F stay: they are the sign and the
        ; first 20 bytes. The chip has only 128 bytes. _WriteXPRam gives an error for the addresses
        ; $20 to $3F, $60 to $6F and $90 to $DF, and the code does not look at this error.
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
        LEA       PRAMInit(PC),A0
        BSR.W     WritePRAM
        LEA       SysParam,A1
        BSR.W     ReadPRAM                      ; they go into SysParam
InitUtil.ClkXit:
        MOVE.W    (SP)+,D0
        BNE.S     InitUtil.exit                 ; there were default values: the bit stays 0
        BSET      #5,HWCfgFlags                 ; the parameter RAM was good
InitUtil.exit:
        EXT.L     D0                            ; error codes are longwords
        RTS

;---------------------------------------------------------------------------------------------------
; ReadTime                                                                                  $007F2A
;
; Reads the time from the power chip into the variable Time.
;
; An error of the chip gives clkRdErr. But Time then gets the contents of Scratch20, which can be
; old.
;
; In:    none
; Out:   D0.L  0, or clkRdErr. Z flag agrees
;        Time  the time, in seconds since 1904-01-01T00:00:00
; Uses:  D0
; Name:  Apple, SysUtil.a:1152. That version gets the routine for the machine from a table
;---------------------------------------------------------------------------------------------------
ReadTime:
        MOVEM.L   D1-D2/D4-D5/A0/A2-A3,-(SP)
        ; A block for _PMgrOp on the stack.
        LEA       -$10(SP),SP
        LEA       Scratch20,A2                  ; the reply goes here first
        MOVE.L    A2,pmRBuffer(SP)
        MOVE.L    A2,pmSBuffer(SP)
        CLR.W     pmLength(SP)                  ; nothing to send
        MOVE.W    #timeRead,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        LEA       $10(SP),SP
        TST.L     D0
        BEQ.S     ReadTime.setTime
        MOVEQ     #clkRdErr,D0
ReadTime.setTime:
        MOVE.L    Scratch20,Time
        MOVEM.L   (SP)+,D1-D2/D4-D5/A0/A2-A3
        TST.L     D0
        RTS
WriteTime:
        ; Write the variable Time to the power chip. SetDateTime comes here. It reads the time again
        ; and compares it. If it is different, it tries one more time.
        ; This has an error. ReadTime changes Time, and try 2 sends the changed value. The clock can
        ; go to the next second between the write and the read. Then try 2 writes the later time,
        ; and the compare with D3 is false again. The result is clkWrErr, although the clock is
        ; correct.
        ; In the SE, each try writes the value of D3.
        MOVEM.L   D2-D3/A0,-(SP)
        MOVEQ     #1,D2                         ; 2 tries
        MOVE.L    Time,D3                       ; the time that the caller wants
ReadTime.try:
        LEA       -$10(SP),SP
        LEA       Time,A0
        MOVE.L    A0,pmRBuffer(SP)
        MOVE.L    A0,pmSBuffer(SP)
        MOVE.W    #4,pmLength(SP)               ; 4 bytes
        MOVE.W    #timeWrite,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        LEA       $10(SP),SP
        BSR.S     ReadTime                      ; it also changes Time
        BNE.S     ReadTime.done                 ; error clkRdErr
        CMP.L     Time,D3
        BEQ.S     ReadTime.done                 ; correct
        DBF       D2,ReadTime.try
        MOVEQ     #clkWrErr,D0
ReadTime.done:
        MOVEM.L   (SP)+,D2-D3/A0
        RTS

;---------------------------------------------------------------------------------------------------
; WritePRAM                                                                                 $007FA4
;
; Writes the first 20 bytes of the parameter RAM to the power chip, with one command.
;
; In:    A0.L  the 20 bytes, in the order of SysParam
; Out:   D0.L  0, or an error of _PMgrOp. The callers do not look at it
; Uses:  D0, A1
; Name:  Apple, SysUtil.a:1234. That version uses _WriteXPRam
;---------------------------------------------------------------------------------------------------
WritePRAM:
        MOVEA.L   A0,A1
        ; A block for _PMgrOp on the stack.
        LEA       -$10(SP),SP
        MOVE.L    A1,pmRBuffer(SP)
        MOVE.L    A1,pmSBuffer(SP)
        MOVE.W    #20,pmLength(SP)
        MOVE.W    #pramWrite,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        LEA       $10(SP),SP
        MOVEA.L   A1,A0
        RTS
