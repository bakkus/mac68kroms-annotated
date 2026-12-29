; Line.s
; Draws a line from the pen
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; Line
;
; Draws a line from the pen. The arguments give the distance to its end. The routine changes the
; distance on the stack into a point, and continues as LineTo.
;
; PROCEDURE Line(dh, dv: INTEGER)
;
; In:    6(SP).W  horizontal distance
;        4(SP).W  vertical distance
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Lines.m.a:161-176
;---------------------------------------------------------------------------------------------------
Line:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    pnLoc+h(A0),D0
        ADD.W     D0,6(SP)
        MOVE.W    pnLoc+v(A0),D0
        ADD.W     D0,4(SP)
        JMP       LineTo(PC)
