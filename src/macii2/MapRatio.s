; MapRatio.s
; Changes the fraction of a text scale to an equal one that has the size of a rectangle as its
; denominator
; $02122C-$021274
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. MapRatio has faults.

;---------------------------------------------------------------------------------------------------
; MapRatio                                                                                  $02122C
;
; Changes the fraction of a text scale to an equal one that has the size of a rectangle as its
; denominator. Then ScalePt can scale the numerator with sufficient precision: a numerator of 1 has
; no space for a smaller scale.
;
; There is a fault: the routine has no limit for the new numerator. From 32768, the text gets an
; incorrect size. Above 65535, DIVU does not divide, and the numerator is the low word of the
; product. An example is a scale of 22 in a frame of 3000 dots.
;
; PROCEDURE MapRatio(VAR numer, denom: Point; fromRect: Rect)
;
; In:    $C(SP).L  address of numer
;        8(SP).L   address of denom. The two numbers must not be 0, because DIVU then causes an
;                  exception
;        4(SP).L   address of fromRect
; Out:   numer     numer * size / denom, without the remaining part
;        denom     the height and width of fromRect
; Uses:  none
; Apple: QuickDraw/Pictures.a:4959-5003
;---------------------------------------------------------------------------------------------------
MapRatio:
        LINK.W    A6,#0
        MOVEM.L   D0-D1/A0-A2,-(SP)
        MOVEA.L   mrtNumer(A6),A0
        MOVEA.L   mrtDenom(A6),A1
        MOVEA.L   mrtFrom(A6),A2                ; fromRect
        MOVE.W    right(A2),D0
        SUB.W     left(A2),D0                   ; D0 = the width
        MOVE.W    h(A0),D1
        MULU.W    D0,D1
        DIVU.W    h(A1),D1
        MOVE.W    D1,h(A0)
        MOVE.W    D0,h(A1)
        MOVE.W    bottom(A2),D0
        SUB.W     (A2),D0                       ; D0 = the height
        MOVE.W    (A0),D1
        MULU.W    D0,D1
        DIVU.W    (A1),D1
        MOVE.W    D1,(A0)
        MOVE.W    D0,(A1)
        MOVEM.L   (SP)+,D0-D1/A0-A2
        UNLK      A6
        RTD       #$C
