; CHECKPARTSINTEGRITY.s
; Tests the NumberParts, the table of characters for number formats
; $019C9E-$019D4A
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CHECKPARTSINTEGRITY                                                                       $019C9E
;
; Tests the NumberParts, the table of characters for number formats. Str2Format does not work with a
; bad table. The rules are:
;
; - the version is 1, and there are 10 other digits
; - no character has two uses. A left and right quote can be the same character, and also the lead
;   placer and the leader
; - npPePlus and npPeMinus do not start with a character of the table (CHECKEXP). npPeMinusPlus has
;   no test
; - no character is a control character, because formString uses the codes below $20 for the parts
;
; In:    4(SP).L  the frame of XSTR2FORM
; Out:   8(SP).B  -1: the table is correct, 0: it is not. The routine removes the argument
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:604-707
;---------------------------------------------------------------------------------------------------
CHECKPARTSINTEGRITY:
        LINK.W    A6,#-6
        MOVEM.L   D5-D7/A4,-(SP)
        MOVEA.L   8(A6),A0
        MOVEA.L   s2fParts(A0),A4               ; A4 = the NumberParts
        ST        $C(A6)
        CMPI.W    #curNumberPartsVersion,(A4)
        BNE.W     CHECKPARTSINTEGRITY.ReturnBadParts
        ; Compare each character (D7) with all that come after it (D6). The first one is at offset
        ; 2, thus the offset is 2 times the number of the part.
        MOVEQ     #tokLeftQuote,D7
        BRA.S     CHECKPARTSINTEGRITY.endI
CHECKPARTSINTEGRITY.forI:
        MOVE.W    D7,D0                         ; the first of the 2 characters
        ADD.W     D0,D0
        MOVE.W    0(A4,D0.W),D5
        BEQ.S     CHECKPARTSINTEGRITY.contI     ; there is no such character
        MOVE.W    D7,D6
        ADDQ.W    #1,D6
        BRA.S     CHECKPARTSINTEGRITY.endJ
CHECKPARTSINTEGRITY.startJ:
        MOVE.W    D6,D0                         ; the second one
        ADD.W     D0,D0
        CMP.W     0(A4,D0.W),D5
        BNE.S     CHECKPARTSINTEGRITY.contJ     ; they are different
        CMPI.W    #tokLeadPlacer,D7
        SEQ       D0
        CMPI.W    #tokLeader,D6
        SEQ       D1
        AND.B     D1,D0
        CMPI.W    #tokLeftQuote,D7
        SEQ       D1
        CMPI.W    #tokRightQuote,D6
        SEQ       D2
        AND.B     D2,D1
        OR.B      D1,D0
        BEQ.S     CHECKPARTSINTEGRITY.ReturnBadParts ; not one of the two pairs that can be equal
CHECKPARTSINTEGRITY.contJ:
        ADDQ.W    #1,D6                         ; the next second character
CHECKPARTSINTEGRITY.endJ:
        CMPI.W    #tokMaxSymbols,D6
        BLE.S     CHECKPARTSINTEGRITY.startJ
CHECKPARTSINTEGRITY.contI:
        ADDQ.W    #1,D7                         ; the next first character
CHECKPARTSINTEGRITY.endI:
        CMPI.W    #tokMaxSymbols-1,D7
        BLE.S     CHECKPARTSINTEGRITY.forI
        PEA       npPePlus(A4)
        MOVE.L    A6,-(SP)
        JSR       CHECKEXP(PC)
        PEA       npPeMinus(A4)
        MOVE.L    A6,-(SP)
        JSR       CHECKEXP(PC)
        ; Look for control characters.
        LEA       2(A4),A0
        MOVE.W    #tokMaxSymbols,D7
CHECKPARTSINTEGRITY.ccLoop:
        SUBQ.W    #1,D7                         ; the next character
        BLT.S     CHECKPARTSINTEGRITY.ccEnd
        MOVE.W    (A0)+,D0
        BEQ.S     CHECKPARTSINTEGRITY.ccLoop    ; there is no such character
        CMPI.B    #tokMaxSymbols+1,D0
        BCC.S     CHECKPARTSINTEGRITY.ccLoop
        BRA.S     CHECKPARTSINTEGRITY.ReturnBadParts
CHECKPARTSINTEGRITY.ccEnd:
        CMPI.W    #9,npAltNum(A4)               ; the index of the last digit is 9
        BEQ.S     CHECKPARTSINTEGRITY.ccRealEnd
CHECKPARTSINTEGRITY.ReturnBadParts:
        SF        $C(A6)
CHECKPARTSINTEGRITY.ccRealEnd:
        MOVEM.L   (SP)+,D5-D7/A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
