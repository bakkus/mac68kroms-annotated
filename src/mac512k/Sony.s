; Sony.s
; Sony 400K floppy driver
; $001690-$002552

DRVR_Sony:
        DC.W      $4F00,$0000,$0000,$0000,$0050,$018C,$00DA,$0144
        DC.W      $00B4
        DC.B      5,'.Sony'
INITDSKTBL:
        DC.W      $0870,$017A,$0A0C,$0AC8,$0D20,$05EC,$09D4,$06DC
        DC.W      $00C8,$065A,$02B4,$07DA
INITPARAMS:
        DC.W      $0800,$0200,$4000,$0800,$0000,$012C,$05DC,$0FA0
        DC.W      $0005,$0078,$0064,$001E,$1D4C,$0000,$3840,$FC00
E_Sony_Open:
        MOVEQ     #125,D0
        ADD.L     D0,D0
        _NewPtrSysClear
        MOVE.L    A0,($0134).W
        MOVEA.L   A0,A2
        MOVE.L    A1,(A0)
        MOVE.W    $18(A1),D2
        LEA       DrvQHdr,A1
        JSR       InitQueuePrim(PC)
        MOVEQ     #74,D0
        LEA       6(A2,D0.W),A0
        MOVEQ     #1,D0
        BSR.S     SONY_ADD_DRIVE
        ADDA.W    #$0042,A0
        MOVEQ     #2,D0
        BSR.S     SONY_ADD_DRIVE
        LEA       INITDSKTBL(PC),A0
        LEA       ($0222).W,A1
        MOVEQ     #11,D1
        JSR       JmpTblInit(PC)
        ST.B      $18(A2)
        LEA       $2A(A2),A1
        LEA       INITPARAMS(PC),A0
        MOVEQ     #32,D0
        _BlockMove
        LEA       4(A2),A0
        MOVE.W    #1,4(A0)
        LEA       Sony_DiskVBLTask(PC),A1
        MOVE.L    A1,6(A0)
        MOVE.W    #$001E,$A(A0)
        _VInstall
E_Sony_Close:
        RTS
SONY_ADD_DRIVE:
        SWAP      D0
        MOVE.W    D2,D0
AddDrive:
        MOVE.L    D0,6(A0)
        LEA       DrvQHdr,A1
        JMP       Enqueue(PC)
Sony_DiskDone:
        MOVE.W    D0,DskErr
SONY_DISKDONE_1:
        MOVEA.L   ($0134).W,A1
        CLR.B     $19(A1)
        MOVEA.L   (A1),A1
        MOVE.L    JIODone,-(SP)
        RTS
E_Sony_Control:
        MOVE.L    ($0242).W,-(SP)
        RTS
Sony_Control:
        MOVE.W    $1A(A0),D0
        SUBQ.W    #1,D0
        BNE.S     SONY_CTL_OTHER
        MOVE.W    SR,-(SP)
        ORI.W     #$0100,SR
        BSR.W     Sony_PowerDown
        MOVE.B    #$20,$1C00(A2)
        CLR.B     $19(A1)
        RTE
SONY_CTL_OTHER:
        SUBQ.W    #6,D0
        BEQ.S     SONY_CTL_EJECT
        SUBQ.W    #1,D0
        BNE.S     Sony_DiskCtlErr
        MOVEA.L   ($0134).W,A1
        MOVE.L    $1C(A0),$F4(A1)
        BRA.S     SONY_CTL_NOERR
Sony_DiskCtlErr:
        MOVEQ     #-17,D0
        BRA.S     Sony_DiskDone
SONY_CTL_EJECT:
        BSR.S     Sony_CkDrvNum
        BNE.S     Sony_DiskDone
        BSR.W     Sony_FastPower
        MOVEQ     #13,D0
        BSR.W     Sony_AdrDisk
        TST.B     $E00(A0)
        MOVE.W    $42(A1),D0
        BSR.W     E_Sony_WakeUp
        MOVE.B    $48(A1),3(A1,D1.W)
        TST.B     $C00(A0)
        MOVEQ     #0,D0
        BSR.W     Sony_PowerDown
SONY_CTL_NOERR:
        MOVEQ     #0,D0
        BRA.S     Sony_DiskDone
E_Sony_Status:
        MOVEQ     #-18,D0
        CMPI.W    #8,$1A(A0)
        BNE.W     Sony_DiskDone
        BSR.S     Sony_CkDrvNum
        BNE.W     Sony_DiskDone
        LEA       $1C(A0),A0
        MOVEQ     #11,D0
        ADDA.W    D1,A1
E_SONY_STATUS_LOOP:
        MOVE.W    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BGT.S     E_SONY_STATUS_LOOP
        BRA.W     Sony_DiskDone
Sony_CkDrvNum:
        MOVEA.L   ($0134).W,A1
        ST.B      $19(A1)
        MOVE.W    $16(A0),D0
        BEQ.S     SONY_CKDRVNUM_ERR
        CMPI.W    #2,D0
        BGT.S     SONY_CKDRVNUM_ERR
        MOVE.W    D0,$12(A1)
        BSR.W     Sony_GetDrv1
        MOVEQ     #0,D0
        RTS
SONY_CKDRVNUM_ERR:
        MOVEQ     #-56,D0
        RTS
E_Sony_Prime:
        MOVE.L    ($0226).W,-(SP)
        RTS
Sony_DiskPrime:
        ORI.W     #$0100,SR
        MOVE.W    6(A0),D3
        BTST.B    #6,$2D(A0)
        SNE.B     DskVerify
        BSR.S     Sony_CkDrvNum
        BNE.S     SONY_DISKPRIME_ERR_4
        MOVE.W    D3,$32(A1)
        BSR.W     Sony_DiskSelect
        BSR.W     SONY_CKINSTALLED
        BMI.S     SONY_DISKPRIME_ERR_4
        MOVEQ     #2,D0
        BSR.W     Sony_AdrAndSense
        BPL.S     SONY_DISKPRIME_CONT
        CLR.B     3(A1,D1.W)
        MOVEQ     #-65,D0
        BRA.S     SONY_DISKPRIME_ERR_4
SONY_DISKPRIME_CONT:
        CMPI.B    #2,3(A1,D1.W)
        BEQ.S     SONY_DISKPRIME_OK
        BSR.W     Sony_FastPower
        BSR.W     E_Sony_Recal
        BMI.S     SONY_DISKPRIME_ERR_2
        BSR.W     E_Sony_MakeSpdTbl
        BNE.S     SONY_DISKPRIME_ERR_2
        MOVEQ     #6,D0
        BSR.W     Sony_AdrAndSense
        SPL.B     2(A1,D1.W)
        MOVE.B    #2,3(A1,D1.W)
        CLR.B     $12(A1,D1.W)
SONY_DISKPRIME_OK:
        BSR.W     Sony_CheckRead
        BEQ.S     SONY_DISKPRIME_SKIP
        MOVE.W    BufTgFBkNum,$26(A1)
        TST.B     2(A1,D1.W)
        BPL.S     SONY_DISKPRIME_SKIP
        MOVEQ     #-44,D0
SONY_DISKPRIME_ERR:
        MOVE.W    $3A(A1),D2
        BRA.S     SONY_DISKPRIME_POFFEXIT
SONY_DISKPRIME_ERR_2:
        MOVEQ     #0,D2
SONY_DISKPRIME_POFFEXIT:
        MOVE.W    D0,-(SP)
        MOVE.W    D2,D0
        BSR.W     Sony_PowerDown
        MOVE.W    (SP)+,D0
SONY_DISKPRIME_ERR_4:
        ANDI.W    #$F8FF,SR
        BRA.W     Sony_DiskDone
SONY_DISKPRIME_SKIP:
        MOVE.W    0(A1,D1.W),D6
        BSR.W     Sony_SetSpeed
        BSR.W     Sony_RWPowerUp
        ST.B      $13(A1,D1.W)
SONY_DISKPRIME_NEXT:
        MOVEA.L   (A1),A2
        MOVEA.L   8(A2),A0
        MOVE.L    $10(A2),D0
        LSR.L     #$8,D0
        LSR.L     #$1,D0
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEQ     #4,D7
        MOVEQ     #13,D4
SONY_GETTRACK_ZONE:
        MOVEQ     #15,D5
        SUBQ.W    #1,D4
SONY_GETTRACK_TRACK:
        MOVEQ     #0,D6
SONY_GETTRACK_SIDE:
        ADD.W     D4,D2
        CMP.W     D0,D2
        BGT.S     SONY_GETTRACK_FOUND
        TST.B     D6
        BNE.S     SONY_GETTRACK_NEXTTRK
        MOVE.B    $12(A1,D1.W),D6
        BNE.S     SONY_GETTRACK_SIDE
SONY_GETTRACK_NEXTTRK:
        ADDQ.W    #1,D3
        DBF       D5,SONY_GETTRACK_TRACK
        DBF       D7,SONY_GETTRACK_ZONE
SONY_GETTRACK_PARAMERR:
        MOVEQ     #-50,D0
        BRA.S     SONY_DISKPRIME_ERR
SONY_GETTRACK_FOUND:
        TST.B     D6
        BEQ.S     SONY_GETTRACK_SECTORS
        BSET.B    #$0B,D3
        TST.B     5(A1,D1.W)
        BNE.S     SONY_GETTRACK_SECTORS
        MOVEQ     #-78,D0
        BRA.S     SONY_DISKPRIME_ERR
SONY_GETTRACK_SECTORS:
        MOVE.W    D3,$16(A1)
        SUB.W     D2,D0
        ADD.W     D0,D4
        NEG.W     D0
        MOVE.W    D4,$20(A1)
        MOVE.L    $24(A0),D5
        MOVE.L    $28(A0),D2
        SUB.L     D2,D5
        LSR.L     #$8,D5
        LSR.L     #$1,D5
        BEQ.S     SONY_GETTRACK_PARAMERR
        CMP.W     D5,D0
        BLE.S     SONY_GETTRACK_MAP
        MOVE.W    D5,D0
SONY_GETTRACK_MAP:
        MOVEQ     #0,D3
SONY_GETTRACK_MAPLOOP:
        BSET.B    D4,D3
        ADDQ.W    #1,D4
        SUBQ.W    #1,D0
        BNE.S     SONY_GETTRACK_MAPLOOP
        MOVE.L    D3,$22(A1)
        MOVE.L    $20(A0),D3
        ADD.L     D2,D3
        MOVE.L    D3,$1C(A1)
        LSR.L     #$8,D2
        LSR.L     #$1,D2
        MOVE.W    D2,$28(A1)
        MOVE.B    $2C(A1),$2D(A1)
E_Sony_ReSeek:
        MOVE.L    ($024A).W,-(SP)
        RTS
Sony_ReSeek:
        MOVE.B    $30(A1),$31(A1)
SONY_RESEEK_RETRY:
        MOVE.W    $16(A1),D6
        BSR.W     E_Sony_Seek
        BMI.S     SONY_RESEEK_ERR
        MOVE.B    $2A(A1),$2B(A1)
        LSR.W     #4,D6
        LSL.W     #3,D6
        LEA       $1A(A1,D1.W),A2
        LEA       4(A2,D6.W),A2
        MOVE.L    Ticks,D2
        MOVE.L    (A2),D0
        BEQ.S     SONY_RESEEK_CONT
        SUB.L     D2,D0
        NEG.L     D0
        CMP.L     $44(A1),D0
        BLT.S     SONY_RESEEK_SKIP
SONY_RESEEK_CONT:
        MOVE.L    D2,(A2)
        LEA       SONY_RESEEK_CONT_2(PC),A3
        BRA.W     SONY_GETFREQ1
SONY_RESEEK_CONT_2:
        BMI.S     SONY_RESEEK_ERR
        MOVE.W    -(A2),D0
        LEA       DT_Sony_SpeedCheckTbl(PC),A0
        LSR.W     #1,D6
        ADDA.W    D6,A0
        CMP.W     (A0)+,D4
        BGT.S     SONY_RESEEK_ADJUST
        NEG.W     D0
        CMP.W     (A0),D4
        BGT.S     SONY_RESEEK_SKIP
SONY_RESEEK_ADJUST:
        SUB.W     D0,-(A2)
        CLR.L     4(A2)
        ADDQ.W    #1,$18(A1,D1.W)
        SUBQ.B    #1,$31(A1)
        BPL.S     SONY_RESEEK_RETRY
        MOVEQ     #-79,D0
SONY_RESEEK_ERR:
        BRA.W     SONY_RESEEK_ERR_6
SONY_RESEEK_SKIP:
        MOVE.B    $2E(A1),$2F(A1)
SONY_RESEEK_RETRY_2:
        MOVE.L    D1,D6
        BSR.W     Sony_RdAddrSetup
        BPL.S     SONY_RESEEK_GOTADR
SONY_RESEEK_RDERR:
        PEA       SONY_RESEEK_SOFTERR(PC)
        BRA.S     SONY_RESEEK_TOEMPTYPD
SONY_RESEEK_GOTADR:
        CMP.W     $16(A1),D1
        BEQ.S     SONY_RESEEK_ONTRACK
        MOVEQ     #-80,D0
        PEA       SONY_RESEEK_ERR_6(PC)
SONY_RESEEK_TOEMPTYPD:
        BRA.W     Sony_EmptyPD
SONY_RESEEK_ONTRACK:
        MOVE.L    $22(A1),D0
        BTST.L    D2,D0
        BNE.S     SONY_RESEEK_GOTSECT
        ADDQ.L    #1,RndSeed
        MOVEQ     #-81,D0
        PEA       SONY_RESEEK_WRGSECT(PC)
        BRA.S     SONY_RESEEK_TOEMPTYPD
SONY_RESEEK_GOTSECT:
        MOVE.W    D2,TagData
        CMPI.B    #$1F,D3
        SGT.B     $12(A1,D6.W)
        SUB.W     $20(A1),D2
        MOVE.W    D2,D1
        ASL.L     #$8,D1
        ADD.L     D1,D1
        ADD.L     $1C(A1),D1
        MOVEA.L   D1,A0
        MOVE.W    $28(A1),D1
        ADD.W     D2,D1
        MOVE.W    D1,D0
        ADD.W     D1,D1
        ADD.W     D0,D1
        ASL.W     #2,D1
        MOVE.W    D1,$F8(A1)
        BSR.W     Sony_CheckRead
        BEQ.S     SONY_RESEEK_OTREAD
        MOVE.L    $F4(A1),D3
        BEQ.S     SONY_RESEEK_FILETAG
SONY_RESEEK_WRTAGS:
        MOVEA.L   D3,A1
        ADDA.W    D1,A1
        LEA       BufTgFNum,A2
        MOVE.L    (A1)+,(A2)+
        MOVE.L    (A1)+,(A2)+
        MOVE.L    (A1)+,(A2)+
        BRA.S     SONY_RESEEK_OTWRITE
SONY_RESEEK_FILETAG:
        ADD.W     $26(A1),D0
        MOVE.W    D0,BufTgFBkNum
        MOVE.L    Time,BufTgDate
SONY_RESEEK_OTWRITE:
        BSR.W     E_Sony_WrData
        BNE.W     SONY_RESEEK_RDERR
        BRA.S     SONY_RESEEK_SECTDONE
SONY_RESEEK_OTREAD:
        BSR.W     E_Sony_RdData
        BNE.W     SONY_RESEEK_RDERR
        MOVEA.L   ($0134).W,A1
        MOVE.L    $F4(A1),D0
        BEQ.S     SONY_RESEEK_SECTDONE
        MOVEA.L   D0,A0
        ADDA.W    $F8(A1),A0
        LEA       BufTgFNum,A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
SONY_RESEEK_SECTDONE:
        PEA       SONY_RESEEK_AFTERIO(PC)
Sony_EmptyPD:
        MOVEA.L   (SP)+,A4
        PEA       SONY_EMPTYPD_RESUME(PC)
        MOVE.L    ($013E).W,-(SP)
        BEQ.S     SONY_EMPTYPD_NOPROC
        MOVEA.L   ($0134).W,A1
        MOVEM.L   D0/D2-D3/A0/A4,$D0(A1)
        RTS
SONY_EMPTYPD_RESUME:
        BSR.W     Sony_GetDrv1
        MOVEM.L   $D0(A1),D0/D2-D3/A0/A4
        JMP       (A4)
SONY_EMPTYPD_NOPROC:
        MOVEA.L   ($013A).W,SP
        BSR.W     Sony_GetDrv1
        JMP       (A4)
Sony_CheckRead:
        CMPI.B    #2,$33(A1)
        RTS
SONY_RESEEK_AFTERIO:
        TST.B     $18(A1)
        BNE.S     SONY_RESEEK_CKWRITE
        ANDI.W    #$F8FF,SR
SONY_RESEEK_CKWRITE:
        BSR.S     Sony_CheckRead
        BEQ.S     SONY_RESEEK_COUNT
        TST.B     CPUFlag
        BNE.S     SONY_RESEEK_COUNT
        BSR.W     SONY_WAITSECT
SONY_RESEEK_COUNT:
        MOVEA.L   (A1),A2
        MOVEA.L   8(A2),A0
        MOVEQ     #2,D0
        ASL.L     #$8,D0
        ADD.L     D0,$10(A2)
        ADD.L     D0,$28(A0)
        MOVE.L    $22(A1),D0
        MOVE.W    TagData,D2
        BCLR.B    D2,D0
        MOVE.L    D0,$22(A1)
        BNE.W     SONY_RESEEK_SKIP
        MOVE.L    $28(A0),D0
        CMP.L     $24(A0),D0
        BLT.W     SONY_DISKPRIME_NEXT
        MOVEQ     #0,D0
SONY_RESEEK_ERR_3:
        BRA.W     SONY_DISKPRIME_ERR
SONY_RESEEK_SOFTERR:
        ADDQ.W    #1,$14(A1,D1.W)
        SUBQ.B    #1,$2B(A1)
        BPL.W     SONY_RESEEK_SKIP
SONY_RESEEK_ERR_6:
        ANDI.W    #$F8FF,SR
        SUBQ.B    #1,$2D(A1)
        BLE.S     SONY_RESEEK_ERR_7
        BSR.W     E_Sony_Recal
        BMI.S     SONY_RESEEK_ERR_7
        BSR.W     E_Sony_MakeSpdTbl
        BPL.W     E_Sony_ReSeek
SONY_RESEEK_ERR_7:
        BRA.S     SONY_RESEEK_ERR_3
SONY_RESEEK_WRGSECT:
        SUBQ.B    #1,$2F(A1)
        BMI.S     SONY_RESEEK_ERR_6
        BSR.W     SONY_WAITSECT
        BRA.W     SONY_RESEEK_RETRY_2
Sony_GetDrive:
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2
Sony_GetDrv1:
        MOVEA.L   ($0134).W,A1
        CMPI.W    #1,$12(A1)
        BEQ.S     SONY_GETDRV1_INT
        MOVE.W    #$008C,D1
        RTS
SONY_GETDRV1_INT:
        MOVEQ     #74,D1
        RTS
Sony_AdrDisk:
        BSR.S     Sony_GetDrive
        TST.B     $200(A0)
        TST.B     $600(A0)
        TST.B     $800(A0)
        LSR.B     #1,D0
        BCC.S     SONY_ADRDISK_SEL
        TST.B     $A00(A0)
SONY_ADRDISK_SEL:
        BCLR.B    #5,$1E00(A2)
        LSR.B     #1,D0
        BCC.S     SONY_ADRDISK_CA0
        BSET.B    #5,$1E00(A2)
SONY_ADRDISK_CA0:
        LSR.B     #1,D0
        BCS.S     SONY_ADRDISK_CA1
        TST.B     (A0)
SONY_ADRDISK_CA1:
        LSR.B     #1,D0
        BCS.S     SONY_ADRDISK_DONE
        TST.B     $400(A0)
SONY_ADRDISK_DONE:
        RTS
Sony_AdrAndSense:
        BSR.S     Sony_AdrDisk
Sony_Sense:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        TST.B     $1A00(A0)
        MOVE.B    $1C00(A0),D0
        TST.B     $1800(A0)
        MOVE.W    (SP)+,SR
        TST.B     D0
        RTS
Sony_AdrAndStrb:
        BSR.S     Sony_AdrDisk
Sony_Pulse:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        TST.B     $E00(A0)
        TST.B     $C00(A0)
        RTE
Sony_SetSpeed:
        BSR.S     Sony_GetDrv1
        MOVE.W    D6,D2
        LSR.W     #4,D2
        LSL.W     #3,D2
        ADD.W     D1,D2
        MOVE.W    $1A(A1,D2.W),D2
        ADD.W     $16(A1,D1.W),D2
        BPL.S     SONY_SETSPEED_OK
        MOVEQ     #0,D2
SONY_SETSPEED_OK:
        CMPI.W    #$018F,D2
        BLE.S     SONY_SETSPEED_OK_2
        MOVE.W    #$018F,D2
SONY_SETSPEED_OK_2:
        MOVE.W    ($0138).W,D0
        BPL.S     SONY_SETSPEED_CONT
        MOVE.W    $38(A1),D0
        BRA.S     SONY_SETSPEED_NO_2
SONY_SETSPEED_CONT:
        SUB.W     D2,D0
        BEQ.W     Sony_GetDrv1
        BPL.S     SONY_SETSPEED_CONT_2
        NEG.W     D0
SONY_SETSPEED_CONT_2:
        LSL.W     #5,D0
        CMP.W     $36(A1),D0
        BGT.S     SONY_SETSPEED_NO_2
        MOVE.W    $36(A1),D0
SONY_SETSPEED_NO_2:
        ADD.W     $14(A1),D0
        CMP.W     $38(A1),D0
        BLT.S     SONY_SETSPEED_NO_3
        MOVE.W    $38(A1),D0
SONY_SETSPEED_NO_3:
        MOVE.W    D0,$14(A1)
SONY_SETSPEED_CONT_3:
        MOVE.W    D2,($0138).W
        MOVEM.L   D3-D6/A2,-(SP)
        SUBI.W    #$018F,D2
        NEG.W     D2
        EXT.L     D2
        DIVU.W    #$000A,D2
        MOVEQ     #11,D0
SONY_SETSPEED_LFSR:
        MOVE.B    D0,D1
        MOVE.B    D0,D3
        LSR.B     #1,D0
        EOR.B     D0,D3
        LSR.B     #1,D3
        BCC.S     SONY_SETSPEED_SKIP
        BSET.B    #5,D0
SONY_SETSPEED_SKIP:
        DBF       D2,SONY_SETSPEED_LFSR
        SWAP      D2
        MOVE.B    SONY_SETSPEED_PATTERNS(PC,D2.W),D5
        ASL.W     #8,D5
        MOVE.B    SONY_SETSPEED_PATTERNS1(PC,D2.W),D5
        MOVEQ     #36,D3
        LEA       ($0007FD01).L,A0
        MOVEA.L   PWMBuf2,A2
SONY_SETSPEED_LOOP_2:
        MOVEQ     #9,D2
        MOVE.W    D5,D4
SONY_SETSPEED_LOOP_3:
        LSL.W     #1,D4
        BCC.S     SONY_SETSPEED_CONT_4
        MOVE.B    D0,D6
        BRA.S     SONY_SETSPEED_CONT_5
SONY_SETSPEED_CONT_4:
        MOVE.B    D1,D6
SONY_SETSPEED_CONT_5:
        MOVE.B    D6,(A0)
        MOVE.B    D6,(A2)
        ADDQ.W    #2,A0
        ADDQ.W    #2,A2
        DBF       D2,SONY_SETSPEED_LOOP_3
        DBF       D3,SONY_SETSPEED_LOOP_2
        MOVEM.L   (SP)+,D3-D6/A2
        BRA.W     Sony_GetDrv1
SONY_SETSPEED_PATTERNS:
        DC.B      $00
SONY_SETSPEED_PATTERNS1:
        DC.B      $20
        DC.W      $2124,$94AA,$B5B7,$7BFF,$4000
E_Sony_Seek:
        BCLR.B    #$0B,D6
        BSR.W     Sony_SetSpeed
        MOVE.L    ($0236).W,-(SP)
        RTS
Sony_Seek:
        MOVEA.L   (SP)+,A6
        BSR.W     Sony_GetDrv1
        MOVE.W    0(A1,D1.W),D7
        BPL.S     SEEK_2
        BSR.W     E_Sony_Recal
        MOVE.W    D0,D7
        BRA.S     SONY_SEEKEND
SEEK_2:
        CMP.W     D6,D7
        BEQ.S     SONY_SEEKEND_WAIT
SONY_SEEK_CONT:
        MOVEQ     #0,D0
        MOVEQ     #1,D1
        MOVE.W    D7,D2
        SUB.W     D6,D2
        BEQ.S     SONY_SEEKEND
        BMI.S     SONY_SEEK_CONT_2
        MOVEQ     #1,D0
        MOVEQ     #-1,D1
SONY_SEEK_CONT_2:
        ADD.W     D1,D7
        BSR.W     Sony_AdrAndStrb
        MOVE.W    D7,0(A1,D1.W)
        MOVEQ     #4,D0
        BSR.W     Sony_AdrAndSense
        BMI.S     SONY_SEEK_CONT_3
        MOVEQ     #-75,D7
        BRA.S     SONY_SEEKEND
SONY_SEEK_CONT_3:
        BSR.W     Sony_Pulse
        MOVE.W    $3C(A1),D0
        BSR.S     E_Sony_WakeUp
        BRA.S     SONY_SEEK_CONT
SONY_SEEKEND:
        BSR.W     Sony_GetDrv1
        MOVE.W    D7,0(A1,D1.W)
        MOVE.W    $34(A1),D0
        BSR.S     E_Sony_WakeUp
SONY_SEEKEND_WAIT:
        MOVE.W    $14(A1),D0
        BEQ.S     SONY_SEEKEND_RET
        BSR.S     E_Sony_WakeUp
SONY_SEEKEND_RET:
        MOVE.W    D7,D0
SONY_SEEK_RET:
        JMP       (A6)
SONY_WAITSECT:
        MOVE.W    $3E(A1),D0
E_Sony_WakeUp:
        MOVE.L    ($0246).W,-(SP)
        RTS
Sony_WakeUp:
        BSR.W     Sony_GetDrive
        MOVE.L    (SP)+,($0124).W
        ORI.W     #$0100,SR
        SUB.W     D0,$14(A1)
        BGT.S     SONY_WAKEUP_T2
        CLR.W     $14(A1)
SONY_WAKEUP_T2:
        MOVEQ     #78,D1
        MULU.W    D0,D1
        BCLR.B    #5,$1600(A2)
        LEA       SONY_WAKEUP_T2INT(PC),A0
        MOVE.L    A0,($01A6).W
        MOVE.B    D1,$1000(A2)
        ROR.W     #8,D1
        MOVE.B    D1,$1200(A2)
        MOVE.B    #$A0,$1C00(A2)
        SWAP      D1
        MOVE.W    D1,$CE(A1)
        MOVEQ     #0,D0
        MOVEM.L   D3-D7/A3-A6,$D0(A1)
        ANDI.W    #$F8FF,SR
        RTS
SONY_WAKEUP_T2INT:
        MOVE.B    $1200(A1),$1200(A1)
        BSR.W     Sony_GetDrive
        SUBQ.W    #1,$CE(A1)
        BMI.S     SONY_WAKEUP_GO
        RTS
SONY_WAKEUP_GO:
        MOVE.B    #$20,$1C00(A2)
        MOVEM.L   D4-D7/A4-A6,-(SP)
        MOVEM.L   $D0(A1),D3-D7/A3-A6
        PEA       SONY_WAKEUP_DONE(PC)
        BRA.W     SONY_DSKRTN
SONY_WAKEUP_DONE:
        MOVEM.L   (SP)+,D4-D7/A4-A6
        RTS
E_Sony_Recal:
        MOVE.L    ($023E).W,-(SP)
        RTS
Sony_Recal:
        MOVEA.L   (SP)+,A5
        BSR.W     Sony_GetDrive
        MOVEQ     #63,D1
        TST.B     $1A00(A0)
        MOVE.B    $1C00(A0),D0
        TST.B     $1800(A0)
        AND.B     D1,D0
        CMP.B     D1,D0
        BEQ.S     SONY_RECAL_STEPS
        MOVEQ     #2,D2
        SWAP      D2
SONY_RECAL_SETMODE:
        MOVEQ     #31,D1
SONY_RECAL_SETMODE_LOOP:
        MOVEQ     #-77,D0
        SUBQ.L    #1,D2
        BMI.S     SONY_RECAL_ERR_2
        TST.B     $1000(A0)
        TST.B     $1A00(A0)
        MOVE.B    $1C00(A0),D0
        BTST.B    #5,D0
        BNE.S     SONY_RECAL_SETMODE_LOOP
        AND.B     D1,D0
        CMP.B     D1,D0
        BEQ.S     SONY_RECAL_OK
        MOVE.B    D1,$1E00(A0)
        TST.B     $1C00(A0)
        BRA.S     SONY_RECAL_SETMODE_LOOP
SONY_RECAL_OK:
        TST.B     $1800(A0)
        BSR.S     Sony_RWPowerUp
SONY_RECAL_STEPS:
        MOVEQ     #80,D7
        NOP
SONY_RECAL_LOOP:
        MOVE.W    $3C(A1),D0
        BSR.W     E_Sony_WakeUp
        MOVEQ     #10,D0
        BSR.W     Sony_AdrAndSense
        BPL.S     SONY_RECAL_DONE
        MOVEQ     #1,D0
SONY_RECAL_STEP:
        BSR.W     Sony_AdrAndStrb
        MOVEQ     #4,D0
        BSR.W     Sony_AdrAndSense
        BPL.S     SONY_RECAL_ERR
        MOVEQ     #-76,D0
        SUBQ.W    #1,D7
        BEQ.S     SONY_RECAL_ERR_2
        BSR.W     Sony_Pulse
        BRA.S     SONY_RECAL_LOOP
SONY_RECAL_DONE:
        MOVEQ     #0,D0
        BRA.S     SONY_RECAL_ERR_2
SONY_RECAL_ERR:
        MOVEQ     #-75,D0
SONY_RECAL_ERR_2:
        MOVE.W    D0,0(A1,D1.W)
        JMP       (A5)
Sony_PowerDown:
        BSR.W     Sony_GetDrv1
        MOVE.W    D0,$1A(A1)
        BEQ.S     SONY_POWERDOWN_NOW
        RTS
SONY_POWERDOWN_NOW:
        MOVEQ     #9,D0
        BSR.W     Sony_AdrAndStrb
        TST.B     $1000(A0)
        RTS
Sony_FastPower:
        MOVEQ     #0,D0
        BRA.S     Sony_PowerUp
Sony_RWPowerUp:
        MOVE.W    $38(A1),D0
Sony_PowerUp:
        MOVE.W    D0,D2
        BSR.W     Sony_GetDrv1
        CLR.W     $1A(A1)
        BSR.S     Sony_DiskSelect
        MOVEQ     #8,D0
        BSR.W     Sony_AdrAndSense
        BPL.S     SONY_POWERUP_EXIT
        BSR.W     Sony_Pulse
        MOVE.W    D2,D0
        BNE.W     E_Sony_WakeUp
SONY_POWERUP_EXIT:
        RTS
Sony_DiskSelect:
        BSR.W     Sony_GetDrive
SONY_DISKSELECT_1:
        MOVE.W    #$1400,D0
        CMPI.W    #$004A,D1
        BEQ.S     SONY_DISKSELECT_SET
        MOVE.W    #$1600,D0
SONY_DISKSELECT_SET:
        TST.B     0(A0,D0.W)
        TST.B     $1200(A0)
        RTS
DT_Sony_SpeedCheckTbl:
        DC.W      $11E9,$1135,$138A,$12C6,$157F,$14A7,$17E2,$16F2
        DC.W      $1ADE,$19D0
E_Sony_MakeSpdTbl:
        MOVE.L    ($024E).W,-(SP)
        RTS
Sony_MakeSpdTbl:
        MOVEA.L   (SP)+,A4
        MOVE.W    #$0080,D2
        BSR.S     SONY_GETFREQ
        BMI.S     SONY_MAKESPDTBL_ERR
        MOVE.L    D4,D3
        MOVE.W    #$0100,D2
        BSR.S     SONY_GETFREQ
        BMI.S     SONY_MAKESPDTBL_ERR
        MOVE.L    D4,D5
        SUB.L     D3,D5
        LSL.L     #$1,D3
        MOVEQ     #4,D6
        LEA       DT_Sony_SpeedCheckTbl(PC),A5
        BSR.W     Sony_GetDrv1
        LEA       $1A(A1,D1.W),A3
SONY_MAKESPDTBL_LOOP:
        MOVEQ     #0,D2
        MOVE.W    (A5)+,D2
        MOVE.L    D2,D7
        ADD.W     (A5)+,D2
        LSR.W     #1,D2
SONY_MAKESPDTBL_CODE:
        ADD.L     D4,D2
        SUB.L     D3,D2
        BPL.S     SONY_MAKESPDTBL_SCALE
        MOVEQ     #0,D2
SONY_MAKESPDTBL_SCALE:
        LSL.L     #$7,D2
        BEQ.S     SONY_MAKESPDTBL_ROUND
        DIVU.W    D5,D2
SONY_MAKESPDTBL_ROUND:
        ADDQ.W    #1,D2
        CMPI.W    #$018F,D2
        BLE.S     SONY_MAKESPDTBL_OK
        MOVE.W    #$018F,D2
SONY_MAKESPDTBL_OK:
        MOVE.W    D2,(A3)+
        EXG       D7,D2
        NOT.W     D0
        BNE.S     SONY_MAKESPDTBL_CODE
        SUBQ.W    #4,A3
        SUB.W     (A3)+,D7
        MOVE.W    D7,(A3)+
        CLR.L     (A3)+
        DBF       D6,SONY_MAKESPDTBL_LOOP
SONY_MAKESPDTBL_ERR:
        TST.W     D0
        JMP       (A4)
SONY_GETFREQ:
        MOVEA.L   (SP)+,A3
        BSR.W     SONY_SETSPEED_CONT_3
        MOVE.W    $38(A1),D0
        BSR.W     E_Sony_WakeUp
SONY_GETFREQ1:
        MOVEQ     #0,D4
        MOVEQ     #3,D5
SONY_GETFREQ1_LOOP:
        BSR.S     E_Sony_FigTrkSpd
        BMI.S     SONY_GETFREQ1_EXIT
        ADD.L     D0,D4
        DBF       D5,SONY_GETFREQ1_LOOP
        LSR.L     #$3,D4
        MOVE.L    #$4000000,D0
        DIVU.W    D4,D0
        MOVE.W    D0,D4
        MOVEQ     #0,D0
SONY_GETFREQ1_EXIT:
        JMP       (A3)
E_Sony_FigTrkSpd:
        MOVE.L    ($0222).W,-(SP)
        RTS
Sony_FigTrkSpd:
        MOVE.W    SR,-(SP)
        MOVEM.L   D1-D7/A0-A6,-(SP)
        MOVEQ     #4,D0
        BSR.W     E_Sony_SetUpPoll
        MOVEQ     #14,D0
        BSR.W     Sony_AdrDisk
        LEA       ($00DFE1FF).L,A0
        TST.B     $1A00(A0)
        MOVEQ     #-1,D1
        MOVEQ     #5,D3
        MOVEA.L   VIA,A2
        LEA       $1A00(A2),A3
        LEA       $1C00(A0),A1
        BSR.S     SONY_STARTT2
        BSR.S     SONY_WAITTACH
        BEQ.S     SONY_FIGTRKSPD_CONT_2
SONY_FIGTRKSPD_EXIT:
        TST.B     $1800(A0)
        BSR.W     Sony_EmptyPD
        MOVEM.L   (SP)+,D1-D7/A0-A6
        MOVE.W    (SP)+,SR
        TST.L     D0
        RTS
SONY_STARTT2:
        MOVE.B    D1,$1000(A2)
        MOVE.B    D1,$1200(A2)
        RTS
SONY_FIGTRKSPD_CONT_2:
        BSR.S     SONY_STARTT2
        MOVEQ     #14,D2
SONY_FIGTRKSPD_LOOP:
        BSR.S     SONY_WAITTACH
        BNE.S     SONY_FIGTRKSPD_EXIT
        DBF       D2,SONY_FIGTRKSPD_LOOP
        MOVE.B    $1200(A2),D2
        MOVE.B    $1000(A2),D1
        CMP.B     $1200(A2),D2
        BEQ.S     SONY_FIGTRKSPD_OK
        MOVEQ     #0,D1
SONY_FIGTRKSPD_OK:
        BTST.L    D3,(A3)
        BNE.S     SONY_FIGTRKSPD_EXIT
        LSL.W     #8,D2
        OR.B      D1,D2
        NOT.W     D2
        MOVEQ     #0,D0
        MOVE.W    D2,D0
        BRA.S     SONY_FIGTRKSPD_EXIT
SONY_WAITTACH:
        MOVE.L    (SP)+,($0124).W
SONY_WAITTACH_LOW:
        TST.B     (A5)
        BMI.S     SONY_WAITTACH_LOW_2
        MOVE.B    (A6),-(SP)
SONY_WAITTACH_LOW_2:
        TST.B     (A1)
        BMI.S     SONY_WAITTACH_LOW_3
        TST.B     (A1)
        BPL.S     SONY_WAITTACH_HIGH
SONY_WAITTACH_LOW_3:
        BTST.L    D3,(A3)
        BEQ.S     SONY_WAITTACH_LOW
SONY_WAITTACH_TIMEOUT:
        MOVEQ     #-64,D0
SONY_DSKRTN:
        MOVE.L    ($0124).W,-(SP)
        TST.W     D0
        RTS
SONY_WAITTACH_HIGH:
        TST.B     (A5)
        BMI.S     SONY_WAITTACH_HIGH_2
        MOVE.B    (A6),-(SP)
SONY_WAITTACH_HIGH_2:
        BTST.L    D3,(A3)
        BNE.S     SONY_WAITTACH_TIMEOUT
        TST.B     (A1)
        BPL.S     SONY_WAITTACH_HIGH
        TST.B     (A1)
        BPL.S     SONY_WAITTACH_HIGH
        MOVEQ     #0,D0
        BRA.S     SONY_DSKRTN
Sony_DiskVBLTask:
        MOVE.W    SR,-(SP)
        ORI.W     #$0100,SR
        MOVEA.L   ($0134).W,A1
        MOVE.W    $40(A1),$A(A0)
        TST.B     $19(A1)
        BNE.S     SONY_DISKVBLTASK_EXIT
        TST.W     $1A(A1)
        BEQ.S     SONY_DISKVBLTASK_POLL
        SUBQ.W    #1,$1A(A1)
        BNE.S     SONY_DISKVBLTASK_EXIT
        MOVEQ     #9,D0
        BSR.W     Sony_AdrAndStrb
        TST.B     $1000(A0)
SONY_DISKVBLTASK_POLL:
        MOVEQ     #2,D3
        BSR.S     Sony_Check4Disk
        MOVEQ     #1,D3
        BSR.S     Sony_Check4Disk
SONY_DISKVBLTASK_EXIT:
        RTE
Sony_Check4Disk:
        MOVE.W    D3,$12(A1)
        BSR.W     Sony_GetDrive
        BSR.S     SONY_CKINSTALLED
        BMI.S     SONY_CKEXIT
        BSR.W     SONY_DISKSELECT_1
        TST.B     3(A1,D1.W)
        BGT.S     SONY_CKEXIT
        BEQ.S     SONY_CKDIP_SENSE
        ADDQ.B    #1,3(A1,D1.W)
        BMI.S     SONY_CKINVAL
SONY_CKDIP_SENSE:
        MOVEQ     #2,D0
        BSR.W     Sony_AdrAndSense
        BMI.S     SONY_CKINVAL
        ADDQ.B    #1,3(A1,D1.W)
        MOVEA.W   #7,A0
        MOVE.L    D3,D0
        _PostEvent
SONY_CKINVAL:
        ST.B      0(A1,D1.W)
SONY_CKEXIT:
        RTS
SONY_CKINSTALLED:
        MOVE.B    4(A1,D1.W),D2
        BNE.S     SONY_CKINSTALLED_SET
        BSR.W     SONY_DISKSELECT_1
        MOVEQ     #13,D0
        MOVEQ     #-1,D2
        BSR.W     Sony_AdrAndSense
        BMI.S     SONY_CKINSTALLED_NONE
        MOVEQ     #1,D2
        MOVEQ     #9,D0
        BSR.W     Sony_AdrAndSense
        SMI.B     5(A1,D1.W)
SONY_CKINSTALLED_SET:
        MOVEQ     #-64,D0
        MOVE.B    D2,4(A1,D1.W)
        RTS
SONY_CKINSTALLED_NONE:
        LEA       6(A1,D1.W),A0
        LEA       DrvQHdr,A1
        JSR       Dequeue(PC)
        BSR.W     Sony_GetDrv1
        BRA.S     SONY_CKINSTALLED_SET
DT_Sony_SectorAdrTbl:
        DC.W      $D5AA,$96DE,$AAFF
E_Sony_SetUpPoll:
        MOVE.L    ($023A).W,-(SP)
        RTS
Sony_SetUpPoll:
        LEA       ($009FFFFE).L,A6
        LEA       ($00EFFFFE).L,A5
        MOVE.L    SP,($013A).W
        ADD.L     D0,($013A).W
        ORI.W     #$0300,SR
        RTS
Sony_RdAddrSetup:
        MOVEQ     #8,D0
        BSR.S     E_Sony_SetUpPoll
        MOVEQ     #1,D0
        BTST.B    #3,$16(A1)
        BEQ.S     SONY_RDADDRSETUP_SIDE
        MOVEQ     #3,D0
SONY_RDADDRSETUP_SIDE:
        BSR.W     Sony_AdrDisk
E_Sony_RdAddr:
        LEA       DT_Sony_SectorAdrTbl(PC),A2
        MOVE.L    ($022A).W,-(SP)
        RTS
Sony_RdAddr:
        MOVEQ     #3,D3
        MOVEQ     #48,D2
        MOVEQ     #0,D5
        MOVEA.L   #$DFF9FF,A4
        MOVE.L    (SP)+,($0124).W
SONY_RDADDR_SKIP:
        TST.B     (A5)
        BMI.S     SONY_RDADDR_CONT
        MOVE.B    (A6),-(SP)
SONY_RDADDR_CONT:
        MOVE.B    (A4),D5
        DBF       D2,SONY_RDADDR_LOOP
        MOVEQ     #-66,D0
        BRA.W     SONY_RDADDR_ERR
SONY_RDADDR_LOOP:
        BPL.S     SONY_RDADDR_SKIP
        SUBQ.W    #1,D3
        BNE.S     SONY_RDADDR_SKIP
        MOVE.W    #$05DC,D0
        LEA       L_0022B6(PC),A3
SONY_RDADDR_CONT_3:
        MOVEA.L   A2,A0
        MOVEQ     #3,D1
SONY_RDADDR_NEXT:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_NEXT
        TST.B     (A5)
        BMI.S     SONY_RDADDR_SKIP_2
        MOVE.B    (A6),-(SP)
SONY_RDADDR_SKIP_2:
        DBF       D0,SONY_RDADDR_LOOP_2
        MOVEQ     #-67,D0
        BRA.S     SONY_RDADDR_ERR
SONY_RDADDR_LOOP_2:
        CMP.B     (A0)+,D5
        BNE.S     SONY_RDADDR_CONT_3
        SUBQ.W    #1,D1
        BNE.S     SONY_RDADDR_NEXT
SONY_RDADDR_CONT_4:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_CONT_4
        MOVE.B    0(A3,D5.W),D1
        MOVE.B    D1,D4
        ROR.W     #6,D1
SONY_RDADDR_CONT_5:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_CONT_5
        MOVE.B    0(A3,D5.W),D2
        EOR.B     D2,D4
SONY_RDADDR_CONT_6:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_CONT_6
        MOVE.B    0(A3,D5.W),D1
        EOR.B     D1,D4
        ROL.W     #6,D1
        TST.B     (A5)
        BMI.S     SONY_RDADDR_SKIP_3
        MOVE.B    (A6),-(SP)
SONY_RDADDR_SKIP_3:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_SKIP_3
        MOVE.B    0(A3,D5.W),D3
        EOR.B     D3,D4
SONY_RDADDR_CONT_7:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_CONT_7
        MOVE.B    0(A3,D5.W),D5
        EOR.B     D5,D4
        BNE.S     SONY_RDADDR_ERR_2
        MOVEQ     #1,D4
SONY_RDADDR_LOOP_3:
        MOVE.B    (A4),D5
        BPL.S     SONY_RDADDR_LOOP_3
        TST.B     (A5)
        BMI.S     SONY_RDADDR_SKIP_4
        MOVE.B    (A6),-(SP)
SONY_RDADDR_SKIP_4:
        CMP.B     (A0)+,D5
        BNE.S     SONY_RDADDR_ERR_3
        DBF       D4,SONY_RDADDR_LOOP_3
SONY_RDADDR_ERR:
        BRA.W     SONY_DSKRTN
SONY_RDADDR_ERR_2:
        MOVEQ     #-69,D0
        BRA.S     SONY_RDADDR_ERR
SONY_RDADDR_ERR_3:
        MOVEQ     #-70,D0
        BRA.S     SONY_RDADDR_ERR
SONY_DTAMKS:
        DC.W      $D5AA,$ADDE,$AAFF
E_Sony_RdData:
        LEA       SONY_DTAMKS(PC),A1
        MOVE.L    ($022E).W,-(SP)
        RTS
Sony_RdData:
        MOVE.L    (SP)+,($0124).W
        MOVEQ     #48,D2
        MOVEQ     #0,D3
        MOVEQ     #-64,D0
        MOVE.L    #$1FE000A,D4
        MOVEQ     #0,D5
        MOVEQ     #0,D6
        MOVEQ     #0,D7
SONY_RDDATA_CONT:
        MOVEA.L   A1,A2
        MOVEQ     #3,D1
SONY_RDDATA_LOOP:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_LOOP
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP:
        DBF       D2,SONY_RDDATA_LOOP_2
        MOVEQ     #-71,D0
        BRA.S     SONY_RDADDR_ERR
SONY_RDDATA_LOOP_2:
        CMP.B     (A2)+,D3
        BNE.S     SONY_RDDATA_CONT
        SUBQ.W    #1,D1
        BNE.S     SONY_RDDATA_LOOP
SONY_RDDATA_CONT_2:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_2
        LEA       ($02FB).W,A1
        MOVE.B    0(A3,D3.W),(A1)+
SONY_RDDATA_CONT_3:
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_2
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_2:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_3
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_4:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_4
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2
        MOVE.B    D2,(A1)+
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_5:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_5
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2
        MOVE.B    D2,(A1)+
        ADDX.B    D2,D6
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_3
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_3:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_SKIP_3
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1
        MOVE.B    D1,(A1)+
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BPL.S     SONY_RDDATA_CONT_3
        SWAP      D4
        TST.B     DskVerify
        BEQ.S     SONY_RDDATA_SKIP_4
        BRA.S     SONY_RDDATA_SKIP_6
SONY_RDDATA_LOOP_3:
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_4
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_4:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_LOOP_3
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_6:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_6
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2
        MOVE.B    D2,(A0)+
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_7:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_7
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2
        MOVE.B    D2,(A0)+
        ADDX.B    D2,D6
        TST.W     D4
        BEQ.S     SONY_RDDATA_DONE
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_5
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_5:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_SKIP_5
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1
        MOVE.B    D1,(A0)+
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BRA.S     SONY_RDDATA_LOOP_3
SONY_RDDATA_LOOP_4:
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_6
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_6:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_LOOP_4
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_8:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_8
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2
        CMP.B     (A0)+,D2
        BNE.S     SONY_RDDATA_ERR
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_9:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_9
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2
        CMP.B     (A0)+,D2
        BNE.S     SONY_RDDATA_ERR_3
        ADDX.B    D2,D6
        TST.W     D4
        BEQ.S     SONY_RDDATA_DONE
        ROL.B     #2,D1
        AND.B     D0,D1
L_0022B6:
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_7
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_7:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_SKIP_7
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1
        CMP.B     (A0)+,D1
SONY_RDDATA_ERR:
        BNE.S     SONY_RDDATA_ERR_3
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BRA.S     SONY_RDDATA_LOOP_4
SONY_RDDATA_DONE:
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_8
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_8:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_SKIP_8
        MOVE.B    0(A3,D3.W),D1
        BMI.S     SONY_RDDATA_ERR_2
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_10:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_10
        MOVE.B    0(A3,D3.W),D3
        BMI.S     SONY_RDDATA_ERR_2
        OR.B      D3,D2
        CMP.B     D2,D5
        BNE.S     SONY_RDDATA_ERR_2
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
SONY_RDDATA_CONT_11:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_11
        MOVE.B    0(A3,D3.W),D3
        BMI.S     SONY_RDDATA_ERR_2
        OR.B      D3,D2
        CMP.B     D2,D6
        BNE.S     SONY_RDDATA_ERR_2
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_9
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_9:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_SKIP_9
        MOVE.B    0(A3,D3.W),D3
        BMI.S     SONY_RDDATA_ERR_2
        OR.B      D3,D1
        CMP.B     D1,D7
        BEQ.S     SONY_RDDATA_CONT_12
SONY_RDDATA_ERR_2:
        MOVEQ     #-72,D0
        BRA.S     SONY_RDDATA_CONT_13
SONY_RDDATA_ERR_3:
        MOVEQ     #-68,D0
        BRA.S     SONY_RDDATA_CONT_13
SONY_RDDATA_CONT_12:
        MOVEQ     #1,D4
SONY_RDDATA_LOOP_5:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_LOOP_5
        TST.B     (A5)
        BMI.S     SONY_RDDATA_SKIP_10
        MOVE.B    (A6),-(SP)
SONY_RDDATA_SKIP_10:
        CMP.B     (A2)+,D3
        BNE.S     SONY_RDDATA_ERR_4
        DBF       D4,SONY_RDDATA_LOOP_5
        MOVEQ     #0,D0
SONY_RDDATA_CONT_13:
        BRA.W     SONY_DSKRTN
SONY_RDDATA_ERR_4:
        MOVEQ     #-73,D0
        BRA.S     SONY_RDDATA_CONT_13
SONY_DENIBLTBL:
        DC.W      $0001,$FFFF,$0203,$FF04,$0506,$FFFF,$FFFF,$FFFF
        DC.W      $0708,$FFFF,$FF09,$0A0B,$0C0D,$FFFF,$0E0F,$1011
        DC.W      $1213,$FF14,$1516,$1718,$191A,$FFFF,$FFFF,$FFFF
        DC.W      $FFFF,$FFFF,$FF1B,$FF1C,$1D1E,$FFFF,$FF1F,$FFFF
        DC.W      $2021,$FF22
        DC.B      '#$%&''('
        DC.W      $FFFF,$FFFF,$FF29,$2A2B,$FF2C
        DC.B      '-./012'
        DC.W      $FFFF
        DC.B      '345678'
        DC.W      $FF39,$3A3B
        DC.B      '<=>?'
SONY_WRDATAMKS:
        DC.W      $FF3F,$CFF3,$FCFF,$D5AA
E_Sony_WrData:
        LEA       SONY_WRDATAMKS(PC),A2
        MOVE.L    ($0232).W,-(SP)
        RTS
Sony_WrData:
        MOVE.L    (SP)+,($0124).W
        LEA       ($02FB).W,A1
        MOVE.L    #$2010009,D4
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEA.L   #$DFFBFF,A3
        TST.B     (A3)
        MOVEQ     #6,D0
        MOVEQ     #0,D5
        MOVE.B    (A2)+,($00DFFFFF).L
        MOVEQ     #0,D6
        MOVEQ     #0,D7
SONY_WRDATA_LOOP:
        MOVE.B    (A2)+,D1
SONY_WRDATA_NO:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO
        MOVE.B    D1,(A3)
        TST.B     (A5)
        BMI.S     SONY_WRDATA_SKIP
        MOVE.B    (A6),-(SP)
SONY_WRDATA_SKIP:
        SUBQ.W    #1,D0
        BNE.S     SONY_WRDATA_LOOP
        MOVE.B    (A2)+,D1
        LEA       DT_Sony_NiblTbl(PC),A2
SONY_WRDATA_NO_2:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_2
        MOVE.B    D1,(A3)
        MOVEQ     #11,D1
        MOVE.B    (A1)+,D2
        BRA.S     SONY_WRDATA_LOOP_2
SONY_WRDATA_CONT:
        MOVEA.L   A0,A1
SONY_WRDATA_NEXT:
        ADDX.B    D2,D7
        EOR.B     D6,D2
        MOVE.B    D2,D3
        LSR.W     #6,D3
SONY_WRDATA_NO_3:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_3
        MOVE.B    0(A2,D3.W),(A3)
        SUBQ.W    #3,D4
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        ANDI.B    #$3F,D0
SONY_WRDATA_NO_4:
        TST.B     (A5)
        BMI.S     SONY_WRDATA_SKIP_2
        MOVE.B    (A6),-(SP)
SONY_WRDATA_SKIP_2:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_4
        MOVE.B    0(A2,D0.W),(A3)
SONY_WRDATA_LOOP_2:
        MOVE.B    (A1)+,D0
        ADDX.B    D0,D5
        EOR.B     D7,D0
        MOVE.B    D0,D3
        ROL.W     #2,D3
        ANDI.B    #$3F,D1
SONY_WRDATA_NO_5:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_5
        MOVE.B    0(A2,D1.W),(A3)
        MOVE.B    (A1)+,D1
        ADDX.B    D1,D6
        EOR.B     D5,D1
        MOVE.B    D1,D3
        ROL.W     #2,D3
        ANDI.B    #$3F,D2
        TST.B     (A5)
        BMI.S     SONY_WRDATA_SKIP_3
        MOVE.B    (A6),-(SP)
SONY_WRDATA_SKIP_3:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_SKIP_3
        MOVE.B    0(A2,D2.W),(A3)
        MOVE.B    (A1)+,D2
        TST.W     D4
        BNE.S     SONY_WRDATA_NEXT
        SWAP      D4
        BNE.S     SONY_WRDATA_CONT
        CLR.B     D3
        LSR.W     #6,D3
SONY_WRDATA_NO_6:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_6
        MOVE.B    0(A2,D3.W),(A3)
        MOVE.B    D5,D3
        ROL.W     #2,D3
        MOVE.B    D6,D3
        ROL.W     #2,D3
        ANDI.B    #$3F,D0
SONY_WRDATA_NO_7:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_7
        MOVE.B    0(A2,D0.W),(A3)
        ANDI.B    #$3F,D1
        TST.B     (A5)
        BMI.S     SONY_WRDATA_SKIP_4
        MOVE.B    (A6),-(SP)
SONY_WRDATA_SKIP_4:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_SKIP_4
        MOVE.B    0(A2,D1.W),(A3)
        MOVE.B    D7,D3
        LSR.W     #6,D3
SONY_WRDATA_NO_8:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_8
        MOVE.B    0(A2,D3.W),(A3)
        ANDI.B    #$3F,D5
SONY_WRDATA_NO_9:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_9
        MOVE.B    0(A2,D5.W),(A3)
        ANDI.B    #$3F,D6
        TST.B     (A5)
        BMI.S     SONY_WRDATA_SKIP_5
        MOVE.B    (A6),-(SP)
SONY_WRDATA_SKIP_5:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_SKIP_5
        MOVE.B    0(A2,D6.W),(A3)
        ANDI.B    #$3F,D7
SONY_WRDATA_NO_10:
        TST.B     (A4)
        BPL.S     SONY_WRDATA_NO_10
        MOVE.B    0(A2,D7.W),(A3)
        LEA       SONY_SLIPMKS(PC),A2
        MOVEQ     #3,D2
SONY_WRDATA_LOOP_3:
        MOVE.B    (A4),D1
        BPL.S     SONY_WRDATA_LOOP_3
        MOVE.B    (A2)+,(A3)
        TST.B     (A5)
        BMI.S     SONY_WRDATA_SKIP_6
        MOVE.B    (A6),-(SP)
SONY_WRDATA_SKIP_6:
        DBF       D2,SONY_WRDATA_LOOP_3
        MOVEQ     #0,D0
        BTST.B    #6,D1
        BNE.S     SONY_WRDATA_OK
        MOVEQ     #-74,D0
SONY_WRDATA_OK:
        TST.B     ($00DFFDFF).L
        BRA.W     SONY_DSKRTN
SONY_SLIPMKS:
        DC.W      $DEAA,$FFFF
DT_Sony_NiblTbl:
        DC.W      $9697,$9A9B,$9D9E,$9FA6,$A7AB,$ACAD,$AEAF,$B2B3
        DC.W      $B4B5,$B6B7,$B9BA,$BBBC,$BDBE,$BFCB,$CDCE,$CFD3
        DC.W      $D6D7,$D9DA,$DBDC,$DDDE,$DFE5,$E6E7,$E9EA,$EBEC
        DC.W      $EDEE,$EFF2,$F3F4,$F5F6,$F7F9,$FAFB,$FCFD,$FEFF
