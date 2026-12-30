; XFORMSTR2X.s
; FormatStr2X: reads a number from a text, for example '(1,234.50)', with a NumFormatString of
; Str2Format
; $01A79E-$01ACE0
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. XFORMSTR2X has faults.

;---------------------------------------------------------------------------------------------------
; XFORMSTR2X                                                                                $01A79E
;
; FormatStr2X: reads a number from a text, for example '(1,234.50)', with a NumFormatString of
; Str2Format.
;
; 1. The routine compares the text with the positive format, then with the negative one, then with
;    that for zero. Each step of the loop at whileGoing takes one code of the format. It puts the
;    digits of the text into s2xReal, with '.' as the decimal character and 'E' for an exponent.
; 2. If a code does not agree with the text, mergeJump decides what comes next. The digits of
;    tokNonLeader are optional: it can go on without some of them. If not, it starts again with the
;    next format.
; 3. If no format agrees, bestGuess reads the text without a format. It accepts digits, exponents
;    and the characters of the NumberParts in each order, but not those of the entries 30 and 31. It
;    accepts only one minus, decimal character and tokPercent.
; 4. .toReal (after emptyFormatString) gives s2xReal to SANE, divides a number in percent by 100,
;    and sets the sign.
;
; A text that agrees with a format without a digit gives 1, or -1 for the negative format. The
; format for zero always gives 0, and it accepts no digit other than 0 before its exponent.
;
; FUNCTION FormatStr2X(source: Str255; myCanonical: NumFormatString; partsTable: NumberParts; VAR x:
; Extended80): FormatStatus
;
; In:    20(SP).L  the text
;        16(SP).L  the NumFormatString
;        12(SP).L  the NumberParts. The routine does not test them
;        8(SP).L  address for the number, 10 bytes
;        4(SP).L  the selector
; Out:   24(SP).W  fFormatOK, fBestGuess (no format agrees, or the record has no first format) or an
;                  error: fSpuriousChars, fExtraDecimal, fExtraPercent, fEmptyFormatString,
;                  fFormatOverflow, fFormStrIsNAN
;        the number  also after an error: the digits before it, infinity or a NaN
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2665-3372
; Doc:   Inside Macintosh: Text, chapter 5, StringToExtended (the same routine)
;---------------------------------------------------------------------------------------------------
XFORMSTR2X:
        LINK.W    A6,#-$144
        MOVEM.L   D3-D7/A2-A5,-(SP)
        SF        -s2xPercent(A6)
        MOVEA.L   s2xText(A6),A0
        CLR.W     D0
        MOVE.B    (A0),D0
        MOVE.W    D0,-s2xTextLen(A6)
        MOVE.B    #'1',1-s2xReal(A6)            ; for a text without a digit
        MOVEA.L   s2xFormat(A6),A3              ; A3 = the NumFormatString
        MOVEA.L   s2xParts(A6),A4               ; A4 = the NumberParts
        LEA       -s2xForm(A6),A2               ; A2 = address of the index of the format
        CLR.W     D0
        MOVE.B    formString(A3),D0
        MOVE.W    D0,-s2xFormLen(A6)
        SF        D5                            ; D5 = false: do not go on
        SF        fNegative-s2xPossible(A6)
        SF        fZero-s2xPossible(A6)
        ST        fPositive-s2xPossible(A6)
        CLR.W     (A2)                          ; fPositive, and the low byte is not used
        BTST      #fExists,nfFlags(A3)
        BEQ.W     bestGuess                     ; the first format is empty
        CLR.W     s2xResult(A6)                 ; fFormatOK
        MOVEQ     #1,D0
        MOVE.W    D0,-s2xTextIdx(A6)
        MOVE.L    D0,D7                         ; D7 = index of the code in formString
        MOVE.W    D0,-s2xRealIdx(A6)
        SF        -s2xPoint(A6)
        ST        -s2xMask(A6)                  ; each digit is correct
        CLR.W     D3                            ; D3 = index of the first tokNonLeader of a group, 0: no group
        MOVE.W    tokMinusSign*2(A4),D0         ; for the positive format, a minus at the start is correct
        BSR.W     matchSS
        MOVE.B    D0,-s2xNeg(A6)
        MOVE.W    -s2xFormLen(A6),D0
        BEQ.W     emptyFormatString
        CMP.W     D0,D7
        SLE       D5                            ; go on if the format and the text have characters
        MOVE.W    -s2xTextIdx(A6),D1
        CMP.W     -s2xTextLen(A6),D1
        SLE       D1
        AND.B     D1,D5
whileGoing:
        ; The loop: take the next code of the format (D4).
        MOVE.B    D5,D0
        BEQ.W     doneGoing
        CLR.W     D4
        MOVE.B    formString(A3,D7.W),D4
        CMPI.W    #tokMaxSymbols+1,D4
        BGE.W     noJump
        MOVE.W    D4,D0
        SUBQ.W    #tokLeader,D0
        BMI.W     XFORMSTR2X.endJump
        CMPI.W    #tokEMinus-tokLeader,D0
        BGT.W     XFORMSTR2X.endJump
        ADD.W     D0,D0
        MOVE.W    XFORMSTR2X.jTab(PC,D0.W),D0
        JMP       0(PC,D0.W)
XFORMSTR2X.jTab:
        DC.W      XFORMSTR2X.leads-XFORMSTR2X.jTab+2,XFORMSTR2X.nonLeads-XFORMSTR2X.jTab+2,XFORMSTR2X.leads-XFORMSTR2X.jTab+2 ; tokLeader, tokNonLeader, tokZeroLead
        DC.W      XFORMSTR2X.others-XFORMSTR2X.jTab+2,XFORMSTR2X.others-XFORMSTR2X.jTab+2,XFORMSTR2X.others-XFORMSTR2X.jTab+2 ; tokPercent, tokPlusSign, tokMinusSign
        DC.W      XFORMSTR2X.others-XFORMSTR2X.jTab+2,XFORMSTR2X.endJump-XFORMSTR2X.jTab+2,XFORMSTR2X.endJump-XFORMSTR2X.jTab+2 ; tokThousands, 11, tokSeparator
        DC.W      XFORMSTR2X.endJump-XFORMSTR2X.jTab+2,XFORMSTR2X.decPoint-XFORMSTR2X.jTab+2,XFORMSTR2X.ePlus-XFORMSTR2X.jTab+2 ; tokEscape, tokDecPoint, tokEPlus
        DC.W      XFORMSTR2X.eMinus-XFORMSTR2X.jTab+2 ; tokEMinus
        ; tokLeader or tokZeroLead: a digit, or the character of the code in the NumberParts.
XFORMSTR2X.leads:
        BSR.W     checkFD
        BNE.S     XFORMSTR2X.leadMatch
        MOVE.W    D4,D0
        ADD.W     D0,D0
        MOVE.W    0(A4,D0.W),D0                 ; entry D4 of the NumberParts
        BSR.S     matchSS
        BEQ.W     notThisForm
XFORMSTR2X.leadMatch:
        BRA.W     mergeJump
        ; tokNonLeader: a digit that the text can omit. At the first one of a group, keep the
        ; positions.
XFORMSTR2X.nonLeads:
        TST.W     D3
        BNE.S     XFORMSTR2X.noReset
        MOVE.W    D7,D3
        MOVE.W    -s2xRealIdx(A6),-s2xSavReal(A6)
        MOVE.W    -s2xTextIdx(A6),-s2xSavText(A6)
XFORMSTR2X.noReset:
        BSR.S     checkFD
        BEQ.W     notThisForm
        BRA.W     mergeJump
        ; The decimal character.
XFORMSTR2X.decPoint:
        ST        -s2xPoint(A6)
        CLR.W     D3
        MOVE.W    tokDecPoint*2(A4),D0
        BSR.S     matchSS
        BEQ.W     notThisForm
        MOVE.W    -s2xRealIdx(A6),D0
        LEA       -s2xReal(A6),A0
        MOVE.B    #'.',0(A0,D0.W)
        ADDQ.W    #1,-s2xRealIdx(A6)
        BRA.S     XFORMSTR2X.endJump
        ; tokPercent, a sign or tokThousands: the text must have this character.
XFORMSTR2X.others:
        MOVE.W    D4,D0
        ADD.W     D0,D0
        MOVE.W    0(A4,D0.W),D0
        BSR.S     matchSS
        BEQ.S     notThisForm
        BRA.W     mergeJump
        ; An exponent. The digits after it have the rules of those before the decimal character.
XFORMSTR2X.ePlus:
        LEA       npPePlus(A4),A0
        BSR.S     expM
        BEQ.S     notThisForm
        BRA.S     XFORMSTR2X.mergeExp
XFORMSTR2X.eMinus:
        LEA       npPeMinusPlus(A4),A0
        JSR       expM(PC)
        BEQ.S     notThisForm
XFORMSTR2X.mergeExp:
        MOVEQ     #0,D3                         ; the exponent agrees
        CLR.B     -s2xPoint(A6)
        ST        -s2xMask(A6)                  ; also in the format for zero, each digit is correct here
XFORMSTR2X.endJump:
        BRA.S     mergeJump

;---------------------------------------------------------------------------------------------------
; matchSS                                                                                   $01A8FA
;
; Compares a character of the NumberParts with the next character of the text, for FormatStr2X. If
; they are equal, the index of the text goes on.
;
; In:    D0.W  the character, of 1 or 2 bytes
;        A6    the frame of XFORMSTR2X
; Out:   D0.B  -1 if they are equal, 0 if not. The Z flag agrees with it
; Uses:  D0-D2, A0
; Name:  Apple, ScriptMgrUtilNum.a:2831
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2831-2851
;---------------------------------------------------------------------------------------------------
matchSS:
        CLR.W     -(SP)
        MOVE.W    D0,-(SP)
        PEA       -s2xTextIdx(A6)
        CLR.W     -(SP)                         ; uppercase and lowercase are different
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectMatchingSubstring(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; checkFD                                                                                   $01A914
;
; Looks for a digit in the text, for FormatStr2X, and puts it into s2xReal.
;
; In:    A6    the frame of XFORMSTR2X
; Out:   D0.B  not 0 if there is a digit that the mask permits. The Z flag agrees with it
; Uses:  D0-D2, A0, A1
; Name:  Apple, ScriptMgrUtilNum.a:2853
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2853-2873
;---------------------------------------------------------------------------------------------------
checkFD:
        CLR.W     -(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectCheckForDigits(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        AND.B     -s2xMask(A6),D0               ; $80 gives 0 for the digits 1 to 9
        RTS

;---------------------------------------------------------------------------------------------------
; expM                                                                                      $01A92A
;
; Looks for an exponent in the text, for FormatStr2X.
;
; In:    A0    the text for a positive exponent, a WideCharArr
;        A6    the frame of XFORMSTR2X
; Out:   D0.B  -1 if there is an exponent, 0 if not. The Z flag agrees with it
; Uses:  D0-D2, A0, A1
; Name:  Apple, ScriptMgrUtilNum.a:2875
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2875-2893
;---------------------------------------------------------------------------------------------------
expM:
        CLR.W     -(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectExpMatching(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        RTS
notThisForm:
        ; FormatStr2X again: the text does not agree with the code.
        MOVE.B    (A2),D0
        EXT.W     D0
        CLR.B     -s2xPossible(A6,D0.W)
        BRA.S     mergeJump
noJump:
        ; A character of the format that is text. Uppercase and lowercase are equal. This compares
        ; one byte: a character of 2 bytes takes 2 passes of the loop.
        CLR.W     -(SP)
        MOVE.W    D4,-(SP)
        MOVEA.L   s2xText(A6),A0
        ADDA.W    -s2xTextIdx(A6),A0
        MOVE.B    (A0),D0                       ; the high byte of D0.W is 0 here
        MOVE.W    D0,-(SP)
        JSR       CHARCOMP(PC)
        TST.B     (SP)+
        BEQ.S     notThisForm
        ADDQ.W    #1,-s2xTextIdx(A6)
mergeJump:
        ; After each code. If the text ends before the format, they do not agree.
        MOVE.B    (A2),D0
        JSR       NEXTFORMATCLASS(PC)
        ADD.W     D0,D0
        MOVE.W    startLocs(A3,D0.W),D6         ; D6 = the end of this format
        MOVE.B    (A2),D1
        EXT.W     D1
        MOVE.W    -s2xTextIdx(A6),D0
        CMP.W     -s2xTextLen(A6),D0
        BLE.S     expM.stillMatch
        MOVE.W    D6,D0
        SUBQ.W    #1,D0
        CMP.W     D7,D0
        BLE.S     expM.stillMatch               ; this was the last code
        SF        -s2xPossible(A6,D1.W)
expM.stillMatch:
        TST.B     -s2xPossible(A6,D1.W)
        BNE.W     expM.mergeMatch               ; they agree up to here
        TST.B     -s2xPoint(A6)
        BNE.S     expM.mergeDecCheck
        TST.W     D3                            ; in a group of tokNonLeader?
        BNE.S     expM.omit
        BRA.W     expM.mergeMatch               ; no: this format does not agree
        ; After the decimal character: the text can omit all tokNonLeader. Go through the rest of
        ; the format. If it has a tokNonLeader, the format can agree. D3 becomes the position after
        ; the last one, but one after the exponent does not count.
expM.mergeDecCheck:
        MOVE.W    D6,D3
        CLR.B     -s2xAfterE(A6)
expM.restLoop:
        CMP.W     D6,D7
        BGE.S     expM.goOn
        MOVE.W    D7,D1
        ADDQ.W    #1,D1
        CMPI.B    #tokNonLeader,formString(A3,D7.W)
        BNE.S     expM.testEFormat
        MOVE.B    (A2),D0
        EXT.W     D0
        ST        -s2xPossible(A6,D0.W)
        TST.B     -s2xAfterE(A6)
        BNE.S     expM.mergePdLoop
        MOVE.W    D1,D3
        BRA.S     expM.mergePdLoop
expM.testEFormat:
        CMPI.B    #tokEPlus,formString(A3,D7.W)
        BEQ.S     expM.setAfterE
        CMPI.B    #tokEMinus,formString(A3,D7.W)
        BNE.S     expM.mergePdLoop
expM.setAfterE:
        ST        -s2xAfterE(A6)
        ST        -s2xMask(A6)
expM.mergePdLoop:
        MOVE.W    D1,D7
        BRA.S     expM.restLoop
        ; Before the decimal character: the text has less digits than the group. Omit one code of
        ; the group: go on at the next code for a digit, sign, decimal character or exponent, and
        ; read the text again from the start of the group.
expM.omit:
        ADDQ.W    #1,D3
        CMP.W     D6,D3
        BGE.S     expM.goOn
        MOVE.B    formString(A3,D3.W),D0
        CMPI.B    #tokMaxSymbols,D0
        BGT.S     expM.omit                     ; text below $80: omit it too
        MOVE.L    #$1C370,D1                    ; a bit for each of these codes
        BTST      D0,D1
        BEQ.S     expM.omit                     ; a tokThousands or tokPercent: omit it too
expM.goOn:
        CMP.W     D3,D6
        BLE.S     expM.fMerge                   ; the end of the format
        MOVE.W    D3,D7
        MOVE.B    (A2),D0
        EXT.W     D0
        ST        -s2xPossible(A6,D0.W)
        TST.B     -s2xPoint(A6)
        BNE.S     expM.fMerge
        CLR.W     D3
        MOVE.W    -s2xSavText(A6),-s2xTextIdx(A6)
        MOVE.W    -s2xSavReal(A6),-s2xRealIdx(A6)
        BRA.S     expM.fMerge
expM.mergeMatch:
        ADDQ.W    #1,D7                         ; the next code of the format
        ; The end of the format, but not of the text: they do not agree.
expM.fMerge:
        MOVE.B    (A2),D0
        EXT.W     D0
        CMP.W     D7,D6
        BGT.S     expM.testForm
        MOVE.W    -s2xTextIdx(A6),D1
        CMP.W     -s2xTextLen(A6),D1
        BGT.S     expM.testForm
        SF        -s2xPossible(A6,D0.W)
expM.testForm:
        MOVE.B    -s2xPossible(A6,D0.W),D1
        BNE.S     expM.again
        CMPI.B    #fZero,(A2)
        BNE.S     expM.zMerge
        SF        D5                            ; no format agrees
        BRA.S     expM.again
        ; Start again with the next format.
expM.zMerge:
        CLR.B     -s2xNeg(A6)
        MOVE.B    (A2),D0
        EXT.W     D0
        ADDQ.W    #1,D0
        MOVE.B    D0,(A2)
        MOVE.W    D0,D1
        ADD.W     D0,D0
        BTST      #fExists,nfFlags(A3,D0.W)
        BEQ.S     expM.noForm
        MOVEQ     #1,D2
        CMPI.W    #fZero,D1
        BNE.S     expM.nonZeroSetup
        MOVE.B    #$80,-s2xMask(A6)             ; the format for zero: only the digit 0
        BRA.S     expM.doneSpecialSetup
expM.nonZeroSetup:
        ST        -s2xMask(A6)
expM.doneSpecialSetup:
        MOVE.B    #'1',1-s2xReal(A6)
        SF        -s2xPoint(A6)
        CLR.W     D3
        MOVE.B    D2,-s2xPossible(A6,D1.W)
        MOVE.W    D2,-s2xTextIdx(A6)
        MOVE.W    startLocs(A3,D0.W),D7
        MOVE.W    D2,-s2xRealIdx(A6)
        BRA.S     expM.again
expM.noForm:
        CLR.B     D5
expM.again:
        CMP.W     -s2xFormLen(A6),D7
        SLE       D0
        MOVE.W    -s2xTextIdx(A6),D1
        CMP.W     -s2xTextLen(A6),D1
        SLE       D1
        AND.B     D1,D0
        AND.B     D0,D5
        BRA.W     whileGoing
doneGoing:
        ; The end of the loop. If a format agrees, look for a tokPercent in it.
        MOVE.B    (A2),D0
        EXT.W     D0
        MOVE.B    -s2xPossible(A6,D0.W),D1
        BEQ.S     bestGuess
        ADD.W     D0,D0
        BTST      #fIsPercent,nfFlags(A3,D0.W)
        SNE       D0
        MOVE.B    D0,-s2xPercent(A6)
        BRA.W     expM.toReal
bestGuess:
        ; No format agrees: read the text without a format.
        MOVE.W    #fBestGuess,s2xResult(A6)
        SF        -s2xPercent(A6)
        SF        -s2xNeg(A6)
        SF        -s2xPoint(A6)
        ST        -s2xMask(A6)
        CLR.W     (A2)
        MOVE.W    #1,-s2xTextIdx(A6)
        MOVE.W    #1,-s2xRealIdx(A6)
expM.guess:
        MOVE.W    -s2xTextIdx(A6),D0
        CMP.W     -s2xTextLen(A6),D0
        BGT.W     expM.toReal
        BSR.W     checkFD
        BNE.W     expM.endFreeFormLoop          ; a digit
        ; Look for the character in the first 14 entries of the NumberParts. D6 = the number of the
        ; entry.
        CLR.W     D6
expM.search:
        ADDQ.W    #1,D6
        CMPI.W    #tokDecPoint,D6
        BGT.S     expM.ffCase
        MOVE.W    D6,D1
        ADD.W     D1,D1
        MOVE.W    0(A4,D1.W),D0                 ; entry D6 of the NumberParts
        BSR.W     matchSS
        BEQ.S     expM.search
expM.ffCase:
        MOVE.W    D6,D0                         ; found: D6 = the part
        SUBQ.W    #tokPercent,D0
        BEQ.S     expM.isPercent
        SUBQ.W    #tokMinusSign-tokPercent,D0
        BEQ.S     expM.isMinus
        SUBQ.W    #tokDecPoint-tokMinusSign,D0
        BEQ.S     expM.isDecPoint
        SUBQ.W    #1,D0
        BEQ.S     expM.isPastDecPoint           ; 15: no entry
        BRA.W     expM.endFreeFormLoop          ; ignore the other parts
expM.isDecPoint:
        TST.B     -s2xPoint(A6)
        BNE.W     expM.setExtraDecimal
        ST        -s2xPoint(A6)
        MOVE.W    -s2xRealIdx(A6),D0
        LEA       -s2xReal(A6),A0
        MOVE.B    #'.',0(A0,D0.W)
        ADDQ.W    #1,-s2xRealIdx(A6)
        BRA.W     expM.endFreeFormLoop
expM.isMinus:
        TST.B     -s2xNeg(A6)
        BNE.W     expM.setSpuriousChars
        ST        -s2xNeg(A6)                   ; the minus can be at each position
        BRA.S     expM.endFreeFormLoop
expM.isPercent:
        TST.B     -s2xPercent(A6)
        BNE.S     expM.setExtraPercent
        ST        -s2xPercent(A6)
        BRA.S     expM.endFreeFormLoop
        ; Other characters: an exponent, or a character that is text without tokLeftQuote. The loop
        ; compares the entries 29 to 14, thus it does not examine 30 and 31, as in XSTR2FORM.
expM.isPastDecPoint:
        LEA       npPePlus(A4),A0
        BSR.W     expM
        BNE.S     expM.endFreeFormLoop
        LEA       npPeMinusPlus(A4),A0
        JSR       expM(PC)
        BNE.S     expM.endFreeFormLoop
        CLR.W     -(SP)
        MOVE.L    s2xText(A6),-(SP)
        MOVE.W    -s2xTextIdx(A6),-(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        MOVEA.L   s2xText(A6),A0
        MOVE.W    -s2xTextIdx(A6),D0
        ADDA.W    D0,A0
        MOVE.B    (A0)+,D0
        TST.W     (SP)+
        BEQ.S     expM.singleByte
        LSL.W     #8,D0                         ; a character of 2 bytes
        MOVE.B    (A0)+,D0
expM.singleByte:
        LEA       (tokMaxSymbols-1)*2(A4),A0    ; the CMP subtracts 2 first
        MOVEQ     #tokEMinus-1,D1
expM.unquoted:
        CMP.W     -(A0),D0
        DBEQ      D1,expM.unquoted
        BNE.S     expM.setSpuriousChars
        ; Go to the next character of the text, also after a character of 2 bytes.
expM.bumpSourceString:
        ADDQ.W    #1,-s2xTextIdx(A6)
        CLR.W     -(SP)
        MOVE.L    s2xText(A6),D0
        ADDQ.W    #1,D0
        MOVE.L    D0,-(SP)
        MOVE.W    -s2xTextIdx(A6),D0
        SUBQ.W    #1,D0
        MOVE.W    D0,-(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        TST.W     (SP)+
        BGT.S     expM.bumpSourceString         ; the last byte of a character
expM.endFreeFormLoop:
        BRA.W     expM.guess
emptyFormatString:
        MOVE.W    #fEmptyFormatString,s2xResult(A6)
        BRA.S     expM.toReal
expM.setExtraPercent:
        MOVE.W    #fExtraPercent,s2xResult(A6)
        BRA.S     expM.toReal
expM.setExtraDecimal:
        MOVE.W    #fExtraDecimal,s2xResult(A6)
        BRA.S     expM.toReal
expM.setSpuriousChars:
        MOVE.W    #fSpuriousChars,s2xResult(A6)
        ; Make the number from s2xReal. If it has no character, the length becomes 1 and the number
        ; is the '1' from the start. If the text is also empty or does not agree, the number is a
        ; NaN.
expM.toReal:
        MOVE.W    -s2xRealIdx(A6),D0
        SUBQ.W    #1,D0
        BNE.S     expM.setLength
        MOVEQ     #1,D0
        TST.W     -s2xTextLen(A6)
        BEQ.S     expM.nan
        MOVE.B    (A2),D1
        EXT.W     D1
        TST.B     -s2xPossible(A6,D1.W)
        BEQ.S     expM.nan
expM.setLength:
        MOVE.B    D0,-s2xReal(A6)
        CMPI.B    #fZero,(A2)
        BNE.S     expM.number
        MOVEA.L   s2xNumber(A6),A0              ; the format for zero: the number is 0
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.W     (A0)
        BRA.W     expM.zzMerge
        ; The text for the NaN has no length byte. SANE thus takes 'n' as the length and starts at
        ; 'a'.
        ; This is not a number, and the result is its standard NaN, which also has the code 17.
expM.nan:
        PEA       expM.nanText(PC)
        BRA.S     expM.toSANE
expM.number:
        PEA       -s2xReal(A6)
expM.toSANE:
        MOVE.W    #1,-s2xDecIdx(A6)             ; the text starts at character 1
        PEA       -s2xDecIdx(A6)
        PEA       -s2xDecimal(A6)
        PEA       -s2xPrefix(A6)
        MOVE.W    #FOPSTR2DEC,-(SP)             ; text to a decimal record
        _DECSTR68K
        PEA       -s2xDecimal(A6)
        MOVE.L    s2xNumber(A6),-(SP)
        MOVE.W    #FFEXT+FOD2B,-(SP)            ; decimal record to the number
        _FP68K
        MOVEA.L   s2xNumber(A6),A1
        BSR.W     GETSANECLASS
        CMPI.W    #2,D0                         ; a quiet NaN
        BEQ.S     expM.returnNAN
        CMPI.W    #-2,D0
        BEQ.S     expM.returnNAN
        CMPI.W    #1,D0                         ; a signaling NaN
        BEQ.S     expM.returnNAN
        CMPI.W    #-1,D0
        BEQ.S     expM.returnNAN
        CMPI.W    #3,D0                         ; infinity
        BEQ.S     expM.returnOverflow
        CMPI.W    #-3,D0
        BEQ.S     expM.returnOverflow
        MOVE.B    -s2xPercent(A6),D0
        BEQ.S     expM.sign
        PEA       expM.hundredC(PC)
        MOVE.L    s2xNumber(A6),-(SP)
        MOVE.W    #FFEXT+FODIV,-(SP)
        _FP68K
expM.sign:
        CMPI.B    #fNegative,(A2)
        BEQ.S     expM.doNeg
        TST.B     -s2xNeg(A6)
        BEQ.S     expM.zzMerge
expM.doNeg:
        MOVEA.L   s2xNumber(A6),A0
        TST.L     (A0)
        BEQ.S     expM.zzMerge                  ; 0: no sign
        EORI.B    #$80,(A0)                     ; the sign bit
        BRA.S     expM.zzMerge
expM.returnNAN:
        MOVE.W    #fFormStrIsNAN,s2xResult(A6)
        BRA.S     expM.zzMerge
expM.returnOverflow:
        MOVE.W    #fFormatOverflow,s2xResult(A6)
expM.zzMerge:
        MOVEM.L   (SP)+,D3-D7/A2-A5
        MOVE.W    #$14,D0                       ; the arguments and the selector
        BRA.W     STDUNLINK
expM.hundredC:
        DC.W      $4005,$C800,$0000,$0000,$0000 ; 100 as an 80-bit number
expM.nanText:
        DC.B     'nan(17)',0                    ; no length byte
