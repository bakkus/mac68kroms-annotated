; EqualRect.s
; Tells if 2 rectangles have the same 4 coordinates
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EqualRect
;
; Tells if 2 rectangles have the same 4 coordinates. Two empty rectangles with different coordinates
; are not equal.
;
; FUNCTION EqualRect(rect1, rect2: Rect): BOOLEAN
;
; In:    8(SP).L  address of rect1
;        4(SP).L  address of rect2
; Out:   12(SP).B  1 = equal, 0 = different
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:355-373
;---------------------------------------------------------------------------------------------------
EqualRect:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        CMPM.L    (A0)+,(A1)+                   ; top and left
        BNE.S     EqualRect.different
        CMPM.L    (A0)+,(A1)+                   ; bottom and right
        BNE.S     EqualRect.different
        MOVE.B    #1,(SP)
        BRA.S     EqualRect.exit
EqualRect.different:
        CLR.B     (SP)
EqualRect.exit:
        MOVE.L    D0,-(SP)                      ; put the return address back
        RTS
