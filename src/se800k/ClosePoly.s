; ClosePoly.s
; Ends the record of a polygon
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ClosePoly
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
; Apple: QuickDraw/Classic/Polygons.m.a:250-315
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
        BEQ.S     ClosePoly.EMPTY               ; no points: the bounds stay zero
        ; Find the smallest and the largest coordinates: D1 = top, D2 = bottom, D3 = left, D4 =
        ; right.
        MOVE.W    (A0)+,D1                      ; v of the first point
        MOVE.W    D1,D2
        MOVE.W    (A0)+,D3                      ; h of the first point
        MOVE.W    D3,D4
        SUBQ.W    #1,D6
        BRA.S     ClosePoly.RIGHTOK
ClosePoly.NEXTPT:
        MOVE.W    (A0)+,D0                      ; v
        CMP.W     D1,D0
        BGE.S     ClosePoly.TOPOK
        MOVE.W    D0,D1                         ; new top
ClosePoly.TOPOK:
        CMP.W     D2,D0
        BLE.S     ClosePoly.BOTOK
        MOVE.W    D0,D2                         ; new bottom
ClosePoly.BOTOK:
        MOVE.W    (A0)+,D0                      ; h
        CMP.W     D3,D0
        BGE.S     ClosePoly.LEFTOK
        MOVE.W    D0,D3                         ; new left
ClosePoly.LEFTOK:
        CMP.W     D4,D0
        BLE.S     ClosePoly.RIGHTOK
        MOVE.W    D0,D4                         ; new right
ClosePoly.RIGHTOK:
        DBF       D6,ClosePoly.NEXTPT
        MOVEA.L   (A4),A0                       ; the polygon
        LEA       polyBBox(A0),A0
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D3,(A0)+                      ; left
        MOVE.W    D2,(A0)+                      ; bottom
        MOVE.W    D4,(A0)+                      ; right
ClosePoly.EMPTY:
        MOVE.L    A4,-(SP)                      ; set the size of the handle
        MOVE.W    D7,-(SP)                      ; polySize, the bytes that are in use
        JSR       SetHSize(PC)
        JSR       ShowPen(PC)                   ; OpenPoly called HidePen
        MOVEM.L   (SP)+,D3-D7/A4
        RTS
