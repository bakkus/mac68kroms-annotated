; BitBlt.s
; QuickDraw: bit transfer of rectangles with its loops for each mode (QuickDraw/BitBlt.a)
; $01B4BA-$01C13E
;
; BitBlt writes the pixels of one rectangle. The source is a bitmap of the same size, depth and
; colors, or a pattern. StretchBits is its only caller. It clips, hides the cursor and prepares the
; colors, and BitBlt uses its frame. If its test of the clip regions does not find a rectangle,
; RgnBlt does the work.
;
; PIXELS. A pixel has 1, 2, 4 or 8 bits, and this number is the depth. The frame has it as a shift,
; 0 to 3. The first pixel of a row is in the high bits of the first byte. The loops for the old
; modes do 32 bits at a time, and it is not important for them how many pixels these are. For this,
; the frame has each color as a long word that repeats one pixel. An example is qfFColor, the
; foreground.
;
; OLD MODES. The modes from 0 to 15 have 3 parts:
;
;     bits 0-1    0 = copy, 1 = OR, 2 = XOR, 3 = BIC (background color where the source is 1)
;     bit 2       invert the source or the pattern first
;     bit 3       use the pattern in place of the source
;
; BitBlt ignores bit 2. For a source, StretchBits sets D7 to -1, and the loop does an EOR with it.
; PatExpand inverts a pattern before BitBlt starts. If the foreground pixel is all ones and the
; background pixel all zeros, the loops BMAIN0 to BMAIN3 do the source modes. For other colors,
; copy, OR and BIC have the loops BCMAIN0, BCMAIN1 and BCMAIN3. XOR ignores the colors.
;
; A pattern has its position from the coordinates of the port, and not from the edge of the shape.
; Thus parts that a program draws one by one fit together. PatExpand gives it one of 2 forms. A
; small pattern has 16 rows of one long word. A large one has qfPatRow bytes in a row. Each form has
; its own loops. For patCopy, the pattern already has its colors. For patOr and patBic, the loop
; puts the color of the port in where a pattern without own colors has ones.
;
; ARITHMETIC MODES. The modes from $20 calculate with colors and not with bits. Inside Macintosh V
; describes them. For each pixel, the loop gets the red, green and blue values of the source and the
; destination from the color table of the device. Each value is a word. The loop calculates the 3
; new values and then looks for a pixel with almost this color. For this, the inverse table of the
; device (gdITable) has a pixel for each combination of the high bits of red, green and blue.
;
;     $20  blend         BAVG           the average, with a weight for each color
;     $21  addPin        BADDPIN        the sum, up to a maximum
;     $22  addOver       BADDOVER       the sum, without the carry
;     $23  subPin        BSUBPIN        the destination less the source, down to a minimum
;     $24  transparent   BTRANSPARENT   copy the source pixels that are not the background color
;     $25  adMax         BMAX           the larger value
;     $26  subOver       BSUBOVER       the destination less the source, without the borrow
;     $27  adMin         BMIN           the smaller value
;     $32  hilite        BSLOHILITE     exchange the background color and the highlight color
;
; BTRANSPARENT and the highlight compare pixels, and do not use the 2 tables. 8 more is the same
; mode with a pattern. The weight, the maximum and the minimum are the color that _OpColor sets in a
; color port. An old port has fixed values. These loops do one pixel at a time, except BTRANSPARENT
; where 32 bits are all background. With 1 bit for each pixel, ColorMap changes these modes to old
; ones before BitBlt starts. BitBlt does not draw for all other modes from $30 up.
;
; HIGHLIGHT. A selection must not change the other colors of an image. Thus a pixel of the
; background color becomes one of the highlight color, and a pixel of the highlight color one of the
; background color. All other pixels stay, and a second call gives the first image again. A program
; can clear bit 7 of HiliteMode before a call with srcXor or patXor. Then ColorMap changes the mode
; to $32, or to $3A for a pattern. For a small pattern that is all ones, BHILITE does the row.
; _InverRect gives such a pattern, for example. The loop writes a full long word in one step if all
; its pixels have the same one of these 2 colors.
;
; HOW BitBlt WORKS. It does these steps:
;
;     1. Move the start of the source by the part that the clip area removes from the destination.
;     2. For a source in the same bitmap (the same baseAddr), select a direction. The copy must read
;        each source pixel before it writes there. A copy that goes down starts with the bottom row.
;        A copy to the right in the same rows starts each row at its right end. All other copies do
;        the rows from top to bottom, and each row from left to right.
;     3. Find the address of the first long word, the count of the long words, and a mask for the
;        first and for the last one. The instruction BFEXTU reads 32 source bits from a bit offset.
;        Thus the loops have no shift. If the right edge is at the end of a long word, the count is
;        one too many, with a mask of 0.
;     4. Select the loop. Each loop has an entry in the trap table, thus a patch can replace it.
;     5. Jump to the loop, one time for each row. It jumps back to one of the entries NXTSRC_BitBlt,
;        NXTPAT_BitBlt, NXTBIGPAT_BitBlt and BltNextArith. They go to the next row of the source, of
;        a small pattern and of a large pattern. The last one is for the modes from $20. BHILITE uses
;        NXTSRC_BitBlt.
;
; A row in one long word has its own entry, for example BEND0 in place of BMAIN0. BLONG8 and BXLONG8
; do all the rows of patCopy in this case.
;
; THE FAST LOOPS. They are for a count of more than one long word. BSETUP0 copies each row from its
; left to its right end, without a shift and without colors. BSETUP8 is patCopy and BSETUP10 patXor,
; with a small pattern. The full long words go through a list of 16 instructions, one for each. The
; count selects the entry into the list, thus there is no counter. For more than 16, the code uses
; the full list again. BLEFT0 does the same from the right to the left end, with a maximum of 2 long
; words in each pass.
;
; FAULTS. BitBlt, BAVG, BSLOHILITE and BTRANSPARENT have faults.

;---------------------------------------------------------------------------------------------------
; BitBlt                                                                                    $01B4BA
;
; Transfers a rectangle of pixels, without a region. The source is a bitmap or a pattern.
; StretchBits calls it if source and destination have the same size, depth and colors. Also, the
; clip regions must leave a rectangle.
;
; The routine works in long words. It prepares the addresses, masks and counts, and selects a loop
; for the mode. The loop does one row and jumps back to one of 4 entries, which go to the next row.
; Some loops do all the rows. Each loop has its own trap, $AB30 to $AB59, and the routine reads the
; address from the trap table. Thus a patch can replace a loop.
;
;     mode   source, long words    pattern, $8 more    large pattern
;     0      BMAIN0   copy         BSETUP8             BXMAIN8
;     1      BMAIN1   OR           BMAIN9              BXMAIN9
;     2      BMAIN2   XOR          BSETUP10            BXMAIN10
;     3      BMAIN3   BIC          BMAIN11             BXMAIN11
;
; If the colors are not black and white, BCMAIN0, BCMAIN1 and BCMAIN3 do the source modes. A row in
; one long word starts in BEND0 in place of BMAIN0, and so on. The modes from $20 are arithmetic:
; BAVG, BADDPIN, BADDOVER, BSUBPIN, BTRANSPARENT, BMAX, BSUBOVER and BMIN. Mode $32 is the
; highlight: BSLOHILITE, or BHILITE for a black pattern.
;
; A loop gets these registers:
;
;     D1.L  mask for the first long word    A0    4 = to the right, -4 = to the left
;     D2.W  long words in the row - 1       A1    the loop, for the next row
;     D3.L  foreground pixels               A3    bytes from the end of a row to the next row
;     D4.L  background pixels               A4    the source, or the row of a large pattern
;     D5.L  mask for the last long word     A5    the destination
;     D6.L  source: offset for BFEXTU, 0 to -31. Small pattern: its long word for this row.
;           Large pattern: offset of the row in the high word, offset in the row in the low word
;     D7    source: -1 = invert, 0 = do not. Small pattern: the number of the row.
;           Large pattern: qfPatHMask
;
; If the right edge is at the end of a long word, the count is one too many, with a mask of 0. The
; loop then reads and writes one long word after the row, without a change. Apple corrected this
; later (BitBlt.a:434, 443).
;
; There is a fault in the arithmetic modes if the destination is in the same rows of the same bitmap
; and more to the right. The first pixel gets the offset 32 - (pixels in a long word), and not 32 -
; (bits in a pixel). From the second row on, $01B894 loads only a word into D0, but the high word is
; $FFFF. Thus BFEXTU goes to an address 8 KB lower. This does not occur with the mode $20: its loop
; BAVG has a different fault. Apple names these faults in 1990 (BitBlt.a:47-50).
;
; An undefined mode from 16 to 31 has the effect of the mode less 16. A patch of Apple stops such a
; mode in PaintRect and FrameRect (Patches/PatchIIROM.a:5034-5075).
;
; In:    A2    the source rectangle
;        A3    the destination rectangle
;        A4    the PixMap of the source
;        A5    the PixMap of the destination
;        D3.W  the depth of the source as a shift. The routine does not use it
;        D4.L  the depth of the destination as a shift
;        D7.L  -1 = invert the source, 0 = do not
;        A6    the frame of StretchBits: qfMinRect, qfLocMode, the pattern, the colors, and the row
;              sizes
; Out:   none
; Uses:  D0-D7, A0-A5
; Apple: QuickDraw/BitBlt.a:229-858 (a later form)
; Map:   BITBLT
;---------------------------------------------------------------------------------------------------
BitBlt:
        ; Only the part in qfMinRect shows. Move the top left corner of the source by the same
        ; distance.
        LEA       -qbSrcRect(A6),A0
        MOVE.W    top-qfMinRect(A6),D0
        SUB.W     (A3),D0                       ; top of the destination
        ADD.W     (A2),D0
        MOVE.W    D0,(A0)
        MOVE.W    left-qfMinRect(A6),D0
        SUB.W     left(A3),D0
        ADD.W     left(A2),D0
        MOVE.W    D0,left(A0)
        MOVEA.L   A0,A2                         ; A2 = the source rectangle, only top and left are good
        LEA       -qfMinRect(A6),A3             ; A3 = the destination rectangle
        MOVE.W    bottom(A3),D0
        SUB.W     top(A3),D0
        BLE.W     GOHOME_BitBlt                 ; no rows
        MOVE.W    D0,-qbHeight(A6)
        MOVE.W    #4,D3                         ; from left to right, 4 bytes for each step
        ; The rows, counted from the start of each bitmap.
        MOVE.W    top(A2),D0
        SUB.W     bounds+top(A4),D0
        MOVE.W    D0,-qbSrcV(A6)
        MOVE.W    top(A3),D0
        SUB.W     bounds+top(A5),D0
        MOVE.W    D0,-qbDstV(A6)
        MOVE.W    -qfLocMode(A6),D2
        BTST      #3,D2                         ; the bit for a pattern
        BEQ.S     BitBlt.USESRC
        ; Pattern. The row depends on the vertical coordinate, thus parts that a program draws one
        ; by one fit together.
        MOVE.W    -qfPatRow(A6),D1
        BNE.S     BitBlt.DONEW                  ; a large pattern
        MOVEQ     #$F,D7
        AND.W     top(A3),D7                    ; 16 rows
        MOVE.L    ([-qfExPat.W,A6],D7.W*4),D6   ; D6 = the pattern for the first row
        BRA.W     BitBlt.NOTSRC
BitBlt.DONEW:
        MOVEQ     #0,D6                         ; a pattern of more than 8 by 8 pixels
        MOVE.W    -qfPatVMask(A6),D6
        ADDQ.W    #1,D6                         ; the size of the pattern
        DIVU.W    -qfPatRow(A6),D6              ; the number of rows, a power of 2
        SUBQ.W    #1,D6
        AND.W     (A3),D6                       ; the first row
        MULU.W    D1,D6                         ; as an offset in the pattern
        MOVE.W    -qfPatHMask(A6),D7
        BRA.W     BitBlt.NOTSRC
        ; Source: if the 2 bitmaps are the same, select the direction that reads each source long
        ;         word before the copy writes to it.
BitBlt.USESRC:
        MOVE.L    baseAddr(A4),D0
        CMP.L     baseAddr(A5),D0
        BNE.S     BitBlt.GETSRC                 ; different bitmaps
        MOVE.W    -qbSrcV(A6),D0
        CMP.W     -qbDstV(A6),D0
        BGT.S     BitBlt.GETSRC                 ; the copy goes up: from top to bottom is correct
        BLT.S     BitBlt.UPSIDE                 ; the copy goes down: start at the bottom
        MOVE.W    left(A2),D0
        SUB.W     bounds+left(A4),D0
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        CMP.W     D1,D0
        BGE.S     BitBlt.GETSRC                 ; the copy goes to the left, or stays at its position
        NEG.W     D3                            ; the copy goes to the right: start at the right side
        BRA.S     BitBlt.GETSRC
BitBlt.UPSIDE:
        MOVE.W    -qbHeight(A6),D0              ; start at the last row
        SUBQ.W    #1,D0
        ADD.W     D0,-qbSrcV(A6)
        ADD.W     D0,-qbDstV(A6)
        NEG.L     -qfSrcRow(A6)
        NEG.L     -qfDstRow(A6)
        ; D6 = the offset for BFEXTU, 0 to -31: the difference of the positions of source and
        ; destination in a long word. BFEXTU then gives the 32 source bits for a full long word of
        ; the destination.
BitBlt.GETSRC:
        MOVE.W    left(A3),D6
        SUB.W     bounds+left(A5),D6
        EXT.L     D6                            ; long, because a wide row has more than 32767 bits
        LSL.L     D4,D6                         ; pixels to bits
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A4),D1
        EXT.L     D1
        MOVE.W    -qfSrcShift(A6),D0
        LSL.L     D0,D1
        SUB.L     D1,D6
        MOVEQ     #$1F,D0
        AND.L     D0,D6                         ; 0 to 31
        NEG.L     D6
        ; A4 = the source long word for the first destination long word.
        MOVE.W    rowBytes(A4),D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits of a PixMap
        MULU.W    -qbSrcV(A6),D0
        MOVEA.L   baseAddr(A4),A4
        ADDA.L    D0,A4
        SUB.L     D6,D1                         ; D6 is negative: this adds the shift
        ASR.L     #5,D1                         ; bits to long words
        ADD.L     D1,D1
        ADD.L     D1,D1                         ; long words to bytes
        ADDA.L    D1,A4
        ; A5 = the first destination long word.
BitBlt.NOTSRC:
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        EXT.L     D1
        LSL.L     D4,D1
        MOVE.W    rowBytes(A5),D0
        ANDI.W    #$1FFF,D0
        MULU.W    -qbDstV(A6),D0
        MOVEA.L   baseAddr(A5),A5
        ADDA.L    D0,A5
        MOVE.L    D1,D0                         ; D0 = the left edge in bits
        ASR.L     #5,D1
        LSL.L     #2,D1                         ; D1 = the byte offset in the row
        ADDA.L    D1,A5
        ; Large pattern: A4 = the row in the pattern, D6 = the 2 offsets.
        TST.W     -qfPatRow(A6)
        BEQ.S     BitBlt.NOTBIGPAT
        MOVEA.L   -qfExPat(A6),A4
        ADDA.W    D6,A4                         ; a word with a sign: a fault if the row is at $8000 or more
        SWAP      D6                            ; the offset of the row
        MOVE.W    D1,D6
        AND.W     D7,D6                         ; the offset in the row: the pattern repeats from the left edge of the bitmap
        MOVE.W    D6,-qfPatHPos(A6)
        ; The masks: D4 = left, D5 = right.
BitBlt.NOTBIGPAT:
        MOVE.L    D4,D5                         ; D5 = the depth, because D4 gets the mask
        MOVEQ     #$1F,D2
        AND.L     D2,D0                         ; bits before the left edge
        MOVEQ     #-1,D4
        LSR.L     D0,D4
        MOVE.W    right(A3),D1
        SUB.W     left(A3),D1
        BLE.W     GOHOME_BitBlt                 ; no width
        EXT.L     D1
        LSL.L     D5,D1
        ADD.L     D0,D1                         ; the right edge, from the start of the first long word
        AND.L     D1,D2
        MOVEQ     #-1,D5
        LSR.L     D2,D5
        NOT.L     D5                            ; 0 if the right edge is at the end of a long word
        ASR.L     #5,D1
        MOVE.W    D1,-qbLongCnt(A6)             ; then this is one too many
        MOVE.L    D1,D2
        ; The distance from the end of a row to the start of the next one.
        ADD.L     D1,D1
        ADD.L     D1,D1
        MOVE.L    D1,D0                         ; D1 = bytes from the first to the last long word
        ADDQ.L    #4,D0                         ; D0 = all bytes of the row
        MOVEA.W   D3,A0                         ; A0 = 4 or -4
        TST.W     D3
        BPL.S     BitBlt.DIROK                  ; to the right
        NEG.L     D0
        ADDA.L    D1,A5                         ; start at the last long word
        ADDA.L    D1,A4
        EXG       D4,D5                         ; the first long word is the one at the right side
BitBlt.DIROK:
        MOVE.W    2-qfSrcRow(A6),-qbSrcBump(A6)
        SUB.W     D0,-qbSrcBump(A6)
        MOVEA.W   2-qfDstRow(A6),A3
        SUBA.W    D0,A3
        ; The fast loops are for a copy without a shift, without colors, and with more than one long
        ; word in a row. Mode 0 also says that D7 is 0.
        MOVE.W    -qfLocMode(A6),D0
        BNE.S     BitBlt.notFast                ; not srcCopy
        TST.W     D6
        BNE.S     BitBlt.notFast                ; shift
        TST.W     -qbLongCnt(A6)
        BLE.S     BitBlt.notFast                ; only one long word
        MOVE.L    -qfFColor(A6),D1
        NOT.L     D1
        OR.L      -qfBColor(A6),D1
        BNE.S     BitBlt.notFast                ; not (foreground all ones and background all zeros)
        MOVEA.L   $1B60,A1                      ; trap $AB58: BSETUP0
        TST.W     D3
        BPL.W     BitBlt.NEXTROW                ; to the right
        MOVEA.L   $1B64,A1                      ; trap $AB59: BLEFT0
        BRA.W     BitBlt.NEXTROW
        ; The arithmetic modes and the highlight.
BitBlt.notFast:
        CMPI.W    #$20,D0
        BCS.W     BitBlt.notHilite              ; an old mode
        MOVE.L    -qfTransColor(A6),-qfBColor(A6) ; the background of the port, before ColorMap
        CMPI.W    #$40,D0
        BCC.W     GOHOME_BitBlt                 ; not a mode: draw nothing
        CMPI.W    #$30,D0
        BLT.S     BitBlt.arithMode              ; $20 to $2F
        CMPI.W    #$32,D0
        BEQ.S     BitBlt.arithMode              ; highlight with a source
        CMPI.W    #$3A,D0
        BNE.W     GOHOME_BitBlt                 ; $3A is the highlight with a pattern. The others are not modes
        ; Highlight with a pattern: is the pattern fully black? Then BHILITE can do it.
        TST.W     -qfPatRow(A6)
        BNE.S     BitBlt.arithMode              ; large: the routine does not examine it
        MOVEQ     #-1,D2
        MOVEQ     #$F,D3
        MOVEA.L   -qfExPat(A6),A1
BitBlt.nextLong:
        CMP.L     (A1)+,D2                      ; until a long word is not black
        DBNE      D3,BitBlt.nextLong
        BEQ.W     BitBlt.fastHilite             ; all 16 long words are ones
        ; These loops take one pixel at a time, with a bit offset in D6 for the source or pattern
        ; and in D0 for the destination. qbEndSwitch tells the code for the next row what the source
        ; is.
BitBlt.arithMode:
        BTST      #3,D0                         ; the bit for a pattern
        BEQ.S     BitBlt.newSource
        MOVE.W    -qfPatRow(A6),D2
        BEQ.S     BitBlt.smallPattern
        MOVE.B    #1,-qbEndSwitch(A6)           ; large pattern
        SWAP      D6
        MOVE.W    D6,-qbPatPos(A6)              ; the offset of the row
        CLR.W     D6
        SWAP      D6
        ASL.L     #3,D6                         ; the offset in the row, in bits
        MOVE.L    D6,-qbPatOffset(A6)
        ; The mask that keeps an offset in one row of the pattern, now in bits and at the start of a
        ; pixel.
        MOVE.W    pixelSize-qfDstPix(A6),D3
        SUBQ.W    #1,D3
        NOT.W     D3
        ASL.W     #3,D2
        SUBQ.W    #1,D2
        AND.W     D3,D2
        MOVE.W    D2,-qfPatHMask(A6)
        BRA.S     BitBlt.skipSourceSetup
BitBlt.smallPattern:
        CLR.B     -qbEndSwitch(A6)
        LEA       ([-qfExPat.W,A6],D7.W*4),A4
        MOVE.W    D7,-qbPatPos(A6)
        MOVEQ     #0,D6
        MOVE.L    D6,-qbPatOffset(A6)
        MOVE.W    #$1F,-qfPatHMask(A6)          ; the pattern has 32 bits in a row
        BRA.S     BitBlt.skipSourceSetup
BitBlt.newSource:
        ST        -qbEndSwitch(A6)
        MOVE.W    #-1,-qfPatHMask(A6)           ; no limit for the offset
BitBlt.skipSourceSetup:
        ANDI.W    #$37,D0                       ; without the bit for a pattern
        MOVEQ     #$20,D2
        MOVEQ     #0,D7
        MOVE.W    pixelSize-qfDstPix(A6),D7     ; D7 = bits in a pixel
        DIVU.W    D7,D2                         ; D2 = pixels in a long word
        MOVE.W    D2,-qbPixInLong(A6)
        MOVE.W    D2,-qbPixInLong1(A6)
        MOVEQ     #0,D3
        MOVE.L    D7,-(SP)                      ; (SP) = the step from pixel to pixel, for the loop
        MOVEQ     #$20,D1
        CMPA.W    #0,A0
        BPL.S     BitBlt.bumpOK                 ; to the right
        NEG.L     (SP)
        NEG.L     D1
        MOVEQ     #$20,D3
        SUB.W     D2,D3                         ; the fault: this is not 32 - bits in a pixel
        ADD.L     D3,D6
BitBlt.bumpOK:
        MOVEA.L   D1,A2                         ; the step for a long word, for BTRANSPARENT
        MOVE.L    D5,-qbLastMask(A6)
        MOVEA.L   -qfInvColor(A6),A0
        MOVE.W    -qfInvSize(A6),D5
        CLR.B     -qbDoneMid(A6)
        MOVE.W    -qbLongCnt(A6),D1
        SUBQ.W    #1,D1
        MOVE.W    D1,-qbLongCnt(A6)
        BMI.S     BitBlt.only1Long              ; one long word: qbLongCnt = -1
        MULU.W    -qbPixInLong(A6),D1
        SUBQ.W    #1,D1
        MOVE.W    D1,-qbMidCount(A6)
        SUBQ.W    #1,D2
        MOVE.W    D2,-qbLongCnt(A6)
BitBlt.only1Long:
        SUBQ.W    #1,-qbPixInLong(A6)
        MOVE.W    D3,-qbDstPixOff(A6)
        CMPI.W    #$30,D0
        BGT.S     BitBlt.slowHilite             ; the highlight
        ADD.W     D0,D0
        MOVE.W    D0,D1                         ; index in the loop table: from BAVG ($40) to BMIN ($4E)
        BFEXTU    -qfTransColor(A6){0:D7},D0
        MOVEA.L   D0,A3                         ; A3 = one background pixel, for BTRANSPARENT
        MOVE.W    D3,D0                         ; D0 = the offset of the first destination pixel
        BRA.W     BitBlt.DOMAIN
BitBlt.slowHilite:
        MOVE.W    D3,D0
        MOVEQ     #$3C,D1                       ; BSLOHILITE
        BFEXTU    -qfHilitColor(A6){0:D7},D5    ; D5 = one highlight pixel
        BRA.S     BitBlt.DOMAIN
BitBlt.fastHilite:
        MOVE.W    pixelSize-qfDstPix(A6),D7
        MOVE.L    D5,-qbLastMask(A6)
        MOVEA.L   -qfHilitColor(A6),A0
        BFEXTU    -qfHilitColor(A6){0:D7},D5    ; D5 = one highlight pixel
        LEA       $0020,A2
        SUBA.W    D7,A2                         ; A2 = the offset of the last pixel in a long word
        BFEXTU    -qfTransColor(A6){0:D7},D0    ; D0 = one background pixel
        MOVE.W    #$1C,D1                       ; BHILITE
        BRA.S     BitBlt.DOMAIN
        ; The modes from 0 to 15. The table has 4 bytes for each trap, and D1 is 2 * the number of
        ; the loop: 0 to 3 for a source and 4 to 7 for a pattern. 4 more is a large pattern, 12 more
        ; a source with colors.
BitBlt.notHilite:
        ANDI.W    #$B,D0                        ; without the invert bit: D7 has it
        MOVE.W    D0,D1
        ANDI.W    #3,D0
        ADD.W     D0,D1                         ; the 2 low bits + the mode: 2 * the number of the loop
        CMPI.W    #8,D1
        BGE.S     BitBlt.checkBigPat            ; pattern
        CMPI.W    #4,D1
        BEQ.S     BitBlt.width                  ; XOR uses no colors
        MOVE.L    -qfFColor(A6),D0
        NOT.L     D0
        OR.L      -qfBColor(A6),D0
        BEQ.S     BitBlt.width                  ; black and white
        ADDI.W    #$18,D1
BitBlt.checkBigPat:
        TST.W     -qfPatRow(A6)                 ; is it a large pattern?
        BEQ.S     BitBlt.width
        ADDQ.W    #8,D1
BitBlt.width:
        TST.W     D2
        BNE.S     BitBlt.DOMAIN                 ; more than one long word
        ADDI.W    #$20,D1                       ; the loops for one long word: 16 more
BitBlt.DOMAIN:
        LEA       $1AC0,A1                      ; the entry of trap $AB30 in the trap table: BMAIN0
        MOVEA.L   0(A1,D1.W*2),A1
        ; One row for each pass. The loop jumps back to one of the 4 entries below.
BitBlt.NEXTROW:
        MOVE.L    D4,-qbFirstMask(A6)           ; D4 = the mask of the first long word
        MOVE.L    -qfFColor(A6),D3
        MOVE.L    -qfBColor(A6),D4
BitBlt.ROWLOOP:
        MOVE.L    -qbFirstMask(A6),D1           ; the values for this row
        MOVE.W    -qbLongCnt(A6),D2
        JMP       (A1)
NXTSRC_BitBlt:
        ; After a row from a source.
        ADDA.W    -qbSrcBump(A6),A4
        ADDA.W    A3,A5
        SUBQ.W    #1,-qbHeight(A6)
        BNE.S     BitBlt.ROWLOOP
        BRA.S     GOHOME_BitBlt
NXTBIGPAT_BitBlt:
        ; After a row from a large pattern.
        SWAP      D6                            ; the offset of the row
        SUBA.W    D6,A4                         ; back to the start of the pattern
        ADD.W     -qfPatRow(A6),D6
        AND.W     -qfPatVMask(A6),D6            ; after the last row, the first one
        ADDA.W    D6,A4                         ; a word with a sign: a fault if the row is at $8000 or more
        SWAP      D6
        MOVE.W    -qfPatHPos(A6),D6
        ADDA.W    A3,A5
        SUBQ.W    #1,-qbHeight(A6)
        BNE.S     BitBlt.ROWLOOP
GOHOME_BitBlt:
        RTS
NXTPAT_BitBlt:
        ; After a row from a small pattern.
        ADDQ.W    #1,D7
        ANDI.W    #$F,D7
        MOVE.L    ([-qfExPat.W,A6],D7.W*4),D6
        ADDA.W    A3,A5
        SUBQ.W    #1,-qbHeight(A6)
        BNE.S     BitBlt.ROWLOOP
        RTS
BltNextArith:
        ; After a row of an arithmetic mode or of BSLOHILITE.
        TST.B     -qbEndSwitch(A6)
        BEQ.S     BitBlt.NxtNewPat              ; small pattern
        BPL.S     BitBlt.NxtNewBigPat           ; large pattern
        ADDA.W    -qbSrcBump(A6),A4             ; source. D6 continues from the end of the row
        BRA.S     BitBlt.newCommon
BitBlt.NxtNewBigPat:
        MOVE.W    -qbPatPos(A6),D6
        SUBA.W    D6,A4
        ADD.W     -qfPatRow(A6),D6
        AND.W     -qfPatVMask(A6),D6
        ADDA.W    D6,A4                         ; a word with a sign: a fault if the row is at $8000 or more
        MOVE.W    D6,-qbPatPos(A6)
        BRA.S     BitBlt.newPatCommon
BitBlt.NxtNewPat:
        MOVE.W    -qbPatPos(A6),D1              ; the next row of a small pattern
        ADDQ.W    #1,D1
        ANDI.W    #$F,D1
        MOVE.W    D1,-qbPatPos(A6)
        LEA       ([-qfExPat.W,A6],D1.W*4),A4
BitBlt.newPatCommon:
        MOVE.L    -qbPatOffset(A6),D6           ; the offset of the first pixel in the pattern
BitBlt.newCommon:
        CLR.B     -qbDoneMid(A6)
        MOVE.W    -qbDstPixOff(A6),D0           ; only the low word: a fault if the loop goes to the left
        ADDA.W    2-qfDstRow(A6),A5             ; the loop does not change A5
        SUBQ.W    #1,-qbHeight(A6)
        BNE.W     BitBlt.ROWLOOP
        ADDQ.W    #4,SP                         ; remove the step
        RTS

;---------------------------------------------------------------------------------------------------
; BLEFT0                                                                                    $01B8A8
;
; Copies one row from right to left, without a shift. BitBlt selects it for srcCopy if source and
; destination are in the same rows, and the destination is more to the right. The first long word is
; the one at the right side. The long words between the first and the last one go without a mask, 2
; in each pass.
;
; In:    the registers of a loop, see BitBlt. A0 = -4, and the row has 2 long words or more
; Out:   to BEND0, which does the last long word
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:991-1027 (a later form)
; Map:   BLEFT0
;---------------------------------------------------------------------------------------------------
BLEFT0:
        MOVE.L    (A4),D0
        ADDA.W    A0,A4                         ; 4 bytes to the left
        AND.L     D1,D0
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long words
        SUBQ.W    #1,D2
        BEQ.S     BEND0                         ; only the last long word stays
        SUBA.W    A0,A4                         ; predecrement uses addresses that are 4 higher
        SUBA.W    A0,A5
        BRA.S     BLEFT0.LONE0
BLEFT0.LTWO0:
        MOVE.L    -(A4),-(A5)                   ; 2 long words or more stay
BLEFT0.LONE0:
        MOVE.L    -(A4),-(A5)                   ; 1 long word stays
        SUBQ.W    #2,D2
BLEFT0.LMORE0:
        BGT.S     BLEFT0.LTWO0                  ; 2 long words or more stay
        BEQ.S     BLEFT0.LONE0                  ; 1 stays
        ADDA.W    A0,A4                         ; back to the address of the last long word
        ADDA.W    A0,A5
        BRA.S     BEND0                         ; D2 is negative: BEND0 stops after one long word

;---------------------------------------------------------------------------------------------------
; BSETUP0                                                                                   $01B8D4
;
; Copies the rows from left to right, without a shift. BitBlt selects it for srcCopy with more than
; one long word in a row. Only the first row starts here. The routine puts the address of its loop
; into A1, and BitBlt jumps to it for the subsequent rows. A2 gets the entry for the full long
; words: COPYBIG, or for 15 or less a position in COPY32.
;
; In:    the registers of a loop, see BitBlt
; Out:   to BEND0, which does the last long word
; Uses:  D0-D2, A1, A2, A4, A5
; Apple: QuickDraw/BitBlt.a:1046 (a later form)
; Map:   BSETUP0
;---------------------------------------------------------------------------------------------------
BSETUP0:
        LEA       FAST0_BitBlt(PC),A1           ; the loop for each row
        LEA       COPYBIG(PC),A2                ; the copy routine for the full long words
        BRA.W     CALCLP
FAST0_BitBlt:
        MOVE.L    (A4)+,D0
        AND.L     D1,D0                         ; the first long word, with its mask
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     BEND0                         ; no full long words
        JSR       (A2)                          ; copies D2 long words
        MOVEQ     #-1,D2                        ; thus stop after the last long word

;---------------------------------------------------------------------------------------------------
; BEND0                                                                                     $01B8F6
;
; The entry of BMAIN0 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BMAIN0
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1259 (a later form)
; Map:   BEND0
;---------------------------------------------------------------------------------------------------
BEND0:
        AND.L     D5,D1                         ; the mask for the right side, and for one long word both masks

;---------------------------------------------------------------------------------------------------
; BMAIN0                                                                                    $01B8F8
;
; Does one row of the mode srcCopy, for black and white. In the mask, the source replaces the
; destination.
;
; BFEXTU gets 32 source bits from the bit offset in D6, thus the loop needs no shift. For an inverse
; mode, D7 is -1 and the EOR inverts the source.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1269-1313 (a later form, in 2 parts)
; Map:   BMAIN0
;---------------------------------------------------------------------------------------------------
BMAIN0:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        AND.L     D1,D0
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BMAIN0                        ; more full long words
        BEQ.S     BEND0                         ; now the last one
        BRA.W     NXTSRC_BitBlt
COPYBIG:
        ; Copies D2 long words from A4 to A5, 16 in each pass, for BSETUP0. It is a subroutine. The
        ; rest of 1 to 16 long words goes through a jump into COPY32.
        SUBI.W    #$10,D2
        BLE.S     BMAIN0.rest                   ; 16 or less stay
        BSR.S     COPY32
        BRA.S     COPYBIG
BMAIN0.rest:
        ADD.W     D2,D2                         ; D2 = the number of long words less 16, and each MOVE.L has 2 bytes of code
        NEG.W     D2                            ; jump over the MOVEs that are not necessary
BltCopyJump:
        JMP       COPY32(PC,D2.W)

;---------------------------------------------------------------------------------------------------
; COPY32                                                                                    $01B92A
;
; Copies an even number of words from 0 to 32 for BitBlt. The caller selects the number: it enters
; at one of the labels.
;
; In:    A4.L  source
;        A5.L  destination
; Out:   A4, A5  after the last word
; Uses:  A4, A5
; Name:  Apple, BitBlt.m.a:493
; Apple: QuickDraw/Classic/BitBlt.m.a:493-509
;---------------------------------------------------------------------------------------------------
COPY32:
        MOVE.L    (A4)+,(A5)+
BltCopy30:
        MOVE.L    (A4)+,(A5)+
BltCopy28:
        MOVE.L    (A4)+,(A5)+
BltCopy26:
        MOVE.L    (A4)+,(A5)+
BltCopy24:
        MOVE.L    (A4)+,(A5)+
BltCopy22:
        MOVE.L    (A4)+,(A5)+
BltCopy20:
        MOVE.L    (A4)+,(A5)+
BltCopy18:
        MOVE.L    (A4)+,(A5)+
BltCopy16:
        MOVE.L    (A4)+,(A5)+
BltCopy14:
        MOVE.L    (A4)+,(A5)+
BltCopy12:
        MOVE.L    (A4)+,(A5)+
BltCopy10:
        MOVE.L    (A4)+,(A5)+
BltCopy8:
        MOVE.L    (A4)+,(A5)+
BltCopy6:
        MOVE.L    (A4)+,(A5)+
BltCopy4:
        MOVE.L    (A4)+,(A5)+
BltCopy2:
        MOVE.L    (A4)+,(A5)+
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; BEND1                                                                                     $01B94C
;
; The entry of BMAIN1 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BMAIN1
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1325 (a later form)
; Map:   BEND1
;---------------------------------------------------------------------------------------------------
BEND1:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BMAIN1                                                                                    $01B94E
;
; Does one row of the mode srcOr, for black and white. Each 1 in the source sets the bit in the
; destination.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1336 (a later form)
; Map:   BMAIN1
;---------------------------------------------------------------------------------------------------
BMAIN1:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        AND.L     D1,D0
        OR.L      D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BMAIN1                        ; more full long words
        BEQ.S     BEND1                         ; now the last one
        BRA.W     NXTSRC_BitBlt

;---------------------------------------------------------------------------------------------------
; BEND2                                                                                     $01B968
;
; The entry of BMAIN2 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BMAIN2
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1373 (a later form)
; Map:   BEND2
;---------------------------------------------------------------------------------------------------
BEND2:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BMAIN2                                                                                    $01B96A
;
; Does one row of the mode srcXor. Each 1 in the source inverts the bit in the destination. This
; mode ignores the foreground and background colors.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1384 (a later form)
; Map:   BMAIN2
;---------------------------------------------------------------------------------------------------
BMAIN2:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        AND.L     D1,D0
        EOR.L     D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BMAIN2                        ; more full long words
        BEQ.S     BEND2                         ; now the last one
        BRA.W     NXTSRC_BitBlt

;---------------------------------------------------------------------------------------------------
; BEND3                                                                                     $01B984
;
; The entry of BMAIN3 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BMAIN3
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1421 (a later form)
; Map:   BEND3
;---------------------------------------------------------------------------------------------------
BEND3:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BMAIN3                                                                                    $01B986
;
; Does one row of the mode srcBic, for black and white. Each 1 in the source clears the bit in the
; destination.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1432 (a later form)
; Map:   BMAIN3
;---------------------------------------------------------------------------------------------------
BMAIN3:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        AND.L     D1,D0
        NOT.L     D0                            ; the bits that stay
        AND.L     D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BMAIN3                        ; more full long words
        BEQ.S     BEND3                         ; now the last one
        BRA.W     NXTSRC_BitBlt

;---------------------------------------------------------------------------------------------------
; BCEND0                                                                                    $01B9A2
;
; The entry of BCMAIN0 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BCMAIN0
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1478 (a later form)
; Map:   BCEND0
;---------------------------------------------------------------------------------------------------
BCEND0:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BCMAIN0                                                                                   $01B9A4
;
; Does one row of the mode srcCopy with colors. A pixel with all bits 1 becomes the foreground
; pixel, and a pixel with all bits 0 the background pixel.
;
; The routine does this for each bit: result = (source AND foreground) OR (NOT source AND
; background). Thus a pixel with ones and zeros gets some bits of each color.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1480-1573 (a later form)
; Map:   BCMAIN0
;---------------------------------------------------------------------------------------------------
BCMAIN0:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        MOVE.L    D0,-(SP)                      ; no data register is free
        NOT.L     D0
        AND.L     D4,D0                         ; background where the source is 0
        AND.L     D3,(SP)                       ; foreground where it is 1
        OR.L      (SP)+,D0
        AND.L     D1,D0
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BCMAIN0                       ; more full long words
        BEQ.S     BCEND0                        ; now the last one
        BRA.W     NXTSRC_BitBlt

;---------------------------------------------------------------------------------------------------
; BCEND1                                                                                    $01B9CE
;
; The entry of BCMAIN1 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BCMAIN1
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1590 (a later form)
; Map:   BCEND1
;---------------------------------------------------------------------------------------------------
BCEND1:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BCMAIN1                                                                                   $01B9D0
;
; Does one row of the mode srcOr with colors. Each 1 in the source gets the bit of the foreground
; color. The other bits of the destination stay.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1589-1624 (a later form, one loop for this mode and for srcBic)
; Map:   BCMAIN1
;---------------------------------------------------------------------------------------------------
BCMAIN1:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        AND.L     D1,D0
        NOT.L     D0
        AND.L     D0,(A5)                       ; clear the bits where the source is 1
        NOT.L     D0
        AND.L     D3,D0                         ; and put the foreground there
        OR.L      D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BCMAIN1                       ; more full long words
        BEQ.S     BCEND1                        ; now the last one
        BRA.W     NXTSRC_BitBlt

;---------------------------------------------------------------------------------------------------
; BCEND3                                                                                    $01B9F2
;
; The entry of BCMAIN3 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BCMAIN3
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1589 (a later form)
; Map:   BCEND3
;---------------------------------------------------------------------------------------------------
BCEND3:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BCMAIN3                                                                                   $01B9F4
;
; Does one row of the mode srcBic with colors. Each 1 in the source gets the bit of the background
; color. The other bits of the destination stay.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D2, A4, A5
; Apple: QuickDraw/BitBlt.a:1589-1624 (a later form, one loop for this mode and for srcOr)
; Map:   BCMAIN3
;---------------------------------------------------------------------------------------------------
BCMAIN3:
        BFEXTU    (A4){D6:32},D0
        ADDA.W    A0,A4
        EOR.L     D7,D0                         ; invert, if the mode says it
        AND.L     D1,D0
        NOT.L     D0
        AND.L     D0,(A5)                       ; clear the bits where the source is 1
        NOT.L     D0
        AND.L     D4,D0                         ; and put the background there
        OR.L      D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BCMAIN3                       ; more full long words
        BEQ.S     BCEND3                        ; now the last one
        BRA.W     NXTSRC_BitBlt

;---------------------------------------------------------------------------------------------------
; BLONG8                                                                                    $01BA16
;
; Does all the rows of the mode patCopy if a row is in one long word, for a small pattern. An
; example is a vertical line.
;
; In:    the registers of a loop, see BitBlt
;        A6.L  frame of StretchBits, with qbHeight and qfExPat
; Out:   to GOHOME_BitBlt, because all rows are complete
; Uses:  D0, D1, D3, D5-D7, A5
; Apple: QuickDraw/BitBlt.a:1651 (a later form)
; Map:   BLONG8
;---------------------------------------------------------------------------------------------------
BLONG8:
        MOVE.W    -qbHeight(A6),D3
        SUBQ.W    #1,D3
        AND.L     D5,D1                         ; both masks
        MOVE.L    D1,D5
        NOT.L     D5                            ; D5 = the bits that stay
BLONG8.LONG8:
        AND.L     D1,D6
        MOVE.L    (A5),D0
        AND.L     D5,D0
        OR.L      D6,D0
        MOVE.L    D0,(A5)+
        ADDA.W    A3,A5
        ADDQ.W    #1,D7                         ; the next row of the pattern
        ANDI.W    #$F,D7                        ; after row 15, row 0
        MOVE.L    ([-qfExPat.W,A6],D7.W*4),D6
        DBF       D3,BLONG8.LONG8
        BRA.W     GOHOME_BitBlt

;---------------------------------------------------------------------------------------------------
; BSETUP8                                                                                   $01BA42
;
; Fills the rows with a small pattern, mode patCopy, if a row has more than one long word. Only the
; first row starts here. The routine puts its loop into A1 for the subsequent rows, and into A2 the
; entry for the full long words: the code at .fillBig, or for 15 or less a position in FILL32.
;
; CALCLP also serves BSETUP0 and BSETUP10. The count of the long words is the same in each
; row, thus the entry is necessary only one time.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTPAT_BitBlt for the next row
; Uses:  D0-D2, D6, D7, A1, A2, A5
; Apple: QuickDraw/BitBlt.a:1737 (a later form)
; Map:   BSETUP8
;---------------------------------------------------------------------------------------------------
BSETUP8:
        LEA       BSETUP8.FAST8(PC),A1          ; the loop for each row
        LEA       BSETUP8.fillBig(PC),A2        ; the fill routine for the full long words
CALCLP:
        CMPI.W    #$10,D2
        BGT.S     BSETUP8.start                 ; 16 full long words or more: A2 stays
        ; A2 = the place in the table of 16 instructions that leaves D2 - 1 of them before its RTS.
        ; The table starts $12 bytes after the address in A2, and $34 = $12 + 2 * 16 + 2.
        ADDA.W    #$34,A2
        SUBA.W    D2,A2
        SUBA.W    D2,A2
BSETUP8.start:
        JMP       (A1)                          ; the first row
BSETUP8.FAST8:
        MOVE.L    D6,D0                         ; the first long word, with its mask
        AND.L     D1,D0
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        SUBQ.W    #1,D2
        BEQ.S     BSETUP8.END8                  ; no full long words
        JSR       (A2)                          ; fills D2 long words
BSETUP8.END8:
        MOVE.L    D5,D1                         ; the last long word, with its mask
        AND.L     D1,D6                         ; the next row gets a new D6
        NOT.L     D1
        AND.L     (A5),D1
        OR.L      D1,D6
        MOVE.L    D6,(A5)+
        BRA.W     NXTPAT_BitBlt
BSETUP8.fillBig:
        SUBI.W    #$10,D2                       ; a subroutine: 16 long words in each pass
        BLE.S     BSETUP8.rest                  ; 16 or less stay
        BSR.S     FILL32
        BRA.S     BSETUP8.fillBig
BSETUP8.rest:
        ADD.W     D2,D2
        NEG.W     D2                            ; jump over the MOVEs that are not necessary, as in COPYBIG
BltFillJump:
        JMP       FILL32(PC,D2.W)

;---------------------------------------------------------------------------------------------------
; FILL32                                                                                    $01BA8E
;
; Fills an even number of words from 0 to 32 with the pattern. The caller selects the number: it
; enters at one of the labels.
;
; In:    D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  A5
; Name:  Apple, BitBlt.m.a:661
; Apple: QuickDraw/Classic/BitBlt.m.a:661-677
;---------------------------------------------------------------------------------------------------
FILL32:
        MOVE.L    D6,(A5)+
BltFill30:
        MOVE.L    D6,(A5)+
BltFill28:
        MOVE.L    D6,(A5)+
BltFill26:
        MOVE.L    D6,(A5)+
BltFill24:
        MOVE.L    D6,(A5)+
BltFill22:
        MOVE.L    D6,(A5)+
BltFill20:
        MOVE.L    D6,(A5)+
BltFill18:
        MOVE.L    D6,(A5)+
BltFill16:
        MOVE.L    D6,(A5)+
BltFill14:
        MOVE.L    D6,(A5)+
BltFill12:
        MOVE.L    D6,(A5)+
BltFill10:
        MOVE.L    D6,(A5)+
BltFill8:
        MOVE.L    D6,(A5)+
BltFill6:
        MOVE.L    D6,(A5)+
BltFill4:
        MOVE.L    D6,(A5)+
BltFill2:
        MOVE.L    D6,(A5)+
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; BEND9                                                                                     $01BAB0
;
; The entry of BMAIN9 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BMAIN9
; Uses:  D0-D2, D6, D7, A5
; Apple: QuickDraw/BitBlt.a:2009 (a later form)
; Map:   BEND9
;---------------------------------------------------------------------------------------------------
BEND9:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BMAIN9                                                                                    $01BAB2
;
; Does one row of the mode patOr with a small pattern. Each 1 in the pattern gets the bit of the
; foreground color. The other bits of the destination stay.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTPAT_BitBlt for the next row
; Uses:  D0-D2, D6, D7, A5
; Apple: QuickDraw/BitBlt.a:2010 (a later form)
; Map:   BMAIN9
;---------------------------------------------------------------------------------------------------
BMAIN9:
        AND.L     D6,D1                         ; the ones of the pattern
        MOVE.L    D1,D0
        AND.L     D3,D0                         ; in the foreground color
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BMAIN9                        ; more full long words
        BEQ.S     BEND9                         ; now the last one
        BRA.W     NXTPAT_BitBlt

;---------------------------------------------------------------------------------------------------
; BSETUP10                                                                                  $01BACC
;
; Inverts the rows where a small pattern is 1, mode patXor, if a row has more than one long word.
; Only the first row starts here. As in BSETUP8, A1 gets the loop, and A2 the entry for the full
; long words: XORBIG, or a place in XOR32.
;
; In:    the registers of a loop, see BitBlt
; Out:   to BEND10, which does the last long word
; Uses:  D0-D2, D6, D7, A1, A2, A5
; Apple: QuickDraw/BitBlt.a:2068 (a later form)
; Map:   BSETUP10
;---------------------------------------------------------------------------------------------------
BSETUP10:
        LEA       BSETUP10.FAST10(PC),A1        ; the loop for each row
        LEA       XORBIG(PC),A2                 ; the routine for the full long words
        BRA.W     CALCLP
BSETUP10.FAST10:
        MOVE.L    D6,D0                         ; the first long word, with its mask
        AND.L     D1,D0
        EOR.L     D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long words
        SUBQ.W    #1,D2
        BEQ.S     BEND10                        ; no full long words
        JSR       (A2)                          ; inverts D2 long words. D2 has no use after this
        MOVEQ     #-1,D2

;---------------------------------------------------------------------------------------------------
; BEND10                                                                                    $01BAE8
;
; Does the last long word of a row for BSETUP10, or a row in one long word. The mode is patXor with
; a small pattern.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTPAT_BitBlt for the next row
; Uses:  D0-D2, D6, D7, A5. D0 changes only for a row of more than one long word, which starts in
;        BSETUP10
; Apple: QuickDraw/BitBlt.a:2030 (there only for rows of one long)
; Map:   BEND10
;---------------------------------------------------------------------------------------------------
BEND10:
        AND.L     D5,D1                         ; the mask for the right side
        AND.L     D1,D6                         ; the next row gets a new D6
        EOR.L     D6,(A5)+
        BRA.W     NXTPAT_BitBlt
XORBIG:
        ; Inverts D2 long words with the pattern, 16 in each pass, for BSETUP10. It is a subroutine.
        SUBI.W    #$10,D2
        BLE.S     BEND10.rest                   ; 16 or less stay
        BSR.S     XOR32
        BRA.S     XORBIG
BEND10.rest:
        ADD.W     D2,D2
        NEG.W     D2                            ; jump over the EORs that are not necessary, as in COPYBIG
BltXorJump:
        JMP       XOR32(PC,D2.W)

;---------------------------------------------------------------------------------------------------
; XOR32                                                                                     $01BB04
;
; Inverts an even number of words from 0 to 32 where the pattern is 1. The caller selects the
; number: it enters at one of the labels.
;
; In:    D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  A5
; Name:  Apple, BitBlt.m.a:751
; Apple: QuickDraw/Classic/BitBlt.m.a:751-767
;---------------------------------------------------------------------------------------------------
XOR32:
        EOR.L     D6,(A5)+
BltXor30:
        EOR.L     D6,(A5)+
BltXor28:
        EOR.L     D6,(A5)+
BltXor26:
        EOR.L     D6,(A5)+
BltXor24:
        EOR.L     D6,(A5)+
BltXor22:
        EOR.L     D6,(A5)+
BltXor20:
        EOR.L     D6,(A5)+
BltXor18:
        EOR.L     D6,(A5)+
BltXor16:
        EOR.L     D6,(A5)+
BltXor14:
        EOR.L     D6,(A5)+
BltXor12:
        EOR.L     D6,(A5)+
BltXor10:
        EOR.L     D6,(A5)+
BltXor8:
        EOR.L     D6,(A5)+
BltXor6:
        EOR.L     D6,(A5)+
BltXor4:
        EOR.L     D6,(A5)+
BltXor2:
        EOR.L     D6,(A5)+
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; BEND11                                                                                    $01BB26
;
; The entry of BMAIN11 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BMAIN11
; Uses:  D0-D2, D6, D7, A5
; Apple: QuickDraw/BitBlt.a:2135 (a later form)
; Map:   BEND11
;---------------------------------------------------------------------------------------------------
BEND11:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BMAIN11                                                                                   $01BB28
;
; Does one row of the mode patBic with a small pattern. Each 1 in the pattern gets the bit of the
; background color. The other bits of the destination stay.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTPAT_BitBlt for the next row
; Uses:  D0-D2, D6, D7, A5
; Apple: QuickDraw/BitBlt.a:2136 (a later form)
; Map:   BMAIN11
;---------------------------------------------------------------------------------------------------
BMAIN11:
        AND.L     D6,D1                         ; the ones of the pattern
        MOVE.L    D1,D0
        AND.L     D4,D0                         ; in the background color
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BMAIN11                       ; more full long words
        BEQ.S     BEND11                        ; now the last one
        BRA.W     NXTPAT_BitBlt

;---------------------------------------------------------------------------------------------------
; BXLONG8                                                                                   $01BB42
;
; Does all the rows of the mode patCopy if a row is in one long word, for a large pattern. The
; pattern is a block of pixels in the depth of the destination. Its width and height are powers of
; 2. The offset of a row is a word with a sign: from $8000 on, the routine reads before the
; pattern, as RXMASK8 does.
;
; In:    the registers of a loop, see BitBlt
;        A6.L  frame of StretchBits, with qfPatRow, qfPatVMask and qbHeight
; Out:   to GOHOME_BitBlt, because all rows are complete
; Uses:  D0-D3, D5-D7, A0, A4, A5
; Apple: QuickDraw/BitBlt.a:2162 (a later form)
; Map:   BXLONG8
;---------------------------------------------------------------------------------------------------
BXLONG8:
        MOVEA.W   -qfPatRow(A6),A0
        MOVE.W    -qfPatVMask(A6),D2
        MOVE.W    -qbHeight(A6),D3
        SUBQ.W    #1,D3
        AND.L     D5,D1                         ; both masks
        MOVE.L    D1,D5
        NOT.L     D5                            ; D5 = the bits that stay
        ; A4 = the start of the pattern, plus the offset in the row. D6 = the offset of the row.
        ADDA.W    D6,A4
        SWAP      D6
        SUBA.W    D6,A4
BXLONG8.nextRow:
        MOVE.L    0(A4,D6.W),D7
        AND.L     D1,D7
        MOVE.L    (A5),D0
        AND.L     D5,D0
        OR.L      D7,D0
        MOVE.L    D0,(A5)+
        ADDA.W    A3,A5
        ADD.W     A0,D6                         ; the next row of the pattern
        AND.W     D2,D6                         ; after the last row, the first one
        DBF       D3,BXLONG8.nextRow
        BRA.W     GOHOME_BitBlt
BXEND8:
        AND.L     D5,D1                         ; the entry of BXMAIN8 for the last long word

;---------------------------------------------------------------------------------------------------
; BXMAIN8                                                                                   $01BB7A
;
; Does one row of the mode patCopy with a large pattern.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTBIGPAT_BitBlt for the next row
; Uses:  D0-D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2280-2307 (a later form)
; Map:   BXMAIN8
;---------------------------------------------------------------------------------------------------
BXMAIN8:
        MOVE.L    D1,D0
        AND.L     0(A4,D6.W),D0
        ADDQ.W    #4,D6                         ; the next long word of the pattern
        AND.W     D7,D6                         ; at the end of its row, start again
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BXMAIN8                       ; more full long words
        BEQ.S     BXEND8                        ; now the last one
        BRA.W     NXTBIGPAT_BitBlt

;---------------------------------------------------------------------------------------------------
; BXEND9                                                                                    $01BB98
;
; The entry of BXMAIN9 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BXMAIN9
; Uses:  D0-D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2316 (a later form)
; Map:   BXEND9
;---------------------------------------------------------------------------------------------------
BXEND9:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BXMAIN9                                                                                   $01BB9A
;
; Does one row of the mode patOr with a large pattern. Each 1 in the pattern gets the bit of the
; foreground color. The other bits of the destination stay.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTBIGPAT_BitBlt for the next row
; Uses:  D0-D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2317 (a later form)
; Map:   BXMAIN9
;---------------------------------------------------------------------------------------------------
BXMAIN9:
        AND.L     0(A4,D6.W),D1                 ; the ones of the pattern
        ADDQ.W    #4,D6                         ; the next long word of the pattern
        AND.W     D7,D6                         ; at the end of its row, start again
        MOVE.L    D1,D0
        AND.L     D3,D0                         ; in the foreground color
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BXMAIN9                       ; more full long words
        BEQ.S     BXEND9                        ; now the last one
        BRA.W     NXTBIGPAT_BitBlt

;---------------------------------------------------------------------------------------------------
; BXEND10                                                                                   $01BBBA
;
; The entry of BXMAIN10 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BXMAIN10
; Uses:  D1, D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2339 (there only for rows of one long)
; Map:   BXEND10
;---------------------------------------------------------------------------------------------------
BXEND10:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BXMAIN10                                                                                  $01BBBC
;
; Does one row of the mode patXor with a large pattern. Each 1 in the pattern inverts the bit in the
; destination.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTBIGPAT_BitBlt for the next row
; Uses:  D1, D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2367 (a later form)
; Map:   BXMAIN10
;---------------------------------------------------------------------------------------------------
BXMAIN10:
        AND.L     0(A4,D6.W),D1
        ADDQ.W    #4,D6                         ; the next long word of the pattern
        AND.W     D7,D6                         ; at the end of its row, start again
        EOR.L     D1,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BXMAIN10                      ; more full long words
        BEQ.S     BXEND10                       ; now the last one
        BRA.W     NXTBIGPAT_BitBlt

;---------------------------------------------------------------------------------------------------
; BXEND11                                                                                   $01BBD2
;
; The entry of BXMAIN11 for the last long word of a row, or for a row in one long word.
;
; In:    the registers of a loop, see BitBlt
; Out:   as BXMAIN11
; Uses:  D0-D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2384 (a later form)
; Map:   BXEND11
;---------------------------------------------------------------------------------------------------
BXEND11:
        AND.L     D5,D1                         ; the mask for the right side

;---------------------------------------------------------------------------------------------------
; BXMAIN11                                                                                  $01BBD4
;
; Does one row of the mode patBic with a large pattern. Each 1 in the pattern gets the bit of the
; background color. The other bits of the destination stay.
;
; In:    the registers of a loop, see BitBlt
; Out:   to NXTBIGPAT_BitBlt for the next row
; Uses:  D0-D2, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:2385 (a later form)
; Map:   BXMAIN11
;---------------------------------------------------------------------------------------------------
BXMAIN11:
        AND.L     0(A4,D6.W),D1                 ; the ones of the pattern
        ADDQ.W    #4,D6                         ; the next long word of the pattern
        AND.W     D7,D6                         ; at the end of its row, start again
        MOVE.L    D1,D0
        AND.L     D4,D0                         ; in the background color
        NOT.L     D1                            ; the bits that stay
        AND.L     (A5),D1
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next long word
        SUBQ.W    #1,D2
        BGT.S     BXMAIN11                      ; more full long words
        BEQ.S     BXEND11                       ; now the last one
        BRA.W     NXTBIGPAT_BitBlt

;---------------------------------------------------------------------------------------------------
; BADDOVER                                                                                  $01BBF4
;
; Does one row of the mode addOver ($22 and $2A): the destination pixel gets the color nearest to
; the sum of source and destination. A sum above 65535 goes around to the low values.
;
; The 8 arithmetic loops are almost the same. A row has 3 parts: the first long word with its mask,
; the middle, and the last long word with its mask. qbDoneMid tells which parts are complete. Each
; pass of the loop does one pixel. BTRANSPARENT has the same 3 parts, but not the steps 2 to 4:
;
;     1. Get the source and the destination pixel with BFEXTU. If the mask has a 0 there, do
;     nothing.
;     2. Get the red, green and blue value of each from the color table of the device.
;     3. Calculate the 3 new values.
;     4. Put the high bits of each together, to an index of the inverse table of the device. This
;     table has the pixel for each color.
;     5. Write the pixel with BFINS.
;
; These are the registers:
;
;     D0.L  bit offset of the destination pixel    A0  the inverse table
;     D1.L  the mask                               A1  the color table, at the start of a row the
;     loop
;     D2.W  pixels in this part - 1                A4  the source or the pattern row
;     D5.W  bits for each color in the index       A5  the destination row
;     D6.L  bit offset of the source pixel         (SP).L  the step from pixel to pixel in bits,
;     negative = to the left
;     D7.L  bits in a pixel
;
; In:    the registers above
;        A6.L  frame of StretchBits, with qfColorTable, qfPatHMask, qbDoneMid,
;              qbPixInLong, qbLastMask and qbMidCount
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A1-A5
; Apple: QuickDraw/BitBlt.a:2515-2573 (a later form)
; Map:   BADDOVER
;---------------------------------------------------------------------------------------------------
BADDOVER:
        MOVEA.L   -qfColorTable(A6),A1          ; A1 = color 0 of the table, 8 bytes for each color
        TST.W     D2
        BGT.S     BADDOVER.loopTop              ; more than one long word
BADDOVER.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BADDOVER.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BADDOVER.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BADDOVER.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    (A2)+,D3                      ; red
        ADD.W     (A3)+,D3                      ; too large: the carry goes away
        ASL.L     D5,D3                         ; its high bits go into the high word
        MOVE.W    (A2)+,D3                      ; green
        ADD.W     (A3)+,D3
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; blue
        ADD.W     (A3)+,D3
        ASL.L     D5,D3
        SWAP      D3                            ; D3 = the index: red, green, blue
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BADDOVER.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BADDOVER.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BADDOVER.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BADDOVER.forceLast            ; no middle part: do the last long word
        BRA.S     BADDOVER.loopTop
BADDOVER.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.S     BADDOVER.lastMask
        MOVEA.L   $1B48,A1                      ; A1 = the loop again: trap $AB52: BADDOVER
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BADDPIN                                                                                   $01BC6A
;
; Does one row of the mode addPin ($21 and $29): the sum of source and destination, with a maximum
; for each color. The maximum is the color that _OpColor sets, or white in an old port.
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A6.L  frame of StretchBits, with the fields as in BADDOVER, and qfWeight
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A1-A5
; Apple: QuickDraw/BitBlt.a:2684-2761 (a later form)
; Map:   BADDPIN
;---------------------------------------------------------------------------------------------------
BADDPIN:
        MOVEA.L   -qfColorTable(A6),A1
        TST.W     D2
        BGT.S     BADDPIN.loopTop               ; more than one long word
BADDPIN.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BADDPIN.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BADDPIN.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BADDPIN.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    (A2)+,D3                      ; red
        ADD.W     (A3)+,D3
        BCS.S     BADDPIN.tooBigRed             ; above 65535
        CMP.W     4-qfWeight(A6),D3
        BLS.S     BADDPIN.notTooBigRed          ; not above the maximum
BADDPIN.tooBigRed:
        MOVE.W    4-qfWeight(A6),D3
BADDPIN.notTooBigRed:
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; green
        ADD.W     (A3)+,D3
        BCS.S     BADDPIN.tooBigGreen           ; above 65535
        CMP.W     2-qfWeight(A6),D3
        BLS.S     BADDPIN.notTooBigGreen
BADDPIN.tooBigGreen:
        MOVE.W    2-qfWeight(A6),D3
BADDPIN.notTooBigGreen:
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; blue
        ADD.W     (A3)+,D3
        BCS.S     BADDPIN.tooBigBlue            ; above 65535
        CMP.W     -qfWeight(A6),D3
        BLS.S     BADDPIN.notTooBigBlue
BADDPIN.tooBigBlue:
        MOVE.W    -qfWeight(A6),D3
BADDPIN.notTooBigBlue:
        ASL.L     D5,D3
        SWAP      D3                            ; D3 = the index: red, green, blue
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BADDPIN.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BADDPIN.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BADDPIN.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BADDPIN.forceLast             ; no middle part: do the last long word
        BRA.S     BADDPIN.loopTop
BADDPIN.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.W     BADDPIN.lastMask
        MOVEA.L   $1B44,A1                      ; A1 = the loop again: trap $AB51: BADDPIN
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BSUBOVER                                                                                  $01BD06
;
; Does one row of the mode subOver ($26 and $2E): the destination less the source. A difference
; below 0 goes around to the high values.
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A6.L  frame of StretchBits, with the fields as in BADDOVER
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A1-A5
; Apple: QuickDraw/BitBlt.a:2922 (a later form)
; Map:   BSUBOVER
;---------------------------------------------------------------------------------------------------
BSUBOVER:
        MOVEA.L   -qfColorTable(A6),A1
        TST.W     D2
        BGT.S     BSUBOVER.loopTop              ; more than one long word
BSUBOVER.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BSUBOVER.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BSUBOVER.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BSUBOVER.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    (A3)+,D3                      ; red
        SUB.W     (A2)+,D3
        ASL.L     D5,D3
        MOVE.W    (A3)+,D3                      ; green
        SUB.W     (A2)+,D3
        ASL.L     D5,D3
        MOVE.W    (A3)+,D3                      ; blue
        SUB.W     (A2)+,D3
        ASL.L     D5,D3
        SWAP      D3                            ; D3 = the index: red, green, blue
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BSUBOVER.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BSUBOVER.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BSUBOVER.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BSUBOVER.forceLast            ; no middle part: do the last long word
        BRA.S     BSUBOVER.loopTop
BSUBOVER.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.S     BSUBOVER.lastMask
        MOVEA.L   $1B58,A1                      ; A1 = the loop again: trap $AB56: BSUBOVER
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BSUBPIN                                                                                   $01BD7C
;
; Does one row of the mode subPin ($23 and $2B): the destination less the source, with a minimum for
; each color. The minimum is the color that _OpColor sets, or black in an old port.
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A6.L  frame of StretchBits, with the fields as in BADDOVER, and qfWeight
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A1-A5
; Apple: QuickDraw/BitBlt.a:3089 (a later form)
; Map:   BSUBPIN
;---------------------------------------------------------------------------------------------------
BSUBPIN:
        MOVEA.L   -qfColorTable(A6),A1
        TST.W     D2
        BGT.S     BSUBPIN.loopTop               ; more than one long word
BSUBPIN.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BSUBPIN.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BSUBPIN.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BSUBPIN.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    (A3)+,D3                      ; red
        SUB.W     (A2)+,D3
        BCS.S     BSUBPIN.tooBigRed             ; below 0
        CMP.W     4-qfWeight(A6),D3
        BCC.S     BSUBPIN.notTooBigRed          ; not below the minimum
BSUBPIN.tooBigRed:
        MOVE.W    4-qfWeight(A6),D3
BSUBPIN.notTooBigRed:
        ASL.L     D5,D3
        MOVE.W    (A3)+,D3                      ; green
        SUB.W     (A2)+,D3
        BCS.S     BSUBPIN.tooBigGreen           ; below 0
        CMP.W     2-qfWeight(A6),D3
        BCC.S     BSUBPIN.notTooBigGreen
BSUBPIN.tooBigGreen:
        MOVE.W    2-qfWeight(A6),D3
BSUBPIN.notTooBigGreen:
        ASL.L     D5,D3
        MOVE.W    (A3)+,D3                      ; blue
        SUB.W     (A2)+,D3
        BCS.S     BSUBPIN.tooBigBlue            ; below 0
        CMP.W     -qfWeight(A6),D3
        BCC.S     BSUBPIN.notTooBigBlue
BSUBPIN.tooBigBlue:
        MOVE.W    -qfWeight(A6),D3
BSUBPIN.notTooBigBlue:
        ASL.L     D5,D3
        SWAP      D3                            ; D3 = the index: red, green, blue
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BSUBPIN.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BSUBPIN.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BSUBPIN.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BSUBPIN.forceLast             ; no middle part: do the last long word
        BRA.S     BSUBPIN.loopTop
BSUBPIN.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.W     BSUBPIN.lastMask
        MOVEA.L   $1B4C,A1                      ; A1 = the loop again: trap $AB53: BSUBPIN
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BMAX                                                                                      $01BE18
;
; Does one row of the mode adMax ($25 and $2D). Each of red, green and blue gets the larger value of
; source and destination.
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A6.L  frame of StretchBits, with the fields as in BADDOVER
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A1-A5
; Apple: QuickDraw/BitBlt.a:3330 (a later form)
; Map:   BMAX
;---------------------------------------------------------------------------------------------------
BMAX:
        MOVEA.L   -qfColorTable(A6),A1
        TST.W     D2
        BGT.S     BMAX.loopTop                  ; more than one long word
BMAX.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BMAX.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BMAX.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BMAX.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    (A2)+,D3                      ; red
        CMP.W     (A3),D3
        BCC.S     BMAX.gotTheMaxRed             ; the source is larger or the same
        MOVE.W    (A3),D3
BMAX.gotTheMaxRed:
        ADDQ.W    #2,A3                         ; next: green
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; green
        CMP.W     (A3),D3
        BCC.S     BMAX.gotTheMaxGreen
        MOVE.W    (A3),D3
BMAX.gotTheMaxGreen:
        ADDQ.W    #2,A3                         ; next: blue
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; blue
        CMP.W     (A3),D3
        BCC.S     BMAX.gotTheMaxBlue
        MOVE.W    (A3),D3
BMAX.gotTheMaxBlue:
        ASL.L     D5,D3                         ; the 3 parts are complete
        SWAP      D3                            ; D3 = the index: red, green, blue
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BMAX.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BMAX.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BMAX.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BMAX.forceLast                ; no middle part: do the last long word
        BRA.S     BMAX.loopTop
BMAX.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.S     BMAX.lastMask
        MOVEA.L   $1B54,A1                      ; A1 = the loop again: trap $AB55: BMAX
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BMIN                                                                                      $01BE9E
;
; Does one row of the mode adMin ($27 and $2F). Each of red, green and blue gets the smaller value
; of source and destination.
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A6.L  frame of StretchBits, with the fields as in BADDOVER
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A1-A5
; Apple: QuickDraw/BitBlt.a:3524 (a later form)
; Map:   BMIN
;---------------------------------------------------------------------------------------------------
BMIN:
        MOVEA.L   -qfColorTable(A6),A1
        TST.W     D2
        BGT.S     BMIN.loopTop                  ; more than one long word
BMIN.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BMIN.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BMIN.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BMIN.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    (A2)+,D3                      ; red
        CMP.W     (A3),D3
        BLS.S     BMIN.gotTheMinRed             ; the source is smaller or the same
        MOVE.W    (A3),D3
BMIN.gotTheMinRed:
        ADDQ.W    #2,A3                         ; next: green
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; green
        CMP.W     (A3),D3
        BLS.S     BMIN.gotTheMinGreen
        MOVE.W    (A3),D3
BMIN.gotTheMinGreen:
        ADDQ.W    #2,A3                         ; next: blue
        ASL.L     D5,D3
        MOVE.W    (A2)+,D3                      ; blue
        CMP.W     (A3),D3
        BLS.S     BMIN.gotTheMinBlue
        MOVE.W    (A3),D3
BMIN.gotTheMinBlue:
        ASL.L     D5,D3                         ; the 3 parts are complete
        SWAP      D3                            ; D3 = the index: red, green, blue
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BMIN.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BMIN.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BMIN.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BMIN.forceLast                ; no middle part: do the last long word
        BRA.S     BMIN.loopTop
BMIN.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.S     BMIN.lastMask
        MOVEA.L   $1B5C,A1                      ; A1 = the loop again: trap $AB57: BMIN
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BAVG                                                                                      $01BF24
;
; Does one row of the mode blend ($20 and $28): the average of source and destination, with a weight
; for each color. The formula is (source * weight + destination * (65536 - weight)) / 65536. The
; weight is the color that _OpColor sets, or 1/2 in an old port. ColorMap makes it 1 or more.
;
; The loop keeps D0 on the stack as a word. When D0 comes back, its high word is 0. This is wrong if
; the loop goes to the left, because the offset is negative from the second long word on. The pixels
; of these long words go to addresses 8 KB higher. Apple names this fault
; (BitBlt.a:47-49).
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A6.L  frame of StretchBits, with the fields as in BADDOVER, and qfWeight,
;              qfNotWeight, qfInvSize and qfRtShift
; Out:   to BltNextArith for the next row
; Uses:  D0-D6, A1-A5
; Apple: QuickDraw/BitBlt.a:3716 (a later form)
; Map:   BAVG
;---------------------------------------------------------------------------------------------------
BAVG:
        MOVEA.L   -qfColorTable(A6),A1
        TST.W     D2
        BGT.S     BAVG.loopTop                  ; more than one long word
BAVG.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BAVG.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BAVG.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BAVG.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        LEA       0(A1,D3.W*8),A2
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        LEA       0(A1,D3.W*8),A3
        MOVE.W    D0,-(SP)                      ; only a word: the high word becomes 0
        MOVEQ     #2,D0                         ; 3 colors. The weights are in the order blue, green, red
        MOVE.W    -qfInvSize(A6),D4
        ADD.W     D4,D4                         ; the place of red in the index
        CLR.W     -(SP)                         ; (SP) = the index
BAVG.nextColor:
        MOVE.W    (A2)+,D3                      ; the source color
        MULU.W    (-qfWeight.W,A6,D0.W*2),D3
        MOVE.W    (A3)+,D5                      ; the destination color
        MULU.W    (-qfNotWeight.W,A6,D0.W*2),D5
        ADD.L     D5,D3
        SWAP      D3                            ; the high word = the average
        MOVE.W    -qfRtShift(A6),D5
        LSR.W     D5,D3                         ; keep only the bits for the index
        LSL.W     D4,D3                         ; to their place
        OR.W      D3,(SP)
        SUB.W     -qfInvSize(A6),D4             ; the place of the next color
        DBF       D0,BAVG.nextColor
        MOVE.W    (SP)+,D3                      ; D3 = the index: red, green, blue
        MOVE.W    (SP)+,D0
        MOVE.B    iTTable(A0,D3.W),D3           ; the pixel for this color
        BFINS     D3,(A5){D0:D7}
BAVG.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BAVG.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BAVG.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BAVG.forceLast                ; no middle part: do the last long word
        BRA.S     BAVG.loopTop
BAVG.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.W     BAVG.lastMask
        MOVEA.L   $1B40,A1                      ; A1 = the loop again: trap $AB50: BAVG
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BHILITE                                                                                   $01BFBE
;
; Does one row of the highlight for a pattern that is fully black. A background pixel becomes a
; pixel of the highlight color, and a highlight pixel a background pixel. The other pixels stay.
; Thus a second call gives the first picture again.
;
; The loop first compares full long words, because most of a selection is background. If a long word
; has other pixels, the routine does its pixels one by one, from right to left. If a long word is
; fully in the highlight color, the 2 colors change places in the registers. Thus the next long
; words of the same color are also fast. This is correct, because the operation is the same for the
; 2 colors.
;
; In:    D0.W  a background pixel      D4.L  a long word of background pixels
;        D5.W  a highlight pixel       A0    a long word of highlight pixels
;        D7.W  bits in a pixel         A2    32 - D7, the offset of the last pixel in a long word
;        D1, D2, A3, A5                as for each loop, see BitBlt
;        qbLastMask(A6)                the mask for the last long word
; Out:   to NXTSRC_BitBlt for the next row
; Uses:  D0-D6, A0, A4, A5
; Apple: QuickDraw/BitBlt.a:4114 (a later form)
; Map:   BHILITE
;---------------------------------------------------------------------------------------------------
BHILITE:
        SUBQ.W    #1,D2
        BMI.S     BHILITE.lastMask              ; the row has one long word
        BSR.S     hiliteMask                    ; the first long word, with its mask
        SUBQ.W    #1,D2
        BMI.S     BHILITE.fullMask              ; no middle part
BHILITE.nextLong:
        CMP.L     (A5),D4
        BNE.S     BHILITE.oneAtATime            ; not only background
BHILITE.midSwitch:
        MOVE.L    A0,(A5)+                      ; background becomes highlight
BHILITE.midLoop:
        DBF       D2,BHILITE.nextLong
BHILITE.fullMask:
        MOVEQ     #-1,D1                        ; the last long word
BHILITE.lastMask:
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
        BSR.S     hiliteMask
        BRA.W     NXTSRC_BitBlt
BHILITE.oneAtATime:
        CMPA.L    (A5),A0
        BEQ.S     BHILITE.switch                ; only highlight pixels
        MOVE.L    A2,D6
BHILITE.nextPixel:
        BFEXTU    (A5){D6:D7},D3                ; one pixel of the destination
        CMP.W     D3,D0
        BNE.S     BHILITE.tryNew                ; not background
        BFINS     D5,(A5){D6:D7}
        BRA.S     BHILITE.skipToNext
BHILITE.tryNew:
        CMP.W     D5,D3                         ; is it the highlight color?
        BNE.S     BHILITE.skipToNext            ; not the highlight color: it stays
        BFINS     D0,(A5){D6:D7}
BHILITE.skipToNext:
        SUB.W     D7,D6                         ; to the left
        BPL.S     BHILITE.nextPixel
        ADDQ.W    #4,A5
        BRA.S     BHILITE.midLoop
        ; Exchange the 2 colors: the pixels in D0 and D5 and the long words in D4 and A0. D4 has the
        ; background at this point, thus D5 gets it.
BHILITE.switch:
        BFEXTU    D4{0:D7},D5                   ; the two colors change places
        EXG       D4,A0
        BFEXTU    D4{0:D7},D0
        BRA.S     BHILITE.midSwitch             ; A0 = the new long word

;---------------------------------------------------------------------------------------------------
; hiliteMask                                                                                $01C00E
;
; Does one long word with a mask for BHILITE: the first or the last one of a row. If all pixels in
; the mask are background, it writes them in one step.
;
; Name:  Apple, BitBlt.a:4160
; In:    D1.L  the mask
;        the other registers of BHILITE
; Out:   A5    the next long word
; Uses:  D1, D3, D6, A5
; Apple: QuickDraw/BitBlt.a:4160-4195
;---------------------------------------------------------------------------------------------------
hiliteMask:
        MOVE.L    D4,D3                         ; the background in the mask
        AND.L     D1,D3
        MOVE.L    (A5),D6                       ; the destination in the mask
        AND.L     D1,D6
        CMP.L     D3,D6
        BNE.S     hiliteMask.oneAtATime         ; not only background
        MOVE.L    A0,D3                         ; the highlight color in the mask
        AND.L     D1,D3
        NOT.L     D1
        AND.L     (A5),D1                       ; the pixels out of the mask stay
        OR.L      D3,D1
        MOVE.L    D1,(A5)+
        RTS
hiliteMask.oneAtATime:
        MOVE.L    A2,D6                         ; the last pixel of the long word
hiliteMask.nextPixel:
        BFEXTU    D1{D6:D7},D3                  ; the mask of this pixel
        BEQ.S     hiliteMask.skipToNext         ; not in the mask
        BFEXTU    (A5){D6:D7},D3
        CMP.W     D3,D0
        BNE.S     hiliteMask.tryNew             ; not background
        BFINS     D5,(A5){D6:D7}
        BRA.S     hiliteMask.skipToNext
hiliteMask.tryNew:
        CMP.W     D5,D3                         ; is it the highlight color?
        BNE.S     hiliteMask.skipToNext         ; not the highlight color: it stays
        BFINS     D0,(A5){D6:D7}
hiliteMask.skipToNext:
        SUB.W     D7,D6                         ; to the left
        BPL.S     hiliteMask.nextPixel
        ADDQ.W    #4,A5
        RTS

;---------------------------------------------------------------------------------------------------
; BSLOHILITE                                                                                $01C04E
;
; Does one row of the highlight for a source, a large pattern, or a small pattern that is not fully
; black (modes $32 and $3A). Where the source pixel is not 0, a background pixel becomes a highlight
; pixel, and a highlight pixel a background pixel.
;
; There is a fault if the background pixel is not 0. The first instruction changes D4 from a long
; word of pixels to one pixel, and BitBlt loads D4 only one time. In the second row, the same
; instruction gets 0 from it. Thus all the rows after the first one use pixel 0 as the background.
; Apple names this fault (BitBlt.a:45-46).
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        D4.L  a long word of background pixels
;        D5.W  one highlight pixel
;        A6.L  frame of StretchBits, with the fields as in BADDOVER, but not qfColorTable
; Out:   to BltNextArith for the next row
; Uses:  D0-D4, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:4254 (a later form)
; Map:   BSLOHILITE
;---------------------------------------------------------------------------------------------------
BSLOHILITE:
        BFEXTU    D4{0:D7},D4                   ; D4 = one background pixel. The fault: from the second row on, this gives 0
        TST.W     D2
        BGT.S     BSLOHILITE.loopTop            ; more than one long word
BSLOHILITE.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BSLOHILITE.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BSLOHILITE.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BSLOHILITE.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        BEQ.S     BSLOHILITE.skip               ; the source has a 0: this pixel stays
        BFEXTU    (A5){D0:D7},D3                ; destination pixel
        CMP.W     D3,D4
        BNE.S     BSLOHILITE.tryNew             ; not background
        BFINS     D5,(A5){D0:D7}
        BRA.S     BSLOHILITE.skip
BSLOHILITE.tryNew:
        CMP.W     D5,D3                         ; is it the highlight color?
        BNE.S     BSLOHILITE.skip               ; not the highlight color: it stays
        BFINS     D4,(A5){D0:D7}
BSLOHILITE.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BSLOHILITE.loopTop
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BSLOHILITE.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BSLOHILITE.forceLast          ; no middle part: do the last long word
        BRA.S     BSLOHILITE.loopTop
BSLOHILITE.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.S     BSLOHILITE.lastMask
        BRA.W     BltNextArith

;---------------------------------------------------------------------------------------------------
; BTRANSPARENT                                                                              $01C0B0
;
; Does one row of the mode transparent ($24 and $2C). It copies the source pixels that are not the
; background color.
;
; To be fast, the loop looks at 32 source bits at a time. If all of them are background, it goes 32
; bits farther. This can go past the end of the part, and the code at .loopEnd then corrects the
; offsets.
;
; There are 2 faults. In a loop to the left, the 32 bits start at the current pixel and go to the
; right. If all of them are background, the loop goes 32 bits to the left. It does not draw the
; pixels between.
;
; The other fault is for a pattern. The 32 bits start at the offset of the pixel and can go past the
; end of the pattern row, but the pattern repeats from the start of its row. The routine then
; examines the wrong pixels. If these are all background, it does not draw the pixels at the start
; of the pattern row. Apple removed the test in 1990 (BitBlt.a:43).
;
; In:    the registers of an arithmetic loop, see BADDOVER
;        A2    32, or -32 to the left
;        A3    one background pixel
;        D4.L  a long word of background pixels
;        A6.L  frame of StretchBits, with the fields as in BADDOVER, but not qfColorTable,
;              and qbPixInLong1
; Out:   to BltNextArith for the next row
; Uses:  D0-D3, D6, A4, A5
; Apple: QuickDraw/BitBlt.a:4330 (a later form)
; Map:   BTRANSPARENT
;---------------------------------------------------------------------------------------------------
BTRANSPARENT:
        TST.W     D2
        BGT.S     BTRANSPARENT.loopTop          ; more than one long word
BTRANSPARENT.forceLast:
        ORI.B     #3,-qbDoneMid(A6)             ; the first long word and the middle are complete
BTRANSPARENT.lastMask:
        MOVE.W    -qbPixInLong(A6),D2
        AND.L     -qbLastMask(A6),D1            ; for one long word: both masks
BTRANSPARENT.loopTop:
        AND.W     -qfPatHMask(A6),D6            ; a pattern repeats. No effect for a source
        BFEXTU    (A4){D6:32},D3                ; 32 bits of the source
        CMP.L     D3,D4
        BEQ.S     BTRANSPARENT.skipLong         ; only background
        BFEXTU    D1{D0:D7},D3                  ; the mask for this pixel
        BEQ.S     BTRANSPARENT.skip
        BFEXTU    (A4){D6:D7},D3                ; source or pattern pixel
        CMPA.L    D3,A3
        BEQ.S     BTRANSPARENT.skip             ; the background pixel: do not copy it
        BFINS     D3,(A5){D0:D7}
BTRANSPARENT.skip:
        ADD.L     (SP),D6                       ; to the next pixel
        ADD.L     (SP),D0
        DBF       D2,BTRANSPARENT.loopTop
        BRA.S     BTRANSPARENT.loopEnd          ; D2 = -1
BTRANSPARENT.skipLong:
        ADD.L     A2,D6                         ; 32 bits farther, or back
        ADD.L     A2,D0
        SUB.W     -qbPixInLong1(A6),D2
        BGE.S     BTRANSPARENT.loopTop          ; more pixels in this part
        ; D2 is -1 if the part ended at its last pixel. For each pixel farther, go one pixel back.
BTRANSPARENT.loopEnd:
        ADDQ.W    #1,D2
        BEQ.S     BTRANSPARENT.noPixelAlign
        SUB.L     (SP),D6
        SUB.L     (SP),D0
        BRA.S     BTRANSPARENT.loopEnd
BTRANSPARENT.noPixelAlign:
        MOVEQ     #-1,D1                        ; no mask for the middle
        BSET      #0,-qbDoneMid(A6)             ; was the middle complete?
        BNE.S     BTRANSPARENT.midDone
        MOVE.W    -qbMidCount(A6),D2
        BMI.S     BTRANSPARENT.forceLast        ; no middle part: do the last long word
        BRA.S     BTRANSPARENT.loopTop
BTRANSPARENT.midDone:
        BSET      #1,-qbDoneMid(A6)             ; was this the last long word?
        BEQ.S     BTRANSPARENT.lastMask
        BRA.W     BltNextArith
        DC.B      '(c) Apple Computer Inc., 1983-1986' ; no code uses it
