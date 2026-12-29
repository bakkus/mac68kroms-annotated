; OffsetRgn.s
; Moves a region by a distance
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OffsetRgn
;
; Moves a region by a distance. It changes the bounds and each coordinate of the data.
;
; A region that is not a rectangle has data after the bounds. For each v where the region changes,
; there is the v, then a sorted list of h values in pairs, then $7FFF. One more $7FFF ends the data.
; Other routines here call this end value the end mark.
;
; PROCEDURE OffsetRgn(rgn: RgnHandle; dh, dv: INTEGER)
;
; In:    8(SP).L  the region
;        6(SP).W  dh
;        4(SP).W  dv
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:458-494
;---------------------------------------------------------------------------------------------------
OffsetRgn:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVE.W    (SP)+,D1                      ; dv
        MOVE.W    (SP)+,D0                      ; dh
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        ADDQ.W    #rgnBBox,A0
        ADD.W     D1,(A0)+                      ; top
        ADD.W     D0,(A0)+                      ; left
        ADD.W     D1,(A0)+                      ; bottom
        ADD.W     D0,(A0)+                      ; right
        CMPI.W    #rgnData,rgnSize-rgnData(A0)  ; rgnSize
        BEQ.S     OffsetRgn.exit                ; a rectangle: no data
OffsetRgn.nextRow:
        ADD.W     D1,(A0)+                      ; v of this row
OffsetRgn.nextPair:
        ADD.W     D0,(A0)+                      ; h where the change from the row above starts
        ADD.W     D0,(A0)+                      ; h where it ends
        CMPI.W    #$7FFF,(A0)                   ; end mark of the row
        BNE.S     OffsetRgn.nextPair
        ADDQ.W    #2,A0
        CMPI.W    #$7FFF,(A0)                   ; end mark of the region
        BNE.S     OffsetRgn.nextRow
OffsetRgn.exit:
        JMP       (A1)
