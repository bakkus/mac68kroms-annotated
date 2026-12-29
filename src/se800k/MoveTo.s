; MoveTo.s
; Moves the pen to a point
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MoveTo
;
; Moves the pen to a point. It does not draw.
;
; PROCEDURE MoveTo(h, v: INTEGER)
;
; In:    6(SP).W  horizontal coordinate
;        4(SP).W  vertical coordinate
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:180-192
;---------------------------------------------------------------------------------------------------
MoveTo:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; A1 = the port
        ; Pascal pushes h first and v last. Thus the 2 words on the stack make a Point.
        MOVE.L    (SP)+,pnLoc(A1)
        JMP       (A0)
