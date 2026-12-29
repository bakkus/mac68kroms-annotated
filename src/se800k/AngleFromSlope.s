; AngleFromSlope.s
; Changes a slope into an angle. SlopeFromAngle does the opposite
;
; The start of FrameRoundRect.s also tells about this file.
; In the Mac II, the start of StdPoly.s tells about it.

;---------------------------------------------------------------------------------------------------
; AngleFromSlope
;
; Changes a slope into an angle from 0 to 180 degrees. Trap $A8C4. There is no table for this
; direction. The routine calculates the slope of 0, 1, 2 degrees and more, until the slope is as
; large as the parameter. The code for that is in SlopeFromAngle: this routine jumps into it, with
; the address of Continue in A0 as the return address.
;
; In:    4(SP).L  the slope dh/dv, Fixed. Negative = 0 to 90 degrees, 0 or more = 90 to 180 degrees
; Out:   (SP).W   the angle, 0 to 180
; Uses:  D0-D2, A0
; Apple: QuickDraw 1984: Angles.a:11-34
;---------------------------------------------------------------------------------------------------
AngleFromSlope:
        MOVE.L    4(SP),D0
        SMI       D2                            ; keep the sign
        BPL.S     AngleFromSlope.absolute
        NEG.L     D0
        ; 500 / 65536 is a tolerance: it is less than 1/2 degree. If the slope is larger than that
        ; of a full degree by more than the tolerance, the result is the next degree. Thus most
        ; results are the next higher integer, or the next lower one if the slope is positive.
AngleFromSlope.absolute:
        SUBI.L    #500,D0
        MOVE.L    D0,4(SP)
        LEA       Continue(PC),A0
        MOVEQ     #-1,D1                        ; D1 = angle - 1
ScanAngle_AngleFromSlope:
        ADDQ.W    #1,D1                         ; the next angle
        MOVE.W    D1,D0
        CLR.L     -(SP)                         ; space for the slope, sign bit = 0: positive
        BRA.S     SlopeLookup                   ; returns to Continue

;---------------------------------------------------------------------------------------------------
; Continue
;
; The last part of AngleFromSlope. The code at SlopeLookup jumps to this address with the slope of
; one angle on the stack. The loop always stops, because the slope of 90 degrees is $7FFFFFFF.
;
; In:    (SP).L    slope of the angle in D1
;        4(SP).L   the return address of AngleFromSlope
;        8(SP).L   the slope that the caller gave, without sign, minus the tolerance
;        D1.W      the angle
;        D2.B      negative if the slope of the caller was negative
; Out:   $C(SP).W  the angle, the result of AngleFromSlope
; Uses:  D0, D1
; Name:  Apple, Angles.a:23 of 1984
; Apple: QuickDraw 1984: Angles.a:23-34
;---------------------------------------------------------------------------------------------------
Continue:
        MOVE.L    8(SP),D0
        CMP.L     (SP)+,D0                      ; the CMP also removes the slope of this angle
        BGT.S     ScanAngle_AngleFromSlope      ; go on with the next angle
        MOVE.W    #180,D0                       ; a positive slope: 180 - angle
        SUB.W     D1,D0
        TST.B     D2
        BPL.S     Continue.result
        MOVE.W    D1,D0                         ; a negative slope: the angle
Continue.result:
        MOVE.L    (SP)+,(SP)                    ; the return address goes to the position of the parameter
        MOVE.W    D0,4(SP)                      ; the function result is above it
        RTS

;---------------------------------------------------------------------------------------------------
; SlopeFromAngle
;
; Gives the slope of a direction: dh/dv = -65536 * tan(angle), as a Fixed number. Trap $A8BC. 0
; degrees is up, and the angle is modulo 180, because opposite directions have the same slope. A
; table has the tangent of 0 to 90 degrees. The error of a value is 11/65536 at most, at 89 degrees.
; From 0 to 85 degrees it is approximately 1/65536 or less.
;
; In:    4(SP).W  the angle
; Out:   (SP).L   the slope. For 90 degrees it is -$7FFFFFFF, the largest value
; Uses:  D0, A0
; Apple: QuickDraw 1984: Angles.a:45-214
;---------------------------------------------------------------------------------------------------
SlopeFromAngle:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0
        EXT.L     D0
        DIVS.W    #180,D0
        SWAP      D0                            ; the remainder
        TST.W     D0
        BPL.S     SlopeFromAngle.positive
SlopeFromAngle.negative:
        ADDI.W    #180,D0
SlopeFromAngle.positive:
        MOVE.W    #-$8000,(SP)                  ; bit 31 of the result: change the sign at the end
SlopeLookup:
        ; AngleFromSlope comes here with D0 = angle, A0 = return address, and a long word 0 on the
        ; stack for the result.
        CMPI.W    #90,D0
        BLE.S     SlopeFromAngle.integer
        CLR.W     (SP)                          ; more than 90 degrees: the slope is positive
        SUBI.W    #180,D0
        NEG.W     D0                            ; tan(180 - angle) has the same value
        ; The integer part of the tangent: 0 below 45 degrees, 1 below 64 degrees, then a byte from
        ; the table.
SlopeFromAngle.integer:
        CMPI.W    #45,D0
        BLT.S     SlopeFromAngle.fraction
        ADDQ.W    #1,(SP)
        CMPI.W    #64,D0
        BLT.S     SlopeFromAngle.fraction
        MOVE.B    SlopeFromAngle.ints-63(PC,D0.W),1(SP)
        BPL.S     SlopeFromAngle.fraction       ; 90 degrees: the byte is $FF
        ORI.B     #$7F,(SP)                     ; the largest integer, $7FFF. Bit 7, the sign, stays
SlopeFromAngle.fraction:
        ADD.W     D0,D0                         ; 2 bytes for each word
        MOVE.W    SlopeFromAngle.fractions(PC,D0.W),2(SP)
        BCLR      #7,(SP)                       ; is there a sign to change?
        BEQ.S     SlopeFromAngle.exit
        NEG.L     (SP)
SlopeFromAngle.exit:
        JMP       (A0)
SlopeFromAngle.ints:
        DC.B      1                             ; 63 degrees: not used, code starts at 64
        DC.B      2,2,2,2,2,2,2,2               ; 64 to 71
        DC.B      3,3,3,3                       ; 72 to 75
        DC.B      4,4,4                         ; 76 to 78
        DC.B      5,5,6,7,8,9                   ; 79 to 84
        DC.B      11,14,19,28,57                ; 85 to 89
        DC.B      $FF                           ; 90: as large as possible
SlopeFromAngle.fractions:
        DC.W      $0000,$0478,$08F1,$0D6B,$11E7 ; 0 to 4 degrees: fraction of tan(angle) * 65536
        DC.W      $1666,$1AE8,$1F6F,$23FA,$288C ; 5 to 9
        DC.W      $2D24,$31C3,$366A,$3B1A,$3FD4 ; 10 to 14
        DC.W      $4498,$4968,$4E44,$532E,$5826 ; 15 to 19
        DC.W      $5D2D,$6245,$676E,$6CAA,$71FB ; 20 to 24
        DC.W      $7760,$7CDC,$8270,$881E,$8DE7 ; 25 to 29
        DC.W      $93CD,$99D2,$9FF7,$A640,$ACAD ; 30 to 34
        DC.W      $B341,$B9FF,$C0E9,$C802,$CF4E ; 35 to 39
        DC.W      $D6CF,$DE8A,$E681,$EEB9,$F737 ; 40 to 44
        DC.W      $0000,$0919,$1287,$1C51,$267F ; 45 to 49
        DC.W      $3117,$3C22,$47AA,$53B9,$605B ; 50 to 54
        DC.W      $6D9B,$7B89,$8A35,$99AF,$AA0E ; 55 to 59
        DC.W      $BB68,$CDD6,$E177,$F66E,$0CE1 ; 60 to 64
        DC.W      $24FE,$3EFC,$5B19,$799F,$9AE7 ; 65 to 69
        DC.W      $BF5B,$E77A,$13E3,$4556,$7CC7 ; 70 to 74
        DC.W      $BB68,$02C2,$54DB,$B462,$2501 ; 75 to 79
        DC.W      $ABD9,$5051,$1D88,$24F3,$83AD ; 80 to 84
        DC.W      $6E17,$4CF5,$14BD,$A2D7,$4A30 ; 85 to 89
        DC.W      $FFFF                         ; 90
