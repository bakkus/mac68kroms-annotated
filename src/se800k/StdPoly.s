; StdPoly.s
; The standard routine that draws a polygon with a verb
;
; This introduction is about the files from StdPoly.s to StdBits.s.
;
; A region is a set of pixels, of any shape. QuickDraw uses regions for the area where it can draw
; (clipRgn and visRgn). These files make, change and draw regions and polygons for the traps of a
; program. The other modules use TrimRect, InitRgn and SeekRgn to draw only in a region.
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
;     a drawing         OpenRgn starts the buffer rgnBuf and hides the pen. Lines and framed shapes,
;                       but not arcs, then add their points (PutLine, PutRect, PutOval, PutRgn).
;                       CloseRgn sorts them (SortPoints) and removes pairs of equal points
;                       (CullPoints).
;     two regions       RgnOp makes the points in the correct order, without equal points.
;     a new size        PutRgn makes the points of the region. MapRgn maps each point, and then
;                       does the same steps as CloseRgn.
;
; This method has an effect that a program can see. If 2 shapes in an open region overlap, the area
; that is in the 2 shapes is not in the region.
;
; TWO REGIONS. SectRgn, UnionRgn, DiffRgn and XorRgn go to DoRgnOp. It has a fast way for easy
; conditions, for example the intersection of 2 rectangles. If there is none, RgnOp goes down
; through the 2 regions together. At each v with a change it does 3 steps:
;
;     1. XorScan adds the differences to the last row of A or B. A row is a sorted list of h values.
;     2. SectScan, DiffScan, UnionScan or XorScan makes the row of the result.
;     3. XorScan compares it with the last row of the result. The differences are the new points.
;
; InsetRgn also uses RgnOp, if the region is not a rectangle. RgnOp can move only the left and right
; edges. Thus InsetRgn puts h in the position of v and v in the position of h for all points. Then
; it does the same work again for the top and bottom edges.
;
; A REGION AS A MASK. Routines such as RgnBlt, DrawArc and DrawLine use one row of a region at a
; time, as bits. InitRgn makes a buffer for one row on the stack and fills a state record. SeekRgn
; then gives the row for a v. It inverts the bits between the 2 points of each pair. The state
; record has 24 bytes:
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
; The data only goes down. To go up, SeekRgn starts again at the top. It cannot read a rectangle,
; which has no data. Its callers make the mask of a rectangle in a different way. TrimRect tells the
; drawing code if the part of a region in a rectangle is also a rectangle. Then no mask is
; necessary.
;
; POLYGONS. A polygon has a size, the bounds and a list of points. While a polygon is open, DoLine
; adds each line to it. FramePoly draws only these lines. The other verbs go to DrawPoly. In the SE,
; it records the lines and a line back to the first point as a region, and then fills this region.
; In the Portable, it makes no region.
;
; STDBITS. This is the standard routine for CopyBits into the current port. It writes the bits into
; an open picture, and draws them with StretchBits.
;
; WHERE TO START. Read PtInRgn, PutRgn and PackRgn for the data, and then CloseRgn. SeekRgn is next.
; For RgnOp, read XorScan and SectScan first. RgnOp keeps its rows in 5 buffers on the stack. They
; get the free space above the heap, minus 1024 bytes, but each is smaller than 32768 bytes. If
; less than 1224 bytes are free, each buffer has 40 bytes.

;---------------------------------------------------------------------------------------------------
; StdPoly
;
; The standard routine that draws a polygon with a verb. First it records the operation in the open
; picture. Then it frames the polygon with lines, or fills it (DrawPoly): in the SE as a region, in
; the Portable without a region. Before a fill, it makes sure that the bounds of the polygon, visRgn
; and clipRgn have a common part.
;
; PROCEDURE StdPoly(verb: GrafVerb; poly: PolyHandle)
;
; In:    8(SP).B  verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:79-136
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
        JSR       DPutPicByte(PC)
        ; A polygon and a region both start with their size in bytes. Thus the routine for regions
        ; can also record a polygon.
        MOVE.L    stpPoly(A6),-(SP)
        JSR       PutPicRgn(PC)
StdPoly.NOTPIC:
        MOVEA.L   stpPoly(A6),A2
        TST.B     D7
        BNE.S     StdPoly.NOTFR                 ; not frame
        MOVE.L    A2,-(SP)
        JSR       FrPoly(PC)
        BRA.S     StdPoly.GOHOME
StdPoly.NOTFR:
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
        JSR       RSect(PC)
        BEQ.S     StdPoly.GOHOME                ; they do not touch: no operation
        MOVE.L    A2,-(SP)
        JSR       PushVerb(PC)                  ; push the mode and the pattern of the verb
        JSR       DrawPoly(PC)
StdPoly.GOHOME:
        MOVEM.L   (SP)+,D5-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
