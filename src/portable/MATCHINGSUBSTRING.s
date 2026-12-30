; MATCHINGSUBSTRING.s
; Compares one character with the text of FormatStr2X
; $01A57E-$01A5EC
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MATCHINGSUBSTRING                                                                         $01A57E
;
; Compares one character with the text of FormatStr2X. If they are equal, the index goes to the next
; character of the text.
;
; In:    14(SP).W  the character, of 1 or 2 bytes. 0 is never equal
;        10(SP).L  address of the index in the text, a word
;        8(SP).W  not 0: uppercase and lowercase are equal
;        4(SP).L  the frame of XFORMSTR2X
; Out:   16(SP).B  -1 if they are equal, 0 if not. The routine removes the arguments
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2165-2244
;---------------------------------------------------------------------------------------------------
MATCHINGSUBSTRING:
        LINK.W    A6,#0
        MOVEM.L   D3/A3-A4,-(SP)
        MOVEA.L   mssIndex(A6),A3
        MOVEA.L   mssFrame(A6),A4
        MOVE.W    (A3),D2
        MOVEA.L   s2xText(A4),A0
        ADDA.W    D2,A0
        SF        mssResult(A6)
        MOVE.W    mssChar(A6),D0
        BEQ.S     MATCHINGSUBSTRING.done
        CMPI.W    #$FF,D0
        BLS.S     MATCHINGSUBSTRING.singleByte
        CMP.W     -s2xTextLen(A4),D2
        BGE.S     MATCHINGSUBSTRING.done        ; the text has no second byte
        MOVEQ     #2,D3                         ; D3 = length of the character
        MOVE.B    (A0)+,D1
        LSL.W     #8,D1
        MOVE.B    (A0),D1
        BRA.S     MATCHINGSUBSTRING.doCompare
MATCHINGSUBSTRING.singleByte:
        CMP.W     -s2xTextLen(A4),D2
        BGT.S     MATCHINGSUBSTRING.done        ; the text ends
        CLR.W     D1
        MOVE.B    (A0),D1
        MOVEQ     #1,D3
MATCHINGSUBSTRING.doCompare:
        TST.W     mssCase(A6)
        BEQ.S     MATCHINGSUBSTRING.caseSensitive
        CLR.W     -(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    D1,-(SP)
        JSR       CHARCOMP(PC)
        NOT.B     (SP)+                         ; Z = equal
        BRA.S     MATCHINGSUBSTRING.checkResult
MATCHINGSUBSTRING.caseSensitive:
        CMP.W     D0,D1
MATCHINGSUBSTRING.checkResult:
        BNE.S     MATCHINGSUBSTRING.done
        ADD.W     D3,(A3)
        ST        mssResult(A6)
MATCHINGSUBSTRING.done:
        MOVEM.L   (SP)+,D3/A3-A4
        MOVE.W    #$C,D0
        BRA.W     STDUNLINK
