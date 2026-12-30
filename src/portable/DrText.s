; DrText.s
; Draws text at the pen and moves the pen
; $0200D4-$02081E
;
; The start of StdText.s also tells about this file.
;
; FAULTS. DrText has faults.

;---------------------------------------------------------------------------------------------------
; DrText                                                                                    $0200D4
;
; Draws text at the pen and moves the pen. StdText calls it. It does not use grafProcs.
;
; There are 2 ways. The fast way writes the characters directly on the screen. It is possible only
; if the mode is srcOr, there is no scale, none of the styles bold, italic, underline, outline and
; shadow, and the clip area is a rectangle. If colrBit is not negative, the text must also be black
; on white in that color plane. The slow way writes them into a buffer on the stack, adds the style
; there, and moves the buffer to the screen with StretchBits. The loop that draws the characters is
; the same for the two ways.
;
; There is a bug for a font without a missing symbol. For a character that is not in this font, the
; loop gets the next character but does not count this one ($020442). Thus the routine draws one
; character after the end of the text for each such character.
;
; There is also a limit. The routine does not draw a character of 129 to 256 rows ($0204FA).
; For a larger number of rows only the low byte of the number counts.
; If fNDescent is not negative, DrText uses it as the high word of the offset to the width table.
; Thus it can use a font of more than 128 KB.
;
; In:    4(SP).L  denom, a Point: the denominator of the scale
;        8(SP).L  numer, a Point: the numerator of the scale
;        12(SP).L  the address of the characters
;        16(SP).W  the number of characters
; Out:   pnLoc.h  the initial position + the width of the text. If there is not sufficient stack
;                  for one character, the pen does not move for it
; Uses:  A0
; Apple: QuickDraw 1984: DrawText.a:12-929. The ROM has 6 changes after that source:
;        the call through JStdTxMeas, the test for a negative colrBit, MULS for the first row on
;        the screen, the full pnLoc at $020328, _StackSpace, and the high word in fNDescent.
;        The source of 1994 has the same 6 changes:
;        QuickDraw/Classic/DrawText.m.a:132-980.
;---------------------------------------------------------------------------------------------------
DrText:
        LINK.W    A6,#dtxDenom0                 ; dtxDenom0 is the last field, thus this is the size of the frame
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,dtxSaveSP(A6)
        MOVE.L    A5,dtxSaveA5(A6)              ; the character loop uses A5 for data
        MOVEA.L   GrafGlobals(A5),A4
        MOVEA.L   thePort(A4),A3
        MOVE.L    dtxNumer(A6),dtxNumer0(A6)    ; StdTxMeas changes the 2 arguments, and a call of itself at $020346 gives the initial scale
        MOVE.L    dtxDenom(A6),dtxDenom0(A6)
        ; Measure the text. StdTxMeas also selects the font, and its output record tells how to draw
        ; it.
        CLR.W     -(SP)                         ; space for the width
        MOVE.W    dtxCount(A6),-(SP)
        BLE.W     DrText.GOHOME                 ; no characters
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
        ; A bug: a font of 256 rows or more has a high byte that is not 0. Then the characters start
        ; at that row, and the number of rows is only the low byte. The Font Manager usually adds a
        ; height table to the font. That table has the same bug: see BuildCharTable. A clip area
        ; that cuts rows also puts only a low byte here.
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
        BEQ.S     DrText.NOSLOP                 ; srcCopy draws white pixels also, thus the width must be correct
        CMPI.W    #3,D0
        BGT.S     DrText.NOSLOP                 ; not a mode from srcOr to srcBic
        ADDI.W    #$20,D2                       ; 32 pixels more for italic and bold characters
DrText.NOSLOP:
        MOVE.W    D2,dtxTextRect+right(A6)      ; the right side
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
        BEQ.S     DrText.NOSTRCH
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
DrText.NOSTRCH:
        ADD.W     D1,pnLoc+h(A3)                ; move the pen
        TST.W     pnVis(A3)
        BLT.W     DrText.GOHOME                 ; the pen is not visible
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
        BEQ.W     DrText.GOHOME                 ; no pixel is in all 4 rectangles
        LEA       fRowWords+2(A2),A0
        MOVE.L    A0,dtxFontBits(A6)            ; after the 13 words of the font record
        MOVE.W    fRowWords(A2),D1
        ADD.W     D1,D1                         ; words to bytes
        MOVE.W    D1,dtxFontRow(A6)
        MOVE.W    fFRectHeight(A2),dtxHeight(A6)
        ; Is the text plain? Then draw directly on the screen.
        TST.W     fmOutBold(A4)                 ; bold and italic: the 2 bytes must be 0
        BNE.W     DrText.NOTFAST
        CMPI.W    #srcOr,txMode(A3)
        BNE.W     DrText.NOTFAST
        TST.W     fmOutULThick(A4)              ; underline and shadow: the 2 bytes must be 0
        BNE.W     DrText.NOTFAST
        TST.B     dtxStretch(A6)                ; there is a scale
        BNE.W     DrText.NOTFAST
        MOVE.W    colrBit(A3),D1
        BMI.S     DrText.NOCOLOR                ; no color
        MOVE.L    bkColor(A3),D0
        NOT.L     D0
        AND.L     fgColor(A3),D0
        BTST      D1,D0                         ; the foreground bit must be 1 and the background bit 0
        BEQ.W     DrText.NOTFAST                ; they are not: ColorMap changes the mode
        ; The clip region must be a rectangle. The part of the visible region in the text must also
        ; be a rectangle.
DrText.NOCOLOR:
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0
        MOVEQ     #rgnData,D0                   ; the size of a region that is a rectangle
        CMP.W     (A0),D0                       ; rgnSize
        BNE.S     DrText.NOTFAST
        MOVEA.L   visRgn(A3),A1
        MOVEA.L   (A1),A0
        CMP.W     (A0),D0
        BEQ.S     DrText.fast                   ; visRgn is a rectangle
        MOVE.L    A1,-(SP)
        PEA       dtxMinRect(A6)
        JSR       TrimRect(PC)
        BLT.W     DrText.GOHOME                 ; no pixel is visible
        BGT.S     DrText.NOTFAST                ; the visible part is not a rectangle
        ; The fast way. If the clip area cuts the text at the top or the bottom, draw only the rows
        ; between.
DrText.fast:
        ST        dtxFast(A6)
        MOVE.W    dtxMinRect(A6),D0             ; the top that is visible
        MOVE.W    dtxMinRect+bottom(A6),D1      ; the bottom that is visible
        SUB.W     dtxTextRect(A6),D0            ; D0 = the rows to leave out at the top
        BNE.S     DrText.VCLIP                  ; the top is not visible
        CMP.W     dtxTextRect+bottom(A6),D1
        BEQ.S     DrText.VCLIPOK                ; all rows are visible
DrText.VCLIP:
        CLR.B     dtxHasHeight(A6)              ; the height table does not know the clip area
        MOVE.B    D0,dtxTopHt(A6)               ; the first row
        SUB.W     dtxMinRect(A6),D1
        MOVE.B    D1,dtxTopHt+1(A6)             ; the number of rows
        ; The screen is the buffer. Hide the cursor if it is in the text.
DrText.VCLIPOK:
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
        BRA.W     DrText.GETPTRS
        ; The slow way. Calculate the size of the buffer. Its left side is the start of a word on
        ; the screen. Thus the copy of the characters has no shift, if there is no scale.
DrText.NOTFAST:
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
        MOVEA.L   $0594,A0                      ; _StackSpace: the free bytes of the stack
        JSR       (A0)
        CMP.L     D0,D2
        BLE.S     DrText.stackOK                ; the space is sufficient
        ; The stack is too small. Draw the text in 2 halves, each with a smaller buffer.
        MOVE.L    dtxPenLoc(A6),pnLoc(A3)       ; the pen goes back
        MOVE.W    dtxCount(A6),D7
        LSR.W     #1,D7
        BEQ.W     DrText.GOHOME                 ; one character is too large: draw nothing, and do not move the pen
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
        BRA.W     DrText.GOHOME
        ; Get the buffer on the stack. An empty long word stays before and after it.
DrText.stackOK:
        SUBQ.W    #1,D3
        CLR.L     -(SP)                         ; the loops write one long word too many
        MOVE.L    SP,dtxBufEnd(A6)
DrText.CLRLOOP:
        CLR.L     -(SP)                         ; each cycle gets and clears 4 bytes
        DBF       D3,DrText.CLRLOOP
        MOVE.L    SP,dtxBufStart(A6)
        CLR.L     -(SP)
        ; Find the tables of the font. The location table comes after the font bitmap, then the
        ; offset and width table, and then the 2 optional tables.
DrText.GETPTRS:
        LEA       fRowWords+2(A2),A0
        MOVE.W    fFRectHeight(A2),D0
        MULU.W    dtxFontRow(A6),D0             ; the size of the font bitmap
        ADDA.L    D0,A0
        MOVE.L    A0,dtxLocTab(A6)
        MOVE.W    fNDescent(A2),D0              ; a large font has the high word of the offset here
        SWAP      D0
        BPL.S     DrText.notNegative            ; positive: this is a high word
        MOVEQ     #0,D0
DrText.notNegative:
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
        BEQ.S     DrText.NOWID
        ADD.W     D0,D0                         ; the height table comes after it
DrText.NOWID:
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
        BRA.S     DrText.NEXTCH                 ; start with the first character
DrText.SPACECH:
        MOVE.L    dtxSpWidth(A6),D1
        ADD.L     D1,dtxCharLoc(A6)
DrText.SKIPCH:
        SUBQ.W    #1,dtxCount(A6)               ; one character less
        BLE.W     DrText.STRDONE                ; the end of the text
        ; The loop for the characters. A0 is free, A1 is the text.
DrText.NEXTCH:
        CLR.W     D0
        MOVE.B    (A1)+,D0
        CMPI.B    #$20,D0                       ; a space
        BEQ.S     DrText.SPACECH                ; it has no pixels
        ; Find the character in the font.
        MOVEA.L   WidthPtr,A0
        MOVE.W    D0,D4
        LSL.W     #2,D4
        MOVE.L    0(A0,D4.W),D4                 ; D4 = the width of the character
        SUB.W     dtxFirstCh(A6),D0             ; the position in the tables
        CMP.W     dtxMaxMin(A6),D0
        BLS.S     DrText.OKCHAR                 ; the font has this code
DrText.missing:
        MOVE.W    dtxMaxMin(A6),D0              ; the missing symbol comes after the last character
        ADDQ.W    #1,D0
        ADD.W     D0,D0
        MOVEA.L   dtxWidthTab(A6),A0
        MOVE.W    0(A0,D0.W),D3
        BPL.S     DrText.NOTMISS                ; the font has it
        BRA.S     DrText.NEXTCH                 ; it does not: this branch does not count the character
DrText.OKCHAR:
        ADD.W     D0,D0                         ; the font has the character
        MOVEA.L   dtxWidthTab(A6),A0
        MOVE.W    0(A0,D0.W),D3                 ; the high byte is the offset, the low byte the width
        BMI.S     DrText.missing                ; negative: the character is not in the font
DrText.NOTMISS:
        LSR.W     #8,D3                         ; the offset
        ADD.W     dtxCharLoc(A6),D3             ; D3 = the left side in the buffer
        ADD.L     D4,dtxCharLoc(A6)             ; the next character starts here
        MOVEA.L   dtxLocTab(A6),A0
        MOVE.W    0(A0,D0.W),D1                 ; D1 = the left side in the font bitmap
        MOVE.W    2(A0,D0.W),D2                 ; the next entry is the right side
        SUB.W     D1,D2
        BLE.S     DrText.SKIPCH                 ; no pixels
        ADD.W     D3,D2                         ; D2 = the right side in the buffer
        TST.B     dtxHasHeight(A6)
        BEQ.S     DrText.NOHEIGHT
        MOVEA.L   dtxHeightTab(A6),A0
        MOVE.W    0(A0,D0.W),dtxTopHt(A6)       ; the first row and the number of rows
        ; The fast way: cut the character at the left and right sides of the clip area.
DrText.NOHEIGHT:
        TST.B     dtxFast(A6)
        BEQ.S     DrText.HORIZOK                ; the buffer has space for all characters
        CMP.W     dtxMinRect+left(A6),D3
        BGE.S     DrText.leftOK                 ; the left side is in the clip area
        CMP.W     dtxMinRect+left(A6),D2
        BLE.W     DrText.SKIPCH                 ; all of it is at the left of the clip area
        MOVE.W    dtxMinRect+left(A6),D0
        SUB.W     D3,D0                         ; D0 = the pixels to leave out
        ADD.W     D0,D1
        ADD.W     D0,D3
        CMP.W     dtxMinRect+right(A6),D2
        BLE.S     DrText.HORIZOK
        BRA.S     DrText.TRIMRT
DrText.leftOK:
        CMP.W     dtxMinRect+right(A6),D2
        BLE.S     DrText.HORIZOK                ; all of it is in the clip area
        CMP.W     dtxMinRect+right(A6),D3
        BGE.W     DrText.STRDONE                ; all of it is at the right. No test of the characters after it, but the next one can start more to the left
DrText.TRIMRT:
        MOVE.W    dtxMinRect+right(A6),D2       ; cut the right side
        ; Calculate the shift, the addresses and the masks. The loops read a long word from the
        ; font, shift it and write one word.
DrText.HORIZOK:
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
        BMI.W     DrText.SKIPCH                 ; do not draw the character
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
        BEQ.S     DrText.WORD1                  ; all pixels in one word
        SUBQ.W    #1,D6
        BEQ.S     DrText.LONG1                  ; in 2 words
        ADDQ.W    #1,D7                         ; the loop starts at its DBF
        BRA.S     DrText.WIDE1
        ; The character is in 3 words or more. This is the slow loop for wide characters.
DrText.MAIN1:
        MOVE.L    (A4),D0
        ADDQ.W    #2,A4
        LSR.L     D5,D0
        AND.W     D1,D0
        OR.W      D0,(A5)+
        MOVEQ     #-1,D1                        ; only the first word has the left mask
        DBF       D2,DrText.MAIN1
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D4,D0
        OR.W      D0,(A5)
        MOVEA.L   dtxSrcPtr(A6),A4              ; the next row
        ADDA.W    A2,A4
        MOVEA.L   dtxDstPtr(A6),A5
        ADDA.W    A3,A5
DrText.WIDE1:
        MOVE.L    A4,dtxSrcPtr(A6)              ; the next row
        MOVE.L    A5,dtxDstPtr(A6)
        MOVE.W    D3,D1                         ; the left mask
        MOVE.W    D6,D2                         ; the number of words - 2, for the DBF
        DBF       D7,DrText.MAIN1
        SUBQ.W    #1,dtxCount(A6)
        BGT.W     DrText.NEXTCH
        BRA.W     DrText.STRDONE                ; the end of the text
DrText.LONG1:
        SUBQ.W    #2,A3                         ; (A5)+ adds 2 in each row
        ; The character is in 2 words.
DrText.LONG1A:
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
        DBF       D7,DrText.LONG1A
        SUBQ.W    #1,dtxCount(A6)
        BGT.W     DrText.NEXTCH
        BRA.W     DrText.STRDONE
DrText.WORD1:
        AND.W     D4,D3                         ; one mask for the left and the right side
        ; The character is in one word. This is the usual condition.
DrText.WORD1B:
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D3,D0
        OR.W      D0,(A5)
        ADDA.W    A2,A4
        ADDA.W    A3,A5
        DBF       D7,DrText.WORD1B
        SUBQ.W    #1,dtxCount(A6)
        BGT.W     DrText.NEXTCH
        ; The end of the text. The fast way is complete. The slow way now adds the style to the
        ; buffer.
DrText.STRDONE:
        MOVEA.L   dtxSaveA5(A6),A5              ; A5 of the program again
        TST.B     dtxFast(A6)
        BEQ.S     DrText.style                  ; the buffer
        JSR       ShowCursor(PC)                ; the end of the fast way
        BRA.W     DrText.GOHOME
DrText.style:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3
        MOVEA.L   fontPtr(A0),A4
        MOVEA.L   fmOutFontH(A4),A2
        MOVEA.L   (A2),A2
        MOVE.W    dtxCharLoc(A6),D7
        SUB.W     fKernMax(A2),D7               ; D7 = the pen after the text, in the buffer
DrText.CKBOLD:
        CLR.W     D2
        MOVE.B    fmOutBold(A4),D2              ; the number of pixels
        BRA.S     DrText.NXTBOLD                ; 0: not bold
        ; Bold: shift the buffer 1 pixel to the right and OR it with itself. Do this for each pixel
        ; of bold.
DrText.BOLDIT:
        MOVEA.L   dtxBufStart(A6),A0
        MOVE.W    dtxBufSize(A6),D1
        SUB.W     D0,D0                         ; clears the X bit
DrText.BOLDLP:
        MOVE.L    (A0),D0                       ; the next long word
        ROXR.L    #1,D0                         ; the X bit moves a pixel from one long word to the next
        OR.L      D0,(A0)+
        DBF       D1,DrText.BOLDLP              ; one cycle more than the buffer has: the empty long word at its end
DrText.NXTBOLD:
        DBF       D2,DrText.BOLDIT
        ; Italic: shift each row more than the row below it. Start at the bottom.
        ; There is a bug: the loop does one cycle too many. The last row does not move, but the
        ; count is the number of all rows. The last cycle writes one row above the buffer. The empty
        ; long word is the end of that row, and the other bytes are below the stack pointer. No step
        ; after this one reads the row, thus the text is correct. The source of 1984 has the same
        ; loop (DrawText.a:682-712).
        CLR.W     D2
        MOVE.B    fmOutItalic(A4),D2            ; the slope: 1/16 pixels for each row
        BEQ.S     DrText.CHECKUL                ; not italic
        MOVEA.L   dtxBufEnd(A6),A1
        MOVE.W    dtxBufRow(A6),D3
        SUBA.W    D3,A1                         ; the end of the row before the last row: the last row does not move
        LSR.W     #1,D3
        SUBQ.W    #1,D3
        MOVE.W    dtxHeight(A6),D6              ; all rows: one too many
        CLR.W     D4
        BRA.S     DrText.DOSLANT                ; D4 = the distance for this row, in 1/16 pixels
DrText.NXTROW:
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
DrText.NXTWORD:
        MOVE.L    (A0),D0                       ; from right to left, because source and destination are the same row
        SUBQ.W    #2,A0
        LSR.L     D5,D0
        MOVE.W    D0,-(A1)
        DBF       D1,DrText.NXTWORD
DrText.DOSLANT:
        DBF       D6,DrText.NXTROW
        ; Underline: draw a line in row 2 below the base line. Where a character goes below the base
        ; line, keep 1 pixel free at each side of it.
DrText.CHECKUL:
        TST.B     fmOutULThick(A4)
        BEQ.W     DrText.NOTUL                  ; no underline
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
        BLT.S     DrText.NOTUL                  ; no space for an underline
        BEQ.S     DrText.ONLY2                  ; only 2 rows: A2 stays on the first one
        ADDA.W    D1,A2                         ; A2 = row 3 below the base line
        ADDA.W    D1,A2
DrText.ONLY2:
        SUBA.W    D1,SP                         ; get space for one row
        MOVE.L    A3,-(SP)
        LEA       4(SP),A3                      ; A3 = this space
        LSR.W     #2,D1                         ; bytes to long words
        SUBQ.W    #1,D1
        MOVE.W    D1,D2
        SUB.W     D0,D0
DrText.UL1:
        MOVE.L    (A0)+,D0                      ; the pixels of the 3 rows
        OR.L      (A1)+,D0
        OR.L      (A2)+,D0
        MOVE.L    D0,(A3)
        ROXR.L    #1,D0                         ; 1 pixel to the right
        OR.L      D0,(A3)+
        DBF       D1,DrText.UL1
        MOVEA.L   A1,A0
        SUB.W     D0,D0
DrText.UL2:
        MOVE.L    -(A3),D0
        ROXL.L    #1,D0                         ; 1 pixel to the left
        OR.L      (A3),D0
        NOT.L     D0                            ; the underline is where no character is near
        OR.L      D0,-(A1)                      ; row 2 below the base line
        DBF       D2,DrText.UL2
        MOVEA.L   (SP)+,A3
        ; Remove the part of the underline after the end of the text. StretchBits cuts its left
        ; side.
        MOVE.W    dtxBufRow(A6),D0
        LSL.W     #3,D0                         ; bytes to pixels
        SUB.W     D7,D0                         ; the pixels after the text
        SUBQ.W    #1,D0
        LSR.W     #4,D0                         ; the full words
        BRA.S     DrText.UL3
DrText.ULTRIM:
        CLR.W     -(A0)
DrText.UL3:
        DBF       D0,DrText.ULTRIM
        ADD.W     dtxBufLeft(A6),D7
        MOVE.W    D7,D0                         ; the position from the left side of the bitmap
        SUB.W     portBits+bounds+left(A3),D0
        JSR       RightMask(PC)
        AND.W     D0,-(A0)                      ; the word where the text stops
        ; Prepare the arguments for StretchBits: a region that cuts nothing, a BitMap for the
        ; buffer, and one for the screen.
DrText.NOTUL:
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
        BEQ.W     DrText.NOSHAD                 ; only the characters
        MOVE.W    dtxBufRow(A6),D0              ; bytes in a row = long words in 4 rows
        SUBQ.W    #1,D0
        CLR.L     -(SP)                         ; an empty long word after buffer 2. No loop writes it
        MOVE.L    SP,dtxShadowEnd(A6)
DrText.CLR2:
        CLR.L     -(SP)                         ; 4 empty rows
        DBF       D0,DrText.CLR2
        MOVE.W    dtxBufSize(A6),D0
        SUBQ.W    #1,D0
        MOVEA.L   dtxBufEnd(A6),A0
DrText.COPYLP:
        MOVE.L    -(A0),-(SP)                   ; from the end to the start
        DBF       D0,DrText.COPYLP
        MOVE.L    SP,dtxShadowBuf(A6)
        ; Make the pixels of buffer 2 thicker: to the right and down, each time by 1 pixel more than
        ; the shadow count.
        CLR.L     -(SP)
        ANDI.W    #3,D3                         ; from 1 to 3
        MOVE.W    D3,D2
DrText.ACROSS1:
        MOVEA.L   dtxShadowBuf(A6),A0           ; 1 pixel more to the right
        MOVE.W    dtxBufSize(A6),D1
        SUB.W     D0,D0
DrText.ACROSS2:
        MOVE.L    (A0),D0                       ; the next long word
        ROXR.L    #1,D0
        OR.L      D0,(A0)+
        DBF       D1,DrText.ACROSS2
        DBF       D2,DrText.ACROSS1
        MOVEA.L   dtxShadowBuf(A6),A2
DrText.DOWN1:
        MOVEA.L   dtxShadowEnd(A6),A1           ; the destination: the last row
        MOVEA.L   A1,A0
        SUBA.W    dtxSrcBits+rowBytes(A6),A0    ; the source: one row above
DrText.DOWN2:
        MOVE.L    -(A0),D0                      ; the next long word
        OR.L      D0,-(A1)
        CMPA.L    A2,A0
        BGT.S     DrText.DOWN2                  ; until the source is the first row
        DBF       D3,DrText.DOWN1               ; D3 + 1 times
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
        ; Draw the characters. After a shadow the mode is srcXor. If txMode is srcOr, the characters
        ; become white in the black shadow, and only the outline and the shadow stay.
DrText.NOSHAD:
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
DrText.GOHOME:
        MOVEA.L   dtxSaveSP(A6),SP              ; releases the buffers
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$E,SP
        JMP       (A0)
