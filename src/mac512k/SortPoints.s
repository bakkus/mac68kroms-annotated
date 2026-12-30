; SortPoints.s
; SortPoints
; $0097EC-$0098D6

SortPoints:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   $A(A6),A3
        MOVE.W    A3,D3
        ANDI.W    #3,D3
        CLR.L     D0
        MOVE.W    8(A6),D0
        BLE.W     SORTPOINTS_RIGHTOK_CONT
        LSL.L     #$2,D0
        MOVEA.L   A3,A4
        ADDA.L    D0,A4
        SUBQ.W    #4,A4
        MOVE.L    SP,D4
        MOVEM.L   A3-A4,-(SP)
SORTPOINTS_LOOP:
        MOVEM.L   (SP)+,A3-A4
SPLIT:
        MOVEA.L   A3,A1
        MOVEA.L   A4,A2
        MOVE.L    A3,D0
        ADD.L     A4,D0
        ROXR.L    #$1,D0
        ANDI.W    #$FFFC,D0
        OR.W      D3,D0
        MOVEA.L   D0,A0
        MOVE.W    2(A0),D1
        MOVE.W    (A0),D2
SPLIT_RETRY:
        BRA.S     SPLIT_LOOP
SPLIT_NEXT:
        ADDQ.W    #4,A1
SPLIT_LOOP:
        CMP.W     (A1),D2
        BGT.S     SPLIT_NEXT
        BLT.S     THREE
        CMP.W     2(A1),D1
        BGT.S     SPLIT_NEXT
THREE:
        BRA.S     SPLIT_LOOP_2
FOUR:
        SUBQ.W    #4,A2
SPLIT_LOOP_2:
        CMP.W     (A2),D2
        BLT.S     FOUR
        BGT.S     SPLIT_DONE_2
        CMP.W     2(A2),D1
        BLT.S     FOUR
SPLIT_DONE_2:
        CMPA.L    A2,A1
        BGT.S     SORTPOINTS_NOSWAP
        MOVE.L    (A1),D0
        MOVE.L    (A2),(A1)
        MOVE.L    D0,(A2)
        ADDQ.W    #4,A1
        SUBQ.W    #4,A2
SORTPOINTS_NOSWAP:
        CMPA.L    A2,A1
        BLS.S     SPLIT_RETRY
        CMPA.L    A4,A1
        BCC.W     SORTPOINTS_RIGHTOK
        MOVEM.L   A1/A4,-(SP)
SORTPOINTS_RIGHTOK:
        MOVEA.L   A2,A4
        CMPA.L    A4,A3
        BCS.S     SPLIT
        CMPA.L    D4,SP
        BNE.S     SORTPOINTS_LOOP
SORTPOINTS_RIGHTOK_CONT:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
CullPoints:
        LINK.W    A6,#0
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   8(A6),A0
        MOVE.W    (A0),D0
        BLE.W     CULLPOINTS_GOHOME
        MOVEA.L   $C(A6),A1
        MOVEA.L   A1,A3
        EXT.L     D0
        LSL.L     #$2,D0
        ADDA.L    D0,A3
        SUBQ.W    #4,A3
        MOVE.L    A1,D5
        MOVEA.L   A1,A2
        BRA.S     CULLPOINTS_WHILE1
CULLPOINTS_DELETE:
        ADDQ.W    #4,A1
        BRA.S     CULLPOINTS_WHILE1
CULLPOINTS_MORE1:
        MOVE.L    (A1)+,D0
        CMP.L     (A1),D0
        BEQ.S     CULLPOINTS_DELETE
        MOVE.L    D0,(A2)+
CULLPOINTS_WHILE1:
        CMPA.L    A3,A1
        BLT.S     CULLPOINTS_MORE1
        BGT.S     CULLPOINTS_DONE
        MOVE.L    (A1)+,(A2)+
CULLPOINTS_DONE:
        MOVE.L    A2,D0
        SUB.L     D5,D0
        LSR.W     #2,D0
        MOVEA.L   8(A6),A0
        MOVE.W    D0,(A0)
CULLPOINTS_GOHOME:
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
