; MapRect.s
; Maps a rectangle from one rectangle to a different one
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MapRect
;
; Maps a rectangle from one rectangle to a different one. It calls MapPt for the top left corner and
; then for the bottom right corner.
;
; PROCEDURE MapRect(VAR r: Rect; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of r
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   r         the mapped rectangle
; Uses:  A0
; Apple: QuickDraw/Classic/Pictures.m.a:2972-2986
;---------------------------------------------------------------------------------------------------
MapRect:
        ; Push a copy of the 3 arguments. The offset is the same each time, because SP moves down
        ; with each push.
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        JSR       MapPt(PC)                     ; top left
        ADDQ.L    #botRight,$C(SP)              ; change our own argument to the second point
        ; Bottom right. MapPt removes our arguments and returns to our caller.
        JMP       MapPt(PC)
