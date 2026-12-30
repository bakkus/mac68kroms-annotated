; MovePortTo.s
; Moves portRect of the current port. SetOrigin and ClipRect
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MovePortTo
;
; Moves portRect of the current port to a different position on the bitmap. The local coordinates of
; the port do not change. Thus the routine moves the bounds of the bitmap in the opposite direction.
;
; In:    4(SP).W  the new top, in global coordinates
;        6(SP).W  the new left, in global coordinates
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:452-474
;---------------------------------------------------------------------------------------------------
MovePortTo:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    portRect+left(A0),D0
        SUB.W     portBits+bounds+left(A0),D0
        SUB.W     6(SP),D0                      ; D0 = the old left - the new left, global
        MOVE.W    portRect+top(A0),D1
        SUB.W     portBits+bounds+top(A0),D1
        SUB.W     4(SP),D1                      ; D1 = the old top - the new top, global
        MOVE.L    (SP)+,(SP)                    ; the code continues in OFSPORT

;---------------------------------------------------------------------------------------------------
; OFSPORT
;
; Adds an offset to the bounds of the bitmap of a port. The code continues in OFSRECT.
;
; In:    A0.L  the port
;        D0.W  the horizontal offset
;        D1.W  the vertical offset
; Out:   A0.L  the address after the bounds, which is portRect
; Uses:  A0
; Name:  Apple, GrafAsm.m.a:469
; Apple: QuickDraw/Classic/GrafAsm.m.a:469-474
;---------------------------------------------------------------------------------------------------
OFSPORT:
        LEA       portBits+bounds(A0),A0

;---------------------------------------------------------------------------------------------------
; OFSRECT
;
; Adds an offset to a rectangle.
;
; In:    A0.L  the address of the rectangle
;        D0.W  the horizontal offset
;        D1.W  the vertical offset
; Out:   A0.L  the address after the rectangle
; Uses:  A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:470-474
;---------------------------------------------------------------------------------------------------
OFSRECT:
        ADD.W     D1,(A0)+                      ; top
        ADD.W     D0,(A0)+                      ; left
        ADD.W     D1,(A0)+                      ; bottom
        ADD.W     D0,(A0)+                      ; right
        RTS

;---------------------------------------------------------------------------------------------------
; SetOrigin
;
; Changes the local coordinates of the current port. The top left corner of portRect gets the given
; coordinates, and nothing moves on the screen. The bounds, portRect and visRgn all get the same
; offset. clipRgn does not change, thus it moves relative to the screen.
;
; In:    4(SP).W  the new vertical coordinate
;        6(SP).W  the new horizontal coordinate
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:480-502
;---------------------------------------------------------------------------------------------------
SetOrigin:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    4(SP),D0
        CMP.L     portRect+topLeft(A0),D0
        BEQ.S     DONE_MovePortTo               ; no change
        MOVE.W    6(SP),D0
        SUB.W     portRect+left(A0),D0
        MOVE.W    4(SP),D1
        SUB.W     portRect+top(A0),D1
        MOVE.L    visRgn(A0),-(SP)              ; the arguments for OffsetRgn
        MOVE.W    D0,-(SP)
        MOVE.W    D1,-(SP)
        BSR.S     OFSPORT
        LEA       (A0),A0                       ; no change: portRect comes immediately after the bounds
        BSR.S     OFSRECT
        JSR       OffsetRgn(PC)
DONE_MovePortTo:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; ClipRect
;
; Makes the clip region of the current port equal to a rectangle.
;
; In:    4(SP).L  the address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:508-517
;---------------------------------------------------------------------------------------------------
ClipRect:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    8(SP),-(SP)                   ; the argument, above clipRgn and the return address
        JSR       RectRgn(PC)
        BRA.S     DONE_MovePortTo
