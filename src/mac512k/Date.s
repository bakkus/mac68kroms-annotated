; Date.s
; Seconds to date and date to seconds
; $00FF1E-$010000

Secs2Date:
        MOVEM.L   D0-D4/A0,-(SP)
        MOVEQ     #0,D1
        LSR.L     #$1,D0
        ROXR.L    #$1,D1
        DIVU.W    #$A8C0,D0
        SWAP      D0
        MOVE.W    D0,D1
        ROL.L     #$1,D1
        CLR.W     D0
        SWAP      D0
        MOVE.L    D0,D2
        ASL.L     #$2,D2
        DIVU.W    #$05B5,D2
        ADDI.W    #$0770,D2
        MOVE.W    D2,(A0)+
        MOVEQ     #59,D3
        ANDI.W    #3,D2
        BNE.S     S2D_NOT_LEAP
        ADDQ.W    #1,D3
S2D_NOT_LEAP:
        CLR.W     D2
        SWAP      D2
        LSR.W     #2,D2
        MOVEQ     #1,D4
        CMP.W     D3,D2
        BLT.S     S2D_PAST_FEB
        ADDQ.W    #2,D4
        SUB.W     D3,D2
S2D_PAST_FEB:
        LSL.L     #$7,D2
        MOVEQ     #71,D3
        ADD.L     D3,D2
        DIVU.W    #$0F4F,D2
        ADD.W     D4,D2
        SWAP      D2
        LSR.W     #7,D2
        ADDQ.W    #1,D2
        MOVE.L    D2,(A0)+
        DIVU.W    #$0E10,D1
        MOVE.W    D1,(A0)+
        CLR.W     D1
        SWAP      D1
        DIVU.W    #$003C,D1
        SWAP      D1
        MOVE.L    D1,(A0)+
        ADDQ.W    #5,D0
        DIVU.W    #7,D0
        SWAP      D0
        ADDQ.W    #1,D0
        MOVE.W    D0,(A0)
        MOVEM.L   (SP)+,D0-D4/A0
        RTS
Date2Secs:
        MOVEM.L   D1-D4,-(SP)
        MOVEQ     #0,D0
        ADDQ.L    #8,A0
        MOVE.L    (A0),D1
        MOVE.W    D1,D0
        SWAP      D1
        MOVE.W    -(A0),D2
        MOVEQ     #60,D3
        MULU.W    D3,D2
        ADD.W     D1,D2
        MULU.W    D3,D2
        ADD.L     D2,D0
        MOVE.W    -(A0),D1
        SUBQ.W    #1,D1
        MOVE.W    -(A0),D2
        MOVE.W    -(A0),D3
        MOVE.W    D3,D4
        SUBI.W    #$0770,D3
        MULU.W    #$05B5,D3
        ADDQ.L    #3,D3
        LSR.L     #$2,D3
        ADD.W     D3,D1
        SUBQ.W    #1,D2
        CMPI.W    #1,D2
        BLE.S     S2D_IN_JAN_FEB
        SUBQ.W    #2,D2
        MOVEQ     #59,D3
        ANDI.W    #3,D4
        BNE.S     S2D_PAST_FEB_NO
        ADDQ.W    #1,D3
S2D_PAST_FEB_NO:
        ADD.W     D3,D1
S2D_IN_JAN_FEB:
        MULU.W    #$0F4D,D2
        ADDI.W    #$0034,D2
        LSR.W     #7,D2
        ADD.W     D2,D1
        MULU.W    #$A8C0,D1
        ADD.L     D1,D1
        ADD.L     D1,D0
        MOVEM.L   (SP)+,D1-D4
        RTS
        ADDQ.W    #1,A0
        SUBQ.B    #1,-(A0)
        DC.W      $5744
        DC.B      $41
size_Main:
        DC.B      $20
