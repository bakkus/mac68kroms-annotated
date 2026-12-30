; InitCursor.s
; Makes the standard arrow the cursor and shows it
;
; This introduction is about the 32 files from InitCursor.s to EqualPt.s.
;
; QuickDraw is the part of the ROM that draws. It has the files from InitCursor.s to CRSRCORE.s. In
; the Portable, it can also play pictures of version 2, but it draws them in black and white. The
; parts up to WHERE TO START are about all of QuickDraw. The last 3 parts are about the first 32
; files, from InitCursor.s to EqualPt.s.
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
; DrText, DrawLine, DrawArc, BitBlt and RgnBlt use A5 for other data in their loops, and in the
; Portable PAINTVECTOR and BITMAPRGN too. They keep the A5 of the program on the stack.
;
; THE PORT. A port (GrafPort, 108 bytes) has a bitmap, 2 clip regions, the pen, the text values and
; the colors. The coordinates of a call are local: the top left of portBits.bounds has those of the
; first pixel of the bitmap. Most calls draw only in the area that the bitmap, visRgn and clipRgn
; have in common. If pnVis is negative, the standard routines do not draw. If picSave, rgnSave or
; polySave is not 0, a picture, a region or a polygon is open. OpenPicture, OpenRgn and OpenPoly
; also call HidePen. If pnVis was not more than 0, the next calls do not draw on the screen. A call
; goes only into the record, if the record can contain it: a polygon has only lines.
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
;     FASTLINE      a horizontal or vertical line of 1 pixel: black, white or inverted
;     DrText        plain text. Other text goes through a buffer to StretchBits
;     CopyMask      bits through a mask bitmap
;
; THE FILES. Each line has the first file of a group, and its introduction is about the full group.
;
;     InitCursor.s          globals, ports, points, masks, DrawSlab
;     StdText.s             text: StdText, StdTxMeas, DrText
;     StdLine.s             the pen and the lines: StdLine, DrawLine, PutLine
;     StdRect.s             rectangles: StdRect, PushVerb, RSect
;     BitBlt.s              BitBlt and RgnBlt, and StdRRect for the round rectangles
;     FrameRoundRect.s      round rectangles, ovals, arcs, angles: DrawArc
;     StdPoly.s             polygons and regions: RgnOp, SeekRgn, PackRgn. Also StdBits
;     CopyBits.s            CopyBits, CopyMask, ScrollRect, PackBits, StretchBits
;     StdComment.s          pictures: CheckPic, PutPicVerb, PicItem. Also the scale: MapPt
;     CRSRCORE.s            the cursor on the screen
;
; WHERE TO START. Read InitGraf and InitPort first. Then read FrameRect, CallRect, StdRect and
; FrRect, which show the path of a call. Then read RgnBlt.
;
; THE FIRST 32 FILES have small routines, most of them without a relation:
;
;     - The cursor calls jump through vectors in low memory (JHideCursor to JCrsrObscure). The
;       start-up code sets these vectors to the routines in CRSRCORE.s.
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
; InitCursor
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
        JMP       (A0)                          ; InitCursor_CRSRCORE
