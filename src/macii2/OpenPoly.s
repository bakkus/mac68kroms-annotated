; OpenPoly.s
; Starts to record a polygon
; $02146E-$0214A4
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OpenPoly                                                                                  $02146E
;
; Starts to record a polygon. DoLine adds each line to the new polygon until ClosePoly. The routine
; hides the pen during this time, if pnVis was not more than 0.
;
; FUNCTION OpenPoly: PolyHandle
;
; In:    (A5).L   address of the QuickDraw globals
; Out:   4(SP).L  the new polygon, with no points. If memory is full, NewHandle stops with system
;                 error 25.
;        thePoly  the same handle
;        polyMax  138, the size of its block
; Uses:  D0, A0, A1
; Map:   OPENPOLY
; Apple: QuickDraw/Polygons.a:238-262
;---------------------------------------------------------------------------------------------------
OpenPoly:
        JSR       ([$1058.W,ZA0,ZA0.W])         ; _HidePen
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    #$8A,-(SP)                    ; 138 bytes: 10 for the size and the bounds, 128 for 32 points
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,4(SP)                      ; result of OpenPoly
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVE.L    A1,thePoly(A0)
        MOVE.W    #$8A,polyMax(A0)
        MOVEA.L   (A0),A0                       ; thePort
        MOVEQ     #1,D0
        MOVE.L    D0,polySave(A0)               ; not 0: a polygon is open
        MOVEA.L   (A1),A1
        MOVE.W    #polyPoints,(A1)+             ; polySize: no points
        CLR.L     (A1)+                         ; polyBBox, all zero
        CLR.L     (A1)+
        RTS
