; Angles.s
; Angles and slopes
; $008830-$008A94

SlopeFromAngle:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0
        EXT.L     D0
        DIVS.W    #$00B4,D0
        SWAP      D0
        TST.W     D0
        BPL.S     SLOPEFROMANGLE_CONT
        ADDI.W    #$00B4,D0
SLOPEFROMANGLE_CONT:
        LSL.W     #2,D0
        CMPI.W    #$0168,D0
        BLE.S     SLOPEFROMANGLE_CONT_2
        SUBI.W    #$02D0,D0
        NEG.W     D0
        MOVE.L    SLOPETBL(PC,D0.W),(SP)
        JMP       (A0)
SLOPEFROMANGLE_CONT_2:
        MOVE.L    SLOPETBL(PC,D0.W),(SP)
        NEG.L     (SP)
        JMP       (A0)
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
AngleFromSlope:
        MOVE.L    4(SP),D0
        SMI.B     D2
        BPL.S     ANGLEFROMSLOPE_CONT
        NEG.L     D0
ANGLEFROMSLOPE_CONT:
        LEA       SLOPETBL(PC),A0
        MOVE.W    #$00B4,D1
        SUBI.L    #$1F4,D0
ANGLEFROMSLOPE_SCAN:
        CMP.L     (A0)+,D0
        DBLE      D1,ANGLEFROMSLOPE_SCAN
        MOVE.W    #$00B4,D0
        SUB.W     D1,D0
        TST.B     D2
        BMI.S     ANGLEFROMSLOPE_CONT_2
        MOVE.W    D1,D0
ANGLEFROMSLOPE_CONT_2:
        MOVE.L    (SP)+,(SP)
        MOVE.W    D0,4(SP)
        RTS
PtToAngle:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   $10(A6),A4
        MOVE.W    4(A4),D0
        ADD.W     (A4),D0
        ASR.W     #1,D0
        MOVE.W    $C(A6),D1
        SUB.W     D0,D1
        MOVE.W    6(A4),D0
        ADD.W     2(A4),D0
        ASR.W     #1,D0
        MOVE.W    $E(A6),D7
        SUB.W     D0,D7
        BNE.S     PTTOANGLE_NONHORIZ
        TST.W     D1
        BLE.S     PTTOANGLE_HORIZ
        MOVE.W    #$00B4,D0
        BRA.S     PTTOANGLE_DONE
PTTOANGLE_NONHORIZ:
        CLR.L     -(SP)
        MOVE.W    D7,-(SP)
        MOVE.W    D1,-(SP)
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D6
        CLR.L     -(SP)
        MOVE.W    4(A4),D0
        SUB.W     (A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    6(A4),D0
        SUB.W     2(A4),D0
        MOVE.W    D0,-(SP)
        JSR       FixRatio(PC)
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D0,-(SP)
        JSR       FixMul(PC)
        MOVE.L    (SP)+,D0
        CLR.W     -(SP)
        MOVE.L    D0,-(SP)
        JSR       AngleFromSlope(PC)
        MOVE.W    (SP)+,D0
        TST.W     D7
        BPL.S     PTTOANGLE_DONE
        ADDI.W    #$00B4,D0
        CMPI.W    #$0168,D0
        BNE.S     PTTOANGLE_DONE
PTTOANGLE_HORIZ:
        CLR.W     D0
PTTOANGLE_DONE:
        MOVEA.L   8(A6),A0
        MOVE.W    D0,(A0)
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
