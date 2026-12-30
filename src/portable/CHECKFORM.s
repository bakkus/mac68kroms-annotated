; CHECKFORM.s
; Changes one of the 3 formats into text, for Format2Str
; $01A3FC-$01A4D8
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. CHECKFORM has a fault.

;---------------------------------------------------------------------------------------------------
; CHECKFORM                                                                                 $01A3FC
;
; Changes one of the 3 formats into text, for Format2Str. If the record does not have the format,
; the string does not change.
;
; Text with 2-byte characters does not come back correctly. The test for the first byte of such a
; character examines the byte after it. The high byte of D5 also stays for the next characters.
; _ScriptUtil changes A0, thus the second byte of the character does not come from the text.
;
; In:    8(SP).B  the format: fPositive, fNegative or fZero
;        4(SP).L  the frame of XFORM2STR
; Out:   f2sPos of XFORM2STR  the start and the length of the format in the string
;        The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:1754-1920
;---------------------------------------------------------------------------------------------------
CHECKFORM:
        LINK.W    A6,#-6
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.B    $C(A6),D7
        MOVEA.L   8(A6),A4                      ; A4 = the frame of XFORM2STR
        MOVEA.L   f2sFormat(A4),A3              ; A3 = the record
        MOVEA.L   f2sParts(A4),A0
        MOVE.L    A0,-ckfParts(A6)
        CLR.W     D5
        MOVE.B    D7,D3
        EXT.W     D3
        ADD.W     D3,D3                         ; D3 = offset of the format in startLocs
        MOVE.B    D7,D0
        JSR       NEXTFORMATCLASS(PC)
        ADD.W     D0,D0
        MOVE.W    startLocs(A3,D0.W),D2         ; the start of the next format
        SUBQ.W    #1,D2
        MOVE.W    D2,-ckfLast(A6)
        MOVEQ     #1,D6                         ; the first format starts at 1. Its field in startLocs has the end of the last format
        TST.W     D7
        BEQ.S     CHECKFORM.SkipFirst
        MOVE.W    startLocs(A3,D3.W),D6
        CMP.W     D6,D2
        BLT.S     CHECKFORM.checkOut            ; no such format
        MOVE.W    #tokSeparator*2,D0
        BSR.S     SendItem
        MOVEA.L   f2sPos(A4),A0
        MOVE.B    D7,D0
        EXT.W     D0
        ASL.W     #2,D0                         ; 2 words for each format
        MOVE.W    -f2sIdx(A4),0(A0,D0.W)        ; the start
CHECKFORM.SkipFirst:
        BRA.S     CHECKFORM.loopTest
CHECKFORM.checkLoop:
        CLR.W     D1
        LEA       formString(A3,D6.W),A0
        MOVE.B    (A0)+,D5
        CLR.W     -(SP)
        MOVE.L    A0,-(SP)                      ; the byte after the one that is in D5
        CLR.W     -(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        TST.W     (SP)+
        BEQ.S     CHECKFORM.GotChar
        ASL.W     #8,D5
        MOVE.B    (A0),D5
        ADDQ.W    #1,D6
CHECKFORM.GotChar:
        MOVE.W    D5,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       TRANSLATETOTEXT(PC)
        ADDQ.W    #1,D6
CHECKFORM.loopTest:
        CMP.W     -ckfLast(A6),D6
        BLE.S     CHECKFORM.checkLoop
        TST.B     -f2sLiteral(A4)
        BEQ.S     CHECKFORM.NoLiteral
        SF        -f2sLiteral(A4)
        MOVE.W    #tokRightQuote*2,D0
        BSR.S     SendItem
CHECKFORM.NoLiteral:
        MOVEA.L   f2sPos(A4),A0
        MOVE.B    D7,D0
        EXT.W     D0
        ASL.W     #2,D0
        MOVE.W    -f2sIdx(A4),D1
        SUB.W     0(A0,D0.W),D1
        MOVE.W    D1,2(A0,D0.W)                 ; the length
CHECKFORM.checkOut:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVE.W    #6,D0
        BRA.W     STDUNLINK

;---------------------------------------------------------------------------------------------------
; SendItem                                                                                  $01A4BC
;
; Puts one character of the NumberParts at the end of the string of Format2Str, for CHECKFORM.
;
; In:    D0.W  offset of the character in the NumberParts
;        A4    the frame of XFORM2STR
;        A6    the frame of CHECKFORM
; Out:   none
; Uses:  D0-D2, A0, A1
; Name:  Apple, ScriptMgrUtilNum.a:1913
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:1913-1923
;---------------------------------------------------------------------------------------------------
SendItem:
        CLR.W     -(SP)
        MOVEA.L   -ckfParts(A6),A0
        MOVE.W    0(A0,D0.W),-(SP)
        MOVE.L    f2sOut(A4),-(SP)
        PEA       -f2sIdx(A4)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
        RTS
