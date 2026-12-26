; 0160F2-QDRegions.s
; QuickDraw: polygons, regions and StdBits (Polygons.a, Regions.a, RgnOp.a, SeekRgn.a, Bitmaps.a)
; $0160F2-$0171C6
;
; A region is a set of pixels, of any shape. QuickDraw uses regions for the area where it can draw
; (clipRgn and visRgn). This module makes, changes and draws regions and polygons for the traps of a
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
;     a drawing         OpenRgn starts the buffer rgnBuf and hides the pen. Lines and framed shapes
;                       then add their points (PutLine, PutRect, PutOval, PutRgn). CloseRgn sorts
;                       them (SortPoints) and removes pairs of equal points (CullPoints).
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
; adds each line to it. FramePoly draws only these lines. The other verbs go to DrawPoly, which
; records the lines and a line back to the first point as a region. Then it fills this region.
;
; STDBITS. This is the standard routine for CopyBits into the current port. It writes the bits into
; an open picture, and draws them with StretchBits.
;
; WHERE TO START. Read PtInRgn, PutRgn and PackRgn for the data, and then CloseRgn. SeekRgn is next.
; For RgnOp, read XorScan and SectScan first. RgnOp keeps its rows in 5 buffers on the stack. They
; get the free space above the heap, minus 1024 bytes, but each is smaller than 32768 bytes.
;
; FAULTS. DrawPoly, RgnOp, PutRgn and StdBits have faults.

;---------------------------------------------------------------------------------------------------
; StdPoly                                                                                   $0160F2
;
; The standard routine that draws a polygon with a verb. First it records the operation in the open
; picture. Then it frames the polygon with lines, or fills the polygon as a region. Before a fill,
; it makes sure that the polygon touches the visible part of the port.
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
        BLE.S     StdPoly.draw                  ; no picture to record
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns, if they changed
        MOVEQ     #$70,D0                       ; picture opcodes $70 to $74, one for each verb
        ADD.W     D7,D0
        JSR       DPutPicByte(PC)
        ; A polygon and a region both start with their size in bytes. Thus the routine for regions
        ; can also record a polygon.
        MOVE.L    stpPoly(A6),-(SP)
        JSR       PutPicRgn(PC)
StdPoly.draw:
        MOVEA.L   stpPoly(A6),A2
        TST.B     D7
        BNE.S     StdPoly.fill                  ; not frame
        MOVE.L    A2,-(SP)
        JSR       FrPoly(PC)
        BRA.S     StdPoly.exit
StdPoly.fill:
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
        BEQ.S     StdPoly.exit                  ; they do not touch: no operation
        MOVE.L    A2,-(SP)
        JSR       PushVerb(PC)                  ; push the mode and the pattern of the verb
        JSR       DrawPoly(PC)
StdPoly.exit:
        MOVEM.L   (SP)+,D5-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FramePoly                                                                                 $016168
;
; Draws the lines of a polygon with the pen of the port. This entry and the 3 entries after it only
; set the verb. CallPoly does the rest.
;
; PROCEDURE FramePoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:139-146
;---------------------------------------------------------------------------------------------------
FramePoly:
        MOVEQ     #frame,D0                     ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; PaintPoly                                                                                 $01616C
;
; Fills a polygon with the pattern and the mode of the pen.
;
; PROCEDURE PaintPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:151-156
;---------------------------------------------------------------------------------------------------
PaintPoly:
        MOVEQ     #paint,D0                     ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; ErasePoly                                                                                 $016170
;
; Fills a polygon with the background pattern.
;
; PROCEDURE ErasePoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:161-166
;---------------------------------------------------------------------------------------------------
ErasePoly:
        MOVEQ     #erase,D0                     ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; InvertPoly                                                                                $016174
;
; Inverts the pixels in a polygon.
;
; PROCEDURE InvertPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:171-176
;---------------------------------------------------------------------------------------------------
InvertPoly:
        MOVEQ     #invert,D0                    ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; FillPoly                                                                                  $016178
;
; Fills a polygon with a pattern of the caller. The routine copies the pattern into the port and
; continues in CallPoly.
;
; PROCEDURE FillPoly(poly: PolyHandle; pat: Pattern)
;
; In:    8(SP).L  the polygon
;        4(SP).L  address of the pattern, 8 bytes
; Out:   fillPat of the port = the pattern
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:181-194
;---------------------------------------------------------------------------------------------------
FillPoly:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0                      ; verb
        ; Apple's source has BRA.S CallPoly here. A BRA.S cannot go to the next instruction, thus
        ; the ROM has a NOP in its place.
        NOP

;---------------------------------------------------------------------------------------------------
; CallPoly                                                                                  $01618E
;
; The shared end of the 5 polygon calls. It adds the verb to the arguments and jumps to the routine
; that draws. This is polyProc from the grafProcs of the port, or the standard routine.
;
; In:    D0.B     verb
;        4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine that draws returns to the caller of the polygon call.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:199-218
;---------------------------------------------------------------------------------------------------
CallPoly:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; polygon
        ; Put the verb below the polygon. The stack then has the arguments of StdPoly.
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; The address of StdPoly comes from its place in the trap table. Thus a patch of the
        ; _StdPoly trap also has an effect here.
        MOVEA.L   JStdPoly,A0                   ; does not change the Z flag
        BEQ.S     CallPoly.jump                 ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
CallPoly.jump:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; OpenPoly                                                                                  $0161AE
;
; Starts to record a polygon. DoLine adds each line to the new polygon until ClosePoly. The pen is
; hidden during this time.
;
; FUNCTION OpenPoly: PolyHandle
;
; In:    (A5).L   address of the QuickDraw globals
; Out:   4(SP).L  the new polygon, with no points. If memory is full, NewHandle stops with system
;        error 25.
;        thePoly  the same handle
;        polyMax  138, the size of its block
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:222-246
;---------------------------------------------------------------------------------------------------
OpenPoly:
        JSR       HidePen(PC)
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #$8A,-(SP)                    ; 138 bytes: 10 for the size and the bounds, 128 for 32 points
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,4(SP)                      ; result of OpenPoly
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVE.L    A1,thePoly(A0)
        MOVE.W    #$8A,polyMax(A0)
        MOVEA.L   (A0),A0                       ; thePort
        MOVEQ     #1,D0
        MOVE.L    D0,polySave(A0)               ; not 0: a polygon is open
        MOVEA.L   (A1),A1
        MOVE.W    #polyPoints,(A1)+             ; polySize: no points
        CLR.L     (A1)+                         ; polyBBox, all zero
        CLR.L     (A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; ClosePoly                                                                                 $0161E2
;
; Ends the record of a polygon. It calculates the bounds from the points, gives the memory that is
; not used back and shows the pen again. The routine does not look if a polygon is open.
;
; PROCEDURE ClosePoly
;
; In:    (A5).L   address of the QuickDraw globals
;        thePoly  the open polygon
; Out:   polySave of the port = 0. thePoly does not change.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:250-315
;---------------------------------------------------------------------------------------------------
ClosePoly:
        MOVEM.L   D3-D7/A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A0                       ; thePort
        CLR.L     polySave(A0)                  ; no polygon is open now
        MOVEA.L   thePoly(A4),A4                ; A4 = the polygon
        MOVEA.L   (A4),A0
        MOVE.W    (A0)+,D7                      ; polySize
        CLR.L     (A0)+                         ; polyBBox, all zero
        CLR.L     (A0)+
        MOVE.W    D7,D6
        SUBI.W    #polyPoints,D6
        LSR.W     #2,D6                         ; D6 = number of points
        BEQ.S     ClosePoly.trim                ; no points: the bounds stay zero
        ; Find the smallest and the largest coordinates: D1 = top, D2 = bottom, D3 = left, D4 =
        ; right.
        MOVE.W    (A0)+,D1                      ; v of the first point
        MOVE.W    D1,D2
        MOVE.W    (A0)+,D3                      ; h of the first point
        MOVE.W    D3,D4
        SUBQ.W    #1,D6
        BRA.S     ClosePoly.count
ClosePoly.nextPoint:
        MOVE.W    (A0)+,D0                      ; v
        CMP.W     D1,D0
        BGE.S     ClosePoly.notAbove
        MOVE.W    D0,D1                         ; new top
ClosePoly.notAbove:
        CMP.W     D2,D0
        BLE.S     ClosePoly.notBelow
        MOVE.W    D0,D2                         ; new bottom
ClosePoly.notBelow:
        MOVE.W    (A0)+,D0                      ; h
        CMP.W     D3,D0
        BGE.S     ClosePoly.notLeft
        MOVE.W    D0,D3                         ; new left
ClosePoly.notLeft:
        CMP.W     D4,D0
        BLE.S     ClosePoly.count
        MOVE.W    D0,D4                         ; new right
ClosePoly.count:
        DBF       D6,ClosePoly.nextPoint
        MOVEA.L   (A4),A0                       ; the polygon
        LEA       polyBBox(A0),A0
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D3,(A0)+                      ; left
        MOVE.W    D2,(A0)+                      ; bottom
        MOVE.W    D4,(A0)+                      ; right
ClosePoly.trim:
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)                      ; polySize, the bytes that are in use
        JSR       SetHSize(PC)
        JSR       ShowPen(PC)                   ; OpenPoly hid the pen
        MOVEM.L   (SP)+,D3-D7/A4
        RTS

;---------------------------------------------------------------------------------------------------
; KillPoly                                                                                  $016250
;
; Releases the memory of a polygon.
;
; PROCEDURE KillPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:319-327
;---------------------------------------------------------------------------------------------------
KillPoly:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVEA.L   (SP)+,A0
        _DisposHandle
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; OffsetPoly                                                                                $016258
;
; Moves a polygon by a distance. The bounds are 2 points at the start of the record, thus one loop
; changes the bounds and the points.
;
; PROCEDURE OffsetPoly(poly: PolyHandle; dh, dv: INTEGER)
;
; In:    8(SP).L  the polygon
;        6(SP).W  dh
;        4(SP).W  dv
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:332-349
;---------------------------------------------------------------------------------------------------
OffsetPoly:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.W    (SP)+,D0                      ; dv
        MOVE.W    (SP)+,D1                      ; dh
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1)+,D2                      ; polySize
        SUBQ.W    #polyBBox,D2                  ; without the size word
        LSR.W     #2,D2                         ; number of points, with the 2 points of the bounds
        SUBQ.W    #1,D2                         ; for DBF
OffsetPoly.nextPoint:
        ADD.W     D0,(A1)+                      ; v
        ADD.W     D1,(A1)+                      ; h
        DBF       D2,OffsetPoly.nextPoint
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MapPoly                                                                                   $016274
;
; Changes a polygon from the coordinates of one rectangle to those of a different rectangle. It maps
; the bounds and each point. PicItem uses it for a picture in a new size.
;
; PROCEDURE MapPoly(poly: PolyHandle; fromRect, toRect: Rect)
;
; In:    12(SP).L  the polygon
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Polygons.m.a:353-401
;---------------------------------------------------------------------------------------------------
MapPoly:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   mpoFrom(A6),A2                ; fromRect
        MOVEA.L   mpoTo(A6),A3                  ; toRect
        ; If the 2 rectangles are the same, the polygon does not change.
        MOVE.L    (A2),D0                       ; top and left
        CMP.L     (A3),D0
        BNE.S     MapPoly.map
        MOVE.L    botRight(A2),D0               ; bottom and right
        CMP.L     botRight(A3),D0
        BEQ.S     MapPoly.exit
MapPoly.map:
        MOVEA.L   mpoPoly(A6),A4                ; polygon
        MOVEA.L   (A4),A4
        PEA       polyBBox(A4)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MapRect(PC)
        MOVEQ     #polyPoints,D0
        MOVE.W    (A4),D7                       ; polySize
        SUB.W     D0,D7
        LSR.W     #2,D7                         ; D7 = number of points
        ADDA.W    D0,A4                         ; A4 = first point
        BRA.S     MapPoly.count
MapPoly.nextPoint:
        MOVE.L    A4,-(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MapPt(PC)
        ADDQ.W    #4,A4                         ; next point
MapPoly.count:
        DBF       D7,MapPoly.nextPoint
MapPoly.exit:
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrPoly                                                                                    $0162D0
;
; Draws the lines of a polygon with the pen: MoveTo to the first point, then DoLine to each
; subsequent point. It does not draw a line from the last point back to the first.
;
; PROCEDURE FrPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
; Out:   The pen is at the last point.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:405-435
;---------------------------------------------------------------------------------------------------
FrPoly:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   frpPoly(A6),A4
        MOVEA.L   (A4),A0
        MOVE.W    (A0),D7                       ; polySize
        SUBI.W    #polyPoints,D7
        LSR.W     #2,D7                         ; D7 = number of points
        BEQ.S     FrPoly.exit                   ; no points
        MOVE.L    polyPoints(A0),-(SP)          ; first point
        JSR       MoveTo(PC)
        MOVEQ     #polyPoints+4,D6              ; offset of the second point
        SUBQ.W    #1,D7
        BRA.S     FrPoly.count
        ; DoLine can move memory, thus the loop gets the address from the handle each time.
FrPoly.nextPoint:
        MOVEA.L   (A4),A0
        MOVE.L    0(A0,D6.W),-(SP)
        ADDQ.W    #4,D6                         ; next point
        JSR       DoLine(PC)
FrPoly.count:
        DBF       D7,FrPoly.nextPoint
FrPoly.exit:
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; DrawPoly                                                                                  $016310
;
; Fills a polygon. It opens a region, draws the lines of the polygon into it with one more line back
; to the first point, and closes it. Then it fills this temporary region with DrawRgn.
;
; If the pen is hidden, the routine does nothing. This test also protects an open region of the
; user, because OpenRgn hides the pen and there is only one rgnBuf.
;
; There are 2 faults here. The first: FrPoly and DoLine move the pen to the first point of the
; polygon, and the pen stays there. The QuickDraw chapter tells that the calls of a program that fill
; a polygon do not move the pen.
;
; The second: a program can call ShowPen while a region or a polygon of the program is open. Then
; pnVis is 0, and the routine continues. OpenRgn replaces rgnBuf, and the CloseRgn of the program
; has no effect. If a polygon is open, the lines go into that polygon, and the routine draws no
; pixels.
;
; The region is made with PutLine, thus the fault of PutLine also occurs with a large polygon. A
; system patch fills a polygon without a region (QuickPolysClassicPatch.a:35-39).
;
; PROCEDURE DrawPoly(poly: PolyHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the polygon. It must have points: StdPoly calls this routine only if the bounds
;        are not empty.
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:1360-1397 (the 1994 file keeps this code, but has new code
;        for polygons in its place)
;---------------------------------------------------------------------------------------------------
DrawPoly:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.S     DrawPoly.exit                 ; the pen is hidden
        ; Record the polygon as a region. The pen is hidden until CloseRgn, so no line shows on the
        ; screen.
        JSR       OpenRgn(PC)
        MOVE.L    dpoPoly(A6),-(SP)             ; the polygon
        JSR       FrPoly(PC)
        MOVEA.L   dpoPoly(A6),A0                ; the polygon
        MOVEA.L   (A0),A0
        MOVE.L    polyPoints(A0),-(SP)          ; line back to the first point
        JSR       DoLine(PC)
        CLR.L     -(SP)                         ; space for the result
        JSR       NewRgn(PC)
        ; The new region stays on the stack as the argument of CloseRgn.
        MOVEA.L   (SP),A4                       ; A4 = temporary region
        JSR       CloseRgn(PC)
        ; Fill the region and release it.
        MOVE.L    A4,-(SP)
        MOVE.W    dpoMode(A6),-(SP)
        MOVE.L    dpoPat(A6),-(SP)              ; pattern
        JSR       DrawRgn(PC)
        MOVEA.L   A4,A0
        _DisposHandle
DrawPoly.exit:
        MOVEM.L   (SP)+,A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdRgn                                                                                    $016366
;
; The standard routine that draws a region with a verb. First it records the operation in the open
; picture. Then it frames or fills the region. If the verb is frame and the user has a region open,
; it also adds the points of this region to the open one.
;
; PROCEDURE StdRgn(verb: GrafVerb; rgn: RgnHandle)
;
; In:    8(SP).B  verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:34-79
;---------------------------------------------------------------------------------------------------
StdRgn:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVE.B    stgVerb(A6),D7
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.S     StdRgn.draw                   ; no picture to record
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns, if they changed
        MOVE.W    #$80,D0                       ; picture opcodes $80 to $84, one for each verb
        ADD.W     D7,D0
        JSR       DPutPicByte(PC)
        MOVE.L    stgRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the data of the region
        ; Push the region, the mode and the pattern. They are the arguments of FrRgn or of DrawRgn
        ; below.
StdRgn.draw:
        MOVE.L    stgRgn(A6),-(SP)
        JSR       PushVerb(PC)
        TST.B     D7
        BNE.S     StdRgn.fill                   ; not frame
        ; Frame. If a region is open, add the points of this region to its buffer.
        TST.L     rgnSave(A3)
        BEQ.S     StdRgn.frame                  ; no region is open
        MOVE.L    stgRgn(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutRgn(PC)
StdRgn.frame:
        JSR       FrRgn(PC)
        BRA.S     StdRgn.exit
StdRgn.fill:
        JSR       DrawRgn(PC)
StdRgn.exit:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameRgn                                                                                  $0163CC
;
; Draws the edge of a region with the pen of the port, on the inner side of the region. This entry
; and the 3 entries after it only set the verb. CallRgn does all other work.
;
; PROCEDURE FrameRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:83-90
;---------------------------------------------------------------------------------------------------
FrameRgn:
        MOVEQ     #frame,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; PaintRgn                                                                                  $0163D0
;
; Fills a region with the pattern and the mode of the pen.
;
; PROCEDURE PaintRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:94-99
;---------------------------------------------------------------------------------------------------
PaintRgn:
        MOVEQ     #paint,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; EraseRgn                                                                                  $0163D4
;
; Fills a region with the background pattern.
;
; PROCEDURE EraseRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:103-108
;---------------------------------------------------------------------------------------------------
EraseRgn:
        MOVEQ     #erase,D0                     ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; InvertRgn                                                                                 $0163D8
;
; Inverts the pixels in a region.
;
; PROCEDURE InvertRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:112-117
;---------------------------------------------------------------------------------------------------
InvertRgn:
        MOVEQ     #invert,D0                    ; verb
        BRA.S     CallRgn

;---------------------------------------------------------------------------------------------------
; FillRgn                                                                                   $0163DC
;
; Fills a region with a pattern of the caller. The routine copies the pattern into the port and
; continues in CallRgn.
;
; PROCEDURE FillRgn(rgn: RgnHandle; pat: Pattern)
;
; In:    8(SP).L  the region
;        4(SP).L  address of the pattern, 8 bytes
; Out:   fillPat of the port = the pattern
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:121-134
;---------------------------------------------------------------------------------------------------
FillRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0                      ; verb
        ; Apple's source has BRA.S CallRgn here. A BRA.S cannot go to the next instruction, thus the
        ; ROM has a NOP.
        NOP

;---------------------------------------------------------------------------------------------------
; CallRgn                                                                                   $0163F2
;
; The shared end of the 5 region calls. It adds the verb to the arguments and jumps to the routine
; that draws. This is rgnProc from the grafProcs of the port, or the standard routine.
;
; In:    D0.B     verb
;        4(SP).L  the region
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine that draws returns to the caller of the region call.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Regions.m.a:139-158
;---------------------------------------------------------------------------------------------------
CallRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; region
        ; Put the verb below the region. The stack then has the arguments of StdRgn.
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; The address of StdRgn comes from its entry in the trap table. Thus a patch of the _StdRgn
        ; trap also has an effect here.
        MOVEA.L   JStdRgn,A0                    ; does not change the Z flag
        BEQ.S     CallRgn.jump                  ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
CallRgn.jump:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawRgn                                                                                   $016412
;
; Fills a region with a pattern in the port. The work is in RgnBlt, with 3 regions as the mask: the
; clip region, the visible region and the region of the caller.
;
; PROCEDURE DrawRgn(rgn: RgnHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the region
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:161-189
;---------------------------------------------------------------------------------------------------
DrawRgn:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.S     DrawRgn.exit                  ; the pen is hidden
        ; The source and the destination are the same bit map and the same rectangle.
        PEA       portBits(A0)                  ; srcBits
        MOVE.L    (SP),-(SP)                    ; dstBits
        PEA       portBounds(A0)                ; srcRect
        MOVE.L    (SP),-(SP)                    ; dstRect
        MOVE.W    dgnMode(A6),-(SP)
        MOVE.L    dgnPat(A6),-(SP)              ; pattern
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    visRgn(A0),-(SP)
        MOVE.L    dgnRgn(A6),-(SP)              ; the region
        JSR       RgnBlt(PC)
DrawRgn.exit:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrRgn                                                                                     $01644E
;
; Draws the edge of a region. The edge is the region minus a copy of it that InsetRgn made smaller
; by the size of the pen. A rectangular region goes to FrRect, because no temporary region is
; necessary there.
;
; PROCEDURE FrRgn(rgn: RgnHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the region
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:193-243
;---------------------------------------------------------------------------------------------------
FrRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A3                       ; thePort
        TST.W     pnVis(A3)
        BMI.S     FrRgn.exit                    ; the pen is hidden
        MOVEA.L   frgRgn(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)                 ; rgnSize 10 = a rectangle
        BNE.S     FrRgn.notRect
        PEA       rgnBBox(A0)
        JSR       FrRect(PC)                    ; gets no mode and no pattern
        BRA.S     FrRgn.exit
FrRgn.notRect:
        CLR.L     -(SP)                         ; space for the result
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7                      ; D7 = temporary region
        MOVE.L    frgRgn(A6),-(SP)
        MOVE.L    D7,-(SP)
        JSR       CopyRgn(PC)                   ; temporary region = the region
        MOVE.L    D7,-(SP)
        MOVE.L    pnSize(A3),-(SP)              ; the pen height and width as dv and dh
        JSR       InsetRgn(PC)
        MOVE.L    frgRgn(A6),-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    D7,-(SP)
        JSR       DiffRgn(PC)                   ; temporary region = the region minus the smaller one
        MOVE.L    D7,-(SP)
        MOVE.W    frgMode(A6),-(SP)
        MOVE.L    frgPat(A6),-(SP)
        JSR       DrawRgn(PC)
        MOVEA.L   D7,A0
        _DisposHandle
FrRgn.exit:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; NewRgn                                                                                    $0164BE
;
; Makes a new region that is empty: a block of 10 bytes with the size and the bounds (0,0,0,0).
;
; FUNCTION NewRgn: RgnHandle
;
; In:    none
; Out:   4(SP).L  the new region. If memory is full, NewHandle stops with system error 25.
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:247-265
;---------------------------------------------------------------------------------------------------
NewRgn:
        MOVEM.L   D3/A2,-(SP)
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #rgnData,-(SP)                ; size of a rectangular region
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D3/A2
        MOVE.L    A0,4(SP)                      ; result of NewRgn
        MOVEA.L   (A0),A0
        MOVE.W    #rgnData,(A0)+                ; rgnSize
        CLR.L     (A0)+                         ; rgnBBox = (0,0,0,0)
        CLR.L     (A0)+
        RTS

;---------------------------------------------------------------------------------------------------
; DisposeRgn                                                                                $0164E2
;
; Releases the memory of a region.
;
; PROCEDURE DisposeRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:269-277
;---------------------------------------------------------------------------------------------------
DisposeRgn:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVEA.L   (SP)+,A0
        _DisposHandle
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; OpenRgn                                                                                   $0164EA
;
; Starts to record a region. Each line and each framed shape, but not an arc, then adds
; inversion points to a buffer, and CloseRgn makes a region from them. The pen is hidden
; during this time.
;
; An inversion point is a position (v, h). All pixels below it and to the right of it change their
; state between "in the region" and "not in the region".
;
; PROCEDURE OpenRgn
;
; In:    (A5).L    address of the QuickDraw globals
; Out:   rgnBuf    a new buffer. If memory is full, NewHandle stops with system error 25.
;        rgnIndex  0, the number of bytes in use
;        rgnMax    256, the size of the buffer
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:281-300
;---------------------------------------------------------------------------------------------------
OpenRgn:
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A0                       ; thePort
        MOVEQ     #1,D0
        MOVE.L    D0,rgnSave(A0)                ; not 0: a region is open
        CLR.W     rgnIndex(A4)                  ; the buffer is empty
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #$100,-(SP)                   ; 256 bytes: 64 points
        MOVE.W    (SP),rgnMax(A4)
        JSR       NewHandle(PC)
        MOVE.L    (SP)+,rgnBuf(A4)
        JSR       HidePen(PC)
        MOVEM.L   (SP)+,D3/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; CloseRgn                                                                                  $016518
;
; Ends the record of a region. It sorts the inversion points, removes pairs of equal points, and
; packs the remaining points into the region of the caller. If no region is open, it does nothing.
;
; PROCEDURE CloseRgn(dstRgn: RgnHandle)
;
; In:    4(SP).L  the region that gets the result. It must exist.
;        (A5).L   address of the QuickDraw globals
; Out:   dstRgn   the new region
;        rgnSave of the port = 0. The memory of rgnBuf is free, but rgnBuf keeps the old handle.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:304-344
;---------------------------------------------------------------------------------------------------
CloseRgn:
        LINK.W    A6,#-2                        ; space for the number of points
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A0                       ; thePort
        TST.L     rgnSave(A0)
        BEQ.S     CloseRgn.exit                 ; no region is open
        CLR.L     rgnSave(A0)
        JSR       ShowPen(PC)                   ; OpenRgn hid the pen
        MOVE.W    rgnIndex(A4),D0
        LSR.W     #2,D0                         ; number of points, 4 bytes each
        MOVE.W    D0,-clgCount(A6)
        MOVEA.L   rgnBuf(A4),A3
        MOVE.L    (A3),-(SP)                    ; address of the points
        MOVE.W    D0,-(SP)
        JSR       SortPoints(PC)                ; in the order of v, then h
        MOVE.L    (A3),-(SP)
        PEA       -clgCount(A6)
        ; Two equal points cancel each other: the state changes 2 times at the same position.
        JSR       CullPoints(PC)                ; changes the number of points
        MOVE.L    A3,-(SP)
        MOVE.W    -clgCount(A6),-(SP)           ; new number of points
        MOVE.L    clgDstRgn(A6),-(SP)
        JSR       PackRgn(PC)
        MOVEA.L   A3,A0
        _DisposHandle
CloseRgn.exit:
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; CopyRgn                                                                                   $01656E
;
; Copies the data of a region into a different region. It changes the size of the destination block
; if necessary.
;
; PROCEDURE CopyRgn(srcRgn, dstRgn: RgnHandle)
;
; In:    8(SP).L  srcRgn
;        4(SP).L  dstRgn
; Out:   none. If memory is full, SetHSize stops with system error 25.
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:348-387
;---------------------------------------------------------------------------------------------------
CopyRgn:
        LINK.W    A6,#0
        MOVEA.L   cpgSrcRgn(A6),A0
        MOVEA.L   cpgDstRgn(A6),A1
        CMPA.L    A0,A1
        BEQ.S     CopyRgn.exit                  ; the same handle: no copy
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVE.W    (A0),D0                       ; rgnSize
        CMP.W     (A1),D0
        BEQ.S     CopyRgn.copy                  ; the same size: no change of the block
        MOVEM.L   D0/D3/A2,-(SP)
        MOVE.L    cpgDstRgn(A6),-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0/D3/A2                ; D0 = rgnSize again
        ; SetHSize can move memory, thus get the 2 addresses from the handles again.
        MOVEA.L   cpgSrcRgn(A6),A0
        MOVEA.L   cpgDstRgn(A6),A1
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
CopyRgn.copy:
        LSR.W     #2,D0                         ; number of longs, C flag = 1 more word
        BCC.S     CopyRgn.count
        MOVE.W    (A0)+,(A1)+
        BRA.S     CopyRgn.count
CopyRgn.nextLong:
        MOVE.L    (A0)+,(A1)+
CopyRgn.count:
        DBF       D0,CopyRgn.nextLong
CopyRgn.exit:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetEmptyRgn                                                                               $0165BC
;
; Makes a region empty. It puts a rectangle of 4 zeros on the stack and continues in SetRectRgn,
; which returns to the caller.
;
; PROCEDURE SetEmptyRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:391-401
;---------------------------------------------------------------------------------------------------
SetEmptyRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        CLR.L     -(SP)                         ; left and top
        CLR.L     -(SP)                         ; right and bottom
        MOVE.L    A0,-(SP)
        JMP       SetRectRgn(PC)

;---------------------------------------------------------------------------------------------------
; SetRectRgn                                                                                $0165C8
;
; Makes a region that is a rectangle. If the rectangle has no area, the region becomes empty:
; (0,0,0,0).
;
; PROCEDURE SetRectRgn(rgn: RgnHandle; left, top, right, bottom: INTEGER)
;
; In:    12(SP).L  the region
;        10(SP).W  left
;        8(SP).W   top
;        6(SP).W   right
;        4(SP).W   bottom
; Out:   none. If memory is full, SetHSize stops with system error 25.
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:405-438
;---------------------------------------------------------------------------------------------------
SetRectRgn:
        LINK.W    A6,#0
        MOVEM.L   D3/A2,-(SP)
        MOVEA.L   srgRgn(A6),A0                 ; the region
        MOVEA.L   (A0),A1
        MOVEQ     #rgnData,D0                   ; size of a rectangular region
        CMP.W     (A1),D0
        BEQ.S     SetRectRgn.sizeOk             ; the block has this size
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   srgRgn(A6),A0                 ; SetHSize can move the block
        MOVEA.L   (A0),A1
        MOVE.W    #rgnData,(A1)                 ; rgnSize
        ; The last argument has the lowest address, thus top comes before left, as in a Rect.
SetRectRgn.sizeOk:
        MOVE.L    srgTopLeft(A6),rgnBBox(A1)    ; top and left
        MOVE.L    srgBotRight(A6),rgnBBox+botRight(A1) ; bottom and right
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     SetRectRgn.empty              ; no width: empty
        MOVE.W    rgnBBox+top(A1),D0
        CMP.W     rgnBBox+bottom(A1),D0
        BLT.S     SetRectRgn.exit               ; top is above bottom: the rectangle is good
SetRectRgn.empty:
        CLR.L     rgnBBox(A1)
        CLR.L     rgnBBox+botRight(A1)
SetRectRgn.exit:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RectRgn                                                                                   $016624
;
; Makes a region from a Rect. It puts the 4 coordinates on the stack in place of the address and
; continues in SetRectRgn, which returns to the caller.
;
; PROCEDURE RectRgn(rgn: RgnHandle; r: Rect)
;
; In:    8(SP).L  the region
;        4(SP).L  address of the Rect
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:442-454
;---------------------------------------------------------------------------------------------------
RectRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; address of the Rect
        MOVE.L    (A1)+,-(SP)                   ; top and left
        MOVE.L    (A1)+,-(SP)                   ; bottom and right
        MOVE.L    A0,-(SP)
        JMP       SetRectRgn(PC)

;---------------------------------------------------------------------------------------------------
; OffsetRgn                                                                                 $016632
;
; Moves a region by a distance. It changes the bounds and each coordinate of the data.
;
; A region that is not a rectangle has data after the bounds. For each v where the region changes,
; there is the v, then a sorted list of h values in pairs, then $7FFF. One more $7FFF ends the data.
; Other routines here call this end value the end mark.
;
; PROCEDURE OffsetRgn(rgn: RgnHandle; dh, dv: INTEGER)
;
; In:    8(SP).L  the region
;        6(SP).W  dh
;        4(SP).W  dv
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:458-494
;---------------------------------------------------------------------------------------------------
OffsetRgn:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVE.W    (SP)+,D1                      ; dv
        MOVE.W    (SP)+,D0                      ; dh
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        ADDQ.W    #rgnBBox,A0
        ADD.W     D1,(A0)+                      ; top
        ADD.W     D0,(A0)+                      ; left
        ADD.W     D1,(A0)+                      ; bottom
        ADD.W     D0,(A0)+                      ; right
        CMPI.W    #rgnData,rgnSize-rgnData(A0)  ; rgnSize
        BEQ.S     OffsetRgn.exit                ; a rectangle: no data
OffsetRgn.nextRow:
        ADD.W     D1,(A0)+                      ; v of this row
OffsetRgn.nextPair:
        ADD.W     D0,(A0)+                      ; h where a part of the region starts
        ADD.W     D0,(A0)+                      ; h where it ends
        CMPI.W    #$7FFF,(A0)                   ; end mark of the row
        BNE.S     OffsetRgn.nextPair
        ADDQ.W    #2,A0
        CMPI.W    #$7FFF,(A0)                   ; end mark of the region
        BNE.S     OffsetRgn.nextRow
OffsetRgn.exit:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; InsetRgn                                                                                  $016664
;
; Makes a region smaller by dh on the left and on the right, and by dv at the top and at the bottom.
; Negative values make it larger.
;
; For a region that is not a rectangle, RgnOp can only move the edges on the h axis. Thus the
; routine does one step with dh and interchanges v and h of all points. Then it does the same step
; with dv, which also puts v and h back.
;
; PROCEDURE InsetRgn(rgn: RgnHandle; dh, dv: INTEGER)
;
; In:    8(SP).L  the region
;        6(SP).W  dh
;        4(SP).W  dv
; Out:   none. If memory is full, NewHandle stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:498-609
;---------------------------------------------------------------------------------------------------
InsetRgn:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    isgDvDh(A6),D6                ; dv in the high word, dh in the low word
        BEQ.S     InsetRgn.toExit               ; both are zero: no change
        MOVEA.L   isgRgn(A6),A4                 ; the region
        MOVEA.L   (A4),A3
        MOVE.W    (A3)+,D7                      ; rgnSize. A3 = address of rgnBBox
        CMPI.W    #rgnData,D7
        BNE.S     InsetRgn.notRect              ; not a rectangle
        ; A rectangle. If it has no area after InsetRect, make the region empty.
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        JSR       InsetRect(PC)
        MOVE.W    left(A3),D0
        CMP.W     right(A3),D0
        BGE.S     InsetRgn.empty                ; no width
        MOVE.W    (A3),D0                       ; top
        CMP.W     bottom(A3),D0
        BLT.S     InsetRgn.toExit               ; the rectangle is good
InsetRgn.empty:
        CLR.L     (A3)+                         ; rgnBBox = (0,0,0,0)
        CLR.L     (A3)+
InsetRgn.toExit:
        BRA.S     InsetRgnExit                  ; the exit is too far for the short branches above
        ; The buffer for the points has 2 times the size of the region. RgnOp makes it larger if
        ; necessary.
InsetRgn.notRect:
        ADD.W     D7,D7
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D7,-(SP)
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A3                      ; buffer for the points
        BSR.S     HINSET                        ; move the left and right edges, interchange v and h
        SWAP      D6                            ; now dv
        BSR.S     HINSET                        ; move the top and bottom edges, interchange v and h back
        BRA.S     InsetRgnDone

;---------------------------------------------------------------------------------------------------
; HINSET                                                                                    $0166B4
;
; Moves the left and right edges of a region by a distance, and interchanges v and h of the result.
; InsetRgn calls it 2 times.
;
; In:    A3    handle of the buffer for the points
;        A4    the region, also the destination
;        D6.W  distance, positive = smaller
;        D7.W  size of the buffer in bytes
; Out:   the region is changed, with v and h in reverse positions
; Uses:  D0-D2, D5, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:565-598
;---------------------------------------------------------------------------------------------------
HINSET:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    A4,-(SP)                      ; rgnA
        MOVE.L    A4,-(SP)                      ; rgnB, the same region. The inset operation does not use it.
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)                      ; size of the buffer
        MOVE.W    #8,-(SP)                      ; operation: inset
        MOVE.W    D6,-(SP)                      ; distance
        ST        -(SP)                         ; the buffer can grow
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D5                      ; number of points
        MOVEA.L   (A3),A0
        MOVE.W    D5,D1
        BRA.S     HINSET.count
HINSET.nextPoint:
        MOVE.L    (A0),D0
        SWAP      D0                            ; (v, h) becomes (h, v)
        MOVE.L    D0,(A0)+
HINSET.count:
        DBF       D1,HINSET.nextPoint
        MOVE.L    (A3),-(SP)                    ; address of the points
        MOVE.W    D5,-(SP)
        JSR       SortPoints(PC)                ; in the order of the new v, then the new h
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; make the region from the points
        RTS

;---------------------------------------------------------------------------------------------------
; InsetRgnDone                                                                              $0166F0
;
; The end of InsetRgn. It releases the buffer for the points.
;
; Name:  ours
; In:    A3  handle of the buffer
;        A6  frame of InsetRgn
; Out:   returns to the caller of InsetRgn
; Uses:  D0, D3-D7, A0, A2-A4, A6. D3-D7, A2-A4 and A6 get the values of the caller of InsetRgn.
; Apple: QuickDraw/Classic/Regions.m.a:605-609
;---------------------------------------------------------------------------------------------------
InsetRgnDone:
        MOVEA.L   A3,A0
        _DisposHandle
InsetRgnExit:
        ; InsetRgn comes here for a rectangle, or if there is no change.
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EmptyRgn                                                                                  $016700
;
; Tells if a region is empty. It puts the address of the bounds in place of the region and continues
; in EmptyRect, which returns to the caller.
;
; FUNCTION EmptyRgn(rgn: RgnHandle): BOOLEAN
;
; In:    4(SP).L  the region
; Out:   8(SP).B  TRUE if the bounds have no area
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:613-624
;---------------------------------------------------------------------------------------------------
EmptyRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; region
        MOVEA.L   (A1),A1
        PEA       rgnBBox(A1)
        MOVE.L    A0,-(SP)
        JMP       EmptyRect(PC)

;---------------------------------------------------------------------------------------------------
; EqualRgn                                                                                  $016710
;
; Tells if two regions are the same. It compares all their bytes. This is sufficient for regions
; that are not empty, because PackRgn always makes the same data for the same area. Two empty regions
; can have different bounds, for example after OffsetRgn. Then the result is FALSE.
;
; FUNCTION EqualRgn(rgnA, rgnB: RgnHandle): BOOLEAN
;
; In:    8(SP).L   rgnA
;        4(SP).L   rgnB
; Out:   12(SP).B  TRUE if the regions are the same
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:628-660
;---------------------------------------------------------------------------------------------------
EqualRgn:
        MOVEA.L   4(SP),A0                      ; rgnB
        MOVEA.L   8(SP),A1                      ; rgnA
        CMPA.L    A0,A1
        BEQ.S     EqualRgn.equal                ; the same handle
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        ; The first long that the loop compares contains the 2 sizes. Thus different sizes always
        ; stop the loop, and one size is sufficient for the count.
        MOVE.W    (A0),D0                       ; rgnSize
        MOVE.W    D0,D1
        LSR.W     #2,D1                         ; number of longs
        SUBQ.W    #1,D1                         ; for DBNE
EqualRgn.nextLong:
        CMPM.L    (A0)+,(A1)+
        DBNE      D1,EqualRgn.nextLong
        BNE.S     EqualRgn.notEqual             ; a long is different
        ANDI.W    #3,D0                         ; number of bytes after the last long
        BEQ.S     EqualRgn.equal                ; none: all is equal
EqualRgn.nextByte:
        CMPM.B    (A0)+,(A1)+
        BNE.S     EqualRgn.notEqual
        SUBQ.W    #1,D0
        BNE.S     EqualRgn.nextByte
EqualRgn.equal:
        MOVEQ     #1,D0
        BRA.S     EqualRgn.result
EqualRgn.notEqual:
        MOVEQ     #0,D0
EqualRgn.result:
        MOVE.B    D0,$C(SP)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SectRgn                                                                                   $01674E
;
; Makes the intersection of two regions: the area that is in A and in B. This entry and the 3
; entries after it only set the operation. DoRgnOp does all other work.
;
; PROCEDURE SectRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    12(SP).L  srcRgnA
;        8(SP).L   srcRgnB
;        4(SP).L   dstRgn, the region that gets the result. It can be one of the sources.
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:664-674
;---------------------------------------------------------------------------------------------------
SectRgn:
        MOVEQ     #0,D0                         ; operation: intersection
        BRA.S     DoRgnOp

;---------------------------------------------------------------------------------------------------
; UnionRgn                                                                                  $016752
;
; Makes the union of two regions: the area that is in A, in B, or in both.
;
; PROCEDURE UnionRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:678-685
;---------------------------------------------------------------------------------------------------
UnionRgn:
        MOVEQ     #4,D0                         ; operation: union
        BRA.S     DoRgnOp

;---------------------------------------------------------------------------------------------------
; DiffRgn                                                                                   $016756
;
; Makes the difference of two regions: the area that is in A and not in B.
;
; PROCEDURE DiffRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:689-695
;---------------------------------------------------------------------------------------------------
DiffRgn:
        MOVEQ     #2,D0                         ; operation: A minus B
        BRA.S     DoRgnOp

;---------------------------------------------------------------------------------------------------
; XorRgn                                                                                    $01675A
;
; Makes the exclusive OR of two regions: the area that is in A or in B, but not in both.
;
; PROCEDURE XorRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:699-706
;---------------------------------------------------------------------------------------------------
XorRgn:
        MOVEQ     #6,D0                         ; operation: exclusive OR
        ; Apple's source has BRA.S DoRgnOp here. A BRA.S cannot go to the next instruction, thus the
        ; ROM has a NOP.
        NOP

;---------------------------------------------------------------------------------------------------
; DoRgnOp                                                                                   $01675E
;
; Calculates the intersection, difference, union or exclusive OR of two regions. First it looks for
; the easy cases, where the result is empty, a rectangle, or a copy of one source. For all other
; cases, RgnOp makes the points of the result and PackRgn makes a region from them.
;
; In:    D0.W      operation: 0 = intersection, 2 = A minus B, 4 = union, 6 = exclusive OR
;        12(SP).L  srcRgnA
;        8(SP).L   srcRgnB
;        4(SP).L   dstRgn
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:732-854
;---------------------------------------------------------------------------------------------------
DoRgnOp:
        LINK.W    A6,#-8                        ; space for one Rect
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    D0,D5                         ; operation
        MOVEA.L   dopRgnA(A6),A2                ; srcRgnA
        MOVEA.L   dopRgnB(A6),A3                ; srcRgnB
        MOVEA.L   dopDstRgn(A6),A4
        MOVEQ     #2,D7                         ; 2 = A minus B, also the bit that the test below needs
        ; Easy case 1: A and B are the same region.
        CLR.B     -(SP)                         ; space for the result
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BEQ.S     DoRgnOp.notSame               ; they are different
        ; Bit 1 of the operation is 0 for the intersection and the union: the result is A. It is 1
        ; for the difference and the exclusive OR: the result is empty.
        AND.W     D7,D5
        BNE.S     DoRgnOp.setEmpty
DoRgnOp.copyA:
        MOVE.L    A2,-(SP)                      ; srcRgnA
        MOVE.L    A4,-(SP)                      ; dstRgn
        JSR       CopyRgn(PC)
        BRA.S     DoRgnOp.toExit
DoRgnOp.setEmpty:
        MOVE.L    A4,-(SP)
        JSR       SetEmptyRgn(PC)
        BRA.S     DoRgnOp.toExit
        ; Easy case 2: A minus B, where B is empty. The result is A.
DoRgnOp.notSame:
        MOVEA.L   (A2),A0                       ; A0 = data of A
        MOVEA.L   (A3),A1                       ; A1 = data of B
        CMP.W     D7,D5
        BGT.S     DoRgnOp.unionOrXor            ; union or exclusive OR
        BLT.S     DoRgnOp.trySect               ; intersection
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     DoRgnOp.copyA                 ; B is empty
        ; Easy case 3: intersection or difference, and the bounds do not touch. The intersection is
        ; empty, the difference is A.
DoRgnOp.trySect:
        PEA       rgnBBox(A0)
        PEA       rgnBBox(A1)
        MOVE.W    D7,-(SP)                      ; 2 rectangles
        PEA       -dopMinRect(A6)               ; the intersection of the bounds
        JSR       RSect(PC)
        BNE.S     DoRgnOp.touch                 ; the bounds touch
        TST.W     D5                            ; intersection?
        BEQ.S     DoRgnOp.setEmpty
        BRA.S     DoRgnOp.copyA
        ; Easy case 4: the intersection of 2 rectangles. RSect calculated it above.
DoRgnOp.touch:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        TST.W     D5
        BNE.S     DoRgnOp.general               ; A minus B
        MOVEQ     #rgnData,D0
        CMP.W     (A0),D0                       ; rgnSize of A
        BNE.S     DoRgnOp.general
        CMP.W     (A1),D0                       ; rgnSize of B
        BNE.S     DoRgnOp.general
        MOVE.L    A4,-(SP)                      ; dstRgn
        PEA       -dopMinRect(A6)
        JSR       RectRgn(PC)
DoRgnOp.toExit:
        BRA.S     DoRgnOp.exit                  ; the exit is too far for the short branches above
        ; Easy case 5: union or exclusive OR, and one region is empty. The result is the other
        ; region.
DoRgnOp.unionOrXor:
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     DoRgnOp.copyA                 ; B is empty
        MOVE.W    rgnBBox+left(A0),D0
        CMP.W     rgnBBox+right(A0),D0
        BLT.S     DoRgnOp.general               ; A is not empty
        MOVEA.L   A3,A2                         ; copy B in place of A
        BRA.S     DoRgnOp.copyA
        ; The general case. The buffer for the points has 2 times the size of the 2 regions. RgnOp
        ; makes it larger if necessary.
DoRgnOp.general:
        MOVE.W    (A0),D4                       ; rgnSize of A
        ADD.W     (A1),D4                       ; rgnSize of B
        ADD.W     D4,D4
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A3                      ; buffer for the points
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    dopRgnA(A6),-(SP)             ; srcRgnA
        MOVE.L    dopRgnB(A6),-(SP)             ; srcRgnB
        MOVE.L    A3,-(SP)
        MOVE.W    D4,-(SP)                      ; size of the buffer
        MOVE.W    D5,-(SP)                      ; operation
        CLR.W     -(SP)                         ; distance, only for the inset operation
        ST        -(SP)                         ; the buffer can grow
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D6                      ; number of points
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; make dstRgn from the points
        MOVEA.L   A3,A0
        _DisposHandle
DoRgnOp.exit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PtInRgn                                                                                   $016844
;
; Tells if a pixel is in a region. It counts the inversion points that are not below the pixel and
; not to the right of it. If their number is odd, the pixel is in the region.
;
; FUNCTION PtInRgn(pt: Point; rgn: RgnHandle): BOOLEAN
;
; In:    8(SP).L   pt
;        4(SP).L   the region
; Out:   12(SP).B  TRUE if the pixel is in the region
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/Regions.m.a:858-918
;---------------------------------------------------------------------------------------------------
PtInRgn:
        LINK.W    A6,#0
        MOVE.L    D3,-(SP)
        MOVE.W    pigPt+h(A6),D1                ; h of the pixel
        MOVE.W    pigPt(A6),D2                  ; v of the pixel
        CLR.W     D3                            ; D3 = 0: not in the region, -1: in the region
        MOVEA.L   pigRgn(A6),A0
        MOVEA.L   (A0),A0
        ; First make sure that the pixel is in the bounds.
        CMP.W     rgnBBox+left(A0),D1
        BLT.S     PtInRgn.done
        CMP.W     rgnBBox+right(A0),D1
        BGE.S     PtInRgn.done
        CMP.W     rgnBBox+top(A0),D2
        BLT.S     PtInRgn.done
        CMP.W     rgnBBox+bottom(A0),D2
        BGE.S     PtInRgn.done
        CMPI.W    #rgnData,(A0)                 ; rgnSize
        BNE.S     PtInRgn.notRect
        NOT.W     D3                            ; a rectangle: in the region
        BRA.S     PtInRgn.done
PtInRgn.notRect:
        LEA       rgnData(A0),A0
PtInRgn.nextRow:
        CMP.W     (A0)+,D2                      ; v of the row
        BLT.S     PtInRgn.done                  ; below the pixel: end
PtInRgn.nextPoint:
        MOVE.W    (A0)+,D0                      ; h
        CMPI.W    #$7FFF,D0                     ; end mark of the row
        BEQ.S     PtInRgn.nextRow
        CMP.W     D1,D0
        BGT.S     PtInRgn.nextPoint             ; to the right of the pixel: ignore the point
        NOT.W     D3                            ; change the state
        BRA.S     PtInRgn.nextPoint
PtInRgn.done:
        NEG.B     D3                            ; -1 becomes 1, TRUE in Pascal
        MOVE.B    D3,pigResult(A6)
        MOVE.L    (SP)+,D3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RectInRgn                                                                                 $0168A4
;
; Tells if a rectangle touches a region. If the region is not a rectangle, the routine makes each
; row of the region as bits in a buffer, but only for the area of the rectangle. Then it looks for a
; bit that is 1.
;
; FUNCTION RectInRgn(r: Rect; rgn: RgnHandle): BOOLEAN
;
; In:    8(SP).L   address of the Rect
;        4(SP).L   the region
; Out:   12(SP).B  TRUE if one or more pixels of the rectangle are in the region
; Uses:  A0
; Apple: QuickDraw/Classic/Regions.m.a:923-1017
;---------------------------------------------------------------------------------------------------
RectInRgn:
        LINK.W    A6,#-rirState
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-rirSaveSP(A6)
        CLR.B     rirResult(A6)                 ; result = FALSE
        MOVEA.L   rirRgn(A6),A1
        MOVEA.L   (A1),A1                       ; data of the region
        ; First make sure that the rectangle touches the bounds of the region.
        MOVE.L    rirRect(A6),-(SP)
        PEA       rgnBBox(A1)
        MOVE.W    #2,-(SP)                      ; 2 rectangles
        PEA       -rirMinRect(A6)
        JSR       RSect(PC)
        BEQ.S     RectInRgn.exit                ; it does not touch them: FALSE
        CMPI.W    #rgnData,(A1)                 ; rgnSize
        BEQ.S     RectInRgn.true                ; a rectangle: TRUE
        ; InitRgn puts the buffer for one row on the stack.
        MOVEA.L   A1,A0
        LEA       -rirState(A6),A1
        MOVE.W    left-rirMinRect(A6),D0        ; minH
        MOVE.W    right-rirMinRect(A6),D1       ; maxH
        MOVE.W    D0,D2                         ; leftH: the first bit of the buffer is minH
        JSR       InitRgn(PC)
        MOVE.W    scanSize(A1),D5               ; number of longs - 1
        MOVE.W    top-rirMinRect(A6),D0
        JSR       SeekRgn(PC)                   ; go to the first row
        MOVE.W    bottom-rirMinRect(A6),D6
        ; Look at the row. If it has no bit, go to the next v where the region changes. The rows
        ; between them are all the same.
RectInRgn.testRow:
        MOVEA.L   scanBuf(A1),A0
        MOVE.W    D5,D0
RectInRgn.nextLong:
        TST.L     (A0)+
        DBNE      D0,RectInRgn.nextLong
        BNE.S     RectInRgn.true                ; a bit is 1
        MOVE.W    nextV(A1),D0
        CMP.W     D0,D6
        BLE.S     RectInRgn.exit                ; the region does not change again in the rectangle: FALSE
        JSR       SeekRgn(PC)
        BRA.S     RectInRgn.testRow
RectInRgn.true:
        ADDQ.B    #1,rirResult(A6)              ; result = TRUE
RectInRgn.exit:
        MOVEA.L   -rirSaveSP(A6),SP             ; remove the buffer
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TrimRect                                                                                  $01692A
;
; Tells if the intersection of a region and a rectangle is a rectangle, and gives this rectangle.
; The drawing routines then can use a fast loop, with no mask.
;
; The routine does not use the Memory Manager. It makes a region and a buffer on the stack, each
; with a pointer that has the function of a handle. Then it calls RgnOp with a limit of 6 points and
; tells it not to make the buffer larger.
;
; FUNCTION TrimRect(rgn: RgnHandle; VAR dstRect: Rect), result in the condition codes
;
; In:    8(SP).L  the region
;        4(SP).L  address of dstRect: the rectangle, and the result
; Out:   flags    EQ = the result is a rectangle and is in dstRect
;                 LT = the result is empty, dstRect does not change
;                 GT = the result has a different shape, dstRect does not change
; Uses:  A0
; Apple: QuickDraw/Classic/Regions.m.a:1021-1087
;---------------------------------------------------------------------------------------------------
TrimRect:
        LINK.W    A6,#-trimRgnMaster
        MOVEM.L   D0-D2/A1,-(SP)
        LEA       -trimPoints(A6),A0
        MOVE.L    A0,-trimPtMaster(A6)
        LEA       -trimRgn(A6),A1
        MOVE.L    A1,-trimRgnMaster(A6)
        MOVE.W    #rgnData,(A1)+                ; rgnSize
        MOVEA.L   trimDstRect(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0)+,(A1)+                   ; bottom and right
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    trimSrcRgn(A6),-(SP)          ; rgnA = the region
        PEA       -trimRgnMaster(A6)            ; rgnB = the rectangle
        PEA       -trimPtMaster(A6)             ; buffer for the points
        MOVE.W    #$18,-(SP)                    ; size of the buffer, 6 points
        CLR.L     -(SP)                         ; operation 0 = intersection, distance 0
        CLR.B     -(SP)                         ; the buffer cannot grow
        JSR       RgnOp(PC)
        MOVEA.L   trimDstRect(A6),A0
        ; A rectangle has 4 points: top left, top right, bottom left, bottom right. All other shapes
        ; have more.
        CMPI.W    #4,(SP)+                      ; number of points
        BNE.S     TrimRect.exit                 ; not a rectangle: keep the flags of this compare
        MOVE.L    -trimPoints(A6),(A0)+         ; first point: top left
        MOVE.L    12-trimPoints(A6),(A0)+       ; fourth point: bottom right
        SUB.W     D0,D0                         ; set the EQ flag again
        ; None of the instructions from here to the end changes the flags.
TrimRect.exit:
        MOVEM.L   (SP)+,D0-D2/A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MapRgn                                                                                    $016988
;
; Changes a region from the coordinates of one rectangle to those of a different rectangle. If the
; region is not a rectangle, PutRgn makes inversion points from it. The routine maps each point and
; then makes a region from the points again.
;
; PROCEDURE MapRgn(rgn: RgnHandle; fromRect, toRect: Rect)
;
; In:    12(SP).L  the region
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:1091-1180
;---------------------------------------------------------------------------------------------------
MapRgn:
        LINK.W    A6,#-mrgCount
        MOVEM.L   D3/D6-D7/A2-A4,-(SP)
        MOVEA.L   mrgFrom(A6),A0                ; fromRect
        MOVEA.L   mrgTo(A6),A1                  ; toRect
        ; If the 2 rectangles are the same, the region does not change.
        CMPM.L    (A0)+,(A1)+                   ; top and left
        BNE.S     MapRgn.map
        CMPM.L    (A0)+,(A1)+                   ; bottom and right
        BEQ.S     MapRgn.toExit
MapRgn.map:
        MOVEA.L   mrgRgn(A6),A4                 ; the region
        MOVEA.L   (A4),A0
        CMPI.W    #rgnData,(A0)                 ; rgnSize
        BNE.S     MapRgn.notRect
        PEA       rgnBBox(A0)                   ; a rectangle: only map the bounds
        MOVE.L    mrgFrom(A6),-(SP)
        MOVE.L    mrgTo(A6),-(SP)
        JSR       MapRect(PC)
MapRgn.toExit:
        BRA.S     MapRgn.exit                   ; the exit is too far for the short branch above
        ; Make the inversion points of the region.
MapRgn.notRect:
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #$100,-(SP)                   ; 256 bytes: 64 points
        MOVE.W    (SP),-mrgSize(A6)
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A3                      ; buffer for the points
        CLR.W     -mrgIndex(A6)                 ; the buffer is empty
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        PEA       -mrgIndex(A6)
        PEA       -mrgSize(A6)
        JSR       PutRgn(PC)                    ; can make the buffer larger
        MOVE.W    -mrgIndex(A6),D7
        LSR.W     #2,D7                         ; number of points, 4 bytes each
        MOVE.W    D7,D6
        ; Map each point.
        MOVEA.L   (A3),A2                       ; first point
        BRA.S     MapRgn.count
MapRgn.nextPoint:
        MOVE.L    A2,-(SP)
        MOVE.L    mrgFrom(A6),-(SP)             ; fromRect
        MOVE.L    mrgTo(A6),-(SP)               ; toRect
        JSR       MapPt(PC)
        ADDQ.L    #4,A2
MapRgn.count:
        DBF       D6,MapRgn.nextPoint
        ; The map can change the order of the points, and can put different points at the same
        ; position. Thus sort them and remove the pairs of equal points.
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-(SP)
        JSR       SortPoints(PC)
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-mrgCount(A6)
        PEA       -mrgCount(A6)
        JSR       CullPoints(PC)
        MOVE.L    A3,-(SP)
        MOVE.W    -mrgCount(A6),-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; make the region from the points
        MOVEA.L   A3,A0
        _DisposHandle
MapRgn.exit:
        MOVEM.L   (SP)+,D3/D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; InitRgn                                                                                   $016A36
;
; Prepares a region for SeekRgn, which gives the region one row at a time as bits. It fills a state
; record and makes a buffer of zeros for one row on the stack of the caller.
;
; In:    A0    data of the region
;        A1    address of the state record (rgnRec, 24 bytes)
;        D0.W  minH, left limit for the bits
;        D1.W  maxH, right limit for the bits
;        D2.W  leftH, the h of the first bit in the buffer
; Out:   SP    lower by the size of the buffer. The caller removes the buffer.
;        the state record, in front of the first row
; Uses:  D1, A0
; Apple: QuickDraw/Classic/SeekRgn.m.a:24-54
;---------------------------------------------------------------------------------------------------
InitRgn:
        MOVE.W    D0,minH(A1)
        MOVE.W    D1,maxH(A1)
        MOVE.W    D2,leftH(A1)
        MOVE.L    A0,(A1)                       ; rgnPtr
        MOVE.W    #-$7FFF,thisV(A1)             ; -32767: above all rows
        MOVE.W    rgnBBox+top(A0),nextV(A1)
        LEA       rgnData(A0),A0
        MOVE.L    A0,dataPtr(A1)
        MOVEA.L   (SP)+,A0                      ; return address: the buffer comes in its place
        SUB.W     D2,D1                         ; width in bits
        LSR.W     #5,D1                         ; number of longs - 1
        MOVE.W    D1,scanSize(A1)
InitRgn.nextLong:
        CLR.L     -(SP)                         ; make the buffer, all zero
        DBF       D1,InitRgn.nextLong
        MOVE.L    SP,scanBuf(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SeekRgn                                                                                   $016A6E
;
; Puts one row of a region into the buffer as bits. The state record keeps the v of the buffer, thus
; the next call can continue from there.
;
; The inversion points of one v tell where the row is different from the row above. Thus the routine
; inverts the bits between each pair of points. After all points down to the necessary v, the buffer
; has the correct row.
;
; In:    D0.W  the v that the caller wants
;        A1    the state record from InitRgn
; Out:   D1.W  0 = the buffer had this row already, 1 = the buffer is new
; Uses:  D1, A0
; Apple: QuickDraw/Classic/SeekRgn.m.a:58-201
;---------------------------------------------------------------------------------------------------
SeekRgn:
        CMP.W     nextV(A1),D0
        BGE.S     SeekRgn.down                  ; the row is below the buffer: go down
        CMP.W     thisV(A1),D0
        BLT.S     SeekRgn.restart               ; the row is above the buffer: start again at the top
        CLR.W     D1                            ; from thisV to nextV - 1 the rows are the same
        RTS
        ; The data only goes down. To go up, clear the buffer and start at the first row.
SeekRgn.restart:
        MOVEA.L   scanBuf(A1),A0
        MOVE.W    scanSize(A1),D1
SeekRgn.nextClear:
        CLR.L     (A0)+
        DBF       D1,SeekRgn.nextClear
        MOVEA.L   (A1),A0
        MOVE.W    rgnBBox+top(A0),nextV(A1)
        MOVE.W    #-$7FFF,thisV(A1)
        LEA       rgnData(A0),A0
        MOVE.L    A0,dataPtr(A1)
        CMP.W     nextV(A1),D0
        BLT.W     SeekRgn.changed               ; above the region: the empty buffer is correct
SeekRgn.down:
        MOVEM.L   D0-D6/A2-A3,-(SP)
        MOVE.W    D0,D2                         ; D2 = the v that the caller wants
        MOVEA.L   dataPtr(A1),A2
SeekRgn.nextRow:
        MOVE.W    (A2)+,thisV(A1)               ; v of this row
        ; Get a pair of points and cut it to the limits.
SeekRgn.nextPair:
        MOVE.W    (A2)+,D3                      ; left
        CMPI.W    #$7FFF,D3                     ; end mark of the row
        BEQ.S     SeekRgn.rowEnd
        MOVE.W    (A2)+,D4                      ; right
        CMP.W     minH(A1),D4
        BLE.S     SeekRgn.nextPair              ; fully to the left of the limits
        CMP.W     maxH(A1),D3
        BGE.S     SeekRgn.nextPair              ; fully to the right of the limits
        CMP.W     minH(A1),D3
        BGE.S     SeekRgn.leftOk
        MOVE.W    minH(A1),D3
SeekRgn.leftOk:
        CMP.W     maxH(A1),D4
        BLE.S     SeekRgn.rightOk
        MOVE.W    maxH(A1),D4
        ; Invert the bits from left to right - 1. MASKTAB has 16 words: word n has n bits set, from
        ; the left.
SeekRgn.rightOk:
        SUB.W     leftH(A1),D3                  ; h as a bit number in the buffer
        SUB.W     leftH(A1),D4
        LEA       MASKTAB(PC),A0
        MOVEQ     #$F,D0
        MOVE.W    D3,D5                         ; bit number in the word
        AND.W     D0,D5
        ADD.W     D5,D5                         ; word offset
        MOVE.W    0(A0,D5.W),D5
        NOT.W     D5                            ; D5 = mask for the first word
        MOVE.W    D4,D6
        AND.W     D0,D6
        ADD.W     D6,D6
        MOVE.W    0(A0,D6.W),D6                 ; D6 = mask for the last word
        LSR.W     #4,D3                         ; word number of left
        MOVEA.L   scanBuf(A1),A3
        ADDA.W    D3,A3
        ADDA.W    D3,A3
        LSR.W     #4,D4                         ; word number of right
        SUB.W     D3,D4                         ; number of words from the first to the last
        BGT.S     SeekRgn.first                 ; more than one word
        AND.W     D5,D6
        EOR.W     D6,(A3)                       ; first and last word are the same
        BRA.S     SeekRgn.nextPair
SeekRgn.first:
        EOR.W     D5,(A3)+                      ; first word
        BRA.S     SeekRgn.middle
SeekRgn.nextLong:
        NOT.L     (A3)+                         ; 2 words between the first and the last
        ; D4 counts words, but the loop inverts longs. If the number of words between is odd, D4 is
        ; 0 at the end and one more word is necessary.
SeekRgn.middle:
        SUBQ.W    #2,D4
        BGT.S     SeekRgn.nextLong
        BLT.S     SeekRgn.last                  ; no word remains
        NOT.W     (A3)+                         ; the odd word
SeekRgn.last:
        EOR.W     D6,(A3)                       ; last word
        BRA.S     SeekRgn.nextPair
SeekRgn.rowEnd:
        MOVE.L    A2,dataPtr(A1)
        MOVE.W    (A2),nextV(A1)
        CMP.W     nextV(A1),D2
        BGE.W     SeekRgn.nextRow               ; the v that the caller wants is not above nextV: go down one more row
        MOVEM.L   (SP)+,D0-D6/A2-A3
SeekRgn.changed:
        MOVEQ     #1,D1
        RTS

;---------------------------------------------------------------------------------------------------
; RgnOp                                                                                     $016B46
;
; The center of all region operations. It calculates the intersection, difference, union or
; exclusive OR of two regions, or moves the left and right edges of one region. The result is a
; sorted list of inversion points, which PackRgn can make into a region.
;
; The routine goes down through the rows of A and B together. A row is a sorted list of h values,
; where the state changes between "in" and "not in", with $7FFF at the end. The data of a region
; only has the differences from row to row, thus XorScan adds them to the row before. At each v
; where A or B changes, the routine calculates the row of the result from the rows of A and B. The
; differences from the last row of the result are the new inversion points.
;
; FUNCTION RgnOp(rgnA, rgnB: RgnHandle; bufHandle: Handle; maxBytes, op, dh: INTEGER; okGrow:
; BOOLEAN): INTEGER
;
; In:    20(SP).L  rgnA
;        16(SP).L  rgnB
;        12(SP).L  handle of the buffer for the points
;        10(SP).W  size of the buffer in bytes
;        8(SP).W   operation: 0 = intersection, 2 = A minus B, 4 = union, 6 = exclusive OR, 8 =
;        inset of A
;        6(SP).W   distance for the inset
;        4(SP).B   TRUE = the buffer can become larger. FALSE = stop when the buffer is full.
; Out:   24(SP).W  number of points
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/RgnOp.m.a:27-319
;---------------------------------------------------------------------------------------------------
RgnOp:
        LINK.W    A6,#-ropSaveSP
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-ropSaveSP(A6)
        ; Get the data of A and B. For a rectangle, Expand makes the data that a different region
        ; has.
        LEA       -ropFake(A6),A2
        LEA       ropRgnA(A6),A0
        BSR.W     Expand
        MOVEA.L   A0,A3                         ; A3 = data of A
        LEA       ropRgnB(A6),A0
        BSR.W     Expand
        MOVEA.L   A0,A4                         ; A4 = data of B
        ; Select the routine for the operation.
        LEA       SectScan(PC),A0
        MOVE.W    ropOp(A6),D0
        BEQ.S     RgnOp.haveProc                ; 0: intersection
        LEA       DiffScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     RgnOp.haveProc                ; 2: A minus B
        LEA       UnionScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     RgnOp.haveProc                ; 4: union
        LEA       XorScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     RgnOp.haveProc                ; 6: exclusive OR
        LEA       InsetScan(PC),A0              ; 8: inset
RgnOp.haveProc:
        MOVE.L    A0,-ropScanProc(A6)
        ; Make 5 row buffers on the stack. They get all the space between the heap and the stack,
        ; but 1024 bytes stay free. No code here makes sure that a row fits into its buffer.
        MOVE.L    SP,D0
        SUB.L     HeapEnd,D0                    ; free bytes between the heap and the stack
        SUBI.L    #$400,D0
        CMPI.L    #$C8,D0                       ; 200 bytes or more are free
        BGE.S     RgnOp.divide
        MOVE.W    #$28,D0                       ; too small: 40 bytes for each buffer, with no more checks
        BRA.S     RgnOp.allocate
RgnOp.divide:
        DIVS.W    #5,D0
        BVC.S     RgnOp.even                    ; no overflow: the result fits into a word
        MOVE.W    #$7530,D0                     ; 30000 bytes are sufficient
RgnOp.even:
        BCLR      #0,D0
RgnOp.allocate:
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan1(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan2(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan3(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan4(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan5(A6)
        MOVEA.L   ropBuffer(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-ropBufPtr(A6)
        ANDI.W    #$FFF8,ropMaxBytes(A6)        ; the loop below writes 2 points at a time
        ; A fault: ADDA.W extends the sign of the word. If the size is $8000 or more, the limit is
        ;          below the start of the buffer, and each pair of points calls SetHSize. The size
        ;          goes up by 256 each time, and SetHSize gets only its low word. After $FFFF the
        ;          block gets less than 256 bytes, too small for the points in it. DoRgnOp gives such
        ;          a size for 2 regions with 16384 bytes together. Apple's source of 1994 has a
        ;          correction, with the date 22Nov87. System 6.0.8 also has a correction for the SE,
        ;          but it has no effect. It starts only when this routine calls _StackSpace, and
        ;          this routine does not do that (QuickDrawPatches.a:257-276).
        ADDA.W    ropMaxBytes(A6),A0
        MOVE.L    A0,-ropBufLimit(A6)
        ; D4 = the row of A, D5 = the row of B, D6 = the row of the result, D7 = a free buffer. All
        ; rows are empty at the start.
        MOVEA.L   -ropScan1(A6),A0
        MOVE.L    A0,D4
        MOVE.W    #$7FFF,D0                     ; end mark
        MOVE.W    D0,(A0)
        MOVEA.L   -ropScan2(A6),A0
        MOVE.L    A0,D5
        MOVE.W    D0,(A0)
        MOVEA.L   -ropScan3(A6),A0
        MOVE.L    A0,D6
        MOVE.W    D0,(A0)
        MOVEA.L   -ropScan4(A6),A0
        MOVE.L    A0,D7
        MOVE.W    (A3)+,-ropNextA(A6)           ; first v of A
        MOVE.W    (A4)+,-ropNextB(A6)           ; first v of B
        CMPI.W    #8,ropOp(A6)
        BNE.S     RgnOpNextV                    ; not the inset
        MOVE.W    D0,-ropNextB(A6)              ; the inset does not use B: B is at its end
RgnOpNextV:
        ; The main loop. Go to the next v where A or B changes.
        MOVE.W    -ropNextA(A6),D0
        CMP.W     -ropNextB(A6),D0
        BEQ.S     RgnOpBoth                     ; A and B change at this v
        BGT.S     RgnOpStepB                    ; only B changes
        BSR.S     UPDATEA                       ; only A changes
        BRA.S     RgnOpCalc

;---------------------------------------------------------------------------------------------------
; UPDATEA                                                                                   $016C38
;
; Gets the next row of region A for RgnOp. It adds the changes of this row to the row before.
; Because XorScan cannot write into its own source, the result goes into the free buffer, and the
; two buffers change their functions.
;
; In:    A3  data of A, after the v of the new row
;        D4  buffer with the row of A
;        D7  free buffer
;        A6  frame of RgnOp
; Out:   A3  data of A, after the v of the subsequent row
;        D4  buffer with the new row of A
;        D7  free buffer
;        ropVert, ropNextA  v of the new row and of the subsequent row
; Uses:  D0, D1, D4, D7, A0-A3
; Apple: QuickDraw/Classic/RgnOp.m.a:187-195
;---------------------------------------------------------------------------------------------------
UPDATEA:
        MOVE.W    -ropNextA(A6),-ropVert(A6)
        MOVEA.L   A3,A0                         ; changes
        MOVEA.L   D4,A1                         ; the row before
        MOVEA.L   D7,A2                         ; destination
        JSR       XorScan(PC)
        MOVEA.L   A0,A3                         ; after the end mark
        MOVE.W    (A3)+,-ropNextA(A6)
        EXG       D4,D7                         ; the new row is in D4
        RTS
RgnOpBoth:
        ; RgnOp continues here. A and B change at the same v, or A and B are at their end.
        CMPI.W    #$7FFF,D0
        BEQ.W     RgnOpDone                     ; the two regions are at their end: ready
        BSR.S     UPDATEA
RgnOpStepB:
        ; Get the next row of B, as UPDATEA does it for A.
        MOVE.W    -ropNextB(A6),-ropVert(A6)
        MOVEA.L   A4,A0
        MOVEA.L   D5,A1
        MOVEA.L   D7,A2
        JSR       XorScan(PC)
        MOVEA.L   A0,A4                         ; after the end mark
        MOVE.W    (A4)+,-ropNextB(A6)
        EXG       D7,D5                         ; the new row is in D5
RgnOpCalc:
        ; Calculate the row of the result from the rows of A and B. RTS jumps to the routine of the
        ; operation, and this routine returns to the PEA address.
        MOVEA.L   D4,A0                         ; row of A
        MOVEA.L   D5,A1                         ; row of B
        MOVEA.L   D7,A2                         ; destination
        MOVE.W    ropInset(A6),D2               ; only for the inset
        PEA       UPDATEA.changes(PC)
        MOVE.L    -ropScanProc(A6),-(SP)
        RTS
        ; Find the differences from the last row of the result. They are the inversion points of
        ; this v.
UPDATEA.changes:
        MOVEA.L   D7,A0                         ; new row of the result
        MOVEA.L   D6,A1                         ; last row of the result
        MOVEA.L   -ropScan5(A6),A2
        JSR       XorScan(PC)
        EXG       D7,D6                         ; the new row is in D6
        ; Write the points. D0 has v in its high word, and each h comes into its low word.
        MOVEA.L   -ropScan5(A6),A0
        MOVEA.L   -ropBufPtr(A6),A1
        MOVEA.L   -ropBufLimit(A6),A2
        MOVE.L    -ropVert(A6),D0
        BRA.S     UPDATEA.checkSpace
UPDATEA.nextPair:
        MOVE.W    (A0)+,D0                      ; left h
        MOVE.L    D0,(A1)+
        MOVE.W    (A0)+,D0                      ; right h
        MOVE.L    D0,(A1)+
UPDATEA.checkSpace:
        CMPA.L    A2,A1
        BCS.S     UPDATEA.spaceOk               ; there is space for 2 more points
        TST.B     ropCanGrow(A6)
        BEQ.W     RgnOpFull                     ; not permitted: stop with the points that are there
        ; The buffer is full. Make it 256 bytes larger. SetHSize can move memory, thus change the 4
        ; addresses into offsets first, and back after the call.
        MOVE.L    A0,D1                         ; keep the address in the row buffer, which is on the stack
        MOVEA.L   ropRgnA(A6),A0
        SUBA.L    (A0),A3
        MOVEA.L   ropRgnB(A6),A0
        SUBA.L    (A0),A4
        MOVEA.L   ropBuffer(A6),A0
        SUBA.L    (A0),A1
        SUBA.L    (A0),A2                       ; size of the buffer
        ADDA.W    #$100,A2
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.L    A0,-(SP)                      ; handle of the buffer
        MOVE.W    A2,-(SP)                      ; new size
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-D2/A0-A2
        MOVEA.L   ropRgnA(A6),A0
        ADDA.L    (A0),A3
        MOVEA.L   ropRgnB(A6),A0
        ADDA.L    (A0),A4
        MOVEA.L   ropBuffer(A6),A0
        ADDA.L    (A0),A1
        ADDA.L    (A0),A2
        MOVE.L    A2,-ropBufLimit(A6)
        MOVEA.L   D1,A0
UPDATEA.spaceOk:
        CMPI.W    #$7FFF,(A0)                   ; end mark of the row
        BNE.S     UPDATEA.nextPair
        MOVE.L    A1,-ropBufPtr(A6)
        BRA.W     RgnOpNextV

;---------------------------------------------------------------------------------------------------
; Expand                                                                                    $016D0E
;
; Gives the address of the data of a region. A rectangular region has no data, thus the routine
; makes the data for it: 2 rows with the same 2 points. It also puts the address of a pointer to
; this copy in place of the handle, because RgnOp uses the handle again when the buffer moves.
;
; In:    A0  address of the argument with the region
;        A2  free area in the frame of RgnOp, 22 bytes
; Out:   A0  address of the data, the first v
;        A2  22 higher if the region is a rectangle
; Uses:  D0, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:290-308
;---------------------------------------------------------------------------------------------------
Expand:
        MOVEA.L   (A0),A1
        MOVEA.L   (A1),A1                       ; data of the region
        CMPI.W    #rgnData,(A1)                 ; rgnSize
        BNE.S     Expand.hasData                ; not a rectangle: it has data
        MOVE.L    A2,(A0)                       ; the new handle
        ; The copy has no size and no bounds. Its pointer is 6 bytes below the handle, so that
        ; rgnData (10) gives the first word after the handle.
        LEA       4-rgnData(A2),A0
        MOVE.L    A0,(A2)+
        MOVE.L    rgnBBox(A1),(A2)+             ; v = top, h = left
        MOVE.W    rgnBBox+right(A1),(A2)+
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,(A2)+                      ; end mark of the row
        MOVE.W    rgnBBox+bottom(A1),(A2)+      ; v = bottom
        MOVE.W    rgnBBox+left(A1),(A2)+
        MOVE.W    rgnBBox+right(A1),(A2)+
        MOVE.W    D0,(A2)+                      ; end mark of the row
        MOVE.W    D0,(A2)+                      ; end mark of the region
        MOVEA.L   A0,A1
Expand.hasData:
        LEA       rgnData(A1),A0
        RTS
RgnOpFull:
        ; The end of RgnOp. It comes here if the buffer is full and cannot become larger.
        MOVE.L    A1,-ropBufPtr(A6)
RgnOpDone:
        ; RgnOp comes here at the end of the two regions.
        MOVE.L    -ropBufPtr(A6),D0
        MOVEA.L   ropBuffer(A6),A0
        SUB.L     (A0),D0                       ; number of bytes in the buffer
        LSR.W     #2,D0                         ; 4 bytes for each point
        MOVE.W    D0,ropResult(A6)
        MOVEA.L   -ropSaveSP(A6),SP             ; removes the row buffers
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$14,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SectScan                                                                                  $016D6C
;
; Calculates the intersection of two rows. One loop does the work for the 3 entries SectScan,
; DiffScan and UnionScan, and only the states at the start are different.
;
; The loop always calculates an AND of A and B. "A minus B" is A AND (NOT B), thus DiffScan starts
; with the state of B inverted. The union is NOT ((NOT A) AND (NOT B)), thus UnionScan starts with
; the two states inverted. The last NOT is not necessary, because the row only contains the
; positions of the changes.
;
; In:    A0  row of A: sorted h values with $7FFF at the end
;        A1  row of B
;        A2  destination
; Out:   A2  after the end mark of the result
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:323-376
;---------------------------------------------------------------------------------------------------
SectScan:
        CLR.W     D2                            ; D2 = state of A: not in the region
        CLR.W     D3                            ; D3 = state of B: not in the region
        BRA.S     MergeScans

;---------------------------------------------------------------------------------------------------
; DiffScan                                                                                  $016D72
;
; Calculates "A minus B" for two rows. It is the intersection of A with the inverse of B.
;
; In:    the same as SectScan
; Out:   A2  after the end mark of the result
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:343-344
;---------------------------------------------------------------------------------------------------
DiffScan:
        CLR.W     D2                            ; A: not in the region
        BRA.S     NotBScan

;---------------------------------------------------------------------------------------------------
; UnionScan                                                                                 $016D76
;
; Calculates the union of two rows. See SectScan for the method.
;
; In:    the same as SectScan
; Out:   A2  after the end mark of the result
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:345-376
;---------------------------------------------------------------------------------------------------
UnionScan:
        MOVEQ     #-1,D2                        ; A inverted
NotBScan:
        MOVEQ     #-1,D3                        ; B inverted
MergeScans:
        MOVE.W    (A0)+,D0                      ; next h of A
        MOVE.W    (A1)+,D1                      ; next h of B
UnionScan.compare:
        CMP.W     D1,D0
        BLT.S     UnionScan.onlyA               ; A changes first
        BGT.S     UnionScan.onlyB               ; B changes first
        ; A and B change at the same h. The result changes only if the two states are equal: (0,0)
        ; becomes (1,1), or the reverse.
        CMPI.W    #$7FFF,D0
        BEQ.S     UnionScan.end                 ; the two rows are at their end
        CMP.W     D3,D2
        BNE.S     UnionScan.nextBoth
        MOVE.W    D0,(A2)+
UnionScan.nextBoth:
        MOVE.W    (A0)+,D0
        NOT.W     D2                            ; new state of A
        MOVE.W    (A1)+,D1
        NOT.W     D3                            ; new state of B
        BRA.S     UnionScan.compare
        ; Only A changes. The result changes if the state of B is 1.
UnionScan.onlyA:
        TST.W     D3
        BEQ.S     UnionScan.nextA
        MOVE.W    D0,(A2)+
UnionScan.nextA:
        MOVE.W    (A0)+,D0
        NOT.W     D2
        BRA.S     UnionScan.compare
        ; Only B changes. The result changes if the state of A is 1.
UnionScan.onlyB:
        TST.W     D2
        BEQ.S     UnionScan.nextB
        MOVE.W    D1,(A2)+
UnionScan.nextB:
        MOVE.W    (A1)+,D1
        NOT.W     D3
        BRA.S     UnionScan.compare
UnionScan.end:
        MOVE.W    #$7FFF,(A2)+                  ; end mark
        RTS

;---------------------------------------------------------------------------------------------------
; InsetScan                                                                                 $016DB8
;
; Moves the edges of each part of a row. With a positive distance each part becomes smaller, and a
; part with no width goes away. With a negative distance each part becomes larger, and two parts
; that touch become one. The additions have no check for overflow.
;
; In:    A0    row: sorted h values with $7FFF at the end
;        A2    destination
;        D2.W  distance
; Out:   A2    after the end mark of the result
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:379-437
;---------------------------------------------------------------------------------------------------
InsetScan:
        TST.W     D2
        BLT.S     InsetScan.larger              ; negative: larger
InsetScan.smaller:
        CMPI.W    #$7FFF,(A0)
        BEQ.S     InsetScan.end
        MOVE.W    (A0)+,D0                      ; left
        MOVE.W    (A0)+,D1                      ; right
        ADD.W     D2,D0
        SUB.W     D2,D1
        CMP.W     D1,D0
        BGE.S     InsetScan.smaller             ; no width: this part goes away
        MOVE.W    D0,(A2)+
        MOVE.W    D1,(A2)+
        BRA.S     InsetScan.smaller
InsetScan.larger:
        MOVEA.W   #-$7FFF,A1                    ; A1 = right side of the last part
        BRA.S     InsetScan.check
InsetScan.nextPart:
        MOVE.W    (A0)+,D0                      ; left
        MOVE.W    (A0)+,D1                      ; right
        ADD.W     D2,D0                         ; D2 is negative: left goes to the left
        SUB.W     D2,D1                         ; right goes to the right
        CMP.W     A1,D0
        BGT.S     InsetScan.newPart             ; a space remains between the last part and this part
        SUBQ.W    #2,A2                         ; they touch: write over the last right side
        BRA.S     InsetScan.putRight
InsetScan.newPart:
        MOVE.W    D0,(A2)+
InsetScan.putRight:
        MOVE.W    D1,(A2)+
        MOVEA.W   D1,A1
InsetScan.check:
        CMPI.W    #$7FFF,(A0)
        BNE.S     InsetScan.nextPart
InsetScan.end:
        MOVE.W    #$7FFF,(A2)+                  ; end mark
        RTS
XorScanSame:
        ; A part of XorScan: two equal h values cancel each other. If they are the end marks, the
        ; end is above.
        CMPI.W    #$7FFF,D0
        BEQ.S     InsetScan.end

;---------------------------------------------------------------------------------------------------
; XorScan                                                                                   $016E02
;
; Calculates the exclusive OR of two rows. It merges the two sorted lists into one and removes the
; values that are in the two lists. RgnOp uses it to add the changes to a row, and to find the
; changes between two rows.
;
; In:    A0  row: sorted h values with $7FFF at the end
;        A1  second row
;        A2  destination
; Out:   A0  after the end mark of the first row
;        A1  after the end mark of the second row
;        A2  after the end mark of the result
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:440-468
;---------------------------------------------------------------------------------------------------
XorScan:
        MOVE.W    (A0)+,D0
        MOVE.W    (A1)+,D1
XorScan.compare:
        CMP.W     D1,D0
        BEQ.S     XorScanSame                   ; equal: ignore the two values
        BLT.S     XorScan.putFirst
        MOVE.W    D1,(A2)+                      ; the value of A1 is smaller
        MOVE.W    (A1)+,D1
        BRA.S     XorScan.compare
XorScan.putFirst:
        MOVE.W    D0,(A2)+                      ; the value of A0 is smaller
        MOVE.W    (A0)+,D0
        BRA.S     XorScan.compare

;---------------------------------------------------------------------------------------------------
; SortPoints                                                                                $016E18
;
; Sorts a list of points by v, and by h for equal v. It is a quicksort that does not call itself: it
; keeps the parts that it must sort later on the stack. Each part uses 8 bytes of the stack. The
; first part is the full list, also if it has only 1 point. All other parts have 2 points or more.
; Thus, for a list of 2 points or more, the size of the list is the limit for this stack space.
;
; PROCEDURE SortPoints(ptBuf: Ptr; ptCount: INTEGER)
;
; In:    6(SP).L  address of the points
;        4(SP).W  number of points
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/SortPoints.m.a:23-136
;---------------------------------------------------------------------------------------------------
SortPoints:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   sptBuf(A6),A3                 ; first point
        MOVE.W    A3,D3
        ANDI.W    #3,D3                         ; D3 = the 2 low bits of the address
        MOVEQ     #0,D0
        MOVE.W    sptCount(A6),D0               ; number of points
        BLE.S     SortPoints.exit               ; no points
        LSL.L     #2,D0                         ; number of bytes
        MOVEA.L   A3,A4
        ADDA.L    D0,A4
        SUBQ.W    #4,A4                         ; last point
        MOVE.L    SP,D4                         ; D4 marks the end of the parts on the stack
        MOVEM.L   A3-A4,-(SP)                   ; the first part is the full list
SortPoints.nextPart:
        MOVEM.L   (SP)+,A3-A4                   ; A3 = first point, A4 = last point of a part
SortPoints.split:
        MOVEA.L   A3,A1
        MOVEA.L   A4,A2
        ; Get the point in the middle. ROXR brings back the bit that the addition moves out of the
        ; long. The points are 4 bytes apart, but not necessarily at a multiple of 4, thus the
        ; routine puts the low bits from D3 back.
        MOVE.L    A3,D0
        ADD.L     A4,D0
        ROXR.L    #1,D0
        ANDI.W    #$FFFC,D0
        OR.W      D3,D0
        MOVEA.L   D0,A0
        MOVE.W    h(A0),D1                      ; D1 = h of the middle point
        MOVE.W    (A0),D2                       ; D2 = v of the middle point
        ; Go up with A1 to a point that is not smaller than the middle point.
SortPoints.partition:
        BRA.S     SortPoints.upTest
SortPoints.upNext:
        ADDQ.W    #4,A1
SortPoints.upTest:
        CMP.W     (A1),D2
        BGT.S     SortPoints.upNext
        BLT.S     SortPoints.down               ; larger
        CMP.W     h(A1),D1                      ; the same v: compare h
        BGT.S     SortPoints.upNext
        ; Go down with A2 to a point that is not larger than the middle point.
SortPoints.down:
        BRA.S     SortPoints.downTest
SortPoints.downNext:
        SUBQ.W    #4,A2
SortPoints.downTest:
        CMP.W     (A2),D2
        BLT.S     SortPoints.downNext
        BGT.S     SortPoints.swap               ; smaller
        CMP.W     h(A2),D1                      ; the same v: compare h
        BLT.S     SortPoints.downNext
        ; Interchange the two points and go on, until A1 is above A2.
SortPoints.swap:
        CMPA.L    A2,A1
        BGT.S     SortPoints.swapped
        MOVE.L    (A1),D0
        MOVE.L    (A2),(A1)
        MOVE.L    D0,(A2)
        ADDQ.W    #4,A1
        SUBQ.W    #4,A2
SortPoints.swapped:
        CMPA.L    A2,A1
        BLS.S     SortPoints.partition
        ; Keep the upper part for later if it has 2 points or more. Continue with the lower part.
        CMPA.L    A4,A1
        BCC.S     SortPoints.lowerPart          ; less than 2 points
        MOVEM.L   A1/A4,-(SP)
SortPoints.lowerPart:
        MOVEA.L   A2,A4                         ; new last point
        CMPA.L    A4,A3
        BCS.S     SortPoints.split              ; 2 points or more: split this part
        CMPA.L    D4,SP
        BNE.S     SortPoints.nextPart           ; more parts are on the stack
SortPoints.exit:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CullPoints                                                                                $016EAC
;
; Removes pairs of equal points from a sorted list. Two changes at the same position have no effect
; on a region.
;
; PROCEDURE CullPoints(ptBuf: Ptr; VAR ptCount: INTEGER)
;
; In:    8(SP).L  address of the points
;        4(SP).L  address of the number of points, a word
; Out:   the new number of points
; Uses:  A0
; Apple: QuickDraw/Classic/SortPoints.m.a:142-187
;---------------------------------------------------------------------------------------------------
CullPoints:
        LINK.W    A6,#0
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   cptCount(A6),A0
        MOVE.W    (A0),D0                       ; number of points
        BLE.W     CullPoints.exit               ; no points
        MOVEA.L   cptBuf(A6),A1                 ; A1 = source
        MOVEA.L   A1,A3
        EXT.L     D0
        LSL.L     #2,D0
        ADDA.L    D0,A3
        SUBQ.W    #4,A3                         ; A3 = last point
        MOVE.L    A1,D5                         ; start of the list
        MOVEA.L   A1,A2                         ; A2 = destination
        BRA.S     CullPoints.check
CullPoints.skipPair:
        ADDQ.W    #4,A1                         ; the second point of the pair
        BRA.S     CullPoints.check
CullPoints.nextPoint:
        MOVE.L    (A1)+,D0
        CMP.L     (A1),D0                       ; equal to the next point?
        BEQ.S     CullPoints.skipPair
        MOVE.L    D0,(A2)+                      ; no: keep it
CullPoints.check:
        CMPA.L    A3,A1
        BLT.S     CullPoints.nextPoint
        BGT.S     CullPoints.done               ; no point remains
        MOVE.L    (A1)+,(A2)+                   ; the last point has no partner: keep it
CullPoints.done:
        MOVE.L    A2,D0
        SUB.L     D5,D0
        LSR.W     #2,D0                         ; number of points that remain
        MOVEA.L   cptCount(A6),A0
        MOVE.W    D0,(A0)
CullPoints.exit:
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutRgn                                                                                    $016EFE
;
; Adds the inversion points of a region to a buffer. It makes the buffer larger if necessary. StdRgn
; uses it when a region is open, and MapRgn uses it to get the points of a region.
;
; PROCEDURE PutRgn(rgn: RgnHandle; bufHandle: Handle; VAR index, size: INTEGER)
;
; In:    16(SP).L  the region
;        12(SP).L  handle of the buffer
;        8(SP).L   address of the index: number of bytes in use, a word
;        4(SP).L   address of the size of the buffer, a word
; Out:   index     the new number of bytes in use
;        size      the new size, if the buffer is larger now
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/PutRgn.m.a:19-99
;---------------------------------------------------------------------------------------------------
PutRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   prgBuf(A6),A4                 ; A4 = buffer
        MOVEA.L   prgRgn(A6),A3                 ; A3 = region
        MOVEA.L   prgIndex(A6),A2               ; A2 = address of the index
        ; The points need not more than 2 times the size of the region.
        MOVEA.L   (A3),A0
        MOVE.W    (A0),D7                       ; rgnSize
        ADD.W     D7,D7
        ADD.W     (A2),D7                       ; plus the bytes in use
        MOVEA.L   prgSize(A6),A1                ; address of the size
        ; A fault: BLE compares signed words. If the necessary size is $8000 or more, it looks
        ;          negative, and the routine does not make the buffer larger. It then writes the
        ;          points over the memory after the buffer. A region of 16384 bytes is sufficient
        ;          for this.
        CMP.W     (A1),D7
        BLE.S     PutRgn.spaceOk                ; there is space
        ADDI.W    #$100,D7                      ; 256 bytes more than necessary
        MOVE.W    D7,(A1)                       ; new size
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A3),A0                       ; SetHSize can move the region
        MOVEA.L   prgIndex(A6),A2
PutRgn.spaceOk:
        MOVEA.L   (A4),A1
        ADDA.W    (A2),A1                       ; address for the first new point
        CMPI.W    #rgnData,(A0)                 ; rgnSize
        BNE.S     PutRgn.notRect                ; not a rectangle
        ; A rectangle: write its 4 corners.
        ADDQ.W    #rgnBBox,A0
        MOVE.L    (A0),(A1)+                    ; top, left
        MOVE.W    (A0)+,(A1)+                   ; top
        MOVE.W    (A0)+,D0                      ; left
        MOVE.L    (A0),D1                       ; bottom and right
        MOVE.W    D1,(A1)+                      ; right
        MOVE.W    (A0),(A1)+                    ; bottom
        MOVE.W    D0,(A1)+                      ; left
        MOVE.L    D1,(A1)+                      ; bottom, right
        BRA.S     PutRgn.done
        ; Not a rectangle: put the v of the row in front of each h.
PutRgn.notRect:
        LEA       rgnData(A0),A0
PutRgn.nextRow:
        MOVE.L    (A0)+,D7                      ; v and the first h
PutRgn.nextPair:
        MOVE.L    D7,(A1)+                      ; left point
        MOVE.W    (A0)+,D7                      ; right h
        MOVE.L    D7,(A1)+                      ; right point
        MOVE.W    (A0)+,D7                      ; left h of the next pair
        CMPI.W    #$7FFF,D7                     ; end mark of the row
        BNE.S     PutRgn.nextPair
        CMPI.W    #$7FFF,(A0)                   ; end mark of the region
        BNE.S     PutRgn.nextRow
PutRgn.done:
        SUBA.L    (A4),A1                       ; number of bytes in use
        MOVE.W    A1,(A2)
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$10,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PackRgn                                                                                   $016F80
;
; Makes a region from a sorted list of inversion points. It calculates the bounds and writes the
; points in the short form of a region: each v only one time, with all its h values after it.
;
; PROCEDURE PackRgn(srcHandle: Handle; nPoints: INTEGER; dstRgn: RgnHandle)
;
; In:    10(SP).L  handle of the points
;        8(SP).W   number of points
;        4(SP).L   the region that gets the result
; Out:   none. If memory is full, SetHSize stops with system error 25.
; Uses:  A0
; Apple: QuickDraw/Classic/PackRgn.m.a:17-167
;---------------------------------------------------------------------------------------------------
PackRgn:
        LINK.W    A6,#-packBounds
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVEA.L   packPoints(A6),A4             ; A4 = points
        MOVEA.L   packDstRgn(A6),A3             ; A3 = region
        MOVE.W    packCount(A6),D6              ; number of points
        MOVEA.L   (A3),A1
        MOVE.W    (A1),D5                       ; D5 = rgnSize, the size of the block
        MOVEA.L   (A4),A0
        MOVEQ     #rgnData,D7                   ; D7 = size of a rectangular region
        CLR.L     -packBounds(A6)               ; the bounds are empty
        CLR.L     botRight-packBounds(A6)
        CMPI.W    #4,D6
        BGT.S     PackRgn.notRect               ; more than 4 points: not a rectangle
        BLT.S     PackRgn.store                 ; less than 4 points: an empty region
        ; 4 points are a rectangle. The first point is top left, the last point is bottom right.
        MOVE.L    (A0),-packBounds(A6)
        MOVE.L    $C(A0),botRight-packBounds(A6) ; fourth point
        BRA.S     PackRgn.store
        ; Find the bounds. Top is the v of the first point, bottom is the v of the last point. For
        ; left and right, look at all points.
PackRgn.notRect:
        MOVE.W    (A0),-packBounds(A6)
        MOVE.W    h(A0),D1                      ; D1 = smallest h
        MOVE.W    D1,D2                         ; D2 = largest h
        MOVE.W    D6,D3
PackRgn.nextBound:
        SUBQ.W    #1,D3
        BLT.S     PackRgn.boundsDone            ; all points are done
        MOVE.L    (A0)+,D0
        CMP.W     D1,D0
        BGE.S     PackRgn.notLeft
        MOVE.W    D0,D1                         ; new smallest h
        BRA.S     PackRgn.nextBound
PackRgn.notLeft:
        CMP.W     D2,D0
        BLE.S     PackRgn.nextBound
        MOVE.W    D0,D2                         ; new largest h
        BRA.S     PackRgn.nextBound
PackRgn.boundsDone:
        MOVE.W    D1,left-packBounds(A6)
        MOVE.W    D2,right-packBounds(A6)
        MOVE.W    v-4(A0),bottom-packBounds(A6) ; the last point
        ; Make the block large enough for the worst case, where each v has only 2 points: 12 + 4 *
        ; points.
        MOVEQ     #3,D5
        ADD.W     D6,D5                         ; number of points + 3
        LSL.W     #2,D5
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A4),A0                       ; points
        MOVEA.L   (A3),A1                       ; region
        ADDA.W    D7,A1                         ; first byte of the data
        SUBQ.W    #1,D6
        MOVE.W    (A0)+,D0                      ; first v
        MOVE.W    #$7FFF,D1                     ; end mark
        BRA.S     PackRgn.newRow
        ; Write the v only if it is different from the v of the last point.
PackRgn.nextPoint:
        CMP.W     (A0)+,D0
        BEQ.S     PackRgn.sameRow               ; the same v
        MOVE.W    D1,(A1)+                      ; end mark of the row
        MOVE.W    -2(A0),D0                     ; new v
PackRgn.newRow:
        MOVE.W    D0,(A1)+
PackRgn.sameRow:
        MOVE.W    (A0)+,(A1)+                   ; h
        DBF       D6,PackRgn.nextPoint
        MOVE.W    D1,(A1)+                      ; end mark of the row
        MOVE.W    D1,(A1)+                      ; end mark of the region
        MOVEA.L   (A3),A0
        SUBA.L    A0,A1
        MOVE.W    A1,D7                         ; D7 = rgnSize
        ; Write the size and the bounds, and give the memory that is not necessary back.
PackRgn.store:
        MOVEA.L   (A3),A0
        MOVE.W    D7,(A0)+                      ; rgnSize
        MOVE.L    -packBounds(A6),(A0)+         ; rgnBBox
        MOVE.L    botRight-packBounds(A6),(A0)+
        CMP.W     D7,D5                         ; the block has this size
        BEQ.S     PackRgn.exit
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
PackRgn.exit:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdBits                                                                                   $017048
;
; The standard routine for CopyBits with the current port as the destination. It records the bits in
; the open picture and draws them with StretchBits.
;
; The picture gets only the part of the source that is in srcRect, in full bytes. If a row has 8
; bytes or more, PackBits makes it smaller first.
;
; There is a fault: a row of more than 128 bytes does not come back correct from the picture. The
; count of PackBits has 1 byte. If the packed row is longer than 256 bytes, it writes after the end
; of the buffer on the stack. A system patch corrects this (AllB&WQDPatch.a:1217-1410).
;
; PROCEDURE StdBits(srcBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; maskRgn: RgnHandle)
;
; In:    18(SP).L  address of srcBits
;        14(SP).L  address of srcRect
;        10(SP).L  address of dstRect
;        8(SP).W   mode
;        4(SP).L   maskRgn, or NIL
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Bitmaps.m.a:36-203
;---------------------------------------------------------------------------------------------------
StdBits:
        LINK.W    A6,#-sbDstPtr
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.W     StdBits.draw                  ; no picture to record
        MOVEQ     #8,D6                         ; size of a Rect, also the smallest row for PackBits
        ; Make a BitMap for the part of the source in srcRect. A3 = address of its first byte, D4 =
        ; rowBytes of the source.
        MOVEA.L   stbSrcBits(A6),A0
        LEA       -sbBits(A6),A1
        MOVEA.L   (A0),A3                       ; baseAddr
        MOVE.W    rowBytes(A0),D4
        MOVE.L    bounds(A0),bounds(A1)
        MOVE.L    bounds+botRight(A0),bounds+botRight(A1)
        MOVEA.L   stbSrcRect(A6),A0
        MOVE.W    (A0),D0                       ; top
        SUB.W     bounds+top(A1),D0
        BLE.S     StdBits.topOk                 ; srcRect starts at the top of the source or above
        ADD.W     D0,bounds+top(A1)
        MULU.W    D4,D0                         ; bytes in the rows above srcRect
        ADDA.L    D0,A3
StdBits.topOk:
        MOVE.W    bottom(A0),D0
        CMP.W     bounds+bottom(A1),D0
        BGE.S     StdBits.bottomOk              ; srcRect goes to the bottom of the source or below
        MOVE.W    D0,bounds+bottom(A1)
StdBits.bottomOk:
        MOVE.W    left(A0),D0
        SUB.W     bounds+left(A1),D0
        BLE.S     StdBits.leftOk                ; srcRect starts at the left of the source or before
        LSR.W     #3,D0                         ; full bytes to the left of srcRect
        ADDA.W    D0,A3
        LSL.W     #3,D0                         ; pixels
        ADD.W     D0,bounds+left(A1)
StdBits.leftOk:
        MOVE.W    right(A0),D0
        SUB.W     bounds+left(A1),D0
        ADDQ.W    #7,D0                         ; width of srcRect, up to a full byte
        LSR.W     #3,D0
        LSL.W     #3,D0
        ADD.W     bounds+left(A1),D0
        CMP.W     bounds+right(A1),D0
        BGE.S     StdBits.rightOk               ; srcRect goes to the right side of the source or after it
        MOVE.W    D0,bounds+right(A1)
        ; Calculate the new rowBytes, an even number. A fault: the unsigned shift makes a large
        ; positive number from a negative width, thus BLE does not find it. This occurs if srcRect
        ; is 16 pixels or more to the left of the source, or 16 to 23 pixels or more to the right of
        ; it (the left side first moves to the start of a byte). PackBits then packs a row of 4096 bytes
        ; or more into the buffer of 256 bytes on the stack, and can write over the return address. If
        ; srcRect is fully above or below the source, the number of rows is negative, and DBF counts
        ; more than 32767 rows.
StdBits.rightOk:
        MOVE.W    bounds+right(A1),D5
        SUB.W     bounds+left(A1),D5
        ADDI.W    #$F,D5
        LSR.W     #4,D5                         ; number of words
        BLE.W     StdBits.recorded              ; no width: do not record
        ADD.W     D5,D5
        MOVE.W    D5,rowBytes(A1)
        ; Write the opcode: $90 = bits with rectangles, plus 1 with a mask region, plus 8 with
        ; packed rows.
        MOVE.B    #opBitsRect,-(SP)
        TST.L     stbMaskRgn(A6)
        BEQ.S     StdBits.noMask
        ADDQ.B    #1,(SP)
StdBits.noMask:
        CMP.W     D6,D5                         ; rows of less than 8 bytes?
        BLT.S     StdBits.putOpcode             ; yes: do not pack
        ADDQ.B    #8,(SP)
StdBits.putOpcode:
        JSR       PutPicByte(PC)
        ; Write rowBytes and bounds, the 2 rectangles, the mode and the mask region.
        PEA       rowBytes-sbBits(A6)
        MOVE.W    #$A,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVE.W    stbMode(A6),-(SP)
        JSR       PutPicWord(PC)
        TST.L     stbMaskRgn(A6)
        BEQ.S     StdBits.putRows
        MOVE.L    stbMaskRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the data of the region
StdBits.putRows:
        LEA       -sbBits(A6),A2
        MOVE.W    bounds+bottom(A2),D7
        SUB.W     bounds+top(A2),D7             ; D7 = number of rows
        CMP.W     D6,D5
        BLT.S     StdBits.countPlain            ; rows of less than 8 bytes: do not pack
        BRA.S     StdBits.countPacked
        ; Pack each row and write it, with its packed size in the byte before it.
StdBits.nextPacked:
        MOVE.L    A3,-sbSrcPtr(A6)
        LEA       -sbPackBuf(A6),A0
        MOVE.L    A0,-sbDstPtr(A6)
        PEA       -sbSrcPtr(A6)
        PEA       -sbDstPtr(A6)                 ; PackBits moves this address to the end
        MOVE.W    D5,-(SP)                      ; number of bytes
        JSR       PackBits(PC)
        MOVE.L    -sbDstPtr(A6),D6
        LEA       -sbPackBuf(A6),A0
        SUB.L     A0,D6                         ; packed size
        MOVE.B    D6,-(SP)
        JSR       PutPicByte(PC)
        PEA       -sbPackBuf(A6)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3                         ; next row of the source
StdBits.countPacked:
        DBF       D7,StdBits.nextPacked
        BRA.S     StdBits.recorded
        ; Write each row without a change.
StdBits.nextPlain:
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3                         ; next row of the source
StdBits.countPlain:
        DBF       D7,StdBits.nextPlain
StdBits.recorded:
        MOVEA.L   (A4),A3                       ; A3 = the port again
        ; Draw the bits in the port.
StdBits.draw:
        TST.W     pnVis(A3)
        BLT.S     StdBits.exit                  ; the pen is hidden
        MOVE.L    stbSrcBits(A6),-(SP)
        PEA       portBits(A3)                  ; dstBits
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    stbMode(A6),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    stbMaskRgn(A6),-(SP)
        BNE.S     StdBits.stretch
        MOVE.L    wideOpen(A4),(SP)             ; no mask: a region without limits
StdBits.stretch:
        JSR       StretchBits(PC)
StdBits.exit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP                       ; remove the arguments
        JMP       (A0)
