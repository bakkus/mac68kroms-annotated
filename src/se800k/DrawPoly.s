; DrawPoly.s
; Fills a polygon
; $016310-$016366
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. DrawPoly has faults.

;---------------------------------------------------------------------------------------------------
; DrawPoly                                                                                  $016310
;
; Fills a polygon. It opens a region, draws the lines of the polygon into it with one more line back
; to the first point, and closes it. Then it fills this temporary region with DrawRgn.
;
; If the pen is hidden, the routine does nothing. This test also protects an open region of the
; user, because OpenRgn hides the pen and there is only one rgnBuf.
;
; There are 3 faults here. The first: FrPoly and DoLine move the pen to the first point of the
; polygon, and the pen stays there. The QuickDraw chapter tells that the calls of a program that fill
; a polygon do not move the pen.
;
; The second: a program can call ShowPen while a region or a polygon of the program is open. Then
; pnVis is 0, and the routine continues. OpenRgn replaces rgnBuf, and the CloseRgn of the program
; has no effect. If a polygon is open, the lines go into that polygon, and the routine draws no
; pixels.
;
; The third: if pnVis is 1 or more, the pen is not hidden. It also draws the lines of the polygon.
;
; The region is made with PutLine, thus the fault of PutLine also occurs with a large polygon. A
; system patch fills a polygon without a region (QuickPolysClassicPatch.a:35-39).
;
; PROCEDURE DrawPoly(poly: PolyHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the polygon. It must have points: StdPoly calls this routine only if the bounds
;        are not empty.
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a:1360-1397 (the 1994 file keeps this code, but has new code
;        for polygons in its place)
;---------------------------------------------------------------------------------------------------
DrawPoly:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.S     DrawPoly.exit                 ; the pen is hidden
        ; Record the polygon as a region. OpenRgn subtracts 1 from pnVis. Thus no line shows on the
        ; screen, if pnVis was 0. If it was more, the pen also draws the lines.
        JSR       OpenRgn(PC)
        MOVE.L    dpoPoly(A6),-(SP)             ; the polygon
        JSR       FrPoly(PC)
        MOVEA.L   dpoPoly(A6),A0                ; the polygon
        MOVEA.L   (A0),A0
        MOVE.L    polyPoints(A0),-(SP)          ; line back to the first point
        JSR       DoLine(PC)
        CLR.L     -(SP)                         ; space for the result
        JSR       NewRgn(PC)
        ; The new region stays on the stack as the argument of CloseRgn.
        MOVEA.L   (SP),A4                       ; A4 = temporary region
        JSR       CloseRgn(PC)
        ; Fill the region and release it.
        MOVE.L    A4,-(SP)
        MOVE.W    dpoMode(A6),-(SP)
        MOVE.L    dpoPat(A6),-(SP)              ; pattern
        JSR       DrawRgn(PC)
        MOVEA.L   A4,A0
        _DisposHandle
DrawPoly.exit:
        MOVEM.L   (SP)+,A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
