; PtInRgn.s
; Tells if a pixel is in a region
; $023BE6-$023C44
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PtInRgn                                                                                   $023BE6
;
; Tells if a pixel is in a region. It counts the inversion points that are not below the pixel and
; not to the right of it. If their number is odd, the pixel is in the region.
;
; FUNCTION PtInRgn(pt: Point; rgn: RgnHandle): BOOLEAN
;
; In:    8(SP).L   pt
;        4(SP).L   the region
; Out:   12(SP).B  TRUE if the pixel is in the region
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/Regions.m.a:858-918
;---------------------------------------------------------------------------------------------------
PtInRgn:
        LINK.W    A6,#0
        MOVE.L    D3,-(SP)
        MOVE.W    pigPt+h(A6),D1                ; h of the pixel
        MOVE.W    pigPt(A6),D2                  ; v of the pixel
        CLR.W     D3                            ; D3 = 0: not in the region, -1: in the region
        MOVEA.L   pigRgn(A6),A0
        MOVEA.L   (A0),A0
        ; First make sure that the pixel is in the bounds.
        CMP.W     rgnBBox+left(A0),D1
        BLT.S     PtInRgn.done
        CMP.W     rgnBBox+right(A0),D1
        BGE.S     PtInRgn.done
        CMP.W     rgnBBox+top(A0),D2
        BLT.S     PtInRgn.done
        CMP.W     rgnBBox+bottom(A0),D2
        BGE.S     PtInRgn.done
        CMPI.W    #rgnData,(A0)                 ; rgnSize
        BNE.S     PtInRgn.notRect
        NOT.W     D3                            ; a rectangle: in the region
        BRA.S     PtInRgn.done
PtInRgn.notRect:
        LEA       rgnData(A0),A0
PtInRgn.nextRow:
        CMP.W     (A0)+,D2                      ; v of the row
        BLT.S     PtInRgn.done                  ; below the pixel: end
PtInRgn.nextPoint:
        MOVE.W    (A0)+,D0                      ; h
        CMPI.W    #$7FFF,D0                     ; end mark of the row
        BEQ.S     PtInRgn.nextRow
        CMP.W     D1,D0
        BGT.S     PtInRgn.nextPoint             ; to the right of the pixel: ignore the point
        NOT.W     D3                            ; change the state
        BRA.S     PtInRgn.nextPoint
PtInRgn.done:
        NEG.B     D3                            ; -1 becomes 1, TRUE in Pascal
        MOVE.B    D3,pigResult(A6)
        MOVE.L    (SP)+,D3
        UNLK      A6
        RTD       #8
