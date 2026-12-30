; FrRect.s
; Draws the outline of a rectangle with the pen of the port
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrRect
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
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:233-335
;---------------------------------------------------------------------------------------------------
FrRect:
        LINK.W    A6,#-frmPart
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        TST.W     pnVis(A0)
        BLT.W     GOHOME_FrRect                 ; HidePen is active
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
; DORECT
;
; Draws one part of the outline for FrRect, with the mode and pattern of the pen. A source mode in
; the pen has the same effect as in PushVerb.
;
; In:    A6    the frame of FrRect, with the rectangle in frmPart
;        (A5).L  address of the QuickDraw globals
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
; FILLED
;
; The end of FrRect. It draws the last part of the outline, or the full rectangle if the pen is
; large.
;
; In:    A6    the frame of FrRect, with the rectangle in frmPart
;        (A5).L  address of the QuickDraw globals
; Out:   goes back to the caller of FrRect
; Uses:  A0, A1. The UNLK gives back the A6 of the caller of FrRect.
; Name:  Apple, Rects.m.a:334
; Apple: QuickDraw/Classic/Rects.m.a:334-335
;---------------------------------------------------------------------------------------------------
FILLED:
        BSR.S     DORECT
GOHOME_FrRect:
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
