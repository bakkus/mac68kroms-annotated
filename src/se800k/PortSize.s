; PortSize.s
; Changes the size of portRect in the current port
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PortSize
;
; Changes the size of portRect in the current port. The top left corner does not move, and the
; regions and the bitmap do not change.
;
; In:    4(SP).W  the height
;        6(SP).W  the width
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:434-448
;---------------------------------------------------------------------------------------------------
PortSize:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.W    portRect+left(A0),D0
        ADD.W     6(SP),D0
        MOVE.W    D0,portRect+right(A0)
        MOVE.W    portRect+top(A0),D0
        ADD.W     4(SP),D0
        MOVE.W    D0,portRect+bottom(A0)
        MOVE.L    (SP)+,(SP)
        RTS
