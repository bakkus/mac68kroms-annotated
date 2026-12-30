; TRANSLATETOTEXT.s
; Changes one code of a format into text and puts this at the end of the string of Format2Str
; $01A2A6-$01A3FC
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. TRANSLATETOTEXT has faults.

;---------------------------------------------------------------------------------------------------
; TRANSLATETOTEXT                                                                           $01A2A6
;
; Changes one code of a format into text and puts this at the end of the string of Format2Str. A
; code below $20 is a part from the NumberParts. Other codes are text, which goes between
; tokLeftQuote and tokRightQuote.
;
; There are 3 faults here. Before a part that comes after text, the routine puts a tokLeftQuote
; where a tokRightQuote is correct. The effect is only visible if the 2 characters are different. It
; also does not test if the string is full: it can write more than 255 characters. The comparison
; with $20 has a sign: a 2-byte character from $8000 is less, and does not go to the text.
;
; In:    8(SP).W  the code, or a character of 1 or 2 bytes
;        4(SP).L  the frame of XFORM2STR
; Out:   f2sIdx of XFORM2STR  the next index. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:1531-1744
;---------------------------------------------------------------------------------------------------
TRANSLATETOTEXT:
        LINK.W    A6,#-$36
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.W    $C(A6),D7
        MOVEA.L   8(A6),A4                      ; A4 = the frame of XFORM2STR
        MOVEA.L   f2sParts(A4),A3               ; A3 = the NumberParts
        MOVE.W    #1,-tttIdx(A6)
        MOVE.B    #50-1,-tttText(A6)            ; the maximum for SENDCHAR
        CMPI.W    #tokMaxSymbols+1,D7
        BGE.W     TRANSLATETOTEXT.TransLiteral
        TST.B     -f2sLiteral(A4)
        BEQ.S     TRANSLATETOTEXT.NoLiteral
        SF        -f2sLiteral(A4)               ; the text ends here
        CLR.W     -(SP)
        MOVE.W    tokLeftQuote*2(A3),-(SP)      ; the entry of tokRightQuote is the next one
        PEA       -tttText(A6)
        PEA       -tttIdx(A6)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
        ; The mask has a bit for each part that is one character.
TRANSLATETOTEXT.NoLiteral:
        MOVE.L    #$47F0,D0                     ; tokLeader to tokThousands, tokDecPoint
        BTST      D7,D0
        BNE.S     TRANSLATETOTEXT.SendTransChar
        CMPI.W    #tokEPlus,D7
        BEQ.S     TRANSLATETOTEXT.TransExpPlus
        CMPI.W    #tokEMinus,D7
        BEQ.S     TRANSLATETOTEXT.TransExpMinus
        BRA.S     TRANSLATETOTEXT.TransUnknownChar
TRANSLATETOTEXT.SendTransChar:
        CLR.W     -(SP)
        MOVE.W    #tokLeadPlacer*2,D0           ; a format has tokLeadPlacer where the record has tokLeader
        CMPI.W    #tokLeader,D7
        BEQ.S     TRANSLATETOTEXT.GotFixedChar
        MOVE.W    D7,D0
        ADD.W     D0,D0
TRANSLATETOTEXT.GotFixedChar:
        MOVE.W    0(A3,D0.W),-(SP)
        PEA       -tttText(A6)
        PEA       -tttIdx(A6)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
        BRA.S     TRANSLATETOTEXT.TransDone
TRANSLATETOTEXT.TransUnknownChar:
        MOVE.L    #$33F3F3F,-tttText(A6)        ; the string '???', with its length
        MOVE.W    #4,-tttIdx(A6)
        BRA.S     TRANSLATETOTEXT.TransDone
TRANSLATETOTEXT.TransExpPlus:
        PEA       npPePlus(A3)
        BRA.S     TRANSLATETOTEXT.TransExpCommon
TRANSLATETOTEXT.TransExpMinus:
        PEA       npPeMinus(A3)
TRANSLATETOTEXT.TransExpCommon:
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectTackOnExp(A0),A0
        JSR       (A0)
        BRA.S     TRANSLATETOTEXT.TransDone
        ; Text. The first character gets a tokLeftQuote before it. A tokRightQuote or a tokEscape in
        ; the text gets a tokEscape before it.
TRANSLATETOTEXT.TransLiteral:
        TST.B     -f2sLiteral(A4)
        BNE.S     TRANSLATETOTEXT.AlreadyIn
        CLR.W     -(SP)
        MOVE.W    tokLeftQuote*2(A3),-(SP)
        PEA       -tttText(A6)
        PEA       -tttIdx(A6)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
        ST        -f2sLiteral(A4)
TRANSLATETOTEXT.AlreadyIn:
        MOVE.W    tokEscape*2(A3),D0
        CMP.W     D0,D7
        BEQ.S     TRANSLATETOTEXT.EscapeIt
        CMP.W     tokRightQuote*2(A3),D7
        BNE.S     TRANSLATETOTEXT.EscapeOk
TRANSLATETOTEXT.EscapeIt:
        CLR.W     -(SP)
        MOVE.W    D0,-(SP)
        PEA       -tttText(A6)
        PEA       -tttIdx(A6)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
TRANSLATETOTEXT.EscapeOk:
        CLR.W     -(SP)
        MOVE.W    D7,-(SP)
        PEA       -tttText(A6)
        PEA       -tttIdx(A6)
        JSR       SENDCHAR(PC)
        MOVE.W    (SP)+,-f2sStatus(A4)
        ; Copy the text to the end of the string. There is no test for the maximum of 255.
TRANSLATETOTEXT.TransDone:
        MOVE.W    -tttIdx(A6),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,-tttText(A6)
        CLR.W     D0
        MOVE.B    -tttText(A6),D0
        MOVE.W    D0,-tttLen(A6)
        MOVE.W    #1,-tttIdx(A6)
        BRA.S     TRANSLATETOTEXT.CopyLoopTest
TRANSLATETOTEXT.CopyLoop:
        MOVEA.L   f2sOut(A4),A0
        MOVE.W    -f2sIdx(A4),D0
        MOVE.W    -tttIdx(A6),D1
        CLR.W     D2
        LEA       -tttText(A6),A1
        MOVE.B    0(A1,D1.W),0(A0,D0.W)
        ADDQ.W    #1,-f2sIdx(A4)
        ADDQ.W    #1,-tttIdx(A6)
TRANSLATETOTEXT.CopyLoopTest:
        MOVE.W    -tttIdx(A6),D0
        CMP.W     -tttLen(A6),D0
        BLE.S     TRANSLATETOTEXT.CopyLoop
        MOVEM.L   (SP)+,D7/A3-A4
        MOVE.W    #6,D0
        BRA.W     STDUNLINK
