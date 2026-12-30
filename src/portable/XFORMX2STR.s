; XFORMX2STR.s
; FormatX2Str: makes the text of a number with a NumFormatString of Str2Format, for example
; '(1,234.50)'
; $01B016-$01B404
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; XFORMX2STR                                                                                $01B016
;
; FormatX2Str: makes the text of a number with a NumFormatString of Str2Format, for example
; '(1,234.50)'.
;
; 1. Select the format: positive, negative or for zero. If the record does not have it, use the
;    positive format, with a tokMinusSign before a negative number.
; 2. If the format has a tokPercent, multiply the number by 100.
; 3. CONVERTTOSTRING makes the digits: before and after the decimal character, and of the exponent.
; 4. Make 3 texts, one code after the other, with APPENDSYMBOL. The first goes from the decimal
;    character back to the start of the format. The second goes on to the exponent, and the third
;    has the digits of the exponent, from the last one back.
; 5. Put the 3 texts together, and a tokPercent at the end.
;
; An optional digit (tokNonLeader) without a digit of the number gives no text. The routine also
; removes the text between it and the last digit, such as a tokThousands. After the decimal
; character, zeros at the end are also optional for tokNonLeader, but the first digit there always
; stays.
;
; The string of the caller does not change if the number is a NaN, infinity or too large for the
; format, or if there is no format. The test does not find a number for which SANE gives only '?'
; (CONVERTTOSTRING): the string then has a '?' and the result is fFormatOK.
;
; FUNCTION FormatX2Str(x: Extended80; myCanonical: NumFormatString; partsTable: NumberParts; VAR
; outString: Str255): FormatStatus
;
; In:    20(SP).L  address of the number, 10 bytes
;        16(SP).L  the NumFormatString
;        12(SP).L  the NumberParts. The routine does not test them
;        8(SP).L  space for the string, 256 bytes
;        4(SP).L  the selector
; Out:   24(SP).W  fFormatOK, fFormStrIsNAN, fEmptyFormatString, or fFormatOverflow (infinity, the
;                  number has more digits than the format, or a text has 48 characters and is full)
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:4010-4495
; Doc:   Inside Macintosh: Text, chapter 5, ExtendedToString (the same routine)
;---------------------------------------------------------------------------------------------------
XFORMX2STR:
        LINK.W    A6,#-$15C
        MOVEM.L   D4-D7/A2-A5,-(SP)
        MOVEA.L   x2sNumber(A6),A0
        LEA       -x2sDest(A6),A5               ; A5 = address of the index in the text
        LEA       -x2sCopy(A6),A1               ; A1 = a copy of the number, because its sign changes
        MOVEA.L   A1,A2
        MOVE.L    (A0)+,(A2)+
        MOVE.L    (A0)+,(A2)+
        MOVE.W    (A0),(A2)
        MOVEQ     #0,D5                         ; D5 = the result, fFormatOK
        CLR.W     x2sResult(A6)
        MOVEA.L   x2sFormat(A6),A4              ; A4 = the NumFormatString
        TST.B     formString(A4)
        BEQ.W     XFORMX2STR.emptyFormatString
        MOVEA.L   x2sParts(A6),A3               ; A3 = the NumberParts
        SF        D4                            ; D4 = -1 if the number has more digits than the format
        ST        -x2sMantissa(A6)
        SF        -x2sMinus(A6)
        MOVE.W    #50-1,D0                      ; the maximum for SENDCHAR
        MOVE.B    D0,-x2sPreText(A6)
        MOVE.B    D0,-x2sPostText(A6)
        MOVE.B    D0,-x2sExpText(A6)
        BSR.W     GETSANECLASS
        CMPI.W    #-4,D0                        ; negative zero
        BEQ.S     XFORMX2STR.isZero
        CMPI.W    #2,D0                         ; a quiet NaN
        BEQ.W     XFORMX2STR.returnNAN
        CMPI.W    #-2,D0
        BEQ.W     XFORMX2STR.returnNAN
        CMPI.W    #1,D0                         ; a signaling NaN
        BEQ.W     XFORMX2STR.returnNAN
        CMPI.W    #-1,D0
        BEQ.W     XFORMX2STR.returnNAN
        CMPI.W    #3,D0                         ; infinity
        BEQ.W     XFORMX2STR.returnOverflow
        CMPI.W    #-3,D0
        BEQ.W     XFORMX2STR.returnOverflow
        BTST      #fExists,nfFlags(A4)
        BEQ.W     XFORMX2STR.emptyFormatString
        TST.B     (A1)                          ; the sign bit
        BPL.S     XFORMX2STR.noNeg
        MOVEQ     #fNegative,D6                 ; D6 = the format
        EORI.B    #$80,(A1)                     ; make the number positive
        BRA.S     XFORMX2STR.endXTest
        ; Z is from the test of the first byte. The byte is also 0 for a number below 2 to the
        ; power -16127, thus such a number has the format for zero.
XFORMX2STR.noNeg:
        BNE.S     XFORMX2STR.isPos
XFORMX2STR.isZero:
        MOVEQ     #fZero,D6
        BRA.S     XFORMX2STR.endXTest
XFORMX2STR.isPos:
        MOVEQ     #fPositive,D6
XFORMX2STR.endXTest:
        MOVE.W    D6,D0                         ; D6 = the format
        ADD.W     D0,D0
        BTST      #fExists,nfFlags(A4,D0.W)
        BNE.S     XFORMX2STR.doneFormat
        CMPI.B    #fNegative,D6
        SEQ       -x2sMinus(A6)
        MOVEQ     #fPositive,D6
XFORMX2STR.doneFormat:
        MOVE.W    D6,D0
        ADD.W     D0,D0
        LEA       -x2sFlags(A6),A2              ; A2 = address of the flags
        LEA       nfFlags(A4,D0.W),A0
        MOVE.W    (A0),(A2)
        BTST      #fIsPercent,(A2)
        BEQ.S     XFORMX2STR.donePercent
        PEA       XFORMX2STR.c100(PC)
        MOVE.L    A1,-(SP)
        MOVE.W    #FFEXT+FOMUL,-(SP)
        _FP68K
XFORMX2STR.donePercent:
        PEA       -x2sCopy(A6)
        MOVEQ     #0,D0
        MOVE.W    (A2),D0
        ANDI.L    #fEMEP,D0
        SNE       D0                            ; -1: the format has an exponent
        MOVE.B    D0,-(SP)
        MOVE.W    D6,D0
        ADD.W     D0,D0
        MOVE.W    preDig(A4,D0.W),-(SP)
        MOVE.W    postDig(A4,D0.W),-(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectConvertToString(A0),A0
        JSR       (A0)
        MOVE.W    #1,(A5)                       ; x2sDest
        MOVE.W    #1,-x2sDigit(A6)
        MOVE.W    #1,-x2sTexts(A6)
        MOVE.W    D6,D0
        ADD.W     D0,D0
        MOVE.W    decLocs(A4,D0.W),D7
        SUBQ.W    #1,D7                         ; D7 = index of the code before the decimal character
        CMPI.B    #fPositive,D6
        BNE.S     XFORMX2STR.notPositive
        MOVE.W    #1,-x2sStart(A6)
        BRA.S     XFORMX2STR.mergeFormStart
XFORMX2STR.notPositive:
        MOVE.W    startLocs(A4,D0.W),-x2sStart(A6)
        ; Text 1: the decimal character, then the codes before it, from right to left.
XFORMX2STR.mergeFormStart:
        BTST      #fIsDecimal,(A2)
        BEQ.S     XFORMX2STR.endDecPoint
        CLR.W     -(SP)
        MOVE.W    tokDecPoint*2(A3),-(SP)
        PEA       -x2sPreText(A6)
        MOVE.L    A5,-(SP)
        JSR       SENDCHARREV(PC)
        MOVE.W    (SP)+,D5
XFORMX2STR.endDecPoint:
        CLR.W     -x2sOmit(A6)
        MOVE.W    (A5),-x2sLast(A6)
        MOVE.L    A2,-(SP)                      ; keep the address of the flags
        MOVEA.L   IntlSpec,A2
        MOVEA.L   sVectAppendSymbol(A2),A2
XFORMX2STR.preDecLoop:
        CMP.W     -x2sStart(A6),D7
        BLT.S     XFORMX2STR.endPreDecLoop
        CLR.W     D1
        MOVE.B    formString(A4,D7.W),D1
        MOVE.W    D1,-(SP)
        PEA       -x2sPre(A6)
        PEA       -x2sPreText(A6)
        PEA       SENDCHARREV(PC)
        CLR.L     -(SP)
        MOVE.L    A6,-(SP)
        JSR       (A2)
        TST.W     -x2sOmit(A6)
        BEQ.S     XFORMX2STR.mergePenTest
        MOVE.W    -x2sLast(A6),(A5)             ; no digit for a tokNonLeader: go back to the last digit
        CLR.W     -x2sOmit(A6)
XFORMX2STR.mergePenTest:
        SUBQ.W    #1,D7                         ; the code before this one
        BRA.S     XFORMX2STR.preDecLoop
XFORMX2STR.endPreDecLoop:
        MOVEA.L   (SP)+,A2
        CLR.W     D0
        MOVE.B    -x2sPre(A6),D0
        CMP.W     -x2sDigit(A6),D0
        BLT.S     XFORMX2STR.mergeDigCheck      ; no more digits
        MOVE.W    -x2sDest(A6),D0
        CMP.W     -x2sTexts(A6),D0
        BEQ.S     XFORMX2STR.mergeDigCheck      ; the format has only text: this is correct for each number
        ST        D4
        MOVE.W    #fFormatOverflow,x2sResult(A6)
XFORMX2STR.mergeDigCheck:
        MOVE.W    (A5),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,-x2sPreText(A6)
        MOVE.B    D4,D0
        BNE.W     XFORMX2STR.pastExponent
        ; Text 2: the codes after the decimal character, to the exponent or the end of the format.
        MOVE.B    D6,D0
        EXT.W     D0
        ADD.W     D0,D0
        MOVE.W    decLocs(A4,D0.W),D7
        BTST      #fIsDecimal,(A2)
        BEQ.S     XFORMX2STR.mergeDecPoint
        ADDQ.W    #1,D7                         ; after the decimal character
XFORMX2STR.mergeDecPoint:
        MOVE.W    #1,(A5)
        MOVE.W    #1,-x2sDigit(A6)
        CLR.W     -x2sCut(A6)
        MOVE.L    A2,-(SP)
        MOVEA.L   IntlSpec,A2
        MOVEA.L   sVectAppendSymbol(A2),A2
XFORMX2STR.postDecWhile:
        MOVE.B    D6,D0
        JSR       NEXTFORMATCLASS(PC)
        ADD.W     D0,D0
        CMP.W     startLocs(A4,D0.W),D7
        SLT       D0
        AND.B     -x2sMantissa(A6),D0           ; EXPHANDLING makes this 0
        BEQ.S     XFORMX2STR.endPosDecWhile
        MOVE.W    (A5),-x2sHold(A6)
        CLR.W     D1
        MOVE.B    formString(A4,D7.W),D1
        MOVE.W    D1,-x2sCode(A6)
        MOVE.W    D1,-(SP)
        PEA       -x2sPost(A6)
        PEA       -x2sPostText(A6)
        PEA       SENDCHAR(PC)
        CLR.L     -(SP)
        MOVE.L    A6,-(SP)
        JSR       (A2)
        ; If the number has no more digits that are not 0, the text from here to the end is
        ; optional. A tokLeader or tokZeroLead makes all text before it necessary. At a
        ; tokNonLeader, the routine removes the optional text.
        MOVE.W    -x2sLastSig(A6),D0
        CMP.W     -x2sDigit(A6),D0
        BGE.S     XFORMX2STR.mergeAfterCut      ; there are more digits
        MOVE.W    -x2sCode(A6),D1
        CMPI.B    #tokLeader,D1
        BEQ.S     XFORMX2STR.noCutting
        CMPI.B    #tokZeroLead,D1
        BNE.S     XFORMX2STR.maybeCut
XFORMX2STR.noCutting:
        CLR.W     -x2sCut(A6)
        BRA.S     XFORMX2STR.mergeAfterCut
XFORMX2STR.maybeCut:
        CMPI.B    #tokNonLeader,D1
        BNE.S     XFORMX2STR.setUpHold
        ADDQ.W    #1,D0
        CMP.W     -x2sDigit(A6),D0
        BGE.S     XFORMX2STR.mergeAfterCut      ; it has written the last digit that is not 0
        MOVE.W    -x2sCut(A6),D1
        BNE.S     XFORMX2STR.mergeSetSC
        MOVE.W    -x2sHold(A6),D1
        MOVE.W    D1,-x2sCut(A6)
XFORMX2STR.mergeSetSC:
        MOVE.W    D1,(A5)                       ; go back in the text
        BRA.S     XFORMX2STR.mergeAfterCut
XFORMX2STR.setUpHold:
        TST.W     -x2sCut(A6)
        BNE.S     XFORMX2STR.mergeAfterCut
        MOVE.W    -x2sHold(A6),-x2sCut(A6)      ; the optional text can start here
XFORMX2STR.mergeAfterCut:
        ADDQ.W    #1,D7                         ; the next code of the format
        BRA.W     XFORMX2STR.postDecWhile
XFORMX2STR.endPosDecWhile:
        MOVEA.L   (SP)+,A2
        MOVE.W    (A5),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,-x2sPostText(A6)
        ; Text 3: the codes after the exponent, from the end of the format back.
        MOVE.W    D7,-x2sExpPos(A6)
        MOVE.B    D6,D0
        JSR       NEXTFORMATCLASS(PC)
        ADD.W     D0,D0
        MOVE.W    startLocs(A4,D0.W),D7
        SUBQ.W    #1,D7
        MOVE.W    #1,(A5)
        MOVE.W    #1,-x2sDigit(A6)
        CLR.W     -x2sOmit(A6)
        CLR.W     -x2sLast(A6)                  ; 0 is before the start of the text. The first digit sets it
        MOVE.B    -x2sMantissa(A6),D0
        BEQ.S     XFORMX2STR.doExponent
        CLR.B     -x2sExpText(A6)               ; no exponent
        BRA.S     XFORMX2STR.pastExponent
XFORMX2STR.doExponent:
        MOVE.L    A2,-(SP)
        MOVEA.L   IntlSpec,A2
        MOVEA.L   sVectAppendSymbol(A2),A2
XFORMX2STR.expWhile:
        CMP.W     -x2sExpPos(A6),D7
        BLT.S     XFORMX2STR.pastExpWhile
        CLR.W     D1
        MOVE.B    formString(A4,D7.W),D1
        MOVE.W    D1,-(SP)
        PEA       -x2sExp(A6)
        PEA       -x2sExpText(A6)
        PEA       SENDCHARREV(PC)
        CLR.L     -(SP)
        MOVE.L    A6,-(SP)
        JSR       (A2)
        TST.W     -x2sOmit(A6)
        BEQ.S     XFORMX2STR.noSnipExp
        MOVE.W    -x2sLast(A6),(A5)
        CLR.W     -x2sOmit(A6)
XFORMX2STR.noSnipExp:
        SUBQ.W    #1,D7                         ; the code before this one
        BRA.S     XFORMX2STR.expWhile
XFORMX2STR.pastExpWhile:
        MOVEA.L   (SP)+,A2
        MOVE.W    (A5),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,-x2sExpText(A6)
        CLR.W     D0
        MOVE.B    -x2sExp(A6),D0
        CMP.W     -x2sDigit(A6),D0
        BLT.S     XFORMX2STR.pastExponent
        ST        D4                            ; the exponent has more digits than the format
XFORMX2STR.pastExponent:
        MOVE.B    D4,D0
        BEQ.S     XFORMX2STR.noSizeProblem
        MOVE.W    #fFormatOverflow,x2sResult(A6)
        BRA.W     XFORMX2STR.outTheDoor
        ; Put the texts together in the string of the caller. There is no test for its length.
XFORMX2STR.noSizeProblem:
        MOVEA.L   x2sOut(A6),A0
        MOVE.B    #$FF,(A0)                     ; the maximum for SENDCHAR
        MOVE.W    #1,(A5)
        MOVE.B    -x2sMinus(A6),D0
        BEQ.S     XFORMX2STR.pastNegSign
        CLR.W     -(SP)
        MOVE.W    tokMinusSign*2(A3),-(SP)
        MOVE.L    x2sOut(A6),-(SP)
        MOVE.L    A5,-(SP)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,D5
        ; Text 1, with its last character first.
XFORMX2STR.pastNegSign:
        CLR.W     D0
        MOVE.B    -x2sPreText(A6),D0
        MOVE.W    D0,D7
        BRA.S     XFORMX2STR.test1
XFORMX2STR.L228:
        MOVEA.L   x2sOut(A6),A0                 ; a byte of text 1
        MOVE.W    (A5),D0
        LEA       -x2sPreText(A6),A1
        MOVE.B    0(A1,D7.W),0(A0,D0.W)
        ADDQ.W    #1,(A5)
        SUBQ.W    #1,D7
XFORMX2STR.test1:
        CMPI.W    #1,D7
        BGE.S     XFORMX2STR.L228
        ; Text 2.
        CLR.W     D0
        MOVE.B    -x2sPostText(A6),D0
        MOVE.W    D0,-x2sPostLen(A6)
        MOVEQ     #1,D7
        BRA.S     XFORMX2STR.test2
XFORMX2STR.L231:
        MOVEA.L   x2sOut(A6),A0                 ; a byte of text 2
        MOVE.W    (A5),D0
        LEA       -x2sPostText(A6),A1
        MOVE.B    0(A1,D7.W),0(A0,D0.W)
        ADDQ.W    #1,(A5)
        ADDQ.W    #1,D7
XFORMX2STR.test2:
        CMP.W     -x2sPostLen(A6),D7
        BLE.S     XFORMX2STR.L231
        ; Text 3, with its last character first.
        CLR.W     D0
        MOVE.B    -x2sExpText(A6),D0
        MOVE.W    D0,D7
        BRA.S     XFORMX2STR.test3
XFORMX2STR.L233:
        MOVEA.L   x2sOut(A6),A0                 ; a byte of text 3
        MOVE.W    (A5),D0
        LEA       -x2sExpText(A6),A1
        MOVE.B    0(A1,D7.W),0(A0,D0.W)
        ADDQ.W    #1,(A5)
        SUBQ.W    #1,D7
XFORMX2STR.test3:
        TST.W     D7
        BGT.S     XFORMX2STR.L233
        ; The tokPercent goes to the end of the string, also if the format has text after it.
        BTST      #fIsPercent,(A2)
        BEQ.S     XFORMX2STR.afterPercent
        CLR.W     -(SP)
        MOVE.W    tokPercent*2(A3),-(SP)
        MOVE.L    x2sOut(A6),-(SP)
        MOVE.L    A5,-(SP)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,D5
XFORMX2STR.afterPercent:
        MOVEA.L   x2sOut(A6),A0                 ; write the length of the string
        MOVE.W    (A5),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,(A0)
        BRA.S     XFORMX2STR.outTheDoor
XFORMX2STR.returnNAN:
        MOVE.W    #fFormStrIsNAN,D5
        BRA.S     XFORMX2STR.outTheDoor
XFORMX2STR.returnOverflow:
        MOVE.W    #fFormatOverflow,D5
        BRA.S     XFORMX2STR.outTheDoor
XFORMX2STR.emptyFormatString:
        MOVE.W    #fEmptyFormatString,D5
XFORMX2STR.outTheDoor:
        TST.W     D5
        BEQ.S     XFORMX2STR.afterRes
        MOVE.W    D5,x2sResult(A6)
XFORMX2STR.afterRes:
        MOVEM.L   (SP)+,D4-D7/A2-A5
        MOVE.W    #$14,D0                       ; the arguments and the selector
        BRA.W     STDUNLINK
XFORMX2STR.c100:
        DC.W      $4005,$C800,$0000,$0000,$0000 ; 100 as an 80-bit number
