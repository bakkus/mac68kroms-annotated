; FrameOval.s
; The calls that draw ovals
;
; The start of FrameRoundRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameOval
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
; PaintOval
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
; EraseOval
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
; InvertOval
;
; Inverts all pixels in an oval. Trap $A8BA.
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
; FillOval
;
; Fills an oval with a pattern that the caller gives. Trap $A8BB. The pattern goes into the port, as
; in FillRoundRect. Then the code goes on into CallOval.
;
; In:    4(SP).L  address of the pattern
;        8(SP).L  address of the rectangle around the oval
;        (A5).L   address of the QuickDraw globals
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:126-136
;---------------------------------------------------------------------------------------------------
FillOval:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        NOP                                     ; a branch to CallOval in Apple's source, as in FillRoundRect

;---------------------------------------------------------------------------------------------------
; CallOval
;
; Calls the oval routine of the current port, in the same way as CallRRect: ovalProc(verb, r), or
; StdOval from the trap table.
;
; In:    D0.B     the verb
;        4(SP).L  the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, Ovals.m.a:159
; Apple: QuickDraw/Classic/Ovals.m.a:159-172
;---------------------------------------------------------------------------------------------------
CallOval:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdOval,A0                   ; StdOval in the trap table
        BEQ.S     CallOval.USESTD               ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
CallOval.USESTD:
        JMP       (A0)                          ; it returns to the caller of the trap
