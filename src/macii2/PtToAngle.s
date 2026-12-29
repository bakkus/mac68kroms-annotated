; PtToAngle.s
; Gives the angle of a point, seen from the center of a rectangle
; $025EF0-$025F8A
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. PtToAngle has faults.

;---------------------------------------------------------------------------------------------------
; PtToAngle                                                                                 $025EF0
;
; Gives the angle of a point, seen from the center of a rectangle. Trap $A8C3. 0 degrees is up, 90
; is to the right. The angle is relative to the rectangle, as in DrawArc: the corner at the top
; right is at 45 degrees. But the result can be larger if the width or the height is an odd number.
; It can be smaller if one of them is more than 1700 times the other. A program can use the result
; with PaintArc.
;
; There is a fault, the same as in DrawArc: the center is (top + bottom) / 2 in signed words. If the
; sum is more than 32767 or less than -32768, the center and the angle are incorrect. The same
; occurs for left + right.
;
; There is a second fault, for a rectangle that is much wider than high. _FixMul changes a very
; small slope to 0, and its sign goes away. A point above the center, and almost on its vertical
; line, can then give 180 and not 0. A point below the center can give 0 and not 180.
;
; In:    4(SP).L   address of the result, a word
;        8(SP).L   the point, v in the high word and h in the low word
;        $C(SP).L  address of the rectangle
; Out:   the word at the address: the angle, 0 to 359. It is 0 if the point is in the center
; Uses:  D0-D2, A0
; Apple: QuickDraw/Angles.a:229-301
;---------------------------------------------------------------------------------------------------
PtToAngle:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   ptaRect(A6),A4
        MOVE.W    bottom(A4),D0
        ADD.W     (A4),D0
        ASR.W     #1,D0                         ; vertical center
        MOVE.W    ptaPoint(A6),D1
        SUB.W     D0,D1                         ; D1 = dv, positive = below the center
        MOVE.W    right(A4),D0
        ADD.W     left(A4),D0
        ASR.W     #1,D0                         ; horizontal center
        MOVE.W    ptaPoint+h(A6),D7
        SUB.W     D0,D7                         ; D7 = dh, positive = to the right
        BNE.S     PtToAngle.slope
        ; The point is directly above or below the center.
        TST.W     D1
        BLE.S     PtToAngle.zero                ; above it, or the center: 0
        MOVE.W    #180,D0
        BRA.S     PtToAngle.store
        ; The angle is that of the slope dh/dv, multiplied by height / width. This makes the sides
        ; of the rectangle equal, as DrawArc does in the opposite direction.
PtToAngle.slope:
        CLR.L     -(SP)
        MOVE.W    D7,-(SP)
        MOVE.W    D1,-(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D6
        CLR.L     -(SP)
        MOVE.W    bottom(A4),D0
        SUB.W     (A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    right(A4),D0
        SUB.W     left(A4),D0
        MOVE.W    D0,-(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D0,-(SP)
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul
        MOVE.L    (SP)+,D0
        CLR.W     -(SP)
        MOVE.L    D0,-(SP)
        JSR       ([$1110.W,ZA0,ZA0.W])         ; _AngleFromSlope
        MOVE.W    (SP)+,D0
        TST.W     D7
        BPL.S     PtToAngle.store               ; the point is on the right
        ADDI.W    #180,D0                       ; on the left: the opposite direction
        CMPI.W    #360,D0
        BNE.S     PtToAngle.store
PtToAngle.zero:
        CLR.W     D0
PtToAngle.store:
        MOVEA.L   ptaAngle(A6),A0
        MOVE.W    D0,(A0)
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        RTD       #$C
