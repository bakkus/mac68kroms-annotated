; MoveTo.s
; Moves the pen to a point
; $019C9C-$019CB4
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MoveTo                                                                                    $019C9C
;
; Moves the pen to a point. It does not draw.
;
; PROCEDURE MoveTo(h, v: INTEGER)
;
; In:    6(SP).W  horizontal coordinate
;        4(SP).W  vertical coordinate
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Lines.a:205-225
;---------------------------------------------------------------------------------------------------
MoveTo:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; A1 = the port
        ; Pascal pushes h first and v last. Thus the 2 words on the stack make a Point.
        MOVE.L    (SP)+,pnLoc(A1)
COMMONMOVEEND:
        ; MOVE continues here. Text in a color port has a fraction of the pen position. Set it to
        ; one half, thus the position after the next text goes to the nearest pixel.
        TST.W     portVersion(A1)               ; negative in a color port
        BPL.S     MoveTo.skipFract
        MOVE.W    #-$8000,pnLocHFrac(A1)
MoveTo.skipFract:
        JMP       (A0)
