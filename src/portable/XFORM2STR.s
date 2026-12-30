; XFORM2STR.s
; Format2Str: makes the text of a number format from the record of Str2Format, a NumFormatString
; $01A4D8-$01A57E
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; XFORM2STR                                                                                 $01A4D8
;
; Format2Str: makes the text of a number format from the record of Str2Format, a NumFormatString. A
;             program can keep the record, and show a text with the characters of each NumberParts.
;
; FUNCTION Format2Str(myCanonical: NumFormatString; partsTable: NumberParts; VAR outString: Str255;
; VAR positions: TripleInt): FormatStatus
;
; In:    20(SP).L  the NumFormatString
;        16(SP).L  the NumberParts. The routine does not test them
;        12(SP).L  space for the text, 256 bytes
;        8(SP).L  space for the positions, 3 records of 2 words
;        4(SP).L  the selector
; Out:   24(SP).W  fFormatOK, fEmptyFormatString or fFormatOverflow. Only the last SENDCHAR
;                  gives the result, thus a text that is too long usually gives fFormatOK
;        positions  the index and the length of each format in the text, 0 for one that is not there
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:1927-2094
; Doc:   Inside Macintosh: Text, chapter 5, FormatRecToString (the same routine)
;---------------------------------------------------------------------------------------------------
XFORM2STR:
        LINK.W    A6,#-$E
        MOVEM.L   D6-D7/A3-A4,-(SP)
        CLR.W     f2sResult(A6)                 ; fFormatOK
        CLR.W     -f2sStatus(A6)
        MOVEA.L   f2sOut(A6),A0
        MOVE.B    #$FF,(A0)                     ; the maximum for SENDCHAR
        MOVEA.L   f2sPos(A6),A0
        MOVEQ     #fZero*4,D7
XFORM2STR.L475:
        CLR.W     0(A0,D7.W)                    ; the start
        CLR.W     2(A0,D7.W)                    ; the length
        SUBQ.B    #4,D7
        BPL.S     XFORM2STR.L475
        MOVEA.L   f2sFormat(A6),A4
        TST.B     formString(A4)
        BEQ.S     XFORM2STR.emptyFormatString
        MOVEA.L   f2sParts(A6),A0
        MOVE.L    A0,-f2sParts2(A6)
        MOVE.W    #1,-f2sIdx(A6)
        MOVEA.L   f2sPos(A6),A0
        MOVE.W    #1,(A0)                       ; the first format starts at 1
        SF        -f2sLiteral(A6)
        CLR.B     -(SP)                         ; fPositive
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A3
        MOVEA.L   sVectCheckForm(A3),A3
        JSR       (A3)
        SF        -f2sLiteral(A6)
        MOVE.B    #fNegative,-(SP)
        MOVE.L    A6,-(SP)
        JSR       (A3)
        SF        -f2sLiteral(A6)
        MOVE.B    #fZero,-(SP)
        MOVE.L    A6,-(SP)
        JSR       (A3)
        MOVEA.L   f2sOut(A6),A0
        MOVE.W    -f2sIdx(A6),D0
        SUBQ.W    #1,D0
        MOVE.B    D0,(A0)                       ; the length
        BRA.S     XFORM2STR.status
XFORM2STR.emptyFormatString:
        MOVE.W    #fEmptyFormatString,-f2sStatus(A6)
        MOVEA.L   f2sOut(A6),A0
        CLR.B     (A0)
XFORM2STR.status:
        TST.W     -f2sStatus(A6)
        BEQ.S     XFORM2STR.exit
        MOVE.W    -f2sStatus(A6),f2sResult(A6)
XFORM2STR.exit:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        MOVE.W    #$14,D0
        BRA.W     STDUNLINK
