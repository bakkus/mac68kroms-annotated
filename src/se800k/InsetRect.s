; InsetRect.s
; Moves each side of a rectangle to its center
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InsetRect
;
; Moves each side of a rectangle to its center. A negative distance makes the rectangle larger.
;
; The routine does not examine the result. If the distance is more than half of the size, the sides
; go past each other. Apple's source has the same instructions.
;
; PROCEDURE InsetRect(VAR r: Rect; dh, dv: INTEGER)
;
; In:    8(SP).L  address of the rectangle
;        6(SP).W  horizontal distance
;        4(SP).W  vertical distance
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:415-429
;---------------------------------------------------------------------------------------------------
InsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; vertical
        MOVE.W    (SP)+,D0                      ; horizontal
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+                      ; top
        ADD.W     D0,(A1)+                      ; left
        SUB.W     D1,(A1)+                      ; bottom
        SUB.W     D0,(A1)+                      ; right
        JMP       (A0)
