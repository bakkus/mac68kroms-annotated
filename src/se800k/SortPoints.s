; SortPoints.s
; Sorts a list of points by v, and by h for equal v
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SortPoints
;
; Sorts a list of points by v, and by h for equal v. It is a quicksort that does not call itself: it
; keeps the parts that it must sort later on the stack. Each part uses 8 bytes of the stack. The
; first part is the full list, also if it has only 1 point. All other parts have 2 points or more.
; Thus, for a list of 2 points or more, the size of the list is the limit for this stack space.
;
; PROCEDURE SortPoints(ptBuf: Ptr; ptCount: INTEGER)
;
; In:    6(SP).L  address of the points
;        4(SP).W  number of points
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/SortPoints.m.a:23-136
;---------------------------------------------------------------------------------------------------
SortPoints:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   sptBuf(A6),A3                 ; first point
        MOVE.W    A3,D3
        ANDI.W    #3,D3                         ; D3 = the 2 low bits of the address
        MOVEQ     #0,D0
        MOVE.W    sptCount(A6),D0               ; number of points
        BLE.S     SortPoints.GOHOME             ; no points
        LSL.L     #2,D0                         ; number of bytes
        MOVEA.L   A3,A4
        ADDA.L    D0,A4
        SUBQ.W    #4,A4                         ; last point
        MOVE.L    SP,D4                         ; D4 marks the end of the parts on the stack
        MOVEM.L   A3-A4,-(SP)                   ; the first part is the full list
SortPoints.POPNXT:
        MOVEM.L   (SP)+,A3-A4                   ; A3 = first point, A4 = last point of a part
SortPoints.split:
        MOVEA.L   A3,A1
        MOVEA.L   A4,A2
        ; Get the point in the middle. ROXR brings back the bit that the addition moves out of the
        ; long. The points are 4 bytes apart, but not necessarily at a multiple of 4, thus the
        ; routine puts the low bits from D3 back.
        MOVE.L    A3,D0
        ADD.L     A4,D0
        ROXR.L    #1,D0
        ANDI.W    #$FFFC,D0
        OR.W      D3,D0
        MOVEA.L   D0,A0
        MOVE.W    h(A0),D1                      ; D1 = h of the middle point
        MOVE.W    (A0),D2                       ; D2 = v of the middle point
        ; Go up with A1 to a point that is not smaller than the middle point.
SortPoints.SCAN:
        BRA.S     SortPoints.TWO
SortPoints.ONE:
        ADDQ.W    #4,A1                         ; the next point up
SortPoints.TWO:
        CMP.W     (A1),D2                       ; the middle point and the point at A1
        BGT.S     SortPoints.ONE
        BLT.S     SortPoints.THREE              ; larger
        CMP.W     h(A1),D1                      ; the same v: compare h
        BGT.S     SortPoints.ONE
        ; Go down with A2 to a point that is not larger than the middle point.
SortPoints.THREE:
        BRA.S     SortPoints.FIVE
SortPoints.FOUR:
        SUBQ.W    #4,A2
SortPoints.FIVE:
        CMP.W     (A2),D2                       ; the middle point and the point at A2
        BLT.S     SortPoints.FOUR
        BGT.S     SortPoints.SIX                ; smaller
        CMP.W     h(A2),D1                      ; the same v: compare h
        BLT.S     SortPoints.FOUR
        ; Interchange the two points and go on, until A1 is above A2.
SortPoints.SIX:
        CMPA.L    A2,A1
        BGT.S     SortPoints.NOSWAP
        MOVE.L    (A1),D0
        MOVE.L    (A2),(A1)
        MOVE.L    D0,(A2)
        ADDQ.W    #4,A1
        SUBQ.W    #4,A2
SortPoints.NOSWAP:
        CMPA.L    A2,A1
        BLS.S     SortPoints.SCAN
        ; Keep the upper part for later if it has 2 points or more. Continue with the lower part.
        CMPA.L    A4,A1
        BCC.S     SortPoints.RIGHTOK            ; less than 2 points
        MOVEM.L   A1/A4,-(SP)
SortPoints.RIGHTOK:
        MOVEA.L   A2,A4                         ; new last point
        CMPA.L    A4,A3
        BCS.S     SortPoints.split              ; 2 points or more: split this part
        CMPA.L    D4,SP
        BNE.S     SortPoints.POPNXT             ; more parts are on the stack
SortPoints.GOHOME:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
