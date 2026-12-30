; XSTR2FORM.s
; Str2Format: changes the text of a number format into a record, the NumFormatString
; $019E8A-$01A25E
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. XSTR2FORM has faults.

;---------------------------------------------------------------------------------------------------
; XSTR2FORM                                                                                 $019E8A
;
; Str2Format: changes the text of a number format into a record, the NumFormatString. A program does
;             this one time, and then uses the record for each number.
;
; A text such as '#,##0.00;(#,##0.00);zero' has 1 to 3 formats: for positive numbers, negative
; numbers and zero. The NumberParts give the characters with a special use. In the record, a code
; below $20 (tokLeader, tokDecPoint) replaces each of them. All other characters stay as text.
;
; The record has these fields, for each of the 3 formats:
;
; startLocs   index of its first code in formString. The first format starts at 1, and its field has
;             the index after the last code of all formats. Thus the end of each format is the start
;             of the next one in the circle of NEXTFORMATCLASS. A format that the text does not have
;             has that index too
; decLocs     index of the decimal character. If there is none, it is the index of the exponent or
;             of the end of the format
; preDig      number of digits before the decimal character
; postDig     number of digits after it
; nfFlags     in the high byte: fExists, fIsEPlus, fIsEMinus, fIsPercent, fIsDecimal, fIsAltNum
;
; The loop reads a character, looks for it in the first 14 entries of the NumberParts, and jumps to
; the code for that entry. The loop stops if formString is full, or if a format at a tokSeparator
; has no digit where it needs one. Other errors do not stop it. The result is the last error. At the
; end, an error in D6 replaces it: a full formString in SENDCHAR or an empty format.
;
; There are 4 faults here. With a bad NumberParts, the exit clears a byte near the A4 of the caller.
; If formString is full at a new character, the record does not get its length. If the NumberParts
; have no tokEscape, a text without its tokRightQuote gives a loop without an end. The last loop,
; for a character that is text without tokLeftQuote, does not examine the last 2 entries.
;
; FUNCTION Str2Format(inString: Str255; partsTable: NumberParts; VAR outString: NumFormatString):
; FormatStatus
;
; In:    16(SP).L  the text of the format
;        12(SP).L  the NumberParts
;        8(SP).L  space for the record, a NumFormatString
;        4(SP).L  the selector
; Out:   20(SP).W  fFormatOK or an error, for example fBadPartsTable, fSpuriousChars, fExtraDecimal
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:995-1417
; Doc:   Inside Macintosh: Text, chapter 5, StringToFormatRec (the same routine)
;---------------------------------------------------------------------------------------------------
XSTR2FORM:
        LINK.W    A6,#-$10
        MOVEM.L   D3-D7/A3-A4,-(SP)
        CLR.W     s2fResult(A6)
        MOVEQ     #fFormatOK,D6                 ; D6 = errors that go into the result at the end
        CLR.W     -(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   $1E8(A0),A0                   ; sVectCheckPartsIntegrity
        JSR       (A0)
        MOVE.B    (SP)+,D0
        BNE.S     XSTR2FORM.partsTableOk
        MOVE.W    #fBadPartsTable,s2fResult(A6)
        BRA.W     XSTR2FORM.out                 ; A4 is not the address of the record here
XSTR2FORM.partsTableOk:
        MOVEA.L   s2fOut(A6),A4                 ; A4 = the record
        MOVEA.L   s2fParts(A6),A3               ; A3 = the NumberParts
        MOVEQ     #fZero*2,D3
XSTR2FORM.clearFlags:
        CLR.W     nfFlags(A4,D3.W)
        CLR.W     decLocs(A4,D3.W)
        MOVE.W    #1,startLocs(A4,D3.W)
        CLR.W     preDig(A4,D3.W)
        CLR.W     postDig(A4,D3.W)
        SUBQ.B    #2,D3
        BPL.S     XSTR2FORM.clearFlags
        CLR.B     -s2fForm(A6)                  ; fPositive
        ; If the character for a digit is not '#', the digits are not ASCII.
        CMPI.W    #'#',tokNonLeader*2(A3)
        SNE       D4                            ; D4 = -1 if the digits are not ASCII
        BEQ.S     XSTR2FORM.noAltF
        MOVE.W    #fExAlF,-s2fFlags(A6)
        BRA.S     XSTR2FORM.altFCont
XSTR2FORM.noAltF:
        MOVE.W    #fEXISTF,-s2fFlags(A6)
XSTR2FORM.altFCont:
        MOVEQ     #1,D0
        MOVE.W    D0,-s2fInIdx(A6)
        MOVE.W    D0,-s2fOutIdx(A6)
        MOVE.B    #255-nfHeader,formString(A4)  ; the maximum for SENDCHAR. The exit puts in the length
        MOVEA.L   s2fIn(A6),A0
        MOVE.B    (A0),D0
        BEQ.W     XSTR2FORM.emptyInString
        ST        D5                            ; D5 = -1: there is more text
XSTR2FORM.whileGoing:
        MOVE.B    D5,D0
        BEQ.W     XSTR2FORM.endWhileGoing
        CLR.W     D0
        MOVE.B    formString(A4),D0
        CMP.W     -s2fOutIdx(A6),D0
        BGE.S     XSTR2FORM.noOverflow
        MOVE.W    #fFormatOverflow,s2fResult(A6)
        BRA.W     XSTR2FORM.out                 ; the record is not complete then
XSTR2FORM.noOverflow:
        JSR       GETC(PC)
        CLR.W     D7                            ; D7 = number of the entry
XSTR2FORM.seekMatch:
        ADDQ.W    #1,D7
        CMPI.W    #tokDecPoint,D7
        BGT.S     XSTR2FORM.doneSeekMatch       ; no entry: 15
        MOVE.W    D7,D1
        ADD.W     D1,D1
        MOVE.W    -s2fChar(A6),D2
        CMP.W     0(A3,D1.W),D2
        BNE.S     XSTR2FORM.seekMatch
XSTR2FORM.doneSeekMatch:
        MOVE.W    D7,D0
        SUBQ.W    #1,D0
        BMI.W     XSTR2FORM.endCase             ; not possible: D7 starts at 1
        CMPI.W    #tokEPlus-tokLeftQuote,D0
        BGT.W     XSTR2FORM.endCase             ; not possible: D7 ends at 15
        ADD.W     D0,D0
        MOVE.W    XSTR2FORM.jTab(PC,D0.W),D0
        JMP       0(PC,D0.W)
XSTR2FORM.jTab:
        DC.W      XSTR2FORM.leftQuote-XSTR2FORM.jTab+2,XSTR2FORM.rightQuote-XSTR2FORM.jTab+2,XSTR2FORM.leadPlacer-XSTR2FORM.jTab+2 ; tokLeftQuote, tokRightQuote, tokLeadPlacer
        DC.W      XSTR2FORM.garbage-XSTR2FORM.jTab+2,XSTR2FORM.rLeads-XSTR2FORM.jTab+2,XSTR2FORM.rLeads-XSTR2FORM.jTab+2 ; tokLeader, tokNonLeader, tokZeroLead
        DC.W      XSTR2FORM.percent-XSTR2FORM.jTab+2,XSTR2FORM.signs-XSTR2FORM.jTab+2,XSTR2FORM.signs-XSTR2FORM.jTab+2 ; tokPercent, tokPlusSign, tokMinusSign
        DC.W      XSTR2FORM.signs-XSTR2FORM.jTab+2,XSTR2FORM.garbage-XSTR2FORM.jTab+2,XSTR2FORM.separator-XSTR2FORM.jTab+2 ; tokThousands, 11, tokSeparator
        DC.W      XSTR2FORM.garbage-XSTR2FORM.jTab+2,XSTR2FORM.decPoint-XSTR2FORM.jTab+2,XSTR2FORM.others-XSTR2FORM.jTab+2 ; tokEscape, tokDecPoint, all others
        ; tokLeftQuote: all characters up to tokRightQuote are text. After a tokEscape, a
        ; tokRightQuote is text too.
XSTR2FORM.leftQuote:
        JSR       GETC(PC)
        MOVE.W    -s2fChar(A6),D0
        CMP.W     tokEscape*2(A3),D0
        BNE.S     XSTR2FORM.escapeMerge
        JSR       GETC(PC)
        CLR.W     -(SP)
        MOVE.W    -s2fChar(A6),-(SP)
        PEA       formString(A4)
        PEA       -s2fOutIdx(A6)
        JSR       SENDCHAR(PC)
        OR.W      (SP)+,D6
        BRA.S     XSTR2FORM.leftQuote
XSTR2FORM.escapeMerge:
        MOVE.W    -s2fChar(A6),D0               ; in quotes: the next character
        BEQ.S     XSTR2FORM.L902                ; the text of the format ends
        CMP.W     tokRightQuote*2(A3),D0
        BEQ.W     XSTR2FORM.endCase
        CLR.W     -(SP)
        MOVE.W    -s2fChar(A6),-(SP)
        PEA       formString(A4)
        PEA       -s2fOutIdx(A6)
        JSR       SENDCHAR(PC)
        OR.W      (SP)+,D6
        BRA.S     XSTR2FORM.leftQuote
XSTR2FORM.L902:
        MOVE.W    #fMissingLiteral,s2fResult(A6) ; the format ends without the right quote
        BRA.W     XSTR2FORM.endCase
        ; A tokRightQuote without a tokLeftQuote.
XSTR2FORM.rightQuote:
        MOVE.W    #fMissingDelimiter,s2fResult(A6)
        BRA.W     XSTR2FORM.endCase
        ; A digit: '#' (tokNonLeader) or '0' (tokZeroLead).
XSTR2FORM.rLeads:
        MOVE.W    D7,D0
        JSR       PROCESSLEAD(PC)
        BRA.W     XSTR2FORM.endCase
        ; A digit that becomes the tokLeader character of the NumberParts
        ; if the number is too short. Its code in the format is
        ; tokLeader.
XSTR2FORM.leadPlacer:
        MOVE.W    #tokLeader,D0
        JSR       PROCESSLEAD(PC)
        BRA.W     XSTR2FORM.endCase
        ; The decimal character. A format can have one.
XSTR2FORM.decPoint:
        BTST      #fIsDecimal,-s2fFlags(A6)
        BEQ.S     XSTR2FORM.noExtraDec
        MOVE.W    #fExtraDecimal,s2fResult(A6)
        BRA.S     XSTR2FORM.dOut
XSTR2FORM.noExtraDec:
        MOVE.W    -s2fOutIdx(A6),D0
        MOVE.B    #tokDecPoint,formString(A4,D0.W)
        MOVE.B    -s2fForm(A6),D0
        EXT.W     D0
        ADD.W     D0,D0
        MOVE.W    -s2fOutIdx(A6),decLocs(A4,D0.W)
        ADDQ.W    #1,-s2fOutIdx(A6)
        BSET      #fIsDecimal,-s2fFlags(A6)
XSTR2FORM.dOut:
        BRA.W     XSTR2FORM.endCase
        ; The tokPercent character. A format can have one.
XSTR2FORM.percent:
        BTST      #fIsPercent,-s2fFlags(A6)
        BEQ.S     XSTR2FORM.noExtraPercent
        MOVE.W    #fExtraPercent,s2fResult(A6)
        BRA.S     XSTR2FORM.pOut
XSTR2FORM.noExtraPercent:
        BSET      #fIsPercent,-s2fFlags(A6)
        MOVE.W    -s2fOutIdx(A6),D0
        MOVE.B    D7,formString(A4,D0.W)
        ADDQ.W    #1,-s2fOutIdx(A6)
XSTR2FORM.pOut:
        BRA.W     XSTR2FORM.endCase
        ; A tokSeparator between 2 formats: complete the fields of this format and start the next
        ; one.
XSTR2FORM.separator:
        CMPI.B    #fZero,-s2fForm(A6)
        BNE.S     XSTR2FORM.noExtraSep
        MOVE.W    #fExtraSeparator,s2fResult(A6)
        BRA.S     XSTR2FORM.sOut
XSTR2FORM.noExtraSep:
        MOVE.B    -s2fForm(A6),D1
        EXT.W     D1
        ADD.W     D1,D1
        MOVE.W    -s2fFlags(A6),D0
        ANDI.L    #fDEMEP,D0
        BNE.S     XSTR2FORM.noFakeDec
        MOVE.W    -s2fOutIdx(A6),decLocs(A4,D1.W) ; no decimal character and no exponent: use the end
        ; A format without a digit is only correct if it is text without a decimal character,
        ; exponent or tokPercent.
XSTR2FORM.noFakeDec:
        MOVE.W    preDig(A4,D1.W),D0
        ADD.W     postDig(A4,D1.W),D0
        BNE.S     XSTR2FORM.nullFmtTest1Done
        MOVE.W    -s2fOutIdx(A6),D0
        CMP.W     startLocs(A4,D1.W),D0
        BLE.S     XSTR2FORM.nullFmtTest1Bad     ; the format has length 0
        MOVE.W    -s2fFlags(A6),D0
        ANDI.W    #fDPEMEP,D0
        BEQ.S     XSTR2FORM.nullFmtTest1Done
XSTR2FORM.nullFmtTest1Bad:
        CLR.W     nfFlags(A4,D1.W)
        MOVE.W    #fEmptyFormatString,D6
        BRA.W     XSTR2FORM.contDEMEP           ; ignore the text after it
XSTR2FORM.nullFmtTest1Done:
        MOVE.W    -s2fFlags(A6),nfFlags(A4,D1.W)
        ADDQ.B    #1,-s2fForm(A6)
        MOVE.B    D4,D0
        BEQ.S     XSTR2FORM.noAltDig
        MOVE.W    #fExAlF,-s2fFlags(A6)
        BRA.S     XSTR2FORM.mergeAltDig
XSTR2FORM.noAltDig:
        MOVE.W    #fEXISTF,-s2fFlags(A6)
XSTR2FORM.mergeAltDig:
        MOVE.B    -s2fForm(A6),D0
        EXT.W     D0
        ADD.W     D0,D0
        MOVE.W    -s2fOutIdx(A6),startLocs(A4,D0.W)
XSTR2FORM.sOut:
        BRA.W     XSTR2FORM.endCase
        ; A tokPlusSign, tokMinusSign or tokThousands: only its code.
XSTR2FORM.signs:
        MOVE.W    -s2fOutIdx(A6),D0
        MOVE.B    D7,formString(A4,D0.W)
        ADDQ.W    #1,-s2fOutIdx(A6)
        BRA.W     XSTR2FORM.endCase
        ; A tokLeader, the entry 11 and a tokEscape are not permitted here.
XSTR2FORM.garbage:
        MOVE.W    #fSpuriousChars,s2fResult(A6)
        BRA.W     XSTR2FORM.endCase
        ; All other characters. First look for the 2 exponents of the NumberParts, such as 'E+' and
        ; 'E-'.
        ; The 2 can start with the same letter: if the first one is not there, try the other.
XSTR2FORM.others:
        CLR.W     -(SP)
        MOVE.W    -s2fChar(A6),-(SP)
        MOVE.W    npPePlus+wcaData(A3),-(SP)
        JSR       CHARCOMP(PC)
        TST.B     (SP)+
        BEQ.S     XSTR2FORM.notEPlus
        CLR.W     -(SP)
        PEA       npPePlus(A3)
        MOVE.W    #fIsEPlus,-(SP)
        MOVE.W    #tokEPlus,-(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectMakeExp(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        BNE.S     XSTR2FORM.matchEPlus
        CLR.W     -(SP)
        PEA       npPeMinus(A3)
        MOVE.W    #fIsEMinus,-(SP)
        MOVE.W    #tokEMinus,-(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectMakeExp(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        BNE.S     XSTR2FORM.matchEPlus
        MOVE.W    #fSpuriousChars,s2fResult(A6)
XSTR2FORM.matchEPlus:
        BRA.S     XSTR2FORM.endCase
XSTR2FORM.notEPlus:
        CLR.W     -(SP)
        MOVE.W    -s2fChar(A6),-(SP)
        MOVE.W    npPeMinus+wcaData(A3),-(SP)
        JSR       CHARCOMP(PC)
        TST.B     (SP)+
        BEQ.S     XSTR2FORM.notEMinus
        CLR.W     -(SP)
        PEA       npPeMinus(A3)
        MOVE.W    #fIsEMinus,-(SP)
        MOVEQ     #tokEMinus,D0
        MOVE.W    D0,-(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectMakeExp(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        BNE.S     XSTR2FORM.wasEMinus
        MOVE.W    #fSpuriousChars,s2fResult(A6)
XSTR2FORM.wasEMinus:
        BRA.S     XSTR2FORM.endCase
        ; A character that is text without tokLeftQuote: the entries from 15 of the NumberParts. The
        ; loop compares the entries 29 to 14, thus it does not examine 30 and 31.
XSTR2FORM.notEMinus:
        LEA       (tokMaxSymbols-1)*2(A3),A1    ; the CMP subtracts 2 first
        MOVE.W    -s2fChar(A6),D1
        BEQ.S     XSTR2FORM.junkC
        MOVEQ     #tokEMinus-1,D2
XSTR2FORM.UQLoop:
        CMP.W     -(A1),D1
        DBEQ      D2,XSTR2FORM.UQLoop
        BNE.S     XSTR2FORM.junkC
        CLR.W     -(SP)
        MOVE.W    -s2fChar(A6),-(SP)
        PEA       formString(A4)
        PEA       -s2fOutIdx(A6)
        JSR       SENDCHAR(PC)
        OR.W      (SP)+,D6
        BRA.S     XSTR2FORM.endCase
XSTR2FORM.junkC:
        MOVE.W    #fSpuriousChars,s2fResult(A6)
XSTR2FORM.endCase:
        MOVEA.L   s2fIn(A6),A0
        CLR.W     D0
        MOVE.B    (A0),D0
        CMP.W     -s2fInIdx(A6),D0
        BGE.S     XSTR2FORM.cGo
        SF        D5                            ; the end of the text
XSTR2FORM.cGo:
        BRA.W     XSTR2FORM.whileGoing
XSTR2FORM.emptyInString:
        MOVE.W    #fEmptyFormatString,D6
        BCLR      #fExists,-s2fFlags(A6)
        ; The end of the text: complete the last format, with the same tests as at a tokSeparator.
XSTR2FORM.endWhileGoing:
        MOVE.B    -s2fForm(A6),D1
        EXT.W     D1
        ADD.W     D1,D1
        MOVE.W    preDig(A4,D1.W),D0
        ADD.W     postDig(A4,D1.W),D0
        BNE.S     XSTR2FORM.nullFmtTest2Done
        MOVE.W    -s2fOutIdx(A6),D0
        CMP.W     startLocs(A4,D1.W),D0
        BLE.S     XSTR2FORM.nullFmtTest2Bad
        MOVE.W    -s2fFlags(A6),D0
        ANDI.W    #fDPEMEP,D0
        BEQ.S     XSTR2FORM.nullFmtTest2Done
XSTR2FORM.nullFmtTest2Bad:
        CLR.W     -s2fFlags(A6)
        MOVE.W    #fEmptyFormatString,D6
XSTR2FORM.nullFmtTest2Done:
        MOVE.W    -s2fFlags(A6),nfFlags(A4,D1.W)
        MOVEQ     #0,D0
        MOVE.W    -s2fFlags(A6),D0
        ANDI.L    #fDEMEP,D0
        BNE.S     XSTR2FORM.contDEMEP
        MOVE.W    -s2fOutIdx(A6),decLocs(A4,D1.W)
        ; The formats that the text does not have start at the end, and the end goes into the start
        ; of the first format.
XSTR2FORM.contDEMEP:
        CMPI.B    #fPositive,-s2fForm(A6)
        BNE.S     XSTR2FORM.notPos
        MOVE.W    -s2fOutIdx(A6),startLocs+fNegative*2(A4)
XSTR2FORM.doZero:
        MOVE.W    -s2fOutIdx(A6),startLocs+fZero*2(A4)
        BRA.S     XSTR2FORM.mergeP
XSTR2FORM.notPos:
        CMPI.B    #fNegative,-s2fForm(A6)
        BEQ.S     XSTR2FORM.doZero
XSTR2FORM.mergeP:
        MOVE.W    -s2fOutIdx(A6),startLocs(A4)
        MOVE.W    -s2fOutIdx(A6),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,formString(A4)             ; the length replaces the maximum
        ADDI.B    #nfHeader,D0
        MOVE.B    D0,fLength(A4)                ; the length of the record without this byte
        TST.W     D6
        BEQ.S     XSTR2FORM.out
        MOVE.W    D6,s2fResult(A6)
XSTR2FORM.out:
        CLR.B     fVersion(A4)                  ; fVNumber
        MOVEM.L   (SP)+,D3-D7/A3-A4
        MOVE.W    #$10,D0                       ; the arguments and the selector
        BRA.W     STDUNLINK
