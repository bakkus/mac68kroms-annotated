; SetRect.s
; Makes a rectangle from its 4 sides
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetRect
;
; Makes a rectangle from its 4 sides.
;
; PROCEDURE SetRect(VAR r: Rect; left, top, right, bottom: INTEGER)
;
; In:    12(SP).L  address of the rectangle
;        10(SP).W  left
;        8(SP).W  top
;        6(SP).W  right
;        4(SP).W  bottom
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:339-351
;---------------------------------------------------------------------------------------------------
SetRect:
        MOVEA.L   (SP)+,A0
        ; Pascal pushes left before top and right before bottom. Thus each pair on the stack has the
        ; same order as in a Rect.
        MOVE.L    (SP)+,D1                      ; bottom and right
        MOVE.L    (SP)+,D0                      ; top and left
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)+
        MOVE.L    D1,(A1)+
        JMP       (A0)
