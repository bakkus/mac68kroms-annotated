; GetPen.s
; Gives the location of the pen, in the local coordinates of the port
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPen
;
; Gives the location of the pen, in the local coordinates of the port.
;
; PROCEDURE GetPen(VAR pt: Point)
;
; In:    4(SP).L  address of the result
;        (A5).L   address of the QuickDraw globals
; Out:   the point at that address
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:328-339
;---------------------------------------------------------------------------------------------------
GetPen:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    pnLoc(A0),(A1)
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
