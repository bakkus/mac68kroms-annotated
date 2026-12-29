; StdLine.s
; The standard routine for lines
;
; This introduction is about the 15 files from StdLine.s to PutLine.s.
;
; These files have the calls for the pen, and they draw lines. They also add lines to an open
; polygon or region. InitCursor.s explains the port and grafProcs.
;
; THE PEN. The port has its location (pnLoc), its size, mode and pattern, and the level pnVis. The
; pen is a rectangle below and to the right of pnLoc. For example, Line(10,0) with a pen of 2 by 2
; changes 2 rows of 12 pixels. DrawLine draws only with the pattern modes, 8 to 15.
;
; HOW A LINE IS DRAWN. Line changes the distance into a point and continues in LineTo. LineTo calls
; the line routine of the port, or StdLine if grafProcs is 0. StdLine records the line in an open
; picture, and calls DoLine. DoLine does this:
;
;     1. If a polygon is open, it adds the new point to the polygon. For the first line, it adds
;        the start too. If no polygon is open but a region is, PutLine adds the line to the region.
;     2. DrawLine draws the line, if pnVis is not negative.
;     3. The pen moves to the new point, also if HidePen is active.
;
; FrPoly calls DoLine directly for the lines of a polygon, and in the SE DrawPoly too.
;
; DRAWLINE has 3 methods:
;
;     FASTLINE   horizontal or vertical, a pen of 1 by 1, black or white, one clip rectangle
;     RgnBlt     all other horizontal and vertical lines: they are rectangles
;     DrawSlab   slanted lines, one row at a time
;
; For a slanted line, DrawLine keeps the left and the right edge as Fixed numbers. After each row,
; it adds the slope to them, which is the horizontal change for one row. DrawSlab draws the row
; between the edges. If a clip region is not a rectangle, SeekRgn makes its mask for each row. A
; black or white pattern needs no mask if the area is one rectangle.
;
; INVERSION POINTS. An open region is a list of points in rgnBuf, each with a vertical and a
; horizontal word. For a pixel, count the points that are not below it and not to its right. If the
; number is odd, the pixel is in the region. Thus a vertical line has no points. PutLine changes a
; slanted line into steps, with 2 points for each step. PutRect, PutOval and PutRgn make the points
; of rectangles, ovals and regions. CloseRgn sorts the list and makes the region from it.
;
; WHERE TO START. Read LineTo, StdLine and DoLine first. Then read PutLine, and then DrawLine. The
; second half of DrawLine starts at DrawLineMask, after the small routine INITONE_DrawLine.

;---------------------------------------------------------------------------------------------------
; StdLine
;
; The standard routine for lines, the low-level routine below LineTo and Line. It draws a line from
; the pen to a new point and moves the pen there. If a picture is open, it first writes the line
; into the picture.
;
; The picture has 4 opcodes for a line. The routine selects the shortest one. It does not write the
; start if the last line stopped there. It writes a small distance in 2 bytes.
;
; PROCEDURE StdLine(newPt: Point)
;
; In:    4(SP).L  the new point: vertical word, then horizontal word
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Lines.m.a:65-139
;---------------------------------------------------------------------------------------------------
StdLine:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        JSR       CheckPic(PC)                  ; A4 = the QuickDraw globals, A3 = the port, GT = write the picture
        BLE.S     StdLine.draw                  ; no picture, or pnVis is less than -1: only draw
        CLR.B     -(SP)                         ; the verb frame: the line uses the size, mode and pattern of the pen
        JSR       PutPicVerb(PC)                ; writes those of them that changed
        ; D7 = the opcode. $20: start and end. Bit 0: no start. Bit 1: the distance in 2 bytes, not
        ; the end point.
        MOVEQ     #$20,D7
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the record of the state that the picture has
        MOVE.L    pnLoc(A3),D0
        CMP.L     picPnLoc(A4),D0               ; does the picture stop at the same location?
        BNE.S     StdLine.checkShort            ; no: the start is necessary
        ADDQ.W    #1,D7
StdLine.checkShort:
        MOVE.W    slnNewPt+h(A6),D6             ; D6 = horizontal distance
        SUB.W     D0,D6
        MOVE.W    D6,D0
        EXT.W     D0                            ; does it fit in a signed byte?
        CMP.W     D6,D0
        BNE.S     StdLine.putOpcode             ; no: write all of the point
        MOVE.W    slnNewPt+v(A6),D5
        SUB.W     pnLoc+v(A3),D5                ; D5 = vertical distance
        MOVE.W    D5,D0
        EXT.W     D0
        CMP.W     D5,D0
        BNE.S     StdLine.putOpcode             ; no: write all of the point
        ADDQ.W    #2,D7
StdLine.putOpcode:
        MOVE.B    D7,-(SP)
        JSR       PutPicByte(PC)
        ROR.W     #1,D7                         ; bit 0 goes to carry
        BCS.S     StdLine.putEnd                ; no start
        MOVE.L    pnLoc(A3),-(SP)
        JSR       PutPicLong(PC)
StdLine.putEnd:
        ROR.W     #1,D7                         ; bit 1 goes to carry
        BCS.S     StdLine.putShort              ; only the distance
        MOVE.L    slnNewPt(A6),-(SP)
        JSR       PutPicLong(PC)
        BRA.S     StdLine.update
StdLine.putShort:
        MOVE.B    D6,-(SP)                      ; horizontal distance first
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)
        JSR       PutPicByte(PC)
StdLine.update:
        MOVEA.L   picSave(A3),A4                ; load it again: the block can move when the picture becomes larger
        MOVEA.L   (A4),A4
        MOVE.L    slnNewPt(A6),picPnLoc(A4)     ; the next line can start here
StdLine.draw:
        MOVE.L    slnNewPt(A6),-(SP)
        JSR       DoLine(PC)
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
