; SetRectRgn.s
; Makes a region that is a rectangle
; $023960-$0239B8
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetRectRgn                                                                                $023960
;
; Makes a region that is a rectangle. If the rectangle has no area, the region becomes empty:
; (0,0,0,0).
;
; PROCEDURE SetRectRgn(rgn: RgnHandle; left, top, right, bottom: INTEGER)
;
; In:    12(SP).L  the region
;        10(SP).W  left
;        8(SP).W   top
;        6(SP).W   right
;        4(SP).W   bottom
; Out:   none. If memory is full, SetHSize stops with system error 25.
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:405-438
;---------------------------------------------------------------------------------------------------
SetRectRgn:
        LINK.W    A6,#0
        MOVEM.L   D3/A2,-(SP)
        MOVEA.L   srgRgn(A6),A0                 ; the region
        MOVEA.L   (A0),A1
        MOVEQ     #rgnData,D0                   ; size of a rectangular region
        CMP.W     (A1),D0
        BEQ.S     SetRectRgn.sizeOk             ; the block has this size
        MOVE.L    A0,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   srgRgn(A6),A0                 ; SetHSize can move the block
        MOVEA.L   (A0),A1
        MOVE.W    #rgnData,(A1)                 ; rgnSize
        ; The last argument has the lowest address, thus top comes before left, as in a Rect.
SetRectRgn.sizeOk:
        MOVE.L    srgTopLeft(A6),rgnBBox(A1)    ; top and left
        MOVE.L    srgBotRight(A6),rgnBBox+botRight(A1) ; bottom and right
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     SetRectRgn.empty              ; no width: empty
        MOVE.W    rgnBBox+top(A1),D0
        CMP.W     rgnBBox+bottom(A1),D0
        BLT.S     SetRectRgn.exit               ; top is above bottom: the rectangle is good
SetRectRgn.empty:
        CLR.L     rgnBBox(A1)
        CLR.L     rgnBBox+botRight(A1)
SetRectRgn.exit:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        RTD       #$C
