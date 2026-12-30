; MapRgn.s
; Changes a region from the coordinates of one rectangle to those of a different rectangle
; $023D2E-$023DE4
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MapRgn                                                                                    $023D2E
;
; Changes a region from the coordinates of one rectangle to those of a different rectangle. If the
; region is not a rectangle, PutRgn makes inversion points from it. The routine maps each point and
; then makes a region from the points again.
;
; PROCEDURE MapRgn(rgn: RgnHandle; fromRect, toRect: Rect)
;
; In:    12(SP).L  the region
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:1091-1180
;---------------------------------------------------------------------------------------------------
MapRgn:
        LINK.W    A6,#-mrgCount
        MOVEM.L   D3/D6-D7/A2-A4,-(SP)
        MOVEA.L   mrgFrom(A6),A0                ; fromRect
        MOVEA.L   mrgTo(A6),A1                  ; toRect
        ; If the 2 rectangles are the same, the region does not change.
        CMPM.L    (A0)+,(A1)+                   ; top and left
        BNE.S     MapRgn.NOTSAME
        CMPM.L    (A0)+,(A1)+                   ; bottom and right
        BEQ.S     MapRgn.JDONE
MapRgn.NOTSAME:
        MOVEA.L   mrgRgn(A6),A4                 ; the region
        MOVEA.L   (A4),A0
        CMPI.W    #rgnData,(A0)                 ; rgnSize
        BNE.S     MapRgn.notRect
        PEA       rgnBBox(A0)                   ; a rectangle: only map the bounds
        MOVE.L    mrgFrom(A6),-(SP)
        MOVE.L    mrgTo(A6),-(SP)
        JSR       ([$11E8.W,ZA0,ZA0.W])         ; _MapRect
MapRgn.JDONE:
        BRA.S     MapRgn.DONE                   ; the exit is too far for the short branch above
        ; Make the inversion points of the region.
MapRgn.notRect:
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #$100,-(SP)                   ; 256 bytes: 64 points
        MOVE.W    (SP),-mrgSize(A6)
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A3                      ; buffer for the points
        CLR.W     -mrgIndex(A6)                 ; the buffer is empty
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        PEA       -mrgIndex(A6)
        PEA       -mrgSize(A6)
        JSR       ([$1A6C.W,ZA0,ZA0.W])         ; trap $AB1B: PutRgn
        MOVE.W    -mrgIndex(A6),D7
        LSR.W     #2,D7                         ; number of points, 4 bytes each
        MOVE.W    D7,D6
        ; Map each point.
        MOVEA.L   (A3),A2                       ; first point
        BRA.S     MapRgn.MORE
MapRgn.LOOP:
        MOVE.L    A2,-(SP)                      ; the next point
        MOVE.L    mrgFrom(A6),-(SP)             ; fromRect
        MOVE.L    mrgTo(A6),-(SP)               ; toRect
        JSR       ([$11E4.W,ZA0,ZA0.W])         ; _MapPt
        ADDQ.L    #4,A2
MapRgn.MORE:
        DBF       D6,MapRgn.LOOP
        ; The map can change the order of the points, and can put different points at the same
        ; position. Thus sort them and remove the pairs of equal points.
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-(SP)
        JSR       ([$1A98.W,ZA0,ZA0.W])         ; trap $AB26: SortPoints
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-mrgCount(A6)
        PEA       -mrgCount(A6)
        JSR       ([$1A18.W,ZA0,ZA0.W])         ; trap $AB06: CullPoints
        MOVE.L    A3,-(SP)
        MOVE.W    -mrgCount(A6),-(SP)
        MOVE.L    A4,-(SP)
        JSR       ([$1A48.W,ZA0,ZA0.W])         ; trap $AB12: PackRgn
        MOVEA.L   A3,A0
        _DisposHandle
MapRgn.DONE:
        MOVEM.L   (SP)+,D3/D6-D7/A2-A4
        UNLK      A6
        RTD       #$C
