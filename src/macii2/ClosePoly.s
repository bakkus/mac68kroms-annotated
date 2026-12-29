; ClosePoly.s
; Ends the record of a polygon
; $0214A4-$021514
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ClosePoly                                                                                 $0214A4
;
; Ends the record of a polygon. It calculates the bounds from the points, gives the memory that is
; not used back and calls ShowPen. The routine does not look if a polygon is open.
;
; PROCEDURE ClosePoly
;
; In:    (A5).L   address of the QuickDraw globals
;        thePoly  the open polygon
; Out:   polySave of the port = 0. thePoly does not change.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Polygons.a:266-331
;---------------------------------------------------------------------------------------------------
ClosePoly:
        MOVEM.L   D3-D7/A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A0                       ; thePort
        CLR.L     polySave(A0)                  ; no polygon is open now
        MOVEA.L   thePoly(A4),A4                ; A4 = the polygon
        MOVEA.L   (A4),A0
        MOVE.W    (A0)+,D7                      ; polySize
        CLR.L     (A0)+                         ; polyBBox, all zero
        CLR.L     (A0)+
        MOVE.W    D7,D6
        SUBI.W    #polyPoints,D6
        LSR.W     #2,D6                         ; D6 = number of points
        BEQ.S     ClosePoly.trim                ; no points: the bounds stay zero
        ; Find the smallest and the largest coordinates: D1 = top, D2 = bottom, D3 = left, D4 =
        ; right.
        MOVE.W    (A0)+,D1                      ; v of the first point
        MOVE.W    D1,D2
        MOVE.W    (A0)+,D3                      ; h of the first point
        MOVE.W    D3,D4
        SUBQ.W    #1,D6
        BRA.S     ClosePoly.RIGHTOK
ClosePoly.nextPoint:
        MOVE.W    (A0)+,D0                      ; v
        CMP.W     D1,D0
        BGE.S     ClosePoly.notAbove
        MOVE.W    D0,D1                         ; new top
ClosePoly.notAbove:
        CMP.W     D2,D0
        BLE.S     ClosePoly.notBelow
        MOVE.W    D0,D2                         ; new bottom
ClosePoly.notBelow:
        MOVE.W    (A0)+,D0                      ; h
        CMP.W     D3,D0
        BGE.S     ClosePoly.notLeft
        MOVE.W    D0,D3                         ; new left
ClosePoly.notLeft:
        CMP.W     D4,D0
        BLE.S     ClosePoly.RIGHTOK
        MOVE.W    D0,D4                         ; new right
ClosePoly.RIGHTOK:
        DBF       D6,ClosePoly.nextPoint
        MOVEA.L   (A4),A0                       ; the polygon
        LEA       polyBBox(A0),A0
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D3,(A0)+                      ; left
        MOVE.W    D2,(A0)+                      ; bottom
        MOVE.W    D4,(A0)+                      ; right
ClosePoly.trim:
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)                      ; polySize, the bytes that are in use
        JSR       SetHSize(PC)
        JSR       ([$105C.W,ZA0,ZA0.W])         ; _ShowPen
        MOVEM.L   (SP)+,D3-D7/A4
        RTS
