; InitCursor.s
; Sets the cursor to the arrow of QuickDraw and makes it visible, with level 0
; $01D706-$01D718
;
; This introduction is about the 41 files from ALLOCCURSOR.s to PORTTOMAP.s.
;
; QuickDraw is the part of the ROM that draws. The text up to THE MODULES is about all of QuickDraw.
; The parts after it are about these 41 files.
;
; COLOR QUICKDRAW. The QuickDraw of this ROM is the one of Inside Macintosh, Volume V. It has 3 new
; functions:
;
;     - A pixel can have 1, 2, 4 or 8 bits. Its value is an index in a table of colors.
;     - One call can draw on more than one screen, and each screen can have a different depth.
;     - A port can have RGB colors, patterns with colors, and arithmetic transfer modes.
;
; A program for the first QuickDraw knows only bitmaps with 1 bit for each pixel. If it draws on the
; screen, the ROM draws in the depth of the screen for it.
;
; THE GLOBALS. The variables of QuickDraw are in the memory of the program. InitGraf puts the
; address of thePort into the long word at (A5). Thus the code gets the current port in 2 steps:
;
;     MOVEA.L   GrafGlobals(A5),A0      A0 = the globals
;     MOVEA.L   thePort(A0),A0          A0 = the current port
;
; These names have the value 0, and many routines use only (A5) and (A0). The other globals are
; at negative offsets from thePort:
;
;     -8      white. Before it are black, gray, ltGray and dkGray (-$28), each with 8 bytes.
;     -$6C    arrow, the standard cursor.
;     -$7A    screenBits, the BitMap of the main screen.
;     -$7E    randSeed.
;     -$82    wideOpen, the handle of a region with all coordinates. The region is at -$90.
;     -$98    rgnMax, rgnIndex and rgnBuf: the points of the open region.
;     -$A4    polyMax and thePoly: the open polygon.
;     -$A8    patAlign, a change of the position of the patterns.
;     -$B0    fontPtr, the output record of the Font Manager.
;     -$B4    playIndex, and playPic at -$9C: the picture that DrawPicture plays.
;
; The values that all programs use together are in low memory:
;
;     DeviceList      the first graphics device. MainDevice is the one with the menu bar.
;     TheGDevice      the current device. A color becomes a pixel value for this device.
;     SrcDevice       the device for the source of a copy.
;     HiliteMode      if bit 7 is 0, the next XOR is a highlight. HiliteRGB is the color of the
;                     system for it.
;     QDColors        the RGB values of the 8 colors of the first QuickDraw.
;     PortList        the list of the ports that OpenPort and OPENCPORT opened.
;     QDErr           the last error of Color QuickDraw or the Color Manager.
;
; THE TWO TYPES OF PORT. A program can use a GrafPort or a color port, the CGrafPort. Each has 108
; bytes, and most fields are the same. Thus a call accepts each type. The 2 high bits of the word at
; 6 are 1 in a color port only, and the routines test bit 15 of this word.
;
;     offset  GrafPort                      color port
;     $00     device                        the same
;     $02     portBits: address             portPixMap, the handle of a PixMap
;     $06       rowBytes                    portVersion, with the 2 high bits
;     $08       bounds, 8 bytes             grafVars, chExtra and pnLocHFrac
;     $10     portRect, visRgn, clipRgn     the same
;     $20     bkPat, 8 bytes                bkPixPat (a handle), rgbFgColor
;     $28     fillPat, 8 bytes              the end of rgbFgColor, rgbBkColor
;     $30     pnLoc, pnSize, pnMode         the same
;     $3A     pnPat, 8 bytes                pnPixPat and fillPixPat (2 handles)
;     $42     pnVis and the text fields     the same
;     $50     fgColor and bkColor:          the pixel values of the 2 RGB colors
;             numbers of the 8 colors
;     $58     colrBit: the plane to draw    not used
;     $5C     picSave, rgnSave, polySave    the same
;     $68     grafProcs, a QDProcs          grafProcs, a CQDProcs
;
; grafVars is the handle of a record with the operand of the arithmetic modes (OpColor) and the
; highlight color.
;
; The coordinates of a call are local: the top left of the bounds has those of the first pixel. A
; call draws only where the bitmap, visRgn and clipRgn intersect. If pnVis is negative, the standard
; routines do not draw. If picSave, rgnSave or polySave is not 0, a picture, a region or a polygon
; is open. OpenPicture, OpenRgn and OpenPoly also call HidePen. If pnVis was not more than 0, the
; next calls do not draw on the screen. They go only into the record, if the record can contain
; them.
;
; THE RECORDS FOR COLOR.
;
;     PixMap        a BitMap with more fields: the depth and the color table. Bit 15 of rowBytes
;                   is 1.
;     color table   the RGB value for each pixel value, and a seed. A new seed tells that the table
;                   changed.
;     GDevice       a graphics device, usually a screen. It has a rectangle in global coordinates, a
;                   PixMap, and an inverse table that changes a color to a pixel value.
;     PixPat        a pattern. patType 0 has 8 bytes and the 2 colors of the port. 1 has a PixMap. 2
;                   (ditherPat) has dots of 4 colors that show one RGB color together.
;
; BITSTOPIX makes a PixMap record from a BitMap, a PixMap or the field portBits of a color port.
; Thus the routines that draw always get a PixMap. If the address is that of the main screen, the
; result is the PixMap of the current device. A GrafPort has a copy of screenBits, with this
; address. Thus it can draw in color, and on all screens.
;
; HOW A CALL DRAWS. The verb tells what to do with a shape: 0 = frame, 1 = paint, 2 = erase,
; 3 = invert, 4 = fill. PaintOval is an example:
;
;     1. PaintOval puts the verb into D0. CallOval adds it to the arguments and jumps to the
;        ovalProc of the port, or to StdOval if grafProcs is 0.
;     2. StdOval calls CheckPic, and records the oval if a picture is open.
;     3. STDDEVLOOP calls the draw routine of StdOval. If there are 2 screens or more, and the port
;        is on the screen, it does this one time for each that the oval touches. It writes each
;        device into TheGDevice (StdRect.s).
;     4. The draw routine adds the outline to an open region, only for the verb frame. PushVerb
;        gives the transfer mode and the pattern for the verb.
;     5. DrawArc draws. BITSTOPIX gives the PixMap, ColorMap the mode and the 2 pixel values, and
;        RSect the rectangle that can show. ShieldCursor hides the cursor if it is there.
;        PatExpand makes the pattern in the depth of the screen. Then a loop writes the rows, only
;        in the clip area, and ShowCursor shows the cursor again.
;
; Lines, text and CopyBits have no verb, but they also go through grafProcs and CheckPic. For
; CopyBits this is true only if the destination is the bitmap of the port. CopyMask does not go
; through grafProcs. ScrollRect calls CopyBits, but no picture records it.
;
; GRAFPROCS. A program can replace the standard routines. If grafProcs is 0, step 1 gets the address
; of StdOval from the trap table in RAM. Thus a patch of the trap _StdOval also has an effect. If
; not, it points to a record with 13 addresses. They are for text, lines, 6 shapes, bits, comments,
; the width of text, and the read and write of picture data. The record of a color port has one
; more, for the picture opcodes that the ROM does not know. The callers do not examine an address,
; thus the program must supply all of them. SetStdProcs and SetStdCProcs fill the record.
;
; Many calls between the modules also go through the trap table, with trap numbers from $AB00 on.
; Thus a patch can replace an internal routine, or the loop for one mode.
;
; WHO CHANGES THE PIXELS. The shapes, the text and the bits come to these routines:
;
;     StretchBits   rectangles, regions, bits, usual text, and horizontal or vertical lines. For a
;                   new size, a new depth, new colors or a mask bitmap, it does the transfer.
;     BitBlt        called by StretchBits if none of these conditions is true, or for a pattern. The
;                   clip area is a rectangle.
;     RgnBlt        the same, if the clip area is not a rectangle.
;     DrawSlab      one row of a curve, or of a line that is not horizontal or vertical. DrawLine
;                   and DrawArc call it.
;     FASTLINE      a line of 1 pixel in black or white, horizontal or vertical, in an old port.
;     DrText        black srcOr text with no style or scale, if the font has the depth of the screen
;                   and the clip area is a rectangle. It makes all other text in a buffer and calls
;                   StretchBits.
;
; TRANSFER MODES. The modes 0 to 7 are for a source, and 8 to 15 for a pattern, as in the first
; QuickDraw. The modes 32 to 39 are arithmetic. They calculate with the RGB values of the source and
; the destination. Their names are blend, addPin, addOver, subPin, transparent, adMax, subOver and
; adMin. Mode 50 is the highlight. With a pattern, these numbers are 8 higher.
;
; THE MODULES.
;
;     Calls of a program, with the standard routines:
;       StdRect.s              rectangles. Also STDDEVLOOP, PushVerb and RSect
;       DrawArc.s              ovals and arcs. Also the sort of the points of a region
;       StdPoly.s              round rectangles and polygons
;       StdPoly.s              regions, and the masks from regions
;       StdLine.s              the pen and lines
;       StdText.s              text and its width
;       StdBits.s              CopyBits, CopyMask, ScrollRect, SeedFill, PackBits
;       StdComment.s           pictures
;       InitCursor.s           cursor calls, bits, Random, the 8 colors, GetPixel. Also ColorMap
;       InitCursor.s           InitGraf, ports, coordinates, points
;     Below them:
;       StretchBits.s          StretchBits, and its loops for a new width or depth
;       SCALERTN.s             its loop for a new depth or color table
;       BitBlt.s               BitBlt
;       RgnBlt.s               RgnBlt
;       DrawLine.s             DrawLine
;       DrawArc.s              DrawArc
;       DrawSlab.s             DrawSlab
;       DrText.s               DrText
;       StdPoly.s              angles, PutOval, PackRgn and RgnOp
;       StdComment.s           the data of pictures, CheckPic, and the maps of points
;     For color:
;       OPENCPORT.s            color ports, color tables, PixMaps, BITSTOPIX
;       GETCCURSOR.s           PixPats, color cursors and color icons
;       BLOCKHEAD.s            graphics devices, and the state of the screens from 'scrn'
;       UPDATEPIXMAP.s         the Color Manager: RGB colors, inverse tables, changes of a table
;     Not for one port:
;       FontManager.s          the Font Manager, which finds the font for the text
;       CRSRCORE.s             the cursor on the screen, and its movement
;
; PORTS.
;
;     - NewHandle, SetHSize, RNEWHANDLE and RSETHSIZE get the memory for QuickDraw. If there is not
;       sufficient memory, the system stops with error 25.
;     - InitGraf fills the globals. screenBits is for programs that know only bitmaps: its rowBytes
;       is that of the screen, divided by the depth. The first call after the start of the machine
;       also makes QDColors and PortList. In the first call after OPENSLOTS opened all drivers,
;       CHECKDEVICES puts the screens in the state that the user selected.
;     - OpenPort opens a GrafPort. OPENCPORT in OPENCPORT.s opens a color port. INITSHARED
;       fills the fields that are the same in each type of port.
;     - PORTTOMAP gives the BitMap or the PixMap of a port.
;     - The other routines are the calls for coordinates, the clip region and points.
;
; THE FIRST 18 FILES, from ALLOCCURSOR.s to StuffHex.s, have small routines, most of them without a
; relation. The large one is ColorMap. It prepares the mode and the colors for each transfer of
; pixels.
;
; THE CURSOR. InitCursor to ObscureCursor are the calls of a program. They jump through vectors in
; low memory (JInitCrsr, JSetCrsr, JSetCCrsr, JHideCursor, JShowCursor, JShieldCursor and
; JCrsrObscure) to the code in CRSRCORE.s. Thus a program can replace this code. InitGraf calls
; ALLOCCURSOR, which makes the data of the color cursor for the depth of each active screen.
;
; BITS AND NUMBERS. The calls from BitNot to BitClr, and StuffHex, do not use the port. Random
; changes randSeed in the QuickDraw globals. LeftMask, RightMask and BitMask give the masks for one
; word of a row, and GetMaskTab gives the address of the table with all of them. The Font Manager
; uses this table. The routines that draw do not use it: they make their masks with shifts.
;
; THE 8 COLORS. The first QuickDraw has 8 colors. Each color is a number, with one bit for each
; plane of a printer or a screen. In a GrafPort, ForeColor and BackColor write this number into the
; port. For a color port, they get the RGB value of the color from the table at QDColors. Then they
; call _RGBForeColor or _RGBBackColor.
;
; ColorMap. StretchBits, DrawLine and DrawArc call it before they draw. The first part of their
; stack frames is the same, and ColorMap uses it through A6.
;
; The mode is first. If bit 7 of HiliteMode is 0, srcXor and patXor become the highlight mode (50).
; In this mode, the background color and the highlight color change places, and all other pixels
; stay. ColorMap then sets the bit again, thus a highlight is for one call only. If the destination
; has 1 bit for each pixel, one of the modes 0 to 3 replaces an arithmetic mode or a highlight. For
; example, the mode blend becomes srcCopy.
;
; Then the 2 colors. qfFColor and qfBColor get the pixel value of the foreground and of the
; background, as many times as it goes into 32 bits. Thus one loop is good for all depths. A color
; port has these pixel values in fgColor and bkColor. For a GrafPort, OldColorToPixel finds them for
; the current device. An XOR, a highlight, a pattern with colors and text in a color font do not use
; the 2 colors.
;
; A GrafPort can also draw only one plane. This occurs if the destination has 1 bit for each pixel,
; or if ColorBit set colrBit to more than 0, for example for a printer. Then only the bit colrBit of
; the 2 color numbers has an effect. ColorMap changes the mode and the pattern for it, and the
; transfer has no colors. For example, white on black becomes an inverted copy.
;
; For an arithmetic mode or a highlight, ColorMap also gets these values:
;
;     - the operand of the mode (OpColor) and the highlight color. A color port has them in the
;       record behind grafVars. For a GrafPort, the operand is black, white or gray
;     - the color table of the current device, which changes a pixel to a color
;     - its inverse table, which changes a color to a pixel (UPDATEPIXMAP.s)
;
; ONE PIXEL. GetPixel and GETCPIXEL read a pixel with ReadPortPixel. If the port is on the screen,
; the routine looks for the device with the point. Each screen has different memory, and can have a
; different depth.
;
; A slab is a part of one row, from a left to a right coordinate. A shape that is not a rectangle
; has different edges in each row. Thus the code draws one slab for each part of a row. DrawLine
; does this for a slanted line (DrawLine.s), and DrawArc for ovals, round rectangles and arcs
; (DrawArc.s). The loops draw with a pattern. There are none for a source. The text of BitBlt.s
; tells about the modes, the colors and the 2 forms of a pattern.
;
; HOW A SLAB IS DRAWN. The caller first gets the address of a loop, one time for the full shape:
;
;     SlabMode       a loop for each mode
;     FastSlabMode   FAST8, FAST10 or FAST11: fill with the foreground, invert, or fill with the
;                    background
;
; The 3 fast loops read no pattern and no mask row. The callers use them if the clip area is a
; rectangle, the pattern of an old port is black or white, and the mode is below $20. For each slab,
; the caller then calls DrawSlab. It cuts the slab at the left and right side of a rectangle. It
; makes a mask for the first long word and one for the last, and jumps to the loop. The RTS of the
; loop returns to the caller of DrawSlab.
;
; THE MASK ROW. For the loops of SlabMode, the caller also has a mask of the clip regions for the
; row. It has a 1 in each bit that can change, and the depth of the destination. GETSEEK (GETSEEK.s)
; selects the routine that makes it. If all clip regions are rectangles, the mask is the same for
; each row. Then the caller makes it one time with XorSlab, which inverts the bits between 2
; coordinates. StretchBits uses XorSlab for the same function.
;
; THE LOOPS OF SlabMode. There are 17, and each has an entry in the trap table, from trap $AB80.
; Thus a patch can replace one of them. The entries are in the order of this table:
;
;     SLMASK8 to SLMASK11     patCopy, patOr, patXor and patBic with a small pattern
;     SLXMASK8 to SLXMASK11   the same with a large pattern
;     SLAVG, SLADDPIN,        the arithmetic modes $20 to $27, with a small or a large pattern
;     SLADDOVER, SLSUBPIN,
;     SLTRANSPARENT, SLMAX,
;     SLSUBOVER, SLMIN
;     SLHILITE                the highlight, with a small or a large pattern
;
; The first 8 loops do 32 bits at a time. In SLMASK8 to SLMASK11, the entry is at the end of the
; loop, at the test for the last long word. The other 9 do one pixel at a time. SlabArithSetup
; prepares their registers. They use the frame of the caller for the pattern and the color tables,
; because its first part is the same in DrawLine and DrawArc.

;---------------------------------------------------------------------------------------------------
; InitCursor                                                                                $01D706
;
; Sets the cursor to the arrow of QuickDraw and makes it visible, with level 0.
;
; PROCEDURE InitCursor
;
; In:    A5.L  the pointer to the QuickDraw globals is at (A5)
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/LCursor.a:50-59
; Map:   INITCURSOR
;---------------------------------------------------------------------------------------------------
InitCursor:
        MOVEA.L   (A5),A0
        PEA       arrow(A0)                     ; the arrow is a QuickDraw global
        JSR       ([$F44.W,ZA0,ZA0.W])          ; _SetCursor
        MOVEA.L   JInitCrsr,A0
        JMP       (A0)                          ; $01AC18, unless a program changed the vector
