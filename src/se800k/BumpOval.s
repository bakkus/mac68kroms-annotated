; BumpOval.s
; Calculates the left and the right edge of an oval for one row
;
; The start of FrameRoundRect.s also tells about this file.
; In the Mac II, this text is at the start of DrawArc.s.
;
; FAULTS. BumpOval has a fault.

;---------------------------------------------------------------------------------------------------
; BumpOval
;
; Calculates the left and the right edge of an oval for one row, and prepares the state record for
; the next row. It moves the edges 1/2 pixel at a time, until x * x fits the row. It uses no
; multiplication: to move an edge, it adds the next odd number to the square. The description of
; InitOval gives the mathematics.
;
; There is a bug for flat ovals. The 2 compares use only the integer part of the square. In the
; bottom part, the edges move in only when the square is larger by 1 or more. One step of 1/2 pixel
; changes the square of a flat oval by much less than 1. Thus its bottom rows are too wide. In an
; oval of 342 by 3 pixels, the top row has 256 pixels and the bottom row 280. The source of 1984 has
; the same compares.
;
; In:    D0.W  the row. A row out of the oval has no effect
;        A3.L  the state record
; Out:   LEFTMOSTEDGE and RIGHTMOSTEDGE of the record: the edges for this row, Fixed
; Uses:  D0-D7, A0-A3
; Name:  Apple, DrawArc.a:1003 of 1984
; Apple: QuickDraw 1984: DrawArc.a:1003-1081
;---------------------------------------------------------------------------------------------------
BumpOval:
        CMP.W     (A3)+,D0                      ; OVALTOP
        BLT.S     BumpOval.GOHOME               ; above the oval
        CMP.W     (A3)+,D0                      ; OVALBOT
        BGE.S     BumpOval.GOHOME               ; below the oval
        MOVE.W    (A3),D0                       ; OVALY
        ADDQ.W    #2,(A3)+                      ; one row is 2 units of 1/2 pixel
        ; D1 = RSQYSQ, D2:D3 = SQUARE, D4:D5 = ODDNUM, D6:D7 = ODDBUMP, A0 = left edge, A1 = right
        ; edge, A2 = ONEHALF.
        MOVEM.L   (A3),D1-A2
        BRA.S     BumpOval.WHILE1
        ; Move the edges out until the square is not less than RSQYSQ. In the top part of the oval,
        ; RSQYSQ increases.
BumpOval.MORE1:
        ADDA.L    A2,A1
        SUBA.L    A2,A0
        ADD.L     D5,D3                         ; the next square, all 64 bits
        ADDX.L    D4,D2
        ADD.L     D7,D5                         ; the next odd number
        ADDX.L    D6,D4
BumpOval.WHILE1:
        CMP.L     D1,D2                         ; compare only the integers
        BLT.S     BumpOval.MORE1
        BRA.S     BumpOval.while2
        ; Move the edges in until the square is not more than RSQYSQ. In the bottom part of the
        ; oval, RSQYSQ decreases. In the top part, this takes back the last step if it was too
        ; large.
BumpOval.MORE2:
        SUBA.L    A2,A1
        ADDA.L    A2,A0
        SUB.L     D7,D5                         ; the odd number before this one
        SUBX.L    D6,D4
        SUB.L     D5,D3                         ; the square before this one
        SUBX.L    D4,D2
BumpOval.while2:
        CMP.L     D1,D2
        BGT.S     BumpOval.MORE2
        ; For the next row, y increases by 2. Thus y * y increases by 4 * (y + 1), and RSQYSQ
        ; decreases by that number.
        ADDQ.W    #1,D0
        EXT.L     D0
        ASL.L     #2,D0
        SUB.L     D0,D1                         ; RSQYSQ for the next row
        MOVEM.L   D1-A2,(A3)
BumpOval.GOHOME:
        RTS
