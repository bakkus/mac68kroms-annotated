; ScrollRect.s
; Moves the dots of a rectangle in the current port
;
; The start of CopyBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ScrollRect
;
; Moves the dots of a rectangle in the current port, and gives the area that the application must
; draw again. The routine fills that area with the background pattern of the port. Only dots in
; visRgn and clipRgn change.
;
; PROCEDURE ScrollRect(dstRect: Rect; dh, dv: INTEGER; updateRgn: RgnHandle)
;
; In:    12(SP).L  address of the rectangle
;        10(SP).W  distance to the right
;        8(SP).W   distance down
;        4(SP).L   region that gets the area to draw again
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:759-884
;---------------------------------------------------------------------------------------------------
ScrollRect:
        LINK.W    A6,#-srSrcRect
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.W     pnVis(A3)
        BLT.W     ScrollRect.noScroll           ; the pen is hidden: no drawing
        TST.L     srDhDv(A6)                    ; dh and dv together
        BEQ.W     ScrollRect.noScroll           ; no distance
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7                      ; D7 = srcRgn: the area that can change
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D6                      ; D6 = dstRgn: the area where the dots go
        ; srcRgn = dstRect, but only its part in visRgn and clipRgn.
        MOVE.L    D7,-(SP)
        MOVE.L    srDstRect(A6),-(SP)
        JSR       RectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        ; dstRgn = srcRgn at its new position.
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        JSR       CopyRgn(PC)
        MOVE.L    D6,-(SP)
        MOVE.L    srDhDv(A6),-(SP)              ; dh and dv, as 2 arguments in one long
        JSR       OffsetRgn(PC)
        ; The source rectangle is dstRect, moved back by the distance.
        MOVEA.L   srDstRect(A6),A0
        MOVE.L    (A0)+,-srSrcRect(A6)
        MOVE.L    (A0)+,-srSrcRect+botRight(A6)
        MOVE.L    srDhDv(A6),D0
        SUB.W     D0,-srSrcRect+left(A6)        ; minus dh
        SUB.W     D0,-srSrcRect+right(A6)
        SWAP      D0                            ; dv
        SUB.W     D0,-srSrcRect+top(A6)
        SUB.W     D0,-srSrcRect+bottom(A6)
        ; updateRgn = srcRgn minus dstRgn: the dots that nothing moves to.
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    srUpdateRgn(A6),-(SP)
        JSR       DiffRgn(PC)
        ; The cursor must not move with the dots.
        MOVE.L    srDstRect(A6),-(SP)
        MOVE.L    portBits+bounds(A3),-(SP)
        JSR       ShieldCursor(PC)
        ; Copy the dots that are in srcRgn before and after the move.
        PEA       portBits(A3)                  ; source bitmap
        MOVE.L    (SP),-(SP)                    ; destination bitmap: the same
        PEA       -srSrcRect(A6)
        MOVE.L    srDstRect(A6),-(SP)
        CLR.W     -(SP)                         ; mode srcCopy
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    D6,-(SP)                      ; clip regions: dstRgn ..
        MOVE.L    D7,-(SP)                      ; .. srcRgn ..
        MOVE.L    wideOpen(A4),-(SP)            ; .. and no third limit
        JSR       RgnBlt(PC)
        ; Fill updateRgn with the background pattern.
        PEA       portBits(A3)
        MOVE.L    (SP),-(SP)
        MOVE.L    srDstRect(A6),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.W    #patCopy,-(SP)
        PEA       bkPat(A3)
        MOVE.L    srUpdateRgn(A6),-(SP)
        MOVE.L    wideOpen(A4),-(SP)
        MOVE.L    (SP),-(SP)
        JSR       RgnBlt(PC)
        JSR       ShowCursor(PC)
        MOVEA.L   D7,A0
        _DisposHandle                           ; release the 2 regions
        MOVEA.L   D6,A0
        _DisposHandle
        BRA.S     ScrollRect.exit
        ; Nothing moves, thus there is nothing to draw again.
ScrollRect.noScroll:
        MOVE.L    srUpdateRgn(A6),-(SP)
        JSR       SetEmptyRgn(PC)
ScrollRect.exit:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)
