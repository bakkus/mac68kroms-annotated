; StdText.s
; The standard routine for text
;
; This introduction is about the 11 files from StdText.s to DrText.s.
;
; These files draw and measure text. The font comes from the Font Manager (FontManager.s). The text
; starts at the pen, and all of it goes on one line. TextEdit (TEXTEDIT.s) divides a text into
; lines. InitCursor.s explains the port and grafProcs.
;
; HOW A TEXT GETS TO THE SCREEN. DrawChar, DrawString and DrawText go to CallText. It calls the text
; routine of the port with a scale of 1:1. This is StdText, if grafProcs is 0. StdText divides the
; text into parts of 255 characters or less. It records each part in an open picture, and calls
; DrText. DrText measures the part, draws it, and moves the pen. It measures with the routine of the
; trap _StdTxMeas, also if grafProcs has a different one.
;
; THE FONT MANAGER. StdTxMeas and MeasureText put the font, the size, the face, the device and the
; scale into a record, and call FMSwapFont through JSwapFont. The answer has 2 parts:
;
;     - The output record has the handle of the font. StdTxMeas keeps its address in fontPtr. The
;       record also has the values for bold, italic, underline and shadow, and the scale that
;       stays to do.
;     - WidthPtr points to 256 widths, one for each character code, as Fixed numbers. The width of
;       the space character includes spExtra.
;
; FMSwapFont can load a font, and then the blocks in the heap can move. Thus each call here that
; measures or draws text can move memory.
;
; THE SCALE. The arguments numer and denom are 2 points, and give the scale for the text. FMSwapFont
; selects a font for the size and the scale. StdTxMeas then changes the 2 points into the scale that
; stays. TextWidth, MeasureText and GetFontInfo multiply their results by it. In DrText, StretchBits
; applies it to the pixels.
;
; THE FONT RECORD. DrText uses these fields and tables:
;
;     0       fFontType: bit 0 = there is a height table, bit 1 = there is a width table
;     2, 4    fFirstChar and fLastChar
;     8       fKernMax, where the first pixel of a character can be, relative to the pen
;     $E      fFRectHeight, the number of rows
;     $10     fOWTLoc, the number of words from here to the offset table
;             (in the Portable, fNDescent at $A has the high word, if it is not negative)
;     $12     fAscent, and fDescent at $14
;     $18     fRowWords, the number of words in a row of the font bitmap
;     $1A     the font bitmap, with all characters side by side
;     then    the location table: the left side of each character in the bitmap, one word each
;     fOWTLoc the offset table: the high byte is the distance of the character from fKernMax, the
;             low byte its width. A negative word: the character is not in the font
;     then    the width table, if there is one. DrText does not use it
;     then    the height table, if there is one: the first row and the number of rows
;
; HOW DRTEXT DRAWS. DrText can write the characters directly into the bitmap of the port. This is
; fast, but only possible for the mode srcOr without a style and without a scale. The area of the
; text that shows must be a rectangle. In the color plane, the text must be black on white.
;
; For all other text, DrText gets a buffer on the stack. If the stack is too small, it divides the
; text into 2 parts, and calls DrText for each part. It draws the characters into the buffer. Then
; it adds bold, italic, underline, and outline or shadow, in this sequence. StretchBits moves the
; buffer to the port. The loop .NEXTCH draws the characters in the 2 conditions. Without a buffer,
; dtxBufStart is an address in the bitmap.
;
; WHERE TO START. Read CallText, StdTxMeas and TextWidth first. Then read DrText up to .fast, and
; its loop from .NEXTCH to .STRDONE. The styles start at .style.
;
; FAULTS. StdText has a fault.

;---------------------------------------------------------------------------------------------------
; StdText
;
; The standard routine for text. If a picture is open, it records the text. Then it draws the text
; with DrText. The text can have more than 255 characters, but a picture has only one byte for the
; number. Thus the routine does the work in parts of 255 characters.
;
; The picture record picSave keeps the attributes of the last text. The routine records an attribute
; only if it is different from the last one. After each PutPic call it must get the address of the
; record again, because the record is a relocatable block.
;
; The short opcodes for the position have a bug. One SUB.L subtracts the vertical and the horizontal
; coordinate together. If h was negative for the last text and is 0 or more for this one, the low
; word gives a borrow to the high word. Then the vertical distance in the picture is 1 too small.
; DrawPicture adds it to the last position (PicItem, .TEXTOP) and draws the text 1 pixel too high,
; until a text has the full position. A text that is not below the last one has no error: the
; distance is then negative, and the routine records the full position.
;
; In:    4(SP).L  denom, a Point: the denominator of the scale
;        8(SP).L  numer, a Point: the numerator of the scale
;        12(SP).L  the address of the characters
;        16(SP).W  the number of characters
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:39-223
;---------------------------------------------------------------------------------------------------
StdText:
        LINK.W    A6,#-4                        ; 4 bytes that no code uses (TXLOC of Apple)
        MOVEM.L   D5-D7/A3-A4,-(SP)
TXTLOOP:
        MOVE.W    dtxCount(A6),D6
        BLE.W     GOHOME_StdText                ; no characters
        ; Use at most 255 characters in this part.
        CMPI.W    #$FF,D6
        BLE.S     StdText.COUNTOK
        MOVE.W    #$FF,D6
StdText.COUNTOK:
        JSR       CheckPic(PC)                  ; also sets A3 = the port and records changes of color, origin and clip region
        BLE.W     StdDraw_StdText               ; no picture is open, or pnVis is less than -1
        ; A picture is open. Record the attributes that are different from those of the last text.
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    txFont(A3),D7
        CMP.W     picTxFont(A4),D7
        BEQ.S     StdText.FONTOK
        MOVEQ     #opTxFont,D0
        JSR       DPutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxFont(A4)
StdText.FONTOK:
        MOVE.B    txFace(A3),D7
        CMP.B     picTxFace(A4),D7
        BEQ.S     StdText.FACEOK
        MOVEQ     #opTxFace,D0
        JSR       DPutPicByte(PC)
        MOVE.B    D7,D0
        JSR       DPutPicByte(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.B    D7,picTxFace(A4)
StdText.FACEOK:
        MOVE.W    txMode(A3),D7
        CMP.W     picTxMode(A4),D7
        BEQ.S     StdText.MODEOK
        MOVEQ     #opTxMode,D0
        JSR       DPutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxMode(A4)
StdText.MODEOK:
        MOVE.W    txSize(A3),D7
        CMP.W     picTxSize(A4),D7
        BEQ.S     StdText.SIZEOK
        MOVEQ     #opTxSize,D0
        BSR.S     JDPutPicByte
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxSize(A4)
StdText.SIZEOK:
        MOVE.L    spExtra(A3),D7
        CMP.L     picSpExtra(A4),D7
        BEQ.S     StdText.SPOK
        MOVEQ     #opSpExtra,D0
        BSR.S     JDPutPicByte
        MOVE.L    D7,-(SP)
        BSR.S     JPutPicLong
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,picSpExtra(A4)
StdText.SPOK:
        MOVE.L    dtxNumer(A6),D7               ; is the scale the same?
        MOVE.L    dtxDenom(A6),D5
        CMP.L     picTxNumer(A4),D7
        BNE.S     StdText.NOTSAME
        CMP.L     picTxDenom(A4),D5
        BEQ.S     StdText.NUMEROK
StdText.NOTSAME:
        MOVEQ     #opTxRatio,D0
        BSR.S     JDPutPicByte
        MOVE.L    D7,-(SP)
        BSR.S     JPutPicLong
        MOVE.L    D5,-(SP)
        BSR.S     JPutPicLong
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,picTxNumer(A4)
        MOVE.L    D5,picTxDenom(A4)
        ; Record the position. There are 4 opcodes: one with the full position, and 3 with the
        ; distance from the last text.
StdText.NUMEROK:
        MOVE.L    pnLoc(A3),D5
        SUB.L     picTxLoc(A4),D5               ; D5 = the distance from the last text, v and h
        MOVE.L    D5,D0
        ANDI.L    #$FF00FF00,D0                 ; the 2 distances must be from 0 to 255
        BEQ.S     SHORT_StdText                 ; they are: use a short opcode
        MOVEQ     #opLongText,D0
        BSR.S     JDPutPicByte
        MOVE.L    pnLoc(A3),-(SP)               ; the full position
        BSR.S     JPutPicLong
        BRA.S     TEXT2_StdText

;---------------------------------------------------------------------------------------------------
; JDPutPicByte
;
; Jumps to DPutPicByte, which records the byte in D0. StdText can get here with a short BSR.S, and
; that makes each call 2 bytes smaller.
;
; In:    D0.B  the byte
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Name:  Apple, QuickDraw/Classic/Text.m.a:670
; Apple: QuickDraw/Classic/Text.m.a:670-675
;
;---------------------------------------------------------------------------------------------------
JDPutPicByte:
        JMP       DPutPicByte(PC)

;---------------------------------------------------------------------------------------------------
; JPutPicLong
;
; Jumps to PutPicLong, which records a long word. StdText gets here with a BSR.S. The code after it
; is the end of StdText.
;
; In:    4(SP).L  the long word
; Out:   none. PutPicLong removes the argument
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Name:  Apple, QuickDraw/Classic/Text.m.a:676
; Apple: QuickDraw/Classic/Text.m.a:676-681
;---------------------------------------------------------------------------------------------------
JPutPicLong:
        JMP       PutPicLong(PC)
SHORT_StdText:
        ; Use the shortest of the 3 opcodes.
        MOVE.L    D5,D0
        ANDI.L    #$FF0000,D0                   ; the vertical distance
        BNE.S     JPutPicLong.DV
        MOVEQ     #opDHText,D0                  ; 0: only the horizontal distance
        BSR.S     JDPutPicByte
        BRA.S     JPutPicLong.SHARE2
JPutPicLong.DV:
        TST.B     D5                            ; the horizontal distance
        BNE.S     JPutPicLong.DHDV
        MOVEQ     #opDVText,D0                  ; 0: only the vertical distance
        BSR.S     JDPutPicByte
        BRA.S     JPutPicLong.SHARE1
JPutPicLong.DHDV:
        MOVEQ     #opDHDVText,D0
        BSR.S     JDPutPicByte
        MOVE.B    D5,D0
        BSR.S     JDPutPicByte                  ; the horizontal distance
JPutPicLong.SHARE1:
        SWAP      D5                            ; the vertical distance to the low word
JPutPicLong.SHARE2:
        MOVE.B    D5,D0                         ; the last byte
        BSR.S     JDPutPicByte
TEXT2_StdText:
        ; Record the characters.
        MOVE.B    D6,D0                         ; the number of characters
        BSR.S     JDPutPicByte
        MOVE.L    dtxText(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    pnLoc(A3),picTxLoc(A4)        ; the base for the next text
StdDraw_StdText:
        ; Draw this part. DrText also moves the pen.
        MOVE.W    D6,-(SP)
        MOVE.L    dtxText(A6),-(SP)
        MOVE.L    dtxNumer(A6),-(SP)
        MOVE.L    dtxDenom(A6),-(SP)
        JSR       DrText(PC)
        SUB.W     D6,dtxCount(A6)
        BLE.S     GOHOME_StdText                ; all characters are complete
        MOVEA.L   dtxText(A6),A0
        ADDA.W    D6,A0                         ; the next part
        MOVE.L    A0,dtxText(A6)
        BRA.W     TXTLOOP
GOHOME_StdText:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$E,SP
        JMP       (A0)
