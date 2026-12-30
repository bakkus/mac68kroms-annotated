; InsetRgn.s
; Makes a region smaller or larger
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. InsetRgn has a fault.

;---------------------------------------------------------------------------------------------------
; InsetRgn
;
; Makes a region smaller by dh on the left and on the right, and by dv at the top and at the bottom.
; Negative values make it larger.
;
; There is a fault for an empty region. If the 2 numbers are negative, the routine makes the
; rectangle (0, 0, 0, 0) of this region larger. The result has dots around the point (0, 0).
;
; For a region that is not a rectangle, RgnOp can only move the edges on the h axis. Thus the
; routine does one step with dh and interchanges v and h of all points. Then it does the same step
; with dv, which also puts v and h back.
;
; PROCEDURE InsetRgn(rgn: RgnHandle; dh, dv: INTEGER)
;
; In:    8(SP).L  the region
;        6(SP).W  dh
;        4(SP).W  dv
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:498-609
;---------------------------------------------------------------------------------------------------
InsetRgn:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    isgDvDh(A6),D6                ; dv in the high word, dh in the low word
        BEQ.S     InsetRgn.JGOHOME              ; both are zero: no change
        MOVEA.L   isgRgn(A6),A4                 ; the region
        MOVEA.L   (A4),A3
        MOVE.W    (A3)+,D7                      ; rgnSize. A3 = address of rgnBBox
        CMPI.W    #rgnData,D7
        BNE.S     InsetRgn.notRect              ; not a rectangle
        ; A rectangle. If it has no area after InsetRect, make the region empty.
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        JSR       InsetRect(PC)
        MOVE.W    left(A3),D0
        CMP.W     right(A3),D0
        BGE.S     InsetRgn.empty                ; no width
        MOVE.W    (A3),D0                       ; top
        CMP.W     bottom(A3),D0
        BLT.S     InsetRgn.JGOHOME              ; the rectangle is good
InsetRgn.empty:
        CLR.L     (A3)+                         ; rgnBBox = (0,0,0,0)
        CLR.L     (A3)+
InsetRgn.JGOHOME:
        BRA.S     GOHOME_InsetRgn               ; the exit is too far for the short branches above
        ; The buffer for the points has 2 times the size of the region. RgnOp makes it larger if
        ; necessary.
InsetRgn.notRect:
        ADD.W     D7,D7
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D7,-(SP)
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A3                      ; buffer for the points
        BSR.S     HINSET                        ; move the left and right edges, interchange v and h
        SWAP      D6                            ; now dv
        BSR.S     HINSET                        ; move the top and bottom edges, interchange v and h back
        BRA.S     DONE_InsetRgn

;---------------------------------------------------------------------------------------------------
; HINSET
;
; Moves the left and right edges of a region by a distance, and interchanges v and h of the result.
; InsetRgn calls it 2 times.
;
; In:    A3    handle of the buffer for the points
;        A4    the region, also the destination
;        D6.W  distance, positive = smaller
;        D7.W  size of the buffer in bytes, before RgnOp makes it larger
; Out:   the region is changed, with v and h in reverse positions
; Uses:  D0-D2, D5, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:565-598
;---------------------------------------------------------------------------------------------------
HINSET:
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    A4,-(SP)                      ; rgnA
        MOVE.L    A4,-(SP)                      ; rgnB, the same region. The inset operation does not use it.
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)                      ; size of the buffer
        MOVE.W    #8,-(SP)                      ; operation: inset
        MOVE.W    D6,-(SP)                      ; distance
        ST        -(SP)                         ; the buffer can grow
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D5                      ; number of points
        MOVEA.L   (A3),A0
        MOVE.W    D5,D1
        BRA.S     HINSET.SWAP2
HINSET.SWAPLP:
        MOVE.L    (A0),D0
        SWAP      D0                            ; (v, h) becomes (h, v)
        MOVE.L    D0,(A0)+
HINSET.SWAP2:
        DBF       D1,HINSET.SWAPLP              ; the next point
        MOVE.L    (A3),-(SP)                    ; address of the points
        MOVE.W    D5,-(SP)
        JSR       SortPoints(PC)                ; in the order of the new v, then the new h
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; make the region from the points
        RTS

;---------------------------------------------------------------------------------------------------
; DONE_InsetRgn
;
; The end of InsetRgn. It releases the buffer for the points.
;
; Name:  Apple, Regions.m.a:605 (DONE)
; In:    A3  handle of the buffer
;        A6  frame of InsetRgn
; Out:   returns to the caller of InsetRgn
; Uses:  D0, D3-D7, A0, A2-A4, A6. D3-D7, A2-A4 and A6 get the values of the caller of InsetRgn.
; Apple: QuickDraw/Classic/Regions.m.a:605-609
;---------------------------------------------------------------------------------------------------
DONE_InsetRgn:
        MOVEA.L   A3,A0
        _DisposHandle
GOHOME_InsetRgn:
        ; InsetRgn comes here for a rectangle, or if there is no change.
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
