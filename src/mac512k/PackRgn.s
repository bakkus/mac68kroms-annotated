; PackRgn.s
; PackRgn
; $0098D6-$0099A8

PackRgn:
        LINK.W    A6,#-8
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVEA.L   $E(A6),A4
        MOVEA.L   8(A6),A3
        MOVE.W    $C(A6),D6
        MOVEA.L   (A3),A1
        MOVE.W    (A1),D5
        MOVEA.L   (A4),A0
        MOVE.W    #$000A,D7
        CLR.L     -8(A6)
        CLR.L     -4(A6)
        CMPI.W    #4,D6
        BGT.S     PACKRGN_NO
        BLT.W     PACKRGN_DONE
        MOVE.L    (A0),-8(A6)
        MOVE.L    $C(A0),-4(A6)
        BRA.W     PACKRGN_DONE
PACKRGN_NO:
        MOVE.W    (A0),-8(A6)
        MOVE.W    2(A0),D1
        MOVE.W    D1,D2
        MOVE.W    D6,D3
PACKRGN_LOOP:
        SUBQ.W    #1,D3
        BLT.S     ENDSCAN
        MOVE.L    (A0)+,D0
        CMP.W     D1,D0
        BGE.S     PACKRGN_NO_2
        MOVE.W    D0,D1
        BRA.S     PACKRGN_LOOP
PACKRGN_NO_2:
        CMP.W     D2,D0
        BLE.S     PACKRGN_LOOP
        MOVE.W    D0,D2
        BRA.S     PACKRGN_LOOP
ENDSCAN:
        MOVE.W    D1,-6(A6)
        MOVE.W    D2,-2(A6)
        MOVE.W    -4(A0),-4(A6)
        MOVEQ     #3,D5
        ADD.W     D6,D5
        LSL.W     #2,D5
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A4),A0
        MOVEA.L   (A3),A1
        ADDA.W    #$000A,A1
        SUBQ.W    #1,D6
        MOVE.W    (A0)+,D0
        BRA.S     PACKRGN_START
NEXTPT:
        CMP.W     (A0)+,D0
        BEQ.S     VSAME
        MOVE.W    #$7FFF,(A1)+
        MOVE.W    -2(A0),D0
PACKRGN_START:
        MOVE.W    D0,(A1)+
VSAME:
        MOVE.W    (A0)+,(A1)+
        DBF       D6,NEXTPT
        MOVE.W    #$7FFF,(A1)+
        MOVE.W    #$7FFF,(A1)+
        MOVEA.L   (A3),A0
        SUBA.L    A0,A1
        MOVE.W    A1,D7
PACKRGN_DONE:
        MOVEA.L   (A3),A0
        MOVE.W    D7,(A0)+
        MOVE.L    -8(A6),(A0)+
        MOVE.L    -4(A6),(A0)+
        CMP.W     D7,D5
        BEQ.S     PACKRGN_SIZEOK
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
PACKRGN_SIZEOK:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
