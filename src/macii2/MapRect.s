; MapRect.s
; Maps a rectangle from one rectangle to a different one
; $021214-$02122C
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MapRect                                                                                   $021214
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
; Uses:  none
; Apple: QuickDraw/Pictures.a:4942-4956
;---------------------------------------------------------------------------------------------------
MapRect:
        ; Push a copy of the 3 arguments. The offset is the same each time, because SP moves down
        ; with each push.
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        BSR.W     MapPt
        ADDQ.L    #botRight,$C(SP)              ; the second corner
        BRA.W     MapPt                         ; it uses our arguments and returns to our caller
