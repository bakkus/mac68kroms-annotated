; Serial.s
; SCC serial drivers .AIn, .AOut, .BIn and .BOut
; $002552-$002AB0

Driver_AIn:
        DC.W      $4D00,$0000,$0000,$0000,$0060,$036A,$0232,$01F6
        DC.W      $01F4
        DC.B      4,'.AIn'
        DC.B      $20
Driver_AOut:
        DC.W      $4E00,$0000,$0000,$0000,$0054,$02A4,$021A,$01DE
        DC.W      $019C
        DC.B      5,'.AOut'
Driver_BIn:
        DC.W      $4D00,$0000,$0000,$0000,$0036,$0340,$0208,$01CC
        DC.W      $01C4
        DC.B      4,'.BIn'
        DC.B      $20
Driver_BOut:
        DC.W      $4E00,$0000,$0000,$0000,$0050,$027A,$01F0,$01B4
        DC.W      $017E
        DC.B      5,'.BOut'
E_AIn_Open:
        MOVE.L    A1,($02D4).W
        RTS
E_BIn_Open:
        MOVE.L    A1,ABusDCE
        RTS
E_AOut_Open:
        MOVEQ     #8,D0
        LEA       SerialVars,A2
        LEA       SERD_TXINT_A(PC),A3
        LEA       SERD_EXTINT_A(PC),A4
        LEA       SERD_RXINT_A(PC),A5
        LEA       SERD_SPINT_A(PC),A6
        MOVEQ     #2,D1
        MOVEQ     #-9,D2
        MOVEQ     #-128,D3
        MOVE.W    SPPortA,D4
        BSR.S     SERD_OUTOPEN
        PEA       SERD_POLLPROC(PC)
        MOVE.L    (SP)+,($013E).W
        RTS
E_BOut_Open:
        MOVEQ     #0,D0
        LEA       ABusVars,A2
        LEA       SERD_TXINT_B(PC),A3
        LEA       SERD_EXTINT_B(PC),A4
        LEA       SERD_RXINT_B(PC),A5
        LEA       SERD_SPINT_B(PC),A6
        MOVEQ     #0,D1
        MOVEQ     #23,D2
        MOVEQ     #64,D3
        MOVE.W    SPPortB,D4
SERD_OUTOPEN:
        LEA       ExtStsDT,A0
        MOVE.L    A4,0(A0,D0.W)
        LEA       Lvl2DT,A0
        ADD.W     D0,D0
        MOVE.L    A3,0(A0,D0.W)
        MOVEM.L   A5-A6,8(A0,D0.W)
        MOVEQ     #112,D0
        DC.W      $A722                   ; A-line trap
        BSET.B    #7,(A0)
        MOVE.L    A0,$14(A1)
        MOVE.L    (A0),(A2)
        MOVEA.L   (A0),A2
        MOVEA.L   A2,A3
        MOVE.L    A1,(A3)+
        MOVE.W    D1,(A3)+
        BSR.W     SERD_DEFAULTBUF
        ST.B      $11(A2)
        ST.B      $14(A2)
        MOVE.B    D3,$20(A2)
        MOVE.B    D2,$29(A2)
SERD_SETCONFIG:
        MOVE.W    D4,$2A(A2)
        LEA       $21(A2),A3
        LEA       SERD_CONFIG_TBL(PC),A4
        MOVEQ     #7,D0
SERD_SETCONFIG_LOOP:
        MOVE.B    (A4)+,D1
        MOVE.W    D4,D3
        ROL.W     D1,D3
        AND.B     (A4)+,D3
        OR.B      (A4)+,D3
        MOVE.B    D3,(A3)+
        DBF       D0,SERD_SETCONFIG_LOOP
        MOVEQ     #100,D1
        AND.B     (A3),D1
        MOVE.B    D1,$22(A2)
        BSR.S     SERD_INITSCC
        MOVEQ     #0,D0
        RTS
SERD_CONFIG_TBL:
        DC.W      $040F,$4000,$0000,$0CC0,$000B,$6002,$00FF,$0008
        DC.W      $0300,$0CC0,$010B,$600A
SERD_INIT_REGS:
        DC.W      $09FF,$04FF,$01FF,$0002,$03FF,$05FF,$0209,$500B
        DC.W      $0CFF,$0DFF,$03FF,$05FF,$010E
        _Get1IxType
        DC.W      $4000,$4000,$01FF,$0A09
SERD_INITSCC:
        LEA       SERD_INIT_REGS(PC),A3
        MOVEQ     #36,D1
SERD_WRITEREGS:
        MOVE.W    SR,-(SP)
        MOVEM.L   A0-A2,-(SP)
        MOVE.W    4(A2),D2
        MOVEM.L   SCCRd,A0-A1
        ADDA.W    D2,A0
        ADDA.W    D2,A1
        ORI.W     #$0300,SR
        MOVE.B    (A0),D2
        LEA       $20(A2),A2
SERD_WRITEREGS_LOOP:
        MOVE.W    (A3)+,D0
        TST.B     D0
        BPL.S     SERD_WRITEREGS_PAIR
        MOVE.B    (A2)+,D0
        ROR.W     #8,D0
SERD_WRITEREGS_PAIR:
        MOVE.B    D0,(A1)
        ROR.W     #8,D0
        MOVE.L    (SP),(SP)
        MOVE.B    D0,(A1)
        SUBQ.W    #2,D1
        BGT.S     SERD_WRITEREGS_LOOP
        MOVE.B    (A0),D2
        LSL.B     #2,D2
        MOVEM.L   (SP)+,A0-A2
        SMI.B     $1C(A2)
        RTE
SERD_CLOSE_REGS:
        DC.W      $09FF,$080F,$4000,$4000,$0101
E_AOut_Close:
        CLR.L     ($013E).W
        LEA       ($01C2).W,A4
        LEA       ($02C6).W,A5
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_OUTCLOSE
E_BOut_Close:
        LEA       Lvl2DT,A4
        LEA       ExtStsDT,A5
        MOVEA.L   ABusVars,A2
SERD_OUTCLOSE:
        LEA       SERD_CLOSE_REGS(PC),A3
        MOVEQ     #10,D1
        BSR.S     SERD_WRITEREGS
        LEA       E_ABIn_Close(PC),A3
        MOVE.L    A3,(A4)
        MOVE.L    A3,(A5)
        ADDQ.L    #8,A4
        MOVE.L    A3,(A4)+
        MOVE.L    A3,(A4)
        MOVEA.L   $14(A1),A0
        _DisposHandle
        CLR.L     $14(A1)
        CLR.L     (A2)
E_ABIn_Close:
        RTS
E_AInOut_Status:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_STATUS
E_BInOut_Status:
        MOVEA.L   ABusVars,A2
SERD_STATUS:
        LEA       $1A(A0),A0
        MOVEQ     #-18,D0
        MOVEQ     #2,D1
        SUB.W     (A0)+,D1
        BNE.S     SERD_STATUS_CS8
        BSR.W     SERD_GETBUF
        BSR.W     SERD_BUFCOUNT
        CLR.W     (A0)+
        MOVE.W    D0,(A0)
        BRA.S     SERD_STATUS_NOERR
SERD_STATUS_CS8:
        ADDQ.W    #6,D1
        BNE.S     SERD_IODONE
        MOVE.W    $18(A2),(A0)+
        CLR.B     $18(A2)
        MOVE.L    $1A(A2),(A0)+
SERD_STATUS_NOERR:
        MOVEQ     #0,D0
SERD_IODONE:
        MOVE.L    JIODone,-(SP)
        RTS
E_AInOut_Control:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_CONTROL
E_BInOut_Control:
        MOVEA.L   ABusVars,A2
SERD_CONTROL:
        LEA       $1A(A0),A0
        MOVE.W    (A0)+,D1
        SUBQ.W    #1,D1
        BNE.S     SERD_CTL_CS8
        CLR.W     $1A(A2)
        CLR.L     $2C(A2)
        RTS
SERD_CTL_CS8:
        SUBQ.W    #7,D1
        BNE.S     SERD_CTL_CS9
        MOVE.W    (A0)+,D4
        CMP.W     $2A(A2),D4
        BEQ.S     SERD_CTL_NOERR
        BSR.W     SERD_SETCONFIG
SERD_CTL_NOERR:
        MOVEQ     #0,D0
SERD_CTL_EXIT:
        BRA.S     SERD_IODONE
SERD_CTL_CS9:
        SUBQ.W    #1,D1
        BNE.S     SERD_CTL_CS10
        PEA       SERD_CTL_NOERR(PC)
        CLR.L     $2C(A2)
        MOVEA.L   (A0)+,A4
        MOVE.W    (A0),D1
        BNE.S     SERD_SETBUF
SERD_DEFAULTBUF:
        LEA       $30(A2),A4
        MOVEQ     #64,D1
SERD_SETBUF:
        LEA       6(A2),A3
        MOVE.L    A4,(A3)+
        MOVE.W    D1,(A3)+
        LSR.W     #2,D1
        MOVE.W    D1,(A3)+
        MOVE.W    D1,(A3)+
        RTS
SERD_CTL_CS10:
        SUBQ.W    #1,D1
        BNE.S     SERD_CTL_CS11
        ADDA.W    #$0010,A2
        MOVE.L    (A0)+,(A2)+
        MOVE.W    (A0)+,(A2)+
        MOVE.B    (A0)+,(A2)
        BRA.S     SERD_CTL_NOERR
SERD_CTL_CS11:
        MOVE.B    $28(A2),D0
        SUBQ.W    #1,D1
        BEQ.S     SERD_WRITEWR5
        BSET.B    #4,D0
        SUBQ.W    #1,D1
        BNE.S     SERD_CTL_BADCODE
SERD_WRITEWR5:
        BSR.S     SERD_TXREADY
        MOVE.B    #5,(A3)
        MOVE.L    (SP),(SP)
        MOVE.B    D0,(A3)
        BRA.S     SERD_CTL_NOERR
SERD_CTL_BADCODE:
        MOVEQ     #-17,D0
SERD_CTL_EXIT2:
        BRA.S     SERD_CTL_EXIT
E_AOut_Prime:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_WRITE
E_BOut_Prime:
        MOVEA.L   ABusVars,A2
SERD_WRITE:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        BSR.S     SERD_OUTHELD
        BNE.S     SERD_XMIT_EXIT
SERD_XMIT:
        BSR.S     SERD_TXREADY
        BEQ.S     SERD_XMIT_EXIT
        MOVE.B    $17(A2),D0
        CLR.B     $17(A2)
        ANDI.W    #$00FF,D0
        BNE.S     SERD_XMIT_CHAR
        MOVEA.L   JFetch,A0
        JSR       (A0)
SERD_XMIT_CHAR:
        MOVE.B    D0,4(A3)
        TST.W     D0
        BMI.S     SERD_XMIT_LAST
SERD_XMIT_EXIT:
        ST.B      $1B(A2)
        MOVEQ     #0,D0
        RTE
SERD_XMIT_LAST:
        CLR.B     $1B(A2)
        MOVE.W    (SP)+,SR
SERD_DONE_NOERR:
        MOVEQ     #0,D0
        BRA.S     SERD_CTL_EXIT2
SERD_TXREADY:
        MOVEA.L   SCCRd,A3
        ADDA.W    4(A2),A3
        BTST.B    #2,(A3)
        ADDA.L    #$200001,A3
        RTS
SERD_OUTHELD:
        TST.B     $10(A2)
        BEQ.S     SERD_OUTHELD_CTS
        TST.B     $1D(A2)
        BNE.S     SERD_OUTHELD_YES
SERD_OUTHELD_CTS:
        TST.B     $11(A2)
        BEQ.S     SERD_OUTHELD_NO
        TST.B     $1C(A2)
        BEQ.S     SERD_OUTHELD_NO
SERD_OUTHELD_YES:
        MOVEQ     #1,D0
        RTS
SERD_OUTHELD_NO:
        MOVEQ     #0,D0
        RTS
SERD_TXINT_B:
        MOVEA.L   ABusVars,A2
        BRA.S     SERD_TXINT
SERD_TXINT_A:
        MOVEA.L   SerialVars,A2
SERD_TXINT:
        TST.B     $17(A2)
        BNE.S     SERD_TXRESUME
        TST.B     $1B(A2)
        BEQ.S     SERD_TXINT_IDLE
        BSR.S     SERD_OUTHELD
        BNE.S     SERD_TXINT_IDLE
SERD_TXRESUME:
        MOVEA.L   (A2),A1
        MOVE.W    SR,-(SP)
        BRA.W     SERD_XMIT
SERD_TXINT_IDLE:
        MOVE.B    #$28,(A1)
        RTS
SERD_CLRXOFF:
        CLR.B     $1D(A2)
SERD_CHECKRESUME:
        TST.B     $1B(A2)
        BNE.S     SERD_TXRESUME
        RTS
E_AIn_Prime:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_READ
E_BIn_Prime:
        MOVEA.L   ABusVars,A2
SERD_READ:
        BSR.S     SERD_GETBUF
SERD_READ_LOOP:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        CMP.W     $2C(A2),D2
        BEQ.S     SERD_READ_PEND
        MOVE.B    0(A3,D2.W),D0
        ADDQ.W    #1,D2
        CMP.W     D3,D2
        BNE.S     SERD_READ_STASH
        MOVEQ     #0,D2
SERD_READ_STASH:
        MOVE.W    D2,$2E(A2)
        BSR.S     SERD_STASH
        MOVE.W    (SP)+,SR
        TST.W     D0
        BPL.S     SERD_READ_LOOP
        BSR.S     SERD_INFLOW
        BRA.W     SERD_DONE_NOERR
SERD_READ_PEND:
        ST.B      $1A(A2)
        BRA.S     SERD_INFLOW_MASKED
SERD_INFLOW:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
SERD_INFLOW_MASKED:
        TST.B     $16(A2)
        BEQ.S     SERD_INFLOW_EXIT
        BSR.S     SERD_GETBUF
        BSR.S     SERD_BUFCOUNT
        CMP.W     $C(A2),D0
        BHI.S     SERD_INFLOW_EXIT
        BCLR.B    #7,$19(A2)
        BEQ.S     SERD_INFLOW_EXIT
        MOVE.B    $12(A2),D0
        BSR.S     SERD_QUEUEFLOW
SERD_INFLOW_EXIT:
        MOVEQ     #0,D0
        RTE
SERD_STASH:
        MOVE.L    JStash,-(SP)
        RTS
SERD_QUEUEFLOW:
        LEA       $17(A2),A0
        TST.B     (A0)
        BEQ.S     SERD_SENDFLOW
SERD_QUEUEFLOW_CLR:
        CLR.B     (A0)
SERD_QUEUEFLOW_RTS:
        RTS
SERD_SENDFLOW:
        MOVE.B    D0,(A0)
        BSR.W     SERD_TXREADY
        BEQ.S     SERD_QUEUEFLOW_RTS
        MOVE.B    D0,4(A3)
        BRA.S     SERD_QUEUEFLOW_CLR
SERD_GETBUF:
        MOVEA.L   6(A2),A3
        MOVE.W    $A(A2),D3
        MOVEM.W   $2C(A2),D1-D2
        RTS
SERD_BUFCOUNT:
        MOVE.W    D1,D0
        SUB.W     D2,D0
        BCC.W     SERD_BUFCOUNT_RTS
        ADD.W     D3,D0
SERD_BUFCOUNT_RTS:
        RTS
SERD_POLLPROC:
        MOVEA.L   ($013A).W,A4
        MOVE.L    (SP)+,($0124).W
SERD_POLLPROC_POLL:
        TST.B     (A5)
        BMI.S     SERD_POLLPROC_NEXT
        MOVE.B    (A6),-(SP)
        BRA.S     SERD_POLLPROC_POLL
SERD_POLLPROC_NEXT:
        CMPA.L    SP,A4
        BEQ.S     SERD_POLLPROC_EXIT
        SUBQ.W    #2,A4
        MOVE.B    (A4),D0
        LEA       SerialVars,A3
        LEA       ($009FFFFA).L,A0
        LEA       ($00BFFFFB).L,A1
        BSR.S     SERD_RXCHAR
        BRA.S     SERD_POLLPROC_POLL
SERD_POLLPROC_EXIT:
        MOVEA.L   ($013A).W,SP
        MOVE.L    ($0124).W,-(SP)
        RTS
SERD_RXINT_B:
        LEA       ABusVars,A3
        BRA.S     SERD_RXINT
SERD_RXINT_A:
        LEA       SerialVars,A3
SERD_RXINT:
        MOVE.B    4(A0),D0
SERD_RXCHAR:
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3
        TST.B     $10(A2)
        BEQ.S     SERD_RXSTORE
        MOVEQ     #127,D1
        AND.B     D0,D1
        CMP.B     $12(A2),D1
        BEQ.W     SERD_CLRXOFF
        CMP.B     $13(A2),D1
        BNE.S     SERD_RXSTORE
        ST.B      $1D(A2)
        BRA.S     SERD_RXINT_RTS
SERD_RXSTORE:
        TST.B     $1A(A2)
        BEQ.S     SERD_RXBUFFER
        MOVEA.L   A3,A1
        BSR.W     SERD_STASH
        BPL.S     SERD_RXINT_RTS
        CLR.B     $1A(A2)
        BRA.W     SERD_DONE_NOERR
SERD_RXBUFFER:
        BSR.W     SERD_GETBUF
        MOVE.B    D0,0(A3,D1.W)
        ADDQ.W    #1,D1
        CMP.W     D3,D1
        BNE.S     SERD_RXBUFFER_CHK
        MOVEQ     #0,D1
SERD_RXBUFFER_CHK:
        CMP.W     D2,D1
        BNE.S     SERD_RXBUFFER_STORED
        BSET.B    #0,$18(A2)
        RTS
SERD_RXBUFFER_STORED:
        MOVE.W    D1,$2C(A2)
        TST.B     $16(A2)
        BEQ.S     SERD_RXINT_RTS
        BSR.W     SERD_BUFCOUNT
        SUB.W     D0,D3
        CMP.W     $E(A2),D0
        BCC.S     SERD_RXINT_RTS
        BSET.B    #7,$19(A2)
        BNE.S     SERD_RXINT_RTS
        MOVE.B    $13(A2),D0
        BSR.W     SERD_QUEUEFLOW
SERD_RXINT_RTS:
        RTS
SERD_SPINT_B:
        LEA       ABusVars,A3
        BRA.S     SERD_SPINT
SERD_SPINT_A:
        LEA       SerialVars,A3
SERD_SPINT:
        MOVE.B    #1,(A1)
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3
        MOVE.B    (A0),D1
        MOVEQ     #112,D3
        AND.B     D3,D1
        OR.B      D1,$18(A2)
        MOVE.B    4(A0),D0
        MOVE.B    $14(A2),D2
        EOR.B     D1,D2
        MOVE.B    #$30,(A1)
        AND.B     D3,D2
        BEQ.W     SERD_RXSTORE
        TST.B     $1A(A2)
        BEQ.S     SERD_RXINT_RTS
        MOVEQ     #-89,D0
SERD_ABORTREAD:
        MOVEA.L   A3,A1
        CLR.B     $1A(A2)
        BRA.W     SERD_IODONE
SERD_EXTINT_B:
        LEA       ABusVars,A3
        BRA.S     SERD_EXTINT
SERD_EXTINT_A:
        LEA       SerialVars,A3
SERD_EXTINT:
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3
        MOVE.B    D1,D2
        AND.B     $15(A2),D2
        BEQ.S     SERD_EXTINT_NOEVT
        MOVEM.L   D0/A0,-(SP)
        MOVEA.W   #$000B,A0
        ASL.W     #8,D0
        MOVE.B    D1,D0
        SWAP      D0
        MOVE.W    $18(A3),D0
        _PostEvent
        MOVEM.L   (SP)+,D0/A0
SERD_EXTINT_NOEVT:
        TST.B     D1
        BMI.S     SERD_EXTINT_BREAK
        LSL.B     #2,D0
        SMI.B     $1C(A2)
        BPL.W     SERD_CHECKRESUME
        RTS
SERD_EXTINT_BREAK:
        TST.B     D0
        BMI.S     SERD_EXTINT_BRKRECD
        MOVE.B    4(A0),D0
        RTS
SERD_EXTINT_BRKRECD:
        MOVEQ     #-90,D0
        TST.B     $1A(A2)
        BNE.S     SERD_ABORTREAD
        RTS
