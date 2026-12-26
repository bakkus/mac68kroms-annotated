; 0145EE-QDRects.s
; QuickDraw: rectangles (Rects.a)
; $0145EE-$0149F4
;
; This file draws rectangles, and has the calls that calculate with them. It is also a short example
; for the path of a QuickDraw call. The introduction of 0129FC-QDUtil.s has the steps of this path.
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
; FrRect and DrawRect call RgnBlt (0149F4-QDBitBlt.s). They give it the bitmap of the port as source
; and as destination, because a pattern has no source.
;
; FOR OTHER FILES. PushVerb gives the mode and the pattern for all shapes. RSect calculates the
; intersection of any number of rectangles. For example, DrawLine calls it with the rectangle of the
; line, the bitmap and the boxes of the clip regions. The Z flag is set if the result is empty.
;
; THE CALCULATIONS. The calls from SetRect to PtInRect do not use the port. An empty rectangle has
; not the same effect in all of them. SectRect gives 4 zeros if the 2 rectangles do not intersect.
; UnionRect also uses the coordinates of an empty rectangle. EqualRect compares only coordinates.
;
; FAULTS. PushVerb and PutRect have a fault. That of PutRect is the one of PutLine.

;---------------------------------------------------------------------------------------------------
; StdRect                                                                                   $0145EE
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
        BLE.S     StdRect.draw                  ; no picture, or a program hid the pen one more time: only draw
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; writes the pen or pattern data that changed
        MOVEQ     #picOpRect,D0
        ADD.W     D7,D0                         ; one opcode for each verb
        MOVE.B    D0,-(SP)
        MOVE.L    strRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdRect.draw:
        MOVE.L    strRect(A6),-(SP)             ; the argument for FrRect or DrawRect
        TST.B     D7                            ; zero: frame
        BNE.S     StdRect.area
        TST.L     rgnSave(A3)
        BEQ.S     StdRect.frame                 ; no open region
        MOVE.L    strRect(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutRect(PC)                   ; add the 4 corners to the region
StdRect.frame:
        JSR       FrRect(PC)
        BRA.S     StdRect.exit
StdRect.area:
        JSR       PushVerb(PC)                  ; pushes the mode and pattern for the verb
        JSR       DrawRect(PC)
StdRect.exit:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PushVerb                                                                                  $014650
;
; Pushes the transfer mode and the pattern for a verb. The standard routines for all shapes use it.
; It does not test the mode of the pen. With a source mode in the pen (0 to 7), RgnBlt uses the
; bitmap also as the source, and not the pattern. In a rectangle this has 4 effects:
;     0, 1, 7       no pixel changes
;     2, 3          the pixels become white
;     4             the pixels change to the opposite color
;     5, 6          the pixels become black
;
; These modes must not draw (Inside Macintosh I-169).
;
; In:    D7.B  the verb: 0 = frame, 1 = paint, 2 = erase, 3 = invert, 4 = fill
;        A3.L  the port
;        A4.L  the QuickDraw globals
; Out:   (SP).L  address of the pattern
;        4(SP).W  the mode
; Uses:  A0
; Apple: QuickDraw/Classic/Rects.m.a:82-117
;---------------------------------------------------------------------------------------------------
PushVerb:
        MOVEA.L   (SP)+,A0
        MOVE.W    #patCopy,-(SP)                ; the mode for erase and fill
        CMPI.B    #paint,D7
        BLE.S     PushVerb.pen                  ; frame or paint
        CMPI.B    #invert,D7
        BLT.S     PushVerb.erase                ; erase
        BEQ.S     PushVerb.invert
        PEA       fillPat(A3)                   ; fill
        BRA.S     PushVerb.exit
PushVerb.erase:
        PEA       bkPat(A3)
        BRA.S     PushVerb.exit
PushVerb.invert:
        ADDQ.W    #patXor-patCopy,(SP)
        PEA       black(A4)
        BRA.S     PushVerb.exit
PushVerb.pen:
        MOVE.W    pnMode(A3),(SP)               ; frame and paint use the mode and pattern of the pen
        PEA       pnPat(A3)
PushVerb.exit:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FillRect                                                                                  $014682
;
; Fills a rectangle with a pattern of the caller. The pattern goes into fillPat of the port, where
; StdRect finds it.
;
; PROCEDURE FillRect(r: Rect; pat: Pattern)
;
; In:    8(SP).L  address of the rectangle
;        4(SP).L  address of the pattern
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
; FrameRect                                                                                 $014698
;
; Draws the outline of a rectangle with the pen, on the inside of its sides.
;
; PROCEDURE FrameRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:144-146
;---------------------------------------------------------------------------------------------------
FrameRect:
        MOVEQ     #frame,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; PaintRect                                                                                 $01469C
;
; Fills a rectangle with the mode and the pattern of the pen.
;
; PROCEDURE PaintRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:153-155
;---------------------------------------------------------------------------------------------------
PaintRect:
        MOVEQ     #paint,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; EraseRect                                                                                 $0146A0
;
; Fills a rectangle with the background pattern of the port.
;
; PROCEDURE EraseRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:162-164
;---------------------------------------------------------------------------------------------------
EraseRect:
        MOVEQ     #erase,D0
        BRA.S     CallRect

;---------------------------------------------------------------------------------------------------
; InvertRect                                                                                $0146A4
;
; Inverts all pixels of a rectangle. It continues at CallRect.
;
; PROCEDURE InvertRect(r: Rect)
;
; In:    4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Rects.m.a:171-173
;---------------------------------------------------------------------------------------------------
InvertRect:
        MOVEQ     #invert,D0
        NOP                                     ; Apple's source has BRA.S CallRect here. A short branch to the next instruction is not possible

;---------------------------------------------------------------------------------------------------
; CallRect                                                                                  $0146A8
;
; Puts the verb below the rectangle on the stack, and jumps to the rectangle routine of the port. If
; the port has none, it uses StdRect.
;
; In:    D0.B  the verb
;        4(SP).L  address of the rectangle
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
        BEQ.S     CallRect.go                   ; use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
CallRect.go:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DrawRect                                                                                  $0146C8
;
; Fills a rectangle with a pattern, in the clip region and the visible region of the port.
;
; PROCEDURE DrawRect(r: Rect; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  address of the rectangle
;        8(SP).W  the transfer mode
;        4(SP).L  address of the pattern
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:199-229
;---------------------------------------------------------------------------------------------------
DrawRect:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        TST.W     pnVis(A1)
        BLT.S     DrawRect.exit                 ; HidePen is active
        PEA       portBits(A1)                  ; source bitmap = destination bitmap: a pattern has no source
        MOVE.L    (SP),-(SP)
        MOVE.L    drtRect(A6),-(SP)             ; source rectangle = destination rectangle
        MOVE.L    (SP),-(SP)
        MOVE.W    drtMode(A6),-(SP)
        MOVE.L    drtPat(A6),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)            ; no limit from the third region
        JSR       RgnBlt(PC)
DrawRect.exit:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #10,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrRect                                                                                    $014704
;
; Draws the outline of a rectangle with the pen of the port. It draws 4 rectangles that touch but do
; not overlap, because the mode patXor would show an overlap. If the pen fills the full rectangle,
; there is only 1 rectangle.
;
;     H1 H2    H3 H4
;     +--------+--+  V1
;     |  top   |  |
;     +--+-----+  |  V2
;     |  |     |  |
;     |  +-----+--+  V3
;     |  | bottom |
;     +--+--------+  V4
;
; In:    4(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:233-335
;---------------------------------------------------------------------------------------------------
FrRect:
        LINK.W    A6,#-frmPart
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        TST.W     pnVis(A0)
        BLT.W     FrRectExit                    ; HidePen is active
        MOVEA.L   frmRect(A6),A1
        MOVE.L    (A1)+,topLeft-frmPart(A6)
        MOVE.L    (A1)+,botRight-frmPart(A6)
        LEA       -frmPart(A6),A1
        MOVE.W    pnSize+h(A0),D2
        MOVE.W    left(A1),D0
        MOVE.W    D0,-frmH1(A6)
        ADD.W     D2,D0
        MOVE.W    D0,-frmH2(A6)
        MOVE.W    right(A1),D1
        MOVE.W    D1,-frmH4(A6)
        SUB.W     D2,D1
        MOVE.W    D1,-frmH3(A6)
        CMP.W     D1,D0
        BGE.S     FrRect.last                   ; the pen fills the full width
        MOVE.W    pnSize+v(A0),D2
        MOVE.W    top(A1),D0
        MOVE.W    D0,-frmV1(A6)
        ADD.W     D2,D0
        MOVE.W    D0,-frmV2(A6)
        MOVE.W    bottom(A1),D1
        MOVE.W    D1,-frmV4(A6)
        SUB.W     D2,D1
        MOVE.W    D1,-frmV3(A6)
        CMP.W     D1,D0
        BGE.S     FrRect.last                   ; the pen fills the full height
        ; Top: H1 to H3, V1 to V2.
        MOVE.W    -frmH1(A6),left-frmPart(A6)
        MOVE.W    -frmH3(A6),right-frmPart(A6)
        MOVE.W    -frmV1(A6),top-frmPart(A6)
        MOVE.W    -frmV2(A6),bottom-frmPart(A6)
        BSR.S     DORECT
        ; Right: H3 to H4, V1 to V3. The top stays the same.
        MOVE.W    -frmH3(A6),left-frmPart(A6)
        MOVE.W    -frmH4(A6),right-frmPart(A6)
        MOVE.W    -frmV3(A6),bottom-frmPart(A6)
        BSR.S     DORECT
        ; Bottom: H2 to H4, V3 to V4. The right side stays the same.
        MOVE.W    -frmH2(A6),left-frmPart(A6)
        MOVE.W    -frmV3(A6),top-frmPart(A6)
        MOVE.W    -frmV4(A6),bottom-frmPart(A6)
        BSR.S     DORECT
        ; Left: H1 to H2, V2 to V3 and the corner below. The bottom stays the same.
        MOVE.W    -frmH1(A6),left-frmPart(A6)
        MOVE.W    -frmH2(A6),right-frmPart(A6)
        MOVE.W    -frmV2(A6),top-frmPart(A6)
FrRect.last:
        BRA.S     FILLED                        ; draws the left part, or the full rectangle

;---------------------------------------------------------------------------------------------------
; DORECT                                                                                    $0147C0
;
; Draws one part of the outline for FrRect, with the mode and pattern of the pen. A source mode in
; the pen has the same effect as in PushVerb.
;
; In:    A6    the frame of FrRect, with the rectangle in frmPart
; Out:   none
; Uses:  A0, A1
; Name:  Apple, Rects.m.a:320
; Apple: QuickDraw/Classic/Rects.m.a:320-332
;---------------------------------------------------------------------------------------------------
DORECT:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        PEA       portBits(A1)                  ; source bitmap = destination bitmap
        MOVE.L    (SP),-(SP)
        PEA       -frmPart(A6)                  ; source rectangle = destination rectangle
        MOVE.L    (SP),-(SP)
        MOVE.W    pnMode(A1),-(SP)
        PEA       pnPat(A1)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)
        JSR       RgnBlt(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; FILLED                                                                                    $0147EA
;
; The end of FrRect. It draws the last part of the outline, or the full rectangle if the pen is
; large.
;
; In:    A6    the frame of FrRect, with the rectangle in frmPart
; Out:   goes back to the caller of FrRect
; Uses:  A0, A1. The UNLK gives back the A6 of the caller of FrRect.
; Name:  Apple, Rects.m.a:334
; Apple: QuickDraw/Classic/Rects.m.a:334-335
;---------------------------------------------------------------------------------------------------
FILLED:
        BSR.S     DORECT
FrRectExit:
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; SetRect                                                                                   $0147F2
;
; Makes a rectangle from its 4 sides.
;
; PROCEDURE SetRect(VAR r: Rect; left, top, right, bottom: INTEGER)
;
; In:    12(SP).L  address of the rectangle
;        10(SP).W  left
;        8(SP).W  top
;        6(SP).W  right
;        4(SP).W  bottom
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:339-351
;---------------------------------------------------------------------------------------------------
SetRect:
        MOVEA.L   (SP)+,A0
        ; Pascal pushes left before top and right before bottom. Thus each pair on the stack has the
        ; same order as in a Rect.
        MOVE.L    (SP)+,D1                      ; bottom and right
        MOVE.L    (SP)+,D0                      ; top and left
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)+
        MOVE.L    D1,(A1)+
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EqualRect                                                                                 $014800
;
; Tells if 2 rectangles have the same 4 coordinates. Two empty rectangles with different coordinates
; are not equal.
;
; FUNCTION EqualRect(rect1, rect2: Rect): BOOLEAN
;
; In:    8(SP).L  address of rect1
;        4(SP).L  address of rect2
; Out:   12(SP).B  1 = equal, 0 = different
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:355-373
;---------------------------------------------------------------------------------------------------
EqualRect:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        CMPM.L    (A0)+,(A1)+                   ; top and left
        BNE.S     EqualRect.different
        CMPM.L    (A0)+,(A1)+                   ; bottom and right
        BNE.S     EqualRect.different
        MOVE.B    #1,(SP)
        BRA.S     EqualRect.exit
EqualRect.different:
        CLR.B     (SP)
EqualRect.exit:
        MOVE.L    D0,-(SP)                      ; put the return address back
        RTS

;---------------------------------------------------------------------------------------------------
; EmptyRect                                                                                 $01481A
;
; Tells if a rectangle contains no pixels: the bottom is not below the top, or the right side is not
; to the right of the left side.
;
; FUNCTION EmptyRect(r: Rect): BOOLEAN
;
; In:    4(SP).L  address of the rectangle
; Out:   8(SP).B  1 = empty, 0 = not empty
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:377-395
;---------------------------------------------------------------------------------------------------
EmptyRect:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (A0)+,D0                      ; top
        MOVE.W    (A0)+,D1                      ; left
        CMP.W     (A0)+,D0                      ; bottom
        BGE.S     EmptyRect.empty
        CMP.W     (A0)+,D1                      ; right
        BGE.S     EmptyRect.empty
        CLR.B     (SP)
        BRA.S     EmptyRect.exit
EmptyRect.empty:
        MOVE.B    #1,(SP)
EmptyRect.exit:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; OffsetRect                                                                                $014834
;
; Moves a rectangle. Its size does not change.
;
; PROCEDURE OffsetRect(VAR r: Rect; dh, dv: INTEGER)
;
; In:    8(SP).L  address of the rectangle
;        6(SP).W  horizontal distance
;        4(SP).W  vertical distance
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:399-412
;---------------------------------------------------------------------------------------------------
OffsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; vertical
        MOVE.W    (SP)+,D0                      ; horizontal
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+                      ; top
        ADD.W     D0,(A1)+                      ; left
        ADD.W     D1,(A1)+                      ; bottom
        ADD.W     D0,(A1)+                      ; right
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; InsetRect                                                                                 $014846
;
; Moves each side of a rectangle to its center. A negative distance makes the rectangle larger.
;
; The routine does not examine the result. If the distance is more than half of the size, the sides
; go past each other. Apple's source has the same instructions.
;
; PROCEDURE InsetRect(VAR r: Rect; dh, dv: INTEGER)
;
; In:    8(SP).L  address of the rectangle
;        6(SP).W  horizontal distance
;        4(SP).W  vertical distance
; Out:   the rectangle
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:415-429
;---------------------------------------------------------------------------------------------------
InsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; vertical
        MOVE.W    (SP)+,D0                      ; horizontal
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+                      ; top
        ADD.W     D0,(A1)+                      ; left
        SUB.W     D1,(A1)+                      ; bottom
        SUB.W     D0,(A1)+                      ; right
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SectRect                                                                                  $014858
;
; Calculates the rectangle that 2 rectangles have in common.
;
; FUNCTION SectRect(src1, src2: Rect; VAR dstRect: Rect): BOOLEAN
;
; In:    12(SP).L  address of src1
;        8(SP).L  address of src2
;        4(SP).L  address of the result. It can be the same as src1 or src2
; Out:   16(SP).B  1 = they intersect, 0 = they do not
;        the result, or 4 zeros if they do not intersect
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Rects.m.a:433-461
;---------------------------------------------------------------------------------------------------
SectRect:
        LINK.W    A6,#0
        MOVE.L    srtSrc1(A6),-(SP)
        MOVE.L    srtSrc2(A6),-(SP)
        MOVE.W    #2,-(SP)                      ; number of rectangles
        MOVE.L    srtDstRect(A6),-(SP)
        BSR.S     RSect                         ; Z set = empty
        SNE       srtResult(A6)                 ; $FF if it is not empty
        NEG.B     srtResult(A6)                 ; $FF becomes 1, the value of TRUE in Pascal
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #12,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RSect                                                                                     $014880
;
; Calculates the rectangle that any number of rectangles have in common. The drawing routines use it
; to find the area that can show. The caller pushes the addresses, then their number, then the
; address of the result. RSect removes them all.
;
; In:    10(SP)  the addresses of the rectangles, 4 bytes each
;        8(SP).W  number of rectangles
;        4(SP).L  address of the result. It can be the same as a source
; Out:   Z     set = empty, clear = not empty
;        the result, or 4 zeros if it is empty
; Uses:  D0, A0
; Name:  Apple, Rects.m.a:477
; Apple: QuickDraw/Classic/Rects.m.a:477-524
;---------------------------------------------------------------------------------------------------
RSect:
        LINK.W    A6,#0
        MOVEM.L   D1-D4/A1,-(SP)
        LEA       rstCount(A6),A1               ; the number, with the addresses after it
        MOVE.W    (A1)+,D0
        BLE.S     RSect.empty                   ; no rectangles: empty
        MOVEA.L   (A1)+,A0
        MOVEM.W   (A0)+,D1-D4                   ; D1 = top, D2 = left, D3 = bottom, D4 = right
        SUBQ.W    #1,D0
        BRA.S     RSect.checkEmpty              ; examine if the first one is empty
RSect.nextRect:
        MOVEA.L   (A1)+,A0
        CMP.W     (A0)+,D1                      ; keep the larger top
        BGE.S     RSect.topDone
        MOVE.W    top-2(A0),D1
RSect.topDone:
        CMP.W     (A0)+,D2                      ; keep the larger left side
        BGE.S     RSect.leftDone
        MOVE.W    left-4(A0),D2
RSect.leftDone:
        CMP.W     (A0)+,D3                      ; keep the smaller bottom
        BLE.S     RSect.bottomDone
        MOVE.W    bottom-6(A0),D3
RSect.bottomDone:
        CMP.W     (A0)+,D4                      ; keep the smaller right side
        BLE.S     RSect.checkEmpty
        MOVE.W    right-8(A0),D4
RSect.checkEmpty:
        CMP.W     D1,D3
        BLE.S     RSect.empty                   ; empty: stop immediately
        CMP.W     D2,D4
        BLE.S     RSect.empty
        DBF       D0,RSect.nextRect
        BRA.S     RSect.store
RSect.empty:
        CLR.W     D1                            ; each empty result is 0,0,0,0
        CLR.W     D2
        CLR.W     D3
        CLR.W     D4
RSect.store:
        MOVEA.L   rstDstRect(A6),A0
        MOVE.W    D1,(A0)+
        MOVE.W    D2,(A0)+
        MOVE.W    D3,(A0)+
        MOVE.W    D4,(A0)+
        MOVE.W    rstCount(A6),D0               ; number of rectangles
        LSL.W     #2,D0
        ADDQ.W    #6,D0                         ; D0 = number of argument bytes: 4 for each rectangle, and 6
        ; Bottom = top only if the result is empty. No instruction after this one changes Z. Thus
        ; the caller can branch immediately after the call.
        CMP.W     D1,D3
        MOVEM.L   (SP)+,D1-D4/A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; UnionRect                                                                                 $0148F4
;
; Calculates the smallest rectangle that contains 2 rectangles.
;
; The routine does not examine if a rectangle is empty. Thus an empty rectangle of 4 zeros adds the
; point 0,0 to the result.
;
; PROCEDURE UnionRect(src1, src2: Rect; VAR dstRect: Rect)
;
; In:    12(SP).L  address of src1
;        8(SP).L  address of src2
;        4(SP).L  address of the result. It can be the same as src1 or src2
; Out:   the result
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:527-560
;---------------------------------------------------------------------------------------------------
UnionRect:
        MOVEA.L   $C(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.W    (A0)+,D0                      ; the smaller top
        CMP.W     (A1)+,D0
        BLE.S     UnionRect.topDone
        MOVE.W    -2(A1),D0
UnionRect.topDone:
        SWAP      D0                            ; top in the high word
        MOVE.W    (A0)+,D0                      ; the smaller left side
        CMP.W     (A1)+,D0
        BLE.S     UnionRect.leftDone
        MOVE.W    -2(A1),D0
UnionRect.leftDone:
        MOVE.W    (A0)+,D1                      ; the larger bottom
        CMP.W     (A1)+,D1
        BGE.S     UnionRect.bottomDone
        MOVE.W    -2(A1),D1
UnionRect.bottomDone:
        SWAP      D1
        MOVE.W    (A0)+,D1                      ; the larger right side
        CMP.W     (A1)+,D1
        BGE.S     UnionRect.rightDone
        MOVE.W    -2(A1),D1
UnionRect.rightDone:
        MOVEA.L   4(SP),A0                      ; write the result at the end: it can be one of the sources
        MOVE.L    D0,(A0)+
        MOVE.L    D1,(A0)+
        BRA.S     RectExit12                    ; remove the arguments and return

;---------------------------------------------------------------------------------------------------
; Pt2Rect                                                                                   $014932
;
; Calculates the smallest rectangle that has 2 points as opposite corners.
;
; PROCEDURE Pt2Rect(pt1, pt2: Point; VAR dstRect: Rect)
;
; In:    12(SP).L  pt1
;        8(SP).L  pt2
;        4(SP).L  address of the rectangle
; Out:   the rectangle
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Rects.m.a:565-586
;---------------------------------------------------------------------------------------------------
Pt2Rect:
        MOVEA.L   4(SP),A0
        MOVE.W    12+h(SP),D0
        MOVE.W    8+h(SP),D1
        CMP.W     D0,D1
        BGE.S     Pt2Rect.horizSorted
        EXG       D0,D1
Pt2Rect.horizSorted:
        MOVE.W    D0,left(A0)
        MOVE.W    D1,right(A0)
        MOVE.W    12+v(SP),D0
        MOVE.W    8+v(SP),D1
        CMP.W     D0,D1
        BGE.S     Pt2Rect.vertSorted
        EXG       D0,D1
Pt2Rect.vertSorted:
        MOVE.W    D0,top(A0)
        MOVE.W    D1,bottom(A0)
RectExit12:
        MOVEA.L   (SP)+,A0                      ; UnionRect also ends here
        ADDA.W    #12,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PtInRect                                                                                  $014968
;
; Tells if a point is in a rectangle. A point on the top or left side is in it. A point on the
; bottom or right side is not.
;
; FUNCTION PtInRect(pt: Point; r: Rect): BOOLEAN
;
; In:    8(SP).L  the point
;        4(SP).L  address of the rectangle
; Out:   12(SP).B  1 = in the rectangle, 0 = not
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Rects.m.a:590-618
;---------------------------------------------------------------------------------------------------
PtInRect:
        LINK.W    A6,#0
        MOVEA.L   pirRect(A6),A0
        MOVE.W    pirPoint+h(A6),D0
        MOVE.W    pirPoint+v(A6),D1
        CLR.B     pirResult(A6)                 ; not in the rectangle
        CMP.W     (A0)+,D1                      ; top
        BLT.S     PtInRect.exit                 ; above it
        CMP.W     (A0)+,D0                      ; left
        BLT.S     PtInRect.exit                 ; to the left of it
        CMP.W     (A0)+,D1                      ; bottom
        BGE.S     PtInRect.exit                 ; on the bottom side or below it
        CMP.W     (A0)+,D0                      ; right
        BGE.S     PtInRect.exit                 ; on the right side or to the right of it
        ADDQ.B    #1,pirResult(A6)
PtInRect.exit:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutRect                                                                                   $014998
;
; Adds the 4 corners of a rectangle to the points of an open region. The corners are the inversion
; points of the rectangle.
;
; BLE compares the sizes as signed words. When the new index is more than 32767 and the size is not,
; the block does not become larger. When the size is more than 32767 and the new index is not, each
; call adds 1024 to the size. After at most 32 such calls, the size word becomes small again, and
; SetHSize makes the block small. Also, ADDA.W extends the sign of the index: from 32768, the points
; go before the start of the block. Thus the points can go out of the block.
;
; PROCEDURE PutRect(r: Rect; bufHandle: Handle; VAR index, size: INTEGER)
;
; In:    16(SP).L  address of the rectangle
;        12(SP).L  the handle of the points
;        8(SP).L  address of a word: the number of bytes in use
;        4(SP).L  address of a word: the size of the block
; Out:   the points in the block, and the 2 words
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:622-683
;---------------------------------------------------------------------------------------------------
PutRect:
        LINK.W    A6,#0
        MOVEA.L   prtIndex(A6),A0
        MOVEA.L   prtSize(A6),A1
        MOVEQ     #16,D0                        ; 4 points
        ADD.W     (A0),D0
        CMP.W     (A1),D0                       ; is the block large enough?
        BLE.S     PutRect.1
        ADDI.W    #1024,(A1)                    ; no: add space for 256 points
        ; SetHSize does not use D3 and A2. QuickDraw of 1984 has the same save (Rects.a:648). NewRgn,
        ; CopyRgn and SetRectRgn also save these 2 registers around such a call. Thus an older version
        ; of these routines possibly changed them.
        MOVEM.L   D3/A2,-(SP)
        MOVE.L    prtBuf(A6),-(SP)
        MOVE.W    (A1),-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D3/A2
        MOVEA.L   prtIndex(A6),A0
PutRect.1:
        MOVEA.L   prtBuf(A6),A1
        MOVEA.L   (A1),A1
        ADDA.W    (A0),A1                       ; extends the sign of the index
        ADDI.W    #16,(A0)                      ; the new number of bytes in use
        MOVEA.L   prtRect(A6),A0
        MOVE.L    topLeft(A0),(A1)+             ; top, left
        MOVE.W    top(A0),(A1)+                 ; top
        MOVE.W    right(A0),(A1)+               ; right
        MOVE.W    bottom(A0),(A1)+              ; bottom
        MOVE.W    left(A0),(A1)+                ; left
        MOVE.L    botRight(A0),(A1)+            ; bottom, right
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$10,SP
        JMP       (A0)
