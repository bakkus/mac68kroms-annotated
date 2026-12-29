; OffsetRect.s
; Moves a rectangle
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OffsetRect
;
; Moves a rectangle. Its size does not change.
;
; PROCEDURE OffsetRect(VAR r: Rect; dh, dv: INTEGER)
;
; In:    8(SP).L  address of the rectangle
;        6(SP).W  horizontal distance
;        4(SP).W  vertical distance
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:399-412
;---------------------------------------------------------------------------------------------------
OffsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; vertical
        MOVE.W    (SP)+,D0                      ; horizontal
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+                      ; top
        ADD.W     D0,(A1)+                      ; left
        ADD.W     D1,(A1)+                      ; bottom
        ADD.W     D0,(A1)+                      ; right
        JMP       (A0)
