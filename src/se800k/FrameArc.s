; FrameArc.s
; The calls that draw arcs
;
; The start of FrameRoundRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameArc
;
; Draws a part of the outline of an oval with the pen. Trap $A8BE.
;
; In:    4(SP).W  arcAngle in degrees, positive = clockwise
;        6(SP).W  startAngle in degrees, 0 = up
;        8(SP).L  address of the rectangle around the full oval
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:85-93
;---------------------------------------------------------------------------------------------------
FrameArc:
        MOVEQ     #frame,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; PaintArc
;
; Fills a wedge of an oval with the pattern and the mode of the pen. Trap $A8BF.
;
; In:    the same as FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:100-102
;---------------------------------------------------------------------------------------------------
PaintArc:
        MOVEQ     #paint,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; EraseArc
;
; Fills a wedge of an oval with the background pattern. Trap $A8C0.
;
; In:    the same as FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:109-111
;---------------------------------------------------------------------------------------------------
EraseArc:
        MOVEQ     #erase,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; InvertArc
;
; Inverts all pixels in a wedge of an oval. Trap $A8C1.
;
; In:    the same as FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:118-120
;---------------------------------------------------------------------------------------------------
InvertArc:
        MOVEQ     #invert,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; FillArc
;
; Fills a wedge of an oval with a pattern that the caller gives. Trap $A8C2. The pattern goes into
; the port, as in FillRoundRect. Then the code goes on into CallArc.
;
; In:    4(SP).L  address of the pattern
;        8(SP).W  arcAngle
;        $A(SP).W startAngle
;        $C(SP).L address of the rectangle around the full oval
;        (A5).L   address of the QuickDraw globals
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:127-136
;---------------------------------------------------------------------------------------------------
FillArc:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        NOP                                     ; a branch to CallArc in Apple's source, as in FillRoundRect

;---------------------------------------------------------------------------------------------------
; CallArc
;
; Calls the arc routine of the current port, in the same way as CallRRect: arcProc(verb, r,
; startAngle, arcAngle), or StdArc from the trap table.
;
; In:    D0.B     the verb
;        4(SP).L  the start angle and the arc angle
;        8(SP).L  the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, Arcs.m.a:157
; Apple: QuickDraw/Classic/Arcs.m.a:157-171
;---------------------------------------------------------------------------------------------------
CallArc:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D1                      ; the 2 angles
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdArc,A0                    ; StdArc in the trap table
        BEQ.S     CallArc.USESTD                ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
CallArc.USESTD:
        JMP       (A0)                          ; it returns to the caller of the trap
