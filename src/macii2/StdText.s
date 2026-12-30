; StdText.s
; The standard routine for text
; $019508-$019794
;
; This introduction is about the 12 files from StdText.s to CHAREXTRA.s.
;
; These files have the text calls of QuickDraw. They set the font of the port, measure a text, and
; send a text to the routine that draws it. DrText makes the pixels. The font comes from the Font
; Manager (FontManager.s). A text starts at the pen, and all of it goes on one line. TextEdit
; (TEXTEDIT.s) divides a text into lines. InitCursor.s explains the port and grafProcs.
;
; THE FIELDS OF THE PORT. The Font Manager looks for a font only when a program measures or draws a
; text, or calls GetFontInfo. Thus TextFont, TextFace, TextMode, TextSize and SpaceExtra only change
; a field of the port. A color port has 2 more fields for text:
;
;     $C    chExtra: more width for each character but the space. It is for a size of 1 point, with
;           4 bits before the point and 12 bits after it. CharExtra sets it
;     $E    pnLocHFrac: the fraction of the horizontal position of the pen
;
; CharExtra divides the width by the text size, and TextSize clears chExtra. Thus a program must set
; the size first. In a black and white port, CharExtra has no effect.
;
; HOW A TEXT GETS TO THE SCREEN.
;
;     1. DrawChar, DrawString and DrawText go to CallText. It calls the text routine of the port
;        with a scale of 1:1. This is StdText, if grafProcs is 0.
;     2. StdText divides the text into parts of a maximum of 255 characters. It records each part in
;        an open picture, with the attributes that changed after the last text.
;     3. StdText gives each part to STDDEVLOOP (STDDEVLOOP.s). If the machine has 2 screens or
;        more, and the port draws on the screen, the loop calls GetRect_StdText for the rectangle of
;        the text. Then it calls StdDraw_StdText for each active screen that the rectangle touches,
;        with this screen as TheGDevice. If not, it calls StdDraw_StdText one time.
;     4. StdDraw_StdText calls DrText, which measures the part, draws it and moves the pen. It
;        measures with the routine of the trap _StdTxMeas, also if grafProcs has a different one.
;
; A picture of version 1 cannot have the 2 fields of the color port. For an arithmetic text mode,
; such as blend, it gets the nearest old mode.
;
; HOW A TEXT IS MEASURED. TextWidth calls the measure routine of the port. This is StdTxMeas, if
; grafProcs is 0. CharWidth and StringWidth use TextWidth. StdTxMeas and MeasureText put the font,
; the size, the face, the device and the scale into a record, and call FMSwapFont through JSwapFont.
; The answer has 2 parts:
;
;     - The output record has the handle of the font. StdTxMeas keeps its address in fontPtr. The
;       record also has the values for bold, italic, underline and shadow, and the scale that
;       stays to do.
;     - The width table has 256 widths, one for each character code, as Fixed numbers. The width of
;       the space character includes spExtra.
;
; The width is the sum of these numbers, plus chExtra for each character but the space. The function
; result has no fraction, but fontAdj has the full number. MeasureText gives the position before
; each character and after the last one, with one call of the Font Manager. If grafProcs has a
; measure routine that is not StdTxMeas, it calls TextWidth for each position.
;
; FMSwapFont can load a font, and then the blocks in the heap can move. Thus each call here that
; measures or draws text can move memory.
;
; THE SCALE. The arguments numer and denom are 2 points, and give the scale for the text. FMSwapFont
; selects a font for the size and the scale. StdTxMeas then changes the 2 points into the scale that
; stays. It does not apply this scale. TextWidth and MeasureText multiply the width by it, and
; GetFontInfo multiplies the measures. In DrText, StretchBits applies it to the pixels.
;
; FAULTS. StdText and GetRect_StdText have faults.

;---------------------------------------------------------------------------------------------------
; StdText                                                                                   $019508
;
; The standard routine for text. If a picture is open, it records the text. Then STDDEVLOOP draws it
; with DrText on each screen that the text touches. The text can have more than 255 characters, but
; a picture has only one byte for the number. Thus the routine does the work in parts of 255
; characters.
;
; The picture record picSave keeps the attributes of the last text. The routine records an attribute
; only if it changed, but pnLocHFrac each time that it is not 1/2. After each PutPic call it must
; get the address of the record again, because the record is a relocatable block.
;
; A picture of version 1 is for older machines. It gets no fraction of the pen position and no extra
; width for characters, and a replacement for the arithmetic text modes of Color QuickDraw.
;
; There are 2 faults if a program clears the highlight bit of HiliteMode before the call. A text
; without characters does not set the bit again, thus the next operation gets the highlight. In a
; text of more than 255 characters, only the first part gets it, and the others invert. The
; bit has an effect only in the modes srcXor and patXor, and with 2 bits or more for each pixel.
;
; In:    4(SP).L  denom, a Point: the denominator of the scale
;        8(SP).L  numer, a Point: the numerator of the scale
;        12(SP).L  the address of the characters
;        16(SP).W  the number of characters
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Text.a:480-855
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
        SLE       -(SP)                         ; keep the answer: 0 = a picture is open
        BLE.W     StdText.NOTPIC                ; no picture is open, or pnVis is less than -1
        ; A picture is open. Record the attributes that are different from those of the last text.
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    txFont(A3),D7
        CMP.W     picTxFont(A4),D7
        BEQ.S     StdText.FONTOK
        MOVEQ     #opTxFont,D0
        JSR       DPUTPICOP(PC)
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
        JSR       DPUTPICOP(PC)
        MOVE.B    D7,D0
        JSR       DPutPicByte(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.B    D7,picTxFace(A4)
StdText.FACEOK:
        MOVE.W    txMode(A3),D7
        CMP.W     picTxMode(A4),D7
        BEQ.S     StdText.MODEOK
        CMPI.W    #pictVersion,picVersion(A4)
        BNE.S     StdText.DOMODE                ; version 2 has all modes
        BTST      #5,D7                         ; bit 5: the arithmetic modes, and hilite (50), which becomes srcXor
        BEQ.S     StdText.DOMODE                ; not one of these modes
        ANDI.W    #7,D7                         ; 0 = blend to 7 = adMin
        MOVE.B    StdText.ARITHMODE(PC,D7.W),D7 ; the old mode that is the nearest to it
        CMP.W     picTxMode(A4),D7
        BEQ.S     StdText.MODEOK
StdText.DOMODE:
        MOVEQ     #opTxMode,D0
        JSR       DPUTPICOP(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picTxMode(A4)
        BRA.S     StdText.MODEOK
StdText.ARITHMODE:
        DC.B srcCopy,srcBic,srcXor,srcOr        ; for blend, addPin, addOver, subPin
        DC.B      srcOr,srcBic,srcXor,srcOr     ; for transparent, adMax, subOver, adMin
StdText.MODEOK:
        MOVE.W    txSize(A3),D7
        CMP.W     picTxSize(A4),D7
        BEQ.S     StdText.SIZEOK
        MOVEQ     #opTxSize,D0
        JSR       DPUTPICOP(PC)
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
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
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
        JSR       DPUTPICOP(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVE.L    D5,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,picTxNumer(A4)
        MOVE.L    D5,picTxDenom(A4)
        ; The fraction of the pen position and the extra width are only for pictures of version 2.
StdText.NUMEROK:
        CMPI.W    #pictVersion,picVersion(A4)
        BEQ.S     StdText.CHOOSEOP
        MOVE.W    pnLocHFrac(A3),D7
        CMPI.W    #-$8000,D7                    ; one half is the usual value
        BEQ.S     StdText.CheckXtra             ; do not record it
        MOVEQ     #opPnLocHFrac,D0
        JSR       DPUTPICOP(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
StdText.CheckXtra:
        MOVE.W    chExtra(A3),D7
        CMP.W     picChExtra(A4),D7
        BEQ.S     StdText.CHOOSEOP
        MOVEQ     #opChExtra,D0
        JSR       DPUTPICOP(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,picChExtra(A4)
        ; Record the position. There are 4 opcodes: one with the full position, and 3 with the
        ; distance from the last text.
StdText.CHOOSEOP:
        MOVE.L    pnLoc(A3),D5                  ; D5 = the position of this text
        SUB.W     picTxLoc+h(A4),D5             ; - the position of the last text, the 2 words one after the other
        SWAP      D5
        SUB.W     picTxLoc+v(A4),D5
        SWAP      D5                            ; the vertical distance is in the high word again
        MOVE.L    D5,D0
        ANDI.L    #$FF00FF00,D0                 ; the 2 distances must be from 0 to 255
        BEQ.S     SHORT_StdText                 ; they are: use a short opcode
        MOVEQ     #opLongText,D0
        JSR       DPUTPICOP(PC)
        MOVE.L    pnLoc(A3),-(SP)
        JSR       PutPicLong(PC)
        BRA.S     StdText.TEXT2
SHORT_StdText:
        MOVE.L    D5,D0                         ; is the vertical distance 0?
        ANDI.L    #$FF0000,D0
        BNE.S     StdText.DV
        MOVEQ     #opDHText,D0
        JSR       DPUTPICOP(PC)
        BRA.S     StdText.SHARE2
StdText.DV:
        TST.B     D5                            ; is the horizontal distance 0?
        BNE.S     StdText.DHDV
        MOVEQ     #opDVText,D0
        JSR       DPUTPICOP(PC)
        BRA.S     StdText.SHARE1
StdText.DHDV:
        MOVEQ     #opDHDVText,D0                ; both distances
        JSR       DPUTPICOP(PC)
        MOVE.B    D5,D0                         ; the horizontal distance
        JSR       DPutPicByte(PC)
StdText.SHARE1:
        SWAP      D5                            ; to the vertical distance
StdText.SHARE2:
        MOVE.B    D5,D0                         ; the horizontal or the vertical distance
        JSR       DPutPicByte(PC)
StdText.TEXT2:
        MOVE.B    D6,D0                         ; the number of characters
        JSR       DPutPicByte(PC)
        MOVE.L    dtxText(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)                ; the characters
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    pnLoc(A3),picTxLoc(A4)
StdText.NOTPIC:
        PEA       StdDraw_StdText(PC)           ; draws the text
        PEA       GetRect_StdText(PC)           ; gives its rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        TST.B     (SP)+                         ; is a picture open?
        BNE.S     StdText.NOTAPIC               ; no
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    pnLocHFrac(A3),picLocHFrac(A4) ; this routine does not read it
StdText.NOTAPIC:
        SUB.W     D6,dtxCount(A6)
        BLE.S     GOHOME_StdText
        MOVEA.L   dtxText(A6),A0
        ADDA.W    D6,A0
        MOVE.L    A0,dtxText(A6)                ; the next part starts here
        BRA.W     TXTLOOP                       ; more characters
GOHOME_StdText:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        RTD       #$E

;---------------------------------------------------------------------------------------------------
; GetRect_StdText                                                                           $019724
;
; Gives the rectangle of a text for STDDEVLOOP. The loop calls it only if the machine has more than
; one screen, to find the screens that the text touches.
;
; The routine measures with the device of the last text, LastTxGDevice, because the Font Manager has
; the font for that device.
;
; There is a fault: _StdTxMeas gives the width before the scale, and changes the 2 copies of numer
; and denom to the scale that remains. The routine ignores them. Thus the rectangle of a larger text
; is too narrow, and a second screen can lose its part of the text. Apple's later source multiplies
; by the horizontal scale here (Text.a:889-894).
;
; Name:  Apple, Text.a:864 (GetRect)
; In:    4(SP).L  the address for the rectangle
;        D6.W  the number of characters
;        A3.L  the port
;        A6    the stack frame of StdText
; Out:   the rectangle, in local coordinates. The routine removes the argument
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw/Text.a:864-907
;---------------------------------------------------------------------------------------------------
GetRect_StdText:
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1                      ; A1 = the rectangle
        MOVE.L    D0,-(SP)                      ; the return address again
        MOVE.L    TheGDevice,-(SP)              ; keep the current device
        MOVE.L    LastTxGDevice,TheGDevice
        MOVE.L    pnLoc(A3),D0                  ; an empty rectangle at the pen
        MOVE.L    D0,topLeft(A1)
        MOVE.L    D0,botRight(A1)
        MOVE.L    dtxNumer(A6),-(SP)            ; copies, because _StdTxMeas changes them
        MOVE.L    dtxDenom(A6),-(SP)
        SUBQ.W    #8,SP                         ; a FontInfo record below them
        MOVEA.L   SP,A0
        MOVE.L    A1,-(SP)                      ; keep the address of the rectangle
        CLR.W     -(SP)                         ; space for the result
        MOVE.W    D6,-(SP)
        MOVE.L    dtxText(A6),-(SP)
        PEA       $C(A0)                        ; the copy of numer
        PEA       8(A0)                         ; the copy of denom
        MOVE.L    A0,-(SP)
        JSR       ([$11B4.W,ZA0,ZA0.W])         ; _StdTxMeas
        MOVE.W    (SP)+,D0                      ; the width
        MOVEA.L   (SP)+,A1
        ADD.W     D0,right(A1)
        MOVE.W    (SP)+,D0                      ; the ascent
        SUB.W     D0,top(A1)
        MOVE.W    (SP)+,D0                      ; the descent
        ADD.W     D0,bottom(A1)
        ADDA.W    #$C,SP                        ; remove widMax, leading, denom and numer
        MOVE.L    (SP)+,TheGDevice              ; the device of the caller
        RTS

;---------------------------------------------------------------------------------------------------
; StdDraw_StdText                                                                           $019780
;
; Draws one part of a text on the current device, for STDDEVLOOP. DrText also moves the pen.
;
; Name:  Apple, Text.a:209 (NOTPIC)
; In:    D6.W  the number of characters
;        A6    the stack frame of StdText
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Text.a:916-921
;---------------------------------------------------------------------------------------------------
StdDraw_StdText:
        MOVE.W    D6,-(SP)
        MOVE.L    dtxText(A6),-(SP)
        MOVE.L    dtxNumer(A6),-(SP)
        MOVE.L    dtxDenom(A6),-(SP)
        JSR       DrText(PC)
        RTS
