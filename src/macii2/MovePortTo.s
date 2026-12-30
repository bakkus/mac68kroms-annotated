; MovePortTo.s
; Moves portRect of the current port. SetOrigin and ClipRect
; $01E7C6-$01E84A
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MovePortTo                                                                                $01E7C6
;
; Moves portRect of the current port to a different position on the bitmap or pixel map. The local
; coordinates of the port do not change. Thus the routine moves the bounds of the bitmap in the
; opposite direction. The code continues in OFSPORT.
;
; In:    4(SP).W  the new top, in global coordinates
;        6(SP).W  the new left, in global coordinates
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0
; Apple: QuickDraw/GrafAsm.a:779-804
;---------------------------------------------------------------------------------------------------
MovePortTo:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    portRect+left(A0),D0
        MOVE.W    portRect+top(A0),D1
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP
        SUB.W     bounds+left(A0),D0            ; the old left, in global coordinates
        SUB.W     6(SP),D0                      ; D0 = the old left minus the new left
        SUB.W     bounds+top(A0),D1
        SUB.W     4(SP),D1                      ; D1 = the old top minus the new top
        MOVE.L    (SP)+,(SP)

;---------------------------------------------------------------------------------------------------
; OFSPORT                                                                                   $01E7EA
;
; Adds an offset to the bounds of a bitmap or a pixel map. bounds is at the same place in both. The
; code continues in OFSRECT.
;
; In:    A0.L  the address of the BitMap or PixMap record
;        D0.W  the horizontal offset
;        D1.W  the vertical offset
; Out:   A0.L  the address after bounds
; Uses:  A0
; Name:  Apple, GrafAsm.m.a:469
; Apple: QuickDraw/GrafAsm.a:799
;---------------------------------------------------------------------------------------------------
OFSPORT:
        ADDQ.W    #bounds,A0

;---------------------------------------------------------------------------------------------------
; OFSRECT                                                                                   $01E7EC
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
; SetOrigin                                                                                 $01E7F6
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
; Apple: QuickDraw/GrafAsm.a:813-834
;---------------------------------------------------------------------------------------------------
SetOrigin:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    4(SP),D0
        CMP.L     portRect+topLeft(A0),D0       ; the 2 coordinates in one comparison
        BEQ.S     DONE_MovePortTo               ; no change
        MOVE.W    6(SP),D0
        SUB.W     portRect+left(A0),D0          ; D0 = the horizontal offset
        MOVE.W    4(SP),D1
        SUB.W     portRect+top(A0),D1           ; D1 = the vertical offset
        MOVE.L    visRgn(A0),-(SP)              ; the arguments for OffsetRgn
        MOVE.W    D0,-(SP)
        MOVE.W    D1,-(SP)
        PEA       portRect(A0)                  ; kept for OFSRECT, because PORTTOMAP changes A0
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP
        BSR.S     OFSPORT
        MOVEA.L   (SP)+,A0                      ; portRect
        BSR.S     OFSRECT
        JSR       ([$1180.W,ZA0,ZA0.W])         ; _OfsetRgn, with the 3 arguments from above
DONE_MovePortTo:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; ClipRect                                                                                  $01E836
;
; Makes the clip region of the current port equal to a rectangle.
;
; In:    4(SP).L  the address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/GrafAsm.a:843-849
;---------------------------------------------------------------------------------------------------
ClipRect:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    8(SP),-(SP)                   ; the argument, above clipRgn and the return address
        JSR       ([$117C.W,ZA0,ZA0.W])         ; _RectRgn
        BRA.S     DONE_MovePortTo
