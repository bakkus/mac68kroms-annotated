; DrText.s
; QuickDraw text drawing and measuring
; $0060AC-$006710
;
; Draws one run of text at the pen and moves the pen. StdText calls it with the
; same arguments. The measure is StdTxMeas, so a port with its own txMeasProc
; still gets this routine's choice of font.
;
; A count below 1 returns immediately. A nil font returns after the measure.
; Otherwise pnLoc.h advances by the scaled width, and a hidden pen or an empty
; clip returns with that pen.
;
; Two ways draw the characters. The fast way ORs them into the screen when the
; mode is srcOr, the scale is 1, bold, italic, underline and shadow are off,
; colrBit sees black on white, and the visible clip is one rectangle. Every
; other case builds a buffer on the stack, smears the style into that buffer,
; and calls StretchBits. The character loop is the same for both ways.
;
; A table word of $FFFF selects the missing symbol, the character after
; lastChar. If that entry is $FFFF as well, the lookup branches to itself.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawText
; Apple: QuickDraw 1984: DrawText.a

;---------------------------------------------------------------------------------------------------
; DrText                                                                                    $0060AC
;
; Measures the text, advances pnLoc.h, and draws the characters.
; StdTxMeas fills the FontInfo at -$A8(A6) and replaces numer and denom
; with the scale that is still to be applied. The width it returns is
; multiplied by numer.h and divided by denom.h.
;
; The text rectangle starts at the pen, top minus the font ascent, and
; runs 32 pixels past the unscaled width. MapRect carries it from a rect
; the size of denom to a rect the size of numer when those points differ.
; RSect then clips it to portBits.bounds, clipRgn and visRgn.
;
; The offset table is reached by owTLoc, a word count from the owTLoc field.
; Its low byte is the character width and its high byte is the kern offset.
; The location table starts at the first word after the font bitmap.
; fontAdj, set by StdTxMeas, is added to the width of a space.
;
; In:    dtxDenom(A6)   denom, a point
;        dtxNumer(A6)   numer, a point
;        dtxText(A6)    the characters
;        dtxCount(A6)   the count, a word
; Out:   pnLoc.h advances by the scaled width after a font is found.
;        The 14 argument bytes are removed
; Uses:  D0-D7, A0-A4. D0-D7 and A1-A4 are restored. A5 is restored
;        around each character
; Doc:   Inside Macintosh Vol I, QuickDraw, DrawText
; Apple: QuickDraw 1984: DrawText.a
;---------------------------------------------------------------------------------------------------
DrText:
        LINK.W    A6,#-$AC                      ; the drawing buffer is allocated below this frame
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,dtxSaveSP(A6)              ; SP after the saved registers, before the buffer
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A3                       ; the port
        CLR.W     -(SP)                         ; width slot for StdTxMeas
        MOVE.W    dtxCount(A6),-(SP)            ; the count
        BLE.W     NOSHAD_EXIT                   ; a count of 0 or less draws nothing
        MOVE.L    dtxText(A6),-(SP)             ; the characters
        PEA       dtxNumer(A6)                  ; numer. StdTxMeas writes the scale that remains
        PEA       dtxDenom(A6)                  ; denom
        PEA       -$A8(A6)                      ; FontInfo. This routine does not read it again
        JSR       StdTxMeas(PC)
        MOVE.W    (SP)+,D1                      ; the unscaled width
        MOVEA.L   fontPtr(A4),A4                ; fontPtr, the FMOutput pointer
        TST.L     2(A4)                         ; the font handle
        BEQ.W     NOSHAD_EXIT                   ; a nil font leaves the pen where it was
        MOVE.W    D1,dtxTextRect+right(A6)      ; the unscaled width, later the right edge
        MOVE.L    pnLoc(A3),dtxPenLoc(A6)       ; the pen at the start
        MULU.W    dtxNumer+h(A6),D1             ; width times numer.h
        DIVU.W    dtxDenom+h(A6),D1             ; divided by denom.h
        ADD.W     D1,pnLoc+h(A3)                ; the pen moves by the scaled width
        TST.W     pnVis(A3)                     ; pnVis
        BLT.W     NOSHAD_EXIT                   ; a hidden pen is not drawn
        MOVEA.L   2(A4),A2                      ; the font handle
        MOVEA.L   (A2),A2                       ; the font record
        MOVE.W    dtxPenLoc(A6),D0              ; pen.v
        SUB.W     $12(A2),D0                    ; ascent at font offset $12
        MOVE.W    D0,dtxTextRect(A6)            ; top of the text
        ADD.W     $E(A2),D0                     ; fRectHeight at font offset $E
        MOVE.W    D0,dtxTextRect+bottom(A6)     ; bottom
        MOVE.W    dtxPenLoc+h(A6),D0            ; pen.h
        MOVE.W    D0,dtxTextRect+left(A6)       ; left
        ADDI.W    #$0020,D0                     ; 32 pixels of slop
        ADD.W     D0,dtxTextRect+right(A6)      ; right = left + 32 + the unscaled width
        MOVE.L    dtxTextRect(A6),dtxMapRect(A6); a copy for MapRect
        MOVE.L    dtxTextRect+botRight(A6),dtxMapRect+botRight(A6)
        MOVE.L    bkColor(A3),D0                ; bkColor
        NOT.L     D0                            ; invert it
        AND.L     fgColor(A3),D0                ; fgColor with the background bits clear
        MOVE.W    colrBit(A3),D1                ; colrBit selects the plane
        BTST.L    D1,D0                         ; that bit of foreground-and-not-background
        SNE.B     dtxFast(A6)                   ; $FF when this plane can take the fast srcOr path
        MOVE.L    dtxNumer(A6),D0               ; numer
        CMP.L     dtxDenom(A6),D0               ; denom
        SNE.B     -$78(A6)                      ; $FF when the remaining scale is not 1
        BEQ.S     PICITEM_CONT                  ; a scale of 1 skips MapRect
        CLR.B     dtxFast(A6)                   ; scaling leaves the fast path
        MOVE.L    dtxPenLoc(A6),D0
        MOVE.L    D0,-$88(A6)                   ; topLeft of a rect the size of numer, at the pen
        ADD.W     dtxNumer+h(A6),D0             ; numer.h
        MOVE.W    D0,-$82(A6)
        SWAP      D0
        ADD.W     dtxNumer(A6),D0               ; numer.v
        MOVE.W    D0,-$84(A6)
        MOVE.L    dtxPenLoc(A6),D0
        MOVE.L    D0,-$80(A6)                   ; topLeft of a rect the size of denom, at the pen
        ADD.W     dtxDenom+h(A6),D0             ; denom.h
        MOVE.W    D0,-$7A(A6)
        SWAP      D0
        ADD.W     dtxDenom(A6),D0               ; denom.v
        MOVE.W    D0,-$7C(A6)
        PEA       dtxMapRect(A6)                ; the text rect is mapped
        PEA       -$80(A6)                      ; from the denom rect
        PEA       -$88(A6)                      ; to the numer rect
        JSR       MapRect(PC)
PICITEM_CONT:
        PEA       dtxMapRect(A6)                ; the mapped text rect
        PEA       portBits+bounds(A3)           ; portBits.bounds
        MOVEA.L   clipRgn(A3),A0                ; clipRgn
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)                   ; its bounding box
        MOVEA.L   visRgn(A3),A0                 ; visRgn
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)                   ; its bounding box
        MOVE.W    #4,-(SP)                      ; four rectangles
        PEA       dtxMinRect(A6)                ; their intersection
        JSR       RSect(PC)                     ; Z: the intersection is empty
        BEQ.W     NOSHAD_EXIT
        LEA       $1A(A2),A0                    ; the font bitmap follows the record at $1A
        MOVE.L    A0,dtxFontBits(A6)
        MOVE.W    $18(A2),D1                    ; rowWords at font offset $18
        ADD.W     D1,D1                         ; row bytes
        MOVE.W    D1,dtxFontRow(A6)
        MOVE.W    $E(A2),dtxHeight(A6)          ; fRectHeight, the rows to draw
        TST.B     dtxFast(A6)                   ; the fast path is still open
        BEQ.W     DRTEXT_NOTFAST                ; draw through the buffer
        TST.W     6(A4)                         ; FMOutput bold and italic, one word
        BNE.W     DRTEXT_NOTFAST                ; a style leaves the fast path
        TST.W     $A(A4)                        ; ulThick and shadow
        BNE.W     DRTEXT_NOTFAST                ; underline or shadow leaves the fast path
        CMPI.W    #1,txMode(A3)                 ; txMode
        BNE.S     DRTEXT_NOTFAST                ; srcOr is 1
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0
        CMPI.W    #$000A,(A0)                   ; 10 bytes: clipRgn is one rectangle
        BNE.S     DRTEXT_NOTFAST
        MOVEA.L   visRgn(A3),A0
        MOVEA.L   (A0),A0
        CMPI.W    #$000A,(A0)                   ; 10 bytes: visRgn is one rectangle
        BEQ.S     STDTEXT_FAST_Y
        CLR.B     -(SP)                         ; ask whether the visible part is one rectangle
        MOVE.L    visRgn(A3),-(SP)              ; visRgn
        PEA       dtxMinRect(A6)
        JSR       TrimRect(PC)
        TST.B     (SP)+
        BEQ.S     DRTEXT_NOTFAST                ; zero: keep the buffer path
STDTEXT_FAST_Y:
        MOVE.W    dtxMinRect(A6),D0             ; top of the visible rect
        SUB.W     dtxTextRect(A6),D0            ; rows of the font above that top
        BLE.S     STDTEXT_FAST_X
        MULU.W    D1,D0                         ; those rows, in bytes
        ADD.L     D0,dtxFontBits(A6)            ; the first visible font row
STDTEXT_FAST_X:
        MOVE.W    dtxMinRect+bottom(A6),D0      ; bottom of the visible rect
        SUB.W     dtxMinRect(A6),D0             ; the visible height
        BLE.W     NOSHAD_EXIT                   ; nothing visible
        MOVE.W    D0,dtxHeight(A6)
        MOVE.W    dtxMinRect(A6),D0             ; visible top
        SUB.W     portBits+bounds+top(A3),D0    ; minus portBits.bounds.top
        MULU.W    portBits+rowBytes(A3),D0      ; times rowBytes
        ADD.L     portBits+baseAddr(A3),D0      ; plus baseAddr
        MOVE.L    D0,dtxBufStart(A6)
        MOVE.W    portBits+rowBytes(A3),dtxBufRow(A6)
        MOVE.W    portBits+bounds+left(A3),dtxBufLeft(A6)  ; the screen's left is the buffer's left
        PEA       dtxMinRect(A6)
        MOVE.L    portBits+bounds+topLeft(A3),-(SP)  ; bounds.topLeft, for ShieldCursor
        JSR       ShieldCursor(PC)
        BRA.S     CLRLOOP_CONT
DRTEXT_NOTFAST:
        CLR.B     dtxFast(A6)                   ; the buffer path
        MOVE.W    dtxTextRect+left(A6),D0       ; text left
        SUB.W     portBits+bounds+left(A3),D0   ; minus portBits.bounds.left
        ANDI.W    #$FFF0,D0                     ; round down to a word
        SUBI.W    #$0020,D0                     ; and 32 pixels further left
        ADD.W     $A(A3),D0
        MOVE.W    D0,dtxBufLeft(A6)
        MOVE.W    dtxTextRect+right(A6),D1      ; text right
        SUB.W     D0,D1                         ; width from the buffer's left
        LSR.W     #5,D1                         ; longs of 32 pixels
        ADDQ.W    #2,D1                         ; two extra longs
        MOVE.W    dtxHeight(A6),D3
        MULU.W    D1,D3                         ; longs in the whole buffer
        MOVE.W    D3,dtxBufSize(A6)
        LSL.W     #2,D1                         ; bytes in one row
        MOVE.W    D1,dtxBufRow(A6)
DRTEXT_NOTFAST_NO:
        SUBQ.W    #1,D3
        CLR.L     -(SP)                         ; one long above the buffer, so the italic shear has a source
        MOVE.L    SP,dtxBufEnd(A6)
CLRLOOP:
        CLR.L     -(SP)                         ; clear the buffer
        DBF       D3,CLRLOOP
        MOVE.L    SP,dtxBufStart(A6)
        CLR.L     -(SP)
CLRLOOP_CONT:
        LEA       $1A(A2),A1                    ; the font bitmap
        MOVE.W    $E(A2),D0                     ; fRectHeight
        MULU.W    dtxFontRow(A6),D0
        ADDA.L    D0,A1                         ; A1 steps past the bitmap to the location table
        MOVE.W    $10(A2),D0                    ; owTLoc
        ADD.W     D0,D0                         ; a byte offset
        LEA       $10(A2,D0.W),A0               ; owTLoc counts words from the owTLoc field
        MOVE.L    A0,dtxWidthTab(A6)
        MOVE.W    #$0020,D0                     ; the space character
        CMP.W     4(A2),D0                      ; lastChar
        BLE.S     CLRLOOP_CONT_3
CLRLOOP_CONT_2:
        MOVE.W    4(A2),D0                      ; the missing symbol, lastChar + 1
        ADDQ.W    #1,D0
CLRLOOP_CONT_3:
        SUB.W     2(A2),D0                      ; firstChar
        BLT.S     CLRLOOP_CONT_2                ; the missing symbol is also out of range
        ADD.W     D0,D0
        MOVEA.L   dtxWidthTab(A6),A0
        MOVE.W    0(A0,D0.W),D5                 ; the offset-table word
        CMPI.W    #$FFFF,D5                     ; $FFFF: try the missing symbol again
        BEQ.S     CLRLOOP_CONT_2
        ANDI.W    #$00FF,D5                     ; the low byte is the width
        ADD.B     $C(A4),D5                     ; plus FMOutput extra
        SWAP      D5                            ; the width becomes the integer of a Fixed
        CLR.W     D5
        MOVEA.L   (A5),A0
        ADD.L     fontAdj(A0),D5                ; plus fontAdj, the scaled spExtra
        MOVE.L    D5,-$9C(A6)                   ; the Fixed width of a space
        MOVE.W    dtxPenLoc+h(A6),D0            ; pen.h
        ADD.W     8(A2),D0                      ; kernMax at font offset 8
        MOVE.W    D0,-$A0(A6)                   ; the drawing position, integer word
        MOVE.W    #$8000,-$9E(A6)               ; fraction $8000, half a pixel
        SUBQ.W    #1,dtxHeight(A6)              ; the row count becomes a DBF count
CLRLOOP_CONT_4:
        MOVEA.L   dtxText(A6),A0
        MOVE.B    (A0)+,D0                      ; one character
        MOVE.L    A0,dtxText(A6)                ; the pointer moves on
        CMPI.B    #$20,D0                       ; a space
        BNE.S     CLRLOOP_CONT_5
        MOVE.L    -$9C(A6),D1                   ; the space width
        ADD.L     D1,-$A0(A6)                   ; advance the position and skip the picture
        BRA.W     CHARDONE
CLRLOOP_CONT_5:
        ANDI.W    #$00FF,D0
        CMP.W     4(A2),D0                      ; lastChar
        BLE.S     CLRLOOP_CONT_7
CLRLOOP_CONT_6:
        MOVE.W    4(A2),D0                      ; the missing symbol
        ADDQ.W    #1,D0
CLRLOOP_CONT_7:
        SUB.W     2(A2),D0                      ; firstChar
        BLT.S     CLRLOOP_CONT_6                ; still out of range: the missing entry loops here
        ADD.W     D0,D0
        MOVEA.L   dtxWidthTab(A6),A0
        MOVE.W    0(A0,D0.W),D5                 ; the offset-table word. High byte is the kern offset
        CMPI.W    #$FFFF,D5
        BEQ.S     CLRLOOP_CONT_6                ; $FFFF selects the missing symbol
        MOVE.W    0(A1,D0.W),D1                 ; location of this character in the strike
        MOVE.W    2(A1,D0.W),D2                 ; location of the next character
        SUB.W     D1,D2                         ; the width in bits
        BLE.W     ADVANCE_CHARLOC               ; an empty picture
        MOVE.W    D5,D3
        LSR.W     #8,D3                         ; the high byte is the kern offset
        ADD.W     -$A0(A6),D3                   ; left pixel = position + kern offset
        ADD.W     D3,D2                         ; right pixel
        TST.B     dtxFast(A6)
        BEQ.S     CLRLOOP_CONT_9                ; the buffer path skips the screen clip
        CMP.W     dtxMinRect+left(A6),D2        ; the character ends at or left of the clip
        BLE.W     ADVANCE_CHARLOC
        CMP.W     dtxMinRect+right(A6),D3       ; the character starts at or right of the clip: stop
        BGE.W     FORCE_STRDONE
        CMP.W     dtxMinRect+right(A6),D2       ; the right edge crosses the clip
        BLE.S     CLRLOOP_CONT_8
        MOVE.W    dtxMinRect+right(A6),D2       ; clip the right edge
CLRLOOP_CONT_8:
        CMP.W     dtxMinRect+left(A6),D3        ; the left edge starts before the clip
        BGE.S     CLRLOOP_CONT_9
        MOVE.W    dtxMinRect+left(A6),D0        ; the clipped-away pixels
        SUB.W     D3,D0
        ADD.W     D0,D1
        ADD.W     D0,D3                         ; drop them from the strike as well
CLRLOOP_CONT_9:
        SUB.W     dtxBufLeft(A6),D3             ; buffer-relative left
        SUB.W     dtxBufLeft(A6),D2             ; buffer-relative right
        MOVEM.L   D5/A1-A5,-(SP)
        MOVE.W    D3,D5
        SUB.W     D1,D5
        ANDI.W    #$000F,D5                     ; the shift within the font word
        MOVEA.L   dtxFontBits(A6),A4
        ADD.W     D5,D1
        ASR.W     #4,D1                         ; which word of the strike
        ADD.W     D1,D1
        SUBQ.W    #2,D1                         ; one word early, so the shift has a source
        ADDA.W    D1,A4
        MOVEA.L   dtxBufStart(A6),A5
        MOVE.W    D3,D1
        MOVE.W    D1,D0
        ASR.W     #4,D1                         ; which word of the destination
        ADDA.W    D1,A5
        ADDA.W    D1,A5
        JSR       BitMask(PC)                   ; mask from the left pixel through the end of the word
        MOVE.W    D0,D3
        MOVE.W    D2,D6
        MOVE.W    D6,D0
        JSR       LeftMask(PC)                  ; mask from the start of the word through the right pixel
        MOVE.W    D0,D4
        MOVEA.W   dtxFontRow(A6),A2             ; font row bytes
        MOVEA.W   dtxBufRow(A6),A3              ; destination row bytes
        MOVE.W    dtxHeight(A6),D7              ; rows
        ASR.W     #4,D6                         ; the destination word of the right edge
        SUB.W     D1,D6                         ; words from the left edge to the right edge
        BEQ.S     WORD1                         ; both edges lie in one word
        SUBQ.W    #1,D6
        BEQ.S     LONG1                         ; exactly two words
        ADDQ.W    #1,D7
        BRA.S     WIDE1
MAIN1:
        MOVE.L    (A4),D0                       ; shift a font long into the destination
        ADDQ.W    #2,A4
        LSR.L     D5,D0
        AND.W     D1,D0
        OR.W      D0,(A5)+
        MOVEQ     #-1,D1
        DBF       D2,MAIN1
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D4,D0
        OR.W      D0,(A5)
        MOVEA.L   -$72(A6),A4                   ; back to the start of this font row
        ADDA.W    A2,A4
        MOVEA.L   -$76(A6),A5                   ; back to the start of this destination row
        ADDA.W    A3,A5
WIDE1:
        MOVE.L    A4,-$72(A6)
        MOVE.L    A5,-$76(A6)
        MOVE.W    D3,D1
        MOVE.W    D6,D2
        DBF       D7,MAIN1
        BRA.W     CHAR_BLT_DONE
LONG1:
        SUBQ.W    #2,A3                         ; A5 already advanced one word
LONG1A:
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
        DBF       D7,LONG1A
        BRA.W     CHAR_BLT_DONE
WORD1:
        AND.W     D4,D3                         ; one word per row. Both masks apply
WORD1B:
        MOVE.L    (A4),D0
        LSR.L     D5,D0
        AND.W     D3,D0
        OR.W      D0,(A5)
        ADDA.W    A2,A4
        ADDA.W    A3,A5
        DBF       D7,WORD1B
CHAR_BLT_DONE:
        MOVEM.L   (SP)+,D5/A1-A5
ADVANCE_CHARLOC:
        ANDI.W    #$00FF,D5                     ; the width byte
        ADD.B     $C(A4),D5                     ; plus the extra
        ADD.W     D5,-$A0(A6)                   ; advance the integer position
CHARDONE:
        SUBQ.W    #1,dtxCount(A6)               ; one fewer character
        BGT.W     CLRLOOP_CONT_4
        MOVE.W    -$A0(A6),D7                   ; the final position
        SUB.W     8(A2),D7                      ; minus kernMax: the right edge of the text
        TST.B     dtxFast(A6)
        BEQ.S     CKBOLD                        ; the buffer path still has styles to draw
        JSR       ShowCursor(PC)                ; ShieldCursor hid it
        BRA.W     NOSHAD_EXIT                   ; the screen path is finished
FORCE_STRDONE:
        CLR.W     dtxCount(A6)                  ; stop the character loop
        BRA.S     ADVANCE_CHARLOC
CKBOLD:
        CLR.W     D2
        MOVE.B    6(A4),D2                      ; FMOutput bold
        BRA.S     NXTBOLD
BOLDIT:
        MOVEA.L   dtxBufStart(A6),A0            ; smear each row one pixel to the right
        MOVE.W    dtxBufSize(A6),D1
        SUB.W     D0,D0
BOLDLP:
        MOVE.L    (A0),D0
        ROXR.L    #$1,D0                        ; rotate the pixels right and OR them back
        OR.L      D0,(A0)+
        DBF       D1,BOLDLP
NXTBOLD:
        DBF       D2,BOLDIT
        CLR.W     D2
        MOVE.B    7(A4),D2                      ; FMOutput italic
        BEQ.S     CHECKUL                       ; a zero italic skips the shear
        MOVEA.L   dtxBufEnd(A6),A1
        MOVE.W    dtxBufRow(A6),D3
        SUBA.W    D3,A1
        LSR.W     #1,D3
        SUBQ.W    #1,D3
        MOVE.W    dtxHeight(A6),D6
        CLR.W     D4
NXTROW:
        ADD.W     D2,D4
        MOVE.W    D4,D0
        LSR.W     #4,D0
        MOVEQ     #15,D5
        AND.W     D0,D5
        LSR.W     #4,D0
        MOVEA.L   A1,A0
        SUBQ.W    #4,A0
        SUBA.W    D0,A0
        SUBA.W    D0,A0
        MOVE.W    D3,D1
NXTWORD:
        MOVE.L    (A0),D0
        SUBQ.W    #2,A0
        LSR.L     D5,D0
        MOVE.W    D0,-(A1)
        DBF       D1,NXTWORD
        DBF       D6,NXTROW
CHECKUL:
        TST.B     $A(A4)                        ; FMOutput ulThick
        BEQ.W     NOTUL                         ; a zero thickness skips the underline
        MOVEA.L   dtxBufStart(A6),A0
        MOVE.W    dtxBufRow(A6),D1
        MOVE.W    $12(A2),D0                    ; ascent: the baseline is this many rows down
        MOVE.W    $14(A2),D2                    ; descent
        MULU.W    D1,D0
        ADDA.L    D0,A0
        MOVEA.L   A0,A1
        MOVEA.L   A0,A2
        ADDA.W    D1,A1
        CMPI.W    #2,D2                         ; underline needs two rows of descent
        BLT.S     NOTUL                         ; less than that draws no underline
        BEQ.S     ONLY2
        ADDA.W    D1,A2
        ADDA.W    D1,A2
ONLY2:
        SUBA.W    D1,SP
        MOVE.L    A3,-(SP)
        LEA       4(SP),A3
        LSR.W     #2,D1
        SUBQ.W    #1,D1
        MOVE.W    D1,D2
        SUB.W     D0,D0
UL1:
        MOVE.L    (A0)+,D0
        OR.L      (A1)+,D0
        OR.L      (A2)+,D0
        MOVE.L    D0,(A3)
        ROXR.L    #$1,D0
        OR.L      D0,(A3)+
        DBF       D1,UL1
        MOVEA.L   A1,A0
        SUB.W     D0,D0
UL2:
        MOVE.L    -(A3),D0
        ROXL.L    #$1,D0
        OR.L      (A3),D0
        NOT.L     D0
        OR.L      D0,-(A1)
        DBF       D2,UL2
        MOVEA.L   (SP)+,A3
        MOVE.W    dtxBufRow(A6),D0
        LSL.W     #3,D0
        ADD.W     dtxBufLeft(A6),D0
        SUB.W     D7,D0
        SUBQ.W    #1,D0
        LSR.W     #4,D0
        BRA.S     CHECKUL_CLEAR_DBF
CHECKUL_CLEAR_LOOP:
        CLR.W     -(A0)
CHECKUL_CLEAR_DBF:
        DBF       D0,CHECKUL_CLEAR_LOOP
        MOVE.W    D7,D0
        SUB.W     portBits+bounds+left(A3),D0
        JSR       LeftMask(PC)
        AND.W     D0,-(A0)
NOTUL:
        MOVE.W    #$000A,dtxFakeRgn(A6)         ; a rectangular region is 10 bytes
        MOVE.L    portBits+bounds+topLeft(A3),dtxFakeRgn+rgnBBox(A6)
        MOVE.L    portBits+bounds+botRight(A3),dtxFakeRgn+rgnBBox+botRight(A6)
        LEA       dtxFakeRgn(A6),A0
        MOVE.L    A0,dtxFakePtr(A6)             ; a master pointer to that region
        LEA       dtxSrcBits(A6),A0
        MOVE.L    dtxBufStart(A6),(A0)+         ; baseAddr of the buffer bitmap
        MOVE.W    dtxBufRow(A6),(A0)+           ; its rowBytes
        MOVE.W    dtxTextRect(A6),(A0)+
        MOVE.W    dtxBufLeft(A6),(A0)+
        MOVE.L    dtxTextRect+botRight(A6),(A0)+
        LEA       2(A3),A2
        LEA       dtxDstBits(A6),A0
        MOVE.L    (A2)+,(A0)+
        MOVE.W    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        CLR.W     D3
        MOVE.B    $B(A4),D3                     ; FMOutput shadow
        BEQ.W     NOSHAD                        ; no shadow: one StretchBits of the character
        MOVE.W    dtxBufRow(A6),D0
        SUBQ.W    #1,D0
        CLR.L     -(SP)
        MOVE.L    SP,dtxShadowEnd(A6)
CLR2:
        CLR.L     -(SP)
        DBF       D0,CLR2
        MOVE.W    dtxBufSize(A6),D0
        SUBQ.W    #1,D0
        MOVEA.L   dtxBufEnd(A6),A0
COPYLP:
        MOVE.L    -(A0),-(SP)
        DBF       D0,COPYLP
        MOVE.L    SP,dtxShadowBuf(A6)
        CLR.L     -(SP)
        ANDI.W    #3,D3                         ; the low two bits of the shadow depth
        MOVE.W    D3,D2
COPYLP_LOOP:
        MOVEA.L   dtxShadowBuf(A6),A0
        MOVE.W    dtxBufSize(A6),D1
        SUB.W     D0,D0
ACROSS2:
        MOVE.L    (A0),D0
        ROXR.L    #$1,D0
        OR.L      D0,(A0)+                      ; OR the shifted pixels back
        DBF       D1,ACROSS2
        DBF       D2,COPYLP_LOOP
        MOVEA.L   dtxShadowBuf(A6),A2
DOWN1:
        MOVEA.L   dtxShadowEnd(A6),A1
        MOVEA.L   A1,A0
        SUBA.W    dtxSrcBits+rowBytes(A6),A0
DOWN2:
        MOVE.L    -(A0),D0
        OR.L      D0,-(A1)
        CMPA.L    A2,A0
        BGT.S     DOWN2
        DBF       D3,DOWN1
        MOVE.L    A2,dtxSrcBits(A6)             ; StretchBits reads the smeared shadow
        ADDQ.W    #4,dtxSrcBits+bounds+bottom(A6)  ; the bitmap grows by 4 rows
        MOVE.L    dtxTextRect(A6),-$90(A6)
        MOVE.L    dtxTextRect+botRight(A6),-$8C(A6)
        ADDQ.W    #4,-$8C(A6)                   ; bottom was increased by 4
        MOVE.L    -$90(A6),-$98(A6)
        MOVE.L    -$8C(A6),-$94(A6)
        SUBQ.W    #1,-$98(A6)
        SUBQ.W    #1,-$96(A6)
        SUBQ.W    #1,-$94(A6)
        SUBQ.W    #1,-$92(A6)
        TST.B     -$78(A6)                      ; the scale flag
        BEQ.S     DOWN2_NOMAP
        PEA       -$98(A6)
        PEA       -$80(A6)
        PEA       -$88(A6)
        JSR       MapRect(PC)
DOWN2_NOMAP:
        PEA       dtxSrcBits(A6)
        PEA       dtxDstBits(A6)
        PEA       -$90(A6)
        PEA       -$98(A6)
        MOVEQ     #3,D0
        AND.W     txMode(A3),D0                 ; txMode modulo 4
        MOVE.W    D0,-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        PEA       dtxFakePtr(A6)
        JSR       StretchBits(PC)
        MOVE.L    dtxBufStart(A6),dtxSrcBits(A6)
        SUBQ.W    #4,dtxSrcBits+bounds+bottom(A6)
NOSHAD:
        PEA       dtxSrcBits(A6)
        PEA       dtxDstBits(A6)
        PEA       dtxTextRect(A6)
        PEA       dtxMapRect(A6)
        MOVE.W    txMode(A3),D0                 ; txMode
        TST.B     $B(A4)                        ; shadow
        BEQ.S     DOWN2_REGULAR                 ; no shadow keeps txMode
        NEG.W     D0                            ; shadow negates the mode, so srcOr becomes srcBic
DOWN2_REGULAR:
        ANDI.W    #3,D0                         ; the low two bits
        MOVE.W    D0,-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        PEA       dtxFakePtr(A6)
        JSR       StretchBits(PC)
NOSHAD_EXIT:
        MOVEA.L   dtxSaveSP(A6),SP              ; discard the buffer
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP                     ; count, text, numer and denom
        JMP       (A0)
