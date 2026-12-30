; StdLine.s
; The standard routine for lines
; $019B98-$019C6E
;
; This introduction is about the 13 files from StdLine.s to PutLine.s.
;
; These files have the calls for the pen and for lines. DrawLine then draws the line. They also add
; lines to an open polygon or region.
;
; THE PEN. The port has its location (pnLoc), its size, mode and pattern, and the level pnVis. The
; pen is a rectangle below and to the right of pnLoc. For example, Line(10,0) with a pen of 2 by 2
; changes 2 rows of 12 pixels. HidePen subtracts 1 from pnVis and ShowPen adds 1. If pnVis is
; negative, DrawLine does not draw.
;
; THE PEN OF A COLOR PORT. portVersion of a color port is negative. In it, 2 fields of the pen are
; different:
;
;     pnPixPat      The field for the pattern has the handle of a PixPat, a pattern that can have
;                   colors. PenPat puts the 8 bytes of a black and white pattern into such a record.
;                   A PenState record has only 8 bytes for the pattern. For a pattern with colors,
;                   GetPenState writes the handle there and sets bit 15 of psMode.
;     pnLocHFrac    The fraction of the horizontal location, for text. MoveTo, MOVE and each line
;                   set it to 1/2.
;
; HOW A LINE IS DRAWN. Line changes the distance into a point and continues in LineTo. LineTo calls
; the line routine of the port, or StdLine if grafProcs is 0. StdLine records the line in an open
; picture. Then STDDEVLOOP calls DoLine through StdDraw_StdLine. If the port is on the screen, and
; there is more than one screen, it does this for each screen that the line touches. Before each
; call, it puts the pen back to the start of the line. DoLine does this:
;
;     1. If a polygon is open, it adds the new point to the polygon. For the first line, it adds the
;        start too. If no polygon is open but a region is, PutLine adds the line to the region.
;     2. DrawLine draws the line.
;     3. The pen moves to the new point, also if HidePen is active.
;
; The line goes into a polygon or a region only one time, because STDDEVLOOP clears polySave and
; rgnSave after the first screen. FrPoly and DrawPoly call DoLine directly for the lines of a
; polygon.
;
; INVERSION POINTS. An open region is a list of points in rgnBuf, each with a vertical and a
; horizontal word. For a pixel, count the points that are not below it and not to its right. If the
; number is odd, the pixel is in the region. Thus a vertical line has no points. PutLine changes a
; slanted line into steps, with 2 points for each step. CloseRgn sorts the list and makes the region
; from it (CloseRgn.s).

;---------------------------------------------------------------------------------------------------
; StdLine                                                                                   $019B98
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
; Apple: QuickDraw/Lines.a:42-124
;---------------------------------------------------------------------------------------------------
StdLine:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        JSR       CheckPic(PC)                  ; A4 = the QuickDraw globals, A3 = the port, GT = write the picture
        BLE.S     StdLine.NOTPIC                ; no picture, or pnVis is less than -1: only draw
        CLR.B     -(SP)                         ; the verb frame: the line uses the size, mode and pattern of the pen
        JSR       PutPicVerb(PC)                ; writes those of them that changed
        ; D7 = the opcode. $20: start and end. Bit 0: no start. Bit 1: the distance in 2 bytes, not
        ; the end point.
        MOVEQ     #$20,D7
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the record of the state that the picture has
        MOVE.L    pnLoc(A3),D0
        CMP.L     picPnLoc(A4),D0               ; does the picture stop at the same location?
        BNE.S     StdLine.NOTFROM               ; no: the start is necessary
        ADDQ.W    #1,D7
StdLine.NOTFROM:
        MOVE.W    slnNewPt+h(A6),D6             ; D6 = horizontal distance
        SUB.W     D0,D6
        MOVE.W    D6,D0
        EXT.W     D0                            ; does it fit in a signed byte?
        CMP.W     D6,D0
        BNE.S     StdLine.PUTOP                 ; no: write all of the point
        MOVE.W    slnNewPt+v(A6),D5
        SUB.W     pnLoc+v(A3),D5                ; D5 = vertical distance
        MOVE.W    D5,D0
        EXT.W     D0
        CMP.W     D5,D0
        BNE.S     StdLine.PUTOP                 ; no: write all of the point
        ADDQ.W    #2,D7
StdLine.PUTOP:
        MOVE.W    D7,-(SP)
        JSR       PUTPICOP(PC)
        ROR.W     #1,D7                         ; bit 0 goes to carry
        BCS.S     StdLine.STARTOK               ; no start
        MOVE.L    pnLoc(A3),-(SP)
        JSR       PutPicLong(PC)
StdLine.STARTOK:
        ROR.W     #1,D7                         ; bit 1 goes to carry
        BCS.S     StdLine.DHDV                  ; only the distance
        MOVE.L    slnNewPt(A6),-(SP)
        JSR       PutPicLong(PC)
        BRA.S     StdLine.update
StdLine.DHDV:
        MOVE.B    D6,-(SP)                      ; horizontal distance first
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)
        JSR       PutPicByte(PC)
StdLine.update:
        MOVEA.L   picSave(A3),A4                ; load it again: the block can move when the picture becomes larger
        MOVEA.L   (A4),A4
        MOVE.L    slnNewPt(A6),picPnLoc(A4)     ; the next line can start here
        ; STDDEVLOOP calls GetRect_StdLine to find the screens that the line touches, and draws the
        ; line on each of them.
StdLine.NOTPIC:
        PEA       StdDraw_StdLine(PC)
        PEA       GetRect_StdLine(PC)
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        RTD       #4

;---------------------------------------------------------------------------------------------------
; GetRect_StdLine                                                                           $019C30
;
; Gives the rectangle of a line for STDDEVLOOP: from the pen to the new point. The size of the pen
; makes it larger on the right and at the bottom.
;
; Name:  Apple, Lines.a:134 (GetRect)
; In:    4(SP).L  the address for the rectangle
;        A3.L  the port
;        A6    the stack frame of StdLine
; Out:   the rectangle, in local coordinates. The routine removes the argument
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Lines.a:134-154
;---------------------------------------------------------------------------------------------------
GetRect_StdLine:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVEA.L   (SP)+,A1                      ; A1 = the rectangle
        MOVE.L    slnNewPt(A6),D0               ; one end
        MOVE.L    pnLoc(A3),D1                  ; the other end
        CMP.W     D0,D1                         ; the low words are the horizontal coordinates
        BGT.S     GetRect_StdLine.sortedH       ; D1 is more to the right
        EXG       D0,D1
GetRect_StdLine.sortedH:
        MOVE.W    D0,left(A1)
        ADD.W     pnSize+h(A3),D1
        MOVE.W    D1,right(A1)
        SWAP      D0                            ; now the vertical coordinates
        SWAP      D1
        CMP.W     D0,D1
        BGT.S     GetRect_StdLine.sortedV
        EXG       D0,D1
GetRect_StdLine.sortedV:
        MOVE.W    D0,top(A1)
        ADD.W     pnSize+v(A3),D1
        MOVE.W    D1,bottom(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdDraw_StdLine                                                                           $019C64
;
; Draws a line on the current device, for STDDEVLOOP. DoLine also moves the pen.
;
; Name:  Apple, Lines.a:163 (StdDraw)
; In:    A6    the stack frame of StdLine
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Lines.a:163-165
;---------------------------------------------------------------------------------------------------
StdDraw_StdLine:
        MOVE.L    slnNewPt(A6),-(SP)            ; the new point, the argument of DoLine
        JSR       DoLine(PC)
        RTS
