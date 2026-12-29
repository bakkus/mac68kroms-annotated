; BitNot.s
; Gives the value with each bit inverted
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BitNot
;
; Gives the value with each bit inverted. All the work is on the stack.
;
; In:    4(SP).L  the value
; Out:   (SP).L  the result, in the space that the caller made below the argument
; Uses:  A0
; Apple: QuickDraw/Classic/Util.m.a:56-64
;---------------------------------------------------------------------------------------------------
BitNot:
        MOVEA.L   (SP)+,A0
        NOT.L     (SP)
        MOVE.L    (SP)+,(SP)                    ; from the argument to the result
        JMP       (A0)
