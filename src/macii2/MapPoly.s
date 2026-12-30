; MapPoly.s
; Changes a polygon from the coordinates of one rectangle to those of a different rectangle
; $021538-$021594
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MapPoly                                                                                   $021538
;
; Changes a polygon from the coordinates of one rectangle to those of a different rectangle. It maps
; the bounds and each point. PICITEM1 uses it for a picture in a new size.
;
; PROCEDURE MapPoly(poly: PolyHandle; fromRect, toRect: Rect)
;
; In:    12(SP).L  the polygon
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   the polygon
; Uses:  D0
; Apple: QuickDraw/Polygons.a:369-417
;---------------------------------------------------------------------------------------------------
MapPoly:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   mpoFrom(A6),A2                ; fromRect
        MOVEA.L   mpoTo(A6),A3                  ; toRect
        ; If the 2 rectangles are the same, the polygon does not change.
        MOVE.L    (A2),D0                       ; top and left
        CMP.L     (A3),D0
        BNE.S     MapPoly.NOTSAME
        MOVE.L    botRight(A2),D0               ; bottom and right
        CMP.L     botRight(A3),D0
        BEQ.S     MapPoly.DONE
MapPoly.NOTSAME:
        MOVEA.L   mpoPoly(A6),A4                ; polygon
        MOVEA.L   (A4),A4
        PEA       polyBBox(A4)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect
        MOVEQ     #polyPoints,D0
        MOVE.W    (A4),D7                       ; polySize
        SUB.W     D0,D7
        LSR.W     #2,D7                         ; D7 = number of points
        ADDA.W    D0,A4                         ; A4 = first point
        BRA.S     MapPoly.START
MapPoly.NEXTPT:
        MOVE.L    A4,-(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       ([$11E4.W,ZA0,ZA0.W])         ; _MapPt
        ADDQ.W    #4,A4                         ; next point
MapPoly.START:
        DBF       D7,MapPoly.NEXTPT             ; the next point
MapPoly.DONE:
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        RTD       #$C
