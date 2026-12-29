; MapPt.s
; Maps a point from one rectangle to a different one
; $021160-$0211BE
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. MAP1 has a fault.

;---------------------------------------------------------------------------------------------------
; MapPt                                                                                     $021160
;
; Maps a point from one rectangle to a different one. The corners of fromRect go to the corners of
; toRect.
;
; PROCEDURE MapPt(VAR pt: Point; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of pt
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   pt        the mapped point
; Uses:  none
; Apple: QuickDraw/Pictures.a:4816-4846
;---------------------------------------------------------------------------------------------------
MapPt:
        LINK.W    A6,#0
        MOVEM.L   D0-D5/A0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1                ; fromRect
        MOVEA.L   sptTo(A6),A2                  ; toRect
        BSR.S     MAP1                          ; vertical
        ADDQ.W    #2,A0                         ; the horizontal parts of the point and of the rectangles
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     MAP1                          ; horizontal
        MOVEM.L   (SP)+,D0-D5/A0-A2
        UNLK      A6
        RTD       #$C

;---------------------------------------------------------------------------------------------------
; MAP1                                                                                      $021188
;
; Maps one coordinate: (value - from) * toSize / fromSize + to, with the nearest result.
;
; If fromSize is 0 and toSize is not 0, DIVU causes an exception.
;
; The scaled distance has no limit. From 32768 to 65535 it changes its sign. If it is larger than
; that, DIVU does not divide. The result is then the low word of product + fromSize / 2. For
; example, a frame of 10 pixels goes to 700 pixels: a distance of 1000 becomes -20891, not 70000.
;
; In:    A0  address of the coordinate, a word
;        A1  address of top or left in fromRect. bottom or right is 4 bytes after it
;        A2  the same for toRect
; Out:   (A0).W  the new coordinate
; Uses:  D0-D5
; Apple: QuickDraw/Classic/Pictures.m.a:2942-2968
;---------------------------------------------------------------------------------------------------
MAP1:
        MOVE.W    (A1),D2                       ; from
        MOVE.W    bottom(A1),D3
        SUB.W     D2,D3                         ; D3 = fromSize
        MOVE.W    (A2),D4                       ; to
        MOVE.W    bottom(A2),D5
        SUB.W     D4,D5                         ; D5 = toSize
        MOVE.W    (A0),D0
        SUB.W     D2,D0                         ; the distance from the edge
        CMP.W     D3,D5
        BEQ.S     MAP1.NOSCALE                  ; the same size: no scale
        MOVE.W    D3,D1
        LSR.W     #1,D1                         ; half of the divisor, to get the nearest result
        EXT.L     D1
        MOVE.W    D0,D2                         ; keep the sign
        BPL.S     MAP1.NOTNEG
        NEG.W     D0
MAP1.NOTNEG:
        MULU.W    D5,D0                         ; MULU and DIVU, thus the value must be positive
        ADD.L     D1,D0
        DIVU.W    D3,D0
        TST.W     D2                            ; give the sign back
        BPL.S     MAP1.NOSCALE
        NEG.W     D0
MAP1.NOSCALE:
        ADD.W     D4,D0                         ; add the edge
        MOVE.W    D0,(A0)
        RTS
