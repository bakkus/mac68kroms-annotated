; SetPt.s
; Makes a point from 2 coordinates
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetPt
;
; Makes a point from 2 coordinates. The 2 arguments on the stack already have the form of a Point.
; Thus one MOVE is sufficient.
;
; In:    4(SP).W  the vertical coordinate
;        6(SP).W  the horizontal coordinate
;        8(SP).L  the address of the point
; Out:   the point. The routine removes the arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:556-565
;
;---------------------------------------------------------------------------------------------------
SetPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)
        JMP       (A0)
