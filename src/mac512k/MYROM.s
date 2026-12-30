; MYROM.s
; ROM header, reset entry, and hardware init (VIA, SCC, IWM, screen)
; $000000-$00059A

VECTORS_CONT:
        DC.W      $28BA,$4E50,$0040,$002A,$0069
        BRA.W     COLD_START
        BRA.W     BOOT_READ_SETUP_RETRY
        BRA.W     READ_PHASE_LINES
TEST_MODE_ENTRY:
        MOVE.B    D0,(A0)
MEMTEST_LOOP:
        LEA       MEMTEST_LOOP_RET(PC),A6
        BRA.W     ADDRLINE_TEST
MEMTEST_LOOP_RET:
        BNE.W     CritErr
        SUBQ.L    #1,SP
        MOVE.L    SP,D0
        BNE.S     MEMTEST_LOOP
        MOVEM.L   ($00F80000).L,D0/A0
        CMPI.W    #$AA55,D0
        BNE.S     COLD_START
        JMP       (A0)
READ_PHASE_LINES:
        MOVEM.W   ($00F00000).L,D0-D2
        JMP       (A5)
COLD_START:
        MOVE.W    #$2700,SR
        LEA       PHASE_TIMING_INIT(PC),A5
        BRA.S     READ_PHASE_LINES
PHASE_TIMING_INIT:
        MOVEQ     #1,D7
        LEA       ($009FFFF8).L,A6
        MOVE.B    D7,(A6)
        AND.W     D7,D0
        AND.W     D7,D1
        AND.W     D7,D2
        ADD.W     D2,D0
        ADD.W     D1,D0
        SUBQ.W    #1,D0
        BLE.S     SCREEN_BUF_INIT
        TST.W     (A6)
SCREEN_BUF_INIT:
        MOVEA.L   #$600000,A3
        MOVEA.L   #$67A700,A2
        LEA       VIA_INIT(PC),A6
        BRA.W     EraseScrnBuff
VIA_INIT:
        MOVEA.L   #$EFE1FE,A5
        MOVE.B    #$7B,$1E00(A5)
        MOVE.B    #$7F,$600(A5)
        MOVE.B    #7,(A5)
        MOVE.B    #$87,$400(A5)
        MOVE.B    #$82,$1C00(A5)
        CLR.B     $1800(A5)
        MOVEQ     #40,D3
        LEA       IWM_INIT(PC),A6
        BRA.W     BootBeep
IWM_INIT:
        MOVEA.L   #$DFE1FF,A0
        MOVEQ     #31,D0
IWM_INIT_LOOP:
        TST.B     $1000(A0)
        TST.B     $1A00(A0)
        MOVE.B    $1C00(A0),D2
        BTST.B    #5,D2
        BNE.S     IWM_INIT_LOOP
        AND.B     D0,D2
        CMP.B     D0,D2
        BEQ.S     IWM_INIT_DONE
        MOVE.B    D0,$1E00(A0)
        TST.B     $1C00(A0)
        BRA.S     IWM_INIT_LOOP
IWM_INIT_DONE:
        TST.B     $1800(A0)
        SUBA.L    A4,A4
        ADDQ.W    #1,A4
        LEA       BOOT_MEMTEST_PHASE1_RET(PC),A6
        BRA.W     ChecksumRomAndTestMemory
BOOT_MEMTEST_PHASE1_RET:
        BNE.S     CritErr
        LEA       BOOT_MEMTEST_PHASE2_RET(PC),A6
        BRA.W     ADDRLINE_TEST
BOOT_MEMTEST_PHASE2_RET:
        BEQ.W     RAM_FILL_INIT
CritErr:
        MOVEM.L   D0-D7/A0-A7,($0067FC80).L
        TST.B     ($00DFF1FF).L
        LEA       ($0007A700).L,A2
        ADDA.L    A3,A2
        LEA       SADMAC_SCRN_READY(PC),A6
        BRA.W     EraseScrnBuff
SADMAC_SCRN_READY:
        MOVE.W    A4,D0
        LEA       SADMAC_DRAW_CODE(PC),A5
        BRA.W     ShowSadMac
SADMAC_DRAW_CODE:
        SWAP      D0
        MOVE.W    D1,D0
        LSL.L     #$8,D0
        MOVEA.L   #$7D3DD,A2
        ADDA.L    A3,A2
        MOVEQ     #5,D4
HEX_DIGIT_LOOP:
        ROL.L     #$4,D0
        MOVE.W    D0,D5
        ANDI.W    #$000F,D5
        MULU.W    #3,D5
        LEA       DT_HEX_FONT(PC,D5.W),A1
        MOVEQ     #-61,D1
        MOVEQ     #2,D3
GLYPH_DRAW_LOOP:
        MOVE.B    (A1),D5
        LSR.W     #2,D5
        OR.W      D1,D5
        MOVE.B    D5,(A2)
        ADDA.W    #$0040,A2
        MOVE.B    (A1)+,D5
        LSL.W     #2,D5
        OR.W      D1,D5
        MOVE.B    D5,(A2)
        ADDA.W    #$0040,A2
        DBF       D3,GLYPH_DRAW_LOOP
        SUBA.W    #$017F,A2
        DBF       D4,HEX_DIGIT_LOOP
        ADDA.W    #$01FC,A2
        MOVE.W    #$2700,SR
DEAD_MAC_BLINK:
        ADDQ.L    #1,D0
        SWAP      D0
        MOVE.B    D0,(A2)
        MOVE.B    (A2),1(A2)
        SWAP      D0
        BRA.S     DEAD_MAC_BLINK
DT_HEX_FONT:
        DC.W      $9642,$69B3,$BBB1,$96ED,$B00E,$9E69,$6660,$EE07
        DC.W      $1E69,$8716,$690E,$DDBB,$9696,$6996,$68E1,$9660
        DC.W      $6616,$1661,$8777,$7816,$6661,$0717,$7007,$1777
GenExcps:
        BSR.S     ToDeepShit
EXCPT_ADDR_ERR:
        BSR.S     ToDeepShit
EXCPT_ILLEGAL_INST:
        BSR.S     ToDeepShit
EXCPT_ZERO_DIVIDE:
        BSR.S     ToDeepShit
EXCPT_CHK:
        BSR.S     ToDeepShit
EXCPT_TRAPV:
        BSR.S     ToDeepShit
EXCPT_PRIVILEGE:
        BSR.S     ToDeepShit
EXCPT_TRACE:
        BSR.S     ToDeepShit
EXCPT_LINE_1010:
        BSR.S     ToDeepShit
EXCPT_LINE_1111:
        BSR.S     ToDeepShit
EXCPT_UNASSIGNED:
        BSR.S     ToDeepShit
IRQexception:
        ADDQ.W    #2,SP
        BSR.S     ToDeepShit
EraseScrnBuff:
        MOVEQ     #-1,D3
        MOVE.W    #$157F,D2
ERASE_SCRN_LOOP:
        MOVE.L    D3,(A2)+
        DBF       D2,ERASE_SCRN_LOOP
        JMP       (A6)
ToDeepShit:
        MOVEM.L   D0-D7/A0-A7,($0007FC80).L
        TST.B     ($00DFF1FF).L
        LEA       GenExcps(PC),A0
        MOVE.L    (SP)+,D0
        SUB.L     A0,D0
        LSR.W     #1,D0
        BRA.W     SysErr2
BootBeep:
        MOVEA.L   #$EFE1FE,A5
        BCLR.B    #7,(A5)
        LEA       ($0007FD00).L,A0
        ADDA.L    A3,A0
        MOVEA.L   A0,A4
        MOVEQ     #4,D0
BEEP_FILL_REPEAT:
        MOVE.L    #$FA40C006,D1
BEEP_FILL_CYCLE:
        MOVEQ     #19,D2
BEEP_WRITE_SAMPLE:
        MOVE.B    D1,(A0)
        ADDQ.W    #2,A0
        SUBQ.W    #1,D2
        BNE.S     BEEP_WRITE_SAMPLE
        LSR.L     #$8,D1
        BNE.S     BEEP_FILL_CYCLE
        DBF       D0,BEEP_FILL_REPEAT
BEEP_SMOOTH_FILTER:
        MOVEA.L   A4,A0
        LEA       $92(A0),A1
        MOVEQ     #73,D0
BEEP_FIR_LOOP:
        MOVE.B    (A1),D2
        ADDQ.W    #4,A1
        MOVE.B    (A1),D1
        ADD.W     D1,D2
        SUBQ.W    #2,A1
        MOVE.B    (A1),D1
        ADD.W     D1,D2
        ADD.W     D1,D2
        ADDQ.W    #3,D2
        ASR.W     #2,D2
        MOVE.B    D2,(A0)
        ADDQ.W    #2,A0
        DBF       D0,BEEP_FIR_LOOP
        MOVE.W    #$0127,D0
BEEP_EXTEND_LOOP:
        MOVE.B    -$4A(A0),(A0)
        ADDQ.W    #2,A0
        DBF       D0,BEEP_EXTEND_LOOP
        MOVE.W    #$157C,D0
BEEP_POLL_T1_LOOP:
        BTST.B    #1,$1A00(A5)
        DBNE      D0,BEEP_POLL_T1_LOOP
        MOVE.B    #2,$1A00(A5)
        DBF       D3,BEEP_SMOOTH_FILTER
        BSET.B    #7,(A5)
        JMP       (A6)
RAM_FILL_INIT:
        MOVEA.L   A3,A0
        MOVEQ     #-1,D1
        MOVEQ     #2,D0
        SWAP      D0
RAM_FILL_LOOP:
        MOVE.L    D1,(A0)+
        SUBQ.L    #1,D0
        BNE.S     RAM_FILL_LOOP
        MOVEA.L   A3,A0
        ADDQ.L    #8,A0
        LEA       GenExcps(PC),A1
        MOVEQ     #9,D0
VECLOOP_UNIQUE:
        MOVE.L    A1,(A0)+
        ADDQ.L    #2,A1
        DBF       D0,VECLOOP_UNIQUE
        MOVEQ     #12,D0
VECLOOP_UNASSIGNED:
        MOVE.L    A1,(A0)+
        DBF       D0,VECLOOP_UNASSIGNED
        LEA       IRQexception(PC),A2
        MOVEQ     #6,D0
VECLOOP_IRQ:
        MOVE.L    A2,(A0)+
        DBF       D0,VECLOOP_IRQ
        MOVEQ     #31,D0
VECLOOP_TRAP:
        MOVE.L    A1,(A0)+
        DBF       D0,VECLOOP_TRAP
        MOVE.B    #$68,($00EFFFFE).L
        MOVEA.L   #$FC00,SP
        SUBA.L    A3,A3
        CLR.L     DSAlertTab
        MOVE.L    #$10001,OneOne
        MOVEQ     #-1,D0
        MOVE.L    D0,MinusOne
        MOVE.L    #$400000,ROMBase
        CLR.L     ($013E).W
        MOVE.L    #$7FD01,PWMBuf2
        LEA       ($0007FFFC).L,A0
        LEA       ($0001FFFC).L,A1
        CLR.L     (A0)+
        TST.L     (A1)+
        BNE.S     INIT_MEMORY_MAP
        MOVEA.L   A1,A0
INIT_MEMORY_MAP:
        MOVE.L    A0,MemTop
        SUBA.W    #$0300,A0
        MOVE.L    A0,SoundBase
        SUBA.W    #$5600,A0
        MOVE.L    A0,BufPtr
        CLR.L     StkLowPt
        MOVE.L    #$EFE1FE,VIA
        MOVE.L    #$DFE1FF,IWM
        LEA       INSTDISP_TAIL_PADDING(PC),A0
        LEA       JFetch,A1
        MOVEQ     #2,D1
        BSR.W     JmpTblInit
        CLR.L     DskVerify
        CLR.W     SysEvtMask
        CLR.L     JKybdTask
        LEA       VBLQueue,A1
        JSR       InitQueuePrim(PC)
        CLR.L     Ticks
        CLR.L     MBTicks
        MOVE.B    ($00EFE1FE).L,D0
        ASL.B     #4,D0
        MOVE.B    D0,MBState
        LEA       ($0800).W,A0
        LEA       WWExist,A1
CLEAR_QD_GLOBALS:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BLT.S     CLEAR_QD_GLOBALS
        MOVE.L    BufPtr,ScrnBase
        MOVE.L    #$F000F,D0
        LEA       MTemp,A0
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    #$10002,(A0)+
        MOVE.L    #$15401FE,(A0)
        LEA       CrsrVBLTask(PC),A0
        MOVE.L    A0,-(A1)
        MOVE.W    #6,-(A1)
        LEA       DT_mCRSRCore(PC),A0
        LEA       ($0800).W,A1
        MOVEQ     #7,D1
        BSR.W     JmpTblInit
        MOVEQ     #-1,D0
        MOVE.W    D0,CrsrNew
        MOVE.L    D0,MouseMask
        LEA       Lvl1DT,A0
        LEA       ONESEC_DONE(PC),A1
        MOVEA.L   A0,A2
        MOVEQ     #15,D0
FILL_LVL1DT_LOOP:
        MOVE.L    A1,(A0)+
        DBF       D0,FILL_LVL1DT_LOOP
        LEA       OneSecInt_VIA(PC),A0
        MOVE.L    A0,(A2)+
        LEA       VBLInt_VIA(PC),A0
        MOVE.L    A0,(A2)
        LEA       ($0064).W,A2
        LEA       Lvl1Int_VIA(PC),A0
        MOVE.L    A0,(A2)+
        LEA       Lvl2Int_SCC(PC),A0
        MOVE.L    A0,(A2)+
        LEA       Spurious_IntVIAandSCC(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtStsDT,A2
        MOVE.L    A1,(A2)+
        LEA       SCCInt_BChng_MouseV(PC),A0
        MOVE.L    A0,(A2)+
        MOVE.L    A1,(A2)+
        LEA       SCCInt_AChng_MouseH(PC),A0
        MOVE.L    A0,(A2)
        LEA       ($01B6).W,A2
        LEA       ExtBInt_StatusChngSCC(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtAInt_StatusChngSCC(PC),A0
        MOVE.L    A0,$10(A2)
        JSR       InitUtil(PC)
        BTST.B    #3,PCDeskPat
        SNE.B     ($08D3).W
        LEA       mnStackSize,A1
        LEA       Unimplemented(PC),A0
        SUBA.L    ROMBase,A0
        MOVE.L    A0,D0
        LSR.W     #1,D0
        MOVEA.L   A1,A0
        MOVE.W    #$01FF,D1
DISPATCH_FILL_LOOP:
        MOVE.W    D0,(A0)+
        DBF       D1,DISPATCH_FILL_LOOP
        LEA       DispatchOverrideTable(PC),A0
        MOVEQ     #0,D2
DISPATCH_READ_BYTE:
        MOVE.B    (A0)+,D0
        BMI.S     DISPATCH_ADJUST
        ASL.W     #8,D0
        MOVE.B    (A0)+,D0
DISPATCH_STORE:
        MOVE.W    D0,D2
        BEQ.S     DISPATCH_DONE
        MOVE.W    D0,(A1)
DISPATCH_ADVANCE:
        ADDQ.W    #2,A1
        BRA.S     DISPATCH_READ_BYTE
DISPATCH_ADJUST:
        ANDI.W    #$007F,D0
        BEQ.S     DISPATCH_ADVANCE
        ADD.W     D2,D0
        BRA.S     DISPATCH_STORE
DISPATCH_DONE:
        LEA       EMT1010_TrapDispatch(PC),A0
        MOVE.L    A0,($0028).W
        JSR       InitMemMgr(PC)
        BSR.W     InitSCC
        JSR       InitKeyboard(PC)
        BSR.W     InitIOMgr
        MOVE.W    #$2000,SR
        LEA       $190(SP),A5
        PEA       -4(A5)
        _InitGraf
        PEA       ($0000FE00).L
        _OpenPort
        MOVEA.L   (A5),A2
        PEA       -$6C(A2)
        _SetCursor
        PEA       -$74(A2)
        MOVE.L    (SP),-(SP)
        _PaintRect
        MOVE.L    #$100010,-(SP)
        PEA       -$18(A2)
        _FillRoundRect
        _HideCursor
        SUBA.L    A3,A3
        LEA       SHOW_QMARK(PC),A5
        BRA.W     ShowHappyMac
SHOW_QMARK:
        _ShowCursor
        LEA       DT_mQMark(PC),A0
        MOVE.L    A0,D7
        MOVEQ     #1,D6
        BTST.B    #4,PCDeskPat
        BEQ.S     SHOW_QMARK_OK
        ADDQ.W    #1,D6
SHOW_QMARK_OK:
        MOVEQ     #3,D3
        MOVEQ     #0,D4
        TST.B     MBState
        BPL.S     BOOT_READ_SETUP_RETRY
BOOT_READ_SETUP:
        MOVEA.L   SP,A0
        MOVE.W    #$FFFB,$18(A0)
        MOVE.W    #1,$2C(A0)
        CLR.L     $2E(A0)
        MOVEA.L   #$10000,A1
        MOVE.L    A1,$20(A0)
        MOVE.L    #$400,$24(A0)
        MOVE.W    D6,$16(A0)
        MOVE.W    D6,BootDrive
        _Read
        BEQ.W     BOOT_READ_OK
        CMPI.W    #$FFBF,D0
        BEQ.S     BOOT_RETRY
        CMPI.W    #$FFC0,D0
        BNE.S     BOOT_READ_SETUP_RETRY
        EOR.W     D3,D6
        MOVEQ     #0,D3
        BRA.S     BOOT_RETRY
BOOT_READ_SETUP_RETRY:
        MOVEA.L   SP,A0
        MOVE.W    #$FFFB,$18(A0)
        MOVE.W    #7,$1A(A0)
        MOVE.W    D6,$16(A0)
        _Control
        LEA       DT_mXMark(PC),A0
        MOVE.L    A0,D7
        MOVEQ     #8,D5
BOOT_RETRY:
        MOVEM.L   D3-D7,-(SP)
        LSR.W     #1,D4
        BCC.S     BOOT_DRAW_ICON
        MOVEQ     #0,D7
BOOT_DRAW_ICON:
        BSR.S     PlotDisk
        MOVEM.L   (SP)+,D3-D7
        MOVEQ     #4,D0
        SWAP      D0
ANIM_DELAY_LOOP:
        SUBQ.L    #1,D0
        BNE.S     ANIM_DELAY_LOOP
        ADDQ.W    #1,D4
        SUBQ.W    #1,D5
        BNE.S     NEXT_BOOT_ATTEMPT
        LEA       DT_mQMark(PC),A0
        MOVE.L    A0,D7
NEXT_BOOT_ATTEMPT:
        EOR.W     D3,D6
        BRA.W     BOOT_READ_SETUP
BOOT_READ_OK:
        CMPI.W    #$4C4B,(A1)+
        BNE.S     BOOT_READ_SETUP_RETRY
        MOVE.L    A1,-(SP)
        _HideCursor
        LEA       BOOT_READ_DONE(PC),A5
        BRA.W     ShowHappyMac
BOOT_READ_DONE:
        RTS
PlotDisk:
        _HideCursor
        MOVE.L    Ticks,D0
PLOTDISK_VBL_WAIT:
        CMP.L     Ticks,D0
        BEQ.S     PLOTDISK_VBL_WAIT
        LEA       ICON_DISK(PC),A4
        MOVEA.L   #$7CB5E,A2
        LEA       DEVICE_LOOP_RETURN(PC),A6
        BRA.W     PUTICON_REBASE
DEVICE_LOOP_RETURN:
        TST.W     D7
        BEQ.S     ICON_DRAW_DONE
        MOVEA.L   #$7CF1F,A2
        MOVEA.L   D7,A4
        ADDA.L    A3,A2
        MOVEQ     #14,D2
        LEA       ICON_DRAW_DONE(PC),A6
        BRA.W     PUTSYMBOL_LOOP
ICON_DRAW_DONE:
        _ShowCursor
        RTS
Unimplemented:
        MOVEQ     #12,D0
        BRA.W     SysError
