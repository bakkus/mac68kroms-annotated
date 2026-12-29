; DisposeRgn.s
; Releases the memory of a region
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DisposeRgn
;
; Releases the memory of a region.
;
; PROCEDURE DisposeRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:269-277
;---------------------------------------------------------------------------------------------------
DisposeRgn:
        MOVEA.L   (SP)+,A1                      ; return address
        MOVEA.L   (SP)+,A0
        _DisposHandle
        JMP       (A1)
