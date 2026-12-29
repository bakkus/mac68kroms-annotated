; RectRgn.s
; Makes a region from a Rect
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RectRgn
;
; Makes a region from a Rect. It puts the 4 coordinates on the stack in place of the address and
; continues in SetRectRgn, which returns to the caller.
;
; PROCEDURE RectRgn(rgn: RgnHandle; r: Rect)
;
; In:    8(SP).L  the region
;        4(SP).L  address of the Rect
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:442-454
;---------------------------------------------------------------------------------------------------
RectRgn:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; address of the Rect
        MOVE.L    (A1)+,-(SP)                   ; top and left
        MOVE.L    (A1)+,-(SP)                   ; bottom and right
        MOVE.L    A0,-(SP)
        JMP       SetRectRgn(PC)
