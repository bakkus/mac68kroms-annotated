; FRMRECT.s
; Draws the outline of a rectangle with the pen of the port
; $01D406-$01D500
;
; The start of StdRect.s also tells about this file.
;
; FAULTS. DORECT has faults.

;---------------------------------------------------------------------------------------------------
; FRMRECT                                                                                   $01D406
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
; Apple: QuickDraw/Rects.a:561-641
;---------------------------------------------------------------------------------------------------
FRMRECT:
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
        BGE.S     FRMRECT.last                  ; the pen fills the full width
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
        BGE.S     FRMRECT.last                  ; the pen fills the full height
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
FRMRECT.last:
        BRA.S     FILLED                        ; draws the left part, or the full rectangle

;---------------------------------------------------------------------------------------------------
; DORECT                                                                                    $01D4C2
;
; Draws one part of the outline for FRMRECT, with the mode and pattern of the pen. If the pen mode
; is 0 to 7, the pattern bit is 0. StretchBits then uses the bitmap as the source, and not the
; pattern of the pen.
;
; A fault occurs if the pen mode is patXor and the highlight bit of HiliteMode is clear. StretchBits
; sets the bit at its end. Thus the first part of the outline gets the highlight color, and the
; other 3 parts invert. With 1 bit for each pixel, all 4 parts invert. Apple's later version saves
; HiliteMode around each part.
;
; In:    A6    the frame of FRMRECT, with the rectangle in frmPart
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Name:  Apple, Rects.m.a:320
; Apple: QuickDraw/Rects.a:648. Later: it saves HiliteMode
;---------------------------------------------------------------------------------------------------
DORECT:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A1
        PEA       portBits(A1)                  ; source bitmap = destination bitmap
        CLR.L     -(SP)                         ; no mask bitmap
        PEA       portBits(A1)
        PEA       -frmPart(A6)                  ; source rectangle = destination rectangle
        CLR.L     -(SP)                         ; no mask rectangle
        PEA       -frmPart(A6)
        MOVE.W    pnMode(A1),-(SP)
        PEA       pnPat(A1)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)
        CLR.W     -(SP)                         ; the source is not a color font
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
        RTS
FILLED:
        ; The end of FRMRECT: draw the last part and return.
        BSR.S     DORECT
GOHOME_FrRect:
        UNLK      A6
        RTD       #4
