; ShowCursor.s
; Adds 1 to the level of the cursor, and shows the cursor when the level gets to 0
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ShowCursor
;
; Adds 1 to the level of the cursor, and shows the cursor when the level gets to 0. The work is in
; the cursor code, at the address in JShowCursor.
;
; In:    none
; Out:   none
; Uses:  no registers
; Apple: QuickDraw/Classic/LCursor.m.a:82-90
;---------------------------------------------------------------------------------------------------
ShowCursor:
        MOVE.L    JShowCursor,-(SP)
        RTS                                     ; a jump to the vector, as in HideCursor
