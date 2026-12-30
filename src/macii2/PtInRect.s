; PtInRect.s
; Tells if a point is in a rectangle
; $01D672-$01D6A0
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PtInRect                                                                                  $01D672
;
; Tells if a point is in a rectangle. A point on the top or left side is in it. A point on the
; bottom or right side is not.
;
; FUNCTION PtInRect(pt: Point; r: Rect): BOOLEAN
;
; In:    8(SP).L  the point
;        4(SP).L  address of the rectangle
; Out:   12(SP).B  1 = in the rectangle, 0 = not
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Rects.m.a:590-618
;---------------------------------------------------------------------------------------------------
PtInRect:
        LINK.W    A6,#0
        MOVEA.L   pirRect(A6),A0
        MOVE.W    pirPoint+h(A6),D0
        MOVE.W    pirPoint+v(A6),D1
        CLR.B     pirResult(A6)                 ; not in the rectangle
        CMP.W     (A0)+,D1                      ; top
        BLT.S     PtInRect.FALSE                ; above it
        CMP.W     (A0)+,D0                      ; left
        BLT.S     PtInRect.FALSE                ; to the left of it
        CMP.W     (A0)+,D1                      ; bottom
        BGE.S     PtInRect.FALSE                ; on the bottom side or below it
        CMP.W     (A0)+,D0                      ; right
        BGE.S     PtInRect.FALSE                ; on the right side or to the right of it
        ADDQ.B    #1,pirResult(A6)
PtInRect.FALSE:
        UNLK      A6                            ; the end, also if TRUE
        RTD       #8
