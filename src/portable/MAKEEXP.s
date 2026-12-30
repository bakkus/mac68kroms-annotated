; MAKEEXP.s
; Puts an exponent into the format, if the text of Str2Format has one at this position
; $019DC0-$019E3A
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MAKEEXP                                                                                   $019DC0
;
; Puts an exponent into the format, if the text of Str2Format has one at this position. The full
; text of the exponent becomes one code in formString. Each format can have one exponent.
;
; In:    12(SP).L  the text of the exponent, a WideCharArr of the NumberParts
;        10(SP).W  the number of its flag: fIsEPlus or fIsEMinus
;        8(SP).W  its code for formString: tokEPlus or tokEMinus
;        4(SP).L  the frame of XSTR2FORM
; Out:   16(SP).B  -1 if the exponent is there, also if it is one too many. 0 if not
;        The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:830-891
;---------------------------------------------------------------------------------------------------
MAKEEXP:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   mxFrame(A6),A4                ; A4 = the frame of XSTR2FORM
        MOVEA.L   s2fOut(A4),A3                 ; A3 = the NumFormatString
        SF        mxResult(A6)
        CLR.W     -(SP)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectIsSubstring(A0),A0
        JSR       (A0)
        MOVE.B    (SP)+,D0
        BEQ.S     MAKEEXP.out                   ; no exponent here
        MOVE.W    -s2fFlags(A4),D0
        ANDI.L    #fEMEP,D0
        BEQ.S     MAKEEXP.noDupExp
        MOVE.W    #fExtraExp,s2fResult(A4)
        BRA.S     MAKEEXP.flagOut
MAKEEXP.noDupExp:
        BTST      #fIsDecimal,-s2fFlags(A4)
        BNE.S     MAKEEXP.contDec
        MOVE.B    -s2fForm(A4),D0
        EXT.W     D0
        ADD.W     D0,D0
        MOVE.W    -s2fOutIdx(A4),decLocs(A3,D0.W) ; no decimal character: use the position of the exponent
MAKEEXP.contDec:
        MOVE.W    mxFlag(A6),D0                 ; the format has a decimal character
        MOVE.W    D0,D1
        ASR.W     #3,D0                         ; the byte with this flag
        BSET      D1,-s2fFlags(A4,D0.W)
        MOVE.W    -s2fOutIdx(A4),D0
        MOVE.B    mxCode+1(A6),formString(A3,D0.W)
        ADDQ.W    #1,-s2fOutIdx(A4)
MAKEEXP.flagOut:
        ST        mxResult(A6)                  ; found
MAKEEXP.out:
        MOVEM.L   (SP)+,A3-A4
        MOVE.W    #$C,D0
        BRA.W     STDUNLINK
