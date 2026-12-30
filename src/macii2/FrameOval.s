; FrameOval.s
; The calls that draw ovals
; $025002-$025048
;
; The start of DrawArc.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameOval                                                                                 $025002
;
; Draws the outline of an oval with the pen. Trap $A8B7.
;
; In:    4(SP).L  address of the rectangle around the oval
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:84-92
;---------------------------------------------------------------------------------------------------
FrameOval:
        MOVEQ     #frame,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; PaintOval                                                                                 $025006
;
; Fills an oval with the pattern and the mode of the pen. Trap $A8B8.
;
; In:    the same as FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:99-101
;---------------------------------------------------------------------------------------------------
PaintOval:
        MOVEQ     #paint,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; EraseOval                                                                                 $02500A
;
; Fills an oval with the background pattern. Trap $A8B9.
;
; In:    the same as FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:108-110
;---------------------------------------------------------------------------------------------------
EraseOval:
        MOVEQ     #erase,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; InvertOval                                                                                $02500E
;
; Inverts all pixels in an oval. If HiliteMode bit 7 is 0, it can highlight the oval, as InvertRect.
; Trap $A8BA.
;
; In:    the same as FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:117-119
;---------------------------------------------------------------------------------------------------
InvertOval:
        MOVEQ     #invert,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; FillOval                                                                                  $025012
;
; Fills an oval with a pattern of the caller. The code continues in FILLCOVAL, where D0 = 0 tells
; that the pattern is the address of 8 bytes, and not a PixPat.
;
; PROCEDURE FillOval(r: Rect; pat: Pattern)
;
; In:    8(SP).L  address of the rectangle around the oval
;        4(SP).L  address of the pattern, 8 bytes
;        (A5).L  address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Ovals.a:175
;---------------------------------------------------------------------------------------------------
FillOval:
        MOVEQ     #0,D0                         ; a pattern of 8 bytes
        BRA.S     SHARE_FrameOval

;---------------------------------------------------------------------------------------------------
; FILLCOVAL                                                                                 $025016
;
; Fills an oval with a color pattern.
;
; PROCEDURE FillCOval(r: Rect; ppat: PixPatHandle)
;
; FillOval comes in at $025018 with D0 = 0. SETFILLPAT puts the pattern into the port, and then the
; verb is fill. CallOval is the common part of all 6 entries.
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  handle of the pattern. For FillOval: address of the pattern, 8 bytes
;        (A5).L   address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Ovals.a:184-216
;---------------------------------------------------------------------------------------------------
FILLCOVAL:
        MOVEQ     #1,D0                         ; a PixPat
SHARE_FrameOval:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEQ     #fill,D0                      ; verb
CallOval:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)                      ; the arguments of StdOval: the verb and the rectangle
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdOval,A0                   ; StdOval in the trap table
        BEQ.S     FILLCOVAL.USESTD              ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
FILLCOVAL.USESTD:
        JMP       (A0)                          ; it returns to the caller of the trap
