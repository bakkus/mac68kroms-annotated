; STYLEDLINEBREAK.s
; Finds the position for the end of a line of text
; $01920C-$0193AC
;
; This introduction is about the 4 files from STYLEDLINEBREAK.s to INTLTOKENIZE.s.
;
; These files have 3 routines of the Script Manager for text. Programs call them with _ScriptUtil.
; _StyledLineBreak and _GetFormatOrder are for a line with different fonts and directions.
; _IntlTokenize finds the parts of a formula, a program or a date.
;
; LINES. A program calls STYLEDLINEBREAK for each format of a line until the line is full. The
; routine finds the character at the width with _Pixel2Char and the word around it with _FindWord.
; The program then calls FORMATORDER, which gives the order of the formats from left to right on the
; screen. For a line with one format, this routine does not write into the array.
;
; TOKENS. INTLTOKENIZE gets a TokenBlock, a record of the caller:
;
;     $00  address of the text                     $20  doString, doAppend, doAlphanumeric, doNest
;     $04  its length                              $24  2 left delimiters of literals
;     $08  address of the list of tokens           $28  2 right delimiters of literals
;     $0C  number of tokens that have space        $2C  2 left delimiters of comments, 2 words each
;     $10  number of tokens in the list            $34  2 right delimiters of comments, 2 words each
;     $14  address for the strings                 $3C  escape character
;     $18  length of the space for the strings     $3E  decimal character
;     $1C  number of bytes in use there            $40  handle of the 'itl4'
;
; A token in the list has 14 bytes: its type (a word), its address in the text, its length, and the
; address of its string. This address is 0 if doString is off. The delimiters are not characters but
; token types.
;
; The resource 'itl4' has the parts that a different language can change. A table has the class of
; each character. One part of its code writes the strings, and StringCopy goes to it. One more part
; reads characters of 2 bytes, and ExtendFetch goes to it.
;
; D2 has 2 classes: one word is for the current character and one word is for the next one. SWAP
; changes their positions. The bits of delimMap in the SMgrRecord tell which classes can start a
; literal or a comment. Thus the loop compares the delimiters only for these.
;
; FAULTS. STYLEDLINEBREAK has a fault.

;---------------------------------------------------------------------------------------------------
; STYLEDLINEBREAK                                                                           $01920C
;
; Finds the position for the end of a line of text. It examines one format: text with the same font,
; size and style. The caller calls it for each format in memory order, until the result is not 2.
;
; A line ends after a CR or at the start of a word. Blanks at the end of a line stay on it, if their
; script has the direction of the line. If the word at textPtr is too long and the format is the
; first of the line, the line ends between 2 of its characters.
;
; FUNCTION StyledLineBreak(textPtr: Ptr; textLen, textStart, textEnd, flags: LONGINT; VAR textWidth:
; Fixed; VAR textOffset: LONGINT): StyledLineBreakCode
;
; In:    32(SP).L  the text of one or more formats, which use the same script system
;        28(SP).L  its number of bytes
;        24(SP).L  offset of the format in this text
;        20(SP).L  offset of the end of the format
;        16(SP).L  flags. The routine does not read them
;        12(SP).L  address of the width that is available, in pixels (Fixed)
;        8(SP).L  address of a long: not 0 for the first format of a line, 0 for the others
;        4(SP).L  the selector
; Out:   36(SP).B  0: the end is at a word, 1: the end is in a word, 2: the full format has space
;        textOffset  offset of the end of the line from textPtr. For result 2 it is the end of the
;                    format
;        textWidth   for result 2 only: the width that is free after the format
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilText.a:197-428
; Doc:   Inside Macintosh: Text, chapter 5, StyledLineBreak
;---------------------------------------------------------------------------------------------------
STYLEDLINEBREAK:
        LINK.W    A6,#-$12
        MOVEM.L   D4-D6/A2-A3,-(SP)
        MOVEA.L   slbWidth(A6),A3
        MOVE.L    slbText(A6),D5
        ADD.L     slbStart(A6),D5               ; D5 = address of the format
        ; During the call, the direction of the line and that of the text are from left to right.
        MOVE.W    TESysJust,-slbJust(A6)
        CLR.W     TESysJust
        CLR.W     -(SP)
        MOVE.L    #smSelFontScript,-(SP)
        _ScriptUtil
        MOVE.W    (SP)+,D0                      ; the script system of the font
        MULU.W    #4,D0                         ; the index in smgrEntry
        MOVEA.L   IntlSpec,A2
        MOVEA.L   smgrEntry(A2,D0.W),A2
        MOVE.B    scriptBundle+itlbFlags(A2),-slbFlags(A6)
        BCLR      #smsfReverse,scriptBundle+itlbFlags(A2)
        MOVE.L    slbEnd(A6),D4
        SUB.L     slbStart(A6),D4               ; D4 = number of bytes in the format
        BLE.W     STYLEDLINEBREAK.TooLong       ; no text
        TST.L     (A3)
        BMI.W     STYLEDLINEBREAK.FixNoChars    ; the width is negative
        ; Find the character at the end of the width.
        CLR.W     -(SP)
        MOVE.L    D5,-(SP)
        MOVE.W    D4,-(SP)
        CLR.W     -(SP)                         ; no added space
        MOVE.W    (A3),-(SP)                    ; only the pixels, not the fraction
        PEA       -slbLeft(A6)
        MOVE.L    #smSelPixel2Char,-(SP)
        _ScriptUtil
        MOVEQ     #0,D6                         ; D6 = bytes of the format before that character
        MOVE.W    (SP)+,D6
        TST.L     (A3)
        BNE.S     STYLEDLINEBREAK.doneFixLeftSide
        ST        -slbLeft(A6)                  ; width 0: no character is before the end
        ; A CR in these bytes ends the line.
STYLEDLINEBREAK.doneFixLeftSide:
        MOVEA.L   D5,A0
        MOVE.W    D6,D0
        BSR.W     FINDCARRIAGE
        ADD.W     slbStart+2(A6),D1             ; D1 = offset after the CR, from textPtr
        TST.B     D0
        BNE.W     STYLEDLINEBREAK.ReturnWord    ; there is a CR
        MOVE.L    D6,D0
        ADD.L     slbStart(A6),D6               ; D6 = offset of the character from textPtr
        CMP.L     D4,D0                         ; compare the position in the format with its length
        BLT.S     STYLEDLINEBREAK.GotCharPos
        TST.B     -slbLeft(A6)
        BNE.S     STYLEDLINEBREAK.TooLong       ; the last character also has space
        ; The character is in a word. FindWord gives the limits of this word.
STYLEDLINEBREAK.GotCharPos:
        MOVE.L    slbText(A6),-(SP)
        MOVE.W    slbLen+2(A6),-(SP)
        MOVE.W    D6,-(SP)
        MOVE.B    -slbLeft(A6),-(SP)
        MOVE.L    MinusOne,-(SP)                ; -1: the word table for line breaks
        PEA       -slbWord(A6)
        MOVE.L    #smSelFindWord,-(SP)
        _ScriptUtil
        CLR.W     -(SP)
        MOVE.L    slbText(A6),-(SP)
        MOVE.W    -slbWord(A6),-(SP)            ; the first character of the word
        MOVE.L    #smSelCharType,-(SP)
        _ScriptUtil
        MOVE.W    (SP)+,D0
        MOVEQ     #0,D1
        MOVE.W    -slbWord(A6),D1               ; D1 = the start of the word
        ANDI.W    #smcTypeMask+smcClassMask,D0
        CMPI.W    #smCharPunct+smPunctBlank,D0
        BNE.S     STYLEDLINEBREAK.ReturnOffset
        ; The word has only spaces or similar characters. If its direction is that of the line, it
        ; stays on the line. The line then ends after the word, or after a CR in it.
        BTST      #smsfReverse,-slbFlags(A6)
        SNE       D0                            ; -1 = from right to left, as in TESysJust
        CMP.B     1-slbJust(A6),D0
        BNE.S     STYLEDLINEBREAK.ReturnOffset
        MOVEA.L   slbText(A6),A0
        MOVEQ     #0,D6
        MOVE.W    -slbWord(A6),D6
        ADDA.L    D6,A0
        MOVE.W    2-slbWord(A6),D0
        SUB.W     D6,D0                         ; the length of the word
        BSR.W     FINDCARRIAGE
        ADD.W     D6,D1                         ; the end of the word or the position after the CR
        BRA.S     STYLEDLINEBREAK.ReturnWord
        ; The full format has space on the line. The next one gets the width that is free.
STYLEDLINEBREAK.TooLong:
        CLR.W     -(SP)
        MOVE.L    D5,-(SP)
        CLR.W     -(SP)
        MOVE.W    D4,-(SP)
        _TextWidth
        MOVE.W    (SP)+,D0
        SWAP      D0                            ; the pixels are the high word of the fixed-point number
        CLR.W     D0
        SUB.L     D0,(A3)
        MOVE.L    slbEnd(A6),D6
        MOVEQ     #smBreakOverflow,D0
        BRA.S     STYLEDLINEBREAK.done
        ; The word starts at D1 and does not have space. If it is the first word of the text, a line
        ; can end before it only at the start of a format.
STYLEDLINEBREAK.ReturnOffset:
        TST.L     D1
        BNE.S     STYLEDLINEBREAK.ReturnWord    ; the line ends before this word
        MOVEA.L   slbOffset(A6),A0
        TST.L     (A0)
        BEQ.S     STYLEDLINEBREAK.ReturnWord    ; not the first format of the line: the line ends before this word
        ; The line must end in the word. If the pixel is in the right half of a character, D6 is the
        ; offset after this character. The character does not have space: go back.
        TST.B     -slbLeft(A6)
        BNE.S     STYLEDLINEBREAK.checkNullOffset
        SUBQ.L    #1,D6
        CLR.W     -(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D6,D0
        SUB.L     slbStart(A6),D0
        MOVE.W    D0,-(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        TST.W     (SP)+
        BLE.S     STYLEDLINEBREAK.checkNullOffset
        SUBQ.L    #1,D6                         ; the last byte of a character of 2 bytes: go back also to its first byte
STYLEDLINEBREAK.checkNullOffset:
        TST.L     D6
        BGT.S     STYLEDLINEBREAK.ReturnChar
        BRA.S     STYLEDLINEBREAK.FixNoChars1
        ; The width is negative. If the line has other formats, it ends at textPtr.
STYLEDLINEBREAK.FixNoChars:
        MOVEA.L   slbOffset(A6),A0
        TST.L     (A0)
        BNE.S     STYLEDLINEBREAK.FixNoChars1
        MOVEQ     #0,D1                         ; offset 0 from textPtr, also if textStart is not 0
        BRA.S     STYLEDLINEBREAK.ReturnWord
        ; A line must have a minimum of one character. Its length is 2 bytes if CharByte finds that
        ; byte 1 is the last byte of a character. The offset is thus 1 or 2 from textPtr, not from
        ; the start of the format. For a format with a negative width, that is incorrect if
        ; textStart is not 0.
STYLEDLINEBREAK.FixNoChars1:
        MOVEQ     #1,D6
        CLR.W     -(SP)
        MOVE.L    D5,-(SP)
        MOVE.W    #1,-(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        TST.W     (SP)+
        BLE.S     STYLEDLINEBREAK.ReturnChar
        ADDQ.L    #1,D6
STYLEDLINEBREAK.ReturnChar:
        MOVEQ     #smBreakChar,D0
        BRA.S     STYLEDLINEBREAK.done
STYLEDLINEBREAK.ReturnWord:
        MOVEQ     #0,D6
        MOVE.W    D1,D6
        MOVEQ     #smBreakWord,D0
STYLEDLINEBREAK.done:
        MOVEA.L   slbOffset(A6),A0
        MOVE.L    D6,(A0)
        MOVE.B    D0,slbResult(A6)
        MOVE.B    -slbFlags(A6),scriptBundle+itlbFlags(A2)
        MOVE.W    -slbJust(A6),TESysJust
        MOVEM.L   (SP)+,D4-D6/A2-A3
        MOVE.W    #$20,D0                       ; the arguments and the selector
        BRA.W     STDUNLINK
