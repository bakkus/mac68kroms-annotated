; FrPoly.s
; Draws the lines of a polygon with the pen
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrPoly
;
; Draws the lines of a polygon with the pen: MoveTo to the first point, then DoLine to each
; subsequent point. It does not draw a line from the last point back to the first.
;
; PROCEDURE FrPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   The pen is at the last point. A polygon with no points does not move it.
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
