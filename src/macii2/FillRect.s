; FillRect.s
; The calls that draw rectangles
; $01D37C-$01D3C2
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FillRect                                                                                  $01D37C
;
; Fills a rectangle with a pattern, in the mode patCopy. The pattern becomes the fill pattern of the
; port.
;
; PROCEDURE FillRect(r: Rect; pat: Pattern)
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  address of the pattern
;        (A5).L  address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:435-458
; Map:   FILLRECT
;---------------------------------------------------------------------------------------------------
FillRect:
        MOVEQ     #0,D0                         ; an old pattern
        BRA.S     SHARE_FillRect

;---------------------------------------------------------------------------------------------------
; FILLCRECT                                                                                 $01D380
;
; Fills a rectangle with a PixPat, in the mode patCopy. The PixPat becomes the fill pattern of the
; port. FillRect also continues here.
;
; PROCEDURE FillCRect(r: Rect; ppat: PixPatHandle)
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  handle of the PixPat
;        (A5).L  address of the QuickDraw globals
; Out:   the fill pattern of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:450-458
; Map:   FILLCRECT
;---------------------------------------------------------------------------------------------------
FILLCRECT:
        MOVEQ     #1,D0                         ; a PixPat
SHARE_FillRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVE.L    A1,-(SP)                      ; the rectangle stays below for CallRect
        JSR       ([$1A8C.W,ZA0,ZA0.W])         ; trap $AB23: SETFILLPAT
        MOVEQ     #fill,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; FrameRect                                                                                 $01D394
;
; Draws the outline of a rectangle with the pen, on the inside of its sides.
;
; PROCEDURE FrameRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:465-467
;---------------------------------------------------------------------------------------------------
FrameRect:
        MOVEQ     #frame,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; PaintRect                                                                                 $01D398
;
; Fills a rectangle with the mode and the pattern of the pen.
;
; PROCEDURE PaintRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:474-476
;---------------------------------------------------------------------------------------------------
PaintRect:
        MOVEQ     #paint,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; EraseRect                                                                                 $01D39C
;
; Fills a rectangle with the background pattern of the port.
;
; PROCEDURE EraseRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:483-485
;---------------------------------------------------------------------------------------------------
EraseRect:
        MOVEQ     #erase,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; InvertRect                                                                                $01D3A0
;
; Inverts all pixels of a rectangle. If bit 7 of HiliteMode is 0 and a pixel has 2 bits or more, it
; highlights the rectangle. Then the background color and the highlight color change places, and all
; other pixels stay (ColorMap). It continues at CallRect.
;
; PROCEDURE InvertRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Rects.a:492-517
;---------------------------------------------------------------------------------------------------
InvertRect:
        MOVEQ     #invert,D0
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
        BEQ.S     InvertRect.USESTD             ; use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
InvertRect.USESTD:
        JMP       (A0)
