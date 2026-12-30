; ShieldCursor.s
; Hides the cursor if it is in a rectangle
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ShieldCursor
;
; Hides the cursor if it is in a rectangle where QuickDraw is about to draw. If the cursor is not
; there, it stays on the screen, but not always near the rectangle. ShieldCursor_CRSRCORE compares an
; area of 32 points or more. In the Mac II, the cursor also does not always stay at the right edge
; of the screen. In the two conditions the level decreases by 1, and the caller must call ShowCursor
; when it completes its work.
;
; In:    4(SP).L  the offset, a Point: top and left of the bounds, if the rectangle is in local
;        coordinates
;        8(SP).L  the address of the rectangle
; Out:   none. The routine removes the arguments
; Uses:  no registers
; Apple: QuickDraw/Classic/LCursor.m.a:94-118
;---------------------------------------------------------------------------------------------------
ShieldCursor:
        MOVEM.L   D0-D3/A0-A1,-(SP)
        MOVEA.L   $20(SP),A0                    ; the rectangle
        MOVEM.W   (A0)+,D0-D3                   ; D0-D3 = top, left, bottom, right
        LEA       $1C(SP),A1                    ; the offset
        ; Change the rectangle to global coordinates.
        SUB.W     (A1),D0                       ; subtract the vertical offset
        SUB.W     (A1)+,D2
        SUB.W     (A1),D1                       ; subtract the horizontal offset
        SUB.W     (A1),D3
        MOVE.W    D1,-(SP)                      ; left
        MOVE.W    D0,-(SP)                      ; top
        MOVE.W    D3,-(SP)                      ; right
        MOVE.W    D2,-(SP)                      ; bottom
        MOVEA.L   JShieldCursor,A0
        JSR       (A0)                          ; ShieldCursor_CRSRCORE compares with CrsrRect
        MOVEM.L   (SP)+,D0-D3/A0-A1
        MOVE.L    (SP)+,(SP)                    ; remove the 2 arguments
        MOVE.L    (SP)+,(SP)
        RTS
