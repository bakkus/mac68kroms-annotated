; StdRect.s
; The standard routine for rectangles
;
; This introduction is about the 14 files from StdRect.s to PutRect.s.
;
; These files draw rectangles, and have the calls that calculate with them. They are also a short
; example for the path of a QuickDraw call. The introduction of InitCursor.s has the steps of this
; path.
;
; THE RECTANGLE. A Rect has 4 words: top, left, bottom, right. The coordinates are lines between the
; pixels. Thus the pixels at the bottom and right coordinates are not in the rectangle. It is empty
; if the bottom is not below the top, or the right side is not to the right of the left side.
;
; HOW A RECTANGLE IS DRAWN. FrameRect, PaintRect, EraseRect, InvertRect and FillRect only select a
; verb. FillRect also copies its pattern into fillPat of the port. CallRect calls the rectangle
; routine of the port, or StdRect if grafProcs is 0. StdRect records the rectangle in an open
; picture. Then it draws:
;
;     frame         PutRect adds the 4 corners to an open region. FrRect draws the outline: 4
;                   rectangles, or 1 if the pen is large
;     other verbs   PushVerb gives the mode and the pattern, and DrawRect draws the area
;
; FrRect and DrawRect call RgnBlt. They give it the bitmap of the port as source and as destination,
; because a pattern has no source.
;
; FOR OTHER FILES. PushVerb gives the mode and the pattern for all shapes. RSect calculates the
; intersection of any number of rectangles. For example, DrawLine calls it with the rectangle of the
; line, the bitmap and the boxes of the clip regions. The Z flag is set if the result is empty.
;
; THE CALCULATIONS. The calls from SetRect to PtInRect do not use the port. An empty rectangle has
; not the same effect in all of them. SectRect gives 4 zeros if the 2 rectangles do not intersect.
; UnionRect also uses the coordinates of an empty rectangle. EqualRect compares only coordinates.

;---------------------------------------------------------------------------------------------------
; StdRect
;
; The standard routine for rectangles, the low-level routine below FrameRect, PaintRect and the
; others. It writes the rectangle into an open picture. Then it draws the frame or the area. A frame
; also goes into an open region.
;
; PROCEDURE StdRect(verb: GrafVerb; r: Rect)
;
; In:    8(SP).B  the verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:32-78
;---------------------------------------------------------------------------------------------------
StdRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    strVerb(A6),D7
        JSR       CheckPic(PC)                  ; A4 = the QuickDraw globals, A3 = the port, GT = write the picture
        BLE.S     StdRect.NOTPIC                ; no picture, or pnVis is less than -1: only draw
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; writes the pen or pattern data that changed
        MOVEQ     #picOpRect,D0
        ADD.W     D7,D0                         ; one opcode for each verb
        MOVE.B    D0,-(SP)
        MOVE.L    strRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdRect.NOTPIC:
        MOVE.L    strRect(A6),-(SP)             ; the argument for FrRect or DrawRect
        TST.B     D7                            ; zero: frame
        BNE.S     StdRect.NOTFR
        TST.L     rgnSave(A3)
        BEQ.S     StdRect.NOTRGN                ; no open region
        MOVE.L    strRect(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutRect(PC)                   ; add the 4 corners to the region
StdRect.NOTRGN:
        JSR       FrRect(PC)
        BRA.S     StdRect.GOHOME
StdRect.NOTFR:
        JSR       PushVerb(PC)                  ; pushes the mode and pattern for the verb
        JSR       DrawRect(PC)
StdRect.GOHOME:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
