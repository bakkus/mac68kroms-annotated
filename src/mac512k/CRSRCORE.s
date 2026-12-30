; CRSRCORE.s
; Cursor state, shield, and the arrow
; $000D38-$001018

DT_mCRSRCore:
        DC.W      $001E,$006E,$013C,$01B2,$01BA,$0060,$017E,$0010
P_CrsrObscure:
        MOVE.B    #1,CrsrBusy
        BSET.B    #0,CrsrObscure
        BNE.S     CRSR_CLEAR_BUSY
P_HideCursor:
        MOVE.B    #1,CrsrBusy
        TST.B     CrsrVis
        BEQ.S     HIDE_DEC_STATE
        MOVEM.L   D0-D1/A0-A1,-(SP)
        LEA       CrsrRect,A1
        MOVE.W    (A1),D1
        CLR.L     (A1)+
        SUB.W     (A1),D1
        CLR.L     (A1)
        NEG.W     D1
        MOVEA.L   CrsrAddr,A1
        LEA       NewCrsrJTbl,A0
        MOVEQ     #64,D0
HIDE_RESTORE_ROW:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        SUBQ.W    #1,D1
        BNE.S     HIDE_RESTORE_ROW
        CLR.B     CrsrVis
        MOVEM.L   (SP)+,D0-D1/A0-A1
HIDE_DEC_STATE:
        SUBQ.W    #1,CrsrState
CRSR_CLEAR_BUSY:
        CLR.B     CrsrBusy
        RTS
InitCrsr:
        MOVE.B    #1,CrsrBusy
        CLR.B     CrsrObscure
        CLR.W     CrsrState
P_ShowCursor:
        MOVE.B    #1,CrsrBusy
        ADDQ.W    #1,CrsrState
        BLT.S     CRSR_CLEAR_BUSY
        CLR.W     CrsrState
        TST.B     CrsrVis
        BNE.S     CRSR_CLEAR_BUSY
        MOVEM.L   D0-D5/A0-A3,-(SP)
        MOVEQ     #16,D5
        LEA       NewCrsrJTbl,A0
        LEA       TheCrsr,A2
        LEA       ($0864).W,A3
        MOVE.W    ($0832).W,D0
        SUB.W     ($0886).W,D0
        MOVEQ     #15,D2
        AND.W     D0,D2
        NEG.W     D2
        ADD.W     D5,D2
        MOVEQ     #0,D3
        SUBQ.W    #1,D3
        LSL.L     D2,D3
        ANDI.W    #$FFF0,D0
        BGE.S     SHOW_CLIP_RIGHT
        MOVEQ     #0,D0
        SWAP      D3
        SUB.W     D3,D3
        ADD.W     D5,D2
SHOW_CLIP_RIGHT:
        CMPI.W    #$01E0,D0
        BLE.S     SHOW_CLIP_VERT
        MOVE.W    #$01E0,D0
        SUB.W     D3,D3
        SWAP      D3
        ADD.W     D5,D2
SHOW_CLIP_VERT:
        MOVE.W    D5,D4
        MOVE.W    Mouse,D1
        SUB.W     ($0884).W,D1
        BGE.S     SHOW_CLIP_BOTTOM
        ADD.W     D1,D4
        ADD.W     D1,D1
        SUBA.W    D1,A2
        SUBA.W    D1,A3
        MOVEQ     #0,D1
SHOW_CLIP_BOTTOM:
        CMPI.W    #$0146,D1
        BLE.S     SHOW_SET_RECT
        MOVE.W    #$0156,D4
        SUB.W     D1,D4
SHOW_SET_RECT:
        LEA       CrsrRect,A1
        MOVE.W    D1,(A1)+
        MOVE.W    D0,(A1)+
        MOVE.W    D1,(A1)
        ADD.W     D4,(A1)+
        MOVE.W    D0,(A1)
        ADDI.W    #$0020,(A1)
        MOVEA.L   ScrnBase,A1
        LSR.W     #3,D0
        ADDA.W    D0,A1
        MOVEQ     #64,D5
        MULU.W    D5,D1
        ADDA.L    D1,A1
        MOVE.L    A1,CrsrAddr
        BRA.S     SHOW_DRAW_TEST
SHOW_DRAW_ROW:
        MOVE.W    (A2)+,D0
        ROL.L     D2,D0
        AND.L     D3,D0
        MOVE.W    (A3)+,D1
        ROL.L     D2,D1
        AND.L     D3,D1
        NOT.L     D1
        MOVE.L    (A1),(A0)+
        AND.L     D1,(A1)
        EOR.L     D0,(A1)
        ADDA.W    D5,A1
SHOW_DRAW_TEST:
        DBF       D4,SHOW_DRAW_ROW
        MOVE.B    #1,CrsrVis
        MOVEM.L   (SP)+,D0-D5/A0-A3
        CLR.B     CrsrBusy
        RTS
P_ShieldCursor:
        MOVEM.L   D0/A0,-(SP)
        LEA       CrsrRect,A0
        MOVE.W    $C(SP),D0
        CMP.W     (A0)+,D0
        BLT.S     SHIELD_NO_OVERLAP
        CMPI.W    #$01F0,(A0)
        BGE.S     SHIELD_DO_HIDE
        MOVE.W    $E(SP),D0
        CMP.W     (A0)+,D0
        BLE.S     SHIELD_NO_OVERLAP
        MOVE.W    $10(SP),D0
        CMP.W     (A0)+,D0
        BGE.S     SHIELD_NO_OVERLAP
        MOVE.W    $12(SP),D0
        CMP.W     (A0),D0
        BGE.S     SHIELD_NO_OVERLAP
SHIELD_DO_HIDE:
        BSR.W     P_HideCursor
        BRA.S     SHIELD_RETURN
SHIELD_NO_OVERLAP:
        SUBQ.W    #1,CrsrState
SHIELD_RETURN:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)
        MOVE.L    (SP)+,(SP)
        RTS
SetCrsr:
        MOVEA.L   8(SP),A0
        LEA       TheCrsr,A1
        MOVEQ     #15,D2
        MOVEQ     #0,D1
SETCRSR_CMP_LOOP:
        MOVE.L    (A0)+,D0
        CMP.L     (A1),D0
        BEQ.S     SETCRSR_STORE
        ADDQ.W    #1,D1
SETCRSR_STORE:
        MOVE.L    D0,(A1)+
        DBF       D2,SETCRSR_CMP_LOOP
        MOVE.L    $E(SP),($0884).W
        TST.W     D1
        BEQ.S     SETCRSR_RETURN
        BSR.W     P_HideCursor
        BSR.W     P_ShowCursor
SETCRSR_RETURN:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP
        JMP       (A0)
P_ScrnAddress:
        MOVE.L    ScrnBase,4(SP)
        RTS
P_ScrnSize:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    #$0156,(A0)
        MOVEA.L   (SP)+,A0
        MOVE.W    #$0200,(A0)
        JMP       (A1)
SCCInt_AChng_MouseH:
        MOVE.B    ($00EFE1FE).L,D1
        ADD.W     D0,D0
        EOR.W     D0,D1
        BTST.B    #4,D1
        BEQ.S     MOUSE_MOVE_LEFT
        ADDQ.W    #1,($082A).W
        MOVE.B    CrsrCouple,CrsrNew
        RTS
MOUSE_MOVE_LEFT:
        SUBQ.W    #1,($082A).W
        MOVE.B    CrsrCouple,CrsrNew
        RTS
SCCInt_BChng_MouseV:
        MOVE.B    ($00EFE1FE).L,D1
        ADD.W     D0,D0
        ADD.W     D0,D0
        EOR.W     D0,D1
        BTST.B    #5,D1
        BEQ.S     MOUSE_MOVE_DOWN
        SUBQ.W    #1,MTemp
        MOVE.B    CrsrCouple,CrsrNew
        RTS
MOUSE_MOVE_DOWN:
        ADDQ.W    #1,MTemp
        MOVE.B    CrsrCouple,CrsrNew
CRSVBL_RETURN:
        RTS
CrsrVBLTask:
        TST.B     CrsrNew
        BEQ.S     CRSVBL_RETURN
        TST.B     CrsrBusy
        BNE.S     CRSVBL_RETURN
        TST.B     CrsrCouple
        BEQ.S     CRSVBL_REDRAW
        MOVE.W    MTemp,D0
        SUB.W     RawMouse,D0
        MOVE.W    D0,D2
        BGE.S     CRSVBL_HORIZ_DELTA
        NEG.W     D2
CRSVBL_HORIZ_DELTA:
        MOVE.W    ($082A).W,D1
        SUB.W     ($082E).W,D1
        BGE.S     CRSVBL_ADD_HDELTA
        SUB.W     D1,D2
        BRA.S     CRSVBL_ACCEL
CRSVBL_ADD_HDELTA:
        ADD.W     D1,D2
CRSVBL_ACCEL:
        TST.B     ($08D3).W
        BEQ.S     CRSVBL_APPLY_DELTA
        CMP.W     CrsrThresh,D2
        BLT.S     CRSVBL_APPLY_DELTA
        ADD.W     D1,D1
        ADD.W     D0,D0
CRSVBL_APPLY_DELTA:
        ADD.W     D1,($082E).W
        ADD.W     D0,RawMouse
        LEA       CrsrPin,A0
        MOVE.L    RawMouse,D0
        BSR.S     PIN_POINT_TO_RECT
        MOVE.L    D0,RawMouse
        MOVE.L    D0,MTemp
        AND.L     MouseMask,D0
        MOVE.L    MouseOffset,D1
        BEQ.S     CRSVBL_UPDATE_POS
        ADD.L     D1,D0
        BSR.S     PIN_POINT_TO_RECT
CRSVBL_UPDATE_POS:
        MOVE.L    D0,Mouse
CRSVBL_REDRAW:
        TST.B     CrsrObscure
        BNE.S     CRSVBL_CLEAR_FLAGS
        BSR.W     P_HideCursor
CRSVBL_CLEAR_FLAGS:
        CLR.B     CrsrNew
        CLR.B     CrsrObscure
        BSR.W     P_ShowCursor
        RTS
PIN_POINT_TO_RECT:
        CMP.W     2(A0),D0
        BGE.S     PIN_CHECK_RIGHT
        MOVE.W    2(A0),D0
PIN_CHECK_RIGHT:
        CMP.W     6(A0),D0
        BLE.S     PIN_CHECK_TOP
        MOVE.W    6(A0),D0
        SUBQ.W    #1,D0
PIN_CHECK_TOP:
        SWAP      D0
        CMP.W     (A0),D0
        BGE.S     PIN_CHECK_BOTTOM
        MOVE.W    (A0),D0
PIN_CHECK_BOTTOM:
        CMP.W     4(A0),D0
        BLE.S     PIN_DONE
        MOVE.W    4(A0),D0
        SUBQ.W    #1,D0
PIN_DONE:
        SWAP      D0
        RTS
PinRect:
        MOVE.L    4(SP),D0
        MOVEA.L   8(SP),A0
        BSR.S     PIN_POINT_TO_RECT
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        MOVE.L    D0,(SP)
        JMP       (A0)
