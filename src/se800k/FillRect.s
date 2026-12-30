; FillRect.s
; The calls that draw rectangles
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FillRect
;
; Fills a rectangle with a pattern of the caller. The pattern goes into fillPat of the port, where
; StdRect finds it.
;
; PROCEDURE FillRect(r: Rect; pat: Pattern)
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  address of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:121-136
;---------------------------------------------------------------------------------------------------
FillRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1                      ; remove the pattern: the stack is then the same as for FrameRect
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; FrameRect
;
; Draws the outline of a rectangle with the pen, on the inside of its sides.
;
; PROCEDURE FrameRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:144-146
;---------------------------------------------------------------------------------------------------
FrameRect:
        MOVEQ     #frame,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; PaintRect
;
; Fills a rectangle with the mode and the pattern of the pen.
;
; PROCEDURE PaintRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:153-155
;---------------------------------------------------------------------------------------------------
PaintRect:
        MOVEQ     #paint,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; EraseRect
;
; Fills a rectangle with the background pattern of the port.
;
; PROCEDURE EraseRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:162-164
;---------------------------------------------------------------------------------------------------
EraseRect:
        MOVEQ     #erase,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; InvertRect
;
; Inverts all pixels of a rectangle. It continues at CallRect.
;
; PROCEDURE InvertRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:171-173
;---------------------------------------------------------------------------------------------------
InvertRect:
        MOVEQ     #invert,D0
        NOP                                     ; Apple's source has BRA.S CallRect here. A short branch to the next instruction is not possible

;---------------------------------------------------------------------------------------------------
; CallRect
;
; Puts the verb below the rectangle on the stack, and jumps to the rectangle routine of the port. If
; the port has none, it uses StdRect.
;
; In:    D0.B  the verb
;        4(SP).L  address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none. The rectangle routine goes back to the caller of FrameRect or the others
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:183-196
;---------------------------------------------------------------------------------------------------
CallRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; rectangle
        MOVE.B    D0,-(SP)                      ; the first argument of StdRect
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    grafProcs(A0),D0              ; sets Z if it is nil
        ; JStdRect is the entry of _StdRect in the trap table. Thus a patch of that trap also works
        ; here. MOVEA does not change Z.
        MOVEA.L   JStdRect,A0
        BEQ.S     CallRect.USESTD               ; use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
CallRect.USESTD:
        JMP       (A0)
