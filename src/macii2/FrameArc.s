; FrameArc.s
; The calls that draw arcs
; $0250E6-$025130
;
; The start of DrawArc.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameArc                                                                                  $0250E6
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
; PaintArc                                                                                  $0250EA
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
; EraseArc                                                                                  $0250EE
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
; InvertArc                                                                                 $0250F2
;
; Inverts all pixels in a wedge of an oval. If HiliteMode bit 7 is 0, it can highlight the wedge, as
; InvertRect. Trap $A8C1.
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
; FillArc                                                                                   $0250F6
;
; Fills a wedge of an oval with a pattern of the caller. The code continues in FILLCARC, where D0 =
; 0 tells that the pattern is the address of 8 bytes, and not a PixPat.
;
; PROCEDURE FillArc(r: Rect; startAngle, arcAngle: INTEGER; pat: Pattern)
;
; In:    12(SP).L  address of the rectangle around the full oval
;        10(SP).W  startAngle in degrees, 0 = up
;        8(SP).W   arcAngle in degrees, positive = clockwise
;        4(SP).L   address of the pattern, 8 bytes
;        (A5).L  address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Arcs.a:178
;---------------------------------------------------------------------------------------------------
FillArc:
        MOVEQ     #0,D0                         ; a pattern of 8 bytes
        BRA.S     SHARE_FrameArc

;---------------------------------------------------------------------------------------------------
; FILLCARC                                                                                  $0250FA
;
; Fills a wedge of an oval with a color pattern.
;
; PROCEDURE FillCArc(r: Rect; startAngle, arcAngle: INTEGER; ppat: PixPatHandle)
;
; FillArc comes in at $0250FC with D0 = 0. SETFILLPAT puts the pattern into the port, and then the
; verb is fill. CallArc is the common part of all 6 entries.
;
; In:    12(SP).L  address of the rectangle around the full oval
;        10(SP).W  startAngle in degrees, 0 = up
;        8(SP).W   arcAngle in degrees, positive = clockwise
;        4(SP).L   handle of the pattern. For FillArc: address of the pattern, 8 bytes
;        (A5).L    address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Arcs.a:186-219
;---------------------------------------------------------------------------------------------------
FILLCARC:
        MOVEQ     #1,D0                         ; a PixPat
SHARE_FrameArc:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEQ     #fill,D0                      ; verb
CallArc:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D1                      ; the 2 angles
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)                      ; the arguments of StdArc: the verb, the rectangle and the angles
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdArc,A0                    ; StdArc in the trap table
        BEQ.S     FILLCARC.USESTD               ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
FILLCARC.USESTD:
        JMP       (A0)                          ; it returns to the caller of the trap
