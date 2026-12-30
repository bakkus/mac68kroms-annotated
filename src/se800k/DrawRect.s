; DrawRect.s
; Fills a rectangle with a pattern
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DrawRect
;
; Fills a rectangle with a pattern, in the clip region and the visible region of the port.
;
; PROCEDURE DrawRect(r: Rect; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  address of the rectangle
;        8(SP).W  the transfer mode
;        4(SP).L  address of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:199-229
;---------------------------------------------------------------------------------------------------
DrawRect:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        TST.W     pnVis(A1)
        BLT.S     DrawRect.GOHOME               ; HidePen is active
        PEA       portBits(A1)                  ; source bitmap = destination bitmap: a pattern has no source
        MOVE.L    (SP),-(SP)
        MOVE.L    drtRect(A6),-(SP)             ; source rectangle = destination rectangle
        MOVE.L    (SP),-(SP)
        MOVE.W    drtMode(A6),-(SP)
        MOVE.L    drtPat(A6),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)            ; no limit from the third region
        JSR       RgnBlt(PC)
DrawRect.GOHOME:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #10,SP                        ; remove the arguments
        JMP       (A0)
