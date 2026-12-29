; SetEmptyRgn.s
; Makes a region empty
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetEmptyRgn
;
; Makes a region empty. It puts a rectangle of 4 zeros on the stack and continues in SetRectRgn,
; which returns to the caller.
;
; PROCEDURE SetEmptyRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:391-401
;---------------------------------------------------------------------------------------------------
SetEmptyRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        CLR.L     -(SP)                         ; left and top
        CLR.L     -(SP)                         ; right and bottom
        MOVE.L    A0,-(SP)
        JMP       SetRectRgn(PC)
