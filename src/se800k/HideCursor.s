; HideCursor.s
; Hides the cursor and subtracts 1 from its level
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HideCursor
;
; Hides the cursor and subtracts 1 from its level. The work is in the cursor code, at the address in
; JHideCursor.
;
; In:    none
; Out:   none
; Uses:  no registers
; Apple: QuickDraw/Classic/LCursor.m.a:70-78
;---------------------------------------------------------------------------------------------------
HideCursor:
        ; JHideCursor goes on the stack as a return address, and the RTS jumps to it. Thus all
        ; registers keep their values.
        MOVE.L    JHideCursor,-(SP)
        RTS                                     ; a jump to the vector that changes no address register
