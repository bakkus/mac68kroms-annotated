; CHECKFORDIGITS.s
; Looks for a digit in the text of FormatStr2X, and puts it into s2xReal as an ASCII digit
; $01A644-$01A6EE
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CHECKFORDIGITS                                                                            $01A644
;
; Looks for a digit in the text of FormatStr2X, and puts it into s2xReal as an ASCII digit. If the
; format permits other digits, it also compares the character with the 10 digits of npAltNum.
;
; In:    4(SP).L  the frame of XFORMSTR2X
; Out:   8(SP).B  0: no digit, $FF: the digit 0, $7F: the digits 1 to 9. A mask of $80 thus
;                 accepts only the digit 0. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2351-2478
;---------------------------------------------------------------------------------------------------
CHECKFORDIGITS:
        LINK.W    A6,#-$E
        MOVEM.L   D5-D7/A2-A4,-(SP)
        MOVEA.L   8(A6),A4                      ; A4 = the frame of XFORMSTR2X
        SF        D5                            ; D5 = the result
        MOVEA.L   s2xFormat(A4),A1
        MOVEA.L   s2xParts(A4),A3
        LEA       -s2xReal(A4),A2
        ADDA.W    -s2xRealIdx(A4),A2            ; A2 = position for the digit
        MOVEA.L   s2xText(A4),A0
        MOVE.W    -s2xTextIdx(A4),D0
        MOVE.B    0(A0,D0.W),D1
        CMPI.B    #'0',D1
        BLT.S     CHECKFORDIGITS.noDigit
        CMPI.B    #'9',D1
        BGT.S     CHECKFORDIGITS.noDigit
        MOVE.B    D1,(A2)
        ADDQ.W    #1,-s2xRealIdx(A4)
        ADDQ.W    #1,-s2xTextIdx(A4)
        ST        D5
        CMPI.B    #'0',D1
        BEQ.S     CHECKFORDIGITS.doneRealZeroTest
        MOVE.B    #$7F,D5
CHECKFORDIGITS.doneRealZeroTest:
        BRA.S     CHECKFORDIGITS.out
CHECKFORDIGITS.noDigit:
        MOVE.B    -s2xForm(A4),D0
        EXT.W     D0
        ADD.W     D0,D0
        BTST      #fIsAltNum,nfFlags(A1,D0.W)
        BEQ.S     CHECKFORDIGITS.out
        SF        D6                            ; no effect: the loop writes D6 before a test
        MOVE.W    #9,D7
        LEA       npAltNum+wcaData(A3),A3
        MOVEA.L   IntlSpec,A1
        MOVEA.L   sVectMatchingSubstring(A1),A1
CHECKFORDIGITS.altLoop:
        CLR.W     -(SP)                         ; the next digit
        MOVE.W    (A3)+,-(SP)
        PEA       -s2xTextIdx(A4)
        CLR.W     -(SP)                         ; uppercase and lowercase are different
        MOVE.L    A4,-(SP)
        JSR       (A1)
        MOVE.B    (SP)+,D6
        DBNE      D7,CHECKFORDIGITS.altLoop
        BEQ.S     CHECKFORDIGITS.out            ; none of the 10 digits
        MOVEQ     #'9',D0
        SUB.B     D7,D0                         ; D7 = 9 for the first digit
        MOVE.B    D0,(A2)
        ADDQ.W    #1,-s2xRealIdx(A4)
        ST        D5
        CMPI.B    #'0',D0
        BEQ.S     CHECKFORDIGITS.out
        MOVE.B    #$7F,D5
CHECKFORDIGITS.out:
        MOVE.B    D5,$C(A6)
        MOVEM.L   (SP)+,D5-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
