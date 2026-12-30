; EmptyRect.s
; Tells if a rectangle contains no pixels
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EmptyRect
;
; Tells if a rectangle contains no pixels: the bottom is not below the top, or the right side is not
; to the right of the left side.
;
; FUNCTION EmptyRect(r: Rect): BOOLEAN
;
; In:    4(SP).L  address of the rectangle
; Out:   8(SP).B  1 = empty, 0 = not empty
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:377-395
;---------------------------------------------------------------------------------------------------
EmptyRect:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (A0)+,D0                      ; top
        MOVE.W    (A0)+,D1                      ; left
        CMP.W     (A0)+,D0                      ; bottom
        BGE.S     EmptyRect.empty
        CMP.W     (A0)+,D1                      ; right
        BGE.S     EmptyRect.empty
        CLR.B     (SP)
        BRA.S     EmptyRect.DONE
EmptyRect.empty:
        MOVE.B    #1,(SP)
EmptyRect.DONE:
        JMP       (A1)
