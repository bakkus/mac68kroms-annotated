; UnionRect.s
; Calculates the smallest rectangle that contains 2 rectangles or 2 points
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; UnionRect
;
; Calculates the smallest rectangle that contains 2 rectangles.
;
; The routine does not examine if a rectangle is empty. Thus an empty rectangle of 4 zeros adds the
; point 0,0 to the result.
;
; PROCEDURE UnionRect(src1, src2: Rect; VAR dstRect: Rect)
;
; In:    12(SP).L  address of src1
;        8(SP).L  address of src2
;        4(SP).L  address of the result. It can be the same as src1 or src2
; Out:   the result
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:527-560
;---------------------------------------------------------------------------------------------------
UnionRect:
        MOVEA.L   $C(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.W    (A0)+,D0                      ; the smaller top
        CMP.W     (A1)+,D0
        BLE.S     UnionRect.topDone
        MOVE.W    -2(A1),D0
UnionRect.topDone:
        SWAP      D0                            ; top in the high word
        MOVE.W    (A0)+,D0                      ; the smaller left side
        CMP.W     (A1)+,D0
        BLE.S     UnionRect.leftDone
        MOVE.W    -2(A1),D0
UnionRect.leftDone:
        MOVE.W    (A0)+,D1                      ; the larger bottom
        CMP.W     (A1)+,D1
        BGE.S     UnionRect.bottomDone
        MOVE.W    -2(A1),D1
UnionRect.bottomDone:
        SWAP      D1
        MOVE.W    (A0)+,D1                      ; the larger right side
        CMP.W     (A1)+,D1
        BGE.S     UnionRect.rightDone
        MOVE.W    -2(A1),D1
UnionRect.rightDone:
        MOVEA.L   4(SP),A0                      ; write the result at the end: it can be one of the sources
        MOVE.L    D0,(A0)+
        MOVE.L    D1,(A0)+
        BRA.S     RectExit12                    ; remove the arguments and return

;---------------------------------------------------------------------------------------------------
; Pt2Rect
;
; Calculates the smallest rectangle that has 2 points as opposite corners.
;
; PROCEDURE Pt2Rect(pt1, pt2: Point; VAR dstRect: Rect)
;
; In:    12(SP).L  pt1
;        8(SP).L  pt2
;        4(SP).L  address of the rectangle
; Out:   the rectangle
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Rects.m.a:565-586
;---------------------------------------------------------------------------------------------------
Pt2Rect:
        MOVEA.L   4(SP),A0
        MOVE.W    12+h(SP),D0
        MOVE.W    8+h(SP),D1
        CMP.W     D0,D1
        BGE.S     Pt2Rect.HOK
        EXG       D0,D1
Pt2Rect.HOK:
        MOVE.W    D0,left(A0)                   ; the horizontal coordinates are in order
        MOVE.W    D1,right(A0)
        MOVE.W    12+v(SP),D0
        MOVE.W    8+v(SP),D1
        CMP.W     D0,D1
        BGE.S     Pt2Rect.vertSorted
        EXG       D0,D1
Pt2Rect.vertSorted:
        MOVE.W    D0,top(A0)
        MOVE.W    D1,bottom(A0)
RectExit12:
        MOVEA.L   (SP)+,A0                      ; UnionRect also ends here
        ADDA.W    #12,SP                        ; remove the arguments
        JMP       (A0)
