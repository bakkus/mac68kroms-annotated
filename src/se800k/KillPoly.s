; KillPoly.s
; Releases the memory of a polygon
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; KillPoly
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
