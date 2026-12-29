; PenSize.s
; Sets the width and the height of the pen
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PenSize
;
; Sets the width and the height of the pen.
;
; PROCEDURE PenSize(width, height: INTEGER)
;
; In:    6(SP).W  width
;        4(SP).W  height
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Classic/Lines.m.a:343-353
;---------------------------------------------------------------------------------------------------
PenSize:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    4(SP),pnSize(A0)              ; the 2 words on the stack have the form of a Point: height, then width
        MOVE.L    (SP)+,(SP)                    ; remove the arguments
        RTS
