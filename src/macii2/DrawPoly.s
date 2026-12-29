; DrawPoly.s
; Fills a polygon
; $0215D6-$02162E
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. DrawPoly has faults.

;---------------------------------------------------------------------------------------------------
; DrawPoly                                                                                  $0215D6
;
; Fills a polygon. It opens a region, draws the lines of the polygon into it with one more line back
; to the first point, and closes it. Then it fills this temporary region with DrawRgn.
;
; If the pen is hidden, the routine does nothing. This test also protects an open region of the
; user, because OpenRgn hides the pen and there is only one rgnBuf.
;
; There are 4 faults here. The first: FrPoly and DoLine move the pen to the first point of the
; polygon, and the pen stays there. The QuickDraw chapter tells that the calls of a program that
; fill a polygon do not move the pen.
;
; The second: a program can call ShowPen while a region or a polygon of the program is open. Then
;             pnVis is 0, and the routine continues. OpenRgn replaces rgnBuf, and the CloseRgn
;             of the program has no effect. With 2 screens or more, STDDEVLOOP puts rgnSave back.
;             This CloseRgn then uses the released rgnBuf. If a polygon is open, the lines go into
;             that polygon, and the routine draws no pixels on the first screen.
;
; The third: DrawLine ends the highlight of HiliteMode, although the pen is hidden for these lines.
;            Thus InvertPoly with a highlight only inverts. Apple's later source keeps HiliteMode
;            (Polygons.a:483, 495).
;
; The fourth: if pnVis is 1 or more, the pen is not hidden. It also draws the lines of the polygon.
;
; The region is made with PutLine, thus the fault of PutLine also occurs with a large polygon. A
; system patch fills a polygon without a region (QuickPolysMacIIPatch.a:48-52).
;
; PROCEDURE DrawPoly(poly: PolyHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the polygon. It must have points: StdPoly calls this routine only if the bounds
;                  are not empty.
;        8(SP).W   mode
;        4(SP).L   address of the pattern, or of the handle of a PixPat
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Polygons.a:464-503 (Apple's later source does not assemble this code: it has a
;        new method)
;---------------------------------------------------------------------------------------------------
DrawPoly:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.S     DrawPoly.exit                 ; the pen is hidden
        JSR       ([$1168.W,ZA0,ZA0.W])         ; _OpenRgn
        MOVE.L    dpoPoly(A6),-(SP)             ; the polygon
        JSR       FrPoly(PC)
        MOVEA.L   dpoPoly(A6),A0                ; the polygon
        MOVEA.L   (A0),A0
        MOVE.L    polyPoints(A0),-(SP)          ; line back to the first point
        JSR       DoLine(PC)
        CLR.L     -(SP)                         ; space for the result
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        ; The new region stays on the stack as the argument of CloseRgn.
        MOVEA.L   (SP),A4                       ; A4 = temporary region
        JSR       ([$116C.W,ZA0,ZA0.W])         ; _CloseRgn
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
        RTD       #$A
