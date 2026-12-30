; FrameRoundRect.s
; The calls that draw round rectangles
;
; This introduction is about the 11 files from FrameRoundRect.s to PtToAngle.s.
;
; These files draw all shapes that have curves, and calculate with angles. Programs call them
; through traps such as PaintOval. Each of these calls sets a verb and goes to the grafProcs of the
; port. The standard routines are StdOval and StdArc here, and StdRRect.
;
; ONE ROUTINE FOR ALL SHAPES. The 3 standard routines call DrawArc. An oval is a round rectangle
; with corners as large as the rectangle. An oval or a round rectangle is also an arc of 360
; degrees. An argument tells DrawArc to draw only an outline, as thick as the pen. If a region is
; open, the verb frame also adds the outline to it (PutOval). The introduction of StdPoly.s
; tells what the points are that PutOval writes. An arc does not go into a region.
;
; THE EDGE OF AN OVAL. InitOval prepares a state record for the top row. BumpOval then gives the
; left and right edges of one row after the other, without a multiplication. The rule for a row is
;
;     x * x * (height / width)^2 = r * r - y * y
;
; Here x and y are the distances from the center. The unit is 1/2 pixel, thus r is the height.
; BumpOval moves the 2 edges by 1/2 pixel until the left part of the rule fits the right part. The
; squares 0, 1, 4 and 9 have the differences 1, 3 and 5. Thus it only adds or subtracts the next
; difference. The squares and differences in the record have the factor (height / width)^2.
;
; The record of an oval:
;
;     $00  OVALTOP         the first row
;     $02  OVALBOT         the row after the last one
;     $04  OVALY           y
;     $06  RSQYSQ          r * r - y * y, a long
;     $0A  SQUARE          x * x * (height / width)^2, 64 bits with 32 for the fraction
;     $12  ODDNUM          the next difference, 64 bits
;     $1A  ODDBUMP         the change of ODDNUM for each step, 64 bits
;     $22  LEFTMOSTEDGE    the left edge, Fixed
;     $26  RIGHTMOSTEDGE   the right edge, Fixed
;     $2A  ONEHALF         1/2, Fixed
;
; Each row starts from the row before it. Thus the callers start at the top of the oval, also if
; they do not draw there. On the straight sides of a round rectangle they do not call BumpOval.
;
; HOW DRAWARC WORKS.
;
;     1. It stops if no part of the rectangle is in the bounds of the bitmap, clipRgn and visRgn. It
;        uses fast loops without a mask if the pattern is black or white, clipRgn is a rectangle,
;        and the necessary part of visRgn is a rectangle.
;     2. For an arc, it finds line1 and line2, which go from the center to the ends of the arc. It
;        calculates their slopes, and where they cross the top of the rectangle.
;     3. It prepares the record of the oval. For an outline, it prepares a second one for the hole.
;     4. For each row, it moves the edges and gets the mask of the clip regions (SeekRgn). Then it
;        draws the parts of the row with DrawSlab. A row has 3 parts at most.
;
; At the center, an arc goes from the top part into the bottom part. There, line1 and line2 change
; their functions.
;
; ANGLES. 0 degrees is up, and a positive arc goes clockwise. The angles are relative to the
; rectangle: 45 degrees is always the direction of its top right corner. A slope is the horizontal
; movement for each row down, thus -tan(angle). SlopeFromAngle has a table for equal sides, and
; DrawArc multiplies the slope by width / height. AngleFromSlope has no table. It tries 0, 1, 2
; degrees and more with the code of SlopeFromAngle. PtToAngle gives an angle that PaintArc can use.
;
; WHERE TO START. Read StdOval, InitOval and BumpOval, and then DrawArc. The loop of DrawArc for the
; rows starts at NEXTROW_DrawArc. SARC_DrawArc and HOVAL_DrawArc are parts of this loop.

;---------------------------------------------------------------------------------------------------
; FrameRoundRect
;
; Draws the outline of a round rectangle with the pen. Trap $A8B0.
;
; In:    4(SP).W  height of the corner ovals
;        6(SP).W  width of the corner ovals
;        8(SP).L  address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:91-100
;---------------------------------------------------------------------------------------------------
FrameRoundRect:
        MOVEQ     #frame,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; PaintRoundRect
;
; Fills a round rectangle with the pattern and the mode of the pen. Trap $A8B1.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:107-109
;---------------------------------------------------------------------------------------------------
PaintRoundRect:
        MOVEQ     #paint,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; EraseRoundRect
;
; Fills a round rectangle with the background pattern. Trap $A8B2.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:116-118
;---------------------------------------------------------------------------------------------------
EraseRoundRect:
        MOVEQ     #erase,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; InvertRoundRect
;
; Inverts all pixels in a round rectangle. Trap $A8B3.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:125-127
;---------------------------------------------------------------------------------------------------
InvertRoundRect:
        MOVEQ     #invert,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; FillRoundRect
;
; Fills a round rectangle with a pattern that the caller gives. Trap $A8B4. The pattern goes into
; the port, because the standard routines have no parameter for it. Then the code goes on into
; CallRRect.
;
; In:    4(SP).L  address of the pattern
;        8(SP).W  height of the corner ovals
;        $A(SP).W width of the corner ovals
;        $C(SP).L address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:134-144
;---------------------------------------------------------------------------------------------------
FillRoundRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        ; Apple's source has a short branch to CallRRect here. The 68000 has no short branch to the
        ; next instruction. The ROM has a NOP.
        NOP

;---------------------------------------------------------------------------------------------------
; CallRRect
;
; Calls the round rectangle routine of the current port. It puts the verb below the other
; parameters, which makes the stack correct for rRectProc(verb, r, ovalWidth, ovalHeight), and
; jumps. A port without grafProcs gets the standard routine. Its address comes from the trap table,
; thus a program that replaces the trap StdRRect changes the round rectangles of these ports.
;
; In:    D0.B     the verb
;        4(SP).L  the width and the height of the oval
;        8(SP).L  the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, RRects.m.a:168
; Apple: QuickDraw/Classic/RRects.m.a:168-183
;---------------------------------------------------------------------------------------------------
CallRRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D1                      ; the 2 oval sizes
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdRRect,A0                  ; StdRRect in the trap table
        BEQ.S     CallRRect.USESTD              ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
CallRRect.USESTD:
        JMP       (A0)                          ; it returns to the caller of the trap
