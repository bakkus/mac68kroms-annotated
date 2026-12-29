; NewRgn.s
; Makes a new region that is empty
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NewRgn
;
; Makes a new region that is empty: a block of 10 bytes with the size and the bounds (0,0,0,0).
;
; FUNCTION NewRgn: RgnHandle
;
; In:    none
; Out:   4(SP).L  the new region. If memory is full, NewHandle stops with system error 25.
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:247-265
;---------------------------------------------------------------------------------------------------
NewRgn:
        MOVEM.L   D3/A2,-(SP)
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #rgnData,-(SP)                ; size of a rectangular region
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D3/A2
        MOVE.L    A0,4(SP)                      ; result of NewRgn
        MOVEA.L   (A0),A0
        MOVE.W    #rgnData,(A0)+                ; rgnSize
        CLR.L     (A0)+                         ; rgnBBox = (0,0,0,0)
        CLR.L     (A0)+
        RTS
