; OffsetPoly.s
; Moves a polygon by a distance
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OffsetPoly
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
