; EmptyRgn.s
; Tells if a region is empty
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EmptyRgn
;
; Tells if a region is empty. It puts the address of the bounds in place of the region and continues
; in EmptyRect, which returns to the caller.
;
; FUNCTION EmptyRgn(rgn: RgnHandle): BOOLEAN
;
; In:    4(SP).L  the region
; Out:   8(SP).B  TRUE if the bounds have no area
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:613-624
;---------------------------------------------------------------------------------------------------
EmptyRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; region
        MOVEA.L   (A1),A1
        PEA       rgnBBox(A1)
        MOVE.L    A0,-(SP)
        JMP       EmptyRect(PC)
