; CHECKEXP.s
; Makes sure that the text of an exponent does not start with a character that has a different use
; in the NumberParts
; $019C5E-$019C9E
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CHECKEXP                                                                                  $019C5E
;
; Makes sure that the text of an exponent does not start with a character that has a different use
; in the NumberParts.
;
; In:    8(SP).L  the text of the exponent, a WideCharArr
;        4(SP).L  the frame of CHECKPARTSINTEGRITY
; Out:   the result of CHECKPARTSINTEGRITY is 0 if there is such a character
; Uses:  D0, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:536-590
;---------------------------------------------------------------------------------------------------
CHECKEXP:
        LINK.W    A6,#-4
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   8(A6),A2                      ; A2 = the frame of CHECKPARTSINTEGRITY
        MOVEA.L   8(A2),A3                      ; A3 = the frame of XSTR2FORM
        MOVEA.L   s2fParts(A3),A4
        ADDQ.W    #2,A4                         ; the first character, tokLeftQuote
        MOVEA.L   $C(A6),A0
        TST.W     (A0)                          ; the word before the text is the index of its last character, not the number of characters
        BLT.S     CHECKEXP.out                  ; no text
        MOVE.W    wcaData(A0),D6
        BEQ.S     CHECKEXP.out
        MOVE.W    #tokMaxSymbols-1,D7
CHECKEXP.expLoop:
        CMP.W     (A4)+,D6                      ; each symbol
        DBEQ      D7,CHECKEXP.expLoop
        BNE.S     CHECKEXP.out
        CLR.B     $C(A2)                        ; the result
CHECKEXP.out:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        MOVE.W    #8,D0
        BRA.W     STDUNLINK
