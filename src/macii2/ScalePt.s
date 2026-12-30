; ScalePt.s
; Scales a width and a height from one rectangle to a different one
; $02110C-$021160
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. SCALE1 has a fault.

;---------------------------------------------------------------------------------------------------
; ScalePt                                                                                   $02110C
;
; Scales a width and a height from one rectangle to a different one. A positive size stays at least
; 1, thus a thin pen does not disappear in a small picture. A negative size becomes 0. If the two
; rectangles have the same height or width, that value does not change.
;
; PROCEDURE ScalePt(VAR pt: Point; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of pt: the height, then the width
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   pt        the scaled height and width
; Uses:  none
; Map:   SCALEPT
; Apple: QuickDraw/Pictures.a:4752-4784
;---------------------------------------------------------------------------------------------------
ScalePt:
        LINK.W    A6,#0
        MOVEM.L   D0-D3/A0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1                ; fromRect
        MOVEA.L   sptTo(A6),A2                  ; toRect
        BSR.S     SCALE1                        ; the height
        ADDQ.W    #2,A0                         ; the horizontal parts of the point and of the rectangles
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     SCALE1                        ; the width
        MOVEM.L   (SP)+,D0-D3/A0-A2
        UNLK      A6
        RTD       #$C

;---------------------------------------------------------------------------------------------------
; SCALE1                                                                                    $021134
;
; Scales one size: size * toSize / fromSize, with the nearest result. If fromSize is 0, toSize is not
; 0 and the size is more than 0, DIVU causes an exception.
;
; The result has no limit. From 32768 to 65535 it becomes a negative number. If it is larger than
; that, DIVU does not divide. The result is then the low word of product + fromSize / 2.
;
; In:    A0  address of the size, a word
;        A1  address of top or left in fromRect. bottom or right is 4 bytes after it
;        A2  the same for toRect
; Out:   (A0).W  the new size
; Uses:  D0-D3
; Apple: QuickDraw/Classic/Pictures.m.a:2881-2901
;---------------------------------------------------------------------------------------------------
SCALE1:
        MOVE.W    bottom(A1),D3
        SUB.W     (A1),D3                       ; D3 = fromSize
        MOVE.W    bottom(A2),D2
        SUB.W     (A2),D2                       ; D2 = toSize
        CMP.W     D2,D3
        BEQ.S     SCALE1.SCDONE                 ; the same size: no change
        MOVE.W    D3,D1
        LSR.W     #1,D1                         ; half of the divisor, to get the nearest result
        EXT.L     D1
        MOVE.W    (A0),D0
        BGT.S     SCALE1.POS                    ; more than 0
        CLR.W     (A0)                          ; 0 or negative: 0
        RTS
SCALE1.POS:
        MULU.W    D2,D0                         ; the value is positive
        ADD.L     D1,D0
        DIVU.W    D3,D0
        BNE.S     SCALE1.SIZEOK
SCALE1.MINSIZE:
        MOVEQ     #1,D0                         ; not less than 1
SCALE1.SIZEOK:
        MOVE.W    D0,(A0)
SCALE1.SCDONE:
        RTS
