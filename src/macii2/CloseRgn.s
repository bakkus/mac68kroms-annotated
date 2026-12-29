; CloseRgn.s
; Ends the record of a region
; $0238AA-$023908
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CloseRgn                                                                                  $0238AA
;
; Ends the record of a region. It sorts the inversion points, removes pairs of equal points, and
; packs the remaining points into the region of the caller. If no region is open, it does nothing.
;
; PROCEDURE CloseRgn(dstRgn: RgnHandle)
;
; In:    4(SP).L  the region that gets the result. It must exist.
;        (A5).L   address of the QuickDraw globals
; Out:   dstRgn   the new region
;        rgnSave of the port = 0. The memory of rgnBuf is free, but rgnBuf keeps the old handle.
;        If memory is full, SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:304-344
;---------------------------------------------------------------------------------------------------
CloseRgn:
        LINK.W    A6,#-2                        ; space for the number of points
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A0                       ; thePort
        TST.L     rgnSave(A0)
        BEQ.S     CloseRgn.exit                 ; no region is open
        CLR.L     rgnSave(A0)
        JSR       ([$105C.W,ZA0,ZA0.W])         ; _ShowPen
        MOVE.W    rgnIndex(A4),D0
        LSR.W     #2,D0                         ; number of points, 4 bytes each
        MOVE.W    D0,-clgCount(A6)
        MOVEA.L   rgnBuf(A4),A3
        MOVE.L    (A3),-(SP)                    ; address of the points
        MOVE.W    D0,-(SP)
        JSR       ([$1A98.W,ZA0,ZA0.W])         ; trap $AB26: SortPoints
        MOVE.L    (A3),-(SP)
        PEA       -clgCount(A6)
        JSR       ([$1A18.W,ZA0,ZA0.W])         ; trap $AB06: CullPoints
        MOVE.L    A3,-(SP)
        MOVE.W    -clgCount(A6),-(SP)           ; new number of points
        MOVE.L    clgDstRgn(A6),-(SP)
        JSR       ([$1A48.W,ZA0,ZA0.W])         ; trap $AB12: PackRgn
        MOVEA.L   A3,A0
        _DisposHandle
CloseRgn.exit:
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        RTD       #4
