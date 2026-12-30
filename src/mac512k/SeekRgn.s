; SeekRgn.s
; Region scan
; $00944A-$00954E

InitRgn:
        MOVE.W    D0,$12(A1)
        MOVE.W    D1,$14(A1)
        MOVE.W    D2,$16(A1)
        MOVE.L    A0,(A1)
        MOVE.W    #$8001,$E(A1)
        MOVE.W    2(A0),$10(A1)
        LEA       $A(A0),A0
        MOVE.L    A0,4(A1)
        MOVEA.L   (SP)+,A0
        SUB.W     D2,D1
        LSR.W     #5,D1
        MOVE.W    D1,$C(A1)
INITRGN_CLRLOOP:
        CLR.L     -(SP)
        DBF       D1,INITRGN_CLRLOOP
        MOVE.L    SP,8(A1)
        JMP       (A0)
SeekRgn:
        CMP.W     $10(A1),D0
        BGE.S     SEEKRGN_CLRLP_CONT
        CMP.W     $E(A1),D0
        BLT.S     SEEKRGN_CONT
        CLR.W     D1
        RTS
SEEKRGN_CONT:
        MOVEA.L   8(A1),A0
        MOVE.W    $C(A1),D1
SEEKRGN_CLRLP:
        CLR.L     (A0)+
        DBF       D1,SEEKRGN_CLRLP
        MOVEA.L   (A1),A0
        MOVE.W    2(A0),$10(A1)
        MOVE.W    #$8001,$E(A1)
        LEA       $A(A0),A0
        MOVE.L    A0,4(A1)
        CMP.W     $10(A1),D0
        BLT.W     SEEKRGN_DONE
SEEKRGN_CLRLP_CONT:
        MOVEM.L   D0-D6/A2-A3,-(SP)
        MOVE.W    D0,D2
        MOVEA.L   4(A1),A2
SEEKRGN_CLRLP_CONT_2:
        MOVE.W    (A2)+,$E(A1)
SEEKRGN_NEXTHOR:
        MOVE.W    (A2)+,D3
        CMPI.W    #$7FFF,D3
        BEQ.S     DONE1
        MOVE.W    (A2)+,D4
        CMP.W     $12(A1),D4
        BLE.S     SEEKRGN_NEXTHOR
        CMP.W     $14(A1),D3
        BGE.S     SEEKRGN_NEXTHOR
        CMP.W     $12(A1),D3
        BGE.S     SEEKRGN_NEXTHOR_CONT
        MOVE.W    $12(A1),D3
SEEKRGN_NEXTHOR_CONT:
        CMP.W     $14(A1),D4
        BLE.S     SEEKRGN_NEXTHOR_CONT_2
        MOVE.W    $14(A1),D4
SEEKRGN_NEXTHOR_CONT_2:
        SUB.W     $16(A1),D3
        SUB.W     $16(A1),D4
        MOVE.W    D3,D0
        JSR       BitMask(PC)
        MOVE.W    D0,D5
        MOVE.W    D4,D0
        JSR       LeftMask(PC)
        MOVE.W    D0,D6
        LSR.W     #4,D3
        MOVEA.L   8(A1),A3
        ADDA.W    D3,A3
        ADDA.W    D3,A3
        LSR.W     #4,D4
        SUB.W     D3,D4
        BGT.S     NOTIN1
        AND.W     D5,D6
        EOR.W     D6,(A3)
        BRA.S     SEEKRGN_NEXTHOR
NOTIN1:
        EOR.W     D5,(A3)+
        BRA.S     INVLONG_CONT
INVLONG:
        NOT.L     (A3)+
INVLONG_CONT:
        SUBQ.W    #2,D4
        BGT.S     INVLONG
        BLT.S     ENDWORD
        NOT.W     (A3)+
ENDWORD:
        EOR.W     D6,(A3)
        BRA.S     SEEKRGN_NEXTHOR
DONE1:
        MOVE.L    A2,4(A1)
        MOVE.W    (A2),$10(A1)
        CMP.W     $10(A1),D2
        BGE.S     SEEKRGN_CLRLP_CONT_2
        MOVEM.L   (SP)+,D0-D6/A2-A3
SEEKRGN_DONE:
        MOVE.W    #1,D1
        RTS
