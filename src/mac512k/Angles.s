; Angles.s
; Angles and slopes
; $008830-$008A94
;
; SlopeFromAngle turns an angle into the slope dh/dv of that direction.
; AngleFromSlope walks one table of tangents and turns a slope back into
; an angle of 0 to 180 degrees. PtToAngle, trap $A8C3, returns the angle
; of a point seen from the center of a rectangle. DrawArc calls
; SlopeFromAngle for the two ends of an arc.
;
; 0 degrees is straight up and positive is clockwise. The slope is a
; Fixed number, the negative tangent of the angle, so on the right of
; the upper half a line moves left as the row grows. The slope repeats
; every half turn. The table is the positive tangent of 0 through 90
; degrees, and the entry for 90 degrees is $7FFFFFFF.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculations with Rectangles
; Apple: QuickDraw 1984: Angles.a

;---------------------------------------------------------------------------------------------------
; SlopeFromAngle                                                                            $008830
;
; Pops the return address and the angle, and writes the slope into the
; long the caller reserved under the angle. DIVS by 180 leaves the
; remainder in the high word. A negative remainder is raised by 180, so
; the reduced angle is 0 to 179, and the table index is that angle times 4.
;
; Index 360 is 90 degrees. Past it, the index becomes 4 times
; (180 - angle) and the tangent is stored positive. From 0 to 90 the
; tangent is negated. Negating $7FFFFFFF, the stand-in for 90 degrees,
; produces $80000001.
;
; In:    4(SP)   the angle, a word. Under it, a long for the slope
; Out:   (SP).L  the slope, on return. 0 and 180 degrees are 0.
;                90 degrees is $80000001
; Uses:  D0, A0
; Apple: QuickDraw 1984: Angles.a
;---------------------------------------------------------------------------------------------------

SlopeFromAngle:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.W    (SP)+,D0                      ; the angle
        EXT.L     D0
        DIVS.W    #$00B4,D0                     ; / 180. The remainder is the high word
        SWAP      D0                            ; the remainder
        TST.W     D0
        BPL.S     SLOPEFROMANGLE_CONT           ; already 0 to 179
        ADDI.W    #$00B4,D0                     ; a negative remainder, plus 180
SLOPEFROMANGLE_CONT:
        LSL.W     #2,D0                         ; four bytes an entry
        CMPI.W    #$0168,D0                     ; index 360 is 90 degrees
        BLE.S     SLOPEFROMANGLE_CONT_2         ; 0 to 90: negate the tangent
        SUBI.W    #$02D0,D0                     ; index minus 720
        NEG.W     D0                            ; index of tan(180 - angle)
        MOVE.L    SLOPETBL(PC,D0.W),(SP)        ; the positive tangent
        JMP       (A0)
SLOPEFROMANGLE_CONT_2:
        MOVE.L    SLOPETBL(PC,D0.W),(SP)
        NEG.L     (SP)                          ; -tan. 90 degrees becomes $80000001
        JMP       (A0)

; 91 Fixed tangents, degrees 0 through 90. Degree 45 is $00010000.
; Degree 90 is $7FFFFFFF.
SLOPETBL:
        DC.W      $0000,$0000,$0000,$0478,$0000,$08F1,$0000,$0D6B
        DC.W      $0000,$11E7,$0000,$1666,$0000,$1AE8,$0000,$1F6F
        DC.W      $0000,$23FA,$0000,$288C,$0000,$2D24,$0000,$31C3
        DC.W      $0000,$366A,$0000,$3B1A,$0000,$3FD4,$0000,$4498
        DC.W      $0000,$4968,$0000,$4E44,$0000,$532E,$0000,$5826
        DC.W      $0000,$5D2D,$0000,$6245,$0000,$676E,$0000,$6CAA
        DC.W      $0000,$71FB,$0000,$7760,$0000,$7CDC,$0000,$8270
        DC.W      $0000,$881E,$0000,$8DE7,$0000,$93CD,$0000,$99D2
        DC.W      $0000,$9FF7,$0000,$A640,$0000,$ACAD,$0000,$B341
        DC.W      $0000,$B9FF,$0000,$C0E9,$0000,$C802,$0000,$CF4E
        DC.W      $0000,$D6CF,$0000,$DE8A,$0000,$E681,$0000,$EEB9
        DC.W      $0000,$F737,$0001,$0000,$0001,$0919,$0001,$1287
        DC.W      $0001,$1C51,$0001,$267F,$0001,$3117,$0001,$3C22
        DC.W      $0001,$47AA,$0001,$53B9,$0001,$605B,$0001,$6D9B
        DC.W      $0001,$7B89,$0001,$8A35,$0001,$99AF,$0001,$AA0E
        DC.W      $0001,$BB68,$0001,$CDD6,$0001,$E177,$0001,$F66E
        DC.W      $0002,$0CE1,$0002,$24FE,$0002,$3EFC,$0002,$5B19
        DC.W      $0002,$799F,$0002,$9AE7,$0002,$BF5B,$0002,$E77A
        DC.W      $0003,$13E3,$0003,$4556,$0003,$7CC7,$0003,$BB68
        DC.W      $0004,$02C2,$0004,$54DB,$0004,$B462,$0005,$2501
        DC.W      $0005,$ABD9,$0006,$5051,$0007,$1D88,$0008,$24F3
        DC.W      $0009,$83AD,$000B,$6E17,$000E,$4CF5,$0013,$14BD
        DC.W      $001C,$A2D7,$0039,$4A30,$7FFF,$FFFF

;---------------------------------------------------------------------------------------------------
; AngleFromSlope                                                                            $0089CC
;
; Saves the sign, takes the magnitude, and subtracts 500. The scan stops
; at the first table entry that is greater than or equal to what remains.
; 500 counts is less than half of the step at 1 degree, so the angle
; stays on a tabulated degree until the slope has passed it by that much.
; D1 starts at 180 and drops once for each entry that is still too small,
; and the degree is 180 minus D1.
;
; A negative slope returns that degree, 0 to 90. Zero and a positive
; slope return 180 minus that degree, 90 to 180. Zero matches the first
; entry at once and returns 180. The last entry is $7FFFFFFF, so a
; magnitude that fits in a positive Fixed always stops inside the table.
;
; The return address is written over the slope. The angle goes into the
; word the caller reserved under that argument.
;
; In:    4(SP)   the slope, Fixed. Under it, a word for the angle
; Out:   (SP).W  the angle, 0 to 180, on return. Zero slope returns 180
; Uses:  D0-D2, A0
; Apple: QuickDraw 1984: Angles.a
;---------------------------------------------------------------------------------------------------

AngleFromSlope:
        MOVE.L    4(SP),D0                      ; the slope
        SMI.B     D2                            ; $FF when the slope is negative
        BPL.S     ANGLEFROMSLOPE_CONT
        NEG.L     D0                            ; the magnitude
ANGLEFROMSLOPE_CONT:
        LEA       SLOPETBL(PC),A0
        MOVE.W    #$00B4,D1                     ; the degree will be 180 minus D1
        SUBI.L    #$1F4,D0                      ; 500 counts past a tabulated tangent
ANGLEFROMSLOPE_SCAN:
        CMP.L     (A0)+,D0                      ; this entry against the adjusted slope
        DBLE      D1,ANGLEFROMSLOPE_SCAN        ; walk on while the slope is still greater
        MOVE.W    #$00B4,D0
        SUB.W     D1,D0                         ; the degree, 0 to 90
        TST.B     D2
        BMI.S     ANGLEFROMSLOPE_CONT_2         ; negative: keep that degree
        MOVE.W    D1,D0                         ; zero or positive: 180 minus the degree
ANGLEFROMSLOPE_CONT_2:
        MOVE.L    (SP)+,(SP)                    ; return address over the slope
        MOVE.W    D0,4(SP)                      ; the angle word reserved under it
        RTS

;---------------------------------------------------------------------------------------------------
; PtToAngle                                                                                 $0089FE
;
; Trap $A8C3. The angle runs clockwise from straight up at the center
; of the rectangle to the point, from 0 to 359. FixMul scales dh/dv by
; height/width, the same ratio DrawArc uses, so the upper right corner
; comes out at 45 degrees on a rectangle of any shape.
;
; Each center is the two edges added and then halved with ASR. The add
; is a signed word, so a sum past 32767 or below -32768 puts the center
; on the wrong side. A point on the vertical line is 0 above the center
; or on it, and 180 below it. Any other point takes AngleFromSlope for
; the right half, 0 to 180, and a point on the left adds 180. 360 is
; stored as 0. Off the vertical line and level with the center, dv is 0
; and FixRatio returns its zero-denominator quotient.
;
; In:    8(A6)   address of the word that receives the angle
;        $C(A6)  the point. The high word is v and the low word is h
;        $10(A6) address of the rectangle
; Out:   the angle, 0 to 359, in that word. The center point is 0.
;        The 12 argument bytes are removed
; Uses:  D0-D2, D6, D7, A0, A4
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculations with Rectangles
; Apple: QuickDraw 1984: Angles.a:229-301
;---------------------------------------------------------------------------------------------------

PtToAngle:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   $10(A6),A4                    ; the rectangle
        MOVE.W    bottom(A4),D0
        ADD.W     (A4),D0                       ; the top
        ASR.W     #1,D0                         ; vertical center
        MOVE.W    $C(A6),D1                     ; point.v
        SUB.W     D0,D1                         ; dv, positive below the center
        MOVE.W    right(A4),D0
        ADD.W     left(A4),D0
        ASR.W     #1,D0                         ; horizontal center
        MOVE.W    $E(A6),D7                     ; point.h
        SUB.W     D0,D7                         ; dh, positive to the right
        BNE.S     PTTOANGLE_NONHORIZ            ; off the vertical line
        TST.W     D1
        BLE.S     PTTOANGLE_HORIZ               ; above the center, or on it: 0
        MOVE.W    #$00B4,D0                     ; below the center: 180
        BRA.S     PTTOANGLE_DONE
PTTOANGLE_NONHORIZ:
        CLR.L     -(SP)                         ; space for dh/dv
        MOVE.W    D7,-(SP)                      ; numerator, dh
        MOVE.W    D1,-(SP)                      ; denominator, dv
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D6                      ; dh/dv
        CLR.L     -(SP)
        MOVE.W    bottom(A4),D0
        SUB.W     (A4),D0                       ; the height
        MOVE.W    D0,-(SP)                      ; numerator, the height
        MOVE.W    right(A4),D0
        SUB.W     left(A4),D0                   ; the width
        MOVE.W    D0,-(SP)                      ; denominator, the width
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D0                      ; height/width
        CLR.L     -(SP)                         ; space for the product
        MOVE.L    D6,-(SP)                      ; dh/dv
        MOVE.L    D0,-(SP)                      ; height/width
        JSR       FixMul(PC)
        MOVE.L    (SP)+,D0                      ; (dh/dv) * (height/width)
        CLR.W     -(SP)                         ; space for the angle
        MOVE.L    D0,-(SP)
        JSR       AngleFromSlope(PC)
        MOVE.W    (SP)+,D0                      ; 0 to 180
        TST.W     D7
        BPL.S     PTTOANGLE_DONE                ; on the right
        ADDI.W    #$00B4,D0                     ; on the left, plus 180
        CMPI.W    #$0168,D0                     ; 360 degrees
        BNE.S     PTTOANGLE_DONE
PTTOANGLE_HORIZ:
        CLR.W     D0                            ; 360, and straight up, become 0
PTTOANGLE_DONE:
        MOVEA.L   8(A6),A0
        MOVE.W    D0,(A0)                       ; store the angle
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.W    #$000C,SP                     ; rectangle, point, angle pointer
        JMP       (A0)
