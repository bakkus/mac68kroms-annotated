; MAPFIXPT.s
; Maps a point with Fixed coordinates from one rectangle to a different one
; $0211BE-$021214
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. MAP1_MAPFIXPT has a fault.

;---------------------------------------------------------------------------------------------------
; MAPFIXPT                                                                                  $0211BE
;
; Maps a point with Fixed coordinates from one rectangle to a different one. The picture player uses
; it for the text location, which can be between two dots. The rectangles have integers.
;
; PROCEDURE MapFixPt(VAR pt: FixPoint; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of the point: vertical, then horizontal, 4 bytes each
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   the mapped point
; Uses:  none
; Map:   MAPFIXPT
; Apple: QuickDraw/Pictures.a:4882-4912
;---------------------------------------------------------------------------------------------------
MAPFIXPT:
        LINK.W    A6,#0
        MOVEM.L   D0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1                ; fromRect
        MOVEA.L   sptTo(A6),A2                  ; toRect
        BSR.S     MAP1_MAPFIXPT                 ; vertical
        ADDQ.W    #4,A0                         ; the horizontal parts of the point and of the rectangles
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     MAP1_MAPFIXPT                 ; horizontal
        MOVEM.L   (SP)+,D0-A2
        UNLK      A6
        RTD       #$C

;---------------------------------------------------------------------------------------------------
; MAP1_MAPFIXPT                                                                             $0211E6
;
; Maps one Fixed coordinate: (value - from) * toSize / fromSize + to. The product has 64 bits, thus
; it cannot become too large. DIVS removes the remaining part, and there is no rounding.
;
; The result has no limit. If the scaled distance is 32768 or more, or less than -32768, DIVS does
; not divide. The result then has only the low 32 bits of the product.
;
; If fromSize is 0 and toSize is not 0, DIVS causes an exception.
;
; Name:  Apple, Pictures.a:4919 (MAP1)
; In:    A0  address of the coordinate, a Fixed number
;        A1  address of top or left in fromRect. bottom or right is 4 bytes after it
;        A2  the same for toRect
; Out:   (A0).L  the new coordinate
; Uses:  D0, D2-D6
; Apple: QuickDraw/Pictures.a:4919-4939
;---------------------------------------------------------------------------------------------------
MAP1_MAPFIXPT:
        MOVE.L    (A1),D2                       ; the high word is top or left
        CLR.W     D2                            ; D2 = from, as a Fixed number
        MOVE.L    bottom(A1),D3
        CLR.W     D3
        SUB.L     D2,D3                         ; D3 = fromSize
        MOVE.L    (A2),D4                       ; D4 = to
        CLR.W     D4
        MOVE.L    bottom(A2),D5
        CLR.W     D5
        SUB.L     D4,D5                         ; D5 = toSize
        MOVE.L    (A0),D0
        SUB.L     D2,D0                         ; the distance from the edge
        CMP.L     D3,D5
        BEQ.S     MAP1_MAPFIXPT.NOSCALE         ; the same size: no scale
        MULS.L    D5,D6:D0                      ; D6/D0 = the product, 64 bits
        DIVS.L    D3,D6:D0
MAP1_MAPFIXPT.NOSCALE:
        ADD.L     D4,D0                         ; add the edge of the destination
        MOVE.L    D0,(A0)
        RTS
