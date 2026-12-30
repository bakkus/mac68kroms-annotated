; ISSUBSTRING.s
; Compares the text of Str2Format with the text of an exponent, after the first character
; $019D4A-$019DC0
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ISSUBSTRING                                                                               $019D4A
;
; Compares the text of Str2Format with the text of an exponent, after the first character. XSTR2FORM
; compares the first one. If they are equal, the index of the text goes to the end of the exponent.
; Uppercase and lowercase characters are different here, but not in the first one.
;
; In:    4(SP).L  the frame of MAKEEXP
; Out:   8(SP).B  -1 if the text has the exponent, 0 if not. The routine removes the argument
;        s2fInIdx of XSTR2FORM  the character after the exponent, only for the result -1
;        s2fChar of XSTR2FORM   the character of the last comparison
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:728-822
;---------------------------------------------------------------------------------------------------
ISSUBSTRING:
        LINK.W    A6,#-6
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A3                      ; A3 = the frame of MAKEEXP
        MOVEA.L   mxFrame(A3),A4                ; A4 = the frame of XSTR2FORM
        MOVEQ     #1,D7                         ; D7 = index in the exponent, from 0
        MOVE.W    -s2fInIdx(A4),-6(A6)          ; an index of its own, for the case that the text is different
        SF        $C(A6)
        MOVEA.L   mxText(A3),A0
        BRA.S     ISSUBSTRING.LoopTest
ISSUBSTRING.loop:
        MOVEA.L   s2fIn(A4),A0
        CLR.W     D0
        MOVE.B    (A0),D0
        CMP.W     -6(A6),D0
        BLT.S     ISSUBSTRING.out               ; the text is too short
        CLR.W     -(SP)
        PEA       -6(A6)
        MOVE.L    A4,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectRetrieveChar(A0),A0
        JSR       (A0)
        MOVE.W    (SP)+,-s2fChar(A4)
        MOVEA.L   mxText(A3),A0
        MOVE.W    D7,D0
        ADD.W     D0,D0
        MOVE.W    -s2fChar(A4),D1
        CMP.W     wcaData(A0,D0.W),D1
        BNE.S     ISSUBSTRING.out
        ADDQ.W    #1,D7
        MOVEA.L   mxText(A3),A0
ISSUBSTRING.LoopTest:
        CMP.W     (A0),D7                       ; the index of the last character
        BLE.S     ISSUBSTRING.loop
        MOVE.W    -6(A6),-s2fInIdx(A4)
        ST        $C(A6)
ISSUBSTRING.out:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
