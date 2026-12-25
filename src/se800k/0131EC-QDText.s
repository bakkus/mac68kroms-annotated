; 0131EC-QDText.s
; QuickDraw: text (Text.a, DrawText.a)
; $0131EC-$013DD8
;
; This file draws and measures text. The font comes from the Font Manager (019150-FontMgr.s). The
; text starts at the pen, and all of it goes on one line. TextEdit (0106E4-TextEdit.s) divides a
; text into lines. 0129FC-QDUtil.s explains the port and grafProcs.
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
; stays. TextWidth multiplies the width by it. In DrText, StretchBits applies it to the pixels.
;
; THE FONT RECORD. DrText uses these fields and tables:
;
;     0       fFontType: bit 0 = there is a height table, bit 1 = there is a width table
;     2, 4    fFirstChar and fLastChar
;     8       fKernMax, where the first pixel of a character can be, relative to the pen
;     $E      fFRectHeight, the number of rows
;     $10     fOWTLoc, the number of words from here to the offset table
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
; buffer to the port. The loop .nextChar draws the characters in the 2 conditions. Without a buffer,
; dtxBufStart is an address in the bitmap.
;
; WHERE TO START. Read CallText, StdTxMeas and TextWidth first. Then read DrText up to .fast, and
; its loop from .nextChar to .textEnd. The styles start at .style.
;
; FAULTS. StdText, StdTxMeas and DrText have faults.

;---------------------------------------------------------------------------------------------------
; StdText                                                                                   $0131EC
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
; DrawPicture adds it to the last position ($018626) and draws the text 1 pixel too high, until a
; text has the full position.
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
StdTextLoop:
        MOVE.W    dtxCount(A6),D6
        BLE.W     StdTextDone                   ; no characters
        ; Use at most 255 characters in this part.
        CMPI.W    #$FF,D6
        BLE.S     StdText.partOK
        MOVE.W    #$FF,D6
StdText.partOK:
        JSR       CheckPic(PC)                  ; also sets A3 = the port and records changes of color, origin and clip region
        BLE.W     StdTextDraw                   ; no picture is open, or a program hid the pen one more time
        ; A picture is open. Record the attributes that are different from those of the last text.
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    txFont(A3),D7
        CMP.W     picTxFont(A4),D7
        BEQ.S     StdText.face
        MOVEQ     #opTxFont,D0
        JSR       DPutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxFont(A4)
StdText.face:
        MOVE.B    txFace(A3),D7
        CMP.B     picTxFace(A4),D7
        BEQ.S     StdText.mode
        MOVEQ     #opTxFace,D0
        JSR       DPutPicByte(PC)
        MOVE.B    D7,D0
        JSR       DPutPicByte(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.B    D7,picTxFace(A4)
StdText.mode:
        MOVE.W    txMode(A3),D7
        CMP.W     picTxMode(A4),D7
        BEQ.S     StdText.size
        MOVEQ     #opTxMode,D0
        JSR       DPutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxMode(A4)
StdText.size:
        MOVE.W    txSize(A3),D7
        CMP.W     picTxSize(A4),D7
        BEQ.S     StdText.extra
        MOVEQ     #opTxSize,D0
        BSR.S     JDPutPicByte
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxSize(A4)
StdText.extra:
        MOVE.L    spExtra(A3),D7
        CMP.L     picSpExtra(A4),D7
        BEQ.S     StdText.ratio
        MOVEQ     #opSpExtra,D0
        BSR.S     JDPutPicByte
        MOVE.L    D7,-(SP)
        BSR.S     JPutPicLong
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,picSpExtra(A4)
StdText.ratio:
        MOVE.L    dtxNumer(A6),D7
        MOVE.L    dtxDenom(A6),D5
        CMP.L     picTxNumer(A4),D7
        BNE.S     StdText.newRatio
        CMP.L     picTxDenom(A4),D5
        BEQ.S     StdText.position
StdText.newRatio:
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
StdText.position:
        MOVE.L    pnLoc(A3),D5
        SUB.L     picTxLoc(A4),D5               ; D5 = the distance from the last text, v and h
        MOVE.L    D5,D0
        ANDI.L    #$FF00FF00,D0                 ; the 2 distances must be from 0 to 255
        BEQ.S     StdTextShort                  ; they are: use a short opcode
        MOVEQ     #opLongText,D0
        BSR.S     JDPutPicByte
        MOVE.L    pnLoc(A3),-(SP)               ; the full position
        BSR.S     JPutPicLong
        BRA.S     StdTextChars

;---------------------------------------------------------------------------------------------------
; JDPutPicByte                                                                              $0132FA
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
; JPutPicLong                                                                               $0132FE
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
StdTextShort:
        ; Use the shortest of the 3 opcodes.
        MOVE.L    D5,D0
        ANDI.L    #$FF0000,D0                   ; the vertical distance
        BNE.S     JPutPicLong.vertical
        MOVEQ     #opDHText,D0                  ; 0: only the horizontal distance
        BSR.S     JDPutPicByte
        BRA.S     JPutPicLong.putLast
JPutPicLong.vertical:
        TST.B     D5                            ; the horizontal distance
        BNE.S     JPutPicLong.both
        MOVEQ     #opDVText,D0                  ; 0: only the vertical distance
        BSR.S     JDPutPicByte
        BRA.S     JPutPicLong.putV
JPutPicLong.both:
        MOVEQ     #opDHDVText,D0
        BSR.S     JDPutPicByte
        MOVE.B    D5,D0
        BSR.S     JDPutPicByte                  ; the horizontal distance
JPutPicLong.putV:
        SWAP      D5                            ; the vertical distance to the low word
JPutPicLong.putLast:
        MOVE.B    D5,D0
        BSR.S     JDPutPicByte
StdTextChars:
        ; Record the characters.
        MOVE.B    D6,D0                         ; the number of characters
        BSR.S     JDPutPicByte
        MOVE.L    dtxText(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    pnLoc(A3),picTxLoc(A4)        ; the base for the next text
StdTextDraw:
        ; Draw this part. DrText also moves the pen.
        MOVE.W    D6,-(SP)
        MOVE.L    dtxText(A6),-(SP)
        MOVE.L    dtxNumer(A6),-(SP)
        MOVE.L    dtxDenom(A6),-(SP)
        JSR       DrText(PC)
        SUB.W     D6,dtxCount(A6)
        BLE.S     StdTextDone                   ; all characters are complete
        MOVEA.L   dtxText(A6),A0
        ADDA.W    D6,A0                         ; the next part
        MOVE.L    A0,dtxText(A6)
        BRA.W     StdTextLoop
StdTextDone:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$E,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallText                                                                                  $013378
;
; Draws text with the text routine of the current port. If the port has no grafProcs, it uses
; StdText. The scale is 1:1. The routine puts the 2 scale arguments below the arguments of the
; caller, and jumps. Thus the text routine returns to the caller of CallText and removes all 4
; arguments.
;
; In:    4(SP).L  the address of the characters
;        8(SP).W  the number of characters
; Out:   none. The text routine removes the arguments
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:227-244
;---------------------------------------------------------------------------------------------------
CallText:
        MOVEA.L   (SP)+,A0
        MOVE.L    #$10001,-(SP)                 ; numer = 1,1
        MOVE.L    (SP),-(SP)                    ; denom = 1,1
        MOVE.L    A0,-(SP)                      ; the return address
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdText,A0                   ; the trap table has the address, thus a patch of the trap is also in use here
        BEQ.S     CallText.call                 ; no grafProcs. MOVEA does not change the condition codes, this is the result for D0
        MOVEA.L   D0,A0
        MOVEA.L   textProc(A0),A0
CallText.call:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TextFace                                                                                  $013398
;
; Sets the style of the text in the current port. A Style is one byte, in the low byte of the word
; on the stack.
;
; In:    4(SP).W  the style, in the low byte
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw 1984: Text.a:248-258
;---------------------------------------------------------------------------------------------------
TextFace:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.B    5(SP),txFace(A0)
        BRA.S     TextPop2

;---------------------------------------------------------------------------------------------------
; DrawChar                                                                                  $0133A4
;
; Draws one character at the pen. It makes no copy: the argument on the stack is the text, with 1 as
; the number of characters.
;
; In:    4(SP).W  the character, in the low byte
; Out:   none. The routine removes the argument
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:263-269
;---------------------------------------------------------------------------------------------------
DrawChar:
        MOVE.W    #1,-(SP)
        PEA       7(SP)                         ; the low byte of the argument: 5(SP) at the entry
        JSR       CallText(PC)
        BRA.S     TextPop2

;---------------------------------------------------------------------------------------------------
; CharWidth                                                                                 $0133B2
;
; Gives the width of a character in pixels. The argument on the stack is the text for TextWidth. The
; offset 7 starts at the word for the result.
;
; In:    4(SP).W  the character, in the low byte
; Out:   (SP).W  the width
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw 1984: Text.a:274-284
;---------------------------------------------------------------------------------------------------
CharWidth:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    SP,-(SP)                      ; textBuf = this space
        MOVE.L    #$10007,-(SP)                 ; byteCount = 1 and firstByte = 7
        JSR       TextWidth(PC)
        MOVE.W    (SP)+,6(SP)                   ; into the space for the result of CharWidth
TextPop2:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TextFont                                                                                  $0133CA
;
; Sets the font number of the current port. The Font Manager looks for the font only when the
; program draws or measures text.
;
; In:    4(SP).W  the font number
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Text.a:288-297
;---------------------------------------------------------------------------------------------------
TextFont:
        MOVEQ     #txFont,D0
        BRA.S     TextToPort

;---------------------------------------------------------------------------------------------------
; TextMode                                                                                  $0133CE
;
; Sets the transfer mode for text in the current port.
;
; In:    4(SP).W  the mode
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Text.a:302-306
;---------------------------------------------------------------------------------------------------
TextMode:
        MOVEQ     #txMode,D0
        BRA.S     TextToPort

;---------------------------------------------------------------------------------------------------
; TextSize                                                                                  $0133D2
;
; Sets the size of the text in the current port.
;
; In:    4(SP).W  the size in points, 0 = the standard size
; Out:   none. PortWord removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Text.a:311-315
;---------------------------------------------------------------------------------------------------
TextSize:
        MOVEQ     #txSize,D0
TextToPort:
        JMP       PortWord(PC)

;---------------------------------------------------------------------------------------------------
; SpaceExtra                                                                                $0133D8
;
; Sets the width that the Font Manager adds to each space character in the current port.
;
; In:    4(SP).L  the width in pixels, a Fixed number
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw 1984: Text.a:318-328
;---------------------------------------------------------------------------------------------------
SpaceExtra:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    4(SP),spExtra(A0)
        BRA.S     TextPop4

;---------------------------------------------------------------------------------------------------
; DrawString                                                                                $0133E4
;
; Draws a Pascal string at the pen.
;
; In:    4(SP).L  the address of the string
; Out:   none. The routine removes the argument
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:333-342
;---------------------------------------------------------------------------------------------------
DrawString:
        MOVEA.L   4(SP),A0
        CLR.W     D0
        MOVE.B    (A0)+,D0                      ; the length byte
        MOVE.W    D0,-(SP)
        MOVE.L    A0,-(SP)
        JSR       CallText(PC)
        BRA.S     TextPop4

;---------------------------------------------------------------------------------------------------
; DrawText                                                                                  $0133F6
;
; Draws some characters of a text at the pen.
;
; In:    4(SP).W  the number of characters
;        6(SP).W  the offset of the first character, from -32768 to 32767
;        8(SP).L  the address of the text
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:347-357
;---------------------------------------------------------------------------------------------------
DrawText:
        MOVEA.L   8(SP),A0
        ADDA.W    6(SP),A0
        MOVE.W    4(SP),-(SP)
        MOVE.L    A0,-(SP)
        JSR       CallText(PC)
        MOVE.L    (SP)+,(SP)                    ; remove 4 of the 8 bytes of arguments
TextPop4:
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; StringWidth                                                                               $01340E
;
; Gives the width of a Pascal string in pixels. It changes the argument into the 3 arguments of
; TextWidth, and the code continues there.
;
; In:    4(SP).L  the address of the string
; Out:   (SP).W  the width
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw 1984: Text.a:360-373
;---------------------------------------------------------------------------------------------------
StringWidth:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        CLR.W     D0
        MOVE.B    (A0)+,D0                      ; the length byte
        MOVE.L    A0,-(SP)
        CLR.W     -(SP)                         ; firstByte = 0
        MOVE.W    D0,-(SP)                      ; byteCount
        MOVE.L    A1,-(SP)

;---------------------------------------------------------------------------------------------------
; TextWidth                                                                                 $01341E
;
; Gives the width of some characters in pixels. It calls the measure routine of the current port, or
; StdTxMeas. That routine gives the width before the scale, and TextWidth multiplies by the scale.
;
; The routine cuts the fraction of the result. The source of 1984 adds a half of the denominator
; first and gets the nearest integer (Text.a:425-427). This ROM does not.
;
; In:    4(SP).W  the number of characters
;        6(SP).W  the offset of the first character
;        8(SP).L  the address of the text
; Out:   (SP).W  the width, 0 if the number of characters is 0 or negative
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw 1984: Text.a:377-430
;---------------------------------------------------------------------------------------------------
TextWidth:
        LINK.W    A6,#-$10
        CLR.W     twdResult(A6)
        CLR.W     -(SP)                         ; space for the result of the measure routine
        MOVE.W    twdCount(A6),-(SP)
        BLE.S     TextWidth.done                ; no characters. UNLK removes the words on the stack
        MOVEA.L   twdText(A6),A0
        ADDA.W    twdFirst(A6),A0
        MOVE.L    A0,-(SP)
        MOVE.L    #$10001,D0                    ; a scale of 1:1
        MOVE.L    D0,-twdNumer(A6)
        MOVE.L    D0,-twdDenom(A6)
        PEA       -twdNumer(A6)                 ; numer and denom can change
        PEA       -twdDenom(A6)
        PEA       -twdInfo(A6)                  ; a FontInfo record that nothing reads
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdTxMeas,A0
        BEQ.S     TextWidth.call                ; no grafProcs: use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   txMeasProc(A0),A0
TextWidth.call:
        JSR       (A0)
        MOVE.W    (SP)+,D1
        MOVE.W    h-twdNumer(A6),D0             ; the horizontal numerator
        MOVE.W    h-twdDenom(A6),D2             ; the horizontal denominator
        CMP.W     D2,D0
        BEQ.S     TextWidth.result              ; no scale
        MULU.W    D0,D1
        DIVU.W    D2,D1
TextWidth.result:
        MOVE.W    D1,twdResult(A6)
TextWidth.done:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdTxMeas                                                                                 $013486
;
; The standard routine that measures text. It gets the font of the current port from the Font
; Manager, and adds the widths of the characters. The width does not include the scale: the routine
; gives the scale to the caller, which must use it.
;
; The routine also writes 2 values into the QuickDraw globals. fontPtr is the address of the output
; record of the Font Manager, for DrText and GetFontInfo. fontAdj is the width with its fraction. No
; code in this ROM reads it by its name.
;
; In:    4(SP).L  the address of a FontInfo record
;        8(SP).L  the address of denom, a Point
;        12(SP).L  the address of numer, a Point
;        16(SP).L  the address of the characters
;        20(SP).W  the number of characters
; Out:   (SP).W  the width in pixels, before the scale
;        numer, denom  the scale that stays to do, after the Font Manager selected a size
;        FontInfo  ascent, descent, widMax and leading, before the scale
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw 1984: Text.a:435-512
;---------------------------------------------------------------------------------------------------
StdTxMeas:
        LINK.W    A6,#-$10
        MOVE.L    A4,-(SP)
        MOVEA.L   GrafGlobals(A5),A4
        MOVEA.L   thePort(A4),A0
        ; Get the font from the Font Manager.
        LEA       -stmInput(A6),A1              ; a font input record
        MOVE.W    txFont(A0),(A1)+
        MOVE.W    txSize(A0),(A1)+
        MOVE.B    txFace(A0),(A1)+
        ST        (A1)+                         ; fmInNeedBits: the bitmaps of the font are necessary
        MOVE.W    device(A0),(A1)+
        MOVEA.L   stmNumer(A6),A0
        MOVE.L    (A0),(A1)+                    ; fmInNumer
        MOVEA.L   stmDenom(A6),A0
        MOVE.L    (A0),(A1)+                    ; fmInDenom
        CLR.L     -(SP)
        PEA       -stmInput(A6)
        MOVEA.L   JSwapFont,A0
        JSR       (A0)                          ; FMSwapFont
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,fontPtr(A4)                ; DrText reads it
        ; Fill the FontInfo record. The output record has bytes, and FontInfo has words.
        MOVEA.L   stmInfo(A6),A0
        CLR.L     (A0)
        CLR.L     widMax(A0)
        MOVE.B    fmOutAscent(A1),ascent+1(A0)
        MOVE.B    fmOutDescent(A1),descent+1(A0)
        MOVE.B    fmOutWidMax(A1),widMax+1(A0)
        MOVE.B    fmOutLeading(A1),D0
        EXT.W     D0                            ; leading can be negative
        MOVE.W    D0,leading(A0)
        MOVEA.L   stmNumer(A6),A0
        MOVE.L    fmOutNumer(A1),(A0)
        MOVEA.L   stmDenom(A6),A0
        MOVE.L    fmOutDenom(A1),(A0)
        ; Add the widths of the characters.
        MOVEA.L   stmText(A6),A0
        MOVEA.L   WidthPtr,A1                   ; 256 widths, Fixed
        MOVEQ     #0,D1
        MOVE.W    stmCount(A6),D2
        BRA.S     StdTxMeas.test
StdTxMeas.nextChar:
        CLR.W     D0
        MOVE.B    (A0)+,D0
        LSL.W     #2,D0
        ADD.L     0(A1,D0.W),D1                 ; add the width of this character
StdTxMeas.test:
        DBF       D2,StdTxMeas.nextChar
        MOVE.L    D1,fontAdj(A4)
        ; A fault: this removes the fraction, but DrText uses the nearest pixel ($0139A6). Thus the
        ;          measured width can be 1 pixel less than the drawn text. A text in 2 parts can
        ;          then have a different length than the same text in 1 part.
        SWAP      D1                            ; the integer part
        MOVE.W    D1,stmResult(A6)
        MOVEA.L   (SP)+,A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MeasureText                                                                               $01352C
;
; Gives the position of each character of a text. Thus a program can find the character below the
; mouse with one call. The table has one more entry than the text: the last entry is the width of
; the text.
;
; If the port has its own measure routine, MeasureText calls it one time for each entry, through
; TextWidth. That is slow. Apple's source gives the reason: Macintosh Pascal of Think draws styles
; in TextEdit with these routines (PatchPlusROM.a:771-775).
;
; In:    4(SP).L  the address of the table: one word for each character, and one more
;        8(SP).L  the address of the characters
;        12(SP).W  the number of characters
; Out:   the table. The routine removes the arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: Patches/PatchPlusROM.a:764-831, QuickDraw 1984: Text.a:517-592
;---------------------------------------------------------------------------------------------------
MeasureText:
        LINK.W    A6,#-$10
        MOVEM.L   D3-D6/A2-A4,-(SP)
        MOVEA.L   mtxText(A6),A2                ; the characters
        MOVEA.L   mtxTable(A6),A3
        MOVE.W    mtxCount(A6),D3
        MOVEQ     #0,D4
        MOVEA.L   GrafGlobals(A5),A4
        MOVEA.L   thePort(A4),A0
        MOVE.L    grafProcs(A0),D0
        BEQ.S     MeasureText.standard          ; no grafProcs
        MOVEA.L   D0,A1
        MOVE.L    txMeasProc(A1),D0
        CMP.L     JStdTxMeas,D0
        BEQ.S     MeasureText.standard          ; grafProcs has the standard routine
        MOVEQ     #0,D6                         ; D6 = the last width
        MOVEQ     #0,D5                         ; D5 = the sum to add
        SUBQ.W    #2,SP                         ; space for the result, for all calls
        ; The measure routine of the port: measure the first 0, 1, 2 characters, and so on, to the
        ; full text.
MeasureText.nextPrefix:
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)                         ; firstByte = 0
        MOVE.W    D4,-(SP)                      ; D4 = 0 to the number of characters
        JSR       TextWidth(PC)
        ; If a width is smaller than the last one, the last width goes into the sum. Thus no
        ; position is smaller than the one before it. VPIXEL2CHAR goes back from the last one.
        MOVE.W    (SP),D0
        CMP.W     D6,D0
        BGE.S     MeasureText.add               ; the width did not decrease
        ADD.W     D6,D5                         ; it did: put this part after the part before it
MeasureText.add:
        ADD.W     D5,D0
        MOVE.W    D0,(A3)+
        MOVE.W    (SP),D6
        ADDQ.W    #1,D4
        CMP.W     D3,D4
        BLE.S     MeasureText.nextPrefix        ; one time more than the number of characters
        ADDQ.W    #2,SP
        BRA.S     MeasureText.done
MeasureText.standard:
        LEA       -mtxInput(A6),A1              ; a font input record
        MOVE.W    txFont(A0),(A1)+
        MOVE.W    txSize(A0),(A1)+
        MOVE.B    txFace(A0),(A1)+
        ST        (A1)+                         ; fmInNeedBits
        MOVE.W    device(A0),(A1)+
        MOVE.L    #$10001,(A1)+                 ; fmInNumer: no scale
        MOVE.L    #$10001,(A1)+                 ; fmInDenom
        CLR.L     -(SP)
        PEA       -mtxInput(A6)
        MOVEA.L   JSwapFont,A0
        JSR       (A0)                          ; FMSwapFont. The result stays on the stack
        MOVEA.L   WidthPtr,A1                   ; 256 widths, Fixed
MeasureText.nextEntry:
        SWAP      D4                            ; the integer part of the position
        MOVE.W    D4,(A3)+
        SWAP      D4
        CLR.W     D0
        MOVE.B    (A2)+,D0
        LSL.W     #2,D0
        ADD.L     0(A1,D0.W),D4                 ; add the width of this character
        DBF       D3,MeasureText.nextEntry      ; the last cycle adds the byte after the text, but nothing reads that sum
        ; Multiply each entry by the horizontal scale.
        MOVEA.L   (SP)+,A0                      ; the font output record
        MOVE.W    fmOutNumer+h(A0),D3
        MOVE.W    fmOutDenom+h(A0),D4
        CMP.W     D3,D4
        BEQ.S     MeasureText.done              ; no scale
        MOVEA.L   mtxTable(A6),A2
        MOVE.W    mtxCount(A6),D2
MeasureText.scale:
        MOVE.W    (A2),D0
        MULU.W    D3,D0
        DIVU.W    D4,D0
        MOVE.W    D0,(A2)+
        DBF       D2,MeasureText.scale
MeasureText.done:
        MOVEM.L   (SP)+,D3-D6/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; GetFontInfo                                                                               $0135F4
;
; Gives the ascent, descent, maximum width and leading of the font in the current port. It measures
; an empty text to get them. Then it adds the effects of the style and multiplies by the scale.
;
; In:    4(SP).L  the address of a FontInfo record
; Out:   the record. The routine removes the argument
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw 1984: Text.a:650-726. The source rounds widMax up. The ROM rounds it to the nearest
;        integer.
;---------------------------------------------------------------------------------------------------
GetFontInfo:
        LINK.W    A6,#-8
        MOVE.L    #$10001,-gfiNumer(A6)         ; numer = 1,1
        MOVE.L    #$10001,-gfiDenom(A6)         ; denom = 1,1
        CLR.L     -(SP)                         ; the result, and 0 characters
        CLR.L     -(SP)                         ; no text
        PEA       -gfiNumer(A6)
        PEA       -gfiDenom(A6)
        MOVE.L    gfiInfo(A6),-(SP)
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdTxMeas,A0
        BEQ.S     GetFontInfo.call              ; no grafProcs: use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   txMeasProc(A0),A0
GetFontInfo.call:
        JSR       (A0)
        TST.W     (SP)+                         ; remove the width
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   fontPtr(A0),A0                ; the font output record, from StdTxMeas
        MOVEA.L   gfiInfo(A6),A1
        MOVE.B    fmOutExtra(A0),D0             ; a style can make each character wider
        EXT.W     D0
        ADD.W     D0,widMax(A1)
        CLR.W     D0
        MOVE.B    fmOutShadow(A0),D0
        BEQ.S     GetFontInfo.styleOK           ; no outline and no shadow
        ADDQ.W    #1,(A1)                       ; ascent: the outline is 1 pixel above the character
        ADD.W     D0,descent(A1)
GetFontInfo.styleOK:
        MOVE.L    -gfiNumer(A6),D0
        CMP.L     -gfiDenom(A6),D0
        BEQ.S     GetFontInfo.done              ; no scale
        BSR.S     Scale                         ; ascent
        BSR.S     Scale                         ; descent
        ; widMax uses the horizontal scale. The other 3 use the vertical scale, in Scale.
        MOVE.W    (A1),D0
        MULU.W    h-gfiNumer(A6),D0
        MOVE.W    h-gfiDenom(A6),D1             ; add a half of the denominator, thus the result is the nearest integer
        LSR.W     #1,D1
        EXT.L     D1
        ADD.L     D1,D0
        DIVU.W    h-gfiDenom(A6),D0
        MOVE.W    D0,(A1)+                      ; widMax
        BSR.S     Scale                         ; leading
GetFontInfo.done:
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; Scale                                                                                     $01367E
;
; Multiplies a word of the FontInfo record by the vertical scale. It uses the stack frame of
; GetFontInfo. The result is the nearest integer.
;
; The routine is for positive numbers. MULU and DIVU see a negative leading as a number from 32768
; to 65535, and the result is wrong. For example, at a scale of 1:2 a leading of -2 becomes 32767.
;
; In:    A1.L  the address of the word
;        -4(A6).W  the vertical numerator
;        -8(A6).W  the vertical denominator
; Out:   A1.L  the address of the next word
; Uses:  D0, D1, A1
; Apple: QuickDraw 1984: Text.a:729-737. The source adds the denominator - 1, thus it rounds up.
;---------------------------------------------------------------------------------------------------
Scale:
        MOVE.W    (A1),D0
        MULU.W    -gfiNumer(A6),D0
        MOVE.W    -gfiDenom(A6),D1
        LSR.W     #1,D1                         ; a half of the denominator
        EXT.L     D1
        ADD.L     D1,D0
        DIVU.W    -gfiDenom(A6),D0
        MOVE.W    D0,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; DrText                                                                                    $013696
;
; Draws text at the pen and moves the pen. StdText calls it. It does not use grafProcs.
;
; There are 2 ways. The fast way writes the characters directly on the screen. It is possible only
; if the mode is srcOr, there is no scale and no style, and the clip area is a rectangle. The slow
; way writes them into a buffer on the stack, adds the style there, and moves the buffer to the
; screen with StretchBits. The loop that draws the characters is the same for the two ways.
;
; There is a bug for a font without a missing symbol. For a character that is not in this font, the
; loop gets the next character but does not count this one ($0139FC). Thus the routine draws one
; character after the end of the text for each such character.
;
; There are also 2 limits. The routine does not draw a character with more than 128 rows ($013AB4).
; It also cannot use a font of more than about 128 KB, because it reads only 16 bits of the offset
; to the width table. A larger font has the high word in fNDescent: see BuildCharTable.
;
; In:    4(SP).L  denom, a Point: the denominator of the scale
;        8(SP).L  numer, a Point: the numerator of the scale
;        12(SP).L  the address of the characters
;        16(SP).W  the number of characters
; Out:   pnLoc.h  the initial position + the width of the text
; Uses:  A0
; Apple: QuickDraw 1984: DrawText.a:12-929. The ROM has 4 changes after that source:
;        the call through JStdTxMeas, the test for a negative colrBit, MULS for the first row on
;        the screen, and the full pnLoc at $0138EA. The source of 1994 has the same 4 changes:
;        QuickDraw/Classic/DrawText.m.a:132-980.
;---------------------------------------------------------------------------------------------------
DrText:
        LINK.W    A6,#dtxDenom0                 ; dtxDenom0 is the last field, thus this is the size of the frame
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,dtxSaveSP(A6)
        MOVE.L    A5,dtxSaveA5(A6)              ; the character loop uses A5 for data
        MOVEA.L   GrafGlobals(A5),A4
        MOVEA.L   thePort(A4),A3
        MOVE.L    dtxNumer(A6),dtxNumer0(A6)    ; StdTxMeas changes the 2 arguments, and a call of itself at $013908 gives the initial scale
        MOVE.L    dtxDenom(A6),dtxDenom0(A6)
        ; Measure the text. StdTxMeas also selects the font, and its output record tells how to draw
        ; it.
        CLR.W     -(SP)                         ; space for the width
        MOVE.W    dtxCount(A6),-(SP)
        BLE.W     DrText.exit                   ; no characters
        MOVE.L    dtxText(A6),-(SP)
        PEA       dtxNumer(A6)                  ; numer and denom: the routine changes them
        PEA       dtxDenom(A6)
        PEA       dtxInfo(A6)
        MOVEA.L   JStdTxMeas,A0                 ; a trap patch works here, but not txMeasProc of the port
        JSR       (A0)
        MOVE.W    (SP)+,D1                      ; D1 = the width before the scale
        MOVEA.L   fontPtr(A4),A4                ; A4 = the font output record
        MOVEA.L   fmOutFontH(A4),A2
        MOVEA.L   (A2),A2                       ; A2 = the font record
        ; A bug: a font of 256 rows or more has a high byte that is not 0. Then the characters start at
        ; that row, and the number of rows is only the low byte. The Font Manager usually adds a height
        ; table to the font. That table has the same bug: see BuildCharTable. A clip area that cuts
        ; rows also puts only a low byte here.
        MOVE.W    fFRectHeight(A2),dtxTopHt(A6) ; the default for each character: the high byte is the first row
        BTST      #0,fFontType+1(A2)            ; bit 0 of the font type: there is a height table
        SNE       dtxHasHeight(A6)              ; -1 = yes
        ; Make the rectangle of the text. Make a copy of it for the scale.
        MOVE.L    pnLoc(A3),D2                  ; the pen
        MOVE.L    D2,dtxPenLoc(A6)
        MOVE.W    D2,dtxTextRect+left(A6)
        ADD.W     D1,D2                         ; right side = pen + width
        MOVEQ     #7,D0
        AND.W     txMode(A3),D0                 ; mode modulo 8
        BEQ.S     DrText.rightOK                ; srcCopy draws white pixels also, thus the width must be correct
        CMPI.W    #3,D0
        BGT.S     DrText.rightOK                ; not a mode from srcOr to srcBic
        ADDI.W    #$20,D2                       ; 32 pixels more for italic and bold characters
DrText.rightOK:
        MOVE.W    D2,dtxTextRect+right(A6)
        SWAP      D2
        SUB.W     fAscent(A2),D2                ; top = the base line - the ascent
        MOVE.W    D2,dtxTextRect(A6)
        ADD.W     fFRectHeight(A2),D2
        MOVE.W    D2,dtxTextRect+bottom(A6)
        MOVE.L    dtxTextRect(A6),dtxMapRect(A6)
        MOVE.L    dtxTextRect+bottom(A6),dtxMapRect+botRight(A6)
        ; With a scale: change the width and the copy of the rectangle.
        MOVE.L    dtxNumer(A6),D0
        CMP.L     dtxDenom(A6),D0
        SNE       dtxStretch(A6)
        BEQ.S     DrText.mapped
        MULU.W    D0,D1
        DIVU.W    dtxDenom+h(A6),D1             ; D1 = the width after the scale
        MOVE.L    dtxPenLoc(A6),D0
        MOVE.L    D0,dtxToRect(A6)
        ADD.W     dtxNumer+h(A6),D0
        MOVE.W    D0,dtxToRect+right(A6)
        SWAP      D0
        ADD.W     dtxNumer(A6),D0
        MOVE.W    D0,dtxToRect+bottom(A6)
        MOVE.L    dtxPenLoc(A6),D0
        MOVE.L    D0,dtxFromRect(A6)
        ADD.W     dtxDenom+h(A6),D0
        MOVE.W    D0,dtxFromRect+right(A6)
        SWAP      D0
        ADD.W     dtxDenom(A6),D0
        MOVE.W    D0,dtxFromRect+bottom(A6)
        PEA       dtxMapRect(A6)
        PEA       dtxFromRect(A6)
        PEA       dtxToRect(A6)
        JSR       MapRect(PC)                   ; does not change D1
DrText.mapped:
        ADD.W     D1,pnLoc+h(A3)                ; move the pen
        TST.W     pnVis(A3)
        BLT.W     DrText.exit                   ; the pen is not visible
        ; Make the intersection of the rectangle, the bounds of the bitmap, and the rectangles of
        ; the 2 regions of the port.
        PEA       dtxMapRect(A6)
        PEA       portBits+bounds(A3)
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   visRgn(A3),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #4,-(SP)
        PEA       dtxMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     DrText.exit                   ; no pixel is in all 4 rectangles
        LEA       fRowWords+2(A2),A0
        MOVE.L    A0,dtxFontBits(A6)            ; after the 13 words of the font record
        MOVE.W    fRowWords(A2),D1
        ADD.W     D1,D1                         ; words to bytes
        MOVE.W    D1,dtxFontRow(A6)
        MOVE.W    fFRectHeight(A2),dtxHeight(A6)
        ; Is the text plain? Then draw directly on the screen.
        TST.W     fmOutBold(A4)                 ; bold and italic: the 2 bytes must be 0
        BNE.W     DrText.slow
        CMPI.W    #srcOr,txMode(A3)
        BNE.W     DrText.slow
        TST.W     fmOutULThick(A4)              ; underline and shadow: the 2 bytes must be 0
        BNE.W     DrText.slow
        TST.B     dtxStretch(A6)                ; there is a scale
        BNE.W     DrText.slow
        MOVE.W    colrBit(A3),D1
        BMI.S     DrText.plane                  ; no color
        MOVE.L    bkColor(A3),D0
        NOT.L     D0
        AND.L     fgColor(A3),D0
        BTST      D1,D0                         ; the foreground bit must be 1 and the background bit 0
        BEQ.W     DrText.slow                   ; they are not: ColorMap changes the mode
        ; The clip region must be a rectangle. The part of the visible region in the text must also
        ; be a rectangle.
DrText.plane:
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0
        MOVEQ     #rgnData,D0                   ; the size of a region that is a rectangle
        CMP.W     (A0),D0                       ; rgnSize
        BNE.S     DrText.slow
        MOVEA.L   visRgn(A3),A1
        MOVEA.L   (A1),A0
        CMP.W     (A0),D0
        BEQ.S     DrText.fast                   ; visRgn is a rectangle
        MOVE.L    A1,-(SP)
        PEA       dtxMinRect(A6)
        JSR       TrimRect(PC)
        BLT.W     DrText.exit                   ; no pixel is visible
        BGT.S     DrText.slow                   ; the visible part is not a rectangle
        ; The fast way. If the clip area cuts the text at the top or the bottom, draw only the rows
        ; between.
DrText.fast:
        ST        dtxFast(A6)
        MOVE.W    dtxMinRect(A6),D0             ; the top that is visible
        MOVE.W    dtxMinRect+bottom(A6),D1      ; the bottom that is visible
        SUB.W     dtxTextRect(A6),D0            ; D0 = the rows to leave out at the top
        BNE.S     DrText.cutRows                ; the top is not visible
        CMP.W     dtxTextRect+bottom(A6),D1
        BEQ.S     DrText.allRows                ; all rows are visible
DrText.cutRows:
        CLR.B     dtxHasHeight(A6)              ; the height table does not know the clip area
        MOVE.B    D0,dtxTopHt(A6)               ; the first row
        SUB.W     dtxMinRect(A6),D1
        MOVE.B    D1,dtxTopHt+1(A6)             ; the number of rows
        ; The screen is the buffer. Hide the cursor if it is in the text.
DrText.allRows:
        MOVE.W    dtxTextRect(A6),D0
        SUB.W     portBits+bounds(A3),D0        ; the first row on the screen, can be negative
        MULS.W    portBits+rowBytes(A3),D0
        ADD.L     portBits(A3),D0
        MOVE.L    D0,dtxBufStart(A6)            ; the row of the top of the text, also if it is above the bitmap
        MOVE.W    portBits+rowBytes(A3),dtxBufRow(A6)
        MOVE.W    portBits+bounds+left(A3),dtxBufLeft(A6)
        PEA       dtxMinRect(A6)
        MOVE.L    portBits+bounds(A3),-(SP)
        JSR       ShieldCursor(PC)
        BRA.W     DrText.tables
        ; The slow way. Calculate the size of the buffer. Its left side is the start of a word on
        ; the screen, thus StretchBits does not have to shift.
DrText.slow:
        CLR.B     dtxFast(A6)
        MOVE.W    dtxTextRect+left(A6),D0
        SUB.W     portBits+bounds+left(A3),D0
        ANDI.W    #$FFF0,D0                     ; the start of a word on the screen
        SUBI.W    #$20,D0                       ; 32 pixels more at the left
        ADD.W     portBits+bounds+left(A3),D0
        MOVE.W    D0,dtxBufLeft(A6)
        MOVE.W    dtxTextRect+right(A6),D1      ; the right side of the text
        SUB.W     D0,D1
        LSR.W     #5,D1                         ; pixels to long words
        ADDQ.W    #2,D1                         ; a part of a long word, and one more
        MOVE.W    dtxHeight(A6),D3
        MULU.W    D1,D3                         ; D3 = the size of the buffer in long words
        MOVE.W    D3,dtxBufSize(A6)
        LSL.W     #2,D1                         ; long words to bytes
        MOVE.W    D1,dtxBufRow(A6)
        MOVE.L    D3,D2
        TST.B     fmOutShadow(A4)
        BEQ.W     DrText.oneBuffer              ; no outline or shadow
        ADD.L     D2,D2                         ; 2 buffers
        EXT.L     D1
        ADD.L     D1,D2                         ; and 4 rows more, because D1 is 4 times the long words of a row
DrText.oneBuffer:
        LSL.L     #2,D2                         ; long words to bytes
        ADDI.L    #$400,D2                      ; keep 1 KB of the stack free
        MOVE.L    SP,D0                         ; D0 = the space between the heap and the stack
        SUB.L     HeapEnd,D0
        CMP.L     D0,D2
        BLE.S     DrText.stackOK                ; the space is sufficient
        ; The stack is too small. Draw the text in 2 halves, each with a smaller buffer.
        MOVE.L    dtxPenLoc(A6),pnLoc(A3)       ; the pen goes back
        MOVE.W    dtxCount(A6),D7
        LSR.W     #1,D7
        BEQ.W     DrText.exit                   ; one character is too large: draw nothing
        MOVE.W    D7,-(SP)                      ; the first half
        MOVE.L    dtxText(A6),-(SP)
        MOVE.L    dtxNumer0(A6),-(SP)
        MOVE.L    dtxDenom0(A6),-(SP)
        JSR       DrText(PC)                    ; a call of itself
        MOVE.W    dtxCount(A6),D0
        SUB.W     D7,D0                         ; the remaining characters
        MOVE.W    D0,-(SP)
        MOVEA.L   dtxText(A6),A0
        ADDA.W    D7,A0
        MOVE.L    A0,-(SP)
        MOVE.L    dtxNumer0(A6),-(SP)
        MOVE.L    dtxDenom0(A6),-(SP)
        JSR       DrText(PC)
        BRA.W     DrText.exit
        ; Get the buffer on the stack. An empty long word stays before and after it.
DrText.stackOK:
        SUBQ.W    #1,D3
        CLR.L     -(SP)                         ; the loops write one long word too many
        MOVE.L    SP,dtxBufEnd(A6)
DrText.clear:
        CLR.L     -(SP)                         ; each cycle gets and clears 4 bytes
        DBF       D3,DrText.clear
        MOVE.L    SP,dtxBufStart(A6)
        CLR.L     -(SP)
        ; Find the tables of the font. The location table comes after the font bitmap, then the
        ; offset and width table, and then the 2 optional tables.
DrText.tables:
        LEA       fRowWords+2(A2),A0
        MOVE.W    fFRectHeight(A2),D0
        MULU.W    dtxFontRow(A6),D0             ; the size of the font bitmap
        ADDA.L    D0,A0
        MOVE.L    A0,dtxLocTab(A6)
        MOVEQ     #0,D0
        MOVE.W    fOWTLoc(A2),D0                ; fOWTLoc is a number of words from this field to the table
        ADD.L     D0,D0
        LEA       fOWTLoc(A2,D0.L),A1
        MOVE.L    A1,dtxWidthTab(A6)
        MOVE.W    fLastChar(A2),D0
        MOVE.W    fFirstChar(A2),D1
        MOVE.W    D1,dtxFirstCh(A6)
        SUB.W     D1,D0
        MOVE.W    D0,dtxMaxMin(A6)
        ADDQ.W    #3,D0                         ; the tables have 2 more entries for the missing symbol and the end
        ADD.W     D0,D0
        BTST      #1,fFontType+1(A2)            ; bit 1 of the font type: there is a width table
        BEQ.S     DrText.noWidthTab
        ADD.W     D0,D0                         ; the height table comes after it
DrText.noWidthTab:
        LEA       0(A1,D0.W),A0
        MOVE.L    A0,dtxHeightTab(A6)
        MOVEA.L   WidthPtr,A0                   ; 256 widths, Fixed
        MOVE.L    32*4(A0),dtxSpWidth(A6)       ; the space character is code 32
        MOVE.W    dtxBufLeft(A6),D1
        MOVE.W    dtxPenLoc+h(A6),D0
        ADD.W     fKernMax(A2),D0               ; a kerned character can start at the left of the pen
        SUB.W     D1,D0
        MOVE.W    D0,dtxCharLoc(A6)
        MOVE.W    #-$8000,dtxCharLoc+2(A6)      ; start with a fraction of one half: thus the positions become the nearest pixel
        SUB.W     D1,dtxMinRect+left(A6)        ; change the left and right limits to buffer positions
        SUB.W     D1,dtxMinRect+right(A6)
        MOVEA.L   dtxText(A6),A1
        BRA.S     DrText.nextChar               ; start with the first character
DrText.space:
        MOVE.L    dtxSpWidth(A6),D1
        ADD.L     D1,dtxCharLoc(A6)
DrText.skipChar:
        SUBQ.W    #1,dtxCount(A6)               ; one character less
        BLE.W     DrText.textEnd                ; the end of the text
        ; The loop for the characters. A0 is free, A1 is the text.
DrText.nextChar:
        CLR.W     D0
        MOVE.B    (A1)+,D0
        CMPI.B    #$20,D0                       ; a space
        BEQ.S     DrText.space                  ; it has no pixels
        ; Find the character in the font.
        MOVEA.L   WidthPtr,A0
        MOVE.W    D0,D4
        LSL.W     #2,D4
        MOVE.L    0(A0,D4.W),D4                 ; D4 = the width of the character
        SUB.W     dtxFirstCh(A6),D0             ; the position in the tables
        CMP.W     dtxMaxMin(A6),D0
        BLS.S     DrText.inFont                 ; the font has this code
DrText.missing:
        MOVE.W    dtxMaxMin(A6),D0              ; the missing symbol comes after the last character
        ADDQ.W    #1,D0
        ADD.W     D0,D0
        MOVEA.L   dtxWidthTab(A6),A0
        MOVE.W    0(A0,D0.W),D3
        BPL.S     DrText.haveChar               ; the font has it
        BRA.S     DrText.nextChar               ; it does not: this branch does not count the character
DrText.inFont:
        ADD.W     D0,D0
        MOVEA.L   dtxWidthTab(A6),A0
        MOVE.W    0(A0,D0.W),D3                 ; the high byte is the offset, the low byte the width
        BMI.S     DrText.missing                ; negative: the character is not in the font
DrText.haveChar:
        LSR.W     #8,D3                         ; the offset
        ADD.W     dtxCharLoc(A6),D3             ; D3 = the left side in the buffer
        ADD.L     D4,dtxCharLoc(A6)             ; the next character starts here
        MOVEA.L   dtxLocTab(A6),A0
        MOVE.W    0(A0,D0.W),D1                 ; D1 = the left side in the font bitmap
        MOVE.W    2(A0,D0.W),D2                 ; the next entry is the right side
        SUB.W     D1,D2
        BLE.S     DrText.skipChar               ; no pixels
        ADD.W     D3,D2                         ; D2 = the right side in the buffer
        TST.B     dtxHasHeight(A6)
        BEQ.S     DrText.rowsOK
        MOVEA.L   dtxHeightTab(A6),A0
        MOVE.W    0(A0,D0.W),dtxTopHt(A6)       ; the first row and the number of rows
        ; The fast way: cut the character at the left and right sides of the clip area.
DrText.rowsOK:
        TST.B     dtxFast(A6)
        BEQ.S     DrText.clipped                ; the buffer has space for all characters
        CMP.W     dtxMinRect+left(A6),D3
        BGE.S     DrText.leftOK                 ; the left side is in the clip area
        CMP.W     dtxMinRect+left(A6),D2
        BLE.W     DrText.skipChar               ; all of it is at the left of the clip area
        MOVE.W    dtxMinRect+left(A6),D0
        SUB.W     D3,D0                         ; D0 = the pixels to leave out
        ADD.W     D0,D1
        ADD.W     D0,D3
        CMP.W     dtxMinRect+right(A6),D2
        BLE.S     DrText.clipped
        BRA.S     DrText.cutRight
DrText.leftOK:
        CMP.W     dtxMinRect+right(A6),D2
        BLE.S     DrText.clipped                ; all of it is in the clip area
        CMP.W     dtxMinRect+right(A6),D3
        BGE.W     DrText.textEnd                ; all of it is at the right, as are the characters after it
DrText.cutRight:
        MOVE.W    dtxMinRect+right(A6),D2       ; cut the right side
        ; Calculate the shift, the addresses and the masks. The loops read a long word from the
        ; font, shift it and write one word.
DrText.clipped:
        MOVE.W    D3,D5
        SUB.W     D1,D5                         ; the distance between the position in the font and in the buffer
        MOVEQ     #$F,D0
        AND.W     D0,D5                         ; D5 = the shift to the right, 0 to 15
        MOVEA.L   dtxFontBits(A6),A4
        ADD.W     D5,D1
        ASR.W     #4,D1
        ADD.W     D1,D1
        SUBQ.W    #2,D1                         ; one word before, because the loops read a long word and use its low word
        ADDA.W    D1,A4
        MOVEA.L   dtxBufStart(A6),A5
        MOVE.W    D3,D1
        ASR.W     #4,D1
        ADDA.W    D1,A5
        ADDA.W    D1,A5
        LEA       MASKTAB(PC),A0
        AND.W     D0,D3
        ADD.W     D3,D3
        MOVE.W    0(A0,D3.W),D3
        NOT.W     D3                            ; D3 = the left mask
        MOVE.W    D2,D6
        AND.W     D0,D2
        ADD.W     D2,D2
        MOVE.W    0(A0,D2.W),D4                 ; D4 = the right mask
        MOVEA.W   dtxFontRow(A6),A2             ; the bytes to the next row
        MOVEA.W   dtxBufRow(A6),A3
        MOVE.W    #$FF,D7
        ADD.B     dtxTopHt+1(A6),D7             ; the number of rows - 1
        ; The test reads a signed byte. Thus it finds 0 rows, and also more than 128 rows.
        BMI.W     DrText.skipChar               ; do not draw the character
        ; Go to the first row of this character.
        CLR.W     D0
        MOVE.B    dtxTopHt(A6),D0
        MOVE.W    A2,D2
        MULU.W    D0,D2
        ADDA.L    D2,A4                         ; the first row in the font
        MOVE.W    A3,D2
        MULU.W    D0,D2
        ADDA.L    D2,A5                         ; the first row in the buffer
        ASR.W     #4,D6
        SUB.W     D1,D6
        BEQ.S     DrText.oneWord                ; all pixels in one word
        SUBQ.W    #1,D6
        BEQ.S     DrText.twoWords               ; in 2 words
        ADDQ.W    #1,D7                         ; the loop starts at its DBF
        BRA.S     DrText.wideRow
        ; The character is in 3 words or more. This is the slow loop for wide characters.
DrText.wideWord:
        MOVE.L    (A4),D0
        ADDQ.W    #2,A4
        LSR.L     D5,D0
        AND.W     D1,D0
        OR.W      D0,(A5)+
        MOVEQ     #-1,D1                        ; only the first word has the left mask
        DBF       D2,DrText.wideWord
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D4,D0
        OR.W      D0,(A5)
        MOVEA.L   dtxSrcPtr(A6),A4              ; the next row
        ADDA.W    A2,A4
        MOVEA.L   dtxDstPtr(A6),A5
        ADDA.W    A3,A5
DrText.wideRow:
        MOVE.L    A4,dtxSrcPtr(A6)
        MOVE.L    A5,dtxDstPtr(A6)
        MOVE.W    D3,D1                         ; the left mask
        MOVE.W    D6,D2                         ; the number of words
        DBF       D7,DrText.wideWord
        SUBQ.W    #1,dtxCount(A6)
        BGT.W     DrText.nextChar
        BRA.W     DrText.textEnd                ; the end of the text
DrText.twoWords:
        SUBQ.W    #2,A3                         ; (A5)+ adds 2 in each row
        ; The character is in 2 words.
DrText.twoRow:
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D3,D0
        OR.W      D0,(A5)+
        MOVE.L    2(A4),D0
        LSR.L     D5,D0
        AND.W     D4,D0
        OR.W      D0,(A5)
        ADDA.W    A2,A4
        ADDA.W    A3,A5
        DBF       D7,DrText.twoRow
        SUBQ.W    #1,dtxCount(A6)
        BGT.W     DrText.nextChar
        BRA.W     DrText.textEnd
DrText.oneWord:
        AND.W     D4,D3                         ; one mask for the left and the right side
        ; The character is in one word. This is the usual condition.
DrText.oneRow:
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D3,D0
        OR.W      D0,(A5)
        ADDA.W    A2,A4
        ADDA.W    A3,A5
        DBF       D7,DrText.oneRow
        SUBQ.W    #1,dtxCount(A6)
        BGT.W     DrText.nextChar
        ; The end of the text. The fast way is complete. The slow way now adds the style to the
        ; buffer.
DrText.textEnd:
        MOVEA.L   dtxSaveA5(A6),A5              ; A5 of the program again
        TST.B     dtxFast(A6)
        BEQ.S     DrText.style                  ; the buffer
        JSR       ShowCursor(PC)                ; the end of the fast way
        BRA.W     DrText.exit
DrText.style:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3
        MOVEA.L   fontPtr(A0),A4
        MOVEA.L   fmOutFontH(A4),A2
        MOVEA.L   (A2),A2
        MOVE.W    dtxCharLoc(A6),D7
        SUB.W     fKernMax(A2),D7               ; D7 = the pen after the text, in the buffer
        CLR.W     D2
        MOVE.B    fmOutBold(A4),D2              ; the number of pixels
        BRA.S     DrText.boldTest               ; 0: not bold
        ; Bold: shift the buffer 1 pixel to the right and OR it with itself. Do this for each pixel
        ;       of bold.
DrText.boldPixel:
        MOVEA.L   dtxBufStart(A6),A0
        MOVE.W    dtxBufSize(A6),D1
        SUB.W     D0,D0                         ; clears the X bit
DrText.boldLong:
        MOVE.L    (A0),D0
        ROXR.L    #1,D0                         ; the X bit moves a pixel from one long word to the next
        OR.L      D0,(A0)+
        DBF       D1,DrText.boldLong            ; one cycle more than the buffer has: the empty long word at its end
DrText.boldTest:
        DBF       D2,DrText.boldPixel
        ; Italic: shift each row more than the row below it. Start at the bottom.
        ; There is a bug: the loop does one cycle too many. The last row does not move, but the
        ; count is the number of all rows. The last cycle writes one row above the buffer. The empty
        ; long word is the end of that row, and the other bytes are below the stack pointer. No step
        ; after this one reads the row, thus the text is correct. The source of 1984 has the same
        ; loop (DrawText.a:682-712).
        CLR.W     D2
        MOVE.B    fmOutItalic(A4),D2            ; the slope: 1/16 pixels for each row
        BEQ.S     DrText.underline              ; not italic
        MOVEA.L   dtxBufEnd(A6),A1
        MOVE.W    dtxBufRow(A6),D3
        SUBA.W    D3,A1                         ; the end of the row before the last row: the last row does not move
        LSR.W     #1,D3
        SUBQ.W    #1,D3
        MOVE.W    dtxHeight(A6),D6              ; all rows: one too many
        CLR.W     D4
        BRA.S     DrText.slantTest              ; D4 = the distance for this row, in 1/16 pixels
DrText.slantRow:
        ADD.W     D2,D4
        MOVE.W    D4,D0
        LSR.W     #4,D0                         ; D0 = the distance in pixels
        MOVEQ     #$F,D5
        AND.W     D0,D5                         ; D5 = the shift in the word
        LSR.W     #4,D0                         ; the distance in full words
        MOVEA.L   A1,A0
        SUBQ.W    #4,A0
        SUBA.W    D0,A0
        SUBA.W    D0,A0
        MOVE.W    D3,D1
DrText.slantWord:
        MOVE.L    (A0),D0                       ; from right to left, because source and destination are the same row
        SUBQ.W    #2,A0
        LSR.L     D5,D0
        MOVE.W    D0,-(A1)
        DBF       D1,DrText.slantWord
DrText.slantTest:
        DBF       D6,DrText.slantRow
        ; Underline: draw a line in row 2 below the base line. Where a character goes below the base
        ;            line, keep 1 pixel free at each side of it.
DrText.underline:
        TST.B     fmOutULThick(A4)
        BEQ.W     DrText.transfer               ; no underline
        MOVEA.L   dtxBufStart(A6),A0
        MOVE.W    dtxBufRow(A6),D1
        MOVE.W    fAscent(A2),D0                ; the first row below the base line
        MOVE.W    fDescent(A2),D2
        MULU.W    D1,D0
        ADDA.L    D0,A0
        MOVEA.L   A0,A1
        MOVEA.L   A0,A2
        ADDA.W    D1,A1
        CMPI.W    #2,D2
        BLT.S     DrText.transfer               ; no space for an underline
        BEQ.S     DrText.have3Rows              ; only 2 rows: A2 stays on the first one
        ADDA.W    D1,A2                         ; A2 = row 3 below the base line
        ADDA.W    D1,A2
DrText.have3Rows:
        SUBA.W    D1,SP                         ; get space for one row
        MOVE.L    A3,-(SP)
        LEA       4(SP),A3                      ; A3 = this space
        LSR.W     #2,D1                         ; bytes to long words
        SUBQ.W    #1,D1
        MOVE.W    D1,D2
        SUB.W     D0,D0
DrText.smearRight:
        MOVE.L    (A0)+,D0                      ; the pixels of the 3 rows
        OR.L      (A1)+,D0
        OR.L      (A2)+,D0
        MOVE.L    D0,(A3)
        ROXR.L    #1,D0                         ; 1 pixel to the right
        OR.L      D0,(A3)+
        DBF       D1,DrText.smearRight
        MOVEA.L   A1,A0
        SUB.W     D0,D0
DrText.smearLeft:
        MOVE.L    -(A3),D0
        ROXL.L    #1,D0                         ; 1 pixel to the left
        OR.L      (A3),D0
        NOT.L     D0                            ; the underline is where no character is near
        OR.L      D0,-(A1)                      ; row 2 below the base line
        DBF       D2,DrText.smearLeft
        MOVEA.L   (SP)+,A3
        ; Remove the part of the underline after the end of the text. StretchBits cuts its left
        ; side.
        MOVE.W    dtxBufRow(A6),D0
        LSL.W     #3,D0                         ; bytes to pixels
        SUB.W     D7,D0                         ; the pixels after the text
        SUBQ.W    #1,D0
        LSR.W     #4,D0                         ; the full words
        BRA.S     DrText.eraseTest
DrText.eraseWord:
        CLR.W     -(A0)
DrText.eraseTest:
        DBF       D0,DrText.eraseWord
        ADD.W     dtxBufLeft(A6),D7
        MOVE.W    D7,D0                         ; the position from the left side of the bitmap
        SUB.W     portBits+bounds+left(A3),D0
        JSR       RightMask(PC)
        AND.W     D0,-(A0)                      ; the word where the text stops
        ; Prepare the arguments for StretchBits: a region that cuts nothing, a BitMap for the
        ; buffer, and one for the screen.
DrText.transfer:
        MOVE.W    #rgnData,dtxFakeRgn(A6)       ; rgnSize of a rectangle
        MOVE.L    portBits+bounds(A3),dtxFakeRgn+rgnBBox(A6)
        MOVE.L    portBits+bounds+botRight(A3),dtxFakeRgn+rgnBBox+botRight(A6)
        LEA       dtxFakeRgn(A6),A0
        MOVE.L    A0,dtxFakePtr(A6)             ; its master pointer
        LEA       dtxSrcBits(A6),A0
        MOVE.L    dtxBufStart(A6),(A0)+
        MOVE.W    dtxBufRow(A6),(A0)+
        MOVE.W    dtxTextRect(A6),(A0)+
        MOVE.W    dtxBufLeft(A6),(A0)+
        MOVE.L    dtxTextRect+bottom(A6),(A0)+
        LEA       portBits(A3),A2
        LEA       dtxDstBits(A6),A0
        MOVE.L    (A2)+,(A0)+
        MOVE.W    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        ; Outline and shadow: make buffer 2, with 4 rows more, and copy the text into it.
        CLR.W     D3
        MOVE.B    fmOutShadow(A4),D3            ; 1 to 3: how thick the shadow is
        BEQ.W     DrText.characters             ; only the characters
        MOVE.W    dtxBufRow(A6),D0              ; bytes in a row = long words in 4 rows
        SUBQ.W    #1,D0
        CLR.L     -(SP)                         ; the loops write one long word too many
        MOVE.L    SP,dtxShadowEnd(A6)
DrText.clear4Rows:
        CLR.L     -(SP)                         ; 4 empty rows
        DBF       D0,DrText.clear4Rows
        MOVE.W    dtxBufSize(A6),D0
        SUBQ.W    #1,D0
        MOVEA.L   dtxBufEnd(A6),A0
DrText.copyBuffer:
        MOVE.L    -(A0),-(SP)                   ; from the end to the start
        DBF       D0,DrText.copyBuffer
        MOVE.L    SP,dtxShadowBuf(A6)
        ; Make the pixels of buffer 2 thicker: to the right and down, each time by 1 pixel more than
        ; the shadow count.
        CLR.L     -(SP)
        ANDI.W    #3,D3                         ; from 1 to 3
        MOVE.W    D3,D2
DrText.across:
        MOVEA.L   dtxShadowBuf(A6),A0
        MOVE.W    dtxBufSize(A6),D1
        SUB.W     D0,D0
DrText.acrossLong:
        MOVE.L    (A0),D0
        ROXR.L    #1,D0
        OR.L      D0,(A0)+
        DBF       D1,DrText.acrossLong
        DBF       D2,DrText.across
        MOVEA.L   dtxShadowBuf(A6),A2
DrText.down:
        MOVEA.L   dtxShadowEnd(A6),A1           ; the destination: the last row
        MOVEA.L   A1,A0
        SUBA.W    dtxSrcBits+rowBytes(A6),A0    ; the source: one row above
DrText.downLong:
        MOVE.L    -(A0),D0
        OR.L      D0,-(A1)
        CMPA.L    A2,A0
        BGT.S     DrText.downLong               ; until the source is the first row
        DBF       D3,DrText.down                ; D3 + 1 times
        ; Draw buffer 2, moved 1 pixel up and 1 pixel to the left.
        MOVE.L    A2,dtxSrcBits(A6)
        ADDQ.W    #4,dtxSrcBits+bounds+bottom(A6) ; 4 rows more
        MOVE.L    dtxTextRect(A6),dtxSrcRect(A6)
        MOVE.L    dtxTextRect+bottom(A6),dtxSrcRect+bottom(A6)
        ADDQ.W    #4,dtxSrcRect+bottom(A6)
        MOVE.L    dtxSrcRect(A6),dtxDstRect(A6)
        MOVE.L    dtxSrcRect+bottom(A6),dtxDstRect+botRight(A6)
        LEA       dtxDstRect(A6),A0
        SUBQ.W    #1,(A0)+                      ; top
        SUBQ.W    #1,(A0)+                      ; left
        SUBQ.W    #1,(A0)+                      ; bottom
        SUBQ.W    #1,(A0)+                      ; right
        TST.B     dtxStretch(A6)
        BEQ.S     DrText.shadowRect
        PEA       dtxDstRect(A6)
        PEA       dtxFromRect(A6)
        PEA       dtxToRect(A6)
        JSR       MapRect(PC)
DrText.shadowRect:
        PEA       dtxSrcBits(A6)
        PEA       dtxDstBits(A6)
        PEA       dtxSrcRect(A6)
        PEA       dtxDstRect(A6)
        MOVEQ     #7,D0
        AND.W     txMode(A3),D0
        MOVE.W    D0,-(SP)                      ; the mode modulo 8
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)              ; the 3 regions that clip the copy
        PEA       dtxFakePtr(A6)
        JSR       StretchBits(PC)
        MOVE.L    dtxBufStart(A6),dtxSrcBits(A6) ; the first buffer again
        SUBQ.W    #4,dtxSrcBits+bounds+bottom(A6)
        ; Draw the characters. After a shadow the mode is srcXor: the characters become white in the
        ; black shadow, and only the outline stays.
DrText.characters:
        PEA       dtxSrcBits(A6)
        PEA       dtxDstBits(A6)
        PEA       dtxTextRect(A6)
        PEA       dtxMapRect(A6)
        MOVE.W    txMode(A3),-(SP)              ; the mode
        TST.B     fmOutShadow(A4)
        BEQ.S     DrText.modeOK                 ; no outline or shadow
        MOVE.W    #srcXor,(SP)
DrText.modeOK:
        ANDI.W    #7,(SP)                       ; modulo 8
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        PEA       dtxFakePtr(A6)
        JSR       StretchBits(PC)
DrText.exit:
        MOVEA.L   dtxSaveSP(A6),SP              ; releases the buffers
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$E,SP
        JMP       (A0)
