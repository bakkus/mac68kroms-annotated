; StdPoly.s
; The standard routine that draws a polygon with a verb
; $021372-$021428
;
; This introduction is about 3 groups of files in `rom.s`: the round rectangles and polygons, the
; regions, and the angles and region operations.
;
; ROUND RECTANGLES AND POLYGONS. These files have the calls for the 2 shapes. They write no pixels,
; because other files do that work:
;
;     DrawArc in DrawArc.s               a round rectangle
;     DrawLine in DrawLine.s             the lines of a polygon
;     DrawRgn in DrawRgn.s               the area of a polygon
;
; The text at the start of InitCursor.s has the steps from the call to the pixels.
;
; ROUND RECTANGLES. The 2 oval sizes are the width and the height of the corners. For DrawArc, this
; shape is an arc of 360 degrees. With the verb frame, StdRRect also adds the outline to an open
; region (PutOval).
;
; THE DATA OF A POLYGON. A PolyHandle points to a block with the size in bytes (polySize), the
; bounds (polyBBox) and the points, 4 bytes for each. The size is a word. The last point can be
; different from the first one.
;
; HOW A POLYGON IS MADE. OpenPoly makes a block with space for 32 points, puts its handle into
; thePoly, and hides the pen. It sets polySave of the port to 1, the sign that a polygon is open.
; DoLine adds the end of each line to the block. For the first line it also adds the start. No other
; call adds a point to a polygon. ClosePoly calculates the bounds. Then it gives the memory that is
; not in use back, and shows the pen.
;
; HOW A POLYGON IS DRAWN. FramePoly draws the lines with DoLine, but no line back to the first
; point. The other verbs fill the area. No routine can fill a polygon directly, thus DrawPoly makes
; a region from it:
;
;     1. It opens a region and draws the lines of the polygon, and one line back to the first point.
;        For each line, PutLine adds points to the region.
;     2. CloseRgn makes the region from these points.
;     3. DrawRgn fills the region with the mode and the pattern of the verb.
;
; The pen draws below and to the right of the points. Thus the rectangle for STDDEVLOOP is larger
; than the bounds, by the size of the pen on each side. MapPoly is for a picture in a new size.
;
; REGIONS. A region is a set of pixels, and can have all possible shapes. QuickDraw uses regions for
; the area where it can draw (clipRgn and visRgn). These files make, change and draw regions for the
; traps of a program. The other files use TrimRect, InitRgn and GETSEEK to draw only in a region.
;
; THE DATA OF A REGION. A region handle points to a block with the size in bytes (rgnSize), the
; bounds (rgnBBox) and the data. A rectangle has no data, and its size is 10. For each other shape,
; the data is a list of inversion points. An inversion point (v, h) changes the state of all pixels
; that have the same v or more and the same h or more. The state is "in" or "not in".
;
; Thus a pixel is in the region if the number of points that change it is odd (PtInRgn). For each v
; that has points, the data has the v one time, then its h values from left to right, then $7FFF.
; One more $7FFF ends the data. The h values are always in pairs.
;
; An example is an L. It is a rectangle from (10,10) to (20,30), with a rectangle from (20,10) to
; (40,20) below it. The first number of a point is always v.
;
;     offset  words                 meaning
;      0      36                    rgnSize
;      2      10, 10, 40, 30        rgnBBox: top, left, bottom, right
;     10      10, 10, 30, $7FFF     from v = 10 on, the pixels with h = 10 to 29 are in
;     18      20, 20, 30, $7FFF     from v = 20 on, the pixels with h = 20 to 29 are not in
;     26      40, 10, 20, $7FFF     from v = 40 on, the pixels with h = 10 to 19 are not in
;     34      $7FFF                 the end
;
; The entry for v = 20 has only the difference from the row above. It does not contain h = 10,
; because the left edge does not change there. The pixel (25,25) gets a change from (10,10) and from
; (20,20). These are 2 points, thus it is not in the region.
;
; HOW A REGION IS MADE. The routines first make a buffer with the points in 4 bytes each, v and then
; h. PackRgn makes a region from this buffer. The points come from:
;
;     a drawing         OpenRgn starts the buffer rgnBuf and hides the pen. Lines, and rectangles,
;                       round rectangles, ovals and regions with the verb frame, then add their
;                       points (PutLine, PutRect, PutOval, PutRgn). CloseRgn sorts them
;                       (SortPoints) and removes pairs of equal points (CullPoints).
;     two regions       RgnOp makes the points in the correct order, without equal points.
;     a new size        PutRgn makes the points of the region. MapRgn maps each point, and then
;                       does the same steps as CloseRgn.
;
; This method has an effect that a program can see. If 2 shapes in an open region overlap, the area
; that is in the 2 shapes is not in the region.
;
; TWO REGIONS. SectRgn, UnionRgn, DiffRgn and XorRgn go to DoRgnOp. It has a fast procedure for easy
; conditions, for example the intersection of 2 rectangles. If there is none, it calls RgnOp.
; InsetRgn also uses RgnOp, if the region is not a rectangle. RgnOp can move only the left and right
; edges. Thus InsetRgn puts h in the position of v and v in the position of h for all points. Then
; it does the same work again for the top and bottom edges.
;
; HOW A REGION IS DRAWN. DrawRgn gives the region to StretchBits as a third clip region, with its
; bounds as the rectangle and a pattern as the source. For a frame, FrRgn makes a copy that is
; smaller by the size of the pen (InsetRgn), and draws the region minus this copy. A rectangle goes
; to FRMRECT.
;
; A REGION AS A MASK. The routines that draw use one row of a region at a time, as bits. InitRgn
; makes a buffer for one row on the stack and fills a state record. SeekRgn then gives the row for a
; v. It inverts the bits between the 2 points of each pair. The state record has 24 bytes:
;
;     $00  rgnPtr      the region
;     $04  dataPtr     the next entry of the data
;     $08  scanBuf     the buffer
;     $0C  scanSize    its size in longs, minus 1
;     $0E  thisV       the buffer is correct from this v
;     $10  nextV       up to the row above this v
;     $12  minH, maxH  the limits for the bits
;     $16  leftH       the h of the first bit
;
; SeekRgn can go down (SEEKDOWN) and up (SEEKUP). If a pair inverts the same bits 2 times, they do
; not change. Thus SEEKUP inverts the pairs of each row again until it gets to the row. For a row
; above the region, the code clears the buffer. SeekRgn cannot read a rectangle, which has no data.
; Its callers make the mask of a rectangle without it.
;
; THE MASK IN THE DEPTH OF THE SCREEN. SeekRgn gives 1 bit for each pixel. But a screen can have
; more bits for each pixel, and the mask must then have the same depth. A maximum of 3 regions, and
; a mask bitmap from CopyMask, can clip a transfer. GETSEEK selects a routine for these conditions,
; one time before the first row. StretchBits, RgnBlt, DrawLine and DrawArc then call this routine
; for each row. It moves the regions to the row and makes the AND of their bits. Then it writes each
; bit 1 to 32 times (SINGLE to ExpMask32). If the row has the same mask as the row before, it does
; no work. With a mask bitmap, it always makes the mask again.
;
; TrimRect tells the routines that draw if the part of a region in a rectangle is also a rectangle.
; Then no mask is necessary.
;
; ANGLES AND REGION OPERATIONS. These files have 3 parts: the calls for angles, PutOval, and the
; calculations with regions (PackRgn and RgnOp). The text above tells what an inversion point is,
; and what the data of a region looks like.
;
; ANGLES. 0 degrees is up, and a positive angle goes clockwise. A slope is the horizontal movement
; for each row down, thus -tan(angle). SlopeFromAngle has a table of the tangents, for equal sides.
; DrawArc multiplies the slope by width / height. AngleFromSlope has no table. It tries 0, 1, 2
; degrees and more with the code of SlopeFromAngle. PtToAngle gives the angle of a point, relative
; to the rectangle. Thus a program can use the result for PaintArc.
;
; PUTOVAL adds the outline of an oval or a round rectangle to an open region. It goes down row by
; row with InitOval and BumpOval, as DrawArc does. The top and the bottom edge give 2 points each. A
; row gives other points only where the left or the right edge moves. There it writes 2 points: the
; new position and the last one. If a new point is equal to the last one, PUTPT removes the two.
;
; PACKRGN makes a region from a sorted list of points. 4 points are a rectangle, and less than 4 are
; an empty region. For more points it writes each v one time, and the h values after it. The size
; and the bounds come from the points.
;
; RGNOP calculates with 2 regions, or insets one. It goes down through the 2 regions together. A row
; is a sorted list of h values, and $7FFF ends it. At each v with a change it does 3 steps:
;
;     1. XorScan adds the differences to the last row of A or B.
;     2. SectScan, DiffScan, UnionScan, XorScan or InsetScan makes the row of the result.
;     3. XorScan compares it with the last row of the result. The differences are the new points.
;
; The callers give the operation as a number: 0 = intersection, 2 = A minus B, 4 = union,
; 6 = exclusive OR, 8 = inset. DoRgnOp and InsetRgn let the buffer for the points become larger.
; TrimRect does not. It gives space for 6 points, because it only looks if the result has 4 points
; and is a rectangle.
;
; RgnOp keeps its rows in 5 buffers on the stack. The size of each buffer is 1/5 of the free space
; above the heap, after 1024 bytes are subtracted from it. If this is more than 32767 bytes, the
; size is 30000 bytes. If the free space is less than 1224 bytes, each buffer has 40 bytes, and no
; code looks if a row is longer. A rectangle has no data, thus Expand makes the 2 rows for it in the
; stack frame.
;
; FAULTS. StdPoly has a fault.

;---------------------------------------------------------------------------------------------------
; StdPoly                                                                                   $021372
;
; The standard routine that draws a polygon with a verb. First it records the operation in the open
; picture. Then STDDEVLOOP draws the polygon on each screen that it touches.
;
; There is a fault in the record. The opcode goes into the picture as one byte ($02138E). A picture
; of version 2 has opcodes of 2 bytes at even offsets. After a polygon, such a picture is not
; correct, and DrawPicture reads the first byte of the polygon as a part of the opcode. PICT version
; 2 is the format for a color port. A system patch corrects the fault (PatchIIROM.a:653,
; QuickPolysMacIIPatch.a:1218).
;
; PROCEDURE StdPoly(verb: GrafVerb; poly: PolyHandle)
;
; In:    8(SP).B  verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Polygons.a:38-79
;---------------------------------------------------------------------------------------------------
StdPoly:
        LINK.W    A6,#-8                        ; space for one Rect
        MOVEM.L   D5-D7/A2-A4,-(SP)
        MOVE.B    stpVerb(A6),D7
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.S     StdPoly.NOTPIC                ; no open picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns, if they changed
        MOVEQ     #$70,D0                       ; picture opcodes $70 to $74, one for each verb
        ADD.W     D7,D0
        JSR       DPutPicByte(PC)               ; the fault: only one byte
        ; A polygon and a region both start with their size in bytes. Thus the routine for regions
        ; can also record a polygon.
        MOVE.L    stpPoly(A6),-(SP)
        JSR       PutPicRgn(PC)
StdPoly.NOTPIC:
        PEA       StdDraw_StdPoly(PC)           ; the routine that draws
        PEA       GetRect_StdPoly(PC)           ; the routine that gives the rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D5-D7/A2-A4
        UNLK      A6
        RTD       #6

;---------------------------------------------------------------------------------------------------
; GetRect_StdPoly                                                                           $0213B2
;
; Gives STDDEVLOOP the rectangle around the polygon. STDDEVLOOP calls it with A6 at the frame of
; StdPoly. The lines of a frame go outside of the bounds by the size of the pen. Thus the routine
; makes the rectangle larger by this size on all sides.
;
; StdDraw_StdPoly is the second routine for STDDEVLOOP, with the same A6. It draws the polygon on
; one device. To frame, it draws the lines. For the other verbs it fills the polygon, if its bounds
; touch the bounds of the visible region and of the clip region.
;
; In:    4(SP).L  address for the result
;        A3.L  the port
;        A6.L  frame of StdPoly
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Name:  Apple, Polygons.a:88 (GetRect)
; Apple: QuickDraw/Polygons.a:88-142
;---------------------------------------------------------------------------------------------------
GetRect_StdPoly:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the result
        MOVE.L    D0,-(SP)
        MOVEA.L   stpPoly(A6),A0
        MOVEA.L   (A0),A0
        LEA       polyBBox(A0),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0),(A1)                     ; bottom and right
        PEA       -4(A1)                        ; the start of the result
        MOVE.L    pnSize(A3),D0
        NEG.W     D0                            ; minus the width of the pen
        MOVE.W    D0,-(SP)
        SWAP      D0
        NEG.W     D0                            ; minus its height
        MOVE.W    D0,-(SP)
        JSR       ([$10A4.W,ZA0,ZA0.W])         ; _InsetRect: a negative distance makes the rectangle larger
        RTS
StdDraw_StdPoly:
        ; In: D7.B the verb, A3 the port, A4 the globals, A6 the frame of StdPoly. StdPoly saved D7
        ;     and A2-A4.
        MOVEA.L   stpPoly(A6),A2
        TST.B     D7
        BNE.S     GetRect_StdPoly.NOTFR         ; not frame
        MOVE.L    A2,-(SP)
        JSR       FrPoly(PC)
        BRA.S     GetRect_StdPoly.DONE
GetRect_StdPoly.NOTFR:
        MOVEA.L   (A2),A0                       ; the bounds of the polygon
        PEA       polyBBox(A0)
        MOVEA.L   visRgn(A3),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #3,-(SP)                      ; 3 rectangles
        PEA       -stpMinRect(A6)               ; the result is not used, only the Z flag
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BEQ.S     GetRect_StdPoly.DONE          ; the polygon does not show
        MOVE.L    A2,-(SP)
        JSR       ([$1A60.W,ZA0,ZA0.W])         ; trap $AB18: PushVerb pushes the mode and the pattern
        JSR       DrawPoly(PC)
GetRect_StdPoly.DONE:
        RTS
