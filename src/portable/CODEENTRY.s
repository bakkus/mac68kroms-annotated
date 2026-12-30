; CODEENTRY.s
; Script Manager: the dispatcher and the routines of the Roman script
; $0173F4-$01790E
;
; This introduction is about the 2 files CODEENTRY.s and XVISIBLELENGTH.s.
;
; The Script Manager lets programs use text of different writing systems, the scripts. Each script
; has a number from 0 to 64, and has fonts, a key table and routines. The ROM has only the script
; Roman, number 0. The software of the other scripts must add their records.
;
; These 2 files have the dispatcher, the routines of Roman, and the change of the keyboard script.
; The files from VALIDDATE.s on have the dates, those from STYLEDLINEBREAK.s on lines and tokens,
; and those from CHARCOMP.s on number formats. SMGRINITIALIZE.s makes the records.
;
; RECORDS. IntlSpec has the address of the SMgrRecord, which has $220 bytes. Important fields are:
;
;     $04  smgrEnabled     the number of scripts that are on
;     $06  smgrFontForce   not 0: the system script replaces Roman
;     $07  smgrIntlForce   $FF: _IntlScript always looks at the system script
;     $26  smgrSysScript   the system script
;     $28  smgrLastScript  the previous keyboard script
;     $2A  smgrKeyScript   the keyboard script
;     $52  smgrDispTable   the table of the routines. Its limits are at $56 and $58
;     $72  smgrEntry       the addresses of the 65 script records, 0 = no such script
;
; The fields from $1C0 to $1FC are the addresses of internal routines, for example sVectSwapKybd.
;
; A script record has the state of one script:
;
;     $04  scriptEnabled    not 0: the script is on
;     $08  scriptSysFond    its system font. Its application font is at $0A
;     $0C  scriptBundle     a copy of its 'itlb' resource
;     $24  scriptTrap       its dispatcher
;     $40  scriptDispTable  the table of its routines. Its limits are at $44 and $46
;
; The 2 tables of routines are in RAM, thus the System can replace a routine.
;
; CALLS. The trap _ScriptUtil (XSCRIPTUTIL) gets a selector on the stack. The selector has the
; number of the routine, and the sizes of the arguments and of the result:
;
;     below -$1C    BITBUCKET, which removes the arguments and gives the result 0
;     -$1C to $0E   a routine of the Script Manager, from smgrDispTable
;     above $0E     the dispatcher of the script of the current font, for Roman ROMANSCRIPT
;
; SCRIPT OF A FONT. The font numbers from $4000 to $BFFF are for the scripts 1 to 64, with 512
; numbers for each. All others are for Roman. CommonMapping also uses the 2 force flags. If the
; script that it finds is not on, the result is Roman.
;
; ROMAN. A character has 1 byte, and text goes from left to right. The resource 'itl2' has the
; classes of the characters, the tables that change the case, and the limits of words. If a line is
; justified, FIXSPEXTRA gives each space a part of the added pixels.
;
; SCRIPTS ON AND OFF. XFIXSMGRWORLD sets a script to on if it has a script record and an 'itlb'
; resource. The resource 'itlc' gives the system script. If that script is not on, Roman is the
; system script. The routine then makes sure that the system font and the application font are of
; that script, and changes the keyboard to it.
;
; KEYBOARD. KeyScript changes the keyboard script. XSWAPKYBD copies its 'KCHR' resource, and
; ResetKCHR gives the copy to each keyboard. XSWAPICON shows the icon of the script in the menu bar.
; It does this only if more than 1 script is on, or if smfShowIcon is 1. If more than 1 script is
; on, a click on the icon or a key of the resource 'KSWP' also changes the keyboard script.
; SMGRPOSTMUNGING finds these events in the results of _GetOSEvent.
;
; FAULTS. CHARTYPE, TRANSLIT, FINDWORD, PARSETABLE and PortionText have faults.

VERSIONADDRESS:
CODEENTRY:
        DC.W      $0215                         ; the version of the Script Manager, for smgrVersion: 2.21
PATCHSTART:
ROMANPRINT:
        ; This word is an RTS. It is the printer action routine of the Roman script (RomanPrint of
        ; Apple), and it does nothing. SMGRTABLE and ROMANTABLE have their offsets from here.
        DC.W      $4E75                         ; RTS
ROMANNAME:
        DC.B      5,'Roman'                     ; the name of the Roman script, for its script record

;---------------------------------------------------------------------------------------------------
; ROMANSCRIPT                                                                               $0173FE
;
; The dispatcher of the Roman script. If the font is of the Roman script, _ScriptUtil comes here for
; the selectors above $0E. The table of routines is in RAM. Its address and its limits are in the
; Roman script record, thus a program can replace a routine.
;
; A selector above the last one goes to BITBUCKET, which gives a result of 0.
;
; In:    4(SP).L  the selector, and above it the arguments of the call
; Out:   none: the routine of the selector returns to the caller of _ScriptUtil
; Uses:  D0, D1, A0, A1, and what the routine of the selector changes
; Apple: Toolbox/ScriptMgr/RomanUtil.a:268-283. There a zero in the table is permitted, and the
;        routine gets the script record in place of the selector
;---------------------------------------------------------------------------------------------------
ROMANSCRIPT:
        MOVE.L    4(SP),D0                      ; the low word is the number of the routine
        MOVEA.L   IntlSpec,A0
        MOVEA.L   smgrEntry(A0),A0              ; the first entry: the Roman script record
        CMP.W     scriptDispHigh(A0),D0
        BHI.W     BITBUCKET                     ; above the last routine: result 0
        SUB.W     scriptDispLow(A0),D0
        ADD.W     D0,D0                         ; the selectors are even: 2 * selector is the offset of a long
        MOVEA.L   scriptDispTable(A0),A0
        MOVEA.L   0(A0,D0.W),A0
        JMP       (A0)
ROMANDISPTABLE:
        ; The routines of the Roman script, from the selector $0C to $28. SMGRINITIALIZE makes the
        ; table in RAM from it.
        DC.W      SETSCRIPT-ROMANDISPTABLE      ; $0C smGetScript. _ScriptUtil does this call itself
        DC.W      SETSCRIPT-ROMANDISPTABLE      ; $0E smSetScript. _ScriptUtil does this call itself
        DC.W      CHARBYTE-ROMANDISPTABLE       ; $10 smCharByte
        DC.W      CHARTYPE-ROMANDISPTABLE       ; $12 smCharType
        DC.W      PIXEL2CHAR-ROMANDISPTABLE     ; $14 smPixel2Char
        DC.W      CHAR2PIXEL-ROMANDISPTABLE     ; $16 smChar2Pixel
        DC.W      TRANSLIT-ROMANDISPTABLE       ; $18 smTranslit
        DC.W      FINDWORD-ROMANDISPTABLE       ; $1A smFindWord
        DC.W      HILITETEXT-ROMANDISPTABLE     ; $1C smHiliteText
        DC.W      DRAWJUST-ROMANDISPTABLE       ; $1E smDrawJust
        DC.W      MEASUREJUST-ROMANDISPTABLE    ; $20 smMeasureJust
        DC.W      PARSETABLE-ROMANDISPTABLE     ; $22 smParseTable
        DC.W      PortionText-ROMANDISPTABLE    ; $24 PortionText
        DC.W      FindScriptRun-ROMANDISPTABLE  ; $26 FindScriptRun
        DC.W      XVISIBLELENGTH-ROMANDISPTABLE ; $28 VisibleLength

;---------------------------------------------------------------------------------------------------
; SETSCRIPT                                                                                 $017440
;
; The entry of GetScript and SetScript in the table of the Roman script. The two calls do nothing
; here and give a result of 0. The routines that do the work are in the Script Manager.
;
; Map:   SETSCRIPT and GETSCRIPT
; In:    4(SP).L  the selector, and above it the arguments
; Out:   the result is 0
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/RomanUtil.a:297-300 (rGetScript, rSetScript)
;---------------------------------------------------------------------------------------------------
SETSCRIPT:
GETSCRIPT:
        BRA.W     BITBUCKET

;---------------------------------------------------------------------------------------------------
; CHARBYTE                                                                                  $017444
;
; Tells which byte of a character is at an offset in the text (_CharByte). All Roman characters have
; one byte, thus the result is always 0.
;
; In:    4(SP).L    the selector
;        8(SP).W    the offset
;        $A(SP).L   address of the text
; Out:   $E(SP).W   0 = smSingleByte
; Uses:  D0, A0
; Apple: Toolbox/ScriptMgr/RomanUtil.a:328-333
; Doc:   Script Manager, CharByte (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
CHARBYTE:
        CLR.W     $E(SP)                        ; result
        MOVE.W    #$A,D0                        ; the selector and the arguments are 10 bytes
        BRA.W     STDEXIT

;---------------------------------------------------------------------------------------------------
; CHARTYPE                                                                                  $017450
;
; Gives the type of the character at an offset in the text (_CharType): the type, the class and the
; case. The data is in the resource 'itl2', which _IUGetIntl gives. A table there gives a class for
; each of the 256 characters. A second table gives a type byte for each class.
;
; The result is 0 if there is no 'itl2', or if it has a previous format without these tables.
;
; There are 2 faults. (1) The code does not clear the high byte of the offset in D1 before the
; shift. Thus, for an offset of 256 or more, bits 8 to 11 of the offset go into bits 12 to 15 of the
; result. (2) If smgrIntlForce is not 0, _IUGetIntl gives the 'itl2' of the system script. The
; system script can be a different one.
;
; In:    4(SP).L   the selector
;        8(SP).W   the offset
;        $A(SP).L  address of the text
; Out:   $E(SP).W  bits 0 to 3 = the type (smCharAscii), 8 to 10 = the class (smPunctNumber), 14 = 1
;                  for a capital letter
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrExtensions.a:2048-2111. It has the corrections of the 2 faults
; Doc:   Script Manager, CharType (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
CHARTYPE:
        ; _IUGetIntl(2): the handle of the 'itl2'.
        CLR.L     -(SP)
        MOVE.W    #2,-(SP)
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
CHARTYPE.fromROMCharType:
        MOVE.L    (SP)+,D0
        ; Take the arguments from the stack. Only the place for the result stays there.
        MOVEA.L   (SP)+,A0                      ; A0 = the return address
        TST.L     (SP)+                         ; the selector
        MOVE.W    (SP)+,D1                      ; D1 = the offset
        MOVEA.L   (SP)+,A1                      ; A1 = the text
        MOVEM.L   A2-A3,-(SP)
        TST.L     D0
        BEQ.S     CHARTYPE.CharTypeExit         ; no 'itl2': result 0
        MOVEA.L   D0,A2
        MOVEQ     #0,D0                         ; the result 0, for a previous format
        MOVEA.L   (A2),A2
        BTST      #0,itl2FlagsOffset+1(A2)      ; bit 0: the 'itl2' has the tables
        BEQ.S     CHARTYPE.CharTypeExit         ; no: result 0
        MOVEA.L   A2,A3
        MOVE.W    classArrayOffset(A2),D0
        ADDA.L    D0,A2                         ; A2 = the class of each character
        MOVE.W    typeListOffset(A3),D0
        ADDA.L    D0,A3                         ; A3 = the type of each class
        MOVEQ     #0,D0
        MOVE.B    0(A1,D1.W),D0                 ; the character
        MOVE.B    0(A2,D0.W),D0                 ; its class
        MOVE.B    0(A3,D0.W),D0                 ; its type byte: 0 to 3 the type, 4 to 6 the class of the result, 7 capital letter
        MOVE.B    D0,D1                         ; D1 keeps the high byte of the offset: a fault
        BPL.S     CHARTYPE.lower
        BSET      #14,D0                        ; smCharUpper
CHARTYPE.lower:
        ANDI.B    #smcTypeMask,D0
        ANDI.B    #$70,D1
        LSL.W     #4,D1                         ; bits 4 to 6 go to 8 to 10
        OR.W      D1,D0
CHARTYPE.CharTypeExit:
        MOVEM.L   (SP)+,A2-A3
        MOVE.W    D0,(SP)                       ; result
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PIXEL2CHAR                                                                                $0174B4
;
; Finds the character nearest to a pixel position in a line of text (_Pixel2Char), for a click with
; the mouse. The routine gives the offset of the character edge that is nearest, and leftSide. If
; the line is justified, slop is the number of additional pixels, and the spaces get them.
;
; If the position is on the left half of a character, the result is the offset of this character and
; leftSide is TRUE. If it is on the right half, the result is the offset after the character and
; leftSide is FALSE. A position in the exact center is on the left half. A position of 0 or less
; gives 0 and FALSE. A position after the end gives the length and TRUE.
;
; There are 2 methods. The fast one makes a table of all widths on the stack with _MeasureText. The
; slow one measures 1 character, then 2 characters, and so on. The code uses it if the stack does
; not have 1,024 bytes more than the table.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the Boolean leftSide
;        $10(A6).W  the position in pixels
;        $12(A6).W  the additional pixels (slop)
;        $14(A6).W  length of the text
;        $16(A6).L  address of the text
; Out:   $1A(A6).W  the offset
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ScriptMgr/RomanNewJust.a:1714 has the later form, which also scales the text
; Doc:   Script Manager, Pixel2Char (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
PIXEL2CHAR:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   p2cLead(A6),A2
        MOVEA.L   p2cText(A6),A3
        ; Put the additional pixels into the spaces. The previous spExtra stays on the stack up to
        ; the _SpaceExtra at the end.
        SUBQ.L    #4,SP
        MOVE.L    A3,-(SP)
        MOVE.W    p2cLen(A6),-(SP)
        MOVE.W    p2cSlop(A6),-(SP)
        BSR.W     FIXSPEXTRA
        CLR.B     (A2)                          ; leftSide = FALSE
        MOVEQ     #0,D4                         ; result 0
        MOVE.W    p2cPixel(A6),D3
        BLE.S     PIXEL2CHAR.done               ; before the text: 0, FALSE
        ADDQ.B    #1,(A2)                       ; leftSide = TRUE
        MOVE.W    p2cLen(A6),D4
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        MOVE.W    D4,-(SP)
        _TextWidth
        CMP.W     (SP)+,D3                      ; D3 = the position
        BHI.S     PIXEL2CHAR.done               ; after the end: the length, TRUE
        ; Is there space on the stack for the table of widths? It has 1 word for each character and
        ; 1 more.
        MOVE.L    D4,D7                         ; D4 is a long: the MOVEQ cleared its high word
        ADD.L     D7,D7
        ADDQ.L    #2,D7
        MOVE.L    SP,D0
        SUB.L     ApplLimit,D0                  ; D0 = the free stack
        SUB.L     D7,D0
        CMPI.L    #1024,D0                      ; keep 1,024 bytes
        BLT.S     PIXEL2CHAR.slow               ; too small: the slow method
        SUBA.L    D7,SP
        MOVEA.L   SP,A4                         ; A4 = the table
        MOVE.W    D4,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        _MeasureText                            ; entry n = the width of the first n characters
        ; The fast method: find the first entry that is not less than the position.
        MOVE.W    D4,D0
PIXEL2CHAR.1:
        CMP.W     (A4)+,D3
        DBLS      D0,PIXEL2CHAR.1               ; unsigned
        SUB.W     D0,D4                         ; D4 = the number of the entry. It is at least 1, because entry 0 is 0
        MOVE.W    -2(A4),D5                     ; its width: the right edge of the character
        MOVE.W    -4(A4),D6                     ; the width before it: the left edge
        ADDA.L    D7,SP                         ; remove the table
        BRA.S     PIXEL2CHAR.found
        ; The slow method: measure one more character each time.
PIXEL2CHAR.slow:
        MOVEQ     #0,D4
        MOVE.L    D4,D5
PIXEL2CHAR.longer:
        CLR.W     -(SP)
        MOVE.L    A3,-(SP)
        CLR.W     -(SP)
        ADDQ.W    #1,D4
        MOVE.W    D4,-(SP)
        _TextWidth
        MOVE.W    D5,D6                         ; D6 = the width before
        MOVE.W    (SP)+,D5
        CMP.W     D5,D3
        BHI.S     PIXEL2CHAR.longer             ; not at the position yet
        ; The position is in the character D4-1, between the widths D6 and D5. Compare it with the
        ; center.
PIXEL2CHAR.found:
        CLR.B     (A2)                          ; leftSide = FALSE, for the right half
        ADD.W     D3,D3                         ; 2 * position against left edge + right edge
        ADD.W     D5,D6
        CMP.W     D6,D3
        BHI.S     PIXEL2CHAR.done               ; right half: the offset after the character
        MOVE.B    #1,(A2)                       ; left half: leftSide = TRUE
        SUBQ.W    #1,D4                         ; and the offset of the character itself
PIXEL2CHAR.done:
        _SpaceExtra                             ; the previous spExtra is on the stack
        MOVE.W    D4,p2cResult(A6)
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVE.W    #$12,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; CHAR2PIXEL                                                                                $017564
;
; Gives the pixel position of an offset in a line of text (_Char2Pixel), for the caret and the
; selection. It is the width of the text before the offset. If the line is justified, slop is the
; number of additional pixels, and the spaces of the full text get them. The routine does not use
; the direction, because Roman text goes only from left to right.
;
; In:    8(A6).L    the selector
;        $C(A6).W   the direction: no effect
;        $E(A6).W   the offset. Less than 0 is 0, and more than the length is the length
;        $10(A6).W  the additional pixels (slop)
;        $12(A6).W  length of the text
;        $14(A6).L  address of the text
; Out:   $18(A6).W  the position in pixels
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ScriptMgr/RomanNewJust.a:1472 has the later form, which also scales the text
; Doc:   Script Manager, Char2Pixel (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
CHAR2PIXEL:
        LINK.W    A6,#0
        SUBQ.L    #4,SP                         ; for the previous spExtra, which stays on the stack up to _SpaceExtra
        MOVE.L    c2pText(A6),-(SP)
        MOVE.W    c2pLen(A6),-(SP)
        MOVE.W    c2pSlop(A6),-(SP)
        BSR.W     FIXSPEXTRA
        MOVE.W    c2pOffset(A6),D0
        BPL.S     CHAR2PIXEL.notNeg
        CLR.W     D0                            ; before the text
CHAR2PIXEL.notNeg:
        CMP.W     c2pLen(A6),D0
        BLE.S     CHAR2PIXEL.inText
        MOVE.W    c2pLen(A6),D0                 ; after the end
CHAR2PIXEL.inText:
        SUBQ.L    #2,SP
        MOVE.L    c2pText(A6),-(SP)
        CLR.W     -(SP)
        MOVE.W    D0,-(SP)
        _TextWidth
        MOVE.W    (SP)+,c2pResult(A6)
        _SpaceExtra                             ; the previous value again
        MOVE.W    #$10,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; TRANSLIT                                                                                  $0175A6
;
; Copies a text into a second handle and can change its case (_Transliterate). For the Roman script,
; a change to capital letters or to small letters is the only work. The routine gives the second
; handle the size of the first one. The tables for the case are in the resource 'itl2': one gives a
; class for each character, and the other one gives for each class the number to add to the
; character.
;
; Without a case in the target, the routine copies the text. It needs the 'itl2' also for this copy.
;
; There are 3 faults. (1) The routine gets the addresses of the 2 texts before it calls _IUGetIntl,
; but it does not lock the blocks. If _IUGetIntl moves them, the routine reads and writes at the
; previous addresses. (2) If smgrIntlForce is not 0, _IUGetIntl gives the 'itl2' of the system
; script. The system script can be a different one. (3) The counter of the loop is a word. For a
; text of 65,536 bytes or more, only the first (length modulo 65,536) bytes change, and there is no
; error.
;
; In:    8(A6).L    the selector
;        $C(A6).L   the kinds of characters to change. Bit 0 or 1 must be set
;        $10(A6).W  the target. Its low byte is -2 to 1. Its high bits are smTransLower or
;                   smTransUpper, but not both
;        $12(A6).L  the handle for the result
;        $16(A6).L  the handle of the text
; Out:   $1A(A6).W  0, an error of the Memory Manager, or -1 = not possible
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/RomanUtil.a:374-500. There the first 2 faults are corrected
; Doc:   Script Manager, Transliterate (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
TRANSLIT:
        LINK.W    A6,#0
        MOVEM.L   D3/A2-A4,-(SP)
        ; Test the arguments. The error is -1.
        MOVEQ     #-1,D0
        MOVE.L    tlMask(A6),D1
        ANDI.W    #smMaskAscii+smMaskNative,D1
        BEQ.W     TRANSLIT.transDone            ; it wants neither of the 2 kinds: error
        MOVE.W    tlTarget(A6),D1
        MOVE.W    D1,D2
        SUBQ.B    #1,D1
        BGT.W     TRANSLIT.transDone            ; more than smTransNative: error
        SUBI.B    #$FD,D1                       ; less than -2: error
        BLT.W     TRANSLIT.transDone
        MOVE.W    #smTransLower+smTransUpper,D3 ; smTransLower and smTransUpper
        AND.W     D3,D2                         ; D2 = the case only
        CMP.W     D3,D2
        BEQ.W     TRANSLIT.transDone            ; both: error
        ; Give the second handle the size of the first one.
        MOVEA.L   tlSource(A6),A1
        MOVEA.L   tlDest(A6),A2
        MOVEA.L   A1,A0
        _GetHandleSize
        TST.L     D0
        BLT.S     TRANSLIT.transDone            ; error
        MOVE.L    D0,D1                         ; D1 = the length
        MOVEA.L   A2,A0
        _SetHandleSize
        TST.W     D0
        BLT.S     TRANSLIT.transDone            ; error, for example memFullErr
        ; A1 and A2 are addresses in blocks that are not locked, and the next call can move memory:
        ; a fault.
        MOVEA.L   (A1),A1
        MOVEA.L   (A2),A2
        MOVEM.L   D1-D2/A1,-(SP)
        CLR.L     -(SP)
        MOVE.W    #2,-(SP)
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
TRANSLIT.fromROMTranslit:
        MOVEA.L   (SP)+,A4                      ; A4 = the 'itl2'
        MOVEM.L   (SP)+,D1-D2/A1
TRANSLIT.toROMTranslit:
        MOVEQ     #-1,D0                        ; the error, if there is no table
        MOVE.L    A4,D3
        BEQ.W     TRANSLIT.transDone
        MOVEA.L   (A4),A4
        BTST      #0,itl2FlagsOffset+1(A4)      ; bit 0: the 'itl2' has the tables
        BEQ.S     TRANSLIT.transDone            ; a previous format: error
        ; A0 = the class of each character, A3 = the number to add for each class.
        MOVEQ     #0,D3
        MOVEA.L   A4,A0
        MOVEQ     #0,D0
        MOVE.W    classArrayOffset(A4),D0
        ADDA.L    D0,A0
        MOVEA.L   A4,A3
        MOVE.W    upperListOffset(A4),D0
        ADDA.L    D0,A3
        MOVEQ     #0,D0
        CMPI.W    #smTransUpper,D2              ; smTransUpper
        BEQ.S     TRANSLIT.TransNext            ; to capital letters
        MOVEA.L   A4,A3
        MOVE.W    lowerListOffset(A4),D0
        ADDA.L    D0,A3
        MOVEQ     #0,D0
        CMPI.W    #smTransLower,D2
        BEQ.S     TRANSLIT.TransNext            ; to small letters
        MOVEA.L   A1,A0                         ; no case: only a copy
        MOVEA.L   A2,A1
        MOVE.L    D1,D0
        _BlockMove
        BRA.S     TRANSLIT.transNoErr
TRANSLIT.TransLoop:
        MOVE.B    (A1)+,D0
        MOVE.B    0(A0,D0.W),D3                 ; its class
        ADD.B     0(A3,D3.W),D0                 ; add the number of the class
        MOVE.B    D0,(A2)+
TRANSLIT.TransNext:
        DBF       D1,TRANSLIT.TransLoop         ; a word: a fault for a text of 64 KB or more
TRANSLIT.transNoErr:
        MOVEQ     #0,D0
TRANSLIT.transDone:
        MOVE.W    D0,tlResult(A6)
        MOVEM.L   (SP)+,D3/A2-A4
        MOVE.W    #$12,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; FINDWORD                                                                                  $01767A
;
; Finds the word that contains a character of the text (_FindWord), for a double click and for the
; end of a line. The routine gives the offsets of the start and the end of the word. The offset and
; leftSide are the results of _Pixel2Char: if leftSide is FALSE, the character is the one before the
; offset.
;
; A break table has a class from 0 to 31 for each of the 256 characters, and a list of patterns. A
; pattern is a word with the classes of 3 characters in sequence: left, center and right, 5 bits
; each. If the list has the pattern of 3 characters, the center character has no word limit there.
; Class 0 is a position that is not in the text. In a pattern of the list, it can also be a sign for
; all classes at that side. Class 1 is a character without a break.
;
; The routine starts with the character, goes to the right as long as the patterns are in the list,
; and then to the left. If the pattern of the first character is not in the list, the word is only
; this character. An offset before the text gives 0 and 0. An offset after the end gives the length
; 2 times.
;
; There are 2 faults. (1) If there is no 'itl2' with tables, the routine gives the length 2 times,
; although the caller gives an address of a table. (2) If smgrIntlForce is not 0, _IUGetIntl gives
; the 'itl2' of the system script. The system script can be a different one.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the table for 3 pairs of offsets
;        $10(A6).L  the break table: 0 = for the selection of words, -1 = for the ends of lines, or
;                   an address
;        $14(A6).B  leftSide
;        $16(A6).W  the offset
;        $18(A6).W  length of the text
;        $1A(A6).L  address of the text
; Out:   the first pair is the start and the end of the word. The other 2 pairs are 0
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/RomanUtil.a:559-676. There the 2 faults are corrected
; Doc:   Script Manager, FindWord (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
FINDWORD:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   fwOffsets(A6),A2
        MOVEA.L   fwText(A6),A3
        MOVE.W    fwOffset(A6),D4
        MOVE.W    fwLen(A6),D7
        TST.B     fwLeft(A6)
        BNE.S     FINDWORD.center
        SUBQ.W    #1,D4                         ; the character before the offset
FINDWORD.center:
        MOVEQ     #0,D3                         ; D4 = the center character
        MOVE.L    D3,D5
        TST.W     D4
        BLT.S     FINDWORD.StoreOffsets         ; before the text: 0, 0
        MOVE.L    D7,D3
        MOVE.L    D7,D5
        CMP.W     D7,D4
        BGE.S     FINDWORD.StoreOffsets         ; after the end: the length 2 times
        ; Get the break table.
        CLR.L     -(SP)
        MOVE.W    #2,-(SP)
        MOVE.W    #iuGetIntl,-(SP)
        _Pack6
FINDWORD.fromROMFindWord:
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0
        BEQ.S     FINDWORD.StoreOffsets         ; no 'itl2': the length 2 times
        MOVEA.L   (A0),A0
        BTST      #0,itl2FlagsOffset+1(A0)      ; bit 0: the 'itl2' has the tables
        BEQ.S     FINDWORD.StoreOffsets         ; a previous format: the length 2 times
        MOVEA.L   A0,A1
        MOVEQ     #0,D0
        MOVE.W    wordTableOffset(A0),D0
        ADDA.L    D0,A1
        MOVE.L    fwBreaks(A6),D0
        BEQ.S     FINDWORD.LoadOffsets          ; 0: the table for the selection of words
        MOVEA.L   A0,A1
        MOVEQ     #0,D0
        MOVE.W    wrapTableOffset(A0),D0
        ADDA.L    D0,A1
        MOVE.L    fwBreaks(A6),D0
        CMP.L     MinusOne,D0
        BEQ.S     FINDWORD.LoadOffsets          ; -1: the table for the ends of lines
        MOVEA.L   D0,A1                         ; the table of the caller
        ; A1 = the class of each character, A4 = the list of patterns: a count - 1, then the words.
FINDWORD.LoadOffsets:
        LEA       $100(A1),A4
        MOVE.W    D4,D3
        MOVE.W    D4,D5
        SUBQ.W    #2,D5                         ; the first FindRight takes the character D4 - 1
        ; The pattern of the character before the center, the center and the one after it.
        MOVEQ     #0,D6
        BSR.S     FindRight
        BSR.S     FindRight
        BSR.S     FindRight
        BSR.S     TupleCenter                   ; is it in the list?
        BNE.S     FINDWORD.StoreOffsets         ; no: the word is only this character
        MOVE.W    D6,-(SP)                      ; keep the pattern for the way to the left
FINDWORD.right:
        BSR.S     FindRight
        BSR.S     TupleRight
        BEQ.S     FINDWORD.right
        MOVE.W    (SP)+,D6                      ; the pattern of the center again
        SUBQ.W    #1,D3                         ; D3 = the character to the left of the center
FINDWORD.left:
        BSR.S     FindLeft
        BSR.S     TupleLeft
        BEQ.S     FINDWORD.left
        ; Each loop went too far. The end is 1 less, and the start is 2 more.
        SUBQ.W    #1,D5
        ADDQ.W    #2,D3
FINDWORD.StoreOffsets:
        MOVE.W    D3,(A2)+                      ; the first pair: the start
        MOVE.W    D5,(A2)+                      ; the end
        CLR.L     (A2)+                         ; the second pair
        CLR.L     (A2)                          ; the third pair
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVE.W    #$16,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; FindRight                                                                                 $01772C
;
; Goes 1 character to the right and moves its class into the pattern of FINDWORD. The previous left
; class goes out. A position that is not in the text gives the class 0.
;
; Name:  Apple, RomanUtil.a:693
; In:    D5.W  the offset of the character before
;        D6.W  the pattern
;        D7.W  length of the text
;        A1    the class of each character
;        A3    the text
; Out:   D5.W  the new offset
;        D6.W  the new pattern
; Uses:  D0, D5, D6
;---------------------------------------------------------------------------------------------------
FindRight:
        MOVEQ     #0,D0                         ; class 0
        ADDQ.W    #1,D5
        BLT.S     FindRight.shift               ; before the text
        CMP.W     D7,D5
        BGE.S     FindRight.shift               ; after the end
        MOVE.B    0(A3,D5.W),D0
        MOVE.B    0(A1,D0.W),D0                 ; the class of the character
FindRight.shift:
        LSL.W     #5,D6
        ANDI.W    #$7FFF,D6                     ; 3 classes of 5 bits
        OR.B      D0,D6
        RTS

;---------------------------------------------------------------------------------------------------
; FindLeft                                                                                  $017748
;
; Goes 1 character to the left and moves its class into the pattern of FINDWORD. The previous right
; class goes out. A position that is not in the text gives the class 0.
;
; Name:  Apple, RomanUtil.a:711
; In:    D3.W  the offset of the character after
;        D6.W  the pattern
;        D7.W  length of the text
;        A1    the class of each character
;        A3    the text
; Out:   D3.W  the new offset
;        D6.W  the new pattern
; Uses:  D0, D3, D6
;---------------------------------------------------------------------------------------------------
FindLeft:
        MOVEQ     #0,D0                         ; class 0
        SUBQ.W    #1,D3
        BLT.S     FindLeft.shift                ; before the text
        CMP.W     D7,D3
        BGE.S     FindLeft.shift                ; after the end
        MOVE.B    0(A3,D3.W),D0
        MOVE.B    0(A1,D0.W),D0                 ; the class of the character
        ; Put the new class into the low bits, and then turn the word 6 bits to the right: it goes
        ; to bits 10 to 14.
FindLeft.shift:
        ANDI.W    #$FFE0,D6                     ; remove the right class
        ADD.W     D6,D6                         ; bit 5 is 0 now, and goes to bit 15
        OR.W      D0,D6
        ROR.W     #6,D6
        RTS

;---------------------------------------------------------------------------------------------------
; TupleCenter                                                                               $017766
;
; Tells if the first pattern of FINDWORD belongs to a word. It is enough if the test for the right
; side or the test for the left side accepts it.
;
; Name:  Apple, RomanUtil.a:735
; In:    D6.W  the pattern
;        A4    the list of patterns
; Out:   Z     1 = yes
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
TupleCenter:
        BSR.S     TupleRight
        BEQ.S     VanillaReturn                 ; the right side accepts it
        MOVE.W    D6,D1
        BRA.S     CommonLeft                    ; to the test for the left side

;---------------------------------------------------------------------------------------------------
; TupleRight                                                                                $01776E
;
; Tells if a pattern permits the word to go on to the right. It does so in these cases:
;     the list has the pattern, or the list has it with the right class 0
;     the center class is 1, and the left class is not 1
;     the left class is 1, and the center class is not 0
;
; Name:  Apple, RomanUtil.a:741
; In:    D6.W  the pattern
;        A4    the list of patterns
; Out:   Z     1 = yes
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
TupleRight:
        MOVE.W    D6,D1
        BSR.S     TupleExacting
        BEQ.S     VanillaReturn                 ; the list has it
        ANDI.W    #$FFE0,D1                     ; the right class can be each one
        BSR.S     TupleExacting
        BEQ.S     VanillaReturn
        ANDI.W    #$7C00,D1                     ; the left class
        CMPI.W    #$400,D1                      ; class 1: without a break
        BRA.S     TestCenter

;---------------------------------------------------------------------------------------------------
; TupleLeft                                                                                 $017786
;
; Tells if a pattern permits the word to go on to the left. It does so in these cases:
;     the list has the pattern, or the list has it with the left class 0
;     the center class is 1, and the right class is not 1
;     the right class is 1, and the center class is not 0
;
; Name:  Apple, RomanUtil.a:752
; In:    D6.W  the pattern
;        A4    the list of patterns
; Out:   Z     1 = yes
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
TupleLeft:
        MOVE.W    D6,D1
        BSR.S     TupleExacting
        BEQ.S     VanillaReturn                 ; the list has it
CommonLeft:
        ; TupleCenter comes here for the test of the left side.
        ANDI.W    #$3FF,D1                      ; the left class can be each one
        BSR.S     TupleExacting
        BEQ.S     VanillaReturn
        ANDI.W    #$1F,D1                       ; the right class
        CMPI.W    #1,D1                         ; class 1: without a break
TestCenter:
        ; Z = 1 if the class at the side is 1.
        BNE.S     TupleLeft.NonBreaking
        MOVE.W    D6,D1
        ANDI.W    #$3E0,D1                      ; the center class
        SEQ       D1                            ; change the Z flag: Z = 1 if the center class is not 0
        TST.B     D1
        RTS
TupleLeft.NonBreaking:
        MOVE.W    D6,D1
        ANDI.W    #$3E0,D1
        CMPI.W    #$20,D1                       ; is the center class 1?
VanillaReturn:
        RTS

;---------------------------------------------------------------------------------------------------
; TupleExacting                                                                             $0177B6
;
; Looks for a pattern in the list of the break table.
;
; Name:  Apple, RomanUtil.a:781
; In:    D1.W  the pattern
;        A4    the list: a word with the number of patterns - 1, then the patterns
; Out:   Z     1 = the list has it
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
TupleExacting:
        MOVEA.L   A4,A0
        MOVE.W    (A0)+,D0                      ; number of patterns - 1
TupleExacting.1:
        CMP.W     (A0)+,D1
        DBEQ      D0,TupleExacting.1
        RTS

;---------------------------------------------------------------------------------------------------
; HILITETEXT                                                                                $0177C2
;
; Gives the parts of a line to show as the selection (_HiliteText). Roman text is always 1 part: the
; 2 offsets, corrected to be from 0 to the length. The other 2 pairs of the table are 0. They are
; for scripts with text in 2 directions.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the table for 3 pairs of offsets
;        $10(A6).W  the second offset
;        $12(A6).W  the first offset
;        $14(A6).W  length of the text
;        $16(A6).L  address of the text: no effect
; Out:   the 3 pairs
; Uses:  D0, D1, A0
; Apple: Toolbox/ScriptMgr/RomanUtil.a:817-839
; Doc:   Script Manager, HiliteText (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
HILITETEXT:
        LINK.W    A6,#0
        MOVEA.L   $C(A6),A0                     ; A0 = the table
        MOVE.W    $14(A6),D1                    ; D1 = the length
        MOVE.W    $12(A6),D0                    ; the first offset. The BSR keeps the condition codes for the BGE
        BSR.S     Normalize
        MOVE.W    $10(A6),D0                    ; the second offset
        BSR.S     Normalize
        CLR.L     (A0)+                         ; the second pair
        CLR.L     (A0)+                         ; the third pair
        MOVE.W    #$12,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; Normalize                                                                                 $0177E6
;
; Writes an offset into the table of HILITETEXT, corrected to be from 0 to the length.
;
; Name:  Apple, RomanUtil.a:843
; In:    D0.W  the offset, with its condition codes from the MOVE
;        D1.W  length of the text
;        A0    the place in the table
; Out:   A0    the next place
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
Normalize:
        BGE.S     Normalize.notNeg
        MOVEQ     #0,D0                         ; before the text
Normalize.notNeg:
        CMP.W     D1,D0
        BLE.S     Normalize.store
        MOVE.W    D1,D0                         ; after the end
Normalize.store:
        MOVE.W    D0,(A0)+
        RTS

;---------------------------------------------------------------------------------------------------
; DRAWJUST                                                                                  $0177F4
;
; Draws a text at the pen (_DrawJust). The spaces of the text get slop additional pixels.
;
; In:    8(A6).L    the selector
;        $C(A6).W   the additional pixels (slop)
;        $E(A6).W   length of the text
;        $10(A6).L  address of the text
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ScriptMgr/RomanNewJust.a:362 has the later form, which also scales the text
; Doc:   Script Manager, DrawJust (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
DRAWJUST:
        LINK.W    A6,#0
        SUBQ.L    #4,SP                         ; for the previous spExtra, which stays on the stack up to _SpaceExtra
        MOVE.L    $10(A6),-(SP)
        MOVE.W    $E(A6),-(SP)                  ; the length
        MOVE.W    $C(A6),-(SP)                  ; slop
        BSR.S     FIXSPEXTRA
        MOVE.L    $10(A6),-(SP)                 ; the text, from its byte 0
        CLR.W     -(SP)
        MOVE.W    $E(A6),-(SP)
        _DrawText
        _SpaceExtra                             ; the previous value again
        MOVE.W    #$C,D0                        ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; MEASUREJUST                                                                               $01781E
;
; Measures a text for each of its characters (_MeasureJust). The spaces of the text get slop
; additional pixels. Word n of the table is the width of the first n characters.
;
; In:    8(A6).L    the selector
;        $C(A6).L   the table: 1 word for each character and 1 more
;        $10(A6).W  the additional pixels (slop)
;        $12(A6).W  length of the text
;        $14(A6).L  address of the text
; Out:   the table
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ScriptMgr/RomanNewJust.a:1175 has the later form, which also scales the text
; Doc:   Script Manager, MeasureJust (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
MEASUREJUST:
        LINK.W    A6,#0
        SUBQ.L    #4,SP                         ; for the previous spExtra, which stays on the stack up to _SpaceExtra
        MOVE.L    $14(A6),-(SP)
        MOVE.W    $12(A6),-(SP)                 ; the length
        MOVE.W    $10(A6),-(SP)                 ; slop
        BSR.S     FIXSPEXTRA
        MOVE.W    $12(A6),-(SP)
        MOVE.L    $14(A6),-(SP)
        MOVE.L    $C(A6),-(SP)                  ; the table
        _MeasureText
        _SpaceExtra                             ; the previous value again
        MOVE.W    #$10,D0                       ; size of the arguments with the selector
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; PARSETABLE                                                                                $01784A
;
; Fills a table of 256 bytes, which tells for each byte if a second byte of the character follows
; (_ParseTable). A Roman character has only 1 byte, thus all entries are 0.
;
; There is a fault: the routine also removes the word for the result from the stack. After the call,
; SP is 2 bytes too high, and the program does not find the result TRUE.
;
; In:    8(A6).L    the selector
;        $C(A6).L   address of the table
; Out:   $10(A6).B  TRUE, but the caller does not get it
; Uses:  D0, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrExtensions.a:354-367. There the fault is corrected
;---------------------------------------------------------------------------------------------------
PARSETABLE:
        LINK.W    A6,#0
        MOVE.W    #$100,$10(A6)                 ; TRUE
        MOVEA.L   $C(A6),A0
        MOVE.W    #$FF,D0
PARSETABLE.clear:
        CLR.B     (A0)+
        DBF       D0,PARSETABLE.clear
        MOVE.W    #$A,D0                        ; the selector and the argument are 8 bytes, not 10: a fault
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; FIXSPEXTRA                                                                                $01786A
;
; Divides the additional pixels of a justified text among its spaces: adds slop / (number of spaces)
; to spExtra of the port. The previous spExtra is the function result. The callers keep it on the
; stack, and give it to _SpaceExtra at their end.
;
; _FixRatio cuts the fraction, thus the code adds 1 / 65,536 to its result. A text without a space
; gets only this 1 / 65,536, so there is no division by 0. If slop is 0, spExtra does not change.
;
; In:    8(A6).W    the additional pixels (slop)
;        $A(A6).W   length of the text
;        $C(A6).L   address of the text
;        (A5).L  address of the QuickDraw globals
; Out:   $10(A6).L  the previous spExtra (Fixed). It stays on the stack
;        spExtra of the port
; Uses:  D0-D2, A0
;---------------------------------------------------------------------------------------------------
FIXSPEXTRA:
        LINK.W    A6,#0
        MOVEA.L   fxText(A6),A0
        MOVE.W    fxLen(A6),D0
        MOVEQ     #0,D1                         ; D1 = the number of spaces
        MOVE.W    fxSlop(A6),D2
        BNE.S     FIXSPEXTRA.nextRun
        MOVE.L    D1,-(SP)                      ; no additional pixels: add 0
        BRA.S     FIXSPEXTRA.add
        ; Count the spaces. The inner loop goes to the next space.
FIXSPEXTRA.char:
        CMPI.B    #$20,(A0)+                    ; a space
        DBEQ      D0,FIXSPEXTRA.char
        BNE.S     FIXSPEXTRA.counted            ; the end of the text
        ADDQ.L    #1,D1
FIXSPEXTRA.nextRun:
        DBF       D0,FIXSPEXTRA.char
FIXSPEXTRA.counted:
        CLR.L     -(SP)                         ; the result, or 0
        TST.W     D1
        BEQ.S     FIXSPEXTRA.round              ; no space: no division
        MOVE.W    D2,-(SP)
        MOVE.W    D1,-(SP)
        _FixRatio                               ; slop / spaces
FIXSPEXTRA.round:
        ADDQ.L    #1,(SP)
FIXSPEXTRA.add:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    spExtra(A0),D0
        MOVE.L    D0,fxOld(A6)                  ; the result
        ADD.L     (SP)+,D0
        MOVE.L    D0,spExtra(A0)
        MOVE.W    #8,D0                         ; size of the arguments
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; FindScriptRun                                                                             $0178BA
;
; Finds the first part of a text that has only one script (_FindScriptRun). In the Roman script this
; is always the full text, as script 0, variant 0.
;
; Name:  Apple, ScriptMgrExtensions.a:229
; In:    4(SP).L    the selector
;        8(SP).L    address of the long for the length of the part
;        $C(SP).L   length of the text
;        $10(SP).L  address of the text: no effect
; Out:   $14(SP).W  0 = script smRoman, variant 0
;        the length of the part = the length of the text
; Uses:  A0, A1
;---------------------------------------------------------------------------------------------------
FindScriptRun:
        MOVEA.L   (SP)+,A1                      ; the return address
        TST.L     (SP)+                         ; the selector
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,(A0)                    ; the full text
        TST.L     (SP)+                         ; the address of the text
        CLR.W     (SP)                          ; result
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; PortionText                                                                               $0178C8
;
; Tells how much of the additional pixels of a line this text gets, if the line has parts with
; different styles (_PortionText). Only the relation between the results of the parts has a meaning.
; The result is (number of spaces) * (font size) / 32, as a Fixed.
;
; If txSize of the port is 0, the size is SysFontSize, or 12 if this is 0 too.
;
; There is a fault: the code adds only the low word of a product. The result is too small if (the
; low word of 8 * spaces) * size is 65,536 or more. For size 12, the first number of spaces with
; this effect is 683.
;
; Name:  Apple, RomanNewJust.a:213
; In:    4(SP).L    the selector
;        8(SP).L    length of the text
;        $C(SP).L   address of the text
;        A5.L       address of the pointer to the QuickDraw globals, for thePort
; Out:   $10(SP).L  the share (Fixed)
; Uses:  D0-D2, A0, A1
; Doc:   Script Manager, PortionText (SpInside Macintosh, The Script Manager)
;---------------------------------------------------------------------------------------------------
PortionText:
        MOVEA.L   (SP)+,A1
        TST.L     (SP)+                         ; the selector
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A0
        MOVE.L    A1,-(SP)                      ; the return address goes back, and the result is above it
        MOVEQ     #0,D2                         ; D2 = 8 * the number of spaces
        BRA.S     PortionText.next
PortionText.char:
        MOVE.B    (A0)+,D1
        CMPI.B    #$20,D1                       ; a space
        BNE.S     PortionText.next
        ADDQ.L    #8,D2
PortionText.next:
        SUBQ.L    #1,D0
        BGE.S     PortionText.char
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    txSize(A0),D0
        BNE.S     PortionText.size
        MOVE.W    SysFontSize,D0
        BNE.S     PortionText.size
        MOVE.W    #12,D0
        ; D1 = D2 * D0, in 2 steps because the 68000 multiplies only words.
PortionText.size:
        MOVE.L    D2,D1
        SWAP      D1
        MULU.W    D0,D1                         ; the high word
        SWAP      D1
        CLR.W     D1
        MULU.W    D0,D2                         ; the low word
        ADD.W     D2,D1                         ; a word: the high word of the product is lost, a fault
        LSL.L     #8,D1                         ; * 256: 8 * 256 / 65,536 = 1/32
        MOVE.L    D1,4(SP)
        RTS
