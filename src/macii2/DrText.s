; DrText.s
; QuickDraw: code that draws characters (QuickDraw/DrawText.a)
; $019F28-$01AB94
;
; This file has one routine, DrText. It draws characters at the pen, on the current graphics device
; (TheGDevice). It also moves the pen by the width of the text. StdText gives it a maximum of 255
; characters. StdText calls it, one time for each active screen that the text touches. With only 1
; screen, or if the port is not on the screen, there is 1 call. If the pen is not visible, or no
; part of the text is in the clip area, DrText only moves the pen.
;
; THE FONT RECORD. DrText uses these fields and tables:
;
;     0       fFontType: bit 0 = there is a height table, bit 1 = there is a width table,
;             bits 2-3 = the depth (0 to 3 = 1, 2, 4 or 8 bits for each pixel), bit 9 = the font has
;             colors
;     2, 4    fFirstChar and fLastChar
;     8       fKernMax, where the first pixel of a character can be, relative to the pen
;     $A      fNDescent: if it is not negative, the high word of fOWTLoc, for a large font
;     $E      fFRectHeight, the number of rows
;     $10     fOWTLoc, the number of words from here to the offset table
;     $12     fAscent, and fDescent at $14
;     $18     fRowWords, the number of words in a row of the font bitmap, for a depth of 1 bit
;     $1A     the font bitmap, with all characters side by side
;     then    the location table: the left side of each character in the bitmap, one word each. It
;             counts pixels, not bits
;     fOWTLoc the offset table: the high byte is the distance of the character from fKernMax, the
;             low byte its width. -1: the character is not in the font
;     then    the width table, if there is one. DrText does not use it
;     then    the height table, if there is one: the first row and the number of rows
;
; The width of each character comes from the width table of the Font Manager, not from the font.
;
; THE DEPTH OF THE FONT. The Font Manager can give a font with 1, 2, 4 or 8 bits for each pixel
; (FontManager.s). If the font has the depth of the port, the copy to the port is faster. In the
; mode srcOr, a font with colors must have a mask, because an OR of 2 pixel values gives the number
; of a different color. A mask is a bitmap with 1 bit for each pixel. Only the pixels with a 1 in it
; go to the port. The width table has the handle of the same font with 1 bit for each pixel
; (widTabFont), and the mask comes from this font. DrText then draws each character 2 times: into
; the buffer and into the buffer for the mask. If this font is not in memory, the text is its own
; mask.
;
; THE FAST METHOD. DrText writes the characters directly into the memory of the screen. This is
; possible only with all these conditions:
;
;     - The text has no style that DrText must make, and no scale.
;     - The mode is srcOr. On a device with 1 bit for each pixel, subPin, transparent and
;       adMin become srcOr. The foreground is black, or the background is white for a font with
;       colors. Then the pixels of the font are correct as they are.
;     - The font has the same depth as the port.
;     - clipRgn is a rectangle, and the part of the text in visRgn is a rectangle.
;     - The port draws on the current device, and not in other memory.
;
; THE SLOW METHOD. For all other text, DrText makes a buffer on the stack with the depth of the
; font, and draws the characters into it. It fills the buffer with white. For a font with colors, or
; for an arithmetic mode other than hilite, it uses the background color. But for the mode srcXor or
; a font with 1 bit, the buffer is always white. Then it does these steps:
;
;     1. Bold: OR the buffer with a copy that is 1 pixel to the right. The number of times is in the
;        output record of the Font Manager.
;     2. Italic: move each row to the right, more for a higher row.
;     3. Underline: a line in the second row below the base line. The line stops 1 pixel before and
;        after a character that goes below the base line.
;     4. Outline and shadow: make the text thicker in a second buffer, and remove the characters
;        from it. In a black and white port, the area in the outline becomes white for the mode
;        srcOr, and black for srcBic.
;     5. StretchBits (StretchBits.s) moves the buffer to the port. It applies the scale, the
;        mode, the colors, the depth of the port and the 3 regions for the clip.
;
; The styles move bits and not pixels. They are correct only for a font with 1 bit for each pixel.
; The Font Manager gives such a font if DrText must make a style.
;
; THE LOOP. The loop at .NEXTCH draws the characters for the 2 methods. In the fast one,
; cdtBufStart is an address on the screen. The code uses long words and bit fields (BFEXTU, BFINS),
; thus a shift is not necessary. For a font without colors and without a mask, and for the mask, it
; uses OR. For the other fonts it copies the pixels. If a different character has pixels at that
; position, the background of this character does not go there. An exception is at $01A852.
;
; TEXT IN PARTS. The buffers must have sufficient space on the stack, and the text buffer can have a
; maximum of 28 KB. If the space is too small, DrText tries again with half of the characters. After
; that, it draws the other parts. A part never has more characters than the part before it. DrText
; does not draw a character that is too large for the stack.
;
; THE PEN. DrText moves the pen before it draws. In a color port the pen has a fraction of 16 bits
; (pnLocHFrac). Thus the pen comes to the same position after 2 short texts as after one text with
; all their characters. In a black and white port, DrText removes the fraction of the width.
;
; FAULTS. DrText has faults.

;---------------------------------------------------------------------------------------------------
; DrText                                                                                    $019F28
;
; Draws text at the pen on the current device, and moves the pen. StdText calls it for each screen.
; It does not use grafProcs.
;
; There are 2 ways. The fast way writes the characters directly on the screen. It is possible only
; if the mode is srcOr with black, or with a white background for a color font. The font must have
; the depth of the screen, and there must be no scale and no style. The clip area must be a
; rectangle. The slow way writes them into a buffer on the stack, adds the style there, and moves
; the buffer to the port with StretchBits, which changes its depth and colors. The loop that draws
; the characters is the same for the two ways.
;
; A font can have 1, 2, 4 or 8 bits for each pixel, and it can have colors. In mode srcOr a color
; font needs a mask, because only the pixels of the characters must go to the port. The Font Manager
; gives a second font for the mask, in the width table. Each character then goes through the loop 2
; times: into the buffer and into the mask buffer.
;
; The buffers are on the stack. If the space is not sufficient, the routine draws the first half of
; the text, then the other parts.
;
; There is a bug for a font without a missing symbol. For a character that is not in this font, the
; loop gets the next character but does not count this one ($01A5C0). Thus the routine draws one
; character after the end of the text for each such character.
;
; These are more faults. In a color port the characters start with the wrong fraction of a pixel
; ($01A554): the routine reads pnLocHFrac after it moved the pen, and not the copy cdtPenHFrac. A
; character can be 1 pixel away from its position. Apple corrected this on 1988-01-21
; (DrawText.a:281). The fast way needs the screen: a port with other memory goes to the slow way at
; $01A324. But cdtHasMask is already 0 there. If the font has a mask font, StretchBits gets the
; address of the record cdtMaskBits, and no code filled that record. Apple's note of 1987-11-06 has
; a correction of this branch (DrawText.a:283). If one character alone is too large for the stack,
; the routine counts it 2 times ($01A3F4 and $01AB6C). Then it does not draw the last character of
; the text, and the pen stops before it. The styles move bits and not pixels. Bold, italic, outline
; and underline are right only for a font with 1 bit for each pixel.
;
; There is a limit: the routine does not draw a character of 129 to 256 rows ($01A66E).
; For a larger number of rows only the low byte of the number counts.
;
; In:    4(SP).L  denom, a Point: the denominator of the scale
;        8(SP).L  numer, a Point: the numerator of the scale
;        12(SP).L  the address of the characters
;        16(SP).W  the number of characters
; Out:   pnLoc.h  the initial position + the width of the text
;        pnLocHFrac  its fraction, in a color port
;        LastTxGDevice  the current device
; Uses:  A0
; Apple: QuickDraw/DrawText.a:409-5648. That routine also draws outline fonts
;---------------------------------------------------------------------------------------------------
DrText:
        ; The frame starts at an address that is a multiple of 4, because the 68020 is faster with
        ; long words there. If the stack is not at such an address, the routine moves it by 2, and
        ; all arguments are 2 bytes higher. D0 has this offset at each access to an argument.
        MOVEA.L   D0,A0                         ; keep D0
        MOVE.L    SP,D0
        ASR.W     #2,D0                         ; bit 1 of the address goes to the carry
        SCS       D0                            ; before the BCC: SCS does not change the condition codes
        BCC.S     DrText.STKOK
        SUBQ.W    #2,SP
DrText.STKOK:
        LINK.W    A6,#-cdtFrame
        ANDI.W    #2,D0                         ; 2 or 0
        MOVE.W    D0,cdtOffset(A6)
        MOVE.L    A0,D0
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,dtxSaveSP(A6)              ; the exit releases the buffers with it
        MOVE.L    A5,cdtSaveA5(A6)              ; the loop needs A5
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = the port
        MOVE.W    cdtOffset(A6),D0
        MOVE.L    dtxNumer(A6,D0.W),dtxNumer0(A6) ; _StdTxMeas changes the scale. A second part of the text needs the first values
        MOVE.L    dtxDenom(A6,D0.W),dtxDenom0(A6)
        CLR.W     cdtRemain(A6)                 ; 0 = the full text at one time
        MOVE.L    TheGDevice,LastTxGDevice      ; GetRect_StdText measures the next text with this device
        LEA       portBits(A3),A1
        LEA       cdtDstPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        MOVE.L    D1,cdtRealTopLeft(A6)         ; for _ShieldCursor
        ; Step 1: measure the text. This also gets the font. The loop for a text in parts comes back
        ;         here.
DrText.Iterate:
        MOVE.W    cdtOffset(A6),D0
        CLR.W     -(SP)                         ; space for the result
        MOVE.W    dtxCount(A6,D0.W),D1
        MOVE.W    D1,-(SP)
        BLE.W     DrText.GOHOME                 ; no characters
        MOVE.W    D1,cdtCount(A6)
        MOVE.L    dtxText(A6,D0.W),-(SP)
        PEA       dtxNumer(A6,D0.W)             ; the call can change numer and denom
        PEA       dtxDenom(A6,D0.W)
        PEA       cdtInfo(A6)
        MOVEA.L   JStdTxMeas,A0                 ; _StdTxMeas
        JSR       (A0)
        ADDQ.W    #2,SP                         ; remove the width without a fraction
        MOVE.L    fontAdj(A4),D1                ; D1 = the width, a Fixed number
        MOVEA.L   fontPtr(A4),A4                ; A4 = the font output record
        MOVEA.L   fmOutFontH(A4),A2
        MOVEA.L   (A2),A2                       ; A2 = the font record
        ; Step 2: look at the type of the font. Bits 2 and 3 have its depth, bit 9 tells that it has
        ;         colors.
        MOVE.W    fFontType(A2),D0
        BTST      #9,D0
        SNE       cdtColorFont(A6)
        LSR.W     #2,D0
        ANDI.W    #3,D0                         ; 0 to 3
        SNE       D2                            ; D2 = not 0: more than 1 bit for each pixel
        MOVE.W    D0,cdtBitShift(A6)
        MOVEQ     #1,D3
        LSL.W     D0,D3                         ; 1, 2, 4 or 8
        MOVE.W    D3,cdtFontDepth(A6)
        MOVE.W    fFRectHeight(A2),cdtTopHt(A6) ; below 256 rows the high byte is 0: from the first row, all rows
        BTST      #0,fFontType+1(A2)            ; bit 0 of the font type: there is a height table
        SNE       cdtHasHeight(A6)
        MOVE.W    fKernMax(A2),cdtKern(A6)      ; if it is negative, the pixels can start at the left of the pen
        CLR.L     cdtMaskPtr(A6)
        ; Step 3: find the transfer mode. Bit 6 is the mask bit: only the pixels of the mask go to
        ;         the port.
        MOVE.W    txMode(A3),D0
        ANDI.W    #$FFF7,D0                     ; without the pattern bit
        TST.B     cdtColorFont(A6)
        BEQ.S     DrText.noColors               ; no colors
        CMPI.W    #srcOr,D0
        BNE.S     DrText.noColors
        MOVEQ     #$40,D0                       ; srcOr with colors: srcCopy through a mask, because OR gives wrong pixel values
DrText.noColors:
        MOVE.W    D0,cdtMode(A6)                ; the mode is final
        BTST      #6,D0
        SNE       D3                            ; D3 = not 0: a mask
        BEQ.S     DrText.skipMask
        LEA       cdtSrcPix(A6),A0              ; the text is its own mask, if there is no mask font
        MOVE.L    A0,cdtMaskPtr(A6)
DrText.skipMask:
        BTST      #5,D0                         ; bit 5: an arithmetic mode
        BEQ.S     DrText.skipArith
        CMPI.W    #1,cdtDstPix+pmPixelSize(A6)
        BNE.S     DrText.skipArith              ; the port has space for the calculation
        LEA       ARITHMODE(PC),A0              ; black and white: use the nearest old mode
        ANDI.W    #7,D0
        MOVE.B    0(A0,D0.W),D0
        MOVE.W    D0,cdtMode(A6)
DrText.skipArith:
        AND.B     D2,D3                         ; a mask, and a font with more than 1 bit
        BEQ.S     DrText.maskKnown
        MOVEA.L   WidthPtr,A0
        MOVE.L    ([widTabFont.W,A0,ZA0.W]),D0  ; the font for the mask
        SNE       D3
        BEQ.S     DrText.maskKnown              ; it is not in memory: no mask font
        MOVEA.L   D0,A0                         ; its record
        MOVEQ     #0,D0
        MOVE.W    fRowWords(A0),D0
        ADD.L     D0,D0                         ; words to bytes
        MOVE.L    D0,cdtMaskFontRow(A6)
        LEA       fRowWords+2(A0),A0            ; its bitmap
        MOVE.L    A0,cdtMaskFont(A6)
        LEA       cdtMaskBits(A6),A0
        MOVE.L    A0,cdtMaskPtr(A6)
DrText.maskKnown:
        MOVE.B    D3,cdtHasMask(A6)
        OR.B      cdtColorFont(A6),D3
        MOVE.B    D3,cdtCopy(A6)
        ; Step 4: make the rectangle of the text. Make a copy of it for the scale.
        MOVE.L    pnLoc(A3),D2                  ; the pen
        MOVE.L    D2,cdtPenLoc(A6)
        MOVE.W    D2,dtxTextRect+left(A6)
        SWAP      D2
        MOVE.W    #-$8000,D2                    ; D2 = the horizontal position as a Fixed number, with the fraction 1/2
        CMPI.W    #srcOr,cdtMode(A6)
        SEQ       cdtOrBlack(A6)
        BCLR      #6,cdtMode+1(A6)              ; the mask has its own argument
        BEQ.S     DrText.noMaskMode
        TST.W     cdtMode(A6)
        SEQ       cdtOrBlack(A6)                ; srcCopy through a mask can also be fast
DrText.noMaskMode:
        CLR.L     cdtChExtra(A6)
        TST.W     portVersion(A3)               ; negative in a color port
        BPL.S     DrText.useOld
        MOVE.W    chExtra(A3),D0
        BEQ.S     DrText.zeroCharExtra
        BSR.W     CALCCHAREXTRA
        MOVE.L    D0,cdtChExtra(A6)
        ; Are the pixels of the font right as they are? The font has 1 for black and 0 for white.
        ; For a font without colors the foreground must be black.
        ; For a font with colors the background must be white.
DrText.zeroCharExtra:
        MOVE.W    pnLocHFrac(A3),D2             ; D2 = the position with its fraction
        MOVE.W    D2,cdtPenHFrac(A6)
        MOVE.L    fgColor(A3),D0                ; in a color port this is the pixel value
        CMP.L     bkColor(A3),D0
        BEQ.S     DrText.goSlow                 ; the same color: StretchBits decides what to do
        ADDQ.L    #1,D0                         ; black has a 1 in all bits, thus + 1 gives 1 in the bit after the pixel
        MOVE.W    cdtDstPix+pmPixelSize(A6),D3
        LSR.L     D3,D0                         ; not 0 = black
DrText.goSlow:
        SNE       D0                            ; not 0 = the text is black
        TST.B     cdtColorFont(A6)
        BEQ.S     DrText.oldCommon
        TST.L     bkColor(A3)                   ; is it white?
        BRA.S     DrText.oldBackCommon
DrText.useOld:
        BTST      #blackBit,fgColor+3(A3)       ; an old port has the old color numbers. Only black has bit 5
        SNE       D0
        TST.B     cdtColorFont(A6)
        BEQ.S     DrText.oldCommon
        BTST      #0,bkColor+3(A3)              ; only white has a 0 in bit 0
DrText.oldBackCommon:
        SEQ       D0                            ; Z = 1: the background is white
DrText.oldCommon:
        AND.B     D0,cdtOrBlack(A6)             ; black text, and a white background if the font has colors
        ADD.L     D1,D2                         ; the right side = the pen + the width
        SWAP      D2                            ; without the fraction
        CLR.W     cdtStyleWidth(A6)
        ; The style makes the text wider. Italic moves the top row to the right by the slope *
        ; (ascent - 1) / 16.
        TST.B     fmOutCurStyle(A4)
        BEQ.S     DrText.NOSLOP                 ; no style
        MOVEQ     #0,D0
        MOVE.B    fmOutItalic(A4),D0
        MOVE.W    fAscent(A2),D3
        SUBQ.W    #1,D3
        MULU.W    D3,D0
        ASR.W     #4,D0
        ADD.B     fmOutBold(A4),D0
        SUB.B     fmOutExtra(A4),D0             ; the widths in the table have this part already
        ; A fault if FractEnable is on: this is the rounded width. It can be larger than the width
        ; in the table. Then the right side can be 1 pixel too far to the left.
        EXT.W     D0
        MOVEQ     #4,D3
        CMP.B     fmOutShadow(A4),D3            ; not more than 4
        BLE.S     DrText.pinShadow
        MOVE.B    fmOutShadow(A4),D3
        BEQ.S     DrText.pinShadow
        ADDQ.W    #1,D3                         ; and 1 pixel for the outline
DrText.pinShadow:
        ADD.W     D3,D0
        MOVE.W    D0,cdtStyleWidth(A6)
        ADD.W     D0,D2
        MOVEQ     #0,D0
        MOVE.B    fmOutItalic(A4),D0
        MULU.W    fDescent(A2),D0
        ASR.W     #4,D0
        SUB.W     D0,cdtKern(A6)                ; the slant starts at the last row. Go to the left, thus the base line stays at the pen
DrText.NOSLOP:
        MOVE.W    cdtKern(A6),D0
        ADD.W     D0,dtxTextRect+left(A6)
        MOVE.W    D2,dtxTextRect+right(A6)
        MOVE.W    cdtPenLoc(A6),D2
        SUB.W     fAscent(A2),D2                ; top = the base line - the ascent
        MOVE.W    D2,dtxTextRect(A6)
        ADD.W     fFRectHeight(A2),D2
        MOVE.W    D2,dtxTextRect+bottom(A6)
        MOVE.L    dtxTextRect(A6),dtxMapRect(A6)
        MOVE.L    dtxTextRect+bottom(A6),dtxMapRect+botRight(A6)
        MOVE.W    cdtOffset(A6),D3
        MOVE.L    dtxNumer(A6,D3.W),D0
        CMP.L     dtxDenom(A6,D3.W),D0
        SNE       cdtStretch(A6)
        BEQ.S     DrText.NOSTRCH
        ; There is a scale. The width is width * numer.h / denom.h, with 64 bits between the 2
        ; instructions.
        SWAP      D0                            ; numer.h as a Fixed number
        CLR.W     D0
        MULU.L    D0,D0:D1                      ; D0:D1 = the product
        MOVEQ     #0,D2
        MOVE.W    dtxDenom+h(A6,D3.W),D2
        SWAP      D2                            ; a Fixed number too, thus the quotient is Fixed
        DIVU.L    D2,D0:D1                      ; D1 = the width
        MOVE.L    cdtPenLoc(A6),D0
        MOVE.L    D0,cdtToRect(A6)              ; from the pen, the size of numer
        ADD.W     dtxNumer+h(A6,D3.W),D0
        MOVE.W    D0,cdtToRect+right(A6)
        SWAP      D0
        ADD.W     dtxNumer(A6,D3.W),D0
        MOVE.W    D0,cdtToRect+bottom(A6)
        MOVE.L    cdtPenLoc(A6),D0
        MOVE.L    D0,cdtFromRect(A6)            ; from the pen, the size of denom
        ADD.W     dtxDenom+h(A6,D3.W),D0
        MOVE.W    D0,cdtFromRect+right(A6)
        SWAP      D0
        ADD.W     dtxDenom(A6,D3.W),D0
        MOVE.W    D0,cdtFromRect+bottom(A6)
        PEA       dtxMapRect(A6)
        PEA       cdtFromRect(A6)
        PEA       cdtToRect(A6)
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect. It keeps D1
        ; Step 5: move the pen. The X bit takes the carry from the fraction to the position. An old
        ;         port has no fraction, thus X must be 0 there, and the fraction of the width is
        ;         lost.
DrText.NOSTRCH:
        ANDI.B    #$F,CCR                       ; X = 0
        TST.W     portVersion(A3)               ; MOVE and TST do not change X
        BPL.S     DrText.movePen
        ADD.W     D1,pnLocHFrac(A3)             ; X = the carry
DrText.movePen:
        SWAP      D1
        MOVE.W    pnLoc+h(A3),D0
        ADDX.W    D1,D0
        MOVE.W    D0,pnLoc+h(A3)
        TST.W     pnVis(A3)
        BLT.W     DrText.GOHOME                 ; the pen is not visible
        ; Step 6: make the intersection of the rectangle, the bounds of the bitmap, and the
        ;         rectangles of the 2 regions of the port.
        ; The right side is free, because the last characters can go past the width of the text.
        MOVE.W    dtxMapRect+right(A6),-(SP)
        MOVE.W    #$7D00,dtxMapRect+right(A6)
        PEA       dtxMapRect(A6)
        PEA       cdtDstPix+pmBounds(A6)
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   visRgn(A3),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #4,-(SP)                      ; 4 rectangles
        PEA       dtxMinRect(A6)
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BEQ.W     DrText.GOHOME                 ; no pixel is in all 4 rectangles
        MOVE.W    (SP)+,dtxMapRect+right(A6)
        LEA       fRowWords+2(A2),A0            ; the bitmap of the font
        MOVE.L    A0,cdtFontBits(A6)
        MOVEQ     #0,D1
        MOVE.W    fRowWords(A2),D1
        MOVE.W    cdtBitShift(A6),D0            ; fRowWords is for 1 bit for each pixel
        LSL.L     D0,D1
        ADD.L     D1,D1                         ; words to bytes
        MOVE.L    D1,cdtFontRow(A6)
        MOVE.W    fFRectHeight(A2),cdtHeight(A6)
        ; Step 7: is the text plain, and does it need no change of depth or color? Then draw
        ;         directly on the screen.
        TST.W     fmOutBold(A4)                 ; bold and italic: the 2 bytes must be 0
        BNE.W     DrText.NOTFAST
        TST.B     cdtOrBlack(A6)
        BEQ.W     DrText.NOTFAST
        TST.W     fmOutULThick(A4)              ; underline and shadow: the 2 bytes must be 0
        BNE.W     DrText.NOTFAST
        TST.B     cdtStretch(A6)
        BNE.W     DrText.NOTFAST
        MOVEA.L   ([clipRgn.W,A3,ZA0.W]),A0
        MOVEQ     #rgnData,D0                   ; the size of a region that is a rectangle
        CMP.W     rgnSize(A0),D0
        BNE.W     DrText.NOTFAST
        MOVEQ     #1,D0
        MOVE.W    cdtBitShift(A6),D1
        LSL.W     D1,D0
        CMP.W     cdtDstPix+pmPixelSize(A6),D0  ; the same depth?
        BNE.W     DrText.NOTFAST
        MOVEA.L   visRgn(A3),A1
        MOVEA.L   (A1),A0
        CMP.W     rgnSize(A0),D0
        BEQ.S     DrText.fast                   ; does not branch: D0 is the depth here (1 to 8), not 10. TrimRect also accepts a rectangle
        MOVE.L    A1,-(SP)
        PEA       dtxMinRect(A6)
        JSR       ([$1AA4.W,ZA0,ZA0.W])         ; trap $AB29: TrimRect, cuts the rectangle to the visible part
        BLT.W     DrText.GOHOME                 ; no pixel is visible
        BGT.S     DrText.NOTFAST                ; the visible part is not a rectangle
DrText.fast:
        ST        cdtFast(A6)
        CLR.B     cdtHasMask(A6)                ; on the screen a mask is not necessary
        CLR.L     cdtBack(A6)                   ; white
        MOVE.W    dtxMinRect(A6),D0             ; the top that is visible
        MOVE.W    dtxMinRect+bottom(A6),D1      ; the bottom that is visible
        SUB.W     dtxTextRect(A6),D0            ; D0 = the rows to leave out at the top
        BNE.S     DrText.VCLIP                  ; the top is not visible
        CMP.W     dtxTextRect+bottom(A6),D1
        BEQ.S     DrText.VCLIPOK                ; all rows are visible
DrText.VCLIP:
        CLR.B     cdtHasHeight(A6)              ; the table does not know the cut
        MOVE.B    D0,cdtTopHt(A6)
        SUB.W     dtxMinRect(A6),D1
        MOVE.B    D1,cdtTopHt+1(A6)
        ; The screen is the buffer. Hide the cursor if it is in the text.
DrText.VCLIPOK:
        MOVE.W    dtxTextRect(A6),D0
        SUB.W     cdtDstPix+pmBounds(A6),D0
        MOVE.W    cdtDstPix+pmRowBytes(A6),D1
        ANDI.W    #$1FFF,D1                     ; without the flags of a pixel map
        MULS.W    D1,D0
        ADD.L     cdtDstPix+pmBaseAddr(A6),D0
        MOVE.L    D0,cdtBufStart(A6)            ; the first row of the text
        MOVE.W    D1,cdtBufRow(A6)
        MOVE.W    cdtDstPix+pmBounds+left(A6),cdtBufLeft(A6)
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    pmBaseAddr(A0),D0
        CMP.L     cdtDstPix+pmBaseAddr(A6),D0
        SEQ       cdtOnScreen(A6)
        BNE.S     DrText.NOTFAST                ; fault: not the screen, but the fast way is possible here too
        PEA       dtxMinRect(A6)
        MOVE.L    cdtRealTopLeft(A6),-(SP)
        JSR       ([$F54.W,ZA0,ZA0.W])          ; _ShieldCursor
        BRA.W     DrText.GETPTRS
        ; Step 8: the slow way. The rows of the buffer start at a multiple of 32 pixels from the
        ;         left side of the bitmap. This makes the copy faster.
DrText.NOTFAST:
        SF        cdtFast(A6)
        MOVE.W    dtxTextRect+left(A6),D0
        SUB.W     cdtDstPix+pmBounds+left(A6),D0
        ANDI.W    #$FFE0,D0                     ; a multiple of 32
        ADD.W     cdtDstPix+pmBounds+left(A6),D0
        MOVE.W    D0,cdtBufLeft(A6)
        MOVEQ     #0,D1
        MOVE.W    dtxTextRect+right(A6),D1      ; the right side of the text
        SUB.W     D0,D1
        MOVE.W    D1,D2                         ; D2 = the width of the buffer in pixels, for the mask
        MOVE.W    cdtBitShift(A6),D4
        LSL.L     D4,D1                         ; pixels to bits
        LSR.L     #5,D1                         ; bits to long words
        ADDQ.W    #2,D1                         ; a part of a long word, and one more
        MOVE.W    cdtHeight(A6),D3
        MULU.W    D1,D3                         ; D3 = the size of the buffer in long words
        CMPI.L    #$1C00,D3                     ; more than 28 KB: draw the text in parts
        BGT.S     DrText.DoSubDivide
        ; D3 becomes the size of all that must be on the stack: this buffer, and the buffers that
        ; StretchBits makes for the change of scale and depth and for the 2 regions.
        MOVE.W    D3,cdtBufSize(A6)
        ADD.W     D1,D3                         ; one more row
        LSL.W     #2,D1                         ; long words to bytes
        MOVE.W    D1,cdtBufRow(A6)
        MOVE.W    dtxMapRect+right(A6),D5
        SUB.W     dtxMapRect+left(A6),D5
        LSR.W     #5,D5
        ADDQ.W    #2,D5                         ; D5 = the width on the screen, in long words for 1 bit for each pixel
        MOVE.W    D5,D0
        ADD.W     D0,D3                         ; clipRgn
        ADD.W     D0,D3                         ; visRgn
        LSL.W     D4,D0                         ; a row after the scale
        ADD.W     D0,D3
        MULU.W    cdtDstPix+pmPixelSize(A6),D5
        ADD.W     D5,D3                         ; the mask in the depth of the port
        ADD.W     D5,D3                         ; a row in the depth of the port
        TST.B     cdtHasMask(A6)
        BEQ.S     DrText.noMask
        LSR.W     #5,D2                         ; the mask buffer has 1 bit for each pixel
        ADDQ.W    #2,D2
        ADD.W     D2,D1
        MOVE.W    cdtHeight(A6),D0
        MULU.W    D2,D0
        MOVE.W    D0,cdtMaskSize(A6)
        LSL.W     #2,D2                         ; long words to bytes
        MOVE.W    D2,cdtMaskRow(A6)
        ADD.W     D0,D3
        ADD.W     D2,D3
        MOVE.W    dtxMapRect+right(A6),D0
        SUB.W     dtxMapRect+left(A6),D0
        LSR.W     #5,D0
        ADD.W     D0,D3
DrText.noMask:
        TST.B     fmOutShadow(A4)
        BEQ.S     DrText.oneBuffer              ; no outline or shadow
        ADD.W     cdtBufSize(A6),D3             ; a second buffer
        ADD.W     D1,D3                         ; with 4 rows more: the number of bytes in a row is 4 times the long words
DrText.oneBuffer:
        LSL.L     #2,D3                         ; long words to bytes
        ADDI.L    #$800,D3                      ; 2 KB more for the calls and the interrupts
        MOVEA.L   $0594,A0                      ; _StackSpace: the free bytes of the stack
        JSR       (A0)
        CMP.L     D0,D3
        BLE.S     DrText.StackAlmost            ; the space is sufficient
        ; Step 9: the buffer is too large. Draw only the first half of the characters, and try
        ;         again. The pen goes back to the start.
DrText.DoSubDivide:
        MOVE.W    cdtOffset(A6),D6
        MOVE.W    dtxCount(A6,D6.W),D0
        MOVE.W    D0,D7
        LSR.W     #1,D7                         ; D7 = the half
        BNE.S     DrText.subDivide
        SUBQ.W    #1,cdtRemain(A6)              ; one character is too large: draw nothing
        BRA.W     DrText.GOHOME
DrText.subDivide:
        TST.W     cdtRemain(A6)                 ; is it the first half?
        BNE.S     DrText.notFirst               ; not the first time
        MOVE.B    HiliteMode,cdtHilite(A6)      ; each StretchBits sets the bit in HiliteMode again
        MOVE.W    D0,cdtRemain(A6)              ; the full number
DrText.notFirst:
        MOVE.L    cdtPenLoc(A6),pnLoc(A3)
        TST.W     portVersion(A3)
        BPL.S     DrText.halfCount
        MOVE.W    cdtPenHFrac(A6),pnLocHFrac(A3)
DrText.halfCount:
        MOVE.W    D7,dtxCount(A6,D6.W)
DrText.doIterate:
        MOVEA.L   (A5),A4
        MOVE.L    dtxNumer0(A6),dtxNumer(A6,D6.W)
        MOVE.L    dtxDenom0(A6),dtxDenom(A6,D6.W)
        MOVE.B    cdtHilite(A6),HiliteMode
        JMP       DrText.Iterate(PC)
        ; The exit comes here if characters are left. A part never gets larger than the last one,
        ; because that size had space.
DrText.secondHalf:
        MOVEQ     #0,D7                         ; the high word for the ADD.L below
        MOVE.W    cdtOffset(A6),D6
        MOVE.W    dtxCount(A6,D6.W),D7
        MOVE.W    cdtRemain(A6),D0
        CMP.W     D0,D7
        BLE.S     DrText.ok
        MOVE.W    D0,dtxCount(A6,D6.W)          ; fewer are left
DrText.ok:
        ADD.L     D7,dtxText(A6,D6.W)           ; after the characters of the last part
        BRA.S     DrText.doIterate
        ; Step 10: which background must the buffer have? White is right for a font with 1 bit, for
        ;          srcXor, and where only the characters go to the port.
        ; For a font with colors and for the arithmetic modes it must be the background color of the
        ; port.
DrText.StackAlmost:
        MOVEQ     #0,D0                         ; white
        TST.W     cdtBitShift(A6)
        BEQ.S     DrText.whiteBackCol           ; 1 bit for each pixel
        CMPI.W    #srcXor,cdtMode(A6)
        BEQ.S     DrText.whiteBackCol
        TST.B     cdtColorFont(A6)
        BNE.S     DrText.useBackCol
        CMPI.W    #$32,cdtMode(A6)              ; the mode hilite
        BEQ.S     DrText.whiteBackCol
        BTST      #5,cdtMode+1(A6)              ; an arithmetic mode?
        BEQ.S     DrText.whiteBackCol
DrText.useBackCol:
        SUBQ.W    #6,SP                         ; space for an RGBColor
        MOVE.L    SP,-(SP)
        JSR       ([$1668.W,ZA0,ZA0.W])         ; _GetBackColor
        CLR.L     -(SP)                         ; space for the result
        PEA       4(SP)
        JSR       ([$16CC.W,ZA0,ZA0.W])         ; _Color2Index
        MOVEQ     #0,D0
        MOVEQ     #$20,D1                       ; fill all 32 bits with this pixel
        MOVE.W    cdtFontDepth(A6),D2
DrText.nxtPixel:
        ASL.L     D2,D0
        OR.W      2(SP),D0                      ; the low word of the pixel value
        SUB.W     D2,D1
        BGT.S     DrText.nxtPixel
        ADDA.W    #$A,SP                        ; the result and the RGBColor
DrText.whiteBackCol:
        MOVE.L    D0,cdtBack(A6)
        ; Get the buffer on the stack, full of the background. An additional long word stays before
        ; and after it.
        MOVE.W    cdtBufSize(A6),D3
        SUBQ.W    #1,D3
        MOVE.L    D0,-(SP)
        MOVE.L    SP,dtxBufEnd(A6)
DrText.CLRLOOP:
        MOVE.L    D0,-(SP)                      ; each cycle gets and fills 4 bytes
        DBF       D3,DrText.CLRLOOP
        MOVE.L    SP,cdtBufStart(A6)
        MOVE.L    D0,-(SP)                      ; an empty long word before the buffer. The italic loop also writes here and below it
        TST.B     cdtHasMask(A6)
        BEQ.S     DrText.buffersOK
        MOVE.W    cdtMaskSize(A6),D3
        SUBQ.W    #1,D3
        CLR.L     -(SP)                         ; a free long word after the mask buffer
DrText.clrMask:
        CLR.L     -(SP)                         ; the mask buffer is white
        DBF       D3,DrText.clrMask
        MOVE.L    SP,cdtMaskStart(A6)
DrText.buffersOK:
        CLR.L     -(SP)                         ; a free long word before it
        ; Step 11: find the tables of the font. The location table comes after the font bitmap, then
        ;          the offset and width table, and then the 2 optional tables.
DrText.GETPTRS:
        LEA       fRowWords+2(A2),A0
        MOVEQ     #0,D0
        MOVE.W    fFRectHeight(A2),D0
        MULU.L    cdtFontRow(A6),D0             ; the size of the bitmap
        ADDA.L    D0,A0
        MOVE.L    A0,cdtLocTab(A6)
        MOVE.W    fNDescent(A2),D0              ; a large font has the high word of the offset here
        SWAP      D0
        BPL.S     DrText.notNegative            ; positive: this is a high word
        MOVEQ     #0,D0                         ; negative: a descent, as in an older font
DrText.notNegative:
        MOVE.W    fOWTLoc(A2),D0                ; fOWTLoc is a number of words from this field to the table
        LEA       fOWTLoc(A2,D0.L*2),A1
        MOVE.L    A1,cdtWidthTab(A6)
        MOVE.W    fLastChar(A2),D0
        MOVE.W    fFirstChar(A2),D1
        MOVE.W    D1,cdtFirstCh(A6)
        SUB.W     D1,D0
        MOVE.W    D0,cdtMaxMin(A6)
        ADDQ.W    #3,D0                         ; the tables have 2 more entries for the missing symbol and the end
        BTST      #1,fFontType+1(A2)            ; bit 1 of the font type: there is a width table
        BEQ.S     DrText.NOWID
        ADD.W     D0,D0                         ; the height table comes after it
DrText.NOWID:
        LEA       0(A1,D0.W*2),A0               ; A0 = the height table
        MOVE.L    A0,cdtHeightTab(A6)
        MOVEA.L   WidthTabHandle,A0
        MOVEA.L   (A0),A0
        MOVE.L    $80(A0),cdtSpWidth(A6)        ; the entry of the space, $20 * 4
        ; The position of the first character, from the left side of the buffer.
        MOVE.W    cdtBufLeft(A6),D1
        MOVE.W    cdtPenLoc+h(A6),D0
        ADD.W     cdtKern(A6),D0
        SUB.W     D1,D0
        MOVE.W    D0,cdtCharLoc(A6)
        TST.W     portVersion(A3)
        BPL.S     DrText.oldFraction
        MOVE.W    pnLocHFrac(A3),cdtCharLoc+2(A6) ; fault: the pen moved in step 5, thus this is the fraction after the text
        BRA.S     DrText.goOn
DrText.oldFraction:
        MOVE.W    #-$8000,cdtCharLoc+2(A6)
DrText.goOn:
        SUB.W     D1,dtxMinRect+left(A6)        ; change the left and right limits to buffer positions
        SUB.W     D1,dtxMinRect+right(A6)
        MOVE.W    cdtOffset(A6),D0
        MOVEA.L   dtxText(A6,D0.W),A1
        BRA.S     DrText.NEXTCH                 ; start with the first character
DrText.SPACECH:
        MOVE.L    cdtSpWidth(A6),D1
        ADD.L     D1,cdtCharLoc(A6)
DrText.SKIPCH:
        SUBQ.W    #1,cdtRemain(A6)
        SUBQ.W    #1,cdtCount(A6)
        BLE.W     DrText.STRDONE                ; the end of the text
        ; Step 12: the loop for the characters. A1 is the text.
DrText.NEXTCH:
        CLR.W     D0
        MOVE.B    (A1)+,D0
        CMPI.B    #$20,D0                       ; a space
        BEQ.S     DrText.SPACECH                ; it has no pixels
        MOVEA.L   WidthTabHandle,A0
        MOVEA.L   (A0),A0
        MOVE.W    D0,D4
        MOVE.L    0(A0,D4.W*4),D4               ; D4 = the width, from the table of the Font Manager
        ADD.L     cdtChExtra(A6),D4
        SUB.W     cdtFirstCh(A6),D0
        CMP.W     cdtMaxMin(A6),D0
        BLS.S     DrText.OKCHAR                 ; the font has this code
DrText.missing:
        MOVE.W    cdtMaxMin(A6),D0
        ADDQ.W    #1,D0                         ; the missing symbol comes after the last character
        MOVEA.L   cdtWidthTab(A6),A0
        MOVE.W    0(A0,D0.W*2),D3
        CMPI.W    #-1,D3                        ; does the font have this symbol?
        BNE.S     DrText.NOTMISS
        BRA.S     DrText.NEXTCH                 ; it does not: this branch does not count the character
DrText.OKCHAR:
        MOVEA.L   cdtWidthTab(A6),A0            ; the font can have this character
        MOVE.W    0(A0,D0.W*2),D3
        CMPI.W    #-1,D3
        BEQ.S     DrText.missing                ; -1: no character for this code
DrText.NOTMISS:
        LSR.W     #8,D3                         ; the offset
        ADD.W     cdtCharLoc(A6),D3             ; D3 = the left side in the buffer
        ADD.L     D4,cdtCharLoc(A6)             ; the next character
        MOVEA.L   cdtLocTab(A6),A0
        MOVEQ     #0,D1
        MOVE.W    0(A0,D0.W*2),D1               ; D1 = the left side in the font bitmap
        MOVE.W    2(A0,D0.W*2),D2               ; the next entry: the right side
        SUB.W     D1,D2
        BLE.S     DrText.SKIPCH                 ; no pixels
        MOVE.W    D2,cdtCharWidth(A6)
        ADD.W     D3,D2                         ; D2 = the right side in the buffer
        TST.B     cdtHasHeight(A6)
        BEQ.S     DrText.NOHEIGHT
        MOVEA.L   cdtHeightTab(A6),A0
        MOVE.W    0(A0,D0.W*2),cdtTopHt(A6)     ; the first row and the number of rows of this character
DrText.NOHEIGHT:
        TST.B     cdtFast(A6)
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
        BLE.S     DrText.fixCharWidth           ; only the left side is cut
        BRA.S     DrText.TRIMRT
DrText.leftOK:
        CMP.W     dtxMinRect+right(A6),D2
        BLE.S     DrText.HORIZOK                ; all of it is in the clip area
        CMP.W     dtxMinRect+right(A6),D3
        BGE.W     DrText.STRDONE                ; all of it is at the right. No test of the characters after it
DrText.TRIMRT:
        MOVE.W    dtxMinRect+right(A6),D2       ; cut the right side
DrText.fixCharWidth:
        MOVE.W    D2,D0
        SUB.W     D3,D0
        MOVE.W    D0,cdtCharWidth(A6)
        ; Step 13: move one character from the font to the buffer or the screen. A2 = bytes in a row
        ;          of the font, A3 = bytes in a row of the buffer.
        ; A4 is in the font, A5 is in the buffer. D1 and D3 are the left sides, D2 is the right side
        ; in the buffer.
DrText.HORIZOK:
        MOVEM.W   D1-D3,cdtMaskBlt(A6)          ; for the second pass
        MOVE.B    cdtCopy(A6),cdtCopyPass(A6)
        ST        cdtFontPass(A6)
        MOVE.W    cdtBitShift(A6),D0
        LSL.W     D0,D1                         ; pixels to bits
        LSL.W     D0,D2
        LSL.W     D0,D3
        MOVEA.W   cdtBufRow(A6),A3
        MOVEM.L   cdtFontRow(A6),A2/A4-A5       ; cdtFontRow, cdtFontBits and cdtBufStart are one after the other
DrText.maskBlt:
        MOVE.W    #$FF,D7                       ; one pass: the mask or the character
        ADD.B     cdtTopHt+1(A6),D7             ; D7 = the number of rows - 1, only in the low byte
        BMI.W     DrText.SKIPCH                 ; 0 rows. Also more than 128 rows
        MOVEQ     #0,D0
        MOVE.B    cdtTopHt(A6),D0               ; the first row
        MOVE.L    A2,D4
        DC.W      $4C00,$4004                   ; MULU.L D0,D4: its offset in the font
        ADDA.L    D4,A4
        MOVE.W    A3,D4
        MULU.W    D0,D4                         ; its offset in the buffer
        ADDA.L    D4,A5
        MOVEQ     #$1F,D0                       ; D0 = 31, to get the bit number in a long word
        MOVE.L    D1,D5                         ; D5 = the left side in the font
        MOVE.W    D3,D6
        ASR.W     #5,D6                         ; the first long word that the character touches
        MOVE.W    D6,D4
        LSL.W     #2,D6
        ADDA.W    D6,A5                         ; A5 = the address of this long word
        MOVE.W    D2,D6
        ASR.W     #5,D6                         ; the last long word
        SUB.W     D4,D6                         ; D6 = the long words after the first one
        BEQ.W     DrText.fitsInLong             ; the character is in one long word
        ; The character goes over 2 or more long words. D3 = its bits in the first one, 1 to 32.
        NEG.W     D3
        AND.W     D0,D3
        BNE.S     DrText.skip32
        MOVEQ     #$20,D3                       ; it starts at bit 0 of the long word
DrText.skip32:
        MOVE.W    D6,D4                         ; D3 = the bits in the first long word
        LSL.W     #2,D4
        SUBA.W    D4,A2                         ; the loop moves A4 and A5. Take that from the distance to the next row
        SUBA.W    D4,A3
        SUBQ.W    #1,D6                         ; D6 = the full long words between the first and the last
        ADD.W     D3,D1                         ; D1 = the offset in the font for the last long word
        MOVEQ     #$20,D4
        SUB.L     D4,D1                         ; A4 is 4 bytes farther then
        TST.B     cdtCopyPass(A6)
        BNE.S     DrText.DoMove
        ; OR the bits to the buffer: a font without colors and without a mask, or the mask itself.
        ; D4 = a mask for the bits in the last long word.
        AND.W     D0,D2                         ; their number
        MOVEQ     #1,D4
        ROR.L     #1,D4
        ASR.L     D2,D4                         ; a 1 in these bits and in one more
        ASL.L     #1,D4                         ; remove one
        MOVE.W    D6,D2
        MOVEA.W   D6,A0                         ; A0 = the count for each row
        MOVE.L    D5,D6                         ; D6 = the offset in the font after the first long word
        ADD.W     D3,D6
        MOVEQ     #$20,D0
        SUB.L     D0,D6
DrText.MAIN1:
        BFEXTU    (A4){D5:D3},D0                ; the first bits
        BRA.S     DrText.checkLong
DrText.main2:
        BFEXTU    (A4){D6:32},D0                ; 32 bits from any position in the font
DrText.checkLong:
        OR.L      D0,(A5)+                      ; add the bits to the buffer
        ADDQ.W    #4,A4
        DBF       D2,DrText.main2
        BFEXTU    (A4){D1:32},D0                ; the last bits, and bits of the next character
        AND.L     D4,D0                         ; remove these
        OR.L      D0,(A5)
        ADDA.L    A2,A4                         ; the next row
        ADDA.L    A3,A5
        MOVE.W    A0,D2                         ; the count again
        DBF       D7,DrText.MAIN1
        BRA.W     DrText.decCount
        ; Copy the pixels: a font with colors or with a mask. Where the buffer has only background,
        ; move all bits at one time.
        ; If not, a character before this one has pixels here. Then move only the pixels that are
        ; not background, one by one.
DrText.DoMove:
        MOVE.W    D2,D4
        AND.W     D0,D4                         ; D4 = the bits in the last long word
        MOVE.W    D6,cdtLongCount(A6)
        MOVE.W    D6,D2
        MOVE.L    cdtBack(A6),D6
        BFEXTU    D6{0:D3},D0                   ; the background for the first long word
        MOVE.L    D0,cdtBackLeft(A6)
        BFEXTU    D6{0:D4},D0
        MOVE.L    D0,cdtBackRight(A6)           ; for the last one
        MOVE.W    cdtFontDepth(A6),D0
        BFEXTU    D6{0:D0},D0
        MOVE.W    D0,cdtBackPixel(A6)           ; for one pixel
        MOVEQ     #$20,D6
        SUB.W     D3,D6                         ; D6 = the offset in the first long word
        MOVEA.L   D5,A0                         ; A0 = the offset in the font after it
        ADDA.W    D3,A0
        SUBA.W    #$20,A0
DrText.MoveLeft:
        BFEXTU    (A5){D6:D3},D0                ; what is there now?
        CMP.L     cdtBackLeft(A6),D0
        BNE.S     DrText.leftOnePix             ; not only background
        BFEXTU    (A4){D5:D3},D0
        BFINS     D0,(A5){D6:D3}
DrText.firstDone:
        EXG       D5,A0                         ; D5 = the offset for the next long words
DrText.midChkLong:
        ADDQ.W    #4,A5                         ; one long word is complete
        BRA.S     DrText.checkMLong
DrText.MoveMid:
        MOVE.L    cdtBack(A6),D0                ; the full long words in the middle
        CMP.L     (A5),D0
        BNE.S     DrText.midOnePix
        BFEXTU    (A4){D5:32},D0
        MOVE.L    D0,(A5)+
DrText.checkMLong:
        ADDQ.W    #4,A4                         ; is there one more full long word?
        DBF       D2,DrText.MoveMid
        EXG       D5,A0                         ; the offset for the first long word again
        TST.W     D4
        BEQ.S     DrText.nextRow                ; the character ends at the end of a long word
        BFEXTU    (A5){0:D4},D0
        CMP.L     cdtBackRight(A6),D0
        BNE.S     DrText.rightOnePix
        BFEXTU    (A4){D1:D4},D0
        BFINS     D0,(A5){0:D4}
DrText.nextRow:
        ADDA.L    A2,A4                         ; the next row
        ADDA.L    A3,A5
        MOVE.W    cdtLongCount(A6),D2
        DBF       D7,DrText.MoveLeft
        BRA.W     DrText.checkMask
        ; The first long word, pixel by pixel. D0 = a pixel of the background, D1 = the bits for
        ; each pixel.
DrText.leftOnePix:
        MOVEM.L   D1/D3-D6,-(SP)
        MOVEM.W   cdtBackPixel(A6),D0-D1        ; and cdtFontDepth
DrText.mixFirst1:
        BFEXTU    (A4){D5:D1},D4
        CMP.W     D4,D0
        BEQ.S     DrText.mixFirst2              ; background: keep the pixel of the buffer
        BFINS     D4,(A5){D6:D1}
DrText.mixFirst2:
        ADD.L     D1,D5                         ; the next pixel
        ADD.W     D1,D6
        SUB.W     D1,D3
        BGT.S     DrText.mixFirst1
        MOVEM.L   (SP)+,D1/D3-D6
        BRA.S     DrText.firstDone
        ; A long word between, pixel by pixel. D1 = a pixel of the background, D3 = the bits for
        ; each pixel.
DrText.midOnePix:
        MOVEQ     #$20,D0                       ; 32 bits
        MOVEM.L   D1/D3-D6,-(SP)
        MOVEQ     #0,D6
        MOVEM.W   cdtBackPixel(A6),D1/D3
DrText.mixLong1:
        BFEXTU    (A4){D5:D3},D4
        CMP.W     D4,D1
        BEQ.S     DrText.mixLong2               ; background
        BFINS     D4,(A5){D6:D3}
DrText.mixLong2:
        ADD.L     D3,D5
        ADD.W     D3,D6
        SUB.W     D3,D0
        BGT.S     DrText.mixLong1
        MOVEM.L   (SP)+,D1/D3-D6
        BRA.W     DrText.midChkLong
        ; The last long word, pixel by pixel. D3 = a pixel of the background, D5 = the bits for each
        ; pixel.
DrText.rightOnePix:
        MOVEM.L   D1/D3-D6,-(SP)
        MOVEQ     #0,D6
        MOVEM.W   cdtBackPixel(A6),D3/D5
DrText.mixLast1:
        BFEXTU    (A4){D1:D5},D0
        CMP.W     D0,D3
        BEQ.S     DrText.mixLast2               ; background
        BFINS     D0,(A5){D6:D5}
DrText.mixLast2:
        ADD.L     D5,D1
        ADD.W     D5,D6
        SUB.W     D5,D4
        BGT.S     DrText.mixLast1
        MOVEM.L   (SP)+,D1/D3-D6
        BRA.W     DrText.nextRow
        ; The character is in one long word of the buffer. Most characters of a font with 1 bit are.
DrText.fitsInLong:
        MOVE.W    cdtCharWidth(A6),D3
        TST.B     cdtFontPass(A6)
        BEQ.S     DrText.skipMul                ; the mask has 1 bit for each pixel
        MOVE.W    cdtBitShift(A6),D4
        LSL.W     D4,D3
DrText.skipMul:
        TST.B     cdtCopyPass(A6)               ; D3 = the width of the character in bits
        BNE.S     DrText.offLong
        ; OR. Read the character and all bits up to the end of the long word. Thus the bits are in
        ; the right position without a shift.
DrText.LONG1:
        MOVE.W    D2,D1
        NEG.W     D1
        AND.W     D0,D1                         ; the bits from the character to the end of the long word
        ADD.W     D1,D3
        AND.W     D0,D2
        MOVEQ     #1,D4
        ROR.L     #1,D4
        ASR.L     D2,D4                         ; D4 = a mask up to the right side of the character
        ASL.L     #1,D4
DrText.longLoop:
        BFEXTU    (A4){D5:D3},D0                ; one row, with OR
        AND.L     D4,D0                         ; remove the bits of the next character
        OR.L      D0,(A5)
        ADDA.L    A2,A4
        ADDA.L    A3,A5
        DBF       D7,DrText.longLoop
        BRA.S     DrText.decCount
DrText.offLong:
        MOVE.W    D2,D6                         ; copy a character that is in one long word
        AND.L     D0,D6
        SUB.W     D3,D6                         ; D6 = the offset in the long word
        BFEXTU    cdtBack(A6){0:D3},D2          ; D2 = the background for this width
        MOVEM.L   D5-D6,cdtOffsets(A6)
        MOVE.W    D5,D0
        ADD.W     D3,D0
        MOVE.W    D0,cdtLongCount(A6)           ; the end of the character in the font
        MOVE.W    cdtFontDepth(A6),D4
        BFEXTU    D2{0:D4},D1                   ; fault: D1 is always 0, because the bits of D2 are at its right end
DrText.offLongLoop:
        BFEXTU    (A5){D6:D3},D0                ; one row: what is in the buffer now?
        CMP.L     D2,D0
        BEQ.S     DrText.okToBlast              ; only background: move all
DrText.mixOne:
        BFEXTU    (A4){D5:D4},D0
        CMP.W     D0,D1
        BEQ.S     DrText.skipInsert             ; 0: keep the pixel of the buffer
        BFINS     D0,(A5){D6:D4}
DrText.skipInsert:
        ADD.W     D4,D6
        ADD.W     D4,D5
        CMP.W     cdtLongCount(A6),D5
        BLT.S     DrText.mixOne
        MOVEM.L   cdtOffsets(A6),D5-D6
        BRA.S     DrText.oneRowDone
DrText.okToBlast:
        BFEXTU    (A4){D5:D3},D0                ; replace the bits
        BFINS     D0,(A5){D6:D3}
DrText.oneRowDone:
        ADDA.L    A2,A4
        ADDA.L    A3,A5
        DBF       D7,DrText.offLongLoop
        ; Is there a mask font? Then do the character again: from the mask font to the mask buffer,
        ; with OR.
DrText.checkMask:
        TST.W     cdtBitShift(A6)
        BEQ.S     DrText.decCount
        TST.B     cdtHasMask(A6)
        BEQ.S     DrText.decCount
        SF        cdtCopyPass(A6)
        SF        cdtFontPass(A6)
        MOVEM.W   cdtMaskBlt(A6),D1-D3/A3       ; A3 gets cdtMaskRow
        MOVEM.L   cdtMaskFontRow(A6),A2/A4-A5   ; and cdtMaskFont and cdtMaskStart
        BRA.W     DrText.maskBlt
DrText.decCount:
        SUBQ.W    #1,cdtRemain(A6)
        SUBQ.W    #1,cdtCount(A6)
        BGT.W     DrText.NEXTCH
DrText.STRDONE:
        MOVEA.L   cdtSaveA5(A6),A5              ; all characters are in the buffer
        TST.B     cdtFast(A6)
        BEQ.S     DrText.style
        TST.B     cdtOnScreen(A6)
        BEQ.S     DrText.NoShow
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
DrText.NoShow:
        BRA.W     DrText.GOHOME
        ; Step 14: add the style to the buffer. The loop changed A2 to A5, thus get them again.
DrText.style:
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   (A0),A3                       ; A3 = the port
        MOVEA.L   fontPtr(A0),A4                ; A4 = the font output record
        MOVEA.L   fmOutFontH(A4),A2
        MOVEA.L   (A2),A2                       ; A2 = the font record
        MOVE.W    cdtCharLoc(A6),D7
        SUB.W     fKernMax(A2),D7               ; D7 = the pen after the text, in the buffer. No code uses it
        ; Bold: OR the buffer with a copy of itself that is 1 bit to the right.
DrText.CKBOLD:
        CLR.W     D2
        MOVE.B    fmOutBold(A4),D2              ; the number of pixels
        BRA.S     DrText.NXTBOLD                ; 0: not bold
DrText.BOLDIT:
        MOVEA.L   cdtBufStart(A6),A0
        MOVE.W    cdtBufSize(A6),D1
        SUB.W     D0,D0                         ; clears the X bit
DrText.BOLDLP:
        MOVE.L    (A0),D0                       ; the next long word
        ROXR.L    #1,D0                         ; the X bit moves a pixel from one long word to the next
        OR.L      D0,(A0)+
        DBF       D1,DrText.BOLDLP              ; one cycle more than the buffer has: the long word at its end
DrText.NXTBOLD:
        DBF       D2,DrText.BOLDIT
        ; Italic: move each row to the right, more for a higher row. Start at the end, thus the bits
        ;         are read before they change.
        MOVEQ     #0,D2
        MOVE.B    fmOutItalic(A4),D2            ; the slope: 1/16 pixels for each row
        BEQ.S     DrText.CHECKUL                ; not italic
        MOVEA.L   dtxBufEnd(A6),A1
        MOVE.W    cdtBufRow(A6),D3
        SUBA.W    D3,A1                         ; the end of the row before the last row: the last row does not move
        LSR.W     #2,D3                         ; bytes to long words
        SUBQ.W    #1,D3
        MOVE.W    cdtHeight(A6),D6
        MOVEQ     #0,D4
        BRA.S     DrText.DOSLANT                ; D4 = the distance for this row, in 1/16 pixels
DrText.NXTROW:
        ADD.L     D2,D4                         ; the distance for this row
        MOVE.L    D4,D5
        LSR.L     #4,D5                         ; the full pixels
        NEG.L     D5                            ; negative: the bits come from the left
        MOVEA.L   A1,A0
        SUBQ.W    #4,A0
        MOVE.W    D3,D1
DrText.NXTLONG:
        BFEXTU    (A0){D5:32},D0                ; 32 bits, from a position before A0
        SUBQ.W    #4,A0
        MOVE.L    D0,-(A1)
        DBF       D1,DrText.NXTLONG
DrText.DOSLANT:
        DBF       D6,DrText.NXTROW
        ; Underline: draw a line in row 2 below the base line. Where a character goes below the base
        ;            line, keep 1 pixel free at each side of it.
DrText.CHECKUL:
        TST.B     fmOutULThick(A4)
        BEQ.S     DrText.NOTUL                  ; no underline
        MOVEA.L   cdtBufStart(A6),A0
        MOVE.W    cdtBufRow(A6),D1
        MOVE.W    fAscent(A2),D0                ; the first row below the base line
        MOVE.W    fDescent(A2),D2
        MULU.W    D1,D0
        ADDA.L    D0,A0
        MOVEA.L   A0,A1
        MOVEA.L   A0,A2
        ADDA.W    D1,A1                         ; A1 = row 2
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
        SUB.W     D0,D0                         ; clears the X bit
DrText.UL1:
        MOVE.L    (A0)+,D0                      ; the pixels of the 3 rows
        OR.L      (A1)+,D0
        OR.L      (A2)+,D0
        MOVE.L    D0,(A3)
        ROXR.L    #1,D0                         ; 1 pixel to the right
        OR.L      D0,(A3)+
        DBF       D1,DrText.UL1
        MOVEA.L   A1,A0                         ; A1 is at the end of row 2
        SUB.W     D0,D0
DrText.UL2:
        MOVE.L    -(A3),D0
        ROXL.L    #1,D0                         ; 1 pixel to the left
        OR.L      (A3),D0
        NOT.L     D0                            ; the underline is where no character is near
        OR.L      D0,-(A1)                      ; row 2 below the base line
        DBF       D2,DrText.UL2
        MOVEA.L   (SP)+,A3
        ; Step 15: move the buffer to the port. StretchBits needs 3 regions. The third one is a
        ;          rectangle, the full bitmap.
DrText.NOTUL:
        MOVE.W    #rgnData,cdtFakeRgn(A6)       ; its size
        MOVE.L    cdtDstPix+pmBounds(A6),cdtFakeRgn+rgnBBox(A6)
        MOVE.L    cdtDstPix+pmBounds+botRight(A6),cdtFakeRgn+rgnBBox+botRight(A6)
        LEA       cdtFakeRgn(A6),A0
        MOVE.L    A0,cdtFakePtr(A6)             ; the address of this long is a handle of the region
        LEA       cdtSrcBits(A6),A0
        MOVEA.L   A0,A1
        MOVE.L    cdtBufStart(A6),(A0)+         ; baseAddr
        MOVE.W    cdtBufRow(A6),(A0)+           ; rowBytes
        MOVE.W    dtxTextRect(A6),(A0)+         ; bounds: top
        MOVE.W    cdtBufLeft(A6),(A0)+          ; left
        MOVE.L    dtxTextRect+bottom(A6),(A0)+  ; bottom and right
        LEA       cdtSrcPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        TST.B     cdtHasMask(A6)
        BEQ.S     DrText.finishSrcPix
        LEA       cdtMaskBits(A6),A0            ; the same for the mask buffer
        MOVE.L    cdtMaskStart(A6),(A0)+
        MOVE.W    cdtMaskRow(A6),(A0)+
        MOVE.W    dtxTextRect(A6),(A0)+
        MOVE.W    cdtBufLeft(A6),(A0)+
        MOVE.L    dtxTextRect+bottom(A6),(A0)+
DrText.finishSrcPix:
        TST.W     cdtBitShift(A6)
        BEQ.S     DrText.skipColorJam           ; 1 bit: BITSTOPIX made the correct pixel map
        MOVE.W    cdtFontDepth(A6),cdtSrcPix+pmPixelSize(A6)
        MOVE.L    cdtDstPix+pmTable(A6),cdtSrcPix+pmTable(A6) ; the colors of the port
DrText.skipColorJam:
        CLR.W     D3
        MOVE.B    fmOutShadow(A4),D3            ; 1 to 3: how thick the shadow is
        BEQ.W     DrText.NOSHAD                 ; only the characters
        ; Outline and shadow. The shadow buffer below has only the outline. In a color port the
        ; interior of the characters shows what is behind the text.
        ; In an old port with srcOr the interior becomes white, and with srcBic black, for programs
        ; that draw text over a picture (Apple: DrawText.a:5503-5505).
        ; For this, draw the characters first, with srcBic in place of srcOr, and with srcOr in
        ; place of srcBic.
        TST.W     portVersion(A3)
        BMI.S     DrText.shadowBuffer           ; a color port
        MOVE.W    cdtMode(A6),D0
        CMPI.W    #srcOr,D0
        BEQ.S     DrText.useBic
        CMPI.W    #srcBic,D0
        BNE.S     DrText.shadowBuffer
DrText.useBic:
        PEA       cdtSrcBits(A6)                ; the buffer
        CLR.L     -(SP)                         ; no mask
        PEA       portBits(A3)                  ; to the port
        PEA       dtxTextRect(A6)               ; from this rectangle
        PEA       dtxTextRect(A6)               ; the rectangle of the mask
        PEA       dtxMapRect(A6)                ; to this rectangle
        EORI.W    #2,D0                         ; srcOr becomes srcBic, srcBic becomes srcOr
        MOVE.W    D0,-(SP)
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        PEA       cdtFakePtr(A6)
        CLR.W     -(SP)                         ; no colors in the source
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
        ; Make the shadow buffer, with 4 rows more, and copy the text into it.
DrText.shadowBuffer:
        MOVE.W    cdtBufRow(A6),D0              ; the bytes of a row = the long words of 4 rows
        SUBQ.W    #1,D0
        CLR.L     -(SP)                         ; an empty long word after the shadow buffer. No loop writes it
        MOVE.L    SP,cdtShadowEnd(A6)
DrText.CLR2:
        CLR.L     -(SP)                         ; 4 empty rows
        DBF       D0,DrText.CLR2
        MOVE.W    cdtBufSize(A6),D0
        SUBQ.W    #1,D0
        MOVEA.L   dtxBufEnd(A6),A0
DrText.COPYLP:
        MOVE.L    -(A0),-(SP)                   ; from the end to the start
        DBF       D0,DrText.COPYLP
        MOVE.L    SP,cdtShadowBuf(A6)
        ; Make the pixels of the shadow buffer thicker: to the right and down, each time by 1 pixel
        ; more than the shadow count.
        CLR.L     -(SP)
        ANDI.W    #3,D3                         ; from 1 to 3
        MOVE.W    D3,D2
DrText.ACROSS1:
        MOVEA.L   cdtShadowBuf(A6),A0           ; 1 pixel more to the right
        MOVE.W    cdtBufSize(A6),D1
        SUB.W     D0,D0                         ; clears the X bit
DrText.ACROSS2:
        MOVE.L    (A0),D0                       ; the next long word
        ROXR.L    #1,D0                         ; the X bit moves a pixel from one long word to the next
        OR.L      D0,(A0)+
        DBF       D1,DrText.ACROSS2             ; one cycle more than the size: a long word of the empty rows
        DBF       D2,DrText.ACROSS1             ; D2 + 1 times
        MOVEA.L   cdtShadowBuf(A6),A2
DrText.DOWN1:
        MOVEA.L   cdtShadowEnd(A6),A1
        MOVEA.L   A1,A0
        MOVE.W    cdtSrcBits+rowBytes(A6),D2
        SUBA.W    D2,A0                         ; A0 = one row higher
DrText.DOWN2:
        MOVE.L    -(A0),D0                      ; from the last row up
        OR.L      D0,-(A1)
        CMPA.L    A2,A0
        BGT.S     DrText.DOWN2                  ; until the source is the first row
        DBF       D3,DrText.DOWN1               ; D3 + 1 times
        ; Remove the characters from the thick text. Only the outline and the shadow stay. The
        ; characters are 1 pixel to the right and 1 row down, thus the outline has 1 pixel at each
        ; side.
        MOVE.W    cdtBufSize(A6),D1
        MOVEA.L   cdtBufStart(A6),A0
        MOVEA.L   A2,A1
        ADDA.W    D2,A1                         ; row 2
        SUB.W     D0,D0                         ; clears the X bit
DrText.xor:
        MOVE.L    (A0)+,D0
        ROXR.L    #1,D0
        EOR.L     D0,(A1)+
        DBF       D1,DrText.xor
        MOVE.L    A2,cdtSrcBits(A6)             ; the shadow buffer is the source now
        ADDQ.W    #4,cdtSrcBits+bounds+bottom(A6) ; with its 4 rows
        ADDQ.W    #4,dtxTextRect+bottom(A6)
        MOVE.L    dtxTextRect(A6),dtxMapRect(A6)
        MOVE.L    dtxTextRect+bottom(A6),dtxMapRect+bottom(A6)
        LEA       dtxMapRect(A6),A0             ; draw it 1 pixel higher and to the left, because of that 1 pixel
        MOVEQ     #1,D0
        SUB.W     D0,(A0)+
        SUB.W     D0,(A0)+
        SUB.W     D0,(A0)+
        SUB.W     D0,(A0)+
        TST.B     cdtStretch(A6)
        BEQ.S     DrText.shadowRect
        PEA       dtxMapRect(A6)
        PEA       cdtFromRect(A6)
        PEA       cdtToRect(A6)
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect
DrText.shadowRect:
        PEA       cdtSrcBits(A6)
        MOVE.L    cdtMaskPtr(A6),-(SP)
        BEQ.S     DrText.toPort                 ; no mask
        MOVE.L    4(SP),(SP)                    ; the outline is its own mask
DrText.toPort:
        BRA.S     DrText.common
DrText.NOSHAD:
        PEA       cdtSrcPix(A6)
        MOVE.L    cdtMaskPtr(A6),-(SP)          ; the mask, or 0
DrText.common:
        PEA       portBits(A3)                  ; to the port
        PEA       dtxTextRect(A6)               ; from this rectangle
        PEA       dtxTextRect(A6)               ; the rectangle of the mask
        PEA       dtxMapRect(A6)                ; to this rectangle, which has the scale
        MOVE.W    cdtMode(A6),-(SP)
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)              ; the 3 regions that clip the copy
        PEA       cdtFakePtr(A6)
        MOVE.B    cdtColorFont(A6),-(SP)
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
        ; The end of a part. cdtRemain counted down for each character. Characters after the right
        ; side of the clip area are still in cdtCount: take them away too.
        ; If the text was not in parts, cdtRemain started with 0, and the result is negative.
DrText.GOHOME:
        MOVEA.L   dtxSaveSP(A6),SP              ; releases the buffers
        MOVE.W    cdtRemain(A6),D0
        SUB.W     cdtCount(A6),D0
        MOVE.W    D0,cdtRemain(A6)
        BGT.W     DrText.secondHalf             ; more characters: the next part
        BSET      #hiliteBit,HiliteMode         ; the highlight color is for one drawing only
        TST.W     cdtOffset(A6)                 ; the condition codes stay until the BEQ
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        BEQ.S     DrText.skipAlign
        ADDQ.W    #2,SP                         ; the 2 bytes from the start
DrText.skipAlign:
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$E,SP                        ; remove the arguments
        JMP       (A0)
