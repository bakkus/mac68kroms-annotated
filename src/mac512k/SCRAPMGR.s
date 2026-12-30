; SCRAPMGR.s
; Scrap Manager
; $00FCE2-$00FE82

InfoScrap:
        MOVEA.L   (SP)+,A0
        LEA       ScrapSize,A1
        MOVE.L    A1,(SP)
        JMP       (A0)
XTRIMMEASURE_CONT_6_CONT_3:
        MOVEA.L   (SP)+,A1
        LINK.W    A6,#-$58
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVE.L    A1,-(SP)
        MOVEM.L   ScrapSize,D4-D6/A2
        LEA       ScrapHandle,A4
        LEA       -$50(A6),A0
        MOVEA.L   A0,A3
        MOVE.L    A2,$12(A0)
        CLR.W     $16(A0)
        CLR.W     $1A(A0)
        CLR.L     $1C(A0)
        TST.W     D6
        BNE.S     XTRIMMEASURE_CONT_6_CONT_8
XTRIMMEASURE_CONT_6_CONT_4:
        _Open
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_9
        CMPI.W    #$FFCF,D0
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_8
        CMPI.W    #$FFD5,D0
        BNE.S     XTRIMMEASURE_CONT_6_CONT_9
        _Create
        BNE.S     XTRIMMEASURE_CONT_6_CONT_9
        BRA.S     XTRIMMEASURE_CONT_6_CONT_4
UnloadScrap:
UnlodeScrap:
        BSR.S     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        TST.W     D6
        BLE.S     XTRIMMEASURE_CONT_6_CONT_5
        BSR.S     XTRIMMEASURE_CONT_6_CONT_4
        MOVE.L    D4,D0
        BSR.S     XTRIMMEASURE_CONT_6_CONT_10
        _Write
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        MOVEA.L   D5,A0
        _DisposHandle
        CLR.L     (A4)+
        CLR.L     (A4)+
XTRIMMEASURE_CONT_6_CONT_5:
        MOVEQ     #0,D0
XTRIMMEASURE_CONT_6_CONT_6:
        EXT.L     D0
        MOVE.L    D0,8(A6)
        MOVEQ     #0,D0
XTRIMMEASURE_CONT_6_CONT_7:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP
        JMP       (A0)
XTRIMMEASURE_CONT_6_CONT_8:
        MOVEQ     #0,D0
XTRIMMEASURE_CONT_6_CONT_9:
        RTS
LodeScrap:
        BSR.S     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        TST.W     D6
        BNE.S     XTRIMMEASURE_CONT_6_CONT_5
        MOVE.L    D4,D0
        _NewHandle
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        MOVE.L    A0,(A4)+
        ADDQ.L    #1,(A4)+
        BSR.S     XTRIMMEASURE_CONT_6_CONT_11
        _Read
        BRA.S     XTRIMMEASURE_CONT_6_CONT_6
XTRIMMEASURE_CONT_6_CONT_10:
        MOVEA.L   D5,A0
XTRIMMEASURE_CONT_6_CONT_11:
        MOVE.L    (A0),$20(A3)
        MOVE.L    D0,$24(A3)
        MOVE.W    #1,$2C(A3)
        CLR.L     $2E(A3)
        MOVEA.L   A3,A0
        RTS
ZeroScrap:
        BSR.W     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        MOVE.L    D0,ScrapSize
        ADDQ.W    #8,4(A4)
        TST.W     D6
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_14
        BGT.S     XTRIMMEASURE_CONT_6_CONT_12
        _NewHandle
        BRA.S     XTRIMMEASURE_CONT_6_CONT_13
XTRIMMEASURE_CONT_6_CONT_12:
        MOVEA.L   D5,A0
        _SetHandleSize
XTRIMMEASURE_CONT_6_CONT_13:
        MOVE.L    A0,(A4)+
        MOVE.W    (A4)+,(A4)
        BRA.S     XTRIMMEASURE_CONT_6_CONT_6
XTRIMMEASURE_CONT_6_CONT_14:
        CLR.L     $1C(A0)
        _SetEOF
        BRA.S     XTRIMMEASURE_CONT_6_CONT_6
XTRIMMEASURE_CONT_6_CONT_15:
        TST.W     D6
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_16
        MOVEA.L   D5,A2
        MOVEA.L   (A2),A0
        ADDA.L    D3,A0
        _BlockMove
        BRA.S     XTRIMMEASURE_CONT_6_CONT_8
XTRIMMEASURE_CONT_6_CONT_16:
        BSR.S     XTRIMMEASURE_CONT_6_CONT_10
        MOVE.L    D3,$2E(A0)
        MOVE.L    A1,$20(A0)
        _Read
        RTS
GetScrap:
        BSR.W     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     GETSCRAP_ERR
        MOVEQ     #-100,D0
        TST.W     D6
        BMI.S     GETSCRAP_ERR
        MOVEQ     #0,D3
GETSCRAP_SCAN:
        CMP.L     D4,D3
        BGE.S     GETSCRAP_NOTYPE
        MOVEQ     #8,D0
        LEA       -$58(A6),A1
        BSR.S     XTRIMMEASURE_CONT_6_CONT_15
        BNE.S     GETSCRAP_ERR
        ADDQ.L    #8,D3
        MOVE.L    (A1)+,D7
        CMP.L     $C(A6),D7
        BEQ.S     GETSCRAP_FOUND
        ADD.L     (A1)+,D3
        ADDQ.L    #1,D3
        BCLR.B    D0,D3
        BRA.S     GETSCRAP_SCAN
GETSCRAP_NOTYPE:
        MOVEQ     #-102,D0
        BRA.S     L_00FE30
GETSCRAP_FOUND:
        MOVEA.L   8(A6),A2
        MOVE.L    D3,(A2)
        MOVE.L    (A1),D0
        MOVE.L    D0,$14(A6)
        MOVE.L    $10(A6),D1
        BEQ.S     GETSCRAP_DONE
        MOVEA.L   D1,A0
        _SetHandleSize
        BNE.S     GETSCRAP_ERR
        MOVE.L    (A1),D0
        MOVEA.L   (A0),A1
        BSR.S     XTRIMMEASURE_CONT_6_CONT_15
        BEQ.S     GETSCRAP_DONE
GETSCRAP_ERR:
        EXT.L     D0
L_00FE30:
        MOVE.L    D0,$14(A6)
GETSCRAP_DONE:
        MOVEQ     #12,D0
        BRA.W     XTRIMMEASURE_CONT_6_CONT_7
PutScrap:
        BSR.W     XTRIMMEASURE_CONT_6_CONT_3
        BSR.W     XTRIMMEASURE_CONT_6_CONT_10
        MOVEQ     #-100,D0
        TST.W     D6
        BMI.S     GETSCRAP_ERR
        MOVEQ     #8,D0
        LEA       $C(A6),A0
        BSR.S     SCRAP_APPEND
        MOVEA.L   8(A6),A0
        MOVE.L    $10(A6),D0
        MOVEQ     #-2,D1
        ADDQ.L    #1,D0
        AND.L     D1,D0
        BSR.S     SCRAP_APPEND
        MOVE.L    D4,-(A4)
        BRA.S     GETSCRAP_ERR
SCRAP_APPEND:
        MOVE.L    D4,$2E(A3)
        ADD.L     D0,D4
        TST.W     D6
        BEQ.S     SCRAP_WRITE_FILE
        MOVEA.L   D5,A1
        _PtrAndHand
        RTS
SCRAP_WRITE_FILE:
        MOVE.L    A0,$20(A3)
        MOVE.L    D0,$24(A3)
        MOVEA.L   A3,A0
        _Write
        RTS
