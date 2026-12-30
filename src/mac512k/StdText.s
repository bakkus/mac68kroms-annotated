; StdText.s
; QuickDraw text state: font, face, mode, size
; $005C06-$0060AC
;
; DrawChar, DrawString and DrawText enter through CallText, which pushes a scale
; of (1, 1) and jumps to textProc, or to StdText when grafProcs is nil. StdText
; records the run in an open picture and then calls DrText. TextFont, TextFace,
; TextMode, TextSize and SpaceExtra write the port. CharWidth, StringWidth and
; TextWidth measure. StdTxMeas and GetFontInfo ask FMSwapFont for the font.
;
; (A5) holds the address of thePort. The port is the long at that address.
; fontPtr and fontAdj sit below it. The picture state hangs from picSave.
;
; The picture opcodes written here are TxFont (3), TxFace (4), TxMode (5),
; SpExtra (6), TxSize ($0D), TxRatio ($10), LongText ($28), DHText ($29),
; DVText ($2A) and DHDVText ($2B). The opcode's count is one byte.
;
; Doc:   Inside Macintosh Vol I, QuickDraw
; Apple: QuickDraw 1984: Text.a

;---------------------------------------------------------------------------------------------------
; StdText                                                                                   $005C06
;
; Records one run of text into the open picture, then draws it through DrText.
; A count of 0 or less returns before either step.
;
; CheckPic leaves N or Z set when picSave is nil or pnVis is less than -1.
; Otherwise A3 is the port and the picture is current for color, origin and clip.
; The picture state remembers the font, face, mode, size, spExtra, scale and pen
; of the previous text. Each of those is written only when it differs. PutPic
; can move the state, so picSave is locked again after every put.
;
; The pen delta is one SUB.L of the two points, so a borrow from h changes v.
; A short opcode is used when both bytes of that delta are 0..255. Otherwise
; the opcode is LongText and the picture gets the full pnLoc. The count stored
; in the opcode is the low byte of D6. PutPicData and DrText get the whole word.
;
; In:    dtxDenom(A6)   denom, a point
;        dtxNumer(A6)   numer, a point
;        dtxText(A6)    the characters
;        dtxCount(A6)   the count, a word
; Out:   the arguments are removed
; Uses:  D0, D5-D7, A0, A3, A4. D5-D7 and A3-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawText and Pictures
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
StdText:
        LINK.W    A6,#-4                        ; four unused bytes
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVE.W    dtxCount(A6),D6               ; the count
        BLE.W     STDTEXT_NOTPIC_RESTORE        ; a count of 0 or less returns
        JSR       CheckPic(PC)                  ; A3 is the port. N or Z means do not record
        BLE.W     STDTEXT_NOTPIC                ; picSave is nil, or pnVis is less than -1
        MOVEA.L   picSave(A3),A4                ; picSave is a handle
        MOVEA.L   (A4),A4                       ; the picture state
        MOVE.W    txFont(A3),D7                 ; txFont
        CMP.W     $12(A4),D7                    ; the font recorded for the previous text
        BEQ.S     FONTOK
        MOVE.B    #3,-(SP)                      ; opcode TxFont
        JSR       PutPicByte(PC)
        MOVE.W    D7,-(SP)                      ; the font number
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.W    D7,$12(A4)                    ; remember this font
FONTOK:
        MOVE.B    txFace(A3),D7                 ; txFace
        CMP.B     $14(A4),D7                    ; the face recorded for the previous text
        BEQ.S     FACEOK
        MOVE.B    #4,-(SP)                      ; opcode TxFace
        JSR       PutPicByte(PC)
        MOVE.B    D7,-(SP)
        JSR       PutPicByte(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.B    D7,$14(A4)                    ; remember this face
FACEOK:
        MOVE.W    txMode(A3),D7                 ; txMode
        CMP.W     $16(A4),D7                    ; the mode recorded for the previous text
        BEQ.S     STDTEXT_MODEOK
        MOVE.B    #5,-(SP)                      ; opcode TxMode
        JSR       PutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.W    D7,$16(A4)                    ; remember this mode
STDTEXT_MODEOK:
        MOVE.W    txSize(A3),D7                 ; txSize
        CMP.W     $18(A4),D7                    ; the size recorded for the previous text
        BEQ.S     STDTEXT_SIZEOK
        MOVE.B    #$0D,-(SP)                    ; opcode TxSize
        JSR       PutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.W    D7,$18(A4)                    ; remember this size
STDTEXT_SIZEOK:
        MOVE.L    spExtra(A3),D7                ; spExtra
        CMP.L     $1A(A4),D7                    ; the extra recorded for the previous text
        BEQ.S     SPOK
        MOVE.B    #6,-(SP)                      ; opcode SpExtra
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.L    D7,$1A(A4)                    ; remember this extra
SPOK:
        MOVE.L    dtxNumer(A6),D7               ; numer
        MOVE.L    dtxDenom(A6),D5               ; denom
        CMP.L     $1E(A4),D7                    ; same numer as the previous text
        BNE.S     STDTEXT_NOTSAME
        CMP.L     $22(A4),D5                    ; and the same denom
        BEQ.S     STDTEXT_NOTSAME_NO
STDTEXT_NOTSAME:
        MOVE.B    #$10,-(SP)                    ; opcode TxRatio
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)                      ; numer
        JSR       PutPicLong(PC)
        MOVE.L    D5,-(SP)                      ; denom
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.L    D7,$1E(A4)                    ; remember numer
        MOVE.L    D5,$22(A4)                    ; and denom
STDTEXT_NOTSAME_NO:
        MOVE.L    pnLoc(A3),D5                  ; the pen
        SUB.L     $26(A4),D5                    ; minus the pen recorded for the previous text
        MOVE.L    D5,D0
        ANDI.L    #$FF00FF00,D0                 ; the high byte of v and the high byte of h
        BEQ.S     SHORT                         ; both deltas are 0..255
        MOVE.B    #$28,-(SP)                    ; opcode LongText
        JSR       PutPicByte(PC)
        MOVE.L    pnLoc(A3),-(SP)               ; the full pnLoc
        JSR       PutPicLong(PC)
        BRA.S     TEXT2
SHORT:
        MOVE.L    D5,D0
        ANDI.L    #$FF0000,D0                   ; the low byte of v
        BNE.S     DV                            ; v is in 1..255
        MOVE.B    #$29,-(SP)                    ; opcode DHText
        JSR       PutPicByte(PC)
        BRA.S     STDTEXT_SHARE2
DV:
        TST.B     D5                            ; the low byte of h
        BNE.S     STDTEXT_DHDV                  ; h is in 1..255
        MOVE.B    #$2A,-(SP)                    ; opcode DVText
        JSR       PutPicByte(PC)
        BRA.S     SHARE1
STDTEXT_DHDV:
        MOVE.B    #$2B,-(SP)                    ; opcode DHDVText
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)                      ; dh
        JSR       PutPicByte(PC)
SHARE1:
        SWAP      D5                            ; dv moves into the low word
STDTEXT_SHARE2:
        MOVE.B    D5,-(SP)                      ; dh, or dv after SWAP
        JSR       PutPicByte(PC)
TEXT2:
        MOVE.B    D6,-(SP)                      ; the picture count is this low byte
        JSR       PutPicByte(PC)
        MOVE.L    dtxText(A6),-(SP)             ; the characters
        MOVE.W    D6,-(SP)                      ; PutPicData gets the full count
        JSR       PutPicData(PC)
        MOVEA.L   picSave(A3),A4                ; relock the picture state
        MOVEA.L   (A4),A4
        MOVE.L    pnLoc(A3),$26(A4)             ; the pen for the next text
STDTEXT_NOTPIC:
        MOVE.W    D6,-(SP)                      ; count
        MOVE.L    dtxText(A6),-(SP)             ; text
        MOVE.L    dtxNumer(A6),-(SP)            ; numer
        MOVE.L    dtxDenom(A6),-(SP)            ; denom
        JSR       DrText(PC)
STDTEXT_NOTPIC_RESTORE:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP                     ; count, text, numer and denom: 14 bytes
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallText                                                                                  $005D9C
;
; DrawChar, DrawString and DrawText come here. The count and the text are
; already on the stack. This pushes a numer and a denom of (1, 1) and jumps
; to the port's textProc, or to StdText when grafProcs is nil.
;
; In:    the count word and the text pointer, under the return address
; Out:   StdText or textProc removes the count, the text and both points
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawChar, DrawString and DrawText
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
CallText:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    #$10001,-(SP)                 ; denom (1, 1)
        MOVE.L    (SP),-(SP)                    ; numer, the same point
        MOVE.L    A0,-(SP)                      ; the return address under the two points
        MOVEA.L   (A5),A0                       ; the address of thePort
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0              ; grafProcs. Zero selects StdText
        LEA       StdText(PC),A0                ; StdText
        BEQ.S     CALLTEXT_CONT
        MOVEA.L   D0,A0                         ; the QDProcs record
        MOVEA.L   (A0),A0                       ; textProc, the first long
CALLTEXT_CONT:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TextFont                                                                                  $005DBC
;
; Stores the word under the return address into txFont of the current port.
; 68 is the offset of txFont. L_mPortWord does the store and drops the word.
;
; In:    4(SP)  the font number, a word
; Out:   txFont. The word is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, TextFont
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
TextFont:
        MOVEQ     #68,D0                        ; the offset of txFont
        JMP       L_mPortWord(PC)

;---------------------------------------------------------------------------------------------------
; TextFace                                                                                  $005DC2
;
; Stores the low byte of the style word into txFace of the current port.
;
; In:    4(SP)  the style, a word. The face is the byte at 5(SP)
; Out:   txFace. The word is removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, TextFace
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
TextFace:
        MOVEA.L   (A5),A0                       ; the address of thePort
        MOVEA.L   (A0),A0                       ; the port
        MOVE.B    5(SP),txFace(A0)              ; the low byte of the style word
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #2,SP                         ; drop the style word
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TextMode                                                                                  $005DD2
;
; Stores the word under the return address into txMode of the current port.
; 72 is the offset of txMode.
;
; In:    4(SP)  the mode, a word
; Out:   txMode. The word is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, TextMode
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
TextMode:
        MOVEQ     #72,D0                        ; the offset of txMode
        JMP       L_mPortWord(PC)

;---------------------------------------------------------------------------------------------------
; TextSize                                                                                  $005DD8
;
; Stores the word under the return address into txSize of the current port.
; 74 is the offset of txSize. A size of 0 asks for the font's natural size.
;
; In:    4(SP)  the size, a word
; Out:   txSize. The word is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, TextSize
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
TextSize:
        MOVEQ     #74,D0                        ; the offset of txSize
        JMP       L_mPortWord(PC)

;---------------------------------------------------------------------------------------------------
; SpaceExtra                                                                                $005DDE
;
; Stores the Fixed under the return address into spExtra of the current port.
; StdTxMeas scales it into fontAdj, and DrText adds that Fixed to each space.
;
; In:    4(SP)  the extra, a Fixed
; Out:   spExtra. The long is removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, SpaceExtra
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
SpaceExtra:
        MOVEA.L   (A5),A0                       ; the address of thePort
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    4(SP),spExtra(A0)             ; the Fixed extra
        MOVE.L    (SP)+,(SP)                    ; drop the long and return
        RTS

;---------------------------------------------------------------------------------------------------
; DrawChar                                                                                  $005DEC
;
; Draws the character under the return address at the pen, at scale 1.
; The count is 1. The text pointer is the address of the character byte.
;
; In:    4(SP)  the character, a word. The byte is at 5(SP)
; Out:   the word is removed. The pen moves by the character width
; Uses:  D0, A0, and what CallText uses
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawChar
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
DrawChar:
        MOVE.W    #1,-(SP)                      ; one character
        PEA       7(SP)                         ; the byte at 5(SP) on entry, past the return
        JSR       CallText(PC)
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #2,SP                         ; drop the character word
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawString                                                                                $005DFE
;
; Draws a Pascal string at the pen, at scale 1. The length byte is the count
; and the text pointer starts at the first character.
;
; In:    4(SP)  the string pointer
; Out:   the pointer is removed. The pen moves by the string width
; Uses:  D0, A0, and what CallText uses
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawString
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
DrawString:
        MOVEA.L   4(SP),A0                      ; the Pascal string
        CLR.W     D0
        MOVE.B    (A0)+,D0                      ; the length byte
        MOVE.W    D0,-(SP)                      ; the count
        MOVE.L    A0,-(SP)                      ; the characters after the length
        JSR       CallText(PC)
        MOVE.L    (SP)+,(SP)                    ; drop the string pointer and return
        RTS

;---------------------------------------------------------------------------------------------------
; DrawText                                                                                  $005E12
;
; Draws byteCount bytes from textBuf + firstByte at the pen, at scale 1.
;
; In:    4(SP)   byteCount, a word
;        6(SP)   firstByte, a word
;        8(SP)   textBuf
; Out:   the 8 bytes of arguments are removed
; Uses:  D0, A0, and what CallText uses
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawText
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
DrawText:
        MOVEA.L   8(SP),A0                      ; textBuf
        ADDA.W    6(SP),A0                      ; plus firstByte
        MOVE.W    4(SP),D0                      ; byteCount
        MOVE.W    D0,-(SP)                      ; the count
        MOVE.L    A0,-(SP)                      ; the first character
        JSR       CallText(PC)
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; textBuf, firstByte and byteCount: 8 bytes
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CharWidth                                                                                 $005E2C
;
; Returns the width of one character. The result word is pushed first, and
; that same word is the fake textBuf. firstByte 7 reaches past the result,
; TextWidth's return and CharWidth's return to the character byte.
;
; In:    4(SP)  the character, a word
;        6(SP)  the result word, pushed by the caller
; Out:   the result word. The character word is removed
; Uses:  D0, A0, and what TextWidth uses
; Doc:   Inside Macintosh Vol I, QuickDraw, CharWidth
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
CharWidth:
        CLR.W     -(SP)                         ; the result word, used as a fake textBuf
        MOVE.L    SP,-(SP)                      ; textBuf points at that word
        MOVE.W    #7,-(SP)                      ; firstByte 7 lands on the character at $17(A6)
        MOVE.W    #1,-(SP)                      ; one byte
        JSR       TextWidth(PC)
        MOVE.W    (SP)+,6(SP)                   ; the width goes into the caller's result
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #2,SP                         ; drop the character word
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StringWidth                                                                               $005E46
;
; Returns the width of a Pascal string. The stack is rearranged into the
; arguments of TextWidth, and TextWidth returns to the original caller.
;
; In:    4(SP)  the string pointer
;        under it, the result word
; Out:   the result word. The string pointer is removed
; Uses:  D0, A0, A1, and what TextWidth uses
; Doc:   Inside Macintosh Vol I, QuickDraw, StringWidth
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
StringWidth:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVEA.L   (SP)+,A0                      ; the Pascal string
        CLR.W     D0
        MOVE.B    (A0)+,D0                      ; the length
        MOVE.L    A0,-(SP)                      ; text past the length byte
        CLR.W     -(SP)                         ; firstByte 0
        MOVE.W    D0,-(SP)                      ; the count
        MOVE.L    A1,-(SP)                      ; TextWidth returns to StringWidth's caller
        JMP       TextWidth(PC)

;---------------------------------------------------------------------------------------------------
; TextWidth                                                                                 $005E5A
;
; Returns the width of byteCount bytes at textBuf + firstByte. The measure
; routine sees a scale of (1, 1) and writes back the scale that remains.
; The width it returns is then multiplied by numer.h and divided by denom.h.
;
; In:    8(A6)    byteCount
;        $A(A6)   firstByte
;        $C(A6)   textBuf
;        $10(A6)  the result word
; Out:   the result word. The three arguments are removed
; Uses:  D0, D1, A0, and what StdTxMeas uses
; Doc:   Inside Macintosh Vol I, QuickDraw, TextWidth
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
TextWidth:
        LINK.W    A6,#-$10                      ; numer, denom and a FontInfo
        CLR.W     $10(A6)                       ; the result word past the three arguments
        CLR.W     -(SP)                         ; the width slot for the measure call
        MOVE.W    8(A6),-(SP)                   ; the count
        BLE.S     TEXTWIDTH_CONT_2              ; a count of 0 or less leaves the result 0
        MOVEA.L   $C(A6),A0                     ; textBuf
        ADDA.W    $A(A6),A0                     ; plus firstByte
        MOVE.L    A0,-(SP)
        MOVE.L    #$10001,-$C(A6)               ; numer (1, 1). StdTxMeas overwrites it
        MOVE.L    #$10001,-$10(A6)              ; denom (1, 1)
        PEA       -$C(A6)                       ; pointer to numer
        PEA       -$10(A6)                      ; pointer to denom
        PEA       -8(A6)                        ; pointer to the FontInfo at -8(A6)
        MOVEA.L   (A5),A0                       ; the address of thePort
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0              ; grafProcs
        BNE.S     TEXTWIDTH_NO
        JSR       StdTxMeas(PC)                 ; an empty grafProcs selects StdTxMeas
        BRA.S     TEXTWIDTH_CONT
TEXTWIDTH_NO:
        MOVEA.L   D0,A0
        MOVEA.L   txMeasProc(A0),A0             ; txMeasProc
        JSR       (A0)
TEXTWIDTH_CONT:
        MOVE.W    (SP)+,D1                      ; the unscaled width
        MULU.W    -$A(A6),D1                    ; times numer.h
        DIVU.W    -$E(A6),D1                    ; divided by denom.h
        MOVE.W    D1,$10(A6)                    ; the caller's result
TEXTWIDTH_CONT_2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; textBuf, firstByte and byteCount: 8 bytes
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdTxMeas                                                                                 $005EBE
;
; Asks FMSwapFont for the font and returns the width of the text in pixels
; of that font, before the scale that remains. The numer and denom pointers
; receive that remaining scale. The FontInfo pointer receives ascent, descent,
; widMax and leading from the FMOutput bytes.
;
; FMInput is 16 bytes at -$10(A6): family, size, face, a byte that is $FF when
; pnVis is not negative, the port's device word, then numer and denom.
; fontPtr receives the FMOutput pointer. A nil font handle returns a width of 0.
;
; When spExtra is not zero, fontAdj becomes spExtra times (FMInput numer.h /
; denom.h) times (FMOutput denom.h / numer.h). DrText adds that Fixed to a space.
; Bit 13 of fontType and a zero extra use (widMax + extra) times the count.
; Otherwise each character takes the low byte of its offset-table word. A word
; of $FFFF, or a code outside firstChar..lastChar, uses the missing symbol,
; the character after lastChar. owTLoc counts words from the owTLoc field.
;
; In:    8(A6)    FontInfo pointer
;        $C(A6)   denom pointer
;        $10(A6)  numer pointer
;        $14(A6)  the characters
;        $18(A6)  the count, a word
;        $1A(A6)  the width result
; Out:   the width, the FontInfo and the two points. 18 bytes of arguments go
; Uses:  D0-D5, A0-A4. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, and the Font Manager FMSwapFont
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
StdTxMeas:
        LINK.W    A6,#-$14                      ; 16 bytes of FMInput and a Fixed at -$14
        MOVEM.L   D3-D7/A2-A4,-(SP)
        CLR.W     $1A(A6)                       ; the width result
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A3                       ; the port
        MOVE.L    spExtra(A3),fontAdj(A4)       ; fontAdj starts as spExtra
        LEA       -$10(A6),A1                   ; FMInput
        MOVE.W    txFont(A3),(A1)+              ; family, from txFont
        MOVE.W    txSize(A3),(A1)+              ; size, from txSize
        MOVE.B    txFace(A3),(A1)+              ; face
        TST.W     pnVis(A3)                     ; pnVis
        SPL.B     (A1)+                         ; $FF when pnVis is not negative
        MOVE.W    (A3),(A1)+                    ; device, the first word of the port
        MOVEA.L   $10(A6),A0                    ; the caller's numer pointer
        MOVE.L    (A0),(A1)+                    ; numer
        MOVEA.L   $C(A6),A0                     ; the caller's denom pointer
        MOVE.L    (A0),(A1)+                    ; denom
        CLR.L     -(SP)                         ; room for the FMOutput pointer
        PEA       -$10(A6)                      ; the FMInput
        JSR       SWAP_FONT_TRAMP(PC)
        MOVE.L    (SP),fontPtr(A4)              ; fontPtr, while A4 is still the globals
        MOVEA.L   (SP)+,A4                      ; A4 is the FMOutput record
        MOVEA.L   8(A6),A0                      ; the caller's FontInfo
        CLR.L     (A0)                          ; ascent and descent
        CLR.L     widMax(A0)                    ; widMax and leading
        TST.L     2(A4)                         ; the font handle
        BEQ.W     TEXTWIDTH_RETURN              ; a nil handle leaves the width at 0
        MOVE.B    $D(A4),ascent+1(A0)           ; FMOutput ascent into the low byte
        MOVE.B    $E(A4),descent+1(A0)          ; FMOutput descent
        MOVE.B    $F(A4),widMax+1(A0)           ; FMOutput widMax
        MOVE.B    $10(A4),D0                    ; FMOutput leading, a signed byte
        EXT.W     D0
        MOVE.W    D0,leading(A0)                ; the leading word
        MOVEA.L   $10(A6),A0                    ; numer pointer
        MOVE.L    $12(A4),(A0)                  ; the numer that still has to be applied
        MOVEA.L   $C(A6),A0                     ; denom pointer
        MOVE.L    $16(A4),(A0)                  ; the denom that still has to be applied
        MOVE.L    $4C(A3),D5                    ; spExtra
        BEQ.S     TEXTWIDTH_BODY                ; a zero extra needs no scaling
        CLR.L     -(SP)                         ; result of spExtra times the two ratios
        CLR.L     -(SP)                         ; result of the second ratio
        CLR.L     -(SP)                         ; result of the first ratio
        MOVE.W    -6(A6),-(SP)                  ; FMInput numer.h
        MOVE.W    -2(A6),-(SP)                  ; FMInput denom.h
        JSR       FixRatio(PC)                  ; numer.h / denom.h
        CLR.L     -(SP)
        MOVE.W    $18(A4),-(SP)                 ; FMOutput denom.h
        MOVE.W    $14(A4),-(SP)                 ; FMOutput numer.h
        JSR       FixRatio(PC)                  ; denom.h / numer.h of the font FMSwapFont chose
        JSR       FixMul(PC)                    ; the product of the two ratios
        MOVE.L    D5,-(SP)                      ; times spExtra
        JSR       FixMul(PC)
        MOVE.L    (SP)+,D5                      ; the scaled extra
        MOVEA.L   (A5),A0                       ; the globals
        MOVE.L    D5,fontAdj(A0)                ; fontAdj, the per-space Fixed DrText adds
TEXTWIDTH_BODY:
        MOVE.W    $18(A6),D2                    ; the count
        BLE.S     TEXTWIDTH_RETURN              ; a count of 0 or less leaves the width 0
        MOVEA.L   2(A4),A2                      ; the font handle
        MOVEA.L   (A2),A2                       ; the font record
        MOVE.B    $C(A4),D1                     ; FMOutput extra, added to every character
        EXT.W     D1
        TST.L     D5                            ; D5 is the scaled spExtra
        BNE.S     TEXTWIDTH_PER_CHAR            ; a nonzero extra has to visit each character
        MOVE.W    (A2),D0                       ; fontType
        ANDI.W    #$2000,D0                     ; bit 13: every character has widMax
        BEQ.S     TEXTWIDTH_PER_CHAR            ; clear: look up each character
        ADD.W     6(A2),D1                      ; the font's widMax
        MULS.W    D2,D1                         ; (widMax + extra) times the count
        BRA.W     TEXTWIDTH_DONE
TEXTWIDTH_PER_CHAR:
        CLR.L     -$14(A6)                      ; Fixed sum of the space extras
        MOVEA.L   $14(A6),A0                    ; the text
        MULS.W    D2,D1                         ; extra times the count
        MOVEA.L   A2,A1
        ADDA.W    $10(A2),A1                    ; owTLoc, a word count from the owTLoc field
        ADDA.W    $10(A2),A1                    ; a second add makes it a byte offset
        MOVE.W    2(A2),D3                      ; firstChar
        MOVE.W    4(A2),D4                      ; lastChar
        CLR.W     D0                            ; the high byte of each character stays 0
        BRA.S     TEXTWIDTH_LOOP_TEST
TEXTWIDTH_LOOP:
        MOVE.B    (A0)+,D0                      ; one character
        CMPI.B    #$20,D0                       ; a space
        BNE.S     TEXTWIDTH_NOTSPACE
        ADD.L     D5,-$14(A6)                   ; add the Fixed space extra
TEXTWIDTH_NOTSPACE:
        CMP.W     D4,D0                         ; past lastChar
        BLE.S     TEXTWIDTH_LOOKUP
TEXTWIDTH_USEMISSING:
        MOVE.W    D4,D0
        ADDQ.W    #1,D0                         ; the missing symbol is lastChar + 1
TEXTWIDTH_LOOKUP:
        SUB.W     D3,D0
        BLT.S     TEXTWIDTH_USEMISSING          ; below firstChar uses the missing symbol
        ADD.W     D0,D0                         ; a word index
        MOVE.W    $10(A1,D0.W),D0               ; the offset-table word
        CMPI.W    #$FFFF,D0                     ; $FFFF means the character is missing
        BEQ.S     TEXTWIDTH_USEMISSING
        ANDI.W    #$00FF,D0                     ; the width byte
        ADD.W     D0,D1                         ; add it to the running width
TEXTWIDTH_LOOP_TEST:
        DBF       D2,TEXTWIDTH_LOOP
        ADD.W     -$14(A6),D1                   ; the high word is the integer part of the Fixed
TEXTWIDTH_DONE:
        MOVE.W    D1,$1A(A6)                    ; the width
TEXTWIDTH_RETURN:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0012,SP                     ; info, the two points, text and count: 18 bytes
        JMP       (A0)
SWAP_FONT_TRAMP:
        JMP       FMSwapFont(PC)                ; FMSwapFont

;---------------------------------------------------------------------------------------------------
; GetFontInfo                                                                               $00600E
;
; Fills the caller's FontInfo from the current font at scale 1. The measure
; routine is called with a count of 0 and nil text, so it selects the font
; and fills the record. The width it returns is dropped.
;
; FMOutput extra is added to widMax. A nonzero shadow byte adds 1 to ascent
; and adds itself to descent. When the measure routine leaves numer different
; from denom, ascent, descent and leading scale by numer.v / denom.v and
; widMax scales by numer.h / denom.h.
;
; In:    8(A6)  the FontInfo pointer
; Out:   the FontInfo. The pointer is removed
; Uses:  D0, A0, A1, and what StdTxMeas uses
; Doc:   Inside Macintosh Vol I, QuickDraw, GetFontInfo
; Apple: QuickDraw 1984: Text.a
;---------------------------------------------------------------------------------------------------
GetFontInfo:
        LINK.W    A6,#-8
        MOVE.L    #$10001,-4(A6)                ; numer (1, 1)
        MOVE.L    #$10001,-8(A6)                ; denom (1, 1)
        CLR.L     -(SP)                         ; a width word and a count word, both 0
        CLR.L     -(SP)                         ; nil text
        PEA       -4(A6)                        ; numer
        PEA       -8(A6)                        ; denom
        MOVE.L    8(A6),-(SP)                   ; the caller's FontInfo
        MOVEA.L   (A5),A0                       ; the address of thePort
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0              ; grafProcs
        LEA       StdTxMeas(PC),A0              ; StdTxMeas
        BEQ.S     GETFONTINFO_USESTD
        MOVEA.L   D0,A0                         ; the QDProcs record
        MOVEA.L   txMeasProc(A0),A0             ; txMeasProc
GETFONTINFO_USESTD:
        JSR       (A0)
        TST.W     (SP)+                         ; drop the width. The FontInfo stays filled
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   fontPtr(A0),A0                ; fontPtr is the FMOutput pointer
        MOVEA.L   8(A6),A1                      ; the caller's FontInfo
        MOVE.B    $C(A0),D0                     ; FMOutput extra
        EXT.W     D0
        ADD.W     D0,widMax(A1)                 ; add it to widMax
        CLR.W     D0
        MOVE.B    $B(A0),D0                     ; FMOutput shadow
        BEQ.S     GETFONTINFO_USESTD_SKIP_3     ; a zero shadow leaves ascent and descent
        ADDQ.W    #1,(A1)                       ; one more row of ascent
        ADD.W     D0,descent(A1)                ; the shadow depth goes into descent
GETFONTINFO_USESTD_SKIP_3:
        MOVE.L    -4(A6),D0                     ; numer, which StdTxMeas may have replaced
        CMP.L     -8(A6),D0                     ; denom
        BEQ.S     GETFONTINFO_USESTD_CONT       ; equal points mean the remaining scale is 1
        MOVE.W    (A1),D0                       ; ascent
        MULU.W    -4(A6),D0                     ; times numer.v
        DIVU.W    -8(A6),D0                     ; divided by denom.v
        MOVE.W    D0,(A1)+
        MOVE.W    (A1),D0                       ; descent
        MULU.W    -4(A6),D0                     ; times numer.v
        DIVU.W    -8(A6),D0                     ; divided by denom.v
        MOVE.W    D0,(A1)+
        MOVE.W    (A1),D0                       ; widMax
        MULU.W    -2(A6),D0                     ; times numer.h
        DIVU.W    -6(A6),D0                     ; divided by denom.h
        MOVE.W    D0,(A1)+
        MOVE.W    (A1),D0                       ; leading
        MULU.W    -4(A6),D0                     ; times numer.v
        DIVU.W    -8(A6),D0                     ; divided by denom.v
        MOVE.W    D0,(A1)+
GETFONTINFO_USESTD_CONT:
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; drop the FontInfo pointer and return
        RTS
