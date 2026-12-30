; FramePoly.s
; The calls that draw polygons
; $021428-$02146E
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FramePoly                                                                                 $021428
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
; PaintPoly                                                                                 $02142C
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
; ErasePoly                                                                                 $021430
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
; InvertPoly                                                                                $021434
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
; FillPoly                                                                                  $021438
;
; Fills a polygon with a pattern of the caller. The code continues in FILLCPOLY, where D0 = 0 tells
; that the pattern is the address of 8 bytes, and not a PixPat.
;
; PROCEDURE FillPoly(poly: PolyHandle; pat: Pattern)
;
; In:    8(SP).L  the polygon
;        4(SP).L  address of the pattern, 8 bytes
;        (A5).L   address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Polygons.a:192-194
;---------------------------------------------------------------------------------------------------
FillPoly:
        MOVEQ     #0,D0                         ; a pattern of 8 bytes
        BRA.S     SHARE_FramePoly

;---------------------------------------------------------------------------------------------------
; FILLCPOLY                                                                                 $02143C
;
; Fills a polygon with a color pattern of the caller. The pattern goes into the port, because the
; standard routines have no argument for it. Then the code goes on into CallPoly.
;
; SHARE_FramePoly is the part that this routine and FillPoly have in common. FillPoly gives it the
; address of 8 bytes in place of a PixPat.
;
; PROCEDURE FillCPoly(poly: PolyHandle; pat: PixPatHandle)
;
; In:    8(SP).L  the polygon
;        4(SP).L  the PixPat
;        (A5).L   address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   FILLCPOLY
; Apple: QuickDraw/Polygons.a:201-234
;---------------------------------------------------------------------------------------------------
FILLCPOLY:
        MOVEQ     #1,D0                         ; the pattern is a PixPat
SHARE_FramePoly:
        ; In: D0.W = 1 for a PixPat, 0 for the address of 8 bytes.
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEQ     #fill,D0
CallPoly:
        ; The end of all polygon routines, with the verb in D0.
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; polygon
        ; Put the verb above the polygon on the stack. The stack then has the arguments of StdPoly.
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; The address of StdPoly comes from its place in the trap table. Thus a patch of the
        ; _StdPoly trap also has an effect here.
        MOVEA.L   JStdPoly,A0                   ; does not change the Z flag
        BEQ.S     FILLCPOLY.USESTD              ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
FILLCPOLY.USESTD:
        JMP       (A0)
