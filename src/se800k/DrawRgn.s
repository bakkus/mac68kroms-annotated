; DrawRgn.s
; Fills a region with a pattern in the port
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DrawRgn
;
; Fills a region with a pattern in the port. The work is in RgnBlt, with 3 regions as the mask: the
; clip region, the visible region and the region of the caller.
;
; PROCEDURE DrawRgn(rgn: RgnHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the region
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:161-189
;---------------------------------------------------------------------------------------------------
DrawRgn:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.S     DrawRgn.exit                  ; the pen is hidden
        ; The source and the destination are the same bit map and the same rectangle.
        PEA       portBits(A0)                  ; srcBits
        MOVE.L    (SP),-(SP)                    ; dstBits
        PEA       portBounds(A0)                ; srcRect
        MOVE.L    (SP),-(SP)                    ; dstRect
        MOVE.W    dgnMode(A6),-(SP)
        MOVE.L    dgnPat(A6),-(SP)              ; pattern
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    visRgn(A0),-(SP)
        MOVE.L    dgnRgn(A6),-(SP)              ; the region
        JSR       RgnBlt(PC)
DrawRgn.exit:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
