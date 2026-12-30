; CloseRgn.s
; Ends the record of a region
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CloseRgn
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
        BEQ.S     CloseRgn.DONE                 ; no region is open
        CLR.L     rgnSave(A0)
        JSR       ShowPen(PC)                   ; OpenRgn called HidePen
        MOVE.W    rgnIndex(A4),D0
        LSR.W     #2,D0                         ; number of points, 4 bytes each
        MOVE.W    D0,-clgCount(A6)
        MOVEA.L   rgnBuf(A4),A3
        MOVE.L    (A3),-(SP)                    ; address of the points
        MOVE.W    D0,-(SP)
        JSR       SortPoints(PC)                ; in the order of v, then h
        MOVE.L    (A3),-(SP)
        PEA       -clgCount(A6)
        ; Two equal points cancel each other: the state changes 2 times at the same position.
        JSR       CullPoints(PC)                ; changes the number of points
        MOVE.L    A3,-(SP)
        MOVE.W    -clgCount(A6),-(SP)           ; new number of points
        MOVE.L    clgDstRgn(A6),-(SP)
        JSR       PackRgn(PC)
        MOVEA.L   A3,A0
        _DisposHandle
CloseRgn.DONE:
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
