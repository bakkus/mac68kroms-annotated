; FramePoly.s
; The calls that draw polygons
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FramePoly
;
; Draws the lines of a polygon with the pen of the port. This entry and the 3 entries after it only
; set the verb. CallPoly does the rest.
;
; PROCEDURE FramePoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:139-146
;---------------------------------------------------------------------------------------------------
FramePoly:
        MOVEQ     #frame,D0                     ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; PaintPoly
;
; Fills a polygon with the pattern and the mode of the pen.
;
; PROCEDURE PaintPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:151-156
;---------------------------------------------------------------------------------------------------
PaintPoly:
        MOVEQ     #paint,D0                     ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; ErasePoly
;
; Fills a polygon with the background pattern.
;
; PROCEDURE ErasePoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:161-166
;---------------------------------------------------------------------------------------------------
ErasePoly:
        MOVEQ     #erase,D0                     ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; InvertPoly
;
; Inverts the pixels in a polygon.
;
; PROCEDURE InvertPoly(poly: PolyHandle)
;
; In:    4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:171-176
;---------------------------------------------------------------------------------------------------
InvertPoly:
        MOVEQ     #invert,D0                    ; verb
        BRA.S     CallPoly

;---------------------------------------------------------------------------------------------------
; FillPoly
;
; Fills a polygon with a pattern of the caller. The routine copies the pattern into the port and
; continues in CallPoly.
;
; PROCEDURE FillPoly(poly: PolyHandle; pat: Pattern)
;
; In:    8(SP).L  the polygon
;        4(SP).L  address of the pattern, 8 bytes
;        (A5).L   address of the QuickDraw globals
; Out:   fillPat of the port = the pattern
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:181-194
;---------------------------------------------------------------------------------------------------
FillPoly:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0                      ; verb
        ; Apple's source has BRA.S CallPoly here. A BRA.S cannot go to the next instruction, thus
        ; the ROM has a NOP in its place.
        NOP

;---------------------------------------------------------------------------------------------------
; CallPoly
;
; The shared end of the 5 polygon calls. It adds the verb to the arguments and jumps to the routine
; that draws. This is polyProc from the grafProcs of the port, or the standard routine.
;
; In:    D0.B     verb
;        4(SP).L  the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine that draws returns to the caller of the polygon call.
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Polygons.m.a:199-218
;---------------------------------------------------------------------------------------------------
CallPoly:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; polygon
        ; Put the verb below the polygon. The stack then has the arguments of StdPoly.
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; The address of StdPoly comes from its place in the trap table. Thus a patch of the
        ; _StdPoly trap also has an effect here.
        MOVEA.L   JStdPoly,A0                   ; does not change the Z flag
        BEQ.S     CallPoly.USESTD               ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
CallPoly.USESTD:
        JMP       (A0)
