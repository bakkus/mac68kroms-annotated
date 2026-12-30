; StretchBits.s
; QuickDraw: bit transfer with a change of size or depth, and its loops (QuickDraw/Stretch.a)
; $021E68-$023516
;
; CopyBits, rectangles, regions, most horizontal and vertical lines, and the text that DrText does
; not write directly go through StretchBits. It copies a rectangle of a bitmap, or fills one with a
; pattern. 3 regions and a mask can clip the result. The source can have a different size, depth and
; colors. The callers are DEVLOOP and CopyBits, DrText, DrawRect and DORECT (FRMRECT.s), DrawRgn and
; DrawLine (DrawLine.s).
;
; THE START OF A CALL. StretchBits makes a PixMap from each bitmap, and finds qfMinRect. This is the
; part of the destination rectangle in the bitmap and in the boxes of the 3 regions. If it is empty,
; the call ends. ColorMap gives the colors, and changes the mode if necessary. PatExpand makes the
; pattern. If the destination is the screen of the current device, _ShieldCursor hides the cursor if
; it touches qfMinRect. Then the routine selects one of 3 methods:
;
;     BitBlt       no change is necessary, and the clip regions are rectangles (BitBlt.s)
;     RgnBlt       no change is necessary, and they are not rectangles (RgnBlt.s)
;     row by row   the size, the depth or the color table is different, or there is a mask
;
; For the second region, it is sufficient if its part in qfMinRect is a rectangle. The 2 color
; tables are the same if they have the same number in ctSeed. A pattern never goes row by row,
; because PatExpand gave it the depth of the destination.
;
; THE SHARED FRAME. StretchBits, DrawLine and DrawArc are large routines with the same steps. Thus
; the first part of their stack frames has the same fields at the same offsets. The routines that
; work for them, for example ColorMap, read and write these fields through A6. An example of a name
; is -qfFColor(A6): its value is the distance below A6.
;
;     $02-$64   the row, its mask, the routines that make it, and a state record for each of the 3
;               regions. GETSEEK and SeekRgn (SeekRgn.s) use them
;     $68-$7A   the pattern and the mode. PatExpand (PatExpand.s) and ColorMap
;               (ColorMap.s) change them
;     $7E-$82   the foreground and the background pixel, repeated through a long word. From ColorMap
;     $D0-$D2   the PixMap of the destination, and its depth as a shift
;     $D8-$F4   for the arithmetic modes: the weight, the addresses of the color table and the
;               inverse table, the background and the highlight pixel. From ColorMap
;
; BitBlt and RgnBlt have no frame. They use that of StretchBits, and its last $3C bytes are for
; them. The fields from $F4 up to these bytes belong to StretchBits, but BitBlt and RgnBlt use some
; of them.
;
; ROW BY ROW. A row goes through up to 3 buffers on the stack. If a step is not necessary, it has no
; buffer:
;
;     source       to  qfSrcBuf      the source row, moved to the start of a long word
;     qfSrcBuf     to  qfDstBuf      the width of the destination. SETUPSTRETCH selects the loop
;     qfDstBuf     to  qfScaleBuf    the depth and the colors of the destination
;     qfScaleBuf   to  the bitmap    the mode, through the mask of the regions
;
; If the caller gives a mask, a row of it goes through the first 2 steps too, in buffers of its own.
;
; The loops for the width and the depth are in this file, from ONE on. SCALERTN is in
; SCALERTN.s. The loops for the mode are also in this file, from STMASK0 to STHILITE. There are 13,
; each with an entry in the trap table from trap $AB73.
;
; HEIGHT. The variable qfVError selects the rows. It starts at minus half of the source height. Each
; source row adds the destination height to it, and each destination row subtracts the source
; height. If the value is above 0 after a source row, the buffer is complete and goes to the bitmap.
; If it is 0 or more after a destination row, the same buffer goes to the next row too. If the image
; becomes less high, more than one source row goes into the buffer before it is complete. With 1 bit
; for each pixel this is an OR. Thus a thin black line stays, but a thin white one can go away. With
; more bits, the largest pixel value stays.
;
; DEPTH AND COLORS. There are 2 methods, and the source selects the method:
;
;     1 bit, and the color table for black and white (ctSeed 1)
;         A routine of EXTBL makes a pixel of all ones from a 1, and of all zeros from a 0. The
;         loops for the modes 0 to 7 then change them to the 2 colors of the port. For an arithmetic
;         mode, StretchBits does this in the buffer, before the loop.
;     a different depth or color table
;         MAKESCALETBL (MAKESCALETBL.s) makes a table on the stack. For each pixel value of
;         the source, it has the nearest pixel of the current device. SCALERTN uses this table. If
;         the destination is a BitMap of 1 bit, OneBitProc selects black or white from the average
;         of red, green and blue.
;
; LIMITS. The buffers must fit in the free part of the stack, and about 1 KB must stay free. If not,
; StretchBits does not draw, and gives no error. Row by row, the direction is always from top to
; bottom. Thus, if source and destination are in the same bitmap, it can read a row that it changed
; before.
;
; The loops from ONE to SCALERTN read a row of pixels and write it to a buffer with a
; different width or a different depth. StretchBits calls them row by row. The cursor code
; (CRSRCORE.s) and the code for patterns (PatExpand.s) use some of them too.
;
; WIDTH AND DEPTH. A bitmap with 1 bit for each pixel becomes 2, 4 or 8 times wider if each bit
; occurs 2, 4 or 8 times. The same operation changes its depth: a dot becomes a pixel of 2, 4 or 8
; equal bits. Thus the same loops, for example Double and QUAD, have the 2 functions. The table
; EXTBL selects the loop for a depth, and SETUPSTRETCH selects it for a width. The result of EXTBL
; is only black and white: all ones or all zeros. Other code puts the colors in.
;
;     loop                                ratio of the width     from EXTBL, bits for each pixel
;     ONE                         no change              1
;     Double, QUAD, Eight                 2, 4, 8                2, 4, 8
;     SIXTEEN, THRTWO                     16, 32                 16, 32
;     ONE_5, TRIPLE, SIX                  3/2, 3, 6
;     EIGHTS                              24, 40, 48 and so on
;     STRCH                          all other wider ones
;     THREE4, Half, QRTR, EIGHTH          3/4, 1/2, 1/4, 1/8
;     SHRINK                              all other smaller ones
;
; These loops are for a source with 1 bit for each pixel. For more bits, PIXSTR makes a row wider
; and PIXSHRNK less wide, with all ratios. If more than one pixel goes into one, the result is black
; if one of them is black, or it is the largest pixel value. SCALERTN changes the depth or the
; colors of pixels with a table that has the new pixel for each old one.
;
; TABLES. Some loops use a group of source bits as the index into a table, which has the bits of the
; result. Double uses 4 bits and TABLE2, QUAD 8 bits and TABLE4, and Eight 4 bits and TABLE8. ONE_5,
; TRIPLE and SIX each have different tables.
;
; RATIOS. SHRINK, STRCH, PIXSHRNK and PIXSTR get the smaller width divided by the larger one,
; as a fraction of 65536 in D4. For each pixel of the longer row they add it to a word. After a
; carry, the next pixel of the shorter row starts.
;
; PATTERNS. The table EXTBL1 selects a routine that expands a pattern of 8 by 8 dots: ONE1, DOUBLE1,
; QUAD1, EIGHT1, SXTN1 or THRTWO1. PSHARE, a part of PatExpand, calls it. The routine also
; puts in the 2 pixel values that it gets for a 1 and for a 0. With 1, 2 or 4 bits for each pixel, a
; row has a maximum of 32 bits, and the result is a small pattern of 16 long words. With 8 bits, a
; row has 8 bytes, and the result is a large pattern. If the left and the right half of each row are
; the same, it is a small one, because the loops for a small pattern are faster.
;
; The tables EXTBL and EXTBL1 also have a routine for 16 and 32 bits. Color QuickDraw of this ROM
; has a maximum of 8 bits for each pixel, but SETUPSTRETCH uses SIXTEEN and THRTWO for the width.
;
; FAULTS. StretchBits, OneBitProc, INITONE_Stretch, THRTWO, EIGHTS and SHRINK have faults.

;---------------------------------------------------------------------------------------------------
; StretchBits                                                                               $021E68
;
; Transfers a rectangle of pixels, and changes its size, depth and colors if necessary. It is the
; base of CopyBits, of the text and of most shapes. The source can also be a pattern. Three regions
; and a mask can clip the transfer.
;
; It makes the frame that it shares with BitBlt and RgnBlt. If size, depth and color table are the
; same and there is no mask, or for a pattern, one of these two does the work: BitBlt if the clip
; area is a rectangle, and RgnBlt if not.
;
; If not, the routine does the transfer row by row. Each step has its own buffer on the stack, and a
; step that is not necessary has no buffer:
;
;     source     -> qfSrcBuf    a source row, moved to a long word boundary. More rows go into it if
;     the image becomes less high
;     qfSrcBuf   -> qfDstBuf    qfRatioCase: the width of the destination, with the source depth
;     qfDstBuf   -> qfScaleBuf  qfScaleCase: the depth and the pixel values of the destination
;     qfScaleBuf -> bitmap      qfModeCase: the loop for the mode, through the mask of the regions,
;     one time or more
;
; If rows or pixels must go together, the result has the largest pixel value. With 1 bit, this is an
; OR: a thin black line stays, but a thin white line can go away.
;
; A source with 1 bit and the usual black and white has no table: EXTBL makes pixels of all ones and
; all zeros from it. Then the loops for the modes 0 to 7 put the 2 colors of the port in. For an
; arithmetic mode, StretchBits does it before the loop.
;
; The first part ends at the choice of the depth loop. OneBitProc is a search routine for it. The
; code continues after it at SRCONE_Stretch and BUFFERS_Stretch, and after INITONE_Stretch at
; BRECT_Stretch, with the loop for the rows.
;
; There is a fault if a source of 1 bit becomes wider by a multiple of 8, but not by 8, 16 or 32.
; The loop EIGHTS goes to DONE_Stretch in place of its caller. Thus StretchBits draws nothing. Apple
; corrected this in 1988 (Stretch.a:7394).
;
; There is a fault with a very wide destination. The sizes of qfDstBuf and qfScaleBuf come from
; shifts of words. Above 65536 bits, for example more than 8192 pixels with 8 bits, a buffer is too
; small, and the right part is incorrect. If XorSlab makes an empty mask, no pixel changes.
;
; There is a fault with the mode transparent and a source with colors, if a row goes through the
; buffers. A program gives the color that must stay out as the background color of the port. But the
; routine also puts this color into the source. With 8 bits, a black foreground and the background
; pixel 2, pixel 5 becomes 7, and pixel 0 stays out. BitBlt and RgnBlt do not change the source.
;
; If the stack has not sufficient space for the buffers, the routine draws nothing and gives no
; error.
;
; PROCEDURE StretchBits(srcBits, maskBits, dstBits: BitMap; srcRect, maskRect, dstRect: Rect; mode:
; INTEGER; pat: Pattern; rgnA, rgnB, rgnC: RgnHandle; multColor: INTEGER)
;
; In:    $2C(SP).L  address of the source BitMap or PixMap
;        $28(SP).L  address of the BitMap of the mask, or 0. A mask that has more than 1 bit for
;                   each pixel has no effect
;        $24(SP).L  address of the destination BitMap or PixMap
;        $20(SP).L  address of the source rectangle
;        $1C(SP).L  address of the rectangle in the mask. It must have the height of the source
;                   rectangle
;        $18(SP).L  address of the destination rectangle
;        $16(SP).W  the transfer mode
;        $12(SP).L  address of the pattern, or of the handle of a PixPat in a color port
;        $E(SP).L   first clip region
;        $A(SP).L   second clip region
;        6(SP).L    third clip region
;        4(SP).B    not 0 = the source has colors: text in a color font
;        A5.L       address of the pointer to the QuickDraw globals
; Out:   HiliteMode  bit 7 is set: no highlight for the next call
; Uses:  A0
; Map:   STRETCHBITS
; Apple: QuickDraw/Stretch.a:388-2129. Later: it also dithers, and has more loops
;---------------------------------------------------------------------------------------------------
StretchBits:
        LINK.W    A6,#-$25E                     ; the frame. RgnBlt and BitBlt use its last $3C bytes
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-qfSaveSP(A6)              ; the buffers go below, with different sizes
        MOVE.L    A5,-qfSaveA5(A6)
        CLR.L     -qfDstMaskBuf(A6)             ; no mask for the source yet
        ; A stack address that is a multiple of 4 makes the long words of the buffers fast.
        MOVE.L    SP,D1
        BTST      #1,D1                         ; SP is always even
        BEQ.S     StretchBits.aligned
        CLR.W     -(SP)
        ; Make a PixMap from each of the two bitmaps. For a BitMap with the address of the main
        ; screen, BITSTOPIX gives the PixMap of TheGDevice. The source can be on a different screen,
        ; thus SrcDevice is the device for it.
StretchBits.aligned:
        MOVE.L    TheGDevice,-(SP)
        MOVE.L    SrcDevice,TheGDevice
        MOVEA.L   qfSrcBits(A6),A1
        TST.W     rowBytes(A1)
        SMI       -qfPixSrc(A6)                 ; -1: a PixMap
        LEA       -qfSrcPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        MOVE.L    (SP)+,TheGDevice
        MOVEA.L   qfDstBits(A6),A1
        LEA       -qfDstPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        MOVE.L    D1,-qfBounds(A6)              ; top left corner of the bounds
        LEA       SHFTTBL(PC),A0
        MOVE.W    pixelSize-qfSrcPix(A6),D0
        MOVEQ     #0,D3                         ; the depth, 1 to 32, becomes a shift, 0 to 5
        MOVE.B    0(A0,D0.W),D3
        MOVE.W    D3,-qfSrcShift(A6)            ; D3 = the depth of the source
        SNE       D0                            ; -1: more than 1 bit
        AND.B     D0,-qfPixSrc(A6)              ; now -1 only for a PixMap with colors
        MOVE.W    pixelSize-qfDstPix(A6),D0
        MOVEQ     #0,D4
        MOVE.B    0(A0,D0.W),D4
        MOVE.W    D4,-qfDstShift(A6)            ; D4 = the depth of the destination
        MOVE.L    qfMaskBits(A6),D0
        BEQ.S     StretchBits.NOMASK            ; no mask
        MOVEA.L   D0,A1
        LEA       -qfMaskPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX
        CLR.W     -qfMaskShift(A6)              ; 1 bit
        MOVE.W    pixelSize-qfMaskPix(A6),D0
        CMPI.W    #1,D0
        BEQ.S     StretchBits.NOMASK
        CLR.L     qfMaskBits(A6)                ; a mask with more bits: ignore it
        ; The part of the destination that can show.
StretchBits.NOMASK:
        MOVE.L    qfDstRect(A6),-(SP)
        PEA       bounds-qfDstPix(A6)
        MOVEA.L   qfRgnA(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   qfRgnB(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   qfRgnC(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #5,-(SP)                      ; number of rectangles
        PEA       -qfMinRect(A6)
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BEQ.W     GOHOME_Stretch                ; no pixel can change
        MOVE.L    qfPat(A6),-qfLocPat(A6)
        MOVE.W    qfMode(A6),-qfLocMode(A6)
        TST.W     ([qfDstBits.W,A6,ZA0.W],4.W)  ; negative rowBytes: a PixMap
        SMI       -qfNewPat(A6)                 ; -1: the pattern is a PixPat
        MOVE.B    qfHasColors(A6),-qfMultiColor(A6)
        JSR       ([$1A10.W,ZA0,ZA0.W])         ; trap $AB04: ColorMap changes the mode and gives the 2 pixels
        ; qfInvert: bit 2 of an old mode inverts the source or the pattern. An arithmetic mode has
        ; no such bit.
        MOVEQ     #0,D7
        MOVE.W    -qfLocMode(A6),D2
        BTST      #5,D2                         ; an arithmetic mode or the highlight
        BNE.S     StretchBits.notnot
        BCLR      #2,D2
        BEQ.S     StretchBits.notnot
        NOT.L     D7                            ; -1: invert
StretchBits.notnot:
        MOVE.L    D7,-qfInvert(A6)
        CLR.W     -qfPatRow(A6)                 ; no large pattern
        BTST      #3,D2                         ; the bit for a pattern
        BEQ.S     StretchBits.NOTPAT
        JSR       ([$1A54.W,ZA0,ZA0.W])         ; trap $AB15: PatExpand makes the pattern with the depth of the destination
        ; Hide the cursor if it is in the rectangle and the destination is the screen of the current
        ; device.
StretchBits.NOTPAT:
        MOVEA.L   TheGDevice,A0                 ; find if the destination is on the screen
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0),D0                       ; the address of its pixels
        CMP.L     -qfDstPix(A6),D0
        SEQ       -qfOnScreen(A6)               ; -1: the destination is this screen
        BNE.S     StretchBits.NOTSCREEN
        PEA       -qfMinRect(A6)
        MOVE.L    -qfBounds(A6),-(SP)           ; from local to global coordinates
        JSR       ([$F54.W,ZA0,ZA0.W])          ; _ShieldCursor
        ; A4 = the source PixMap, A5 = the destination PixMap, A2 and A3 = their rectangles.
StretchBits.NOTSCREEN:
        LEA       -qfSrcPix(A6),A4
        MOVE.W    #$1FFF,D0                     ; rowBytes without the flag bits of a PixMap
        EXT.L     D0
        MOVE.W    rowBytes(A4),D1
        AND.L     D0,D1
        MOVE.L    D1,-qfSrcRow(A6)
        LEA       -qfMaskPix(A6),A0
        MOVE.W    rowBytes(A0),D1
        AND.L     D0,D1
        MOVE.L    D1,-qfMaskRow(A6)
        LEA       -qfDstPix(A6),A5
        MOVE.W    rowBytes(A5),D1
        AND.L     D0,D1
        MOVE.L    D1,-qfDstRow(A6)
        MOVEA.L   qfSrcRect(A6),A2
        MOVEA.L   qfDstRect(A6),A3
        MOVE.W    -qfLocMode(A6),D0
        ROR.W     #4,D0                         ; bit 3 to the carry
        BCS.S     StretchBits.NOTSTR            ; a pattern: no change of size
        MOVE.W    bottom(A2),D1
        SUB.W     (A2),D1
        SWAP      D1                            ; D1 = the size of the source, height in the high word
        MOVE.W    right(A2),D1
        SUB.W     left(A2),D1
        MOVE.W    D1,D0
        SUBQ.W    #1,D0
        MOVE.W    D0,-qfSrcWidth(A6)
        MOVE.W    bottom(A3),D0
        SUB.W     (A3),D0
        SWAP      D0                            ; D0 = the size of the destination
        MOVE.W    right(A3),D0
        SUB.W     left(A3),D0
        ; The fast routines are possible without a mask, if depth, size and color table are the
        ; same.
        TST.L     qfMaskBits(A6)
        BNE.S     StretchBits.stretch           ; a mask
        CMP.W     D3,D4
        BNE.S     StretchBits.stretch           ; different depths
        CMP.L     D0,D1
        BNE.S     StretchBits.stretch           ; different sizes
        MOVEA.L   pmTable-qfSrcPix(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0),D2                       ; ctSeed of the source
        MOVEA.L   pmTable-qfDstPix(A6),A0
        MOVEA.L   (A0),A0
        CMP.L     (A0),D2                       ; ctSeed of the destination
        BEQ.S     StretchBits.NOTSTR
        BNE.S     StretchBits.stretch
StretchBits.NOTSTR:
        MOVEQ     #$A,D0                        ; the size of a region that is a rectangle
        MOVEA.L   qfRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D0
        BNE.S     StretchBits.XRGNBLT           ; A is not
        MOVEA.L   qfRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D0
        BNE.S     StretchBits.XRGNBLT           ; C is not
        MOVEA.L   qfRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D0
        BEQ.S     StretchBits.XBITBLT           ; all 3 are rectangles
        ; Only the second region is not a rectangle, but its part in qfMinRect can be one.
        MOVE.L    qfRgnB(A6),-(SP)
        PEA       -qfMinRect(A6)
        JSR       ([$1AA4.W,ZA0,ZA0.W])         ; trap $AB29: TrimRect
        BLT.W     DONE_Stretch                  ; empty: no pixel can change
        BGT.S     StretchBits.XRGNBLT           ; no rectangle
StretchBits.XBITBLT:
        JSR       ([$1A00.W,ZA0,ZA0.W])         ; trap $AB00: BitBlt
        BRA.W     DONE_Stretch
StretchBits.XRGNBLT:
        JSR       ([$1A7C.W,ZA0,ZA0.W])         ; trap $AB1F: RgnBlt
        BRA.W     DONE_Stretch
        ; The slow way. SETUPSTRETCH selects the loop for the width.
StretchBits.stretch:
        MOVEM.L   D3-D4,-(SP)
        MOVE.L    D0,-qfDstSize(A6)
        MOVE.L    D1,-qfSrcSize(A6)
        JSR       ([$1A90.W,ZA0,ZA0.W])         ; trap $AB24: SETUPSTRETCH
        MOVE.L    A0,-qfRatioCase(A6)
        MOVE.W    D0,-qfRatio(A6)
        MOVEM.L   (SP)+,D3-D4
        ; Each buffer takes long words from qfStackFree, and about 1 KB stays free. If the space is
        ; not sufficient, draw nothing.
        MOVEA.L   OSTable+4*$65,A0              ; _StackSpace ($A065)
        JSR       (A0)
        SUBI.L    #$400,D0
        BMI.W     DONE_Stretch
        LSR.L     #2,D0                         ; bytes to long words
        MOVE.L    D0,-qfStackFree(A6)
        ; Select how the depth changes: with EXTBL, not at all, or with a table.
        MOVEA.L   pmTable-qfSrcPix(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0),D0                       ; ctSeed of the source
        CLR.L     -qfScaleCase(A6)              ; no change of the depth
        TST.W     D3
        BNE.S     StretchBits.checkSeed         ; the source has more than 1 bit
        MOVEQ     #1,D1                         ; 1 = the seed of the table with white and black
        CMP.L     D0,D1
        BEQ.W     SRCONE_Stretch
StretchBits.checkSeed:
        MOVEA.L   pmTable-qfDstPix(A6),A0
        MOVEA.L   (A0),A0
        CMP.L     (A0),D0                       ; ctSeed of the destination
        BNE.S     StretchBits.DOXLATE
        CMP.W     D3,D4
        BEQ.W     BUFFERS_Stretch               ; the same colors and depth: only the size changes
        ; MAKESCALETBL makes a table on the stack: a word for each pixel value of the source, with
        ; the pixel value for the destination.
StretchBits.DOXLATE:
        MOVE.W    pixelSize-qfSrcPix(A6),D1     ; the stack space for the table of colors
        SUBQ.W    #1,D1
        MOVEQ     #1,D0
        LSL.W     D1,D0                         ; the words of the table / 2 = its long words
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        MOVEQ     #0,D7                         ; no search routine
        CMPI.W    #1,pixelSize-qfDstPix(A6)
        BNE.S     StretchBits.PROCOK            ; more than 1 bit
        MOVEA.L   qfDstBits(A6),A1
        TST.W     rowBytes(A1)
        BMI.S     StretchBits.PROCOK            ; a PixMap of 1 bit
        MOVEQ     #1,D7                         ; D7 = 1: a BitMap. Black or white, from the average of the 3 parts of a color
        PEA       OneBitProc(PC)
        JSR       ([$16E8.W,ZA0,ZA0.W])         ; _AddSearch
StretchBits.PROCOK:
        MOVEA.L   -qfSaveA5(A6),A5              ; the QuickDraw globals, for MAKESCALETBL
        MOVE.L    A4,-(SP)
        MOVE.W    #$20,-(SP)                    ; as a mode with bit 5: pixels without an entry in the color table get the colors from the foreground to the background
        JSR       ([$1A38.W,ZA0,ZA0.W])         ; trap $AB0E: MAKESCALETBL
        MOVE.L    SP,-qfScaleTbl(A6)            ; the table stays on the stack
        LEA       -qfDstPix(A6),A5              ; A5 = the destination PixMap
        TST.W     D7
        BEQ.S     StretchBits.NOPROC
        PEA       OneBitProc(PC)
        JSR       ([$1730.W,ZA0,ZA0.W])         ; _DelSearch
StretchBits.NOPROC:
        LEA       SCALERTN(PC),A0               ; it reads the new value of each pixel from the table
        MOVE.L    A0,-qfScaleCase(A6)
        BRA.S     BUFFERS_Stretch

;---------------------------------------------------------------------------------------------------
; OneBitProc                                                                                $022140
;
; A search routine for the Color Manager. StretchBits installs it if it makes a table for a
; destination that is a BitMap of 1 bit. It gives white for a light color and black for a dark one.
;
; SRCONE_Stretch and BUFFERS_Stretch, the next parts of StretchBits, come after it.
;
; FUNCTION OneBitProc(VAR color: RGBColor; VAR position: LONGINT): BOOLEAN
;
; In:    8(SP).L  address of the color
;        4(SP).L  address for the pixel value
; Out:   position  0 = white, 1 = black
;        $C(SP).B  TRUE: the Color Manager does not search
; Uses:  D0, D1, A0, A1
; Name:  Apple, Stretch.a:2143
; Apple: QuickDraw/Stretch.a:2143-2177. Later: it uses the luminance, not the average
;---------------------------------------------------------------------------------------------------
OneBitProc:
        ST        $C(SP)                        ; TRUE
        MOVEA.L   4(SP),A1
        CLR.L     (A1)                          ; white
        MOVEA.L   8(SP),A0                      ; the color
        MOVEQ     #0,D0
        MOVE.W    (A0)+,D0
        MOVEQ     #0,D1
        MOVE.W    (A0)+,D1
        ADD.L     D1,D0
        MOVE.W    (A0)+,D1
        ADD.L     D1,D0
        DIVU.W    #3,D0                         ; the average of red, green and blue
        BMI.S     OneBitProc.RESOK              ; $8000 or more
        ADDQ.L    #1,(A1)                       ; black
OneBitProc.RESOK:
        RTD       #8                            ; a light color
SRCONE_Stretch:
        ; StretchBits continues, for a source of 1 bit with the usual black and white. The routine
        ; of EXTBL for this depth repeats each bit as many times as a pixel has bits.
        LEA       EXTBL(PC),A0
        ADDA.W    0(A0,D4.W*2),A0               ; an offset for each depth
        MOVE.L    A0,-qfScaleCase(A6)
BUFFERS_Stretch:
        ; The buffer for a source row, with one long word more, because the routines read and write
        ; whole long words.
        MOVEQ     #0,D0
        MOVE.W    h-qfSrcSize(A6),D0
        LSL.W     D3,D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0                         ; bits to long words, minus 1
        MOVE.W    D0,-qfSrcLongs(A6)
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        CLR.L     -(SP)
OneBitProc.CLRSRC:
        CLR.L     -(SP)
        DBF       D0,OneBitProc.CLRSRC
        MOVE.L    SP,-qfSrcBuf(A6)              ; if a step is not necessary, its buffer is the one before it
        MOVE.L    SP,-qfDstBuf(A6)
        MOVE.L    SP,-qfScaleBuf(A6)
        ; The buffer for the new width.
        MOVEQ     #0,D0
        MOVE.W    h-qfDstSize(A6),D0
        CMP.W     h-qfSrcSize(A6),D0
        BEQ.S     OneBitProc.NOHSTRETCH         ; the same width
        LSL.W     D3,D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-qfDstLongs(A6)
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        CLR.L     -(SP)
OneBitProc.CLRDST:
        CLR.L     -(SP)
        DBF       D0,OneBitProc.CLRDST
        MOVE.L    SP,-qfDstBuf(A6)
        MOVE.L    SP,-qfScaleBuf(A6)
OneBitProc.NOHSTRETCH:
        CLR.L     -qfMaskDstSize(A6)            ; no mask
        CLR.L     -qfMaskSrcSize(A6)
        MOVE.L    qfMaskBits(A6),D0
        BEQ.W     OneBitProc.NODST
        ; The same 2 buffers for a mask, with 1 bit for each pixel.
        MOVEA.L   qfMaskRect(A6),A0
        MOVE.W    bottom(A0),D1
        SUB.W     (A0),D1
        SWAP      D1                            ; D1 = the size of the rectangle in the mask
        MOVE.W    right(A0),D1
        SUB.W     left(A0),D1
        MOVE.W    bottom(A3),D0
        SUB.W     (A3),D0
        SWAP      D0                            ; D0 = the size of the destination
        MOVE.W    right(A3),D0
        SUB.W     left(A3),D0
        MOVEM.L   D3-D4,-(SP)
        MOVE.L    D0,-qfMaskDstSize(A6)
        MOVE.L    D1,-qfMaskSrcSize(A6)
        JSR       ([$1A90.W,ZA0,ZA0.W])         ; trap $AB24: SETUPSTRETCH. D3 is the depth of the source, not of the mask. The loops for deeper pixels are also good for 1 bit
        MOVE.L    A0,-qfMaskCase(A6)
        MOVE.W    D0,-qfMaskRatio(A6)
        MOVEM.L   (SP)+,D3-D4
        MOVEQ     #0,D0
        MOVE.W    h-qfMaskSrcSize(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-qfMaskSrcLongs(A6)
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        CLR.L     -(SP)
OneBitProc.CLRMSK1:
        CLR.L     -(SP)
        DBF       D0,OneBitProc.CLRMSK1
        MOVE.L    SP,-qfMaskSrcBuf(A6)
        MOVE.L    SP,-qfDstMaskBuf(A6)
        MOVEQ     #0,D0
        MOVE.W    h-qfMaskDstSize(A6),D0
        CMP.W     h-qfMaskSrcSize(A6),D0
        BEQ.S     OneBitProc.NODST              ; the same width
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-qfMaskDstLongs(A6)
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        CLR.L     -(SP)
OneBitProc.CLRMSK2:
        CLR.L     -(SP)
        DBF       D0,OneBitProc.CLRMSK2
        MOVE.L    SP,-qfDstMaskBuf(A6)
        ; The buffer for the new depth.
OneBitProc.NODST:
        TST.L     -qfScaleCase(A6)
        BEQ.S     OneBitProc.NOSCALE            ; no change of the depth
        MOVEQ     #0,D0
        MOVE.W    h-qfDstSize(A6),D0
        SUBQ.W    #1,D0
        LSL.W     D4,D0                         ; pixels to bits
        LSR.W     #5,D0
        MOVE.W    D0,-qfScaleLongs(A6)
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        CLR.L     -(SP)
        CLR.L     -(SP)
OneBitProc.CLRCHNK:
        CLR.L     -(SP)                         ; clear the buffer
        DBF       D0,OneBitProc.CLRCHNK
        MOVE.L    SP,-qfScaleBuf(A6)
        ; qfBufLeft = the pixel at the start of the long word that has the left edge of the
        ; destination rectangle. The mask of the regions starts there.
OneBitProc.NOSCALE:
        MOVEA.L   qfDstRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A5),D1
        LSL.L     D4,D1                         ; pixels to bits
        ANDI.W    #$FFE0,D1                     ; 32 bits are a long word
        ASR.L     D4,D1                         ; and back
        ADD.W     bounds+left(A5),D1
        MOVE.W    D1,-qfBufLeft(A6)
        ; Make the mask for one row, all zeros. It has the depth of the destination. qfBufSize
        ; counts pixels for an arithmetic mode, and long words for the others. It is 1 or 2 more
        ; than necessary, and with a depth of 2 or more also too large. The loops for modes 0 to 7
        ; go to the end of the mask, where it is 0, and write what they read there. Apple corrected
        ; this in 1987 (Stretch.a:298).
        MOVEQ     #0,D0
        MOVE.W    right-qfMinRect(A6),D0
        SUB.W     D1,D0
        MOVE.W    D0,-qfBufSize(A6)
        LSR.W     #5,D0                         ; 32 pixels for each long word of 1 bit
        ADDQ.W    #1,D0
        LSL.W     D4,D0                         ; * the depth
        BTST      #5,1-qfLocMode(A6)
        BNE.S     OneBitProc.rgnSpace           ; an arithmetic mode
        MOVE.W    D0,-qfBufSize(A6)
OneBitProc.rgnSpace:
        SUB.L     D0,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        CLR.L     -(SP)
        CLR.L     -(SP)
OneBitProc.CLRMASK:
        CLR.L     -(SP)
        DBF       D0,OneBitProc.CLRMASK
        MOVE.L    SP,-qfRgnBuf(A6)
        ; The state records of the 3 regions first get the values of a rectangle: no row has a
        ; change.
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,nextV-qfStateA(A6)         ; the next change is never
        MOVE.W    D0,nextV-qfStateB(A6)
        MOVE.W    D0,nextV-qfStateC(A6)
        NEG.W     D0
        MOVE.W    D0,thisV-qfStateA(A6)         ; the last change was before all rows
        MOVE.W    D0,thisV-qfStateB(A6)
        MOVE.W    D0,thisV-qfStateC(A6)
        ; Prepare each region that is not a rectangle. D5 = the flags of these regions.
        MOVEQ     #$A,D7                        ; the size of a region that is a rectangle
        CLR.W     D5
        MOVEA.L   qfRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     OneBitProc.ARECT
        ADDQ.W    #2,D5
        LEA       -qfStateA(A6),A1
        BSR.S     INITONE_Stretch
OneBitProc.ARECT:
        MOVEA.L   qfRgnB(A6),A0                 ; the second region
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     OneBitProc.BRECT
        ADDQ.W    #4,D5
        LEA       -qfStateB(A6),A1
        BSR.S     INITONE_Stretch
OneBitProc.BRECT:
        MOVEA.L   qfRgnC(A6),A0                 ; the third region
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     BRECT_Stretch
        ADDQ.W    #8,D5
        LEA       -qfStateC(A6),A1
        PEA       BRECT_Stretch(PC)             ; the return address for INITONE_Stretch, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_Stretch                                                                           $022344
;
; Prepares the playback of one region that is not a rectangle. A local routine of StretchBits. It
; first makes sure that the stack has space for the buffer. For the third region, StretchBits pushes
; the address BRECT_Stretch and falls into it.
;
; The second half of StretchBits comes after it, with the loop for the rows.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of StretchBits
; Out:   SP    lower: the scan line buffer of the region stays on the stack
; Uses:  D0-D3, A0
; Name:  Apple, Stretch.m.a:308 (INITONE)
; Apple: QuickDraw/Classic/Stretch.m.a:308-311, without the check of the stack
;---------------------------------------------------------------------------------------------------
INITONE_Stretch:
        MOVE.W    left-qfMinRect(A6),D0
        MOVE.W    right-qfMinRect(A6),D1
        MOVE.W    -qfBufLeft(A6),D2
        MOVEQ     #0,D3
        MOVE.W    D1,D3
        SUB.W     D2,D3
        LSR.W     #5,D3                         ; long words for a row of 1 bit, minus 1. No minus 1 if the width is a multiple of 32
        SUB.L     D3,-qfStackFree(A6)
        BMI.W     DONE_Stretch
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to StretchBits
BRECT_Stretch:
        ; If the 3 regions are rectangles, the mask is the same for all rows: ones from the left to
        ; the right of qfMinRect.
        MOVE.W    D5,-qfRectFlag(A6)
        BNE.S     INITONE_Stretch.notRect
        MOVE.W    D4,D0
        MOVEA.L   -qfRgnBuf(A6),A0
        TST.L     qfMaskBits(A6)
        BEQ.S     INITONE_Stretch.rectMask      ; no mask for the source
        ; With a mask for the source, the mask routine combines the 2 for each row, with 1 bit for
        ; each pixel. The ones for the rectangle go into the buffer of state record A. This call
        ; only makes that buffer: A0 is not a region.
        LEA       -qfStateA(A6),A1
        BSR.S     INITONE_Stretch
        MOVEQ     #0,D0                         ; 1 bit for each pixel
        MOVEA.L   scanBuf-qfStateA(A6),A0
INITONE_Stretch.rectMask:
        MOVE.W    left-qfMinRect(A6),D3
        SUB.W     -qfBufLeft(A6),D3
        MOVE.W    right-qfMinRect(A6),D4
        SUB.W     -qfBufLeft(A6),D4
        JSR       ([$1AA8.W,ZA0,ZA0.W])         ; trap $AB2A: XorSlab. The mask was 0, thus it sets the bits
        BRA.S     INITONE_Stretch.seek
        ; If only one region is not a rectangle, the depth is 1 and there is no mask for the source,
        ; the buffer of the region is the mask. Thus SeekRgn writes directly into it.
INITONE_Stretch.notRect:
        MOVE.L    -qfRgnBuf(A6),D7
        TST.W     D4
        BNE.S     INITONE_Stretch.seek
        TST.L     qfMaskBits(A6)
        BNE.S     INITONE_Stretch.seek
        CMPI.W    #2,D5
        BNE.S     INITONE_Stretch.checkB        ; not only region A
        MOVE.L    D7,scanBuf-qfStateA(A6)
        BRA.S     INITONE_Stretch.seek
INITONE_Stretch.checkB:
        CMPI.W    #4,D5
        BNE.S     INITONE_Stretch.checkC        ; not only region B
        MOVE.L    D7,scanBuf-qfStateB(A6)
        BRA.S     INITONE_Stretch.seek
INITONE_Stretch.checkC:
        CMPI.W    #8,D5
        BNE.S     INITONE_Stretch.seek          ; not only region C
        MOVE.L    D7,scanBuf-qfStateC(A6)
INITONE_Stretch.seek:
        MOVE.W    -qfDstShift(A6),-(SP)
        JSR       ([$1A34.W,ZA0,ZA0.W])         ; trap $AB0D: GETSEEK puts the routine for the mask into qfSeekMask
        ; Select the loop for the mode, 0 to 12. An arithmetic mode is $20 to $27, and $32 is the
        ; highlight.
        MOVE.W    -qfLocMode(A6),D0
        BTST      #5,D0
        BEQ.S     INITONE_Stretch.notArithMode
        CMPI.W    #$40,D0
        BGT.W     DONE_Stretch                  ; this mode does not exist
        BTST      #3,D0
        BNE.W     DONE_Stretch                  ; a pattern: RgnBlt and BitBlt do these
        ANDI.W    #$17,D0
        BCLR      #4,D0                         ; bit 4 is only in the highlight
        BEQ.S     INITONE_Stretch.notHilite
        SUBQ.W    #2,D0
        BNE.W     DONE_Stretch                  ; $30, $31 and $33 to $37 do not exist
        ADDQ.W    #8,D0                         ; the highlight is number 12
INITONE_Stretch.notHilite:
        ADDQ.W    #4,D0                         ; $20 is number 4
        BRA.S     INITONE_Stretch.setupJump
INITONE_Stretch.notArithMode:
        MOVE.L    -qfInvert(A6),D7
        BCLR      #2,D0                         ; qfInvert has the function of this bit
        CMPI.W    #7,D0
        BGT.W     DONE_Stretch                  ; this mode does not exist
        ; The address of the loop comes from the trap table: traps $AB73 to $AB7F. Thus a patch can
        ; replace a loop.
INITONE_Stretch.setupJump:
        LEA       $1BCC,A0                      ; trap $AB73: STMASK0
        MOVE.L    0(A0,D0.W*4),-qfModeCase(A6)  ; 4 bytes for each entry
        TST.L     qfMaskBits(A6)
        BEQ.S     INITONE_Stretch.NOMASK1
        ; Calculate the address of the first mask row, and the offset of its first bit.
        MOVE.W    -qfMaskShift(A6),D3
        LEA       -qfMaskPix(A6),A2
        MOVE.L    -qfMaskRow(A6),D2
        MOVEA.L   qfMaskRect(A6),A0             ; the rectangle in the mask
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A2),D1
        EXT.L     D1
        MOVEQ     #$1F,D5
        AND.L     D1,D5
        MOVE.L    D5,-qfSrcMaskBit(A6)          ; the bit in its long word
        MOVE.W    (A0),D0
        SUB.W     bounds(A2),D0
        MULU.W    D2,D0
        ADD.L     (A2),D0
        SUB.L     D5,D1
        ASR.L     #3,D1
        ADD.L     D1,D0                         ; the address of that long word
        MOVE.L    D0,-qfMaskAddr(A6)
        ; The same for the source. qfSrcScans ends the reads after as many rows as the bitmap has.
        ; There is a fault: the count does not subtract the rows above the source rectangle. If the
        ; rectangle starts below the first row and goes below the last one, the routine also reads
        ; rows after the bitmap. If it starts above the bitmap, the number of its row is negative.
        ; MULU makes a large incorrect address from it, and the routine reads there. The same
        ; occurs for the mask.
INITONE_Stretch.NOMASK1:
        MOVE.W    -qfSrcShift(A6),D3
        LEA       -qfSrcPix(A6),A2
        MOVE.L    -qfSrcRow(A6),D2
        MOVE.W    bounds+bottom(A2),D1
        SUB.W     bounds(A2),D1                 ; rows from the top of the bitmap, not from the top of the rectangle
        MOVE.W    D1,-qfSrcScans(A6)
        MOVEA.L   qfSrcRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A2),D1
        EXT.L     D1
        LSL.L     D3,D1                         ; pixels to bits
        MOVEQ     #$1F,D5
        AND.L     D1,D5
        MOVE.L    D5,-qfSrcAlign(A6)            ; the bit in its long word
        MOVE.W    (A0),D0
        SUB.W     bounds(A2),D0
        MULU.W    D2,D0
        ADD.L     (A2),D0
        SUB.L     D5,D1
        ASR.L     #3,D1
        ADD.L     D1,D0
        MOVE.L    D0,-qfSrcAddr(A6)             ; the address of that long word
        ; The same for the destination. The first row is the top of qfMinRect. The horizontal
        ; position is the left edge of the destination rectangle, because the buffers start there.
        MOVE.W    -qfDstShift(A6),D4
        MOVE.L    -qfDstRow(A6),D2
        MOVEA.L   qfDstRect(A6),A0
        MOVE.W    (A0),-qfVert(A6)              ; but the count of the rows starts at the top of the rectangle
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A5),D1
        EXT.L     D1
        LSL.L     D4,D1                         ; pixels to bits
        MOVEQ     #$1F,D6
        AND.L     D1,D6
        NEG.L     D6                            ; negative: the pixel is to the right of the start of the long word
        MOVE.L    D6,-qfDstAlign(A6)
        MOVE.L    D6,D0
        ASR.L     D4,D0
        MOVE.L    D0,-qfMaskAlign(A6)           ; the same in pixels, for a mask of 1 bit
        MOVE.W    -qfMinRect(A6),D0
        SUB.W     bounds(A5),D0
        MULU.W    D2,D0
        ADD.L     (A5),D0
        ASR.L     #5,D1                         ; bits to long words
        LSL.L     #2,D1                         ; and to bytes
        ADD.L     D1,D0
        MOVE.L    D0,-qfDstAddr(A6)
        ; The vertical ratio starts at minus half of the source height. Each source row adds the
        ; destination height. Each destination row subtracts the source height.
        MOVE.W    -qfSrcSize(A6),D0
        LSR.W     #1,D0
        NEG.W     D0
        MOVE.W    D0,-qfVError(A6)
        ; The loop for the source rows. Copy a row into the buffer, moved to a long word boundary.
INITONE_Stretch.NEXTSRC:
        TST.W     -qfSrcScans(A6)
        BLE.W     DONE_Stretch                  ; the end of the bitmap
        MOVEA.L   -qfSrcAddr(A6),A0
        MOVEA.L   -qfSrcBuf(A6),A1
        MOVE.W    -qfSrcLongs(A6),D1
        MOVE.L    -qfSrcAlign(A6),D5
INITONE_Stretch.srcLong:
        BFEXTU    (A0){D5:32},D0                ; 32 bits from any bit offset
        ADDQ.W    #4,A0
        MOVE.L    D0,(A1)+
        DBF       D1,INITONE_Stretch.srcLong
        TST.L     qfMaskBits(A6)
        BEQ.S     INITONE_Stretch.srcRead
        MOVEA.L   -qfMaskAddr(A6),A0            ; the same for a mask row
        MOVEA.L   -qfMaskSrcBuf(A6),A1
        MOVE.W    -qfMaskSrcLongs(A6),D1
        MOVE.L    -qfSrcMaskBit(A6),D3
INITONE_Stretch.maskLong:
        BFEXTU    (A0){D3:32},D0
        ADDQ.W    #4,A0
        MOVE.L    D0,(A1)+
        DBF       D1,INITONE_Stretch.maskLong
        MOVE.L    -qfMaskRow(A6),D0
        ADD.L     D0,-qfMaskAddr(A6)
INITONE_Stretch.srcRead:
        MOVE.L    -qfSrcRow(A6),D2
        ADD.L     D2,-qfSrcAddr(A6)             ; the next row
        SUBQ.W    #1,-qfSrcScans(A6)
        MOVE.W    -qfDstSize(A6),D0
        ADD.W     D0,-qfVError(A6)
        BGT.W     INITONE_Stretch.checkTop      ; the row is good for a destination row
        TST.W     -qfSrcShift(A6)
        BEQ.W     INITONE_Stretch.merge1        ; 1 bit for each pixel
        ; The image becomes less high: put the next source rows into the same buffer. With more than
        ; 1 bit for each pixel, the larger pixel value stays. The values are numbers of colors, thus
        ; the result is only good if the dark colors have the large numbers.
INITONE_Stretch.mergeDeep:
        TST.W     -qfSrcScans(A6)
        ; If this occurs after a merged row, D6 and D7 do not get their values back. In the modes
        ; 0 to 7 the last row is incorrect. It needs a source rectangle with more rows than its
        ; bitmap.
        BLE.W     INITONE_Stretch.checkTop      ; the end of the bitmap
        MOVEA.L   -qfSrcAddr(A6),A0
        MOVEA.L   -qfSrcBuf(A6),A1
        MOVE.W    -qfSrcLongs(A6),D6
        MOVE.W    pixelSize-qfSrcPix(A6),D3
        MOVEQ     #0,D4                         ; D4 = the bit offset of the pixel
INITONE_Stretch.deepLong:
        BFEXTU    (A0){D5:32},D0                ; D0 = 32 bits of the new row, D1 = the buffer
        MOVE.L    (A1),D1
INITONE_Stretch.deepPixel:
        BFEXTU    D0{D4:D3},D2
        BFEXTU    D1{D4:D3},D7
        CMP.L     D7,D2
        BLE.S     INITONE_Stretch.keepPixel     ; the pixel in the buffer is larger or the same
        BFINS     D2,D1{D4:D3}                  ; take the new pixel
INITONE_Stretch.keepPixel:
        ADD.W     D3,D4
        ANDI.W    #$1F,D4
        BNE.S     INITONE_Stretch.deepPixel     ; more pixels in this long word
        ADDQ.W    #4,A0
        MOVE.L    D1,(A1)+
        DBF       D6,INITONE_Stretch.deepLong
        TST.L     qfMaskBits(A6)
        BEQ.S     INITONE_Stretch.deepNext
        MOVEA.L   -qfMaskAddr(A6),A0
        MOVEA.L   -qfMaskSrcBuf(A6),A1
        MOVE.W    -qfMaskSrcLongs(A6),D1
        MOVE.L    -qfSrcMaskBit(A6),D2
INITONE_Stretch.deepMask:
        BFEXTU    (A0){D2:32},D0
        ADDQ.W    #4,A0
        OR.L      D0,(A1)+                      ; masks go together with OR
        DBF       D1,INITONE_Stretch.deepMask
        MOVE.L    -qfMaskRow(A6),D0
        ADD.L     D0,-qfMaskAddr(A6)
INITONE_Stretch.deepNext:
        MOVE.L    -qfSrcRow(A6),D0
        ADD.L     D0,-qfSrcAddr(A6)
        SUBQ.W    #1,-qfSrcScans(A6)
        MOVE.W    -qfDstSize(A6),D0
        ADD.W     D0,-qfVError(A6)
        BLE.S     INITONE_Stretch.mergeDeep     ; still not sufficient for a destination row
        MOVE.L    -qfSrcAlign(A6),D5            ; give the registers of the loops their values back
        MOVE.L    -qfDstAlign(A6),D6
        MOVE.L    -qfInvert(A6),D7
        BRA.S     INITONE_Stretch.checkTop
INITONE_Stretch.merge1:
        TST.W     -qfSrcScans(A6)
        BLE.S     INITONE_Stretch.checkTop
        MOVEA.L   -qfSrcAddr(A6),A0
        MOVEA.L   -qfSrcBuf(A6),A1
        MOVE.W    -qfSrcLongs(A6),D1
INITONE_Stretch.oneLong:
        BFEXTU    (A0){D5:32},D0
        ADDQ.W    #4,A0
        OR.L      D0,(A1)+                      ; OR: a black dot stays
        DBF       D1,INITONE_Stretch.oneLong
        TST.L     qfMaskBits(A6)
        BEQ.S     INITONE_Stretch.oneNext
        MOVEA.L   -qfMaskAddr(A6),A0
        MOVEA.L   -qfMaskSrcBuf(A6),A1
        MOVE.W    -qfMaskSrcLongs(A6),D1
        MOVE.L    -qfSrcMaskBit(A6),D3
INITONE_Stretch.oneMask:
        BFEXTU    (A0){D3:32},D0
        ADDQ.W    #4,A0
        OR.L      D0,(A1)+
        DBF       D1,INITONE_Stretch.oneMask
        MOVE.L    -qfMaskRow(A6),D0
        ADD.L     D0,-qfMaskAddr(A6)
INITONE_Stretch.oneNext:
        ADD.L     D2,-qfSrcAddr(A6)
        SUBQ.W    #1,-qfSrcScans(A6)
        MOVE.W    -qfDstSize(A6),D0
        ADD.W     D0,-qfVError(A6)
        BLE.S     INITONE_Stretch.merge1        ; still not sufficient for a destination row
        ; Ignore the destination rows above qfMinRect.
INITONE_Stretch.checkTop:
        MOVE.W    -qfVert(A6),D0
        CMP.W     -qfMinRect(A6),D0
        BGE.S     INITONE_Stretch.width         ; this row shows
        ADDQ.W    #1,-qfVert(A6)
        MOVE.W    -qfSrcSize(A6),D0
        SUB.W     D0,-qfVError(A6)
        BGE.S     INITONE_Stretch.checkTop      ; the same source row is also good for the next row
        BLT.W     INITONE_Stretch.NEXTSRC       ; read the next source row
        ; The row in the buffer goes to the width of the destination.
INITONE_Stretch.width:
        MOVE.W    h-qfDstSize(A6),D0
        CMP.W     h-qfSrcSize(A6),D0
        BEQ.S     INITONE_Stretch.SOK           ; the same width
        MOVE.W    -qfDstLongs(A6),D0
        MOVEA.L   -qfSrcBuf(A6),A0
        MOVEA.L   -qfDstBuf(A6),A1
        LEA       4(A1,D0.W*4),A2               ; A2 = the end of the buffer
        MOVE.W    -qfRatio(A6),D4
        MOVE.W    pixelSize-qfSrcPix(A6),D5
        MOVEA.L   -qfRatioCase(A6),A3
        MOVEQ     #0,D0                         ; the loops use D0.W as an index
        JSR       (A3)                          ; the loop from SETUPSTRETCH
        ; The same for the mask row.
INITONE_Stretch.SOK:
        MOVE.W    h-qfMaskDstSize(A6),D0
        CMP.W     h-qfMaskSrcSize(A6),D0
        BEQ.S     INITONE_Stretch.DSTOK
        MOVE.W    -qfMaskDstLongs(A6),D0
        MOVEA.L   -qfMaskSrcBuf(A6),A0
        MOVEA.L   -qfDstMaskBuf(A6),A1
        LEA       4(A1,D0.W*4),A2
        MOVE.W    -qfMaskRatio(A6),D4
        MOVEQ     #1,D5                         ; 1 bit for each pixel
        MOVEA.L   -qfMaskCase(A6),A3
        MOVEQ     #0,D0
        JSR       (A3)                          ; the loop from SETUPSTRETCH
        ; Then it goes to the depth and the colors of the destination.
INITONE_Stretch.DSTOK:
        MOVE.L    -qfScaleCase(A6),D1           ; now the change of the depth
        BEQ.S     INITONE_Stretch.NXTMASK       ; no change of the depth
        MOVE.W    pixelSize-qfSrcPix(A6),D3
        MOVE.W    pixelSize-qfDstPix(A6),D4
        MOVEA.L   -qfDstBuf(A6),A0
        MOVEA.L   -qfScaleBuf(A6),A1
        MOVE.W    -qfScaleLongs(A6),D0
        LEA       4(A1,D0.W*4),A2               ; A2 = the end of the buffer
        MOVEA.L   D1,A3
        MOVEA.L   -qfScaleTbl(A6),A4            ; A4 = the table for SCALERTN
        MOVEQ     #0,D0                         ; the loops use D0.W as an index
        JSR       (A3)                          ; SCALERTN or a routine of EXTBL
        ; An arithmetic mode needs pixel values, thus the 2 colors of the port go into the buffer
        ; now. The other loops do this with each row. A fault: a source with colors gets
        ; different pixels here, before the test for transparent.
INITONE_Stretch.NXTMASK:
        MOVE.L    -qfFColor(A6),D3
        MOVE.L    -qfBColor(A6),D4
        BTST      #5,1-qfLocMode(A6)
        BEQ.S     INITONE_Stretch.NXTMSK1       ; not an arithmetic mode
        MOVEQ     #0,D7
        MOVE.W    pixelSize-qfDstPix(A6),D7     ; D7 = bits for each pixel
        MOVEQ     #$20,D5
        DIVU.W    D7,D5                         ; D5 = pixels in a long word
        MOVE.L    D3,D0
        NOT.L     D0                            ; is the foreground all ones and the background all zeros?
        OR.L      D4,D0
        BEQ.S     INITONE_Stretch.skipColor     ; yes: no change
        MOVEA.L   -qfScaleBuf(A6),A3
        MOVE.W    -qfBufSize(A6),D2
INITONE_Stretch.colorLong:
        MOVE.L    (A3),D0
        AND.L     D3,D0                         ; the foreground for each 1
        NOT.L     (A3)
        AND.L     D4,(A3)                       ; the background for each 0
        OR.L      D0,(A3)+
        SUB.W     D5,D2                         ; qfBufSize counts pixels here
        BGE.S     INITONE_Stretch.colorLong
INITONE_Stretch.skipColor:
        MOVEA.L   -qfColorTable(A6),A5          ; A5 = the red word of color 0
        CMPI.W    #transparent,-qfLocMode(A6)
        BNE.S     INITONE_Stretch.NXTMSK1       ; not transparent
        BFEXTU    -qfTransColor(A6){0:D7},D0    ; transparent: A5 = the background pixel
        MOVEA.L   D0,A5
        ; The loop for the destination rows: transfer the buffer. STMASK0 tells what each register
        ; has.
INITONE_Stretch.NXTMSK1:
        MOVE.W    -qfVert(A6),D0                ; the next destination row
        CMP.W     -qfMinRect(A6),D0
        BLT.S     INITONE_Stretch.NODRAW        ; above qfMinRect
        JSR       ([-qfSeekMask.W,A6,ZA0.W])    ; makes the mask for this row
        MOVEA.L   -qfScaleBuf(A6),A3
        MOVEA.L   -qfDstAddr(A6),A4
        MOVEA.L   -qfRgnBuf(A6),A2
        MOVE.W    -qfBufSize(A6),D2
        MOVEA.L   -qfModeCase(A6),A0
        BTST      #5,1-qfLocMode(A6)            ; an arithmetic mode?
        BEQ.S     INITONE_Stretch.skipArith
        MOVE.L    -qfTransColor(A6),D4
        CMPI.W    #transparent,-qfLocMode(A6)
        BEQ.S     INITONE_Stretch.skipInvTbl
        MOVE.W    -qfInvSize(A6),D5
INITONE_Stretch.skipInvTbl:
        MOVEQ     #0,D3
        MOVE.L    -qfDstAlign(A6),D6
        SUB.L     D7,D6                         ; the loop adds a pixel first
INITONE_Stretch.skipArith:
        CMPA.L    -qfDstPix(A6),A4              ; is the row before the start of the bitmap?
        BCS.S     INITONE_Stretch.DSTNEG        ; the row starts before the bitmap
INITONE_Stretch.DOBLT:
        JMP       (A0)                          ; the loop goes to NEXTDST
NEXTDST:
        ; The loops for all modes come back here.
        MOVE.L    -qfDstRow(A6),D0              ; the next row of the bitmap
        ADD.L     D0,-qfDstAddr(A6)
INITONE_Stretch.NODRAW:
        ADDQ.W    #1,-qfVert(A6)                ; to the next row
        MOVE.W    -qfVert(A6),D0
        CMP.W     bottom-qfMinRect(A6),D0
        BEQ.S     DONE_Stretch                  ; the last row
        MOVE.W    -qfSrcSize(A6),D0
        SUB.W     D0,-qfVError(A6)
        BGE.S     INITONE_Stretch.NXTMSK1       ; the same source row is also good for this row
        BRA.W     INITONE_Stretch.NEXTSRC
        ; The destination rectangle can start to the left of the bitmap. In the first row of the
        ; bitmap, the address is then before its memory. Go past that part, because a read there can
        ; cause a bus error. In the modes 0 to 7 the code stops one long word before the bitmap.
        ; Thus the loop reads that long word, and writes the same value back.
INITONE_Stretch.DSTNEG:
        MOVE.L    -qfDstPix(A6),D1
        BTST      #5,1-qfLocMode(A6)
        BEQ.S     INITONE_Stretch.NoRith
INITONE_Stretch.LOOP:
        LEA       0(A4,D3.W),A1                 ; D3 is a number of bits, but the code adds it as bytes. Thus the test stops early. The mask is 0 there, and the loops do not read or write
        CMP.L     A1,D1
        BLS.S     INITONE_Stretch.DOBLT
        SUBQ.W    #1,D2
        BMI.S     NEXTDST                       ; the row is complete
        ADD.L     D7,D6                         ; the next pixel
        ADD.L     D7,D3
        BRA.S     INITONE_Stretch.LOOP
INITONE_Stretch.NoRith:
        LEA       4(A4),A1                      ; the next long word
        CMP.L     A1,D1
        BLS.S     INITONE_Stretch.DOBLT
        SUBQ.W    #1,D2
        BMI.S     NEXTDST                       ; the row is complete
        ADDQ.L    #4,A2
        ADDQ.L    #4,A3
        ADDQ.L    #4,A4
        BRA.S     INITONE_Stretch.NoRith
DONE_Stretch:
        ; The end. SETUPSTRETCH also gives this address as the loop for a width of 0 or less. Then
        ; the first row ends the transfer.
        MOVEA.L   -qfSaveA5(A6),A5
        TST.B     -qfOnScreen(A6)
        BEQ.S     GOHOME_Stretch                ; no call of ShieldCursor before
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
GOHOME_Stretch:
        BSET      #7,HiliteMode                 ; a highlight is for one operation only
        MOVEA.L   -qfSaveSP(A6),SP              ; release all buffers
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        RTD       #$2C

;---------------------------------------------------------------------------------------------------
; STMASK0                                                                                   $0227EC
;
; Row loop of StretchBits for copy. The new pixel replaces the old one where the mask is 1.
;
; StretchBits jumps to one of 13 loops, STMASK0 to STHILITE, for each destination row. Each loop has
; its own trap, $AB73 to $AB7F. At its end it goes to NEXTDST, not back with RTS. The loops for
; the 4 old modes work with long words, and BFEXTU moves the source to the position of the
; destination.
;
;     mode loop                           mode loop
;     0   STMASK0  copy                   $23 STSUBPIN       difference, not below a limit
;     1   STMASK1  OR                     $24 STTRANSPARENT  all but the background color
;     2   STMASK2  XOR                    $25 STMAX          the larger part
;     3   STMASK3  BIC                    $26 STSUBOVER      difference, without a limit
;     $20 STAVG    average                $27 STMIN          the smaller part
;     $21 STADDPIN sum, not above a limit $32 STHILITE       highlight
;     $22 STADDOVER  sum, without a limit
;
; In:    A3.L  address of the source row, in the buffer
;        A4.L  address of the destination row
;        A2.L  address of the mask row
;        D2.W  long words that the loop writes, minus 1. This is more than the row has
;        D3.L  foreground pixel, repeated
;        D4.L  background pixel, repeated
;        D6.L  bit offset of the source, 0 to -31
;        D7.L  -1 = invert the source, 0 = do not
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTDST
; Uses:  D0-D2, D5, A2-A4
; Map:   STMASK0
; Apple: QuickDraw/Stretch.a:4451-4486
;---------------------------------------------------------------------------------------------------
STMASK0:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDQ.W    #4,A3
        MOVE.L    (A2)+,D1                      ; the mask
        EOR.L     D7,D0
        MOVE.L    D0,D5
        AND.L     D3,D0                         ; the foreground for each 1
        NOT.L     D5
        AND.L     D4,D5                         ; the background for each 0
        OR.L      D5,D0
        AND.L     D1,D0                         ; where the mask is 1
        NOT.L     D1
        AND.L     (A4),D1                       ; the destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,STMASK0                    ; the next long word
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STMASK1                                                                                   $022812
;
; Row loop of StretchBits for OR. Each 1 of the source becomes the foreground. The destination stays
; where the source is 0.
;
; In:    as STMASK0
; Out:   it goes to NEXTDST
; Uses:  D0-D2, A2-A4
; Map:   STMASK1
; Apple: QuickDraw/Stretch.a:4488-4510
;---------------------------------------------------------------------------------------------------
STMASK1:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDQ.W    #4,A3
        EOR.L     D7,D0
        MOVE.L    (A2)+,D1
        AND.L     D1,D0                         ; only where the mask is 1
        MOVE.L    D0,D1
        AND.L     D3,D1                         ; the foreground
        NOT.L     D0
        AND.L     (A4),D0                       ; the destination, where the source is 0
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,STMASK1                    ; the next long word
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STMASK2                                                                                   $022832
;
; Row loop of StretchBits for XOR. Each 1 of the source inverts the bit of the destination. The 2
; colors have no effect.
;
; In:    as STMASK0
; Out:   it goes to NEXTDST
; Uses:  D0, D2, A2-A4
; Map:   STMASK2
; Apple: QuickDraw/Stretch.a:4512-4528
;---------------------------------------------------------------------------------------------------
STMASK2:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDQ.W    #4,A3
        EOR.L     D7,D0
        AND.L     (A2)+,D0                      ; only where the mask is 1
        EOR.L     D0,(A4)+
        DBF       D2,STMASK2                    ; the next long word
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STMASK3                                                                                   $022846
;
; Row loop of StretchBits for BIC. Each 1 of the source becomes the background. The destination
; stays where the source is 0.
;
; In:    as STMASK0
; Out:   it goes to NEXTDST
; Uses:  D0-D2, A2-A4
; Map:   STMASK3
; Apple: QuickDraw/Stretch.a:4530-4586
;---------------------------------------------------------------------------------------------------
STMASK3:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDQ.W    #4,A3
        EOR.L     D7,D0
        MOVE.L    (A2)+,D1
        AND.L     D1,D0                         ; only where the mask is 1
        MOVE.L    D0,D1
        AND.L     D4,D1                         ; the background
        NOT.L     D0
        AND.L     (A4),D0                       ; the destination, where the source is 0
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,STMASK3                    ; the next long word
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STADDOVER                                                                                 $022866
;
; Row loop of StretchBits for the mode addOver. It adds the red, green and blue parts of source and
; destination. A sum that is too large starts again at 0.
;
; This and the next 6 loops work with one pixel at a time. For each pixel they get 2 RGB colors from
; the color table and calculate a new one. The highest qfInvSize bits of the 3 new parts make an
; index into the inverse color table, which gives the nearest pixel of the device. If the mask is 0,
; they go to the next pixel.
;
; In:    A2.L  address of the mask row
;        A3.L  address of the source row, in the buffer
;        A4.L  address of the destination row
;        A5.L  address of the red word of color 0 in the color table
;        D2.W  pixels in the row. The loop does 1 more, where the mask is 0
;        D3.L  bit offset of the mask and of the destination. 0 if the row starts in the bitmap
;        D5.W  qfInvSize: bits for each part in an index of the inverse table
;        D6.L  bit offset of the source, one pixel less
;        D7.L  bits for each pixel
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTDST
; Uses:  D0, D2, D3, D6, A0, A1
; Map:   STADDOVER
; Apple: QuickDraw/Stretch.a:4588-4615
;---------------------------------------------------------------------------------------------------
STADDOVER:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STADDOVER.skip
        BFEXTU    (A3){D6:D7},D0                ; the source pixel
        LEA       0(A5,D0.W*8),A0               ; its RGB color. An entry has 8 bytes
        BFEXTU    (A4){D3:D7},D0                ; the destination pixel
        LEA       0(A5,D0.W*8),A1               ; its RGB color
        MOVE.W    (A0)+,D0                      ; red
        ADD.W     (A1)+,D0
        ASL.L     D5,D0                         ; its highest bits go to the high word
        MOVE.W    (A0)+,D0                      ; green. The MOVE removes the rest of red
        ADD.W     (A1)+,D0
        ASL.L     D5,D0
        MOVE.W    (A0)+,D0                      ; blue
        ADD.W     (A1)+,D0
        ASL.L     D5,D0
        SWAP      D0                            ; D0 = the index: red, green, blue
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STADDOVER.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STADDOVER
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STADDPIN                                                                                  $0228A8
;
; Row loop of StretchBits for the mode addPin. It adds the red, green and blue parts of source and
; destination. If a sum is larger than the part of the limit color in qfWeight, the limit replaces
; it.
;
; In:    as STADDOVER
; Out:   it goes to NEXTDST
; Uses:  D0, D2, D3, D6, A0, A1
; Map:   STADDPIN
; Apple: QuickDraw/Stretch.a:4617-4662
;---------------------------------------------------------------------------------------------------
STADDPIN:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STADDPIN.skip
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A5,D0.W*8),A0               ; the RGB color of the source pixel
        BFEXTU    (A4){D3:D7},D0
        LEA       0(A5,D0.W*8),A1               ; the RGB color of the destination pixel
        MOVE.W    (A0)+,D0                      ; red
        ADD.W     (A1)+,D0
        BCS.S     STADDPIN.tooBigRed            ; the sum is above 65535
        CMP.W     4-qfWeight(A6),D0             ; the limit for red
        BLS.S     STADDPIN.notTooBigRed
STADDPIN.tooBigRed:
        MOVE.W    4-qfWeight(A6),D0
STADDPIN.notTooBigRed:
        ASL.L     D5,D0                         ; its highest bits go to the high word
        MOVE.W    (A0)+,D0                      ; green
        ADD.W     (A1)+,D0
        BCS.S     STADDPIN.tooBigGreen
        CMP.W     2-qfWeight(A6),D0             ; the limit for green
        BLS.S     STADDPIN.notTooBigGreen
STADDPIN.tooBigGreen:
        MOVE.W    2-qfWeight(A6),D0
STADDPIN.notTooBigGreen:
        ASL.L     D5,D0
        MOVE.W    (A0)+,D0                      ; blue
        ADD.W     (A1)+,D0
        BCS.S     STADDPIN.tooBigBlue
        CMP.W     -qfWeight(A6),D0              ; the limit for blue
        BLS.S     STADDPIN.notTooBigBlue
STADDPIN.tooBigBlue:
        MOVE.W    -qfWeight(A6),D0
STADDPIN.notTooBigBlue:
        ASL.L     D5,D0
        SWAP      D0                            ; D0 = the index: red, green, blue
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STADDPIN.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STADDPIN
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STSUBOVER                                                                                 $02290E
;
; Row loop of StretchBits for the mode subOver. It subtracts the red, green and blue parts of the
; source from those of the destination. A difference below 0 starts again at 65535.
;
; In:    as STADDOVER
; Out:   it goes to NEXTDST
; Uses:  D0, D2, D3, D6, A0, A1
; Map:   STSUBOVER
; Apple: QuickDraw/Stretch.a:4664-4691
;---------------------------------------------------------------------------------------------------
STSUBOVER:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STSUBOVER.skip
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A5,D0.W*8),A0               ; the RGB color of the source pixel
        BFEXTU    (A4){D3:D7},D0
        LEA       0(A5,D0.W*8),A1               ; the RGB color of the destination pixel
        MOVE.W    (A1)+,D0                      ; red
        SUB.W     (A0)+,D0
        ASL.L     D5,D0                         ; its highest bits go to the high word
        MOVE.W    (A1)+,D0                      ; green
        SUB.W     (A0)+,D0
        ASL.L     D5,D0
        MOVE.W    (A1)+,D0                      ; blue
        SUB.W     (A0)+,D0
        ASL.L     D5,D0
        SWAP      D0                            ; D0 = the index: red, green, blue
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STSUBOVER.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STSUBOVER
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STSUBPIN                                                                                  $022950
;
; Row loop of StretchBits for the mode subPin. It subtracts the red, green and blue parts of the
; source from those of the destination. If a difference is smaller than the part of the limit color
; in qfWeight, the limit replaces it.
;
; In:    as STADDOVER
; Out:   it goes to NEXTDST
; Uses:  D0, D2, D3, D6, A0, A1
; Map:   STSUBPIN
; Apple: QuickDraw/Stretch.a:4693-4738
;---------------------------------------------------------------------------------------------------
STSUBPIN:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STSUBPIN.skip
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A5,D0.W*8),A0               ; the RGB color of the source pixel
        BFEXTU    (A4){D3:D7},D0
        LEA       0(A5,D0.W*8),A1               ; the RGB color of the destination pixel
        MOVE.W    (A1)+,D0                      ; red
        SUB.W     (A0)+,D0
        BCS.S     STSUBPIN.tooSmallRed          ; the difference is below 0
        CMP.W     4-qfWeight(A6),D0             ; the limit for red
        BCC.S     STSUBPIN.notTooSmallRed
STSUBPIN.tooSmallRed:
        MOVE.W    4-qfWeight(A6),D0
STSUBPIN.notTooSmallRed:
        ASL.L     D5,D0                         ; its highest bits go to the high word
        MOVE.W    (A1)+,D0                      ; green
        SUB.W     (A0)+,D0
        BCS.S     STSUBPIN.tooSmallGreen
        CMP.W     2-qfWeight(A6),D0             ; the limit for green
        BCC.S     STSUBPIN.notTooSmallGreen
STSUBPIN.tooSmallGreen:
        MOVE.W    2-qfWeight(A6),D0
STSUBPIN.notTooSmallGreen:
        ASL.L     D5,D0
        MOVE.W    (A1)+,D0                      ; blue
        SUB.W     (A0)+,D0
        BCS.S     STSUBPIN.tooSmallBlue
        CMP.W     -qfWeight(A6),D0              ; the limit for blue
        BCC.S     STSUBPIN.notTooSmallBlue
STSUBPIN.tooSmallBlue:
        MOVE.W    -qfWeight(A6),D0
STSUBPIN.notTooSmallBlue:
        ASL.L     D5,D0
        SWAP      D0                            ; D0 = the index: red, green, blue
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STSUBPIN.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STSUBPIN
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STMAX                                                                                     $0229B6
;
; Row loop of StretchBits for the mode adMax. Of the red parts of source and destination, the larger
; one stays. The same is true for green and blue.
;
; In:    as STADDOVER
; Out:   it goes to NEXTDST
; Uses:  D0, D2, D3, D6, A0, A1
; Map:   STMAX
; Apple: QuickDraw/Stretch.a:4740-4778
;---------------------------------------------------------------------------------------------------
STMAX:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STMAX.skip
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A5,D0.W*8),A0               ; the RGB color of the source pixel
        BFEXTU    (A4){D3:D7},D0
        LEA       0(A5,D0.W*8),A1               ; the RGB color of the destination pixel
        MOVE.W    (A0)+,D0                      ; red
        CMP.W     (A1),D0
        BCC.S     STMAX.gotTheMaxRed
        MOVE.W    (A1),D0
STMAX.gotTheMaxRed:
        ADDQ.W    #2,A1                         ; next: green
        ASL.L     D5,D0                         ; its highest bits go to the high word
        MOVE.W    (A0)+,D0                      ; green
        CMP.W     (A1),D0
        BCC.S     STMAX.gotTheMaxGreen
        MOVE.W    (A1),D0
STMAX.gotTheMaxGreen:
        ADDQ.W    #2,A1                         ; next: blue
        ASL.L     D5,D0
        MOVE.W    (A0)+,D0                      ; blue
        CMP.W     (A1),D0
        BCC.S     STMAX.gotTheMaxBlue
        MOVE.W    (A1),D0
STMAX.gotTheMaxBlue:
        ASL.L     D5,D0                         ; the 3 parts are complete
        SWAP      D0                            ; D0 = the index: red, green, blue
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STMAX.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STMAX
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STMIN                                                                                     $022A08
;
; Row loop of StretchBits for the mode adMin. Of the red parts of source and destination, the
; smaller one stays. The same is true for green and blue.
;
; In:    as STADDOVER
; Out:   it goes to NEXTDST
; Uses:  D0, D2, D3, D6, A0, A1
; Map:   STMIN
; Apple: QuickDraw/Stretch.a:4780-4818
;---------------------------------------------------------------------------------------------------
STMIN:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STMIN.skip
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A5,D0.W*8),A0               ; the RGB color of the source pixel
        BFEXTU    (A4){D3:D7},D0
        LEA       0(A5,D0.W*8),A1               ; the RGB color of the destination pixel
        MOVE.W    (A0)+,D0                      ; red
        CMP.W     (A1),D0
        BLS.S     STMIN.gotTheMinRed
        MOVE.W    (A1),D0
STMIN.gotTheMinRed:
        ADDQ.W    #2,A1                         ; next: green
        ASL.L     D5,D0                         ; its highest bits go to the high word
        MOVE.W    (A0)+,D0                      ; green
        CMP.W     (A1),D0
        BLS.S     STMIN.gotTheMinGreen
        MOVE.W    (A1),D0
STMIN.gotTheMinGreen:
        ADDQ.W    #2,A1                         ; next: blue
        ASL.L     D5,D0
        MOVE.W    (A0)+,D0                      ; blue
        CMP.W     (A1),D0
        BLS.S     STMIN.gotTheMinBlue
        MOVE.W    (A1),D0
STMIN.gotTheMinBlue:
        ASL.L     D5,D0                         ; the 3 parts are complete
        SWAP      D0                            ; D0 = the index: red, green, blue
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STMIN.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STMIN
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STAVG                                                                                     $022A5A
;
; Row loop of StretchBits for the mode blend. Each part of the new color is source * weight +
; destination * (1 - weight). qfWeight has a weight for each of red, green and blue, and qfNotWeight
; has 1 - weight.
;
; The inner loop goes from red to blue. It puts the highest bits of each part directly at their
; position in the index.
;
; In:    as STADDOVER
; Out:   it goes to NEXTDST
; Uses:  D0-D6, A0, A1
; Map:   STAVG
; Apple: QuickDraw/Stretch.a:4820-4856
;---------------------------------------------------------------------------------------------------
STAVG:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STAVG.skip
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A5,D0.W*8),A0               ; the RGB color of the source pixel
        BFEXTU    (A4){D3:D7},D0
        LEA       0(A5,D0.W*8),A1               ; the RGB color of the destination pixel
        MOVEQ     #2,D1                         ; 2 = red, 1 = green, 0 = blue
        MOVE.W    -qfInvSize(A6),D5
        ADD.W     D5,D5                         ; the position of red in the index
        CLR.W     -(SP)                         ; the index
STAVG.nextColor:
        MOVE.W    (A0)+,D0
        MULU.W    (-qfWeight.W,A6,D1.W*2),D0
        MOVE.W    (A1)+,D4
        MULU.W    (-qfNotWeight.W,A6,D1.W*2),D4
        ADD.L     D4,D0
        SWAP      D0                            ; the product / 65536
        MOVE.W    -qfRtShift(A6),D4
        LSR.W     D4,D0                         ; only the highest qfInvSize bits
        LSL.W     D5,D0                         ; to the position in the index
        OR.W      D0,(SP)
        SUB.W     -qfInvSize(A6),D5             ; the position of the next part
        DBF       D1,STAVG.nextColor
        MOVE.W    (SP)+,D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,6.W),D0 ; the pixel. 6 = iTTable
        BFINS     D0,(A4){D3:D7}
STAVG.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STAVG
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STTRANSPARENT                                                                             $022ABA
;
; Row loop of StretchBits for the mode transparent. It copies each source pixel that does not have
; the background color. It needs no color table.
;
; If 32 bits of the source are all background, the loop goes past them in one step.
;
; In:    A2.L  address of the mask row
;        A3.L  address of the source row, in the buffer
;        A4.L  address of the destination row
;        A5.L  the background pixel
;        D2.W  pixels in the row. The loop does 1 more, where the mask is 0
;        D3.L  bit offset of the mask and of the destination. 0 if the row starts in the bitmap
;        D4.L  the background pixel, repeated
;        D5.L  pixels in a long word
;        D6.L  bit offset of the source, one pixel less
;        D7.L  bits for each pixel
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTDST
; Uses:  D0, D2-D4, D6, A3
; Map:   STTRANSPARENT
; Apple: QuickDraw/Stretch.a:4858-4886
;---------------------------------------------------------------------------------------------------
STTRANSPARENT:
        ADD.L     D7,D6                         ; the next source pixel
STTRANSPARENT.loopTop1:
        BFEXTU    (A3){D6:32},D0                ; 32 bits from this pixel on
        CMP.L     D0,D4
        BEQ.S     STTRANSPARENT.skipLong        ; all background
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STTRANSPARENT.skip
        BFEXTU    (A3){D6:D7},D0                ; the source pixel
        CMPA.L    D0,A5
        BEQ.S     STTRANSPARENT.skip            ; the background color
        BFINS     D0,(A4){D3:D7}
STTRANSPARENT.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STTRANSPARENT
        BRA.W     NEXTDST
STTRANSPARENT.skipLong:
        ADDQ.W    #4,A3
        ADDI.W    #$20,D3
        SUB.W     D5,D2                         ; one long word of pixels less
        BGE.S     STTRANSPARENT.loopTop1
        MOVE.L    -qfBColor(A6),D4              ; no function: StretchBits loads D4 again for each row
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; STHILITE                                                                                  $022AF2
;
; Row loop of StretchBits for the highlight. Where the source is not 0, the background color and the
; highlight color change places in the destination. All other colors stay. Thus the same call a
; second time gives the first image back.
;
; In:    A2.L  address of the mask row
;        A3.L  address of the source row, in the buffer
;        A4.L  address of the destination row
;        D2.W  pixels in the row. The loop does 1 more, where the mask is 0
;        D3.L  bit offset of the mask and of the destination. 0 if the row starts in the bitmap
;        D4.L  the background pixel, repeated
;        D6.L  bit offset of the source, one pixel less
;        D7.L  bits for each pixel
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTDST
; Uses:  D0, D2-D6
; Map:   STHILITE
; Apple: QuickDraw/Stretch.a:4888-4935
;---------------------------------------------------------------------------------------------------
STHILITE:
        BFEXTU    D4{0:D7},D4                   ; D4 = one background pixel
        BFEXTU    -qfHilitColor(A6){0:D7},D5    ; D5 = one highlight pixel
STHILITE.loopTop:
        ADD.L     D7,D6                         ; the next source pixel
        BFEXTU    (A2){D3:D7},D0                ; the mask of this pixel
        BEQ.S     STHILITE.skip
        BFEXTU    (A3){D6:D7},D0                ; the source pixel
        BEQ.S     STHILITE.skip                 ; 0: no highlight here
        BFEXTU    (A4){D3:D7},D0                ; the destination pixel
        CMP.W     D4,D0
        BNE.S     STHILITE.tryNew
        BFINS     D5,(A4){D3:D7}                ; background: highlight
        BRA.S     STHILITE.skip
STHILITE.tryNew:
        CMP.W     D5,D0                         ; is it the highlight color?
        BNE.S     STHILITE.skip
        BFINS     D4,(A4){D3:D7}                ; highlight: background
STHILITE.skip:
        ADD.L     D7,D3                         ; the next destination pixel
        DBF       D2,STHILITE.loopTop
        BRA.W     NEXTDST

;---------------------------------------------------------------------------------------------------
; SETUPSTRETCH                                                                              $022B2A
;
; Selects the loop that makes a row of pixels wider or less wide. There are fast loops for the usual
; ratios of a source with 1 bit for each pixel, and 2 slow loops for all other ratios. More bits for
; each pixel have one loop for wider and one for less wide.
;
; With a width of 0 or less, the result is DONE_Stretch. The first row then ends StretchBits.
;
; Each loop has the same interface: A0 = source row, A1 = destination row, A2 = end of the
; destination row, D0 = 0, D4.W = ratio, D5.W = bits for each pixel. Each loop writes at least one
; group, and stops when A1 is at the end or after it.
;
; In:    D0.W  width of the destination
;        D1.W  width of the source
;        D3.W  depth of the source as a shift, 0 = 1 bit
; Out:   A0.L  address of the loop
;        D0.W  ratio for the loop: the smaller width / the larger width, as a fraction of 65536. For
;              EIGHTS: destination width / source width
; Uses:  D0, D1, D3, D4, A0. The call of _FixRatio does not change the others.
; Map:   SETUPSTRETCH
; Apple: QuickDraw/Stretch.a:6178-6330
;---------------------------------------------------------------------------------------------------
SETUPSTRETCH:
        MOVE.W    D3,-(SP)                      ; the depth
SetupStretch:
        LEA       DONE_Stretch(PC),A0           ; for a width that is not positive
        TST.W     D0
        BLE.W     SETUPSTRETCH.found
        TST.W     D1
        BLE.W     SETUPSTRETCH.found
        LEA       ONE(PC),A0
        CMP.W     D1,D0                         ; the same width: only the heights are different
        BEQ.W     SETUPSTRETCH.found
        BLT.W     SETUPSTRETCH.SHRNKING         ; the image becomes less wide
        ; Wider. D0 = source width / destination width. FixRatio does not round, thus 2/3 is $AAAA.
SETUPSTRETCH.STRCHING:
        MOVE.W    D0,D3
        MOVE.W    D1,D4
        CLR.L     -(SP)
        MOVE.W    D1,-(SP)                      ; numer
        MOVE.W    D0,-(SP)                      ; denom
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D0
        LEA       PIXSTR(PC),A0                 ; more than 1 bit for each pixel: this loop has all ratios
        TST.W     (SP)
        BNE.S     SETUPSTRETCH.found
        LEA       Double(PC),A0                 ; 1/2
        CMPI.W    #$8000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       QUAD(PC),A0                   ; 1/4
        CMPI.W    #$4000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       Eight(PC),A0                  ; 1/8
        CMPI.W    #$2000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       SIXTEEN(PC),A0                ; 1/16
        CMPI.W    #$1000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       THRTWO(PC),A0                 ; 1/32
        CMPI.W    #$800,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       ONE_5(PC),A0                  ; 2/3
        CMPI.W    #$AAAA,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       TRIPLE(PC),A0                 ; 1/3
        CMPI.W    #$5555,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       SIX(PC),A0                    ; 1/6
        CMPI.W    #$2AAA,D0
        BEQ.S     SETUPSTRETCH.found
        ; Is the factor a multiple of 8? DIVU gives the remainder in the high word and the quotient
        ; in the low word. One AND tests the remainder and the 3 low bits of the quotient.
        EXT.L     D3
        DIVU.W    D4,D3
        MOVE.W    D3,D1                         ; the factor
        ANDI.L    #$FFFF0007,D3
        BNE.S     SETUPSTRETCH.NOMATCH          ; not a multiple of 8
        MOVE.W    D1,D0                         ; this loop gets the factor, not a fraction
        LEA       EIGHTS(PC),A0                 ; this loop has a fault: it ends StretchBits
        BRA.S     SETUPSTRETCH.found
SETUPSTRETCH.NOMATCH:
        LEA       STRCH(PC),A0                  ; no special ratio
SETUPSTRETCH.found:
        TST.W     (SP)+                         ; remove the depth
        RTS
        ; Less wide. D0 = destination width / source width.
SETUPSTRETCH.SHRNKING:
        CLR.L     -(SP)
        MOVE.W    D0,-(SP)                      ; numer
        MOVE.W    D1,-(SP)                      ; denom
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D0
        LEA       PIXSHRNK(PC),A0               ; more than 1 bit for each pixel: this loop has all ratios
        TST.W     (SP)
        BNE.S     SETUPSTRETCH.found
        LEA       EIGHTH(PC),A0                 ; 1/8
        CMPI.W    #$2000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       QRTR(PC),A0                   ; 1/4
        CMPI.W    #$4000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       Half(PC),A0                   ; 1/2
        CMPI.W    #$8000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       THREE4(PC),A0                 ; 3/4
        CMPI.W    #$C000,D0
        BEQ.S     SETUPSTRETCH.found
        LEA       SHRINK(PC),A0                 ; all other ratios
        BRA.S     SETUPSTRETCH.found

EXTBL:
        ; The offset from EXTBL to the routine that expands a row, for each depth. The routine
        ; changes each dot of 1 bit into a pixel of all ones or all zeros. The index is the depth as
        ; a shift. All routines have the interface of the loops that SETUPSTRETCH gives. StretchBits
        ; uses the table, and the cursor code for its image and mask.
        DC.W      ONE-EXTBL                     ; 0: 1 bit
        DC.W      Double-EXTBL                  ; 1: 2 bits
        DC.W      QUAD-EXTBL                    ; 2: 4 bits
        DC.W      Eight-EXTBL                   ; 3: 8 bits
        DC.W      SIXTEEN-EXTBL                 ; 4: 16 bits
        DC.W      THRTWO-EXTBL                  ; 5: 32 bits
EXTBL1:
        ; The same for a pattern of 8 bytes, from EXTBL1. PatExpand uses this table. ONE1 tells the
        ; interface of these routines.
        DC.W      ONE1-EXTBL1                   ; 0: 1 bit
        DC.W      DOUBLE1-EXTBL1                ; 1: 2 bits
        DC.W      QUAD1-EXTBL1                  ; 2: 4 bits
        DC.W      EIGHT1-EXTBL1                 ; 3: 8 bits
        DC.W      SXTN1-EXTBL1                  ; 4: 16 bits
        DC.W      THRTWO1-EXTBL1                ; 5: 32 bits

;---------------------------------------------------------------------------------------------------
; ONE                                                                                       $022C2E
;
; Copies a row and does not change it. EXTBL has it for a destination of 1 bit for each pixel.
; SETUPSTRETCH also gives it for the same width, but StretchBits does not call it then.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  A0, A1
; Name:  Apple, Stretch.a:816 of 1984
; Apple: QuickDraw/Stretch.a:6349-6355. Later: it counts the long words with DBRA
;---------------------------------------------------------------------------------------------------
ONE:
        MOVE.L    (A0)+,(A1)+
        CMPA.L    A2,A1
        BCS.S     ONE
        RTS

;---------------------------------------------------------------------------------------------------
; ONE1                                                                                      $022C36
;
; Expands a pattern of 8 by 8 dots for a destination of 1 bit for each pixel. Each row fills a long
; word: the byte 4 times. Rows 8 to 15 are the same as rows 0 to 7, thus the result is a small
; pattern of 16 long words.
;
; The routines of EXTBL1 have the same interface. They also write the 3 fields for a large pattern
; at A1. qfPatRow = 0: a small pattern. Each routine turns a byte of the pattern to the left by D2
; bits, because the pattern belongs to the coordinates of the port, and not to the left edge of the
; bitmap. It then puts the 2 colors in.
;
; In:    A0.L  the 8 bytes of the pattern
;        A1.L  address of qfPatRow in the frame. qfPatHMask, qfPatVMask and qfExPat, the address of
;              the buffer, follow it
;        D2.W  the turn, 0 to 7
;        D3.L  foreground pixel, repeated
;        D4.L  background pixel, repeated
;        D6.W  7: the rows, minus 1
;        D7.L  -1 = invert the pattern, 0 = do not
; Out:   the pattern in the buffer, and the 3 fields
; Uses:  D0, D1, D6, A0, A1
; Name:  Apple, Stretch.a:6386
; Apple: QuickDraw/Stretch.a:6386-6417
;---------------------------------------------------------------------------------------------------
ONE1:
        CLR.W     (A1)+                         ; qfPatRow: a small pattern
        CLR.L     (A1)+                         ; qfPatHMask and qfPatVMask
        MOVEA.L   (A1),A1                       ; the buffer
ONE1.row:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,D1                         ; the byte 4 times
        LSL.L     #8,D1
        MOVE.B    D0,D1
        MOVE.W    D1,D0
        SWAP      D1
        MOVE.W    D0,D1
        MOVE.L    D1,D0
        AND.L     D3,D0                         ; the foreground for each 1
        NOT.L     D1
        AND.L     D4,D1                         ; the background for each 0
        OR.L      D0,D1
        MOVE.L    D1,(A1)+
        MOVE.L    D1,$1C(A1)                    ; 8 rows below: 32 bytes, and A1 is 4 bytes ahead
        DBF       D6,ONE1.row
        RTS

;---------------------------------------------------------------------------------------------------
; THREE4                                                                                    $022C64
;
; Makes a row less wide, to 3/4. Of each 4 dots, the first and the last stay. The 2 in the middle
; become one dot, black if one of them is black.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:827-846
;---------------------------------------------------------------------------------------------------
THREE4:
        MOVEQ     #3,D3
        ROR.L     #2,D3                         ; D3 = $C0000000
        CLR.L     -(SP)                         ; space for a long
THREE4.THREE4A:
        MOVE.L    (A0)+,D0                      ; the next long word
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
THREE4.THREE4B:
        ADD.L     D0,D0                         ; the first dot to the X flag
        ADDX.L    D1,D1                         ; and from there into the result
        ; An OR of 2 bits by addition: if one of the 2 highest bits is 1, the sum with $C0000000 has
        ; a carry. The sum makes these 2 bits wrong, but they are not necessary after this.
        ADD.L     D3,D0
        ADDX.L    D1,D1
        LSL.L     #3,D0                         ; the last bit that leaves D0 is the fourth dot
        ADDX.L    D1,D1
        DBF       D2,THREE4.THREE4B
        MOVE.L    D1,(SP)                       ; write 3 bytes. A1 can be odd
        MOVE.B    1(SP),(A1)+
        MOVE.B    2(SP),(A1)+
        MOVE.B    3(SP),(A1)+
        CMPA.L    A2,A1
        BCS.S     THREE4.THREE4A
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; Half                                                                                      $022C94
;
; Makes a row less wide, to 1/2. 2 dots become one, black if one of them is black. Thus thin black
; lines stay.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:853-867
;---------------------------------------------------------------------------------------------------
Half:
        MOVEQ     #3,D3
        ROR.L     #2,D3                         ; D3 = $C0000000
Half.HALF1:
        MOVE.L    (A0)+,D0                      ; the next long word
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
Half.HALF2:
        ADD.L     D3,D0                         ; carry = OR of the 2 highest bits, see THREE4
        ADDX.W    D1,D1                         ; here .W and below .L. The result is the same, because only the low word goes out
        LSL.L     #2,D0
        ADD.L     D3,D0
        ADDX.L    D1,D1
        LSL.L     #2,D0
        DBF       D2,Half.HALF2
        MOVE.W    D1,(A1)+                      ; 32 dots became 16
        CMPA.L    A2,A1
        BCS.S     Half.HALF1
        RTS

;---------------------------------------------------------------------------------------------------
; QRTR                                                                                      $022CB4
;
; Makes a row less wide, to 1/4. 4 dots become one, black if one of them is black.
;
; EIGHTH, after it, does the same to 1/8, with 8 dots. It has the same interface.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw/Stretch.a:6516-6552
;---------------------------------------------------------------------------------------------------
QRTR:
        MOVE.L    #$F0000000,D3
QRTR.QRTR1:
        MOVE.L    (A0)+,D0                      ; the next long word
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
QRTR.QRTR2:
        ADD.L     D3,D0                         ; carry = OR of the 4 highest bits, see THREE4
        ADDX.L    D1,D1
        LSL.L     #4,D0
        DBF       D2,QRTR.QRTR2
        MOVE.B    D1,(A1)+                      ; 32 dots became 8
        CMPA.L    A2,A1
        BCS.S     QRTR.QRTR1
        RTS
EIGHTH:
        DC.W      $263C,$FF00,$0000             ; MOVE.L #$FF000000,D3
QRTR.EIGHTH1:
        MOVE.L    (A0)+,D0                      ; 2 long words for each byte
        MOVEQ     #3,D2                         ; 4 groups of 8 dots
QRTR.EIGHTH2:
        ADD.L     D3,D0                         ; carry = OR of the 8 highest bits, see THREE4
        ADDX.L    D1,D1
        LSL.L     #8,D0
        DBF       D2,QRTR.EIGHTH2
        MOVE.L    (A0)+,D0                      ; the second long word
        MOVEQ     #3,D2
QRTR.EIGHTH3:
        ADD.L     D3,D0                         ; 8 dots of the second long word
        ADDX.L    D1,D1
        LSL.L     #8,D0
        DBF       D2,QRTR.EIGHTH3
        MOVE.B    D1,(A1)+                      ; 64 dots became 8
        CMPA.L    A2,A1
        BCS.S     QRTR.EIGHTH1
        RTS

;---------------------------------------------------------------------------------------------------
; ONE_5                                                                                     $022CFA
;
; Makes a row wider, by 1.5. Of each 2 dots, the second one becomes 2 dots. A table changes 4 dots
; into 6, and 2 source bytes become 3 bytes.
;
; The high byte of D0 must be 0 at the start, as for Double.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Stretch.a:891-921
;---------------------------------------------------------------------------------------------------
ONE_5:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots
        MOVE.B    ONE_5.TABLE15(PC,D1.W),D2
        LSL.L     #6,D2                         ; 6 dots, at the top of the byte. Move them up, out of the way of the next 6
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    ONE_5.TABLE15(PC,D0.W),D2
        LSL.L     #6,D2
        MOVE.B    (A0)+,D0                      ; the second byte
        MOVE.W    D0,D1
        LSR.B     #4,D1
        MOVE.B    ONE_5.TABLE15(PC,D1.W),D2
        LSL.L     #6,D2
        ANDI.W    #$F,D0
        MOVE.B    ONE_5.TABLE15(PC,D0.W),D2
        LSR.L     #2,D2                         ; 24 dots, in the 3 low bytes of D2
        SWAP      D2
        MOVE.B    D2,(A1)+                      ; bits 16-23
        SWAP      D2
        MOVE.W    D2,D1
        ROR.W     #8,D1
        MOVE.B    D1,(A1)+                      ; bits 8-15
        MOVE.B    D2,(A1)+                      ; bits 0-7
        CMPA.L    A2,A1
        BCS.S     ONE_5
        RTS
ONE_5.TABLE15:
        DC.B      $00,$0C,$10,$1C               ; 4 dots abcd become abbcdd, in the 6 high bits. Here ab = 00
        DC.B      $60,$6C,$70,$7C               ; ab = 01
        DC.B      $80,$8C,$90,$9C               ; ab = 10
        DC.B      $E0,$EC,$F0,$FC               ; ab = 11

;---------------------------------------------------------------------------------------------------
; Double                                                                                    $022D4A
;
; Makes a row wider, by 2. A table changes 4 dots into 8.
;
; The code uses D0.W as an index, but reads only its low byte. Thus the high byte must be 0 at the
; start. StretchBits and the cursor code clear D0 before each call. After the first byte, the ANDI
; clears the high byte.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:928-941
;---------------------------------------------------------------------------------------------------
Double:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots. The high byte of D1 stays
        MOVE.B    TABLE2(PC,D1.W),(A1)+
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    TABLE2(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     Double
        RTS
TABLE2:
        DC.B      $00,$03,$0C,$0F               ; each dot 2 times: left dots 00
        DC.B      $30,$33,$3C,$3F               ; 01
        DC.B      $C0,$C3,$CC,$CF               ; 10
        DC.B      $F0,$F3,$FC,$FF               ; 11

;---------------------------------------------------------------------------------------------------
; DOUBLE1                                                                                   $022D72
;
; Expands a pattern of 8 by 8 dots for a destination of 2 bits for each pixel. A row of the pattern
; has 16 bits, and a long word has it 2 times. The result is a small pattern.
;
; In:    as ONE1
; Out:   the pattern in the buffer, and the 3 fields
; Uses:  D0, D1, D6, A0, A1
; Name:  Apple, Stretch.a:6600
; Apple: QuickDraw/Stretch.a:6600-6633
;---------------------------------------------------------------------------------------------------
DOUBLE1:
        CLR.W     (A1)+                         ; qfPatRow: a small pattern
        CLR.L     (A1)+                         ; qfPatHMask and qfPatVMask
        MOVEA.L   (A1),A1                       ; the buffer
DOUBLE1.row:
        MOVEQ     #0,D0                         ; D0.W is an index
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots
        MOVE.B    TABLE2(PC,D1.W),D1
        LSL.W     #8,D1
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    TABLE2(PC,D0.W),D1
        MOVE.W    D1,D0                         ; the 16 bits 2 times
        SWAP      D1
        MOVE.W    D0,D1
        MOVE.L    D1,D0
        AND.L     D3,D0                         ; the foreground for each 1
        NOT.L     D1
        AND.L     D4,D1                         ; the background for each 0
        OR.L      D0,D1
        MOVE.L    D1,(A1)+
        MOVE.L    D1,$1C(A1)                    ; 8 rows below
        DBF       D6,DOUBLE1.row
        RTS

;---------------------------------------------------------------------------------------------------
; TRIPLE                                                                                    $022DAE
;
; Makes a row wider, by 3. A source byte becomes 3 bytes, each from a different table. The dots at
; the limits between the bytes are in 2 tables.
;
; The high byte of D0 must be 0 at the start, as for Double.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Stretch.a:948-969
;---------------------------------------------------------------------------------------------------
TRIPLE:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        MOVE.W    D0,D2
        LSR.B     #5,D2                         ; dots 0-2
        MOVE.B    TRIPLE.TABLE3A(PC,D2.W),(A1)+
        LSR.B     #2,D1
        ANDI.W    #$F,D1                        ; dots 2-5
        MOVE.B    TRIPLE.TABLE3B(PC,D1.W),(A1)+
        ANDI.W    #7,D0                         ; dots 5-7
        MOVE.B    TRIPLE.TABLE3C(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     TRIPLE
        RTS
TRIPLE.TABLE3A:
        DC.B      $00,$03,$1C,$1F               ; dots abc become aaabbbcc. Here a = 0
        DC.B      $E0,$E3,$FC,$FF               ; a = 1
TRIPLE.TABLE3B:
        DC.B      $00,$01,$0E,$0F               ; dots cdef become cdddeeef. Here cd = 00
        DC.B      $70,$71,$7E,$7F               ; cd = 01
        DC.B      $80,$81,$8E,$8F               ; cd = 10
        DC.B      $F0,$F1,$FE,$FF               ; cd = 11
TRIPLE.TABLE3C:
        DC.B      $00,$07,$38,$3F               ; dots fgh become ffggghhh. Here f = 0
        DC.B      $C0,$C7,$F8,$FF               ; f = 1
        DC.W      $0000                         ; not used

;---------------------------------------------------------------------------------------------------
; QUAD                                                                                      $022DF4
;
; Makes a row wider, by 4. A table changes 8 dots into a long word.
;
; The code uses D0.W as an index, but reads only its low byte. Thus the high byte must be 0 at the
; start.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Stretch.a:6745-6752. Later: it counts the long words with DBRA
;---------------------------------------------------------------------------------------------------
QUAD:
        MOVE.B    (A0)+,D0
        MOVE.L    TABLE4(PC,D0.W*4),(A1)+
        CMPA.L    A2,A1
        BCS.S     QUAD
        RTS

;---------------------------------------------------------------------------------------------------
; QUAD1                                                                                     $022E00
;
; Expands a pattern of 8 by 8 dots for a destination of 4 bits for each pixel. A row of the pattern
; has 32 bits, which is one long word. The result is a small pattern.
;
; In:    as ONE1
; Out:   the pattern in the buffer, and the 3 fields
; Uses:  D0, D1, D6, A0, A1
; Name:  Apple, Stretch.a:6782
; Apple: QuickDraw/Stretch.a:6782-6811
;---------------------------------------------------------------------------------------------------
QUAD1:
        CLR.W     (A1)+                         ; qfPatRow: a small pattern
        CLR.L     (A1)+                         ; qfPatHMask and qfPatVMask
        MOVEA.L   (A1),A1                       ; the buffer
QUAD1.row:
        MOVEQ     #0,D0                         ; D0.W is an index
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.L    TABLE4(PC,D0.W*4),D1
        MOVE.L    D1,D0                         ; the foreground for each 1
        AND.L     D3,D0
        NOT.L     D1                            ; the background for each 0
        AND.L     D4,D1
        OR.L      D0,D1
        MOVE.L    D1,(A1)+
        MOVE.L    D1,$1C(A1)                    ; 8 rows below
        DBF       D6,QUAD1.row
        RTS
TABLE4:
        ; 8 dots become 8 pixels of 4 bits: one long word for each value of a byte.
        ; The comment has the first 6 dots.
        DC.L      $00000000,$0000000F,$000000F0,$000000FF ; 000000--
        DC.L      $00000F00,$00000F0F,$00000FF0,$00000FFF ; 000001--
        DC.L      $0000F000,$0000F00F,$0000F0F0,$0000F0FF ; 000010--
        DC.L      $0000FF00,$0000FF0F,$0000FFF0,$0000FFFF ; 000011--
        DC.L      $000F0000,$000F000F,$000F00F0,$000F00FF ; 000100--
        DC.L      $000F0F00,$000F0F0F,$000F0FF0,$000F0FFF ; 000101--
        DC.L      $000FF000,$000FF00F,$000FF0F0,$000FF0FF ; 000110--
        DC.L      $000FFF00,$000FFF0F,$000FFFF0,$000FFFFF ; 000111--
        DC.L      $00F00000,$00F0000F,$00F000F0,$00F000FF ; 001000--
        DC.L      $00F00F00,$00F00F0F,$00F00FF0,$00F00FFF ; 001001--
        DC.L      $00F0F000,$00F0F00F,$00F0F0F0,$00F0F0FF ; 001010--
        DC.L      $00F0FF00,$00F0FF0F,$00F0FFF0,$00F0FFFF ; 001011--
        DC.L      $00FF0000,$00FF000F,$00FF00F0,$00FF00FF ; 001100--
        DC.L      $00FF0F00,$00FF0F0F,$00FF0FF0,$00FF0FFF ; 001101--
        DC.L      $00FFF000,$00FFF00F,$00FFF0F0,$00FFF0FF ; 001110--
        DC.L      $00FFFF00,$00FFFF0F,$00FFFFF0,$00FFFFFF ; 001111--
        DC.L      $0F000000,$0F00000F,$0F0000F0,$0F0000FF ; 010000--
        DC.L      $0F000F00,$0F000F0F,$0F000FF0,$0F000FFF ; 010001--
        DC.L      $0F00F000,$0F00F00F,$0F00F0F0,$0F00F0FF ; 010010--
        DC.L      $0F00FF00,$0F00FF0F,$0F00FFF0,$0F00FFFF ; 010011--
        DC.L      $0F0F0000,$0F0F000F,$0F0F00F0,$0F0F00FF ; 010100--
        DC.L      $0F0F0F00,$0F0F0F0F,$0F0F0FF0,$0F0F0FFF ; 010101--
        DC.L      $0F0FF000,$0F0FF00F,$0F0FF0F0,$0F0FF0FF ; 010110--
        DC.L      $0F0FFF00,$0F0FFF0F,$0F0FFFF0,$0F0FFFFF ; 010111--
        DC.L      $0FF00000,$0FF0000F,$0FF000F0,$0FF000FF ; 011000--
        DC.L      $0FF00F00,$0FF00F0F,$0FF00FF0,$0FF00FFF ; 011001--
        DC.L      $0FF0F000,$0FF0F00F,$0FF0F0F0,$0FF0F0FF ; 011010--
        DC.L      $0FF0FF00,$0FF0FF0F,$0FF0FFF0,$0FF0FFFF ; 011011--
        DC.L      $0FFF0000,$0FFF000F,$0FFF00F0,$0FFF00FF ; 011100--
        DC.L      $0FFF0F00,$0FFF0F0F,$0FFF0FF0,$0FFF0FFF ; 011101--
        DC.L      $0FFFF000,$0FFFF00F,$0FFFF0F0,$0FFFF0FF ; 011110--
        DC.L      $0FFFFF00,$0FFFFF0F,$0FFFFFF0,$0FFFFFFF ; 011111--
        DC.L      $F0000000,$F000000F,$F00000F0,$F00000FF ; 100000--
        DC.L      $F0000F00,$F0000F0F,$F0000FF0,$F0000FFF ; 100001--
        DC.L      $F000F000,$F000F00F,$F000F0F0,$F000F0FF ; 100010--
        DC.L      $F000FF00,$F000FF0F,$F000FFF0,$F000FFFF ; 100011--
        DC.L      $F00F0000,$F00F000F,$F00F00F0,$F00F00FF ; 100100--
        DC.L      $F00F0F00,$F00F0F0F,$F00F0FF0,$F00F0FFF ; 100101--
        DC.L      $F00FF000,$F00FF00F,$F00FF0F0,$F00FF0FF ; 100110--
        DC.L      $F00FFF00,$F00FFF0F,$F00FFFF0,$F00FFFFF ; 100111--
        DC.L      $F0F00000,$F0F0000F,$F0F000F0,$F0F000FF ; 101000--
        DC.L      $F0F00F00,$F0F00F0F,$F0F00FF0,$F0F00FFF ; 101001--
        DC.L      $F0F0F000,$F0F0F00F,$F0F0F0F0,$F0F0F0FF ; 101010--
        DC.L      $F0F0FF00,$F0F0FF0F,$F0F0FFF0,$F0F0FFFF ; 101011--
        DC.L      $F0FF0000,$F0FF000F,$F0FF00F0,$F0FF00FF ; 101100--
        DC.L      $F0FF0F00,$F0FF0F0F,$F0FF0FF0,$F0FF0FFF ; 101101--
        DC.L      $F0FFF000,$F0FFF00F,$F0FFF0F0,$F0FFF0FF ; 101110--
        DC.L      $F0FFFF00,$F0FFFF0F,$F0FFFFF0,$F0FFFFFF ; 101111--
        DC.L      $FF000000,$FF00000F,$FF0000F0,$FF0000FF ; 110000--
        DC.L      $FF000F00,$FF000F0F,$FF000FF0,$FF000FFF ; 110001--
        DC.L      $FF00F000,$FF00F00F,$FF00F0F0,$FF00F0FF ; 110010--
        DC.L      $FF00FF00,$FF00FF0F,$FF00FFF0,$FF00FFFF ; 110011--
        DC.L      $FF0F0000,$FF0F000F,$FF0F00F0,$FF0F00FF ; 110100--
        DC.L      $FF0F0F00,$FF0F0F0F,$FF0F0FF0,$FF0F0FFF ; 110101--
        DC.L      $FF0FF000,$FF0FF00F,$FF0FF0F0,$FF0FF0FF ; 110110--
        DC.L      $FF0FFF00,$FF0FFF0F,$FF0FFFF0,$FF0FFFFF ; 110111--
        DC.L      $FFF00000,$FFF0000F,$FFF000F0,$FFF000FF ; 111000--
        DC.L      $FFF00F00,$FFF00F0F,$FFF00FF0,$FFF00FFF ; 111001--
        DC.L      $FFF0F000,$FFF0F00F,$FFF0F0F0,$FFF0F0FF ; 111010--
        DC.L      $FFF0FF00,$FFF0FF0F,$FFF0FFF0,$FFF0FFFF ; 111011--
        DC.L      $FFFF0000,$FFFF000F,$FFFF00F0,$FFFF00FF ; 111100--
        DC.L      $FFFF0F00,$FFFF0F0F,$FFFF0FF0,$FFFF0FFF ; 111101--
        DC.L      $FFFFF000,$FFFFF00F,$FFFFF0F0,$FFFFF0FF ; 111110--
        DC.L      $FFFFFF00,$FFFFFF0F,$FFFFFFF0,$FFFFFFFF ; 111111--

;---------------------------------------------------------------------------------------------------
; SIX                                                                                       $023228
;
; Makes a row wider, by 6. A source byte becomes 3 words, each from a different table, in the same
; way as TRIPLE.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:998-1022
;---------------------------------------------------------------------------------------------------
SIX:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$E0,D1
        LSR.B     #4,D1                         ; dots 0-2, * 2
        MOVE.W    SIX.TABLE6A(PC,D1.W),(A1)+
        MOVE.W    D0,D1
        ANDI.W    #$3C,D1
        LSR.B     #1,D1                         ; dots 2-5, * 2
        MOVE.W    SIX.TABLE6B(PC,D1.W),(A1)+
        MOVE.W    D0,D1
        ANDI.W    #7,D1
        ADD.W     D1,D1                         ; dots 5-7, * 2
        MOVE.W    SIX.TABLE6C(PC,D1.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     SIX
        RTS
SIX.TABLE6A:
        DC.W      $0000,$000F,$03F0,$03FF       ; dots abc: a 6 times, b 6 times, c 4 times. Here a = 0
        DC.W      $FC00,$FC0F,$FFF0,$FFFF       ; a = 1
SIX.TABLE6B:
        DC.W      $0000,$0003,$00FC,$00FF       ; dots cdef: c 2 times, d 6 times, e 6 times, f 2 times. Here cd = 00
        DC.W      $3F00,$3F03,$3FFC,$3FFF       ; cd = 01
        DC.W      $C000,$C003,$C0FC,$C0FF       ; cd = 10
        DC.W      $FF00,$FF03,$FFFC,$FFFF       ; cd = 11
SIX.TABLE6C:
        DC.W      $0000,$003F,$0FC0,$0FFF       ; dots fgh: f 4 times, g 6 times, h 6 times. Here f = 0
        DC.W      $F000,$F03F,$FFC0,$FFFF       ; f = 1

;---------------------------------------------------------------------------------------------------
; EIGHT1                                                                                    $023294
;
; Expands a pattern of 8 by 8 dots for a destination of 8 bits for each pixel. A row of the pattern
; has 64 bits, thus 2 long words. This is a large pattern: 8 rows of 8 bytes.
;
; If the left half of each row is the same as its right half, one long word is sufficient. Then the
; routine makes a small pattern, because the loops for it are faster. Most gray patterns are of this
; type.
;
; In:    as ONE1
; Out:   the pattern in the buffer, and the 3 fields
; Uses:  D0, D1, D5, D6, A0-A2
; Name:  Apple, Stretch.a:6931
; Apple: QuickDraw/Stretch.a:6931-7008
;---------------------------------------------------------------------------------------------------
EIGHT1:
        MOVE.W    #8,(A1)+                      ; qfPatRow: 8 bytes in a row
        MOVE.W    #4,(A1)+                      ; qfPatHMask: the second long word of a row
        MOVE.W    #$3F,(A1)+                    ; qfPatVMask: 64 bytes, minus 1
        MOVEA.L   A0,A2
        MOVEQ     #7,D0
EIGHT1.testRow:
        MOVE.B    (A2),D1
        ROR.B     #4,D1                         ; the 2 halves change places
        CMP.B     (A2)+,D1
        BNE.S     EIGHT1.expand                 ; the halves are different
        DBF       D0,EIGHT1.testRow
        BSET      #$1F,D6                       ; negative: a small pattern. DBF does not use this bit
        CLR.W     -6(A1)                        ; qfPatRow
EIGHT1.expand:
        MOVEA.L   (A1),A1                       ; the buffer
EIGHT1.FULL8:
        MOVEQ     #0,D1                         ; D1.W is an index
        MOVE.B    (A0)+,D1
        EOR.B     D7,D1
        ROL.B     D2,D1
        MOVE.W    D1,D5
        ANDI.W    #$F0,D1                       ; the left 4 dots, * 4 for the index
        LSR.W     #2,D1
        MOVE.L    TABLE8(PC,D1.W),D1
        MOVE.L    D1,D0                         ; the foreground for each 1
        AND.L     D3,D0
        NOT.L     D1                            ; the background for each 0
        AND.L     D4,D1
        OR.L      D0,D1
        MOVE.L    D1,(A1)+
        TST.L     D6
        BPL.S     EIGHT1.right                  ; a large pattern
        MOVE.L    D1,$1C(A1)                    ; 8 rows below
        DBF       D6,EIGHT1.FULL8
        RTS
EIGHT1.right:
        ANDI.W    #$F,D5                        ; the right 4 dots
        MOVE.L    TABLE8(PC,D5.W*4),D1
        MOVE.L    D1,D0                         ; the foreground for each 1
        AND.L     D3,D0
        NOT.L     D1                            ; the background for each 0
        AND.L     D4,D1
        OR.L      D0,D1
        MOVE.L    D1,(A1)+
        DBF       D6,EIGHT1.FULL8
        RTS
        DC.W      $0000                         ; no function: TABLE8 starts at a multiple of 4
TABLE8:
        DC.L      $00000000,$000000FF,$0000FF00,$0000FFFF ; each dot 8 times: left dots 00
        DC.L      $00FF0000,$00FF00FF,$00FFFF00,$00FFFFFF ; 01
        DC.L      $FF000000,$FF0000FF,$FF00FF00,$FF00FFFF ; 10
        DC.L      $FFFF0000,$FFFF00FF,$FFFFFF00,$FFFFFFFF ; 11

;---------------------------------------------------------------------------------------------------
; Eight                                                                                     $023344
;
; Makes a row wider, by 8. A table changes 4 dots into a long. Each dot becomes a byte.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Stretch.a:7021-7075
;---------------------------------------------------------------------------------------------------
Eight:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$F0,D1
        LSR.W     #2,D1                         ; the left 4 dots * 4
        MOVE.L    TABLE8(PC,D1.W),(A1)+
        ANDI.W    #$F,D0
        MOVE.L    TABLE8(PC,D0.W*4),(A1)+
        CMPA.L    A2,A1
        BCS.S     Eight
        RTS

;---------------------------------------------------------------------------------------------------
; SIXTEEN                                                                                   $023360
;
; Makes a row wider, by 16. Each dot becomes a word.
;
; D0 has the source dots, and after them a 1 as an end mark. If a shift gives a carry and D0 becomes
; 0, the bit was the mark, and D0 is empty. The loops EIGHTS, SHRINK and STRCH use the same
; method. With it, a bit counter is not necessary.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1052-1067
;---------------------------------------------------------------------------------------------------
SIXTEEN:
        MOVEQ     #-1,D1                        ; black
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty
SIXTEEN.SIXTENA:
        ADD.W     D0,D0                         ; the next dot
        BCC.S     SIXTEEN.WHITE16               ; a white dot
        BNE.S     SIXTEEN.BLACK16               ; a black dot
        ; D0 is empty. The MOVE does not change the X flag, which has the mark. ADDX puts the mark
        ; in at the right, and the first new dot goes out at the left.
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0
        BCS.S     SIXTEEN.BLACK16
SIXTEEN.WHITE16:
        CLR.W     (A1)+
        CMPA.L    A2,A1
        BCS.S     SIXTEEN.SIXTENA
        RTS
SIXTEEN.BLACK16:
        MOVE.W    D1,(A1)+
        CMPA.L    A2,A1
        BCS.S     SIXTEEN.SIXTENA
        RTS

;---------------------------------------------------------------------------------------------------
; SXTN1                                                                                     $023382
;
; Expands a pattern of 8 by 8 dots for a destination of 16 bits for each pixel. The result is a
; large pattern: 8 rows of 16 bytes.
;
; Color QuickDraw of this ROM has 1, 2, 4 or 8 bits for each pixel. Thus this routine has no use
; with its screens.
;
; In:    as ONE1
; Out:   the pattern in the buffer, and the 3 fields
; Uses:  D0, D1, D6, A0, A1
; Name:  Apple, Stretch.a:7107
; Doc:   Inside Macintosh V: Color QuickDraw has one, two, four or eight bits for each pixel
; Apple: QuickDraw/Stretch.a:7107-7152
;---------------------------------------------------------------------------------------------------
SXTN1:
        MOVE.W    #$10,(A1)+                    ; qfPatRow: 16 bytes in a row
        MOVE.W    #$C,(A1)+                     ; qfPatHMask
        MOVE.W    #$7F,(A1)+                    ; qfPatVMask: 128 bytes, minus 1
        MOVEA.L   (A1),A1                       ; the buffer
SXTN1.SXTN2:
        MOVE.B    (A0)+,D0                      ; one row of 8 dots
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVEQ     #7,D1                         ; 8 dots
SXTN1.SXTN3:
        ADD.B     D0,D0                         ; one dot
        BCS.S     SXTN1.FORE16
        MOVE.W    D4,(A1)+                      ; the background
        DBF       D1,SXTN1.SXTN3
        DBF       D6,SXTN1.SXTN2
        RTS
SXTN1.FORE16:
        MOVE.W    D3,(A1)+                      ; the foreground
        DBF       D1,SXTN1.SXTN3
        DBF       D6,SXTN1.SXTN2
        RTS

;---------------------------------------------------------------------------------------------------
; THRTWO1                                                                                   $0233B4
;
; Expands a pattern of 8 by 8 dots for a destination of 32 bits for each pixel. The result is a
; large pattern: 8 rows of 32 bytes. As SXTN1, it has no use with 8 bits or less.
;
; In:    as ONE1
; Out:   the pattern in the buffer, and the 3 fields
; Uses:  D0, D1, D6, A0, A1
; Name:  Apple, Stretch.a:7158
; Apple: QuickDraw/Stretch.a:7158-7212
;---------------------------------------------------------------------------------------------------
THRTWO1:
        MOVE.W    #$20,(A1)+                    ; qfPatRow: 32 bytes in a row
        MOVE.W    #$1C,(A1)+                    ; qfPatHMask
        MOVE.W    #$FF,(A1)+                    ; qfPatVMask: 256 bytes, minus 1
        MOVEA.L   (A1),A1                       ; the buffer
THRTWO1.THRTWO2:
        MOVE.B    (A0)+,D0                      ; one row of 8 dots
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVEQ     #7,D1                         ; 8 dots
THRTWO1.THRTWO3:
        ADD.B     D0,D0                         ; one dot
        BCS.S     THRTWO1.FORE32
        MOVE.L    D4,(A1)+                      ; the background
        DBF       D1,THRTWO1.THRTWO3
        DBF       D6,THRTWO1.THRTWO2
        RTS
THRTWO1.FORE32:
        MOVE.L    D3,(A1)+                      ; the foreground
        DBF       D1,THRTWO1.THRTWO3
        DBF       D6,THRTWO1.THRTWO2
        RTS

;---------------------------------------------------------------------------------------------------
; THRTWO                                                                                    $0233E6
;
; Makes a row wider, by 32. Each dot becomes a long word. The method is that of SIXTEEN, with 32
; dots in D0.
;
; There is a fault. The ADDX at $0233F4 changes only the low word of the 32 new dots. Thus dot 16
; comes out first, then dots 0 to 15 in the positions 1 to 16. In each group of 32 dots, the first
; 17 are at a wrong position. Apple wrote a new loop later (Stretch.a:7216-7225).
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Name:  Apple, Stretch.a:7216
; Apple: QuickDraw/Stretch.a:7216-7225. Later: a different loop
;---------------------------------------------------------------------------------------------------
THRTWO:
        MOVEQ     #-1,D1                        ; black
        MOVEQ     #1,D0
        ROR.L     #1,D0                         ; $80000000: only the mark, D0 is empty
THRTWO.nextDot:
        ADD.L     D0,D0
        BCC.S     THRTWO.white                  ; a white dot
        BNE.S     THRTWO.black                  ; a black dot
        MOVE.L    (A0)+,D0                      ; the next 32 dots
        ADDX.W    D0,D0                         ; the fault: the size must be .L
        BCS.S     THRTWO.black
THRTWO.white:
        CLR.L     (A1)+
        CMPA.L    A2,A1
        BCS.S     THRTWO.nextDot
        RTS
THRTWO.black:
        MOVE.L    D1,(A1)+
        CMPA.L    A2,A1
        BCS.S     THRTWO.nextDot
        RTS

;---------------------------------------------------------------------------------------------------
; EIGHTS                                                                                    $023408
;
; Makes a row wider by a multiple of 8, for example 24 or 40. Each dot becomes some bytes of $00 or
; $FF.
;
; There is a fault at the end: the BRA goes to the exit of StretchBits, and not back to the loop for
; the rows. Thus StretchBits draws nothing with such a factor. Apple corrected this in 1988
; (Stretch.a:7394). SETUPSTRETCH selects other loops for the factors 8, 16 and 32.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  the factor
; Out:   none
; Uses:  D0-D2, D4, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1074-1087
;---------------------------------------------------------------------------------------------------
EIGHTS:
        LSR.W     #3,D4
        SUBQ.W    #1,D4                         ; bytes for a dot, minus 1
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
EIGHTS.EIGHTS1:
        ADD.W     D0,D0                         ; the next dot
        BNE.S     EIGHTS.EIGHTS2                ; the carry is a dot
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the carry is the first dot of the new word
EIGHTS.EIGHTS2:
        SCS       D1                            ; $FF for a black dot
        MOVE.W    D4,D2
EIGHTS.EIGHTS3:
        MOVE.B    D1,(A1)+                      ; the next byte
        CMPA.L    A2,A1
        ; This loop stops only after the end, not at the end as the other loops. It writes 1 byte
        ; too many, into the longs that StretchBits adds to the buffer.
        DBHI      D2,EIGHTS.EIGHTS3             ; until the dot or the row is complete
        BLS.S     EIGHTS.EIGHTS1                ; DBHI does not change the condition codes: the row is not complete
        BRA.W     DONE_Stretch

;---------------------------------------------------------------------------------------------------
; SHRINK                                                                                    $02342A
;
; Makes a row less wide, for all ratios that have no special loop. The loop reads one source dot at
; a time and adds the ratio to D3. When this gives a carry, the destination dot is complete. It is
; black if one of its source dots is black.
;
; There is a fault. FixRatio removes the last part of the fraction, thus the ratio can be too small.
; The last destination dot then also gets source dots to the right of the source rectangle. An
; example is a row of 190 dots that becomes 1 dot: a black dot at position 190 makes it black. For a
; source of 512 dots or less, this occurs only if the row becomes 69 times smaller or more. At most
; 3 dots come in. If the width is a multiple of 32, the next 32 dots in the buffer are 0.
;
; The loop always calculates all dots of the last long. Thus it can read many bytes after the end of
; the source row. For a row of 3935 dots that becomes 1 dot, it reads 15892 bytes too many.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  destination width / source width, * 65536
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1095-1117
;---------------------------------------------------------------------------------------------------
SHRINK:
        CLR.W     D1                            ; D1 = the destination word
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
        MOVE.W    D0,D2                         ; D2 = the current destination dot, from the left
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a dot
SHRINK.NXTSRC1:
        ADD.W     D0,D0                         ; the next dot of the source
        BCC.S     SHRINK.WHITE1                 ; white
        BNE.S     SHRINK.BLACK1                 ; black
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the first dot of the new word
        BCC.S     SHRINK.WHITE1
SHRINK.BLACK1:
        OR.W      D2,D1
SHRINK.WHITE1:
        ADD.W     D4,D3
        BCC.S     SHRINK.NXTSRC1                ; the same destination dot
        ROR.W     #1,D2                         ; the next one
        BCC.S     SHRINK.NXTSRC1                ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     SHRINK.NXTSRC1
        RTS

;---------------------------------------------------------------------------------------------------
; STRCH                                                                                     $023456
;
; Makes a row wider, for all ratios that have no special loop. The loop writes one destination dot
; at a time and adds the ratio to D3. A carry tells it to read the next source dot. There is one
; loop for black dots and one for white dots, thus it does not test the color again for each dot.
;
; PIXSHRNK and PIXSTR, after it, are the loops for more than 1 bit for each pixel. SETUPSTRETCH
; selects them for all ratios.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  source width / destination width, * 65536
; Out:   none
; Uses:  D0-D3, A0, A1
; Name:  Apple, QuickDraw/Stretch.a:7481. QuickDraw 1984 has STRETCH (Stretch.a:1125)
; Apple: QuickDraw/Stretch.a:7481-7515
;---------------------------------------------------------------------------------------------------
STRCH:
        CLR.W     D1                            ; D1 = the destination word
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
        MOVE.W    D0,D2                         ; D2 = the current destination dot, from the left
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a dot
STRCH.NXTSRC2:
        ADD.W     D0,D0                         ; the next dot of the source
        BCC.S     STRCH.WHITE2                  ; white
        BNE.S     STRCH.BLACK2                  ; black
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the first dot of the new word
        BCC.S     STRCH.WHITE2
        BRA.S     STRCH.BLACK2
STRCH.BLACKOK:
        ADD.W     D4,D3                         ; one more destination dot for this source dot?
        BCS.S     STRCH.NXTSRC2                 ; this source dot is complete
STRCH.BLACK2:
        OR.W      D2,D1                         ; a black pixel
        ROR.W     #1,D2
        BCC.S     STRCH.BLACKOK                 ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     STRCH.BLACKOK
        RTS
STRCH.WHITEOK:
        ADD.W     D4,D3                         ; one more destination dot for this source dot?
        BCS.S     STRCH.NXTSRC2                 ; this source dot is complete
STRCH.WHITE2:
        ROR.W     #1,D2
        BCC.S     STRCH.WHITEOK                 ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     STRCH.WHITEOK                 ; if not, continue into the RTS of DONE_SetupStretch
DONE_SetupStretch:
        RTS
PIXSHRNK:
        ; Makes a row less wide, for pixels of all depths. The loop reads one source pixel at a time
        ; and adds the ratio to D3. A carry tells it that the destination pixel is complete. Of its
        ; source pixels, the one with the largest value stays. With 1 bit, this is an OR. In: as
        ; SHRINK, and D5.W = the bits for each pixel. Uses: D0-D5, A0, A1, A3, A4. Apple:
        ; QuickDraw/Stretch.a:7796-7833.
        MOVEM.L   D6-D7,-(SP)
        MOVEA.W   D4,A3                         ; A3 = the ratio
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a pixel
        MOVEQ     #0,D2                         ; D2 = bit offset in the source long word
        MOVEQ     #0,D6                         ; D6 = bit offset in the destination long word
        MOVEQ     #$1F,D7                       ; the mask for an offset
        EXT.L     D5
        MOVE.L    (A0)+,D0
        MOVEQ     #0,D1
STRCH.NXTDST:
        SUBA.L    A4,A4                         ; A4 = the largest value for this destination pixel
STRCH.NXTSRC:
        BFEXTU    D0{D2:D5},D4                  ; a source pixel
        CMP.L     A4,D4
        BLS.S     STRCH.ADVSRC
        BFINS     D4,D1{D6:D5}                  ; put it in the destination pixel
        MOVEA.L   D4,A4
STRCH.ADVSRC:
        ADD.L     D5,D2                         ; the next source pixel
        AND.W     D7,D2
        BNE.S     STRCH.sameLong                ; more pixels in this long word
        MOVE.L    (A0)+,D0
STRCH.sameLong:
        ADD.W     A3,D3
        BCC.S     STRCH.NXTSRC                  ; the same destination pixel
        ADD.L     D5,D6                         ; the next one
        AND.W     D7,D6
        BNE.S     STRCH.NXTDST                  ; more pixels in this long word
        MOVE.L    D1,(A1)+
        MOVEQ     #0,D1
        CMPA.L    A2,A1
        BCS.S     STRCH.NXTDST
        MOVEM.L   (SP)+,D6-D7
        RTS
PIXSTR:
        ; Makes a row wider, for pixels of all depths. The loop writes one destination pixel at a
        ; time and adds the ratio to D3. A carry tells it to read the next source pixel. In: as
        ; STRCH, and D5.W = the bits for each pixel. Uses: D0-D5, A0, A1, A3. Apple:
        ; QuickDraw/Stretch.a:7842-7866.
        MOVEM.L   D6-D7,-(SP)
        MOVEA.W   D4,A3                         ; A3 = the ratio
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a pixel
        MOVEQ     #0,D2                         ; D2 = bit offset in the source long word
        MOVEQ     #0,D6                         ; D6 = bit offset in the destination long word
        MOVEQ     #$1F,D7                       ; the mask for an offset
        EXT.L     D5
STRCH.NXTSRC3:
        MOVE.L    (A0)+,D0                      ; the next long word of the source
STRCH.NXTSRC4:
        BFEXTU    D0{D2:D5},D4                  ; a source pixel
STRCH.NXTDST1:
        BFINS     D4,D1{D6:D5}                  ; into the destination
        ADD.L     D5,D6
        AND.W     D7,D6
        BNE.S     STRCH.noStore                 ; more pixels in this long word
        MOVE.L    D1,(A1)+
        CMPA.L    A2,A1
        BCC.S     STRCH.DONESTR                 ; the end of the row
STRCH.noStore:
        ADD.W     A3,D3
        BCC.S     STRCH.NXTDST1                 ; the same source pixel again
        ADD.L     D5,D2
        AND.W     D7,D2
        BNE.S     STRCH.NXTSRC4                 ; more pixels in this long word
        BRA.S     STRCH.NXTSRC3
STRCH.DONESTR:
        MOVEM.L   (SP)+,D6-D7
        RTS
