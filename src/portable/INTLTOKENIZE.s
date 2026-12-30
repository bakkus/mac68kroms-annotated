; INTLTOKENIZE.s
; Divides a text into tokens: words, numbers, symbols, literals and comments
; $019474-$019B60
;
; The start of STYLEDLINEBREAK.s also tells about this file.
;
; FAULTS. INTLTOKENIZE has faults.

;---------------------------------------------------------------------------------------------------
; INTLTOKENIZE                                                                              $019474
;
; Divides a text into tokens: words, numbers, symbols, literals and comments. The text can be a
; formula or a program in one of many languages. The date routines use it to find the parts of a
; date.
;
; A table in the resource 'itl4' gives the class of each character. The class numbers are those of
; the tokens: tokenAlpha for a letter, tokenPlus for '+'. The routine is a state machine that looks
; at two classes: that of the current character and that of the next one.
;
; 1. The main loop (.main) makes the next character current. If its class can start a literal or a
; comment, .delimRun compares it with the delimiters of the caller. 2. Spaces, letters and digits:
; a loop reads all characters of the class. A number with a decimal character becomes a real number.
; 3. Symbols: some pairs, such as '<=', make one token. All others are a token of one character. 4.
; Literals (.litMain): tokens for the left delimiter, the text and the right delimiter. An escape
; character in the text has its own token, and the character after it too. 5. Comments (.comMain2,
; .comMain1): tokens for the left delimiter, the text and the right delimiter. If doNest is true and
; the delimiters have 2 symbols, a comment can contain comments. 6. At the end of the text, the
; class is -1. The exit counts the tokens. If doString is true, code in 'itl4' then writes a string
; for each token.
;
; The code to read a class and the code to make a token have no routine of their own. The routine
; has 26 copies of the first one.
;
; There is a fault in the test for '<>': it finds '><'. The test compares the two classes in the
; wrong order. Thus '<>' becomes the tokens '<' and '>', and '><' becomes tokenLessGreat.
;
; FUNCTION IntlTokenize(tokenParam: TokenBlockPtr): TokenResults
;
; In:    8(SP).L  the TokenBlock: text, space for the tokens, delimiters, options and the 'itl4'
;                 handle
;        4(SP).L  the selector
; Out:   12(SP).B  0 or an error: tokenOverflow, stringOverflow, badDelim, crash
;        tokenCount in the block  the number of tokens, also after an error
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilText.a:783-1337 (calls BaseSymRoutine and others in place of
;        copies)
; Doc:   Inside Macintosh: Text, chapter 6, IntlTokenize
;---------------------------------------------------------------------------------------------------
INTLTOKENIZE:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A6,-(SP)
        MOVEA.L   itkBlock(A6),A5               ; A5 = the TokenBlock
        MOVEA.L   itlResource(A5),A4
        MOVE.L    (A4),D6
        BNE.S     INTLTOKENIZE.loaded           ; the resource is in memory
        MOVE.L    A4,-(SP)
        _LoadResource
        MOVE.L    (A4),D6
INTLTOKENIZE.loaded:
        MOVEA.L   D6,A4                         ; A4 = the 'itl4' resource, not locked. StringCopy reads its address again
        MOVEA.L   source(A5),A0                 ; A0 = next character
        MOVE.L    sourceLength(A5),D0           ; D0 = number of characters after A0
        MOVEA.L   tokenList(A5),A1              ; A1 = space for the next token
        TST.B     doAppend(A5)
        BEQ.S     INTLTOKENIZE.replace
        MOVE.L    tokenCount(A5),D6
        MULU.W    #tokenRecSize,D6              ; keep the tokens of the last call
        ADDA.L    D6,A1
INTLTOKENIZE.replace:
        MOVE.L    A1,-(SP)                      ; address of the first new token, for StringCopy
        MOVE.L    tokenLength(A5),D1            ; D1 = tokens that have space. With doAppend, the tokens in the list are not subtracted
        MOVE.L    leftDelims(A5),D3             ; D3 = the 2 left delimiters of literals
        MOVE.L    leftComment(A5),D4            ; D4 = left delimiter 1 of comments
        MOVE.L    leftComment+4(A5),D5          ; D5 = left delimiter 2 of comments
        MOVE.L    mapOffset(A4),D6
        LEA       0(A4,D6.W),A4                 ; A4 = the class table: a byte for each character
        LEA       cleanUp_INTLTOKENIZE(PC),A6
        MOVE.L    A6,mapEmergOffset(A4)         ; the code for 2-byte characters uses it
        MOVEA.L   IntlSpec,A6
        ADDA.W    #delimMap,A6
        ; Clear delimMap: 16 bytes, a bit for each class that can start a literal or a comment.
        ; Class -1 tests a bit of the word before the map, thus this word is also cleared.
        LEA       -2(A6),A2
        CLR.W     (A2)+
        CLR.L     (A2)+
        CLR.L     (A2)+
        CLR.L     (A2)+
        CLR.L     (A2)+
        MOVEA.L   A0,A2                         ; no effect: .main sets A2 before its first use
        ; Set the bits of the delimiters. A negative one does not exist (delimPad). In a comment
        ; delimiter of 2 symbols, the first symbol is in the low word.
        CLR.W     D6
        MOVE.B    D3,D6
        BMI.S     INTLTOKENIZE.no1
        ASR.W     #3,D6
        BSET      D3,0(A6,D6.W)
INTLTOKENIZE.no1:
        SWAP      D3                            ; the other delimiter of literals
        CLR.W     D6
        MOVE.B    D3,D6
        BMI.S     INTLTOKENIZE.no2
        ASR.W     #3,D6
        BSET      D3,0(A6,D6.W)
INTLTOKENIZE.no2:
        SWAP      D3
        CLR.W     D6
        MOVE.B    D4,D6
        BMI.S     INTLTOKENIZE.no3
        ASR.W     #3,D6
        BSET      D4,0(A6,D6.W)
INTLTOKENIZE.no3:
        CLR.W     D6
        MOVE.B    D5,D6
        BMI.S     INTLTOKENIZE.pipe
        ASR.W     #3,D6
        BSET      D5,0(A6,D6.W)
        ; Read the first class. From here on, the low word of D2 is the class of the current
        ; character, and the high word is that of the next one. After SWAP it is the opposite.
INTLTOKENIZE.pipe:
        MOVEQ     #0,D2                         ; also clears the high byte of the index for the class table
        MOVEA.L   A0,A3                         ; A3 = the last character that was read
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext1
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got1             ; negative: a character of 2 bytes
INTLTOKENIZE.ext1:
        BSR.W     ExtendFetch
INTLTOKENIZE.got1:
        SWAP      D2
        BRA.S     INTLTOKENIZE.main
        ; Make a token of the class in D2. A2 is its start and A3 its end.
INTLTOKENIZE.cont:
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER                     ; the list is full
        MOVE.W    D2,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+                         ; stringPosition: no string
        ; The main loop. Start a token at the character that is now current, and read the next
        ; class.
INTLTOKENIZE.main:
        MOVEA.L   A3,A2                         ; the next token
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext2
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got2
INTLTOKENIZE.ext2:
        BSR.W     ExtendFetch
INTLTOKENIZE.got2:
        SWAP      D2
        MOVE.W    D2,D6
        ASR.W     #3,D6                         ; the byte in delimMap
        BTST      D2,0(A6,D6.W)
        BNE.W     INTLTOKENIZE.delimRun         ; it can be a delimiter
INTLTOKENIZE.notDelim:
        CMPI.W    #tokenAlpha,D2
        BEQ.W     INTLTOKENIZE.alphabetic
        CMPI.W    #tokenWhite,D2
        BEQ.S     INTLTOKENIZE.whitespace
        CMPI.W    #tokenLeftParen,D2            ; the first of the symbols
        BGE.W     INTLTOKENIZE.TokSymbol
        CMPI.W    #tokenNumeric,D2
        BEQ.S     INTLTOKENIZE.TokNumeric
        CMPI.W    #tokenNewLine,D2
        BEQ.S     INTLTOKENIZE.cont             ; each CR is a token
        CMPI.W    #tokenAltNum,D2
        BEQ.W     INTLTOKENIZE.altnum
        TST.W     D2
        BEQ.S     INTLTOKENIZE.cont             ; tokenUnknown
        BMI.W     endParse                      ; the end of the text
        BRA.W     unknownER                     ; no character can have such a class
        ; Spaces: all that follow each other are one token.
INTLTOKENIZE.whitespace:
        SWAP      D2
INTLTOKENIZE.whiteLoop:
        CMPI.W    #tokenWhite,D2
        BNE.S     INTLTOKENIZE.whiteEnd
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext3
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got3
INTLTOKENIZE.ext3:
        BSR.W     ExtendFetch
INTLTOKENIZE.got3:
        BRA.S     INTLTOKENIZE.whiteLoop
INTLTOKENIZE.whiteEnd:
        SWAP      D2
        BRA.W     INTLTOKENIZE.cont
        ; Digits. If the decimal character comes after them, the token is a real number.
INTLTOKENIZE.TokNumeric:
        SWAP      D2
        MOVEQ     #tokenNumeric,D7
INTLTOKENIZE.numLoop:
        CMP.W     D7,D2
        BNE.S     INTLTOKENIZE.numEnd
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext4
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got4
INTLTOKENIZE.ext4:
        BSR.W     ExtendFetch
INTLTOKENIZE.got4:
        BRA.S     INTLTOKENIZE.numLoop
INTLTOKENIZE.numEnd:
        CMP.W     decimalCode(A5),D2
        BEQ.W     INTLTOKENIZE.realNumber
        SWAP      D2
        BRA.W     INTLTOKENIZE.cont
        ; Letters. With doAlphanumeric, digits after the first letter are part of the word.
INTLTOKENIZE.alphabetic:
        SWAP      D2
        MOVEQ     #tokenAlpha,D7
        TST.B     doAlphanumeric(A5)
        BEQ.S     INTLTOKENIZE.aloopA
INTLTOKENIZE.aloopN:
        CMP.W     D7,D2                         ; letters and digits
        BEQ.S     INTLTOKENIZE.alnumNext
        CMPI.W    #tokenNumeric,D2
        BEQ.S     INTLTOKENIZE.alnumNext
        CMPI.W    #tokenAltNum,D2
        BNE.S     INTLTOKENIZE.alphaEnd
INTLTOKENIZE.alnumNext:
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext5
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got5
INTLTOKENIZE.ext5:
        BSR.W     ExtendFetch
INTLTOKENIZE.got5:
        BRA.S     INTLTOKENIZE.aloopN
INTLTOKENIZE.aloopA:
        CMP.W     D7,D2
        BNE.S     INTLTOKENIZE.alphaEnd
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext6
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got6
INTLTOKENIZE.ext6:
        BSR.W     ExtendFetch
INTLTOKENIZE.got6:
        BRA.S     INTLTOKENIZE.aloopA
INTLTOKENIZE.alphaEnd:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER                     ; the list is full
        MOVE.W    #tokenAlpha,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
        ; A literal. D3 gets the right delimiter with the same index, and D4 the escape character.
INTLTOKENIZE.leftLit1:
        MOVE.L    rightDelims(A5),D3
        SWAP      D3
        BRA.S     INTLTOKENIZE.litMain
INTLTOKENIZE.leftLit:
        MOVE.L    rightDelims(A5),D3
INTLTOKENIZE.litMain:
        MOVE.W    escapeCode(A5),D4
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER                     ; the list is full
        MOVE.W    #tokenLeftLit,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        SWAP      D2                            ; look at the class of the next character
INTLTOKENIZE.litLoop:
        CMP.W     D2,D3
        BEQ.W     INTLTOKENIZE.endLit           ; the right delimiter
        CMP.W     D2,D4
        BNE.S     INTLTOKENIZE.litNext          ; no escape character
        ; An escape character: tokens for the text before it, for itself and for the next character.
        ; The next character is then not a delimiter.
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLiteral,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext7
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got7
INTLTOKENIZE.ext7:
        BSR.W     ExtendFetch
INTLTOKENIZE.got7:
        BMI.W     badDelER                      ; the text ends after the escape character
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenEscape,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext8
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got8
INTLTOKENIZE.ext8:
        BSR.W     ExtendFetch
INTLTOKENIZE.got8:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    D2,(A1)+                      ; the class of the character after it
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        SWAP      D2
        BRA.S     INTLTOKENIZE.litLoop
INTLTOKENIZE.litNext:
        TST.W     D2
        BMI.W     badDelER                      ; the text ends in the literal
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext9
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got9
INTLTOKENIZE.ext9:
        BSR.W     ExtendFetch
INTLTOKENIZE.got9:
        BRA.W     INTLTOKENIZE.litLoop
        ; The right delimiter: tokens for the text before it and for the delimiter. The text can
        ; have length 0.
INTLTOKENIZE.endLit:
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLiteral,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVE.L    leftDelims(A5),D3             ; the main loop needs the left delimiters again
        MOVE.L    leftComment(A5),D4
        MOVEA.L   A3,A2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext10
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got10
INTLTOKENIZE.ext10:
        BSR.W     ExtendFetch
INTLTOKENIZE.got10:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenRightLit,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
        ; A comment with a left delimiter of 2 symbols. A6 counts the comments in comments, and D5
        ; is the left delimiter that starts one more.
INTLTOKENIZE.leftCom2A:
        MOVE.L    rightComment+4(A5),D3
        MOVEA.W   #1,A6                         ; A6 is no longer the address of delimMap
        BRA.S     INTLTOKENIZE.comMain2
INTLTOKENIZE.leftCom2:
        MOVE.L    D4,D5
        MOVEA.W   #1,A6
        MOVE.L    rightComment(A5),D3
INTLTOKENIZE.comMain2:
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext11
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got11
INTLTOKENIZE.ext11:
        BSR.W     ExtendFetch
INTLTOKENIZE.got11:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLeftComment,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        TST.L     D3
        BMI.S     INTLTOKENIZE.endCom1          ; the right delimiter has only 1 symbol
        BRA.W     INTLTOKENIZE.endCom2
        ; A comment with a left delimiter of 1 symbol.
INTLTOKENIZE.leftCom1A:
        MOVE.L    rightComment+4(A5),D3
        BRA.S     INTLTOKENIZE.comMain1
INTLTOKENIZE.leftCom1:
        MOVE.L    rightComment(A5),D3
INTLTOKENIZE.comMain1:
        MOVEA.W   #1,A6
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLeftComment,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        TST.L     D3
        BMI.S     INTLTOKENIZE.endCom1          ; the right delimiter has only 1 symbol
        BRA.S     INTLTOKENIZE.endCom2
        ; Look for a right delimiter of 1 symbol. Here a comment cannot contain a comment.
INTLTOKENIZE.endCom1:
        SWAP      D2
INTLTOKENIZE.endOneLoop:
        CMP.W     D2,D3
        BEQ.S     INTLTOKENIZE.endOneFound
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext12
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got12
INTLTOKENIZE.ext12:
        BSR.W     ExtendFetch
INTLTOKENIZE.got12:
        BPL.S     INTLTOKENIZE.endOneLoop       ; not at the end of the text
        BRA.W     badDelER
INTLTOKENIZE.endOneFound:
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLiteral,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext13
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got13
INTLTOKENIZE.ext13:
        BSR.W     ExtendFetch
INTLTOKENIZE.got13:
        SWAP      D2
        MOVE.L    leftDelims(A5),D3
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenRightComment,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVE.L    leftComment+4(A5),D5
        MOVEA.L   IntlSpec,A6
        ADDA.W    #delimMap,A6
        BRA.W     INTLTOKENIZE.main
        ; Look for a right delimiter of 2 symbols, or for one more left delimiter. The two words of
        ; D2 are compared at once: the first symbol is in the low word.
INTLTOKENIZE.endCom2:
        MOVE.L    A3,D7                         ; the start of the pair
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext14
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got14
INTLTOKENIZE.ext14:
        BSR.W     ExtendFetch
INTLTOKENIZE.got14:
        SWAP      D2
        CMP.L     D2,D5
        BEQ.S     INTLTOKENIZE.nest
INTLTOKENIZE.nogo:
        CMP.L     D2,D3
        BEQ.S     INTLTOKENIZE.endTwoFound
        TST.W     D2
        BPL.S     INTLTOKENIZE.endCom2          ; not at the end of the text
        BRA.W     badDelER
INTLTOKENIZE.nest:
        TST.B     doNest(A5)
        BEQ.S     INTLTOKENIZE.nogo
        ; A comment in the comment: a token for the text before it, then the left delimiter again.
        MOVEA.L   D7,A3                         ; the end of the text is before the pair
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLiteral,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   D7,A2
        ADDQ.W    #1,A6
        BRA.W     INTLTOKENIZE.comMain2
        ; The right delimiter: tokens for the text before it and for the delimiter.
INTLTOKENIZE.endTwoFound:
        MOVEA.L   D7,A3                         ; the end of the text is before the pair
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLiteral,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   D7,A2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext15
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got15
INTLTOKENIZE.ext15:
        BSR.W     ExtendFetch
INTLTOKENIZE.got15:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenRightComment,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        MOVEA.L   A3,A2
        SUBQ.W    #1,A6
        CMPA.W    #0,A6
        BNE.W     INTLTOKENIZE.endCom2          ; there are more comments around this one
        MOVE.L    leftDelims(A5),D3
        MOVE.L    leftComment+4(A5),D5
        MOVEA.L   IntlSpec,A6
        ADDA.W    #delimMap,A6
        BRA.W     INTLTOKENIZE.main
        ; Digits that are not ASCII, for example Arabic ones.
INTLTOKENIZE.altnum:
        SWAP      D2
        MOVEQ     #tokenAltNum,D7
INTLTOKENIZE.altLoop:
        CMP.W     D7,D2
        BNE.S     INTLTOKENIZE.altEnd
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext16
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got16
INTLTOKENIZE.ext16:
        BSR.W     ExtendFetch
INTLTOKENIZE.got16:
        BRA.S     INTLTOKENIZE.altLoop
INTLTOKENIZE.altEnd:
        CMP.W     decimalCode(A5),D2
        BEQ.S     INTLTOKENIZE.realAlt
        SWAP      D2
        BRA.W     INTLTOKENIZE.cont
        ; A real number: read the digits after the decimal character. There can be none.
INTLTOKENIZE.realNumber:
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext17
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got17
INTLTOKENIZE.ext17:
        BSR.W     ExtendFetch
INTLTOKENIZE.got17:
        MOVEQ     #tokenNumeric,D7
INTLTOKENIZE.realLoop:
        CMP.W     D7,D2
        BNE.S     INTLTOKENIZE.realEnd
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext18
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got18
INTLTOKENIZE.ext18:
        BSR.W     ExtendFetch
INTLTOKENIZE.got18:
        BRA.S     INTLTOKENIZE.realLoop
INTLTOKENIZE.realEnd:
        SWAP      D2
        MOVE.W    #tokenRealNum,D2
        BRA.W     INTLTOKENIZE.cont
INTLTOKENIZE.realAlt:
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext19
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got19
INTLTOKENIZE.ext19:
        BSR.W     ExtendFetch
INTLTOKENIZE.got19:
        MOVEQ     #tokenAltNum,D7
INTLTOKENIZE.altRealLoop:
        CMP.W     D7,D2
        BNE.S     INTLTOKENIZE.altRealEnd
        SWAP      D2
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext20
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got20
INTLTOKENIZE.ext20:
        BSR.W     ExtendFetch
INTLTOKENIZE.got20:
        BRA.S     INTLTOKENIZE.altRealLoop
INTLTOKENIZE.altRealEnd:
        SWAP      D2
        MOVE.W    #tokenAltReal,D2
        BRA.W     INTLTOKENIZE.cont
        ; A symbol. First the pairs with '=' as the second character.
INTLTOKENIZE.TokSymbol:
        SWAP      D2
        CMPI.W    #tokenEqual,D2
        BNE.W     INTLTOKENIZE.noEqual
        SWAP      D2
        CMPI.W    #tokenLess,D2
        BNE.S     INTLTOKENIZE.notLess
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext21
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got21
INTLTOKENIZE.ext21:
        BSR.W     ExtendFetch
INTLTOKENIZE.got21:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLessEqual2,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
INTLTOKENIZE.notLess:
        CMPI.W    #tokenGreat,D2
        BNE.S     INTLTOKENIZE.notGreat
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext22
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got22
INTLTOKENIZE.ext22:
        BSR.W     ExtendFetch
INTLTOKENIZE.got22:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenGreatEqual2,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
INTLTOKENIZE.notGreat:
        CMPI.W    #tokenColon,D2
        BNE.S     INTLTOKENIZE.notColon
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext23
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got23
INTLTOKENIZE.ext23:
        BSR.W     ExtendFetch
INTLTOKENIZE.got23:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenColonEqual,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
INTLTOKENIZE.notColon:
        CMPI.W    #tokenEqual,D2
        BNE.S     INTLTOKENIZE.notEqual
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext24
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got24
INTLTOKENIZE.ext24:
        BSR.W     ExtendFetch
INTLTOKENIZE.got24:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #token2Equal,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
INTLTOKENIZE.notEqual:
        CMPI.W    #tokenExclam,D2
        BNE.S     INTLTOKENIZE.cont1
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext25
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got25
INTLTOKENIZE.ext25:
        BSR.W     ExtendFetch
INTLTOKENIZE.got25:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenExclamEqual,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
        ; The test for '<>'. The high word is the next class, thus this finds '><'.
INTLTOKENIZE.noEqual:
        SWAP      D2
        CMPI.L    #tokenLess<<16+tokenGreat,D2
        BNE.S     INTLTOKENIZE.cont1
        MOVEA.L   A0,A3                         ; read the class of the next character
        MOVE.B    (A0)+,D2
        SUBQ.L    #1,D0
        BMI.S     INTLTOKENIZE.ext26
        MOVE.B    0(A4,D2.W),D2
        BPL.S     INTLTOKENIZE.got26
INTLTOKENIZE.ext26:
        BSR.W     ExtendFetch
INTLTOKENIZE.got26:
        SWAP      D2
        MOVE.L    A3,D6                         ; make a token: its length is A3 - A2
        SUB.L     A2,D6
        SUBQ.L    #1,D1
        BMI.W     tokenOVER
        MOVE.W    #tokenLessGreat,(A1)+
        MOVE.L    A2,(A1)+
        MOVE.L    D6,(A1)+
        CLR.L     (A1)+
        BRA.W     INTLTOKENIZE.main
INTLTOKENIZE.cont1:
        MOVE.L    A3,D7                         ; this length has no use: .cont calculates it again
        SUB.L     A2,D7
        BRA.W     INTLTOKENIZE.cont
        ; The character can start a literal or a comment. D3 has left delimiter 2 of literals in the
        ; low word and 1 in the high word.
INTLTOKENIZE.delimRun:
        CMP.W     D2,D3
        BEQ.W     INTLTOKENIZE.leftLit
        SWAP      D3
        CMP.W     D2,D3
        BEQ.W     INTLTOKENIZE.leftLit1
        SWAP      D3
        TST.L     D4
        BPL.S     INTLTOKENIZE.com1             ; the delimiter has 2 symbols
        CMP.W     D2,D4
        BNE.S     INTLTOKENIZE.try2
        BRA.W     INTLTOKENIZE.leftCom1
INTLTOKENIZE.com1:
        CMP.L     D2,D4                         ; compare the current class and the next one
        BEQ.W     INTLTOKENIZE.leftCom2
INTLTOKENIZE.try2:
        TST.L     D5
        BPL.S     INTLTOKENIZE.com2             ; the delimiter has 2 symbols
        CMP.W     D2,D5
        BEQ.W     INTLTOKENIZE.leftCom1A
        BRA.W     INTLTOKENIZE.notDelim         ; not a delimiter
INTLTOKENIZE.com2:
        CMP.L     D2,D5
        BEQ.W     INTLTOKENIZE.leftCom2A
        BRA.W     INTLTOKENIZE.notDelim

;---------------------------------------------------------------------------------------------------
; ExtendFetch                                                                               $019B02
;
; Gives the class if the table of IntlTokenize has a negative number, or if the text is at its end.
; The code for a character of 2 bytes is in the 'itl4' resource.
;
; In:    D0.L  number of characters after A0, -1 or less at the end of the text
;        A4    the class table
; Out:   D2.W  the class, or -1 at the end of the text. The N flag agrees with it
; Uses:  D2, D6, and what the code in 'itl4' changes
; Name:  Apple, ScriptMgrUtilText.a:1206
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilText.a:1206-1213
;---------------------------------------------------------------------------------------------------
ExtendFetch:
        TST.L     D0
        BPL.S     ExtendFetch.twoByte
        MOVE.W    #-1,D2
        RTS
ExtendFetch.twoByte:
        MOVE.L    mapExtendOffset(A4),D6
        JMP       0(A4,D6.L)

;---------------------------------------------------------------------------------------------------
; StringCopy                                                                                $019B14
;
; Writes a string for each new token into stringList of the block. The code for this is in the
; 'itl4' resource. It can change the error on the stack to stringOverflow.
;
; In:    A5       the TokenBlock
;        4(SP).W  the error up to now
;        6(SP).L  the first new token
; Out:   none
; Uses:  D6, A6, and what the code in 'itl4' changes
; Name:  Apple, ScriptMgrUtilText.a:1215
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilText.a:1215-1219
;---------------------------------------------------------------------------------------------------
StringCopy:
        MOVEA.L   itlResource(A5),A6
        MOVEA.L   (A6),A6
        MOVE.L    strOffset(A6),D6
        JMP       0(A6,D6.L)
endParse:
        ; The exits of IntlTokenize. cleanUp_INTLTOKENIZE is also the address for the code in
        ; 'itl4', with an error in D6.
        MOVEQ     #tokenOK,D6
cleanUp_INTLTOKENIZE:
        MOVE.W    D6,-(SP)
        ; Calculate the number of tokens. DIVS puts it into the low word of the long, and the
        ; remainder, which is 0, into the high word.
        MOVE.L    A1,D6
        SUB.L     tokenList(A5),D6
        DIVS.W    #tokenRecSize,D6
        MOVE.L    D6,tokenCount(A5)
        TST.B     doString(A5)
        BEQ.S     StringCopy.end1
        BSR.S     StringCopy
StringCopy.end1:
        MOVE.W    (SP)+,D0                      ; the error, which StringCopy can change
        ADDQ.L    #4,SP                         ; remove the address of the first new token
        MOVEM.L   (SP)+,D2-D7/A2-A6
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP                         ; the block and the selector
        MOVE.B    D0,(SP)
        JMP       (A0)
tokenOVER:
        MOVE.W    #tokenOverflow,D6
        BRA.S     cleanUp_INTLTOKENIZE
badDelER:
        MOVE.W    #badDelim,D6
        BRA.S     cleanUp_INTLTOKENIZE
unknownER:
        MOVE.W    #crash,D6
        BRA.S     cleanUp_INTLTOKENIZE
