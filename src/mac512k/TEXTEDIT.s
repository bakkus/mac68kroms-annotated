; TEXTEDIT.s
; TextEdit
; $00F390-$00FCE2

TEGetText:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    $3E(A3),(A2)
        BRA.W     TECALTEXT_EXIT
TEInit:
        MOVEQ     #0,D0
        MOVE.W    D0,($0AB0).W
        _NewHandle
        MOVE.L    A0,($0AB4).W
        LEA       XTRIMMEASURE_OK_CONT_3(PC),A0
        MOVE.L    A0,($0A70).W
        LEA       TEFINDWORD_CONT_4_CONT_9(PC),A0
        MOVE.L    A0,($0A74).W
        LEA       TEFINDWORD_CONT_4_CONT(PC),A0
        MOVE.L    A0,($0AF6).W
        RTS
TEDispose:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   $28(SP),A4
        MOVEA.L   (A4),A3
        MOVEA.L   $3E(A3),A0
        _DisposHandle
        MOVEA.L   A4,A0
        _DisposHandle
        MOVEQ     #4,D0
        BRA.S     TEXTBOX_EXIT
TextBox:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        SUBQ.W    #4,SP
        MOVE.L    $2E(SP),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    (SP),-(SP)
        _EraseRect
        _TENew
        MOVEA.L   (SP)+,A4
        MOVEA.L   (A4),A0
        MOVE.W    $28(SP),$3A(A0)
        MOVE.L    $2E(SP),D0
        BEQ.S     TEXTBOX_NO
        MOVE.L    $32(SP),-(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    A4,-(SP)
        _TESetText
        MOVE.L    $2A(SP),-(SP)
        MOVE.L    A4,-(SP)
        _TEUpdate
TEXTBOX_NO:
        MOVE.L    A4,-(SP)
        _TEDispose
        MOVEQ     #14,D0
TEXTBOX_EXIT:
        BRA.S     TECALTEXT_EXIT_3
TESetText:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    (A2)+,D0
        MOVE.W    D0,$20(A3)
        MOVE.W    D0,$22(A3)
        MOVE.W    D0,$3C(A3)
        MOVEA.L   (A2)+,A0
        MOVEA.L   $3E(A3),A1
        BCLR.B    #7,(A1)
        _PtrToXHand
        MOVE.L    A4,-(SP)
        _TECalText
TESETTEXT_EXIT:
        BRA.W     TEINSERT_EXIT
TECalText:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    $20(A3),-(SP)
        CLR.W     $20(A3)
        MOVE.W    #$8002,D7
        CLR.L     $60(A3)
        BSR.W     TEFINDWORD_CONT_4_CONT_8
        MOVE.L    (SP)+,$20(A3)
TECALTEXT_EXIT:
        MOVEQ     #4,D0
TECALTEXT_EXIT_2:
        MOVEA.L   $32(SP),A4
        MOVEA.L   (A4),A3
        MOVE.W    D0,D4
        MOVEA.L   $3E(A3),A0
        BCLR.B    #7,(A0)
        MOVE.L    (SP),-(SP)
        _SetClip
        _DisposRgn
        MOVE.B    (SP)+,(A4)
        _SetPort
        MOVE.W    D4,D0
TECALTEXT_EXIT_3:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP
        JMP       (A0)
TESetSelect:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        MOVE.L    (A2)+,$20(A3)
        MOVE.L    (A2)+,$1E(A3)
        BSR.W     TETEXTHAND_LOCK_LEN
        BSR.W     P_TERECAL_NO_3
        BSR.W     TEUPDATE_CONT_2
        BRA.S     TESETTEXT_EXIT
TENew:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEQ     #104,D0
        _NewHandleClear
        MOVEA.L   A0,A4
        BSET.B    #7,(A4)
        MOVEA.L   (A4),A3
        MOVEQ     #0,D0
        _NewHandle
        MOVE.L    A0,$3E(A3)
        LEA       (A3),A0
        MOVEA.L   $2C(SP),A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVEA.L   $28(SP),A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        SUBQ.W    #8,SP
        MOVE.L    SP,-(SP)
        _GetFontInfo
        MOVE.W    (SP)+,D0
        MOVE.W    D0,$1A(A3)
        ADD.W     (SP)+,D0
        ADDQ.W    #2,SP
        ADD.W     (SP)+,D0
        MOVE.W    D0,$18(A3)
        MOVEA.L   (A5),A2
        MOVEA.L   (A2),A2
        MOVE.L    A2,$52(A3)
        MOVE.L    $44(A2),$4A(A3)
        MOVE.L    $48(A2),$4E(A3)
        MOVE.L    ($0AF6).W,$26(A3)
        BCLR.B    #7,(A4)
        MOVE.L    A4,$30(SP)
        MOVEQ     #8,D0
        BRA.W     TECALTEXT_EXIT_3
TEUpdate:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVEA.L   (A2)+,A0
        MOVE.W    (A0),D0
        MOVE.W    4(A0),D1
        BSR.W     XTRIMMEASURE_CONT_6_CONT
        BRA.W     TESCROLL_EXIT
TEUPDATE_CONT:
        MOVE.W    D6,D0
        MOVE.W    D6,D1
        TST.B     D2
        BEQ.S     TEUPDATE_EXIT
        BSR.W     TEDELETE_CONT_CONT_3
TEUPDATE_EXIT:
        RTS
TEUPDATE_CONT_2:
        TST.B     $24(A3)
        BEQ.S     TEUPDATE_EXIT
        MOVEM.W   $20(A3),D3-D4
        MOVEQ     #1,D7
        BRA.W     XTRIMMEASURE_OK_CONT_2
TEClick:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    $38(SP),$1C(A3)
        BSR.W     TECLICK_CONT_5
        BSR.W     P_TERECAL_CONT_3
        SUBQ.W    #4,SP
        _TickCount
        MOVE.L    (SP),D0
        SUB.L     $2E(A3),D0
        CMP.L     DoubleTime,D0
        SLE.B     D2
        CMP.W     $32(A3),D6
        SEQ.B     D1
        AND.B     D1,D2
        MOVE.W    D6,$32(A3)
        MOVE.L    (SP)+,$2E(A3)
        TST.B     $36(SP)
        BEQ.S     TECLICK_NO_2
        MOVEM.W   $20(A3),D0-D1
        CMP.W     D6,D0
        BCC.S     TECLICK_NO
        MOVEA.W   D0,A2
        MOVEA.W   D0,A4
        BRA.S     TECLICK_CONT
TECLICK_NO:
        MOVEA.W   D1,A2
        MOVEA.W   D1,A4
TECLICK_CONT:
        MOVE.W    D6,D5
        BRA.S     TECLICK_CONT_2
TECLICK_NO_2:
        BSR.S     TEUPDATE_CONT_2
        BSR.S     TEUPDATE_CONT
        MOVEM.W   D0-D1,$20(A3)
        MOVEA.W   D0,A2
        MOVEA.W   D1,A4
        MOVE.W    D6,D5
        MOVE.B    $46(A3),$47(A3)
        BSR.W     P_TERECAL_NO_3
        BSR.S     TEUPDATE_CONT_2
TECLICK_LOOP:
        MOVE.L    $2A(A3),D0
        BEQ.S     TECLICK_EMPTY
        MOVEA.L   D0,A0
        JSR       (A0)
        BEQ.S     TECLICK_CONT_4
TECLICK_EMPTY:
        CLR.W     -(SP)
        _WaitMouseUp
        TST.W     (SP)+
        BEQ.S     TECLICK_CONT_4
        PEA       $1C(A3)
        _GetMouse
        BSR.S     TECLICK_CONT_5
        CMP.W     D6,D5
        BEQ.S     TECLICK_LOOP
        BSR.W     P_TERECAL_CONT_3
TECLICK_CONT_2:
        BSR.W     TEUPDATE_CONT
        LEA       $22(A3),A0
        CMPA.W    D6,A4
        BCS.S     TECLICK_OK
        MOVE.W    -(A0),D3
        MOVE.W    D0,(A0)+
        MOVE.W    D0,D4
        SWAP      D3
        SWAP      D4
        MOVE.W    A4,D3
        MOVE.W    (A0)+,D4
        MOVE.W    A4,-(A0)
        BRA.S     TECLICK_CONT_3
TECLICK_OK:
        CMPA.W    D6,A2
        BHI.S     TECLICK_OK_2
        MOVE.W    (A0)+,D3
        MOVE.W    D1,-(A0)
        MOVE.W    D1,D4
        SWAP      D3
        SWAP      D4
        MOVE.W    -(A0),D3
        MOVE.W    A2,D4
        MOVE.W    A2,(A0)+
TECLICK_CONT_3:
        MOVEQ     #1,D7
        BSR.W     XTRIMMEASURE_OK_CONT_2
        SWAP      D3
        SWAP      D4
        BSR.W     XTRIMMEASURE_OK_CONT_2
TECLICK_OK_2:
        MOVE.W    D6,D5
        BRA.S     TECLICK_LOOP
TECLICK_CONT_4:
        BSR.W     P_TERECAL_NO_3
        MOVEQ     #10,D0
        BRA.W     TECALTEXT_EXIT_2
TECLICK_CONT_5:
        MOVE.W    $1C(A3),D0
        BSR.W     XTRIMMEASURE_CONT_6
        BGE.S     TECLICK_CONT_6
        ADD.W     D0,D0
        BLT.S     TECLICK_CONT_5_CONT_2
        MOVEM.W   $60(A3,D0.W),D3-D4
        MOVEQ     #0,D7
        BSR.S     XTRIMMEASURE_OK_CONT_2
        MOVE.W    D0,D6
        RTS
TECLICK_CONT_6:
        MOVE.W    $3C(A3),D6
        RTS
TECLICK_CONT_5_CONT_2:
        MOVEQ     #0,D6
        RTS
TECLICK_CONT_5_CONT_3:
        MOVE.W    $18(A3),D0
        ADD.W     D0,$10(A3)
        ADD.W     D0,$14(A3)
        ADD.W     D0,$30(A2)
        RTS
TECLICK_CONT_5_CONT_4:
        MOVE.W    D3,-(SP)
        MOVE.W    (A4),D3
        BSR.S     TECLICK_CONT_5_CONT_7
        MOVE.W    (SP)+,D3
        MOVE.W    6(A3),D1
        SUB.W     2(A3),D1
        SUB.W     D0,D1
        SUBQ.W    #1,D1
        TST.W     $3A(A3)
        BEQ.S     TECLICK_CONT_5_CONT_6
        BMI.S     TECLICK_CONT_5_CONT_5
        ASR.W     #1,D1
TECLICK_CONT_5_CONT_5:
        ADD.W     D1,$32(A2)
TECLICK_CONT_5_CONT_6:
        ADDQ.W    #1,$32(A2)
        RTS
TECLICK_CONT_5_CONT_7:
        MOVE.W    D3,-(SP)
XTRIMMEASURE_OK:
        SUBQ.W    #1,D3
        CMP.W     D3,D6
        BEQ.S     XTRIMMEASURE_OK_CONT
        MOVEA.W   D3,A1
        BSR.W     TEFINDWORD_CONT_4
        BNE.S     XTRIMMEASURE_OK
XTRIMMEASURE_OK_CONT:
        ADDQ.W    #1,D3
        BSR.S     XTRIMMEASURE_OK_OK
        MOVE.W    (SP)+,D3
        RTS
XTRIMMEASURE_OK_OK:
        SUBQ.W    #2,SP
        MOVEA.L   $3E(A3),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D6,-(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D6,(SP)
        _TextWidth
        MOVE.W    (SP)+,D0
        RTS
XTRIMMEASURE_OK_CONT_2:
        MOVE.L    ($0A70).W,-(SP)
        RTS
XTRIMMEASURE_OK_CONT_3:
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A2
        MOVEA.L   (A2),A2
        MOVE.W    (A3),D0
        MOVE.W    D0,$10(A3)
        ADD.W     $18(A3),D0
        MOVE.W    D0,$14(A3)
        MOVE.L    (A3),$30(A2)
        MOVE.W    $1A(A3),D0
        ADD.W     D0,$30(A2)
        CMP.W     D3,D4
        BCC.S     XTRIMMEASURE_OK_CONT_4
        EXG       D4,D3
XTRIMMEASURE_OK_CONT_4:
        LEA       $60(A3),A4
XTRIMMEASURE_OK_CONT_5:
        MOVE.W    (A4)+,D6
        MOVE.W    (A4),D0
        CMP.W     $3C(A3),D0
        BCC.S     XTRIMMEASURE_OK_CONT_7
        CMP.W     D0,D3
        BCS.S     XTRIMMEASURE_OK_NO
        BNE.S     XTRIMMEASURE_OK_CONT_6
        CMPI.W    #$FFFE,D7
        BNE.S     XTRIMMEASURE_OK_CONT_6
        TST.B     $47(A3)
        BEQ.S     XTRIMMEASURE_OK_NO
XTRIMMEASURE_OK_CONT_6:
        BSR.W     TECLICK_CONT_5_CONT_3
        BRA.S     XTRIMMEASURE_OK_CONT_5
XTRIMMEASURE_OK_CONT_7:
        CMPI.B    #$FE,D7
        BNE.S     XTRIMMEASURE_OK_NO
        MOVEA.L   $3E(A3),A0
        MOVEA.L   (A0),A0
        MOVE.B    -1(A0,D0.W),D1
        CMPI.B    #$0D,D1
        BNE.S     XTRIMMEASURE_OK_NO
        CMP.W     D3,D0
        BNE.S     XTRIMMEASURE_OK_NO
        BSR.W     TECLICK_CONT_5_CONT_3
        MOVE.W    (A4),D6
        BRA.S     XTRIMMEASURE_OK_CONT_8
XTRIMMEASURE_OK_NO:
        BSR.W     XTRIMMEASURE_OK_OK
        ADD.W     D0,$32(A2)
XTRIMMEASURE_OK_CONT_8:
        BSR.W     TECLICK_CONT_5_CONT_4
        MOVE.W    D3,D6
        BRA.W     XTRIMMEASURE_OK_CONT_16
XTRIMMEASURE_OK_CONT_9:
        CMP.W     (A4),D6
        BCS.S     XTRIMMEASURE_OK_CONT_10
        ADDQ.W    #2,A4
        MOVE.W    $30(A2),D0
        CMP.W     $C(A3),D0
        BGT.W     XTRIMMEASURE_OK_OK_2
        BSR.W     TECLICK_CONT_5_CONT_3
        MOVE.W    2(A3),$32(A2)
        BSR.W     TECLICK_CONT_5_CONT_4
XTRIMMEASURE_OK_CONT_10:
        MOVE.W    $32(A2),$12(A3)
        MOVE.W    $32(A2),Scratch8
        TST.W     D7
        BNE.S     XTRIMMEASURE_OK_NO_2
        MOVE.W    D6,D3
        ADDQ.W    #1,D3
        BRA.S     XTRIMMEASURE_OK_CONT_12
XTRIMMEASURE_OK_NO_2:
        CMP.W     (A4),D4
        BCC.S     XTRIMMEASURE_OK_CONT_11
        MOVE.W    D4,D3
        BRA.S     XTRIMMEASURE_OK_CONT_12
XTRIMMEASURE_OK_CONT_11:
        MOVE.W    (A4),D3
XTRIMMEASURE_OK_CONT_12:
        BSR.W     XTRIMMEASURE_OK_OK
        MOVE.W    D0,D2
        ADD.W     $32(A2),D0
        MOVE.W    D0,D5
        MOVE.W    D0,-(SP)
        MOVE.W    D0,$16(A3)
        CMP.W     -2(A4),D6
        BNE.S     XTRIMMEASURE_OK_NO_3
        MOVE.W    #$8002,$12(A3)
        ADD.W     D5,D5
        SUB.W     Scratch8,D5
        SUB.W     D2,D5
XTRIMMEASURE_OK_NO_3:
        CMP.W     (A4),D3
        BNE.S     XTRIMMEASURE_OK_CONT_13
        MOVE.W    #$7FFE,$16(A3)
        MOVEA.L   $3E(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #$0D,0(A0,D6.W)
        BNE.S     XTRIMMEASURE_OK_CONT_13
        MOVE.W    #$7000,D5
XTRIMMEASURE_OK_CONT_13:
        TST.W     D7
        BPL.S     XTRIMMEASURE_OK_CONT_14
        PEA       $10(A3)
        _EraseRect
        MOVEA.L   $3E(A3),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D6,-(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D6,(SP)
        _DrawText
XTRIMMEASURE_OK_CONT_14:
        MOVE.W    D3,D6
        MOVE.W    (SP)+,$32(A2)
        TST.W     D7
        BLE.S     XTRIMMEASURE_OK_CONT_15
        MOVE.L    $56(A3),D0
        BSR.S     XTRIMMEASURE_CONT_7
XTRIMMEASURE_OK_CONT_15:
        TST.W     D7
        BNE.S     XTRIMMEASURE_OK_CONT_16
        CLR.W     -(SP)
        MOVE.L    $1C(A3),-(SP)
        PEA       $10(A3)
        _PtInRect
        TST.B     (SP)+
        BEQ.S     XTRIMMEASURE_OK_CONT_16
        SF.B      $46(A3)
        SUB.W     $1E(A3),D5
        SUB.W     $1E(A3),D5
        ADD.W     Scratch8,D5
        BLT.S     XTRIMMEASURE_OK_OK_2
        SUBQ.W    #1,D6
        ST.B      $46(A3)
        BRA.S     XTRIMMEASURE_OK_OK_2
XTRIMMEASURE_OK_CONT_16:
        CMP.W     D4,D6
        BCC.S     XTRIMMEASURE_OK_CONT_17
        CMP.W     $3C(A3),D6
        BCS.W     XTRIMMEASURE_OK_CONT_9
XTRIMMEASURE_OK_CONT_17:
        MOVEQ     #0,D6
XTRIMMEASURE_OK_OK_2:
        MOVE.W    D6,D0
        MOVEA.L   A2,A0
        MOVEM.L   (SP)+,D2-D7/A2-A4
        RTS
XTRIMMEASURE_CONT_7:
        PEA       $10(A3)
        BEQ.S     XTRIMMEASURE_NO_5
        MOVEA.L   D0,A0
        JMP       (A0)
XTRIMMEASURE_NO_5:
        _InverRect
        RTS
XTRIMMEASURE_CONT_12:
        MOVEA.L   (SP)+,A0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        SUBA.W    #$000A,SP
        MOVE.L    A0,-(SP)
        MOVEA.L   $36(SP),A4
        MOVEA.L   (A4),A3
        MOVE.B    (A4),8(SP)
        PEA       $A(SP)
        _GetPort
        BSET.B    #7,(A4)
        MOVEA.L   $52(A3),A2
        MOVE.L    A2,-(SP)
        _SetPort
        SUBQ.W    #4,SP
        _NewRgn
        MOVE.L    (SP),8(SP)
        MOVE.L    (SP),-(SP)
        _GetClip
        PEA       8(A3)
        _ClipRect
        MOVE.L    $1C(A2),-(SP)
        MOVE.L    (SP),-(SP)
        _SectRgn
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $4A(A3),$44(A0)
        MOVE.L    $4E(A3),$48(A0)
TETEXTHAND_LOCK_LEN:
        MOVEA.L   $3E(A3),A0
        _HLock
        _GetHandleSize
        MOVE.W    D0,$3C(A3)
        MOVE.W    $22(A3),D1
        SUB.W     D0,D1
        BLS.S     XTRIMMEASURE_CONT_7_OK
        MOVE.W    D0,$22(A3)
XTRIMMEASURE_CONT_7_OK:
        MOVE.W    $20(A3),D1
        SUB.W     $22(A3),D1
        BLS.S     XTRIMMEASURE_CONT_7_OK_2
        SUB.W     D1,$20(A3)
XTRIMMEASURE_CONT_7_OK_2:
        BSR.S     XTRIMMEASURE_CONT_15
        LEA       $3A(SP),A2
        RTS
XTRIMMEASURE_CONT_15:
        LEA       $20(A3),A2
        MOVE.L    (A2),D0
        CMP.W     (A2),D0
        BCC.S     XTRIMMEASURE_OK_6
        SWAP      D0
        MOVE.L    D0,(A2)
XTRIMMEASURE_OK_6:
        RTS
TECopy:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.S     XTRIMMEASURE_CONT_15
        SUB.W     (A2),D0
        MOVE.W    D0,($0AB0).W
        MOVEA.L   $3E(A3),A0
        MOVEA.L   (A0),A0
        ADDA.W    (A2),A0
        MOVEA.L   ($0AB4).W,A1
        MOVEQ     #0,D0
        MOVE.W    ($0AB0).W,D0
        _PtrToXHand
TECOPY_EXIT:
        BRA.W     TECALTEXT_EXIT
TECut:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.L    A4,-(SP)
        MOVE.L    A4,-(SP)
        _TECopy
        _TEDelete
        BRA.S     TECOPY_EXIT
TEDelete:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        BSR.S     TEDELETE_CONT
        BSR.S     TEDELETE_CONT_CONT_2
        BSR.W     P_TERECAL_NO_3
        BRA.S     TECOPY_EXIT
TEDELETE_CONT:
        BSR.S     XTRIMMEASURE_CONT_15
        MOVE.W    D0,D7
        SUB.W     (A2),D7
        BEQ.S     TEDELETE_EMPTY
        SUBQ.L    #4,SP
        MOVEA.L   $3E(A3),A0
        MOVE.L    A0,-(SP)
        _HUnlock
        MOVE.W    (A2),-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        MOVE.W    D7,-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        CLR.L     -(SP)
        _Munger
        ADDQ.L    #4,SP
        SUB.W     D7,$3C(A3)
        MOVE.W    (A2)+,(A2)
TEDELETE_EMPTY:
        RTS
TEDELETE_CONT_CONT_2:
        MOVEQ     #0,D2
        MOVE.W    $3C(A3),D4
        BSR.W     TEFINDWORD_CONT_4_CONT_8
        MOVE.W    D2,D3
        MOVE.W    $5E(A3),D0
        MULU.W    $18(A3),D0
        LEA       $14(A3),A0
        MOVE.L    #$7FF07FF0,(A0)
        MOVE.L    (A3),-(A0)
        ADD.W     D0,(A0)
        MOVE.L    A0,-(SP)
        _EraseRect
        TST.W     $3A(A3)
        BNE.S     TEDELETE_CONT_NO
        BSR.S     TEDELETE_CONT_OK
        MOVE.W    D0,D3
        BEQ.S     TEDELETE_CONT_NO
        SUBQ.W    #1,D3
TEDELETE_CONT_NO:
        MOVEQ     #-1,D7
        BRA.W     XTRIMMEASURE_OK_CONT_2
TEDELETE_CONT_OK:
        MOVE.W    $20(A3),D0
TEDELETE_CONT_CONT_3:
        MOVE.W    D0,D1
        BEQ.S     TEFINDWORD_CONT
TEDELETE_CONT_CONT_4:
        SUBQ.W    #1,D0
        BLS.S     TEFINDWORD_CONT
        MOVEA.W   D0,A1
        BSR.S     TEFINDWORD_CONT_4
        BEQ.S     TEDELETE_CONT_CONT_4
        ADDQ.W    #1,D0
TEFINDWORD_CONT:
        CMP.W     $3C(A3),D1
        BCC.S     TEFINDWORD_DONE
        MOVEA.W   D1,A1
        BSR.S     TEFINDWORD_CONT_4
        BNE.S     TEFINDWORD_DONE
        ADDQ.W    #1,D1
        BRA.S     TEFINDWORD_CONT
TEFINDWORD_DONE:
        RTS
TEFINDWORD_CONT_4:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVE.W    A1,D0
        MOVEA.L   $3E(A3),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $26(A3),A1
        JSR       (A1)
        MOVEM.L   (SP)+,D0/A0-A1
        RTS
TEFINDWORD_CONT_4_CONT:
        CMPI.B    #$20,0(A0,D0.W)
        SLS.B     D0
        TST.B     D0
        RTS
TEFINDWORD_CONT_4_NEXT:
        MOVEM.L   D1-D7/A1-A2,-(SP)
        MOVEA.W   6(A3),A2
        SUBA.W    2(A3),A2
        SUBQ.W    #1,A2
        MOVEQ     #-2,D5
        MOVEQ     #-1,D7
TEFINDWORD_CONT_4_CONT_2:
        MOVE.W    D6,D3
TEFINDWORD_CONT_4_CONT_3:
        CMP.W     $3C(A3),D3
        BCC.S     TEFINDWORD_CONT_4_CONT_6
        TST.B     $48(A3)
        BNE.S     TEFINDWORD_CONT_4_NO
        TST.W     D7
        BEQ.S     TEFINDWORD_CONT_4_CONT_4
        MOVE.W    D3,D0
        BSR.S     TEDELETE_CONT_CONT_3
        BRA.S     TEFINDWORD_CONT_4_CONT_5
TEFINDWORD_CONT_4_CONT_4:
        MOVE.W    D3,D1
        ADDQ.W    #1,D1
TEFINDWORD_CONT_4_CONT_5:
        MOVE.W    D1,D3
        BSR.W     TECLICK_CONT_5_CONT_7
        CMP.W     A2,D0
        BGE.S     TEFINDWORD_CONT_4_CONT_7
TEFINDWORD_CONT_4_NO:
        MOVE.W    D3,D5
        MOVEA.L   $3E(A3),A0
        MOVEA.L   (A0),A0
        CMPI.B    #$0D,0(A0,D3.W)
        BEQ.S     TEFINDWORD_CONT_4_CONT_7
        ADDQ.W    #1,D3
        BRA.S     TEFINDWORD_CONT_4_CONT_3
TEFINDWORD_CONT_4_CONT_6:
        MOVE.W    $3C(A3),D5
        SUBQ.W    #1,D5
TEFINDWORD_CONT_4_CONT_7:
        MOVEQ     #0,D7
        ADDQ.W    #1,D5
        BMI.S     TEFINDWORD_CONT_4_CONT_2
        MOVE.W    D5,D0
        MOVEM.L   (SP)+,D1-D7/A1-A2
        RTS
TEFINDWORD_CONT_4_CONT_8:
        MOVE.L    ($0A74).W,-(SP)
        RTS
TEFINDWORD_CONT_4_CONT_9:
        LINK.W    A6,#0
        MOVEM.L   D2-D6/A2,-(SP)
        LEA       $5E(A3),A2
        CLR.W     (A2)+
        BSR.W     TEDELETE_CONT_OK
        MOVE.W    D0,D3
        BEQ.S     TEFINDWORD_CONT_4_CONT_11
        SUBQ.W    #1,D3
TEFINDWORD_CONT_4_CONT_10:
        MOVE.W    (A2)+,D6
        MOVE.W    D6,-$16(A6)
        MOVE.W    (A2),D0
        CMP.W     $3C(A3),D0
        BCC.S     TEFINDWORD_CONT_4_CONT_13
        CMP.W     D0,D3
        BCS.S     TEFINDWORD_CONT_4_CONT_13
        ADDQ.W    #1,$5E(A3)
        BRA.S     TEFINDWORD_CONT_4_CONT_10
TEFINDWORD_CONT_4_CONT_11:
        MOVE.W    (A2)+,D6
        BRA.S     TEFINDWORD_CONT_4_CONT_13
TEFINDWORD_CONT_4_CONT_12:
        CMP.W     $3C(A3),D6
        BCC.S     P_TERECAL_DONE_2
TEFINDWORD_CONT_4_CONT_13:
        BSR.W     TEFINDWORD_CONT_4_NEXT
        MOVE.W    D0,D3
        CMP.W     $22(A3),D3
        BLS.S     TEFINDWORD_CONT_4_NO_2
        SUB.W     D3,(A2)
        CMP.W     (A2),D7
        BEQ.S     TEFINDWORD_CONT_4_OK
TEFINDWORD_CONT_4_NO_2:
        BSR.S     P_TERECAL_NEXT_3
        MOVE.W    D3,(A2)+
        MOVE.W    D3,D6
        BRA.S     TEFINDWORD_CONT_4_CONT_12
TEFINDWORD_CONT_4_OK:
        MOVE.W    D3,-$E(A6)
        ADD.W     D3,(A2)
P_TERECAL_NO_2:
        BSR.S     P_TERECAL_NEXT_3
        SUB.W     D7,(A2)
        MOVE.W    (A2)+,D6
        CMP.W     $3C(A3),D6
        BCS.S     P_TERECAL_NO_2
P_TERECAL_DONE_2:
        BSR.S     P_TERECAL_NEXT_3
        MOVE.W    D6,-(A2)
        SUBQ.W    #1,$5E(A3)
        TST.W     $3C(A3)
        BNE.S     P_TERECAL_DONE_3
        CLR.W     $5E(A3)
P_TERECAL_DONE_3:
        MOVEM.L   (SP)+,D2-D6/A2
        UNLK      A6
        RTS
P_TERECAL_NEXT_3:
        ADDQ.W    #1,$5E(A3)
        MOVEA.L   A4,A0
        _GetHandleSize
        MOVE.L    D0,D1
        MOVEQ     #104,D0
        ADD.W     $5E(A3),D0
        ADD.W     $5E(A3),D0
        CMP.L     D0,D1
        BGE.S     P_TERECAL_DONE_4
        SUBA.L    A3,A2
        ADDQ.W    #8,D0
        BCLR.B    #7,(A4)
        _SetHandleSize
        _HLock
        MOVEA.L   (A4),A3
        ADDA.L    A3,A2
P_TERECAL_DONE_4:
        RTS
P_TERECAL_NO_3:
        TST.B     $24(A3)
        BEQ.S     P_TERECAL_DONE_4
        MOVE.W    $20(A3),D0
        CMP.W     $22(A3),D0
        BNE.S     P_TERECAL_DONE_4
        LEA       $39(A3),A0
        ST.B      (A0)
        TST.B     -(A0)
        BNE.S     P_TERECAL_DONE_4
        ST.B      (A0)
P_TERECAL_OK_3:
        BRA.S     P_TERECAL_CONT_4
P_TERECAL_CONT_3:
        TST.B     $24(A3)
        BEQ.S     P_TERECAL_DONE_4
        LEA       $39(A3),A0
        SF.B      (A0)
        TST.B     -(A0)
        BEQ.S     P_TERECAL_DONE_4
        SF.B      (A0)
P_TERECAL_CONT_4:
        MOVEM.L   D0-D7,-(SP)
        MOVE.W    $20(A3),D3
        MOVE.W    D3,D4
        MOVEQ     #-2,D7
        BSR.W     XTRIMMEASURE_OK_CONT_2
        MOVE.W    $32(A0),D0
        MOVE.W    D0,$16(A3)
        SUBQ.W    #1,D0
        MOVE.W    D0,$12(A3)
        MOVE.L    $5A(A3),D0
        BSR.W     XTRIMMEASURE_CONT_7
        MOVEM.L   (SP)+,D0-D7
        RTS
TEActivate:
        BSR.W     XTRIMMEASURE_CONT_12
        TST.B     $24(A3)
        BNE.S     TEACTIVATE_OK
        MOVE.W    $20(A3),D0
        CMP.W     $22(A3),D0
        BNE.S     TEACTIVATE_NO
        ST.B      $39(A3)
TEACTIVATE_NO:
        ST.B      $24(A3)
        BSR.W     TEUPDATE_CONT_2
TEACTIVATE_OK:
        BRA.S     TEIDLE_EXIT
TEDeactivate:
        BSR.W     XTRIMMEASURE_CONT_12
        TST.B     $24(A3)
        BEQ.S     TEIDLE_EXIT
        BSR.S     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        SF.B      $24(A3)
        BRA.S     TEIDLE_EXIT
TEIdle:
        BSR.W     XTRIMMEASURE_CONT_12
        TST.B     $39(A3)
        BEQ.S     TEIDLE_EXIT
        SUBQ.W    #4,SP
        _TickCount
        MOVEA.L   (SP)+,A0
        CMPA.L    $34(A3),A0
        BCS.S     TEIDLE_EXIT
        ADDA.L    CaretTime,A0
        MOVE.L    A0,$34(A3)
        BSR.W     P_TERECAL_CONT_4
        NOT.B     $38(A3)
TEIDLE_EXIT:
        BRA.W     TECALTEXT_EXIT
TEPaste:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVEA.L   ($0AB4).W,A1
        BSET.B    #7,(A1)
        MOVE.L    (A1),D6
        MOVEQ     #0,D5
        MOVE.W    ($0AB0).W,D5
        BSR.S     P_TERECAL_CONT_4_CONT
        MOVEA.L   ($0AB4).W,A1
        BCLR.B    #7,(A1)
        BRA.S     TEIDLE_EXIT
P_TERECAL_CONT_4_CONT:
        BSR.W     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        BSR.W     TEDELETE_CONT
        BSR.S     P_TERECAL_CONT_4_CONT_2
        BSR.W     TEDELETE_CONT_CONT_2
        LEA       $20(A3),A0
        ADD.W     D5,(A0)
        MOVE.W    (A0)+,(A0)
        BSR.W     P_TERECAL_NO_3
        RTS
P_TERECAL_CONT_4_CONT_2:
        SUBQ.L    #4,SP
        MOVEA.L   $3E(A3),A0
        MOVE.L    A0,-(SP)
        _HUnlock
        MOVE.W    $20(A3),-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D5,-(SP)
        _Munger
        ADDQ.L    #4,SP
        MOVEA.L   $3E(A3),A0
        _HLock
        ADD.W     D5,$3C(A3)
        SUB.W     D5,D7
        RTS
TEInsert:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        BSR.W     TEUPDATE_CONT_2
        MOVEQ     #0,D7
        MOVEM.L   (A2)+,D5-D6
        BSR.S     P_TERECAL_CONT_4_CONT_2
        BSR.W     TEDELETE_CONT_CONT_2
        ADD.W     D5,$20(A3)
        ADD.W     D5,$22(A3)
        BSR.W     P_TERECAL_NO_3
        BSR.W     TEUPDATE_CONT_2
TEINSERT_EXIT:
        MOVEQ     #12,D0
        BRA.W     TECALTEXT_EXIT_2
TEKey:
        BSR.W     XTRIMMEASURE_CONT_12
        ST.B      $47(A3)
        _ObscureCursor
        MOVE.W    (A2),D1
        CMPI.B    #8,D1
        BEQ.S     TEKEY_OK
        MOVE.L    A2,D6
        ADDQ.W    #1,D6
        MOVEQ     #1,D5
        BSR.W     P_TERECAL_CONT_4_CONT
        BRA.S     TEKEY_DONE
TEKEY_OK:
        MOVE.W    $20(A3),D0
        CMP.W     $22(A3),D0
        BNE.S     TEKEY_CONT
        TST.W     D0
        BEQ.S     TEKEY_DONE
        BSR.W     P_TERECAL_CONT_3
        SUBQ.W    #1,$20(A3)
TEKEY_CONT:
        MOVE.L    A4,-(SP)
        _TEDelete
TEKEY_DONE:
        MOVEQ     #6,D0
        BRA.W     TECALTEXT_EXIT_2
TEScroll:
        BSR.W     XTRIMMEASURE_CONT_12
        BSR.W     P_TERECAL_CONT_3
        MOVE.L    (A2)+,D2
        PEA       (A3)
        MOVE.L    D2,-(SP)
        _OffsetRect
        SUBQ.W    #4,SP
        _NewRgn
        MOVEA.L   (SP)+,A2
        PEA       8(A3)
        MOVE.L    D2,-(SP)
        MOVE.L    A2,-(SP)
        _ScrollRect
        BSR.W     P_TERECAL_NO_3
        MOVE.L    A2,-(SP)
        _SetClip
        MOVEA.L   (A2),A0
        MOVE.W    2(A0),D0
        MOVE.W    6(A0),D1
        BSR.S     XTRIMMEASURE_CONT_6_CONT
        MOVE.L    A2,-(SP)
        _DisposRgn
TESCROLL_EXIT:
        MOVEQ     #8,D0
        BRA.W     TECALTEXT_EXIT_2
TESetJust:
        BSR.W     XTRIMMEASURE_CONT_12
        MOVE.W    (A2),$3A(A3)
        BRA.S     TEKEY_DONE
XTRIMMEASURE_CONT_6:
        SUB.W     (A3),D0
        EXT.L     D0
        DIVS.W    $18(A3),D0
        CMP.W     $5E(A3),D0
XTRIMMEASURE_CONT_6_RTS:
        RTS
XTRIMMEASURE_CONT_6_CONT:
        MOVEQ     #0,D3
        BSR.S     XTRIMMEASURE_CONT_6
        BGE.S     XTRIMMEASURE_CONT_6_CONT_2
        ADD.W     D0,D0
        BLT.S     XTRIM_CBMLOAD_NEG1
        MOVE.W    $60(A3,D0.W),D3
XTRIM_CBMLOAD_NEG1:
        MOVEQ     #-1,D4
        ADD.W     $18(A3),D1
        SUBQ.W    #1,D1
        MOVE.W    D1,D0
        BSR.S     XTRIMMEASURE_CONT_6
        BGE.S     XTRIM_CBMLOAD_LAST_D7NEG1
        ADD.W     D0,D0
        MOVE.W    $60(A3,D0.W),D4
XTRIM_CBMLOAD_LAST_D7NEG1:
        MOVEQ     #-1,D7
        BSR.W     XTRIMMEASURE_OK_CONT_2
XTRIMMEASURE_CONT_6_CONT_2:
        BSR.W     TEUPDATE_CONT_2
        TST.B     $38(A3)
        BEQ.S     XTRIMMEASURE_CONT_6_RTS
        BRA.W     P_TERECAL_OK_3
