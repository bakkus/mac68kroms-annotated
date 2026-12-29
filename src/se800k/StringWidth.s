; StringWidth.s
; Gives the width of a Pascal string in pixels
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StringWidth
;
; Gives the width of a Pascal string in pixels. It changes the argument into the 3 arguments of
; TextWidth, and the code continues there.
;
; In:    4(SP).L  the address of the string
; Out:   (SP).W  the width
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw 1984: Text.a:360-373
;---------------------------------------------------------------------------------------------------
StringWidth:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        CLR.W     D0
        MOVE.B    (A0)+,D0                      ; the length byte
        MOVE.L    A0,-(SP)
        CLR.W     -(SP)                         ; firstByte = 0
        MOVE.W    D0,-(SP)                      ; byteCount
        MOVE.L    A1,-(SP)
