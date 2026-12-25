; 0129FC-QDUtil.s
; QuickDraw: cursor calls, utilities, globals, ports (LCursor.a, Util.a, GrafAsm.a)
; $0129FC-$0131EC
;
; This is the first of the 10 files of QuickDraw, the part of the ROM that draws. The parts up to
; WHERE TO START are about all of QuickDraw. The last 3 parts are about this file.
;
; THE GLOBALS. The variables of QuickDraw are in the memory of the program. InitGraf puts the
; address of thePort into the long word at (A5). Thus the code gets the current port in 2 steps:
;
;     MOVEA.L   GrafGlobals(A5),A0      A0 = the globals
;     MOVEA.L   thePort(A0),A0          A0 = the current port
;
; The two names have the value 0, and many routines use only (A5) and (A0). The other globals are
; at negative offsets from thePort:
;
;     -8      white. Before it are black, gray, ltGray and dkGray (-$28), each with 8 bytes
;     -$6C    arrow, the standard cursor
;     -$7A    screenBits, the BitMap of the screen
;     -$7E    randSeed
;     -$82    wideOpen, the handle of a region with all coordinates. The region is at -$90
;     -$98    rgnMax, rgnIndex and rgnBuf: the points of the open region
;     -$A4    polyMax and thePoly: the open polygon
;     -$A8    patAlign, a change of the position of the patterns
;     -$B0    fontPtr, the output record of the Font Manager
;     -$B4    playIndex, and playPic at -$9C: the picture that DrawPicture plays
;
; DrText, DrawLine, DrawArc, BitBlt and RgnBlt use A5 for other data in their loops. They keep the
; A5 of the program in their stack frame.
;
; THE PORT. A port (GrafPort, 108 bytes) has a bitmap, 2 clip regions, the pen, the text values and
; the colors. The coordinates of a call are local: the top left of portBits.bounds has those of the
; first pixel of the bitmap. Most calls draw only in the area that the bitmap, visRgn and clipRgn
; have in common. If pnVis is negative, the standard routines do not draw. If picSave, rgnSave or
; polySave is not 0, a picture, a region or a polygon is open. OpenPicture, OpenRgn and OpenPoly
; also hide the pen. Thus the next calls do not draw on the screen. A call goes only into the
; record, if the record can contain it: a polygon has only lines.
;
; HOW A CALL DRAWS. The verb tells what to do with a shape: 0 = frame, 1 = paint, 2 = erase,
; 3 = invert, 4 = fill. PaintOval is an example:
;
;     1. PaintOval puts the verb into D0. CallOval adds it to the arguments and jumps to StdOval.
;     2. StdOval calls CheckPic, and records the oval if a picture is open. For the verb frame, it
;        also adds the outline to an open region. Arcs do not do this.
;     3. PushVerb selects the transfer mode and the pattern for the verb.
;     4. DrawArc draws. ColorMap changes the mode for the color plane. RSect calculates the
;        rectangle that can show, and ShieldCursor hides the cursor if it is there. Then DrawArc
;        draws the rows, but only in the clip area, and calls ShowCursor.
;
; Lines, text and CopyBits have no verb, but they also go through grafProcs and CheckPic.
;
; GRAFPROCS. A program can replace the standard routines. If grafProcs of the port is 0, step 1 gets
; the address of StdOval from the trap table in RAM. Thus a patch of the trap _StdOval also has an
; effect. If grafProcs is not 0, it points to a QDProcs record, and step 1 gets the address there.
; The record has 13 addresses: text, line, 6 shapes, bits, comment, text width, and the read and
; write of picture data. The callers do not examine an address, thus the program must supply all 13.
; SetStdProcs fills the record. DrawPicture also draws through grafProcs. CopyMask and ScrollRect do
; not, and CopyBits does this only if the destination is the bitmap of the port.
;
; WHO CHANGES THE PIXELS. The shapes, the text and the bits come to these routines:
;
;     BitBlt        a rectangle, with bits or a pattern
;     RgnBlt        the same through 3 regions. If the area is a rectangle, it calls BitBlt
;     StretchBits   bits with a new size. If the size is the same, it calls RgnBlt
;     DrawSlab      one row of a slanted line or of a curve
;     FASTLINE      a horizontal or vertical line of 1 pixel, in black or white
;     DrText        plain text. Other text goes through a buffer to StretchBits
;     CopyMask      bits through a mask bitmap
;
; THE MODULES.
;
;     0129FC-QDUtil.s       globals, ports, points, masks, DrawSlab
;     0131EC-QDText.s       text: StdText, StdTxMeas, DrText
;     013DD8-QDLines.s      the pen and the lines: StdLine, DrawLine, PutLine
;     0145EE-QDRects.s      rectangles: StdRect, PushVerb, RSect
;     0149F4-QDBitBlt.s     BitBlt and RgnBlt, and StdRRect for the round rectangles
;     015472-QDOvals.s      round rectangles, ovals, arcs, angles: DrawArc
;     0160F2-QDRegions.s    polygons and regions: RgnOp, SeekRgn, PackRgn. Also StdBits
;     0171C6-QDBitmaps.s    CopyBits, CopyMask, ScrollRect, PackBits, StretchBits
;     01804C-QDPictures.s   pictures: CheckPic, PutPicVerb, PicItem. Also the scale: MapPt
;     018DCC-Cursor.s       the cursor on the screen
;
; WHERE TO START. Read InitGraf and InitPort in this file. Then read FrameRect, CallRect, StdRect
; and FrRect in 0145EE-QDRects.s, which show the path of a call. Then read RgnBlt.
;
; THIS FILE has small routines, most of them without a relation:
;
;     - The cursor calls jump through vectors in low memory (JHideCursor to JCrsrObscure). The
;       start-up code sets these vectors to the routines in 018DCC-Cursor.s.
;     - The bit calls (BitNot to BitClr) and Random do not use the port.
;     - PortLong and PortWord write one field of the port for many calls, for example TextFont.
;     - MASKTAB has the masks for the left and right edge of a row. PatExpand makes 16 rows of 32
;       pixels from a pattern.
;     - NewHandle and SetHSize get the memory for regions and polygons. If there is not sufficient
;       memory, the system stops with error 25. The program gets no error code.
;     - From InitGraf on, there are the calls for ports, coordinates and points.
;
; COLOR. A color is a long word with one bit for each color plane. A port draws one plane, and
; colrBit is the number of its bit. InitPort sets it to 0. Bit 0 is 1 in black and 0 in white, thus
; ColorMap makes no change for these two colors.
;
; SLABS. DrawSlab draws one row between 2 coordinates. It makes the masks for the first and the last
; word, and jumps to the loop at A4. SlabMode gives a loop that uses a pattern and a mask row.
; FastSlabMode gives a loop for black, white or invert, for a clip area that is a rectangle.

;---------------------------------------------------------------------------------------------------
; InitCursor                                                                                $0129FC
;
; Makes the standard arrow the cursor and shows it. The arrow is in the QuickDraw globals of the
; application. The vector JInitCrsr goes to the cursor code. That code sets the level of the cursor
; to 0, thus all calls of HideCursor before this one have no effect.
;
; In:    (A5)  the address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/LCursor.m.a:39-49
;---------------------------------------------------------------------------------------------------
InitCursor:
        MOVEA.L   GrafGlobals(A5),A0
        PEA       arrow(A0)
        JSR       SetCursor(PC)
        MOVEA.L   JInitCrsr,A0
        JMP       (A0)                          ; on the SE this is $018E1E

;---------------------------------------------------------------------------------------------------
; SetCursor                                                                                 $012A0C
;
; Changes the image of the cursor. It makes 4 arguments from the Cursor record and calls the cursor
; code through the vector JSetCrsr.
;
; In:    4(SP).L  the address of a Cursor record: data, mask, hotSpot
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/LCursor.m.a:53-66
;---------------------------------------------------------------------------------------------------
SetCursor:
        MOVEA.L   4(SP),A0
        MOVE.L    hotSpot(A0),-(SP)
        MOVE.W    #$10,-(SP)                    ; the height: always 16 rows
        PEA       (A0)                          ; data
        PEA       mask(A0)
        MOVEA.L   JSetCrsr,A0
        JSR       (A0)                          ; removes its 14 bytes of arguments, on the SE this is $018F3C
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the argument
        RTS

;---------------------------------------------------------------------------------------------------
; HideCursor                                                                                $012A28
;
; Hides the cursor and subtracts 1 from its level. The work is in the cursor code, at the address in
; JHideCursor.
;
; In:    none
; Out:   none
; Uses:  no registers
; Apple: QuickDraw/Classic/LCursor.m.a:70-78
;---------------------------------------------------------------------------------------------------
HideCursor:
        ; JHideCursor goes on the stack as a return address, and the RTS jumps to it. Thus all
        ; registers keep their values.
        MOVE.L    JHideCursor,-(SP)
        RTS                                     ; a jump to the vector that changes no address register

;---------------------------------------------------------------------------------------------------
; ShowCursor                                                                                $012A2E
;
; Adds 1 to the level of the cursor, and shows the cursor when the level gets to 0. The work is in
; the cursor code, at the address in JShowCursor.
;
; In:    none
; Out:   none
; Uses:  no registers
; Apple: QuickDraw/Classic/LCursor.m.a:82-90
;---------------------------------------------------------------------------------------------------
ShowCursor:
        MOVE.L    JShowCursor,-(SP)
        RTS                                     ; a jump to the vector, as in HideCursor

;---------------------------------------------------------------------------------------------------
; ShieldCursor                                                                              $012A34
;
; Hides the cursor if it is in a rectangle where QuickDraw is about to draw. If the cursor is not
; there, it stays on the screen. In the two conditions the level decreases by 1, and the caller must
; call ShowCursor when it completes its work.
;
; In:    4(SP).L  the offset, a Point: top and left of the bounds, if the rectangle is in local
;        coordinates
;        8(SP).L  the address of the rectangle
; Out:   none. The routine removes the arguments
; Uses:  no registers
; Apple: QuickDraw/Classic/LCursor.m.a:94-118
;---------------------------------------------------------------------------------------------------
ShieldCursor:
        MOVEM.L   D0-D3/A0-A1,-(SP)
        MOVEA.L   $20(SP),A0                    ; the rectangle
        MOVEM.W   (A0)+,D0-D3                   ; D0-D3 = top, left, bottom, right
        LEA       $1C(SP),A1                    ; the offset
        ; Change the rectangle to global coordinates.
        SUB.W     (A1),D0                       ; subtract the vertical offset
        SUB.W     (A1)+,D2
        SUB.W     (A1),D1                       ; subtract the horizontal offset
        SUB.W     (A1),D3
        MOVE.W    D1,-(SP)                      ; left
        MOVE.W    D0,-(SP)                      ; top
        MOVE.W    D3,-(SP)                      ; right
        MOVE.W    D2,-(SP)                      ; bottom
        MOVEA.L   JShieldCursor,A0
        JSR       (A0)                          ; compares with CrsrRect, on the SE this is $018EFA
        MOVEM.L   (SP)+,D0-D3/A0-A1
        MOVE.L    (SP)+,(SP)                    ; remove the 2 arguments
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ObscureCursor                                                                             $012A64
;
; Hides the cursor until the mouse moves. The work is in the cursor code, at the address in
; JCrsrObscure.
;
; In:    none
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Classic/LCursor.m.a:122-130
;---------------------------------------------------------------------------------------------------
ObscureCursor:
        MOVEA.L   JCrsrObscure,A0
        JMP       (A0)                          ; on the SE this is $018DCC

;---------------------------------------------------------------------------------------------------
; BitNot                                                                                    $012A6A
;
; Gives the value with each bit inverted. All the work is on the stack.
;
; In:    4(SP).L  the value
; Out:   (SP).L  the result, in the space that the caller made below the argument
; Uses:  A0
; Apple: QuickDraw/Classic/Util.m.a:56-64
;---------------------------------------------------------------------------------------------------
BitNot:
        MOVEA.L   (SP)+,A0
        NOT.L     (SP)
        MOVE.L    (SP)+,(SP)                    ; from the argument to the result
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitAnd                                                                                    $012A72
;
; Gives the logical AND of 2 long words.
;
; In:    4(SP).L  value 2
;        8(SP).L  value 1
; Out:   (SP).L  the result
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Util.m.a:67-76
;
;---------------------------------------------------------------------------------------------------
BitAnd:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        AND.L     (SP)+,D0
        BRA.S     BitOpDone

;---------------------------------------------------------------------------------------------------
; BitXor                                                                                    $012A7A
;
; Gives the exclusive OR of 2 long words.
;
; In:    4(SP).L  value 2
;        8(SP).L  value 1
; Out:   (SP).L  the result
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Util.m.a:81-87
;---------------------------------------------------------------------------------------------------
BitXor:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVE.L    (SP)+,D1                      ; EOR cannot read memory, thus the value goes into a register
        EOR.L     D1,D0
        BRA.S     BitOpDone

;---------------------------------------------------------------------------------------------------
; BitOr                                                                                     $012A84
;
; Gives the logical OR of 2 long words.
;
; In:    4(SP).L  value 2
;        8(SP).L  value 1
; Out:   (SP).L  the result
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Util.m.a:92-97
;
;---------------------------------------------------------------------------------------------------
BitOr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        OR.L      (SP)+,D0
        BRA.S     BitOpDone

;---------------------------------------------------------------------------------------------------
; BitShift                                                                                  $012A8C
;
; Shifts a long word to the left or to the right. Zero bits go into the empty positions. The 68000
; uses the count modulo 64, thus a count from 32 to 63 gives 0.
;
; In:    4(SP).W  the count: positive = left, negative = right
;        6(SP).L  the value
; Out:   (SP).L  the result
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Util.m.a:102-117
;---------------------------------------------------------------------------------------------------
BitShift:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        BPL.S     BitShift.left                 ; positive: to the left
        NEG.W     D1
        MOVE.L    (SP)+,D0
        LSR.L     D1,D0
        BRA.S     BitOpDone
BitShift.left:
        MOVE.L    (SP)+,D0
        LSL.L     D1,D0
BitOpDone:
        MOVE.L    D0,(SP)                       ; the end of BitAnd, BitXor, BitOr and BitShift
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitTst                                                                                    $012AA2
;
; Gives the value of a bit in memory. Bit 0 is the most significant bit of the first byte, the
; opposite of the 68000 order. Thus the bit number can be a pixel number in a row.
;
; In:    4(SP).L  the bit number, can be larger than 7 or negative
;        8(SP).L  the address of the first byte
; Out:   (SP).B  the value of the bit, 0 or 1
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:120-131
;---------------------------------------------------------------------------------------------------
BitTst:
        BSR.S     SHARE                         ; D0 = bit, D1 = byte offset, A0 = return address
        MOVEA.L   (SP)+,A1
        BTST      D0,0(A1,D1.L)
        SNE       (SP)
        NEG.B     (SP)                          ; -1 becomes 1, the TRUE of Pascal
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitSet                                                                                    $012AB0
;
; Sets a bit in memory. The bit number is as in BitTst.
;
; In:    4(SP).L  the bit number
;        8(SP).L  the address of the first byte
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:134-141
;
;---------------------------------------------------------------------------------------------------
BitSet:
        BSR.S     SHARE
        MOVEA.L   (SP)+,A1
        BSET      D0,0(A1,D1.L)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitClr                                                                                    $012ABA
;
; Clears a bit in memory. The bit number is as in BitTst.
;
; In:    4(SP).L  the bit number
;        8(SP).L  the address of the first byte
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:144-151
;
;---------------------------------------------------------------------------------------------------
BitClr:
        BSR.S     SHARE
        MOVEA.L   (SP)+,A1
        BCLR      D0,0(A1,D1.L)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SHARE                                                                                     $012AC4
;
; Gets the arguments of BitTst, BitSet and BitClr. It changes the bit number into a byte offset and
; a 68000 bit number. The address of the byte stays on the stack.
;
; In:    4(SP).L  the return address of the application
;        8(SP).L  the bit number, from the most significant bit
; Out:   A0.L  the return address of the application
;        D1.L  the byte offset, can be negative
;        D0.W  the bit number for BTST, BSET and BCLR
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:154-161
;---------------------------------------------------------------------------------------------------
SHARE:
        MOVEA.L   (SP)+,A1                      ; the return into BitTst, BitSet or BitClr
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #3,D1                         ; divide by 8, negative numbers go down
        NOT.W     D0                            ; the low 3 bits become 7 - n, BTST ignores the other bits
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; Random                                                                                    $012AD2
;
; Gives a pseudorandom integer from -32767 to 32767. The routine multiplies randSeed by 16807 and
; keeps the remainder of a division by 2^31 - 1. The result is the low word of the new seed.
;
; The product has 46 bits, and the 68000 has no division for that. But 2^31 is 1 modulo 2^31 - 1.
; Thus the routine adds the bits above bit 30 to the bits below them, and no division is necessary.
;
; In:    randSeed  the seed, from 1 to 2^31 - 2
; Out:   4(SP).W  the result, in the space that the caller made
;        randSeed  the new seed
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/Util.m.a:165-224
;---------------------------------------------------------------------------------------------------
Random:
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.W    #$41A7,D0                     ; 16807 = 7^5
        ; Multiply the seed by 16807 in 2 parts.
        MOVE.W    D0,D2
        MULU.W    randSeed+2(A0),D0             ; D0 = low product
        MOVE.L    D0,D1
        CLR.W     D1
        SWAP      D1
        MULU.W    randSeed(A0),D2
        ADD.L     D1,D2                         ; D2 = the product without its low 16 bits
        ; Divide the product into the bits above bit 30 and the bits below.
        MOVE.L    D2,D1
        ADD.L     D1,D1                         ; with the SWAP, a shift by 15 to the right
        CLR.W     D1
        SWAP      D1                            ; D1 = the bits from bit 31 up
        ; Add the 2 parts modulo 2^31 - 1.
        ANDI.L    #$FFFF,D0                     ; bits 0-15
        SUBI.L    #$7FFFFFFF,D0                 ; subtract 2^31 - 1 first, thus the sum has no overflow
        ANDI.L    #$7FFF,D2                     ; bits 16-30
        SWAP      D2
        ADD.L     D1,D2
        ADD.L     D2,D0                         ; D0 = the sum - (2^31 - 1)
        BPL.S     Random.update                 ; the subtraction was correct
        ADDI.L    #$7FFFFFFF,D0
Random.update:
        MOVE.L    D0,randSeed(A0)
        CMPI.W    #-$8000,D0
        BNE.S     Random.result                 ; not -32768
        CLR.W     D0                            ; -32768 becomes 0: the range is symmetrical
Random.result:
        MOVE.W    D0,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ForeColor                                                                                 $012B24
;
; Sets the foreground color of the current port.
;
; In:    4(SP).L  the color
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:228-235
;---------------------------------------------------------------------------------------------------
ForeColor:
        MOVEQ     #fgColor,D0
        BRA.S     PortLong

;---------------------------------------------------------------------------------------------------
; BackColor                                                                                 $012B28
;
; Sets the background color of the current port. The code continues in PortLong.
;
; In:    4(SP).L  the color
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:238-246
;---------------------------------------------------------------------------------------------------
BackColor:
        MOVEQ     #bkColor,D0

;---------------------------------------------------------------------------------------------------
; PortLong                                                                                  $012B2A
;
; Writes a long word into a field of the current port. It is the end of ForeColor and BackColor.
;
; In:    D0.W  the offset of the field in the port
;        4(SP).L  the value
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Util.m.a:250-258
;---------------------------------------------------------------------------------------------------
PortLong:
        MOVEA.L   (SP)+,A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    (SP)+,0(A0,D0.W)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; ColorBit                                                                                  $012B36
;
; Selects the color plane that QuickDraw draws for the current port. ColorMap uses the field. The
; code continues in PortWord.
;
; In:    4(SP).W  the bit number in fgColor and bkColor
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:261-267
;---------------------------------------------------------------------------------------------------
ColorBit:
        MOVEQ     #colrBit,D0

;---------------------------------------------------------------------------------------------------
; PortWord                                                                                  $012B38
;
; Writes a word into a field of the current port. It is the end of ColorBit, GrafDevice, TextFont,
; TextMode, TextSize and PenMode.
;
; In:    D0.W  the offset of the field in the port
;        4(SP).W  the value
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Util.m.a:271-279
;---------------------------------------------------------------------------------------------------
PortWord:
        MOVEA.L   (SP)+,A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    (SP)+,0(A0,D0.W)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; GetMaskTab                                                                                $012B44
;
; Gives the address of the mask tables. Thus a program can use them in the ROM.
;
; In:    none
; Out:   A0.L  the address of MASKTAB
; Uses:  A0
; Apple: QuickDraw/Classic/Util.m.a:283-293
;
;---------------------------------------------------------------------------------------------------
GetMaskTab:
        LEA       MASKTAB(PC),A0
        RTS

;---------------------------------------------------------------------------------------------------
; LeftMask                                                                                  $012B4A
;
; Gives the mask for the left edge of a row: the pixel at the coordinate and all pixels to its right
; in the same word.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a:295-299
;---------------------------------------------------------------------------------------------------
LeftMask:
        ANDI.W    #$F,D0                        ; the position in the word
        ADD.W     D0,D0                         ; 2 bytes for each mask
        MOVE.W    LeftMaskTab(PC,D0.W),D0
        RTS

;---------------------------------------------------------------------------------------------------
; RightMask                                                                                 $012B56
;
; Gives the mask for the right edge of a row: all pixels of the word to the left of the coordinate.
; The pixel at the coordinate is not in the mask, because a right edge is not part of a rectangle.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask, 0 if the coordinate is the first pixel of a word
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a:302-305
;
;---------------------------------------------------------------------------------------------------
RightMask:
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        MOVE.W    MASKTAB(PC,D0.W),D0
        RTS

;---------------------------------------------------------------------------------------------------
; BitMask                                                                                   $012B62
;
; Gives the mask for one pixel. No code in this ROM calls it.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a:307-310
;---------------------------------------------------------------------------------------------------
BitMask:
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        MOVE.W    BitMask.bitMasks(PC,D0.W),D0
        RTS
MASKTAB:
        ; The mask tables. Each has one word for each of the 16 pixels of a word. DrawSlab finds the
        ; left masks at $20 from MASKTAB.
        ; right masks: the first 0 to 15 pixels
        DC.W      $0000,$8000,$C000,$E000,$F000,$F800,$FC00,$FE00
        DC.W      $FF00,$FF80,$FFC0,$FFE0,$FFF0,$FFF8,$FFFC,$FFFE
LeftMaskTab:
        ; left masks: all pixels from 0 to 15 on
        DC.W      $FFFF,$7FFF,$3FFF,$1FFF,$0FFF,$07FF,$03FF,$01FF
        DC.W      $00FF,$007F,$003F,$001F,$000F,$0007,$0003,$0001
BitMask.bitMasks:
        ; one pixel, from 0 to 15
        DC.W      $8000,$4000,$2000,$1000,$0800,$0400,$0200,$0100
        DC.W      $0080,$0040,$0020,$0010,$0008,$0004,$0002,$0001

;---------------------------------------------------------------------------------------------------
; PatExpand                                                                                 $012BCE
;
; Makes a buffer of 16 rows of 32 pixels from a pattern of 8 by 8 pixels. Then one long word is
; sufficient for each row on the screen. The pattern stays in position relative to the port, as
; patAlign and the offset tell.
;
; If patStretch in the port is 2, each pixel becomes 2 by 2 pixels. If patStretch is -2, only 1 of
; these 4 pixels gets the value, and the other 3 are white. All other values give the usual pattern.
;
; In:    A0.L  the address of the pattern
;        A1.L  the buffer, 64 bytes
;        D2.W  the horizontal offset from global to local coordinates
;        D7.B  -1 = invert the pattern, 0 = do not
; Out:   the buffer
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:330-447
;---------------------------------------------------------------------------------------------------
PatExpand:
        LINK.W    A6,#-$10                      ; space for 2 copies of the pattern
        MOVE.L    A4,-(SP)
        MOVEA.L   GrafGlobals(A5),A4
        MOVEQ     #7,D0
        AND.W     patAlign(A4),D0
        BEQ.S     PatExpand.rowsOK              ; no vertical offset
        ; Move the pattern up: put 2 copies in sequence, and start at the offset.
        MOVE.L    (A0),-pexCopies(A6)
        MOVE.L    (A0)+,8-pexCopies(A6)
        MOVE.L    (A0),4-pexCopies(A6)
        MOVE.L    (A0),12-pexCopies(A6)
        LEA       -pexCopies(A6),A0
        ADDA.W    D0,A0                         ; start in copy 1, the 8 rows can go into copy 2
PatExpand.rowsOK:
        ADD.W     patAlign+h(A4),D2
        MOVEQ     #7,D1                         ; the counter for 8 rows, and the mask for modulo 8
        AND.W     D1,D2
        MOVEA.L   thePort(A4),A4
        MOVE.W    patStretch(A4),D0
        CMPI.W    #2,D0
        BEQ.S     PatExpand.double              ; each pixel becomes 2 by 2
        CMPI.W    #-2,D0
        BEQ.S     PatExpand.thin                ; the same, but only one pixel in 4 gets the value
        ; The usual pattern: the row contains the 8 pixels 4 times.
PatExpand.normal:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0                         ; invert, if the mode tells it
        ROL.B     D2,D0                         ; turn the row to its horizontal position
        MOVE.B    D0,(A1)+
        MOVE.B    D0,(A1)+
        MOVE.W    -2(A1),(A1)+                  ; the row is 4 bytes long
        MOVE.L    -4(A1),$1C(A1)                ; rows 8-15 are the same as rows 0-7
        DBF       D1,PatExpand.normal
        BRA.S     PatExpand.done
        ; Size 2 by 2: a table changes 4 pixels into 8.
PatExpand.double:
        CLR.W     D0                            ; the high byte of the index must be 0
PatExpand.doubleRow:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0                         ; the left 4 pixels
        MOVE.B    PatExpand.doubleTab(PC,D0.W),(A1)+ ; become 8 pixels
        MOVEQ     #$F,D0
        AND.B     (SP)+,D0                      ; the right 4 pixels
        MOVE.B    PatExpand.doubleTab(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        MOVE.L    -4(A1),(A1)+                  ; the next row is the same
        DBF       D1,PatExpand.doubleRow
        BRA.S     PatExpand.done
        ; Size 2 by 2, but thin: the table puts a white pixel before each pixel.
PatExpand.thin:
        CLR.W     D0
PatExpand.thinRow:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    PatExpand.thinTab(PC,D0.W),(A1)+
        MOVEQ     #$F,D0
        AND.B     (SP)+,D0
        MOVE.B    PatExpand.thinTab(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        CLR.L     (A1)+                         ; the next row is white
        DBF       D1,PatExpand.thinRow
PatExpand.done:
        MOVEA.L   (SP)+,A4
        UNLK      A6
        RTS
PatExpand.doubleTab:                            ; 4 pixels become 8: each bit 2 times
        DC.B      $00,$03,$0C,$0F,$30,$33,$3C,$3F,$C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF
PatExpand.thinTab:
        ; 4 pixels become 8: each bit with a 0 before it
        DC.B      $00,$01,$04,$05,$10,$11,$14,$15,$40,$41,$44,$45,$50,$51,$54,$55

;---------------------------------------------------------------------------------------------------
; ColorMap                                                                                  $012C96
;
; Changes a transfer mode and a pattern for one color plane. A plane has 1 bit for each pixel: bit
; colrBit of the color. Thus the color black can be 0 in the plane, and the mode must change. The
; new values replace the arguments, and the caller removes them.
;
; The copy modes use the bits of the foreground and the background color. 1 and 0 make no change,
; and 0 and 1 invert the mode. If the bits are equal, the plane gets all ones or all zeros. An OR
; mode writes the foreground color: if its bit is 0, OR becomes BIC. A BIC mode writes the
; background color: if its bit is 1, BIC becomes OR. The XOR modes do not change.
;
; In:    4(SP).L  the address of the pattern
;        8(SP).W  the mode
; Out:   4(SP).L  the address of the pattern, or of the black pattern
;        8(SP).W  the mode, changed
; Uses:  no registers
; Apple: QuickDraw/Classic/Util.m.a:452-521
;---------------------------------------------------------------------------------------------------
ColorMap:
        MOVEM.L   D0-D3/A0,-(SP)
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    A0,D0
        BEQ.S     ColorMap.done                 ; no port
        BTST      #0,D0
        BNE.S     ColorMap.done                 ; an odd address is not a port
        MOVE.W    colrBit(A0),D2
        BMI.S     ColorMap.done                 ; negative: no color
        MOVE.W    8+20(SP),D3                   ; the mode
        MOVEQ     #3,D0                         ; bits 0-1: 0 = copy, 1 = OR, 2 = XOR, 3 = BIC
        AND.W     D3,D0
        BEQ.S     ColorMap.copy
        CMPI.W    #2,D0
        BEQ.S     ColorMap.done
        BGT.S     ColorMap.bic
        ; An OR mode uses only the foreground color.
        MOVE.L    fgColor(A0),D1
ColorMap.testBit:
        BTST      D2,D1
        BNE.S     ColorMap.done                 ; the mode is correct for this plane
        EORI.W    #2,D3                         ; OR becomes BIC, BIC becomes OR
        BRA.S     ColorMap.newMode
        ; A BIC mode uses only the background color.
ColorMap.bic:
        MOVE.L    bkColor(A0),D1
        NOT.L     D1                            ; the test for BIC is the opposite
        BRA.S     ColorMap.testBit
        ; A copy mode uses the foreground and the background color.
ColorMap.copy:
        MOVE.L    fgColor(A0),D0
        MOVE.L    bkColor(A0),D1
        BTST      D2,D0
        BEQ.S     ColorMap.fore0                ; foreground bit 0
        BTST      D2,D1
        BEQ.S     ColorMap.done                 ; 1 and 0: no change
        MOVEQ     #patCopy,D3                   ; 1 and 1: all ones
ColorMap.useBlack:
        MOVEA.L   GrafGlobals(A5),A0
        LEA       black(A0),A0
        MOVE.L    A0,4+20(SP)                   ; the pattern
        BRA.S     ColorMap.newMode
ColorMap.fore0:
        BTST      D2,D1
        BNE.S     ColorMap.invert               ; 0 and 1: invert
        MOVEQ     #notPatCopy,D3                ; 0 and 0: all zeros
        BRA.S     ColorMap.useBlack
ColorMap.invert:
        EORI.W    #4,D3                         ; bit 2 of a mode inverts the source or the pattern
ColorMap.newMode:
        MOVE.W    D3,8+20(SP)
ColorMap.done:
        MOVEM.L   (SP)+,D0-D3/A0
        RTS

;---------------------------------------------------------------------------------------------------
; GetPixel                                                                                  $012D0A
;
; Tells if a pixel of the current port is black. It reads the bit from the bitmap, and hides the
; cursor for that time. It does not compare the point with the bounds: if the point is not in the
; bitmap, the result is a bit of other memory.
;
; In:    4(SP).W  the vertical coordinate, local
;        6(SP).W  the horizontal coordinate, local
; Out:   (SP).B  1 = black, 0 = white
; Uses:  D0-D2, A1
; Apple: QuickDraw/Classic/Util.m.a:524-553
;---------------------------------------------------------------------------------------------------
GetPixel:
        JSR       HideCursor(PC)
        MOVE.L    (SP)+,D2                      ; the return address
        MOVEA.L   GrafGlobals(A5),A1
        MOVEA.L   thePort(A1),A1
        MOVE.W    (SP)+,D0
        SUB.W     portBits+bounds+top(A1),D0
        MOVE.W    (SP)+,D1
        SUB.W     portBits+bounds+left(A1),D1
        MULU.W    portBits+rowBytes(A1),D0      ; the offset of the row
        MOVEA.L   portBits+baseAddr(A1),A1
        ADDA.L    D0,A1
        MOVE.W    D1,D0
        NOT.W     D0                            ; as in SHARE: pixel 0 is bit 7
        LSR.W     #3,D1                         ; the byte in the row
        BTST      D0,0(A1,D1.W)
        SNE       (SP)
        NEG.B     (SP)                          ; -1 becomes 1, the TRUE of Pascal
        MOVE.L    D2,-(SP)
        JMP       ShowCursor(PC)                ; ShowCursor returns to the caller

;---------------------------------------------------------------------------------------------------
; StuffHex                                                                                  $012D3E
;
; Writes the bytes that a string of hexadecimal digits gives into memory. It ignores the last digit
; if the number of digits is odd. It makes no check of the digits or of the space.
;
; In:    4(SP).L  the address of the Pascal string
;        8(SP).L  the address for the bytes
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:557-580
;---------------------------------------------------------------------------------------------------
StuffHex:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.L    (SP),8(SP)                    ; move the return address above the arguments
        ADDQ.W    #8,SP
        MOVE.B    (A0)+,D2
        ANDI.W    #$FE,D2                       ; an even number of digits
        BEQ.S     StuffHex.done                 ; none
StuffHex.nextByte:
        BSR.S     NextHex
        MOVE.B    D0,D1
        BSR.S     NextHex
        LSL.B     #4,D1                         ; the first digit is the high one
        ADD.B     D0,D1
        MOVE.B    D1,(A1)+
        SUBQ.W    #2,D2
        BNE.S     StuffHex.nextByte
StuffHex.done:
        RTS

;---------------------------------------------------------------------------------------------------
; NextHex                                                                                   $012D66
;
; Gets the next hexadecimal digit of a string as a number. The digits A to F and a to f are correct,
; because the routine uses only the low 4 bits. For other characters the result has no meaning.
;
; In:    A0.L  the address of the character
; Out:   D0.B  the number, 0 to 15
;        A0.L  the address of the next character
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Util.m.a:584-589
;---------------------------------------------------------------------------------------------------
NextHex:
        MOVE.B    (A0)+,D0
        CMPI.B    #$39,D0                       ; '9'
        BLE.S     NextHex.digit                 ; a digit: the low 4 bits are the number
        ADDI.B    #9,D0                         ; A is $41 and a is $61: add 9 to get 10 in the low 4 bits
NextHex.digit:
        ANDI.B    #$F,D0
        RTS

;---------------------------------------------------------------------------------------------------
; XorSlab                                                                                   $012D78
;
; Inverts the pixels from a left to a right coordinate in one row of a buffer. A row of a region is
; a list of coordinates. If the routine inverts between each pair of them, the pixels in the region
; become 1.
;
; In:    A0.L  the start of the row, pixel 0 is the high bit of its first word
;        D3.W  the left coordinate
;        D4.W  the right coordinate, this pixel does not change
; Out:   the row
; Uses:  D0, D1, D3-D6, A0
; Apple: QuickDraw/Classic/Util.m.a:593-652
;---------------------------------------------------------------------------------------------------
XorSlab:
        MOVE.L    A0,D1                         ; keep the start of the row
        LEA       MASKTAB(PC),A0
        MOVEQ     #$F,D0
        MOVE.W    D3,D5
        AND.W     D0,D5
        ADD.W     D5,D5
        MOVE.W    0(A0,D5.W),D5                 ; the pixels to the left of the left coordinate
        NOT.W     D5                            ; D5 = the left mask
        MOVE.W    D4,D6
        AND.W     D0,D6
        ADD.W     D6,D6
        MOVE.W    0(A0,D6.W),D6                 ; D6 = the right mask
        MOVEA.L   D1,A0
        ASR.W     #4,D3                         ; the number of the first word
        ADDA.W    D3,A0
        ADDA.W    D3,A0
        ASR.W     #4,D4
        SUB.W     D3,D4                         ; D4 = the words from the first to the last
        BGT.S     XorSlab.manyWords             ; more than one word
        ; The first and the last pixel are in one word: use the pixels that are in the two masks.
        AND.W     D5,D6
        EOR.W     D6,(A0)
        RTS                                     ; also writes a word with no change, if the mask is 0
XorSlab.manyWords:
        EOR.W     D5,(A0)+
        BRA.S     XorSlab.test
XorSlab.twoWords:
        NOT.L     (A0)+                         ; 2 full words
        ; D4 - 1 full words come before the last word. The loop inverts 2 words at a time.
XorSlab.test:
        SUBQ.W    #2,D4
        BGT.S     XorSlab.twoWords
        BLT.S     XorSlab.lastWord              ; no full word remains
        NOT.W     (A0)+                         ; 1 full word
XorSlab.lastWord:
        EOR.W     D6,(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; DrawSlab                                                                                  $012DBC
;
; Draws a horizontal line of pixels with the pattern, through a mask row. It first cuts the line at
; the sides of a rectangle. Then it calculates the edge masks and jumps to the loop for the mode,
; whose address is in A4.
;
; SlabMode or FastSlabMode gives the address. The loop starts with the condition codes of the number
; of words, and its RTS returns to the caller of DrawSlab.
;
; In:    D1.W  the left coordinate
;        D2.W  the right coordinate, this pixel is not in the line
;        D6.W  the pattern for this row
;        A0.L  MASKTAB
;        A1.L  the start of the row in the bitmap
;        A2.L  the start of the row in the mask
;        A3.L  the rectangle
;        A4.L  the loop for the mode
; Out:   the row in the bitmap
; Uses:  D0-D3, A1, A2
; Apple: QuickDraw/Classic/Util.m.a:655-713
;---------------------------------------------------------------------------------------------------
DrawSlab:
        CMP.W     left(A3),D1
        BGE.S     DrawSlab.leftOK
        MOVE.W    left(A3),D1
DrawSlab.leftOK:
        CMP.W     right(A3),D2
        BLE.S     DrawSlab.rightOK
        MOVE.W    right(A3),D2
DrawSlab.rightOK:
        CMP.W     D2,D1
        BGE.S     DrawSlab.empty                ; no pixels are in the rectangle
        ; Get the masks for the edges and the number of words.
        MOVEQ     #$F,D3
        MOVE.W    D1,D0
        AND.W     D3,D1
        ADD.W     D1,D1
        MOVE.W    maskTabLeft(A0,D1.W),D1       ; D1 = the left mask
        AND.W     D2,D3
        ADD.W     D3,D3
        MOVE.W    0(A0,D3.W),D3                 ; D3 = the right mask
        ASR.W     #4,D2                         ; pixels to words
        ASR.W     #4,D0
        SUB.W     D0,D2                         ; D2 = the words from the first to the last
        ADD.W     D0,D0
        ADDA.W    D0,A1                         ; the first word in the bitmap
        ADDA.W    D0,A2                         ; the first word in the mask
        TST.W     D2
        JMP       (A4)                          ; the loop uses these condition codes
DrawSlab.empty:
        RTS
SlabCopyLast:
        ; The 4 loops for the modes have their entry at the end, at the test of the number of words.
        ; 0 means that this word is the last one, and the loop goes back to the instruction that
        ; adds the right mask. A negative number ends the loop.
        AND.W     D3,D1                         ; the last word: use the right mask also
SlabCopyNext:
        MOVE.W    D6,D0
        AND.W     (A2)+,D1                      ; D1 = the pixels to change
        AND.W     D1,D0
        NOT.W     D1                            ; the pixels to keep
        AND.W     (A1),D1
        OR.W      D0,D1
        MOVE.W    D1,(A1)+
        MOVEQ     #-1,D1                        ; all pixels, after the first word
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabCopy                                                                                  $012E0E
;
; The loop of DrawSlab for the modes patCopy and notPatCopy: the pattern replaces the pixels.
;
; In:    D1.W  the left mask
;        D2.W  the number of words less 1, with its condition codes
;        D3.W  the right mask
;        D6.W  the pattern
;        A1.L  the bitmap
;        A2.L  the mask row
; Out:   the row in the bitmap
; Uses:  D0-D2, A1, A2
; Name:  ours, MASK8 in Util.m.a:746
; Apple: QuickDraw/Classic/Util.m.a:736-748
;---------------------------------------------------------------------------------------------------
SlabCopy:
        BGT.S     SlabCopyNext
        BEQ.S     SlabCopyLast
        RTS                                     ; the row is complete
SlabOrLast:
        AND.W     D3,D1
SlabOrNext:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        OR.W      D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabOr                                                                                    $012E20
;
; The loop of DrawSlab for the modes patOr and notPatOr: the black pixels of the pattern become
; black in the bitmap.
;
; In:    as for SlabCopy
; Out:   the row in the bitmap
; Uses:  D1, D2, A1, A2
; Name:  ours, MASK9 in Util.m.a:761
; Apple: QuickDraw/Classic/Util.m.a:755-763
;---------------------------------------------------------------------------------------------------
SlabOr:
        BGT.S     SlabOrNext
        BEQ.S     SlabOrLast
        RTS
SlabXorLast:
        AND.W     D3,D1
SlabXorNext:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        EOR.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabXor                                                                                   $012E32
;
; The loop of DrawSlab for the modes patXor and notPatXor: the black pixels of the pattern invert
; the bitmap.
;
; In:    as for SlabCopy
; Out:   the row in the bitmap
; Uses:  D1, D2, A1, A2
; Name:  ours, MASK10 in Util.m.a:776
; Apple: QuickDraw/Classic/Util.m.a:770-778
;---------------------------------------------------------------------------------------------------
SlabXor:
        BGT.S     SlabXorNext
        BEQ.S     SlabXorLast
        RTS
SlabBicLast:
        AND.W     D3,D1
SlabBicNext:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        NOT.W     D1
        AND.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabBic                                                                                   $012E46
;
; The loop of DrawSlab for the modes patBic and notPatBic: the black pixels of the pattern become
; white in the bitmap.
;
; In:    as for SlabCopy
; Out:   the row in the bitmap
; Uses:  D1, D2, A1, A2
; Name:  ours, MASK11 in Util.m.a:792
; Apple: QuickDraw/Classic/Util.m.a:785-794
;
;---------------------------------------------------------------------------------------------------
SlabBic:
        BGT.S     SlabBicNext
        BEQ.S     SlabBicLast
        RTS

;---------------------------------------------------------------------------------------------------
; SlabMode                                                                                  $012E4C
;
; Gives the loop of DrawSlab for a pattern mode. Only bits 0 and 1 of the mode are important,
; because PatExpand does the inversion that bit 2 asks for.
;
; In:    D2.W  the mode
; Out:   A4.L  the address of the loop
; Uses:  D2, A4
; Apple: QuickDraw/Classic/Util.m.a:796-813
;---------------------------------------------------------------------------------------------------
SlabMode:
        ANDI.W    #3,D2
        LEA       SlabMode.loops(PC),A4
        MOVE.B    0(A4,D2.W),D2                 ; the distance from the loop to the table
        SUBA.W    D2,A4
        RTS
SlabMode.loops:                                 ; the distance back to each loop
        DC.B      SlabMode.loops-SlabCopy       ; patCopy
        DC.B      SlabMode.loops-SlabOr         ; patOr
        DC.B      SlabMode.loops-SlabXor        ; patXor
        DC.B      SlabMode.loops-SlabBic        ; patBic

;---------------------------------------------------------------------------------------------------
; FAST8                                                                                     $012E60
;
; The fast loop of DrawSlab for black. It needs no pattern and no mask row, because the pattern is
; black and the clip area is a rectangle.
;
; In:    D1.W  the left mask
;        D2.W  the number of words less 1, with its condition codes
;        D3.W  the right mask
;        A1.L  the bitmap
; Out:   the row in the bitmap
; Uses:  D1-D3, A1
; Apple: QuickDraw/Classic/Util.m.a:820-831
;---------------------------------------------------------------------------------------------------
FAST8:
        BEQ.S     FAST8.oneWord                 ; all pixels are in one word
        OR.W      D1,(A1)+
        SUBQ.W    #2,D2
        BLT.S     FAST8.lastWord                ; no full word
        MOVEQ     #-1,D1
FAST8.fullWord:
        MOVE.W    D1,(A1)+
        DBF       D2,FAST8.fullWord
FAST8.oneWord:
        AND.W     D1,D3                         ; after the loop, D1 is all ones: no change to D3
FAST8.lastWord:
        OR.W      D3,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FAST10                                                                                    $012E76
;
; The fast loop of DrawSlab for XOR with black: it inverts the pixels.
;
; In:    as for FAST8
; Out:   the row in the bitmap
; Uses:  D2, D3, A1
; Apple: QuickDraw/Classic/Util.m.a:834-845
;---------------------------------------------------------------------------------------------------
FAST10:
        BEQ.S     FAST10.oneWord                ; all pixels are in one word
        EOR.W     D1,(A1)+
        SUBQ.W    #2,D2
        BLT.S     FAST10.lastWord               ; no full word
FAST10.fullWord:
        NOT.W     (A1)+
        DBF       D2,FAST10.fullWord
        BRA.S     FAST10.lastWord
FAST10.oneWord:
        AND.W     D1,D3
FAST10.lastWord:
        EOR.W     D3,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FAST11                                                                                    $012E8C
;
; The fast loop of DrawSlab for white.
;
; In:    as for FAST8
; Out:   the row in the bitmap
; Uses:  D1-D3, A1
; Apple: QuickDraw/Classic/Util.m.a:848-861
;---------------------------------------------------------------------------------------------------
FAST11:
        BEQ.S     FAST11.oneWord                ; all pixels are in one word
        NOT.W     D1
        AND.W     D1,(A1)+
        SUBQ.W    #2,D2
        BLT.S     FAST11.lastWord               ; no full word
FAST11.fullWord:
        CLR.W     (A1)+
        DBF       D2,FAST11.fullWord
        BRA.S     FAST11.lastWord
FAST11.oneWord:
        AND.W     D1,D3
FAST11.lastWord:
        NOT.W     D3
        AND.W     D3,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FastSlabMode                                                                              $012EA6
;
; Gives the fast loop of DrawSlab for a black pattern and a rectangular clip area. The caller gives
; a number, not a QuickDraw mode.
;
; In:    D2.W  0 = black, 1 = XOR, 2 = white
; Out:   A4.L  the address of the loop
; Uses:  D2, A4
; Apple: QuickDraw/Classic/Util.m.a:864-881
;---------------------------------------------------------------------------------------------------
FastSlabMode:
        ANDI.W    #3,D2
        LEA       FastSlabMode.loops(PC),A4
        MOVE.B    0(A4,D2.W),D2                 ; the distance from the loop to the table
        SUBA.W    D2,A4
        RTS
FastSlabMode.loops:                             ; the distance back to each loop
        DC.B      FastSlabMode.loops-FAST8      ; 0 = black
        DC.B      FastSlabMode.loops-FAST10     ; 1 = XOR
        DC.B      FastSlabMode.loops-FAST11     ; 2 = white
        DC.B      0                             ; no mode 3, this byte makes the length even

;---------------------------------------------------------------------------------------------------
; NewHandle                                                                                 $012EBA
;
; Gets a relocatable block for QuickDraw. It makes a Pascal function with a 16-bit size from the
; trap _NewHandle. If no memory is available, the system stops with error 25 (dsMemFullErr):
; QuickDraw does not return memory errors to the program.
;
; In:    4(SP).W  the size in bytes, no sign
; Out:   (SP).L  the handle
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:61-79
;---------------------------------------------------------------------------------------------------
NewHandle:
        MOVEQ     #0,D0                         ; the high word of the size
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        _NewHandle
        BNE.S     QDMemFull                     ; no memory
        MOVE.L    A0,(SP)
        JMP       (A1)
QDMemFull:
        MOVEQ     #dsMemFullErr,D0
        _SysError
        DC.W      $A9FF                         ; a trap to the debugger, if _SysError returns

;---------------------------------------------------------------------------------------------------
; SetHSize                                                                                  $012ECE
;
; Changes the size of a relocatable block for QuickDraw. If no memory is available, the system
; stops, as in NewHandle.
;
; In:    4(SP).W  the new size in bytes, no sign
;        6(SP).L  the handle
; Out:   none. The routine removes the arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:82-90
;---------------------------------------------------------------------------------------------------
SetHSize:
        MOVEQ     #0,D0
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A0
        _SetHandleSize
        BNE.S     QDMemFull                     ; no memory
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; InitGraf                                                                                  $012EDC
;
; Prepares QuickDraw for a program. It sets the address of the QuickDraw globals at (A5), clears
; them, and sets those that do not start at 0.
;
; In:    4(SP).L  the address of thePort in the memory of the program. The other globals are below
;        it
; Out:   none. The routine removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:94-150
;---------------------------------------------------------------------------------------------------
InitGraf:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   igfPort(A6),A4                ; the argument
        MOVE.L    A4,GrafGlobals(A5)
        CLR.B     QDExist                       ; 0: QuickDraw is ready
        LEA       lastGrafGlob(A4),A0
        LEA       thePort+4(A4),A1
InitGraf.clear:
        CLR.W     (A0)+                         ; thePort also becomes 0: no port
        CMPA.L    A1,A0
        BNE.S     InitGraf.clear
        ; Make wideOpen, a region with all coordinates. It is a handle that the Memory Manager does
        ; not know: the master pointer and the data are in the globals.
        LEA       wideData(A4),A4
        MOVE.L    A4,D0
        MOVE.W    #$A,(A4)+                     ; rgnSize: a rectangular region
        MOVE.L    #-$7FFE7FFF,(A4)+             ; rgnBBox: top and left = -32767
        MOVE.L    #$7FFF7FFF,(A4)+              ; bottom and right = 32767
        MOVE.L    A4,D1
        MOVE.L    D0,(A4)+                      ; wideMaster = the address of wideData
        MOVE.L    D1,(A4)+                      ; wideOpen = the address of wideMaster
        MOVEQ     #1,D0
        MOVE.L    D0,(A4)+                      ; randSeed
        ; Get screenBits, the bitmap of the screen.
        MOVE.L    A4,-(SP)
        _ScrnBitMap                             ; writes 14 bytes
        ; Copy the arrow and the 5 patterns from the ROM.
        ADDA.W    #$E,A4
        MOVEQ     #$1A,D0                       ; 27 long words
        LEA       InitGraf.globals(PC),A0
InitGraf.copy:
        MOVE.L    (A0)+,(A4)+
        DBF       D0,InitGraf.copy
        MOVEA.L   (SP)+,A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
InitGraf.globals:                               ; arrow, the standard cursor: data
        DC.W      $0000                         ; ................
        DC.W      $4000                         ; .X..............
        DC.W      $6000                         ; .XX.............
        DC.W      $7000                         ; .XXX............
        DC.W      $7800                         ; .XXXX...........
        DC.W      $7C00                         ; .XXXXX..........
        DC.W      $7E00                         ; .XXXXXX.........
        DC.W      $7F00                         ; .XXXXXXX........
        DC.W      $7F80                         ; .XXXXXXXX.......
        DC.W      $7C00                         ; .XXXXX..........
        DC.W      $6C00                         ; .XX.XX..........
        DC.W      $4600                         ; .X...XX.........
        DC.W      $0600                         ; .....XX.........
        DC.W      $0300                         ; ......XX........
        DC.W      $0300                         ; ......XX........
        DC.W      $0000                         ; ................
        ; arrow: mask
        DC.W      $C000                         ; XX..............
        DC.W      $E000                         ; XXX.............
        DC.W      $F000                         ; XXXX............
        DC.W      $F800                         ; XXXXX...........
        DC.W      $FC00                         ; XXXXXX..........
        DC.W      $FE00                         ; XXXXXXX.........
        DC.W      $FF00                         ; XXXXXXXX........
        DC.W      $FF80                         ; XXXXXXXXX.......
        DC.W      $FFC0                         ; XXXXXXXXXX......
        DC.W      $FFE0                         ; XXXXXXXXXXX.....
        DC.W      $FE00                         ; XXXXXXX.........
        DC.W      $EF00                         ; XXX.XXXX........
        DC.W      $CF00                         ; XX..XXXX........
        DC.W      $8780                         ; X....XXXX.......
        DC.W      $0780                         ; .....XXXX.......
        DC.W      $0380                         ; ......XXX.......
        DC.W      1,1                           ; arrow: hotSpot
        DC.B      $77,$DD,$77,$DD,$77,$DD,$77,$DD ; dkGray
        DC.B      $88,$22,$88,$22,$88,$22,$88,$22 ; ltGray
        DC.B      $AA,$55,$AA,$55,$AA,$55,$AA,$55 ; gray
        DC.B      $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF ; black
        DC.B      $00,$00,$00,$00,$00,$00,$00,$00 ; white

;---------------------------------------------------------------------------------------------------
; OpenPort                                                                                  $012FA2
;
; Makes a new port. It gets the 2 regions of the port and continues in InitPort.
;
; In:    4(SP).L  the address of the GrafPort record
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:173-187
;---------------------------------------------------------------------------------------------------
OpenPort:
        CLR.L     -(SP)                         ; space for the result
        JSR       NewRgn(PC)
        CLR.L     -(SP)                         ; result 1 stays on the stack
        JSR       NewRgn(PC)
        MOVEA.L   $C(SP),A0                     ; the port, above the 2 results
        MOVE.L    (SP)+,clipRgn(A0)
        MOVE.L    (SP)+,visRgn(A0)

;---------------------------------------------------------------------------------------------------
; InitPort                                                                                  $012FBA
;
; Gives all fields of a port their standard values and makes it the current port. The port has the
; full screen. Its 2 regions must exist.
;
; In:    4(SP).L  the address of the GrafPort record
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:190-246
;---------------------------------------------------------------------------------------------------
InitPort:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    A1,(A0)
        CLR.W     (A1)+                         ; device
        ; The bitmap of the port is the screen, and portRect is the full screen.
        LEA       screenBits(A0),A0
        MOVE.L    (A0)+,(A1)+                   ; portBits: baseAddr
        MOVE.W    (A0)+,(A1)+                   ; rowBytes
        MOVE.L    (A0),(A1)+                    ; bounds, top and left
        MOVE.L    botRight(A0),(A1)+            ; bounds, bottom and right
        MOVE.L    (A0),(A1)+                    ; portRect = the same rectangle
        MOVE.L    botRight(A0),(A1)+
        ; visRgn = the full screen.
        MOVE.L    (A1)+,-(SP)                   ; visRgn
        MOVE.L    A0,-(SP)
        JSR       RectRgn(PC)
        ; clipRgn = all coordinates.
        MOVEA.L   4(SP),A1                      ; the port, RectRgn changed A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.L    wideOpen(A0),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        JSR       CopyRgn(PC)
        ; The other fields, in the sequence of the record.
        MOVEA.L   4(SP),A1
        LEA       bkPat(A1),A1
        CLR.L     (A1)+                         ; bkPat = white
        CLR.L     (A1)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A1)+                      ; fillPat = black
        MOVE.L    D0,(A1)+
        CLR.L     (A1)+                         ; pnLoc = 0,0
        MOVE.L    #$10001,(A1)+                 ; pnSize = 1,1
        MOVE.W    #patCopy,(A1)+                ; pnMode
        MOVE.L    D0,(A1)+                      ; pnPat = black
        MOVE.L    D0,(A1)+
        CLR.W     (A1)+                         ; pnVis = 0: the pen is visible
        CLR.L     (A1)+                         ; txFont and txFace = 0
        MOVE.W    #srcOr,(A1)+                  ; txMode
        CLR.W     (A1)+                         ; txSize = 0: the standard size
        CLR.L     (A1)+                         ; spExtra = 0
        MOVE.L    #blackColor,(A1)+             ; fgColor
        MOVE.L    #whiteColor,(A1)+             ; bkColor
        CLR.L     (A1)+                         ; colrBit and patStretch = 0
        CLR.L     (A1)+                         ; picSave: no picture is open
        CLR.L     (A1)+                         ; rgnSave: no region is open
        CLR.L     (A1)+                         ; polySave: no polygon is open
        CLR.L     (A1)+                         ; grafProcs: use the standard routines
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ClosePort                                                                                 $01303A
;
; Releases the 2 regions of a port. The record stays, because it belongs to the program. If the port
; is the current one, thePort does not change.
;
; In:    4(SP).L  the address of the GrafPort record
; Out:   none. The routine removes the argument
; Uses:  D0, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:250-264
;---------------------------------------------------------------------------------------------------
ClosePort:
        MOVEA.L   4(SP),A0
        MOVEA.L   clipRgn(A0),A0
        _DisposHandle
        MOVEA.L   4(SP),A0
        MOVEA.L   visRgn(A0),A0
        _DisposHandle
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetStdProcs                                                                               $013052
;
; Fills a QDProcs record with the standard drawing routines. A program then changes some of them and
; puts the record into grafProcs of its port. The addresses come from the trap table in RAM. Thus
; the record also gets the patches that the table contains at that time.
;
; In:    4(SP).L  the address of the QDProcs record, 52 bytes
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:267-287
;---------------------------------------------------------------------------------------------------
SetStdProcs:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    JStdText,(A1)+
        MOVE.L    JStdLine,(A1)+
        MOVE.L    JStdRect,(A1)+
        MOVE.L    JStdRRect,(A1)+
        MOVE.L    JStdOval,(A1)+
        MOVE.L    JStdArc,(A1)+
        MOVE.L    JStdPoly,(A1)+
        MOVE.L    JStdRgn,(A1)+
        MOVE.L    JStdBits,(A1)+
        MOVE.L    JStdComment,(A1)+
        MOVE.L    JStdTxMeas,(A1)+
        MOVE.L    JStdGetPic,(A1)+
        MOVE.L    JStdPutPic,(A1)+
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; LocalToGlobal                                                                             $01308C
;
; Changes a point from the coordinates of the current port to the coordinates of the screen.
;
; In:    4(SP).L  the address of the point
; Out:   the point. The routine removes the argument
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:291-301
;---------------------------------------------------------------------------------------------------
LocalToGlobal:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #1,D2                         ; subtract
        BRA.S     LocalGlobal

;---------------------------------------------------------------------------------------------------
; GlobalToLocal                                                                             $013094
;
; Changes a point from the coordinates of the screen to the coordinates of the current port.
;
; In:    4(SP).L  the address of the point
; Out:   the point. The routine removes the argument
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:311-321
;---------------------------------------------------------------------------------------------------
GlobalToLocal:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #0,D2                         ; add
LocalGlobal:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVEA.L   $18(SP),A1                    ; the argument, above 5 registers and the return address
        MOVE.W    portBits+bounds+top(A0),D0
        MOVE.W    portBits+bounds+left(A0),D1
        BSR.S     ADDSUB
        MOVEM.L   (SP)+,D0-D2/A0-A1
        BRA.S     QDPop4

;---------------------------------------------------------------------------------------------------
; ADDSUB                                                                                    $0130B2
;
; Adds an offset to a point in memory, or subtracts it. LocalToGlobal, GlobalToLocal, AddPt and
; SubPt use it.
;
; In:    A1.L  the address of the point
;        D0.W  the vertical offset
;        D1.W  the horizontal offset
;        D2.W  0 = add, 1 = subtract
; Out:   the point
; Uses:  D0, D1, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:325-331
;---------------------------------------------------------------------------------------------------
ADDSUB:
        TST.W     D2
        BEQ.S     ADDSUB.add
        NEG.W     D0
        NEG.W     D1
ADDSUB.add:
        ADD.W     D0,(A1)+
        ADD.W     D1,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; AddPt                                                                                     $0130C0
;
; Adds a point to a point in memory.
;
; In:    4(SP).L  the address of the destination
;        8(SP).L  the source, a Point
; Out:   the destination. The routine removes the arguments
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:337-342
;---------------------------------------------------------------------------------------------------
AddPt:
        MOVEM.L   D0-D2/A1,-(SP)
        MOVEQ     #0,D2                         ; add
        BRA.S     AddSubPt

;---------------------------------------------------------------------------------------------------
; SubPt                                                                                     $0130C8
;
; Subtracts a point from a point in memory.
;
; In:    4(SP).L  the address of the destination
;        8(SP).L  the source, a Point
; Out:   the destination. The routine removes the arguments
; Uses:  no registers
; Apple: QuickDraw/Classic/GrafAsm.m.a:348-360
;---------------------------------------------------------------------------------------------------
SubPt:
        MOVEM.L   D0-D2/A1,-(SP)
        MOVEQ     #1,D2                         ; subtract
AddSubPt:
        MOVEA.L   $14(SP),A1                    ; the destination, above 4 registers and the return address
        MOVE.W    20+4+v(SP),D0
        MOVE.W    20+4+h(SP),D1
        BSR.S     ADDSUB
        MOVEM.L   (SP)+,D0-D2/A1
        MOVE.L    (SP)+,(SP)                    ; the return address moves up 4 bytes
QDPop4:
        MOVE.L    (SP)+,(SP)                    ; the end of 6 routines: remove 4 bytes of arguments
        RTS

;---------------------------------------------------------------------------------------------------
; SetPort                                                                                   $0130E6
;
; Makes a port the current one. No other data changes, thus a change of the port is very fast.
;
; In:    4(SP).L  the port
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:366-374
;---------------------------------------------------------------------------------------------------
SetPort:
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.L    4(SP),thePort(A0)
        BRA.S     QDPop4

;---------------------------------------------------------------------------------------------------
; GetPort                                                                                   $0130EE
;
; Gives the current port.
;
; In:    4(SP).L  the address of a long word for the port
; Out:   the port in that long word. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:380-386
;---------------------------------------------------------------------------------------------------
GetPort:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    thePort(A0),(A1)
        BRA.S     QDPop4

;---------------------------------------------------------------------------------------------------
; GrafDevice                                                                                $0130F8
;
; Sets the device number of the current port. The Font Manager gets this number, because the fonts
; for the screen and for a printer can be different.
;
; In:    4(SP).W  the device number
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:390-397
;---------------------------------------------------------------------------------------------------
GrafDevice:
        MOVEQ     #device,D0
        JMP       PortWord(PC)

;---------------------------------------------------------------------------------------------------
; SetPortBits                                                                               $0130FE
;
; Gives the current port a different bitmap. QuickDraw then draws in this bitmap and not on the
; screen.
;
; In:    4(SP).L  the address of the BitMap record
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:401-417
;---------------------------------------------------------------------------------------------------
SetPortBits:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        LEA       portBits(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+                   ; baseAddr
        MOVE.W    (A1)+,(A0)+                   ; rowBytes
Copy8Pop4:
        MOVE.L    (A1)+,(A0)+                   ; bounds, or the pattern of BackPat
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; BackPat                                                                                   $013116
;
; Sets the background pattern of the current port. The copy of the 8 bytes is in SetPortBits.
;
; In:    4(SP).L  the address of the pattern
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:423-430
;---------------------------------------------------------------------------------------------------
BackPat:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        LEA       bkPat(A0),A0
        MOVEA.L   4(SP),A1
        BRA.S     Copy8Pop4

;---------------------------------------------------------------------------------------------------
; PortSize                                                                                  $013124
;
; Changes the size of portRect in the current port. The top left corner does not move, and the
; regions and the bitmap do not change.
;
; In:    4(SP).W  the height
;        6(SP).W  the width
; Out:   none. The routine removes the arguments
; Uses:  D0, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:434-448
;---------------------------------------------------------------------------------------------------
PortSize:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    portRect+left(A0),D0
        ADD.W     6(SP),D0
        MOVE.W    D0,portRect+right(A0)
        MOVE.W    portRect+top(A0),D0
        ADD.W     4(SP),D0
        MOVE.W    D0,portRect+bottom(A0)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; MovePortTo                                                                                $013144
;
; Moves portRect of the current port to a different position on the bitmap. The local coordinates of
; the port do not change. Thus the routine moves the bounds of the bitmap in the opposite direction.
;
; In:    4(SP).W  the new top, in global coordinates
;        6(SP).W  the new left, in global coordinates
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:452-474
;---------------------------------------------------------------------------------------------------
MovePortTo:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    portRect+left(A0),D0
        SUB.W     portBits+bounds+left(A0),D0
        SUB.W     6(SP),D0                      ; D0 = the old left - the new left, global
        MOVE.W    portRect+top(A0),D1
        SUB.W     portBits+bounds+top(A0),D1
        SUB.W     4(SP),D1                      ; D1 = the old top - the new top, global
        MOVE.L    (SP)+,(SP)                    ; the code continues in OfsPortBounds

;---------------------------------------------------------------------------------------------------
; OfsPortBounds                                                                             $013162
;
; Adds an offset to the bounds of the bitmap of a port. The code continues in OFSRECT.
;
; In:    A0.L  the port
;        D0.W  the horizontal offset
;        D1.W  the vertical offset
; Out:   A0.L  the address after the bounds, which is portRect
; Uses:  A0
; Name:  ours, OFSPORT in GrafAsm.m.a:469
; Apple: QuickDraw/Classic/GrafAsm.m.a:469-474
;---------------------------------------------------------------------------------------------------
OfsPortBounds:
        LEA       portBits+bounds(A0),A0

;---------------------------------------------------------------------------------------------------
; OFSRECT                                                                                   $013166
;
; Adds an offset to a rectangle.
;
; In:    A0.L  the address of the rectangle
;        D0.W  the horizontal offset
;        D1.W  the vertical offset
; Out:   A0.L  the address after the rectangle
; Uses:  A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:470-474
;---------------------------------------------------------------------------------------------------
OFSRECT:
        ADD.W     D1,(A0)+                      ; top
        ADD.W     D0,(A0)+                      ; left
        ADD.W     D1,(A0)+                      ; bottom
        ADD.W     D0,(A0)+                      ; right
        RTS

;---------------------------------------------------------------------------------------------------
; SetOrigin                                                                                 $013170
;
; Changes the local coordinates of the current port. The top left corner of portRect gets the given
; coordinates, and nothing moves on the screen. The bounds, portRect and visRgn all get the same
; offset. clipRgn does not change, thus it moves relative to the screen.
;
; In:    4(SP).W  the new vertical coordinate
;        6(SP).W  the new horizontal coordinate
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:480-502
;---------------------------------------------------------------------------------------------------
SetOrigin:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    4(SP),D0
        CMP.L     portRect+topLeft(A0),D0
        BEQ.S     QDPop4B                       ; no change
        MOVE.W    6(SP),D0
        SUB.W     portRect+left(A0),D0
        MOVE.W    4(SP),D1
        SUB.W     portRect+top(A0),D1
        MOVE.L    visRgn(A0),-(SP)              ; the arguments for OffsetRgn
        MOVE.W    D0,-(SP)
        MOVE.W    D1,-(SP)
        BSR.S     OfsPortBounds
        LEA       (A0),A0                       ; no change: portRect comes immediately after the bounds
        BSR.S     OFSRECT
        JSR       OffsetRgn(PC)
QDPop4B:
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ClipRect                                                                                  $0131A4
;
; Makes the clip region of the current port equal to a rectangle.
;
; In:    4(SP).L  the address of the rectangle
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:508-517
;---------------------------------------------------------------------------------------------------
ClipRect:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    8(SP),-(SP)                   ; the argument, above clipRgn and the return address
        JSR       RectRgn(PC)
        BRA.S     QDPop4B

;---------------------------------------------------------------------------------------------------
; SetClip                                                                                   $0131B6
;
; Copies a region into the clip region of the current port. It puts clipRgn below the argument on
; the stack and jumps to CopyRgn, which returns to the caller.
;
; In:    4(SP).L  the region, a handle
; Out:   none. CopyRgn removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:521-534
;---------------------------------------------------------------------------------------------------
SetClip:
        MOVEA.L   (SP)+,A0
        MOVEA.L   GrafGlobals(A5),A1
        MOVEA.L   thePort(A1),A1
        MOVE.L    clipRgn(A1),-(SP)             ; the destination
        BRA.S     JumpCopyRgn

;---------------------------------------------------------------------------------------------------
; GetClip                                                                                   $0131C2
;
; Copies the clip region of the current port into a region of the caller. It puts the 2 regions on
; the stack and jumps to CopyRgn, which returns to the caller.
;
; In:    4(SP).L  the region for the copy, a handle
; Out:   the region. CopyRgn removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:540-552
;---------------------------------------------------------------------------------------------------
GetClip:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   GrafGlobals(A5),A1
        MOVEA.L   thePort(A1),A1
        MOVE.L    clipRgn(A1),-(SP)             ; the source
        MOVE.L    D0,-(SP)                      ; the destination
JumpCopyRgn:
        MOVE.L    A0,-(SP)
        JMP       CopyRgn(PC)

;---------------------------------------------------------------------------------------------------
; SetPt                                                                                     $0131D6
;
; Makes a point from 2 coordinates. The 2 arguments on the stack already have the form of a Point.
; Thus one MOVE is sufficient.
;
; In:    4(SP).W  the vertical coordinate
;        6(SP).W  the horizontal coordinate
;        8(SP).L  the address of the point
; Out:   the point. The routine removes the arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:556-565
;
;---------------------------------------------------------------------------------------------------
SetPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EqualPt                                                                                   $0131E0
;
; Tells if 2 points are equal. One comparison of 32 bits compares the 2 coordinates.
;
; In:    4(SP).L  point 2
;        8(SP).L  point 1
; Out:   (SP).B  1 = equal, 0 = different
; Uses:  D0, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:568-580
;---------------------------------------------------------------------------------------------------
EqualPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        CMP.L     (SP)+,D0
        SEQ       (SP)
        NEG.B     (SP)                          ; -1 becomes 1, the TRUE of Pascal
        JMP       (A0)
