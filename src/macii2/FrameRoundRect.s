; FrameRoundRect.s
; The calls that draw round rectangles
; $021328-$021372
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrameRoundRect                                                                            $021328
;
; Draws the outline of a round rectangle with the pen. Trap $A8B0.
;
; In:    4(SP).W  height of the corner ovals
;        6(SP).W  width of the corner ovals
;        8(SP).L  address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:91-100
;---------------------------------------------------------------------------------------------------
FrameRoundRect:
        MOVEQ     #frame,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; PaintRoundRect                                                                            $02132C
;
; Fills a round rectangle with the pattern and the mode of the pen. Trap $A8B1.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:107-109
;---------------------------------------------------------------------------------------------------
PaintRoundRect:
        MOVEQ     #paint,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; EraseRoundRect                                                                            $021330
;
; Fills a round rectangle with the background pattern. Trap $A8B2.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:116-118
;---------------------------------------------------------------------------------------------------
EraseRoundRect:
        MOVEQ     #erase,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; InvertRoundRect                                                                           $021334
;
; Inverts all pixels in a round rectangle. If HiliteMode bit 7 is 0, it can highlight the area, as
; InvertRect. Trap $A8B3.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:125-127
;---------------------------------------------------------------------------------------------------
InvertRoundRect:
        MOVEQ     #invert,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; FillRoundRect                                                                             $021338
;
; Fills a round rectangle with a pattern of the caller. The code continues in FILLCROUNDRECT, where
; D0 = 0 tells that the pattern is the address of 8 bytes, and not a PixPat.
;
; PROCEDURE FillRoundRect(r: Rect; ovalWidth, ovalHeight: INTEGER; pat: Pattern)
;
; In:    $C(SP).L  address of the rectangle
;        $A(SP).W  width of the corner ovals
;        8(SP).W   height of the corner ovals
;        4(SP).L   address of the pattern, 8 bytes
;        (A5).L    address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/RRects.a:182-184
;---------------------------------------------------------------------------------------------------
FillRoundRect:
        MOVEQ     #0,D0                         ; a pattern of 8 bytes
        BRA.S     SHARE_FrameRoundRect

;---------------------------------------------------------------------------------------------------
; FILLCROUNDRECT                                                                            $02133C
;
; Fills a round rectangle with a color pattern of the caller. The pattern goes into the port,
; because the standard routines have no argument for it. Then the code goes on into CallRRect.
;
; SHARE_FrameRoundRect is the part that this routine and FillRoundRect have in common. FillRoundRect
; gives it the address of 8 bytes in place of a PixPat.
;
; PROCEDURE FillCRoundRect(r: Rect; ovWd, ovHt: INTEGER; pat: PixPatHandle)
;
; In:    4(SP).L  the PixPat
;        8(SP).W  height of the corner ovals
;        $A(SP).W width of the corner ovals
;        $C(SP).L address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   FILLCROUNDRECT
; Apple: QuickDraw/RRects.a:191-227
;---------------------------------------------------------------------------------------------------
FILLCROUNDRECT:
        MOVEQ     #1,D0                         ; the pattern is a PixPat
SHARE_FrameRoundRect:
        ; In: D0.W = 1 for a PixPat, 0 for the address of 8 bytes.
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEQ     #fill,D0
CallRRect:
        ; The end of all round rectangle routines, with the verb in D0. It puts the verb above the
        ; rectangle on the stack and jumps to the routine of the port. The stack then has the
        ; arguments of StdRRect.
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D1                      ; the 2 oval sizes
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdRRect,A0                  ; StdRRect in the trap table
        BEQ.S     FILLCROUNDRECT.USESTD         ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
FILLCROUNDRECT.USESTD:
        JMP       (A0)                          ; it returns to the caller of the trap
