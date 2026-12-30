; InitOval.s
; Prepares the state record of an oval for its top row
;
; The start of FrameRoundRect.s also tells about this file.
;
; FAULTS. InitOval has a fault.

;---------------------------------------------------------------------------------------------------
; InitOval
;
; Prepares the state record of an oval for its top row. Then BumpOval moves the edges from row to
; row without a multiplication. The method: at the vertical distance y from the center, the oval is
; x to the left and x to the right. x * x * (height / width)^2 = r * r - y * y. Here r is the
; radius, height / 2. But the unit of all distances is 1/2 pixel, thus r = height. x starts at 0, in
; the center of the oval.
;
; In:    A0.L  the rectangle
;        A1.L  the state record (OVALSIZE bytes)
;        D1.W  height of the oval. A value below 0 or above the height of the rectangle changes to
;        that limit
;        D2.W  width of the oval, with the same limits
; Out:   the state record
; Uses:  D0-D2, A0
; Name:  Apple, DrawArc.a:898 of 1984
; Apple: QuickDraw 1984: DrawArc.a:898-998
;---------------------------------------------------------------------------------------------------
InitOval:
        MOVE.W    (A0),(A1)                     ; OVALTOP = top
        MOVE.W    bottom(A0),OVALBOT(A1)
        TST.W     D2
        BPL.S     InitOval.OK1
        CLR.W     D2                            ; the minimum is 0
InitOval.OK1:
        TST.W     D1                            ; the same for the height
        BPL.S     InitOval.OK2
        CLR.W     D1
InitOval.OK2:
        MOVE.W    right(A0),D0                  ; the width of the rectangle
        SUB.W     left(A0),D0
        CMP.W     D0,D2
        BLE.S     InitOval.OK3                  ; the width is in the limit
        MOVE.W    D0,D2
InitOval.OK3:
        MOVE.W    bottom(A0),D0                 ; the height of the rectangle
        SUB.W     (A0),D0
        CMP.W     D0,D1
        BLE.S     InitOval.OK4                  ; the height is in the limit
        MOVE.W    D0,D1
        ; The edges are Fixed numbers. They start at the centers of the corner ovals, which are the
        ; same point for a full oval.
InitOval.OK4:
        MOVE.W    right(A0),RIGHTMOSTEDGE(A1)
        CLR.W     RIGHTMOSTEDGE+2(A1)
        MOVE.W    left(A0),LEFTMOSTEDGE(A1)
        CLR.W     LEFTMOSTEDGE+2(A1)
        MOVE.W    D2,D0                         ; D0 = 1/2 of the oval width, Fixed
        SWAP      D0
        CLR.W     D0
        LSR.L     #1,D0
        ADD.L     D0,LEFTMOSTEDGE(A1)
        SUB.L     D0,RIGHTMOSTEDGE(A1)
        MOVE.L    #$8000,D0                     ; 1/2, Fixed
        MOVE.L    D0,ONEHALF(A1)                ; BumpOval moves an edge by this
        ADD.L     D0,RIGHTMOSTEDGE(A1)          ; the right edge rounds up and the left edge down: the 2 sides are equal
        ; y of the center of the top row = 1 - height, in units of 1/2 pixel. Then r * r - y * y = 2
        ; * height - 1.
        MOVEQ     #1,D0
        SUB.W     D1,D0
        MOVE.W    D0,OVALY(A1)
        MOVE.W    D1,D0
        EXT.L     D0
        ADD.L     D0,D0
        SUBQ.L    #1,D0
        MOVE.L    D0,RSQYSQ(A1)
        CLR.L     SQUARE(A1)                    ; x * x * (height / width)^2 = 0
        CLR.L     SQUARE+4(A1)
        ; The squares 0, 1, 4, 9 have the differences 1, 3, 5. Thus ODDNUM starts at 1 and increases
        ; by ODDBUMP = 2, each multiplied by (height / width)^2. These numbers have 64 bits: 32 for
        ; the integer and 32 for the fraction.
        CLR.L     -(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D2,-(SP)
        _FixRatio                               ; height / width
        MOVE.L    (SP),-(SP)                    ; 2 copies: the square
        PEA       ODDNUM(A1)
        _LongMul
        MOVE.L    ODDNUM+4(A1),D0
        ADD.L     D0,D0                         ; 2 times the 64 bits, the low part first
        MOVE.L    D0,ODDBUMP+4(A1)
        MOVE.L    ODDNUM(A1),D0
        ADDX.L    D0,D0                         ; ADDX adds the carry
        MOVE.L    D0,ODDBUMP(A1)
        RTS
