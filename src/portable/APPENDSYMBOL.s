; APPENDSYMBOL.s
; Puts the text for one code of the format at the end of a text of FormatX2Str
; $01AEB0-$01B016
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. APPENDSYMBOL has faults.

;---------------------------------------------------------------------------------------------------
; APPENDSYMBOL                                                                              $01AEB0
;
; Puts the text for one code of the format at the end of a text of FormatX2Str. The caller gives the
; digits for this part of the format. It also gives the routine that writes a character. This is
; SENDCHAR, or SENDCHARREV for a text with the last character first.
;
; - a character that is no code: the character itself. There is no test for the end of the text here
; - a code for a digit: the next digit. If there is no more digit, tokZeroLead gives 0 and tokLeader
;   gives a space or another character of the NumberParts. tokNonLeader gives nothing
; - a sign or tokThousands: the character of the NumberParts
; - an exponent: EXPHANDLING
; - tokPercent and tokDecPoint: nothing. FormatX2Str writes them
;
; In:    24(SP).W  the code or character
;        20(SP).L  the digits, a string
;        16(SP).L  the text, a string with its maximum in the first byte
;        12(SP).L  SENDCHAR or SENDCHARREV
;        8(SP).L  0. A different value goes onto the stack as one more argument for that routine
;        4(SP).L  the frame of XFORMX2STR
; Out:   x2sDest, x2sDigit, x2sLast, x2sOmit, x2sTexts of XFORMX2STR
;        x2sResult of XFORMX2STR  an error, if the character has no space
;        The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:3816-3995
;---------------------------------------------------------------------------------------------------
APPENDSYMBOL:
        LINK.W    A6,#-6
        MOVEM.L   D5-D7/A2-A4,-(SP)
        MOVE.W    apsCode(A6),D6
        MOVE.L    apsDigits(A6),D5
        MOVEA.L   8(A6),A4                      ; A4 = the frame of XFORMX2STR
        MOVEQ     #0,D7                         ; D7 = the result, fFormatOK
        MOVE.L    x2sFormat(A4),-apsFormat(A6)
        MOVEA.L   x2sParts(A4),A3
        CMPI.W    #tokMaxSymbols+1,D6
        BLT.S     APPENDSYMBOL.doFormByte
        MOVEA.L   apsText(A6),A0
        MOVE.W    -x2sDest(A4),D0
        MOVE.B    D6,0(A0,D0.W)
        ADDQ.W    #1,-x2sDest(A4)
        ADDQ.W    #1,-x2sTexts(A4)
        BRA.W     mergeLead
APPENDSYMBOL.doFormByte:
        MOVE.W    D6,D0
        SUBQ.W    #tokLeader,D0
        BMI.W     mergeLead
        CMPI.W    #tokEMinus-tokLeader,D0
        BGT.W     mergeLead
        ADD.W     D0,D0
        MOVE.W    APPENDSYMBOL.jTab(PC,D0.W),D0
        JMP       0(PC,D0.W)
APPENDSYMBOL.jTab:
        DC.W      APPENDSYMBOL.leads-APPENDSYMBOL.jTab+2,APPENDSYMBOL.leads-APPENDSYMBOL.jTab+2,APPENDSYMBOL.leads-APPENDSYMBOL.jTab+2 ; tokLeader, tokNonLeader, tokZeroLead
        DC.W      mergeLead-APPENDSYMBOL.jTab+2,others_APPENDSYMBOL-APPENDSYMBOL.jTab+2,others_APPENDSYMBOL-APPENDSYMBOL.jTab+2 ; tokPercent, tokPlusSign, tokMinusSign
        DC.W      others_APPENDSYMBOL-APPENDSYMBOL.jTab+2,mergeLead-APPENDSYMBOL.jTab+2,mergeLead-APPENDSYMBOL.jTab+2 ; tokThousands, 11, tokSeparator
        DC.W      mergeLead-APPENDSYMBOL.jTab+2,mergeLead-APPENDSYMBOL.jTab+2,APPENDSYMBOL.ePlus-APPENDSYMBOL.jTab+2 ; tokEscape, tokDecPoint, tokEPlus
        DC.W      APPENDSYMBOL.eMinus-APPENDSYMBOL.jTab+2 ; tokEMinus
APPENDSYMBOL.ePlus:
        PEA       npPePlus(A3)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectExpHandling(A0),A0
        JSR       (A0)
        BRA.W     mergeLead
APPENDSYMBOL.eMinus:
        PEA       npPeMinusPlus(A3)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectExpHandling(A0),A0
        JSR       (A0)
        BRA.W     mergeLead
        ; A code for a digit. First look if there is one more digit.
APPENDSYMBOL.leads:
        MOVEA.L   D5,A0
        CLR.W     D0
        MOVE.B    (A0),D0
        CMP.W     -x2sDigit(A4),D0
        BLT.S     APPENDSYMBOL.noDigsLeft
        LEA       -x2sFlags(A4),A1
        BTST      #fIsAltNum,(A1)
        BEQ.S     APPENDSYMBOL.isRoman
        ; A digit that is not ASCII: from npAltNum.
        CLR.W     -(SP)
        MOVE.W    -x2sDigit(A4),D0
        CLR.W     D1
        MOVE.B    0(A0,D0.W),D1
        SUBI.W    #'0',D1
        ADD.W     D1,D1
        LEA       npAltNum+wcaData(A3),A0
        MOVE.W    0(A0,D1.W),-(SP)
        MOVE.L    apsText(A6),-(SP)
        PEA       -x2sDest(A4)
        LEA       apsSend(A6),A0
        MOVE.L    (A0)+,D0
        BEQ.S     APPENDSYMBOL.L181             ; always: the value is 0
        MOVE.L    D0,-(SP)
APPENDSYMBOL.L181:
        MOVEA.L   (A0),A0                       ; call the routine that sends the character
        JSR       (A0)
        MOVE.W    (SP)+,D7
        BRA.S     APPENDSYMBOL.mergeHadLead
APPENDSYMBOL.isRoman:
        MOVEA.L   apsText(A6),A0
        MOVE.W    -x2sDest(A4),D0
        MOVEA.L   D5,A1
        MOVE.W    -x2sDigit(A4),D1
        MOVE.B    0(A1,D1.W),0(A0,D0.W)
        ADDQ.W    #1,-x2sDest(A4)
APPENDSYMBOL.mergeHadLead:
        ADDQ.W    #1,-x2sDigit(A4)
        MOVE.W    -x2sDest(A4),-x2sLast(A4)
        BRA.S     mergeLead
APPENDSYMBOL.noDigsLeft:
        CMPI.W    #tokNonLeader,D6
        BNE.S     notNonLeader
        ; An optional digit: FormatX2Str removes all text after the last digit.
        MOVE.W    -x2sDest(A4),-x2sOmit(A4)
        BRA.S     mergeLead

;---------------------------------------------------------------------------------------------------
; DoDoSendChar                                                                              $01AFC6
;
; Puts the character of the NumberParts for a code at the end of the text, for APPENDSYMBOL.
;
; In:    D6.W  the code
;        A3    the NumberParts
;        A4    the frame of XFORMX2STR
;        A6    the frame of APPENDSYMBOL
; Out:   D7.W  fFormatOK or an error
; Uses:  D0-D2, D7, A0, A1
; Name:  Apple, ScriptMgrUtilNum.a:3951
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:3951-3966
;---------------------------------------------------------------------------------------------------
DoDoSendChar:
        MOVE.W    D6,D0
        ADD.W     D0,D0
        CLR.W     -(SP)
        MOVE.W    0(A3,D0.W),-(SP)              ; the entry with the number of the code
        MOVE.L    apsText(A6),-(SP)
        PEA       -x2sDest(A4)
        LEA       apsSend(A6),A0
        MOVE.L    (A0)+,D0
        BEQ.S     DoDoSendChar.skipIt           ; always: the value is 0
        MOVE.L    D0,-(SP)
DoDoSendChar.skipIt:
        MOVEA.L   (A0),A0                       ; call the routine that sends the character
        JSR       (A0)
        MOVE.W    (SP)+,D7
        RTS
notNonLeader:
        ; APPENDSYMBOL again. There is no digit for a tokLeader or tokZeroLead: its own character.
        JSR       DoDoSendChar(PC)
        MOVE.W    -x2sDest(A4),-x2sLast(A4)
        CLR.W     -x2sOmit(A4)
        BRA.S     mergeLead
        ; A tokPlusSign, tokMinusSign or tokThousands.
others_APPENDSYMBOL: JSR       DoDoSendChar(PC)
mergeLead:
        TST.W     D7
        BEQ.S     DoDoSendChar.noResChange
        MOVEA.L   8(A6),A0
        MOVE.W    D7,x2sResult(A0)
DoDoSendChar.noResChange:
        MOVEM.L   (SP)+,D5-D7/A2-A4
        MOVE.W    #$16,D0
        BRA.W     STDUNLINK
