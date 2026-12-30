; PutRgn.s
; PutRgn
; $0099A8-$009A1E

PutRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   $10(A6),A4
        MOVEA.L   $14(A6),A3
        MOVEA.L   $C(A6),A2
        MOVEA.L   (A3),A0
        MOVE.W    (A0),D7
        ADD.W     D7,D7
        ADD.W     (A2),D7
        MOVEA.L   8(A6),A1
        CMP.W     (A1),D7
        BLE.S     NOGROW
        ADDI.W    #$0100,D7
        MOVE.W    D7,(A1)
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A3),A0
        MOVEA.L   $C(A6),A2
NOGROW:
        MOVEA.L   (A4),A1
        ADDA.W    (A2),A1
        CMPI.W    #$000A,(A0)
        BNE.S     PUTRGN_NOTRECT
        ADDQ.W    #2,A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        BRA.S     PUTRGN_DONE
PUTRGN_NOTRECT:
        LEA       $A(A0),A0
PUTRGN_NXTVERT:
        MOVE.L    (A0)+,D7
NXTHOR:
        MOVE.L    D7,(A1)+
        MOVE.W    (A0)+,D7
        MOVE.L    D7,(A1)+
        MOVE.W    (A0)+,D7
        CMPI.W    #$7FFF,D7
        BNE.S     NXTHOR
        CMPI.W    #$7FFF,(A0)
        BNE.S     PUTRGN_NXTVERT
PUTRGN_DONE:
        SUBA.L    (A4),A1
        MOVE.W    A1,(A2)
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0010,SP
        JMP       (A0)
