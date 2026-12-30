; DrawRect.s
; Fills a rectangle with a pattern, in the clip region and the visible region of the port
; $01D3C2-$01D406
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DrawRect                                                                                  $01D3C2
;
; Fills a rectangle with a pattern, in the clip region and the visible region of the port.
;
; PROCEDURE DrawRect(r: Rect; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  address of the rectangle
;        8(SP).W  the transfer mode
;        4(SP).L  address of the pattern, or in a color port of the handle of a PixPat
;        A5.L     address of the pointer to the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Rects.a:520-557
;---------------------------------------------------------------------------------------------------
DrawRect:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        TST.W     pnVis(A1)
        BLT.S     DrawRect.GOHOME               ; HidePen is active
        PEA       portBits(A1)                  ; source bitmap = destination bitmap: a pattern has no source
        CLR.L     -(SP)                         ; no mask bitmap
        PEA       portBits(A1)
        MOVE.L    drtRect(A6),-(SP)             ; source rectangle = destination rectangle
        CLR.L     -(SP)                         ; no mask rectangle
        MOVE.L    drtRect(A6),-(SP)
        MOVE.W    drtMode(A6),-(SP)
        MOVE.L    drtPat(A6),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)            ; no limit from the third region
        CLR.W     -(SP)                         ; the source is not a color font
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
DrawRect.GOHOME:
        UNLK      A6
        RTD       #$A
