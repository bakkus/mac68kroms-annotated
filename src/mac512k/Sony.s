; Sony.s
; Sony 400K floppy driver
; $001690-$002552
;
; The 400K disk driver. GCR through the IWM, 80 tracks. A second side is used only
; when the drive's sides byte is set. There is no format control code in this ROM:
; control accepts 1 (stop), 7 (eject) and 8 (the tag buffer at $F4). Prime reads
; and writes. The sector address and the data are separate routines, and the speed
; of each zone is measured into a table.
;
; SonyVars is 250 bytes. The DCE pointer is first, then diskQVE, the drive number,
; the timers, and the current transfer. Drive 1's variables start at 74 and drive
; 2's at $8C. Each drive keeps its track, write-protect, disk-in-place, installed
; flag, sides and its speed table. Offsets that are not in the include file stay
; numeric: $F4 and $F8 are the tag pointer and the tag offset, $D0 is the saved
; registers, $CE is the timer-2 period count, and the word at drive+$16 is the
; speed adjustment.
;
; A0 starts as the parameter block. AdrDisk points it at the IWM, and SetSpeed
; then uses it for the odd bytes of the sound buffer. A1 is SonyVars. A2 is the
; VIA, except while the DCE or a speed-table entry is in it.
; The read loop uses A4 as q6L, A5 as VIA port A and A6 as SCC channel A data, so
; a serial byte can be stacked while the disk is busy.
;
; Doc:   Inside Macintosh Vol II, the Disk Driver
;        Guide to the Macintosh Family Hardware, the IWM
; Apple: Drivers/Sony.a. The later driver adds the 800K commands and the track cache

DRVR_Sony:
        DC.W      $4F00,$0000,$0000,$0000,$0050,$018C,$00DA,$0144
        DC.W      $00B4
        DC.B      5,'.Sony'
; Offsets from this table to the twelve routines installed at jFigTrkSpd.
INITDSKTBL:
        DC.W      $0870,$017A,$0A0C,$0AC8,$0D20,$05EC,$09D4,$06DC
        DC.W      $00C8,$065A,$02B4,$07DA
; Retry counts, then headSettle, spdChgTime, pwrOnTime, pwrOffTime, seekTime,
; sectTime, dskVBLTime, ejectTime, the high word of ckDelta, ckDelta, ejectWait.
INITPARAMS:
        DC.W      $0800,$0200,$4000,$0800,$0000,$012C,$05DC,$0FA0
        DC.W      $0005,$0078,$0064,$001E,$1D4C,$0000,$3840,$FC00
;---------------------------------------------------------------------------------------------------
; E_Sony_Open                                                                               $0016E0
;
; Allocates 250 bytes for SonyVars and installs the twelve RAM vectors at
; jFigTrkSpd. Each word of INITDSKTBL, added to the address of that table, is
; FigTrkSpd, DiskPrime, RdAddr, RdData, WrData, Seek, SetUpPoll, Recal,
; Control, WakeUp, ReSeek, MakeSpdTbl. The driver's own prime, control and
; status entries are the stubs that jump through those vectors.
;
; Both drives are put on DrvQHdr. Drive 1 lives at offset 74 and drive 2 at
; $8C. A drive that is not connected is removed later, when its status is read.
; oneToOne is set to $FF, so the interrupt mask stays up between sectors.
; The 32 bytes at INITPARAMS are the retry counts and the timing constants,
; from readErrInit through ejectWait. ckDelta is the long $00003840.
; The vertical-retrace element is diskQVE: qType 1, the disk task, and a count
; of $1E, the same value as dskVBLTime.
;
; In:    A1    the DCE
; Out:   SonyVars allocated. D0 is whatever _NewPtrSysClear returned
; Uses:  D0-D2, A0-A2
; Doc:   Inside Macintosh Vol II, the Disk Driver
; Apple: Drivers/Sony.a. This ROM has no format call and no track cache
;---------------------------------------------------------------------------------------------------
E_Sony_Open:
        MOVEQ     #125,D0
        ADD.L     D0,D0
        _NewPtrSysClear
        MOVE.L    A0,SonyVars
        MOVEA.L   A0,A2
        MOVE.L    A1,(A0)
        MOVE.W    dCtlRefNum(A1),D2
        LEA       DrvQHdr,A1
        JSR       InitQueuePrim(PC)
        MOVEQ     #74,D0
        LEA       dqel(A2,D0.W),A0
        MOVEQ     #1,D0
        BSR.S     SONY_ADD_DRIVE
        ADDA.W    #$0042,A0
        MOVEQ     #2,D0
        BSR.S     SONY_ADD_DRIVE
        LEA       INITDSKTBL(PC),A0
        LEA       jFigTrkSpd,A1
        MOVEQ     #11,D1
        JSR       JmpTblInit(PC)
        ST.B      oneToOne(A2)
        LEA       readErrInit(A2),A1
        LEA       INITPARAMS(PC),A0
        MOVEQ     #32,D0
        _BlockMove
        LEA       diskQVE(A2),A0
        MOVE.W    #1,qType(A0)
        LEA       Sony_DiskVBLTask(PC),A1
        MOVE.L    A1,vblAddr(A0)
        MOVE.W    #$001E,vblCount(A0)
        _VInstall
; Close does nothing. The drives stay installed.
E_Sony_Close:
        RTS
SONY_ADD_DRIVE:
        SWAP      D0
        MOVE.W    D2,D0
;---------------------------------------------------------------------------------------------------
; AddDrive                                                                                  $00174A
;
; Queues one drive. D0 is the drive number in the high word and the driver's
; reference number in the low word. The long is stored at dQDrive.
;
; In:    A0    the drive-queue element inside the drive variables
;        D0    drive number and dCtlRefNum
; Out:   the element is on DrvQHdr
; Uses:  A1
;---------------------------------------------------------------------------------------------------
AddDrive:
        MOVE.L    D0,dQDrive(A0)
        LEA       DrvQHdr,A1
        JMP       Enqueue(PC)
;---------------------------------------------------------------------------------------------------
; Sony_DiskDone                                                                             $001756
;
; Stores the result in DskErr, clears active, and jumps through JIODone.
; The DCE is the first long of SonyVars.
;
; In:    D0.W  the result
; Out:   to IODone, with A1 the DCE
; Uses:  A1
;---------------------------------------------------------------------------------------------------
Sony_DiskDone:
        MOVE.W    D0,DskErr
SONY_DISKDONE_1:
        MOVEA.L   SonyVars,A1
        CLR.B     active(A1)
        MOVEA.L   (A1),A1
        MOVE.L    JIODone,-(SP)
        RTS
; The control entry. jControl points at Sony_Control.
E_Sony_Control:
        MOVE.L    jControl,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_Control                                                                              $001770
;
; Control codes. 1 stops the motor and clears active. The $20 written to vIER
; clears the timer 2 interrupt enable. 7 ejects: drive register 13 is the
; eject line, held from ph3H across ejectTime, and ejectWait is written into
; diskInPlace before ph3L. 8 stores the long in csParam at $F4, the tag buffer.
; Any other code is -17.
;
; In:    A0    the parameter block
;        A1    SonyVars, after the stub
; Out:   through Sony_DiskDone
; Uses:  D0, D1, A0, A2
; Doc:   Inside Macintosh Vol II, the Disk Driver
;---------------------------------------------------------------------------------------------------
Sony_Control:
        MOVE.W    csCode(A0),D0
        SUBQ.W    #1,D0
        BNE.S     SONY_CTL_OTHER
        MOVE.W    SR,-(SP)
        ORI.W     #$0100,SR
        BSR.W     Sony_PowerDown
        MOVE.B    #$20,vIER(A2)               ; clear the timer 2 enable
        CLR.B     active(A1)
        RTE
SONY_CTL_OTHER:
        SUBQ.W    #6,D0
        BEQ.S     SONY_CTL_EJECT
        SUBQ.W    #1,D0
        BNE.S     Sony_DiskCtlErr
        MOVEA.L   SonyVars,A1
        MOVE.L    csParam(A0),$F4(A1)         ; the caller's tag buffer
        BRA.S     SONY_CTL_NOERR
Sony_DiskCtlErr:
        MOVEQ     #-17,D0                     ; controlErr
        BRA.S     Sony_DiskDone
; Register 13 is the eject line. ph3H starts the strobe and ph3L ends it.
SONY_CTL_EJECT:
        BSR.S     Sony_CkDrvNum
        BNE.S     Sony_DiskDone
        BSR.W     Sony_FastPower
        MOVEQ     #13,D0                      ; drive register 13
        BSR.W     Sony_AdrDisk
        TST.B     ph3H(A0)                    ; LSTRB high
        MOVE.W    ejectTime(A1),D0
        BSR.W     E_Sony_WakeUp
        MOVE.B    ejectWait(A1),diskInPlace(A1,D1.W) ; the drive reads as ejected
        TST.B     ph3L(A0)                    ; LSTRB low
        MOVEQ     #0,D0
        BSR.W     Sony_PowerDown
SONY_CTL_NOERR:
        MOVEQ     #0,D0
        BRA.S     Sony_DiskDone
;---------------------------------------------------------------------------------------------------
; E_Sony_Status                                                                             $0017D4
;
; csCode 8 copies eleven words from the selected drive's variables into
; csParam. Any other code is -18.
;
; In:    A0    the parameter block
; Out:   through Sony_DiskDone
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
E_Sony_Status:
        MOVEQ     #-18,D0                     ; statusErr
        CMPI.W    #8,csCode(A0)
        BNE.W     Sony_DiskDone
        BSR.S     Sony_CkDrvNum
        BNE.W     Sony_DiskDone
        LEA       csParam(A0),A0
        MOVEQ     #11,D0
        ADDA.W    D1,A1
E_SONY_STATUS_LOOP:
        MOVE.W    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BGT.S     E_SONY_STATUS_LOOP
        BRA.W     Sony_DiskDone
;---------------------------------------------------------------------------------------------------
; Sony_CkDrvNum                                                                             $0017F8
;
; The drive number is ioVRefNum. It must be 1 or 2. It is stored in drive,
; active is set, and D1 comes back as 74 or $8C.
;
; In:    A0    the parameter block
; Out:   D0.W  0, or -56
;        D1.W  the drive offset
;        A1    SonyVars
; Uses:  D0
;---------------------------------------------------------------------------------------------------
Sony_CkDrvNum:
        MOVEA.L   SonyVars,A1
        ST.B      active(A1)
        MOVE.W    ioVRefNum(A0),D0
        BEQ.S     SONY_CKDRVNUM_ERR
        CMPI.W    #2,D0
        BGT.S     SONY_CKDRVNUM_ERR
        MOVE.W    D0,drive(A1)
        BSR.W     Sony_GetDrv1
        MOVEQ     #0,D0
        RTS
SONY_CKDRVNUM_ERR:
        MOVEQ     #-56,D0                     ; nsDrvErr
        RTS
; The prime entry. jDiskPrime points at Sony_DiskPrime.
E_Sony_Prime:
        MOVE.L    jDiskPrime,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_DiskPrime                                                                            $001822
;
; Reads or writes the bytes in the queued request. Interrupt level 1 is set.
; Bit 6 of the low byte of ioPosMode requests a verified write. The trap word
; is saved at command; a low byte of 2 is a read.
;
; Register 2 is disk-in-place. A sense bit of 1 returns -65 and clears
; diskInPlace. A disk that is not already marked present is powered on,
; recalibrated, and given a speed table. Register 6 is write-protect.
; diskInPlace is then 2 and twoSideFmt is cleared. A write to a protected
; disk returns -44.
;
; The byte offset in dCtlPosition is divided by 512. The loops add the sectors
; of each track until that sector number is inside the track. D3 is the track.
; Bit 11 of D3 is the second side, and sides must be set or the result is -78.
; firstSect, sectMap, diskBuffer and fBlksDone describe the piece that fits in
; this request. The rest is the reseek loop.
;
; In:    A0    the parameter block
; Out:   through Sony_DiskDone. ioActCount and dCtlPosition advance by 512
; Uses:  D0-D7, A0-A2
; Doc:   Inside Macintosh Vol II, the Disk Driver
; Apple: Drivers/Sony.a
;---------------------------------------------------------------------------------------------------
Sony_DiskPrime:
        ORI.W     #$0100,SR
        MOVE.W    ioTrap(A0),D3
        BTST.B    #6,ioPosMode+1(A0)          ; verify bit of ioPosMode
        SNE.B     DskVerify
        BSR.S     Sony_CkDrvNum
        BNE.S     SONY_DISKPRIME_ERR_4
        MOVE.W    D3,command(A1)
        BSR.W     Sony_DiskSelect
        BSR.W     SONY_CKINSTALLED
        BMI.S     SONY_DISKPRIME_ERR_4
        MOVEQ     #2,D0
        BSR.W     Sony_AdrAndSense
        BPL.S     SONY_DISKPRIME_CONT
        CLR.B     diskInPlace(A1,D1.W)
        MOVEQ     #-65,D0                     ; offLinErr
        BRA.S     SONY_DISKPRIME_ERR_4
SONY_DISKPRIME_CONT:
        CMPI.B    #2,diskInPlace(A1,D1.W)
        BEQ.S     SONY_DISKPRIME_OK
        BSR.W     Sony_FastPower
        BSR.W     E_Sony_Recal
        BMI.S     SONY_DISKPRIME_ERR_2
        BSR.W     E_Sony_MakeSpdTbl
        BNE.S     SONY_DISKPRIME_ERR_2
        MOVEQ     #6,D0
        BSR.W     Sony_AdrAndSense
        SPL.B     writeProt(A1,D1.W)
        MOVE.B    #2,diskInPlace(A1,D1.W)
        CLR.B     twoSideFmt(A1,D1.W)
SONY_DISKPRIME_OK:
        BSR.W     Sony_CheckRead
        BEQ.S     SONY_DISKPRIME_SKIP
        MOVE.W    BufTgFBkNum,firstFSeq(A1)
        TST.B     writeProt(A1,D1.W)
        BPL.S     SONY_DISKPRIME_SKIP
        MOVEQ     #-44,D0                     ; wPrErr
SONY_DISKPRIME_ERR:
        MOVE.W    pwrOffTime(A1),D2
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
        MOVE.W    track(A1,D1.W),D6
        BSR.W     Sony_SetSpeed
        BSR.W     Sony_RWPowerUp
        ST.B      newIntf(A1,D1.W)
SONY_DISKPRIME_NEXT:
        MOVEA.L   (A1),A2
        MOVEA.L   dCtlQHead(A2),A0
        MOVE.L    dCtlPosition(A2),D0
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
        MOVE.B    twoSideFmt(A1,D1.W),D6
        BNE.S     SONY_GETTRACK_SIDE
SONY_GETTRACK_NEXTTRK:
        ADDQ.W    #1,D3
        DBF       D5,SONY_GETTRACK_TRACK
        DBF       D7,SONY_GETTRACK_ZONE
SONY_GETTRACK_PARAMERR:
        MOVEQ     #-50,D0                     ; paramErr
        BRA.S     SONY_DISKPRIME_ERR
SONY_GETTRACK_FOUND:
        TST.B     D6
        BEQ.S     SONY_GETTRACK_SECTORS
        BSET.B    #$0B,D3
        TST.B     sides(A1,D1.W)
        BNE.S     SONY_GETTRACK_SECTORS
        MOVEQ     #-78,D0                     ; twoSideErr
        BRA.S     SONY_DISKPRIME_ERR
SONY_GETTRACK_SECTORS:
        MOVE.W    D3,sideTrack(A1)
        SUB.W     D2,D0
        ADD.W     D0,D4
        NEG.W     D0
        MOVE.W    D4,firstSect(A1)
        MOVE.L    ioReqCount(A0),D5
        MOVE.L    ioActCount(A0),D2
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
        MOVE.L    D3,sectMap(A1)
        MOVE.L    ioBuffer(A0),D3
        ADD.L     D2,D3
        MOVE.L    D3,diskBuffer(A1)
        LSR.L     #$8,D2
        LSR.L     #$1,D2
        MOVE.W    D2,fBlksDone(A1)
        MOVE.B    recalInit(A1),recalCnt(A1)
; jReSeek points at Sony_ReSeek.
E_Sony_ReSeek:
        MOVE.L    jReSeek,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_ReSeek                                                                               $00195C
;
; Seeks to sideTrack, then checks the tachometer against the speed table.
; The long at tSTblTicks is the last time this zone was measured. Older than
; ckDelta, it is measured again. A speed that does not match is adjusted, and
; badSpdCnt limits the retries. -79 means the speed did not settle.
;
; RdAddr must return the same track. -80 is the seek error. A sector that is
; not in sectMap is -81, and RndSeed is bumped so the next try is later on the
; disk. The address field's side byte is stored in twoSideFmt when it is above
; $1F. Tags move twelve bytes at $F4 plus the offset at $F8. A nil tag pointer
; on a write rebuilds the tag from firstFSeq and the time.
;
; In:    A1    SonyVars
;        D1.W  the drive offset
; Out:   one or more sectors transferred, or an error to the prime exit
; Uses:  D0-D7, A0-A4
;---------------------------------------------------------------------------------------------------
Sony_ReSeek:
        MOVE.B    badSpdInit(A1),badSpdCnt(A1)
SONY_RESEEK_RETRY:
        MOVE.W    sideTrack(A1),D6
        BSR.W     E_Sony_Seek
        BMI.S     SONY_RESEEK_ERR
        MOVE.B    readErrInit(A1),readErrCnt(A1)
        LSR.W     #4,D6
        LSL.W     #3,D6
        LEA       trkSpeedTbl(A1,D1.W),A2
        LEA       tSTblTicks(A2,D6.W),A2
        MOVE.L    Ticks,D2
        MOVE.L    (A2),D0
        BEQ.S     SONY_RESEEK_CONT
        SUB.L     D2,D0
        NEG.L     D0
        CMP.L     ckDelta(A1),D0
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
        ADDQ.W    #1,spdAdjCnt(A1,D1.W)
        SUBQ.B    #1,badSpdCnt(A1)
        BPL.S     SONY_RESEEK_RETRY
        MOVEQ     #-79,D0                     ; spdAdjErr
SONY_RESEEK_ERR:
        BRA.W     SONY_RESEEK_ERR_6
SONY_RESEEK_SKIP:
        MOVE.B    wrgSectInit(A1),wrgSectCnt(A1)
SONY_RESEEK_RETRY_2:
        MOVE.L    D1,D6
        BSR.W     Sony_RdAddrSetup
        BPL.S     SONY_RESEEK_GOTADR
SONY_RESEEK_RDERR:
        PEA       SONY_RESEEK_SOFTERR(PC)
        BRA.S     SONY_RESEEK_TOEMPTYPD
SONY_RESEEK_GOTADR:
        CMP.W     sideTrack(A1),D1
        BEQ.S     SONY_RESEEK_ONTRACK
        MOVEQ     #-80,D0                     ; seekErr
        PEA       SONY_RESEEK_ERR_6(PC)
SONY_RESEEK_TOEMPTYPD:
        BRA.W     Sony_EmptyPD
SONY_RESEEK_ONTRACK:
        MOVE.L    sectMap(A1),D0
        BTST.L    D2,D0
        BNE.S     SONY_RESEEK_GOTSECT
        ADDQ.L    #1,RndSeed
        MOVEQ     #-81,D0                     ; sectNFErr
        PEA       SONY_RESEEK_WRGSECT(PC)
        BRA.S     SONY_RESEEK_TOEMPTYPD
SONY_RESEEK_GOTSECT:
        MOVE.W    D2,TagData
        CMPI.B    #$1F,D3
        SGT.B     twoSideFmt(A1,D6.W)
        SUB.W     firstSect(A1),D2
        MOVE.W    D2,D1
        ASL.L     #$8,D1
        ADD.L     D1,D1
        ADD.L     diskBuffer(A1),D1
        MOVEA.L   D1,A0
        MOVE.W    fBlksDone(A1),D1
        ADD.W     D2,D1
        MOVE.W    D1,D0
        ADD.W     D1,D1
        ADD.W     D0,D1
        ASL.W     #2,D1
        MOVE.W    D1,$F8(A1)                  ; byte offset of this sector's tag
        BSR.W     Sony_CheckRead
        BEQ.S     SONY_RESEEK_OTREAD
        MOVE.L    $F4(A1),D3                  ; nil means the write builds a tag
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
        ADD.W     firstFSeq(A1),D0
        MOVE.W    D0,BufTgFBkNum
        MOVE.L    Time,BufTgDate
SONY_RESEEK_OTWRITE:
        BSR.W     E_Sony_WrData
        BNE.W     SONY_RESEEK_RDERR
        BRA.S     SONY_RESEEK_SECTDONE
SONY_RESEEK_OTREAD:
        BSR.W     E_Sony_RdData
        BNE.W     SONY_RESEEK_RDERR
        MOVEA.L   SonyVars,A1
        MOVE.L    $F4(A1),D0                  ; nil skips copying the tag
        BEQ.S     SONY_RESEEK_SECTDONE
        MOVEA.L   D0,A0
        ADDA.W    $F8(A1),A0                  ; this sector in the tag buffer
        LEA       BufTgFNum,A2
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
SONY_RESEEK_SECTDONE:
        PEA       SONY_RESEEK_AFTERIO(PC)
;---------------------------------------------------------------------------------------------------
; Sony_EmptyPD                                                                              $001A86
;
; Gives the serial poll a turn between sectors. The return address is the
; long under the call. If PollProc is set, the registers go to $D0 and the
; poll returns through SONY_EMPTYPD_RESUME. If it is nil, the stack is
; restored from PollStack. oneToOne clear drops the interrupt mask afterwards.
;
; In:    the return address on the stack
; Out:   to that address, with the drive registers reloaded
; Uses:  A1, A4, and the registers saved at $D0
;---------------------------------------------------------------------------------------------------
Sony_EmptyPD:
        MOVEA.L   (SP)+,A4
        PEA       SONY_EMPTYPD_RESUME(PC)
        MOVE.L    PollProc,-(SP)
        BEQ.S     SONY_EMPTYPD_NOPROC
        MOVEA.L   SonyVars,A1
        MOVEM.L   D0/D2-D3/A0/A4,$D0(A1)      ; saved across the poll
        RTS
SONY_EMPTYPD_RESUME:
        BSR.W     Sony_GetDrv1
        MOVEM.L   $D0(A1),D0/D2-D3/A0/A4
        JMP       (A4)
SONY_EMPTYPD_NOPROC:
        MOVEA.L   PollStack,SP
        BSR.W     Sony_GetDrv1
        JMP       (A4)
; The low byte of command is 2 for a read.
Sony_CheckRead:
        CMPI.B    #2,command+1(A1)
        RTS
SONY_RESEEK_AFTERIO:
        TST.B     oneToOne(A1)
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
        MOVEA.L   dCtlQHead(A2),A0
        MOVEQ     #2,D0
        ASL.L     #$8,D0
        ADD.L     D0,dCtlPosition(A2)
        ADD.L     D0,ioActCount(A0)
        MOVE.L    sectMap(A1),D0
        MOVE.W    TagData,D2
        BCLR.B    D2,D0
        MOVE.L    D0,sectMap(A1)
        BNE.W     SONY_RESEEK_SKIP
        MOVE.L    ioActCount(A0),D0
        CMP.L     ioReqCount(A0),D0
        BLT.W     SONY_DISKPRIME_NEXT
        MOVEQ     #0,D0
SONY_RESEEK_ERR_3:
        BRA.W     SONY_DISKPRIME_ERR
SONY_RESEEK_SOFTERR:
        ADDQ.W    #1,driveErrs(A1,D1.W)
        SUBQ.B    #1,readErrCnt(A1)
        BPL.W     SONY_RESEEK_SKIP
SONY_RESEEK_ERR_6:
        ANDI.W    #$F8FF,SR
        SUBQ.B    #1,recalCnt(A1)
        BLE.S     SONY_RESEEK_ERR_7
        BSR.W     E_Sony_Recal
        BMI.S     SONY_RESEEK_ERR_7
        BSR.W     E_Sony_MakeSpdTbl
        BPL.W     E_Sony_ReSeek
SONY_RESEEK_ERR_7:
        BRA.S     SONY_RESEEK_ERR_3
SONY_RESEEK_WRGSECT:
        SUBQ.B    #1,wrgSectCnt(A1)
        BMI.S     SONY_RESEEK_ERR_6
        BSR.W     SONY_WAITSECT
        BRA.W     SONY_RESEEK_RETRY_2
;---------------------------------------------------------------------------------------------------
; Sony_GetDrive                                                                             $001B3E
;
; A0 is the IWM and A2 is the VIA. D1 is 74 when drive is 1 and $8C otherwise.
;
; In:    SonyVars.drive
; Out:   A0, A1, A2, D1
; Uses:  A0, A1, A2, D1
;---------------------------------------------------------------------------------------------------
Sony_GetDrive:
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2
Sony_GetDrv1:
        MOVEA.L   SonyVars,A1
        CMPI.W    #1,drive(A1)
        BEQ.S     SONY_GETDRV1_INT
        MOVE.W    #$008C,D1
        RTS
SONY_GETDRV1_INT:
        MOVEQ     #74,D1
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_AdrDisk                                                                              $001B5C
;
; Presents a drive register number in D0 to the IWM lines. CA0 and CA1 start
; high and CA2 starts low. Bit 0 of D0 then raises CA2, bit 1 sets SEL on VIA
; port A bit 5, bit 2 clear drops CA0, and bit 3 clear drops CA1. TST.B (A0)
; is CA0 low. The bit tests consume D0.
;
; In:    D0.B  the register number
; Out:   the IWM lines set. A0 the IWM, A2 the VIA
; Uses:  D0, A0, A1, A2
; Doc:   Guide to the Macintosh Family Hardware, the IWM
;---------------------------------------------------------------------------------------------------
Sony_AdrDisk:
        BSR.S     Sony_GetDrive
        TST.B     ph0H(A0)                    ; CA0 high
        TST.B     ph1H(A0)                    ; CA1 high
        TST.B     ph2L(A0)                    ; CA2 low
        LSR.B     #1,D0
        BCC.S     SONY_ADRDISK_SEL
        TST.B     ph2H(A0)                    ; CA2 high
SONY_ADRDISK_SEL:
        BCLR.B    #5,vBufA(A2)                ; SEL off
        LSR.B     #1,D0
        BCC.S     SONY_ADRDISK_CA0
        BSET.B    #5,vBufA(A2)                ; SEL on
SONY_ADRDISK_CA0:
        LSR.B     #1,D0
        BCS.S     SONY_ADRDISK_CA1
        TST.B     (A0)                        ; CA0 low
SONY_ADRDISK_CA1:
        LSR.B     #1,D0
        BCS.S     SONY_ADRDISK_DONE
        TST.B     ph1L(A0)                    ; CA1 low
SONY_ADRDISK_DONE:
        RTS
Sony_AdrAndSense:
        BSR.S     Sony_AdrDisk
;---------------------------------------------------------------------------------------------------
; Sony_Sense                                                                                $001B94
;
; Reads the sense line. Interrupts are masked, q6H is touched, and q7L returns
; the byte. Bit 7 is the sense. q6L puts the IWM back into read mode.
;
; In:    A0    the IWM, lines already addressed
; Out:   D0.B  the status. N is bit 7
; Uses:  D0
;---------------------------------------------------------------------------------------------------
Sony_Sense:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        TST.B     q6H(A0)                     ; handshake
        MOVE.B    q7L(A0),D0                  ; status, bit 7 is the sense line
        TST.B     q6L(A0)                     ; back to read mode
        MOVE.W    (SP)+,SR
        TST.B     D0
        RTS
Sony_AdrAndStrb:
        BSR.S     Sony_AdrDisk
;---------------------------------------------------------------------------------------------------
; Sony_Pulse                                                                                $001BAE
;
; Pulses LSTRB: ph3H then ph3L, with interrupts masked. RTE restores the
; status register pushed below.
;
; In:    A0    the IWM
; Out:   the strobe pulsed
; Uses:  none
;---------------------------------------------------------------------------------------------------
Sony_Pulse:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        TST.B     ph3H(A0)                    ; LSTRB high
        TST.B     ph3L(A0)                    ; LSTRB low
        RTE
;---------------------------------------------------------------------------------------------------
; Sony_SetSpeed                                                                             $001BBE
;
; The PWM code for this track is the speed-table word plus the adjustment at
; drive+$16. That adjustment is not a field in the include file. The code is
; clamped to $18F. The wait in the wait field grows with the change and with
; spdChgTime, and it is capped by pwrOnTime. A negative PWMValue uses
; pwrOnTime as the wait instead.
;
; The code is expanded through the shift register into the odd bytes at
; $0007FD01 and at PWMBuf2. Those are the bytes the sound driver does not write.
; 37 passes of 10 bytes fill the same 370 samples.
;
; In:    D6.W  the track
;        D1.W  the drive offset, reloaded before the return
; Out:   PWMValue and the sound-buffer odd bytes. D1 reloaded
; Uses:  D0-D6, A0, A2
;---------------------------------------------------------------------------------------------------
Sony_SetSpeed:
        BSR.S     Sony_GetDrv1
        MOVE.W    D6,D2
        LSR.W     #4,D2
        LSL.W     #3,D2
        ADD.W     D1,D2
        MOVE.W    trkSpeedTbl(A1,D2.W),D2
        ADD.W     $16(A1,D1.W),D2             ; per-drive speed adjustment
        BPL.S     SONY_SETSPEED_OK
        MOVEQ     #0,D2
SONY_SETSPEED_OK:
        CMPI.W    #$018F,D2
        BLE.S     SONY_SETSPEED_OK_2
        MOVE.W    #$018F,D2
SONY_SETSPEED_OK_2:
        MOVE.W    PWMValue,D0
        BPL.S     SONY_SETSPEED_CONT
        MOVE.W    pwrOnTime(A1),D0
        BRA.S     SONY_SETSPEED_NO_2
SONY_SETSPEED_CONT:
        SUB.W     D2,D0
        BEQ.W     Sony_GetDrv1
        BPL.S     SONY_SETSPEED_CONT_2
        NEG.W     D0
SONY_SETSPEED_CONT_2:
        LSL.W     #5,D0
        CMP.W     spdChgTime(A1),D0
        BGT.S     SONY_SETSPEED_NO_2
        MOVE.W    spdChgTime(A1),D0
SONY_SETSPEED_NO_2:
        ADD.W     wait(A1),D0
        CMP.W     pwrOnTime(A1),D0
        BLT.S     SONY_SETSPEED_NO_3
        MOVE.W    pwrOnTime(A1),D0
SONY_SETSPEED_NO_3:
        MOVE.W    D0,wait(A1)
SONY_SETSPEED_CONT_3:
        MOVE.W    D2,PWMValue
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
        LEA       ($0007FD01).L,A0            ; odd bytes of the sound buffer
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
; Clears the side bit, sets the speed, then enters jSeek.
E_Sony_Seek:
        BCLR.B    #$0B,D6
        BSR.W     Sony_SetSpeed
        MOVE.L    jSeek,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_Seek                                                                                 $001C94
;
; Steps from the track in the drive variables toward D6. The stub cleared bit 11
; of D6. D0 is register 0 or 1, the direction, and D1 is the step, +1 or -1.
; AdrAndStrb presents that register and pulses LSTRB. GetDrv1 reloads D1, and the
; updated track in D7 is stored at the drive offset. Register 4 is then sensed.
; A clear sense bit puts -75 in D7. A set sense bit pulses LSTRB again and waits
; seekTime. The end stores D7, the track or -75, waits headSettle, then whatever
; SetSpeed left in wait.
;
; In:    D6.W  the destination track
; Out:   D0.W  the track, or the error that was stored in D7
;        A6    the return address taken off the stack
; Uses:  D0-D2, D7, A0, A1, A2
;---------------------------------------------------------------------------------------------------
Sony_Seek:
        MOVEA.L   (SP)+,A6
        BSR.W     Sony_GetDrv1
        MOVE.W    track(A1,D1.W),D7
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
        MOVE.W    D7,track(A1,D1.W)
        MOVEQ     #4,D0
        BSR.W     Sony_AdrAndSense
        BMI.S     SONY_SEEK_CONT_3
        MOVEQ     #-75,D7                     ; cantStepErr
        BRA.S     SONY_SEEKEND
SONY_SEEK_CONT_3:
        BSR.W     Sony_Pulse
        MOVE.W    seekTime(A1),D0
        BSR.S     E_Sony_WakeUp
        BRA.S     SONY_SEEK_CONT
SONY_SEEKEND:
        BSR.W     Sony_GetDrv1
        MOVE.W    D7,track(A1,D1.W)
        MOVE.W    headSettle(A1),D0
        BSR.S     E_Sony_WakeUp
SONY_SEEKEND_WAIT:
        MOVE.W    wait(A1),D0
        BEQ.S     SONY_SEEKEND_RET
        BSR.S     E_Sony_WakeUp
SONY_SEEKEND_RET:
        MOVE.W    D7,D0
SONY_SEEK_RET:
        JMP       (A6)
SONY_WAITSECT:
        MOVE.W    sectTime(A1),D0
; jWakeUp points at Sony_WakeUp.
E_Sony_WakeUp:
        MOVE.L    jWakeUp,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_WakeUp                                                                               $001D02
;
; Subtracts D0 from wait, and clears wait when that result is not positive.
; D1 becomes 78 times D0. The low word is the timer 2 latch and the high word
; is stored at $CE. Bit 5 of vACR is cleared, so timer 2 is one-shot. The
; handler is stored at ($01A6), the level-1 slot for timer 2, and vIER $A0
; enables it. The address after the call goes to DskRtnAdr, so the RTS returns
; to the routine that called the caller. Registers go to $D0.
;
; The timer interrupt reads vT2CH, which clears it. A1 is the VIA on entry
; and Sony_GetDrive then replaces it with SonyVars. $CE is decremented. When
; it goes negative, vIER $20 disables timer 2 and DskRtnAdr is resumed.
;
; In:    D0.W  the number of 78-count units
; Out:   the RTS returns past the caller. The interrupt resumes at DskRtnAdr
; Uses:  D0, D1, A0-A2
; Doc:   Guide to the Macintosh Family Hardware, the VIA timers
;---------------------------------------------------------------------------------------------------
Sony_WakeUp:
        BSR.W     Sony_GetDrive
        MOVE.L    (SP)+,DskRtnAdr
        ORI.W     #$0100,SR
        SUB.W     D0,wait(A1)
        BGT.S     SONY_WAKEUP_T2
        CLR.W     wait(A1)
SONY_WAKEUP_T2:
        MOVEQ     #78,D1
        MULU.W    D0,D1
        BCLR.B    #5,vACR(A2)                 ; timer 2 one-shot
        LEA       SONY_WAKEUP_T2INT(PC),A0
        MOVE.L    A0,($01A6).W                ; level-1 timer 2 slot
        MOVE.B    D1,vT2C(A2)                 ; low byte of timer 2
        ROR.W     #8,D1
        MOVE.B    D1,vT2CH(A2)                ; high byte starts timer 2
        MOVE.B    #$A0,vIER(A2)               ; enable the timer 2 interrupt
        SWAP      D1
        MOVE.W    D1,$CE(A1)                  ; high half of 78 times the count
        MOVEQ     #0,D0
        MOVEM.L   D3-D7/A3-A6,$D0(A1)         ; saved until timer 2 finishes
        ANDI.W    #$F8FF,SR
        RTS
SONY_WAKEUP_T2INT:
        MOVE.B    vT2CH(A1),vT2CH(A1)         ; reading the high byte clears the interrupt
        BSR.W     Sony_GetDrive
        SUBQ.W    #1,$CE(A1)
        BMI.S     SONY_WAKEUP_GO
        RTS
SONY_WAKEUP_GO:
        MOVE.B    #$20,vIER(A2)               ; clear the timer 2 enable
        MOVEM.L   D4-D7/A4-A6,-(SP)
        MOVEM.L   $D0(A1),D3-D7/A3-A6
        PEA       SONY_WAKEUP_DONE(PC)
        BRA.W     SONY_DSKRTN
SONY_WAKEUP_DONE:
        MOVEM.L   (SP)+,D4-D7/A4-A6
        RTS
; jRecal points at Sony_Recal.
E_Sony_Recal:
        MOVE.L    jRecal,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_Recal                                                                                $001D84
;
; Sends the drive to track 0. If the IWM status is not already $3F in the low
; six bits, mode $1F is written to q7H: the latch, asynchronous handshake, the
; motor timer disabled, and the fast bit clock. Bit 5 of the status must be
; clear to accept the mode. Failure is -77.
;
; Register 10 is track 0. Until it reads as present, register 1 steps and
; register 4 must agree, with seekTime between steps. Eighty steps without
; track 0 is -76. A refused step is -75. The result word is stored as the track.
;
; In:    none
; Out:   D0.W  0 or the error. JMP through A5, the return popped on entry
; Uses:  D0-D2, D7, A0, A1, A2
;---------------------------------------------------------------------------------------------------
Sony_Recal:
        MOVEA.L   (SP)+,A5
        BSR.W     Sony_GetDrive
        MOVEQ     #63,D1
        TST.B     q6H(A0)                     ; handshake
        MOVE.B    q7L(A0),D0                  ; status, bit 7 is the sense line
        TST.B     q6L(A0)                     ; back to read mode
        AND.B     D1,D0
        CMP.B     D1,D0
        BEQ.S     SONY_RECAL_STEPS
        MOVEQ     #2,D2
        SWAP      D2
SONY_RECAL_SETMODE:
        MOVEQ     #31,D1
SONY_RECAL_SETMODE_LOOP:
        MOVEQ     #-77,D0                     ; initIWMErr
        SUBQ.L    #1,D2
        BMI.S     SONY_RECAL_ERR_2
        TST.B     mtrOff(A0)                  ; motor off
        TST.B     q6H(A0)                     ; handshake
        MOVE.B    q7L(A0),D0                  ; status, bit 7 is the sense line
        BTST.B    #5,D0
        BNE.S     SONY_RECAL_SETMODE_LOOP
        AND.B     D1,D0
        CMP.B     D1,D0
        BEQ.S     SONY_RECAL_OK
        MOVE.B    D1,q7H(A0)                  ; mode register
        TST.B     q7L(A0)
        BRA.S     SONY_RECAL_SETMODE_LOOP
SONY_RECAL_OK:
        TST.B     q6L(A0)                     ; back to read mode
        BSR.S     Sony_RWPowerUp
SONY_RECAL_STEPS:
        MOVEQ     #80,D7
        NOP
SONY_RECAL_LOOP:
        MOVE.W    seekTime(A1),D0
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
        MOVEQ     #-76,D0                     ; tk0BadErr
        SUBQ.W    #1,D7
        BEQ.S     SONY_RECAL_ERR_2
        BSR.W     Sony_Pulse
        BRA.S     SONY_RECAL_LOOP
SONY_RECAL_DONE:
        MOVEQ     #0,D0
        BRA.S     SONY_RECAL_ERR_2
SONY_RECAL_ERR:
        MOVEQ     #-75,D0                     ; cantStepErr
SONY_RECAL_ERR_2:
        MOVE.W    D0,track(A1,D1.W)
        JMP       (A5)
;---------------------------------------------------------------------------------------------------
; Sony_PowerDown                                                                            $001E0C
;
; A nonzero D0 is stored in timeOut and the motor stays on until the retrace
; task counts it down. Zero strobes register 9 and touches mtrOff.
; Sony_PowerUp clears timeOut, selects the drive, and senses register 8.
; A motor that is already on returns. Otherwise it is pulsed and, when D0 is
; not zero, WakeUp waits. Sony_DiskSelect uses $1400 for drive offset $4A and
; $1600 for the other drive, then touches mtrOn.
;
; In:    D0.W  the delay, in the same units as WakeUp
; Out:   the motor line changed when D0 is 0
; Uses:  D0-D2, A0-A2
;---------------------------------------------------------------------------------------------------
Sony_PowerDown:
        BSR.W     Sony_GetDrv1
        MOVE.W    D0,timeOut(A1)
        BEQ.S     SONY_POWERDOWN_NOW
        RTS
SONY_POWERDOWN_NOW:
        MOVEQ     #9,D0
        BSR.W     Sony_AdrAndStrb
        TST.B     mtrOff(A0)                  ; motor off
        RTS
Sony_FastPower:
        MOVEQ     #0,D0
        BRA.S     Sony_PowerUp
Sony_RWPowerUp:
        MOVE.W    pwrOnTime(A1),D0
Sony_PowerUp:
        MOVE.W    D0,D2
        BSR.W     Sony_GetDrv1
        CLR.W     timeOut(A1)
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
        MOVE.W    #$1400,D0                   ; internal drive
        CMPI.W    #$004A,D1                   ; drive 1's offset
        BEQ.S     SONY_DISKSELECT_SET
        MOVE.W    #$1600,D0                   ; external drive
SONY_DISKSELECT_SET:
        TST.B     0(A0,D0.W)
        TST.B     mtrOn(A0)                   ; motor on
        RTS
DT_Sony_SpeedCheckTbl:
        DC.W      $11E9,$1135,$138A,$12C6,$157F,$14A7,$17E2,$16F2
        DC.W      $1ADE,$19D0
; jMakeSpdTbl points at Sony_MakeSpdTbl.
E_Sony_MakeSpdTbl:
        MOVE.L    jMakeSpdTbl,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_MakeSpdTbl                                                                           $001E82
;
; Measures the tachometer at PWM codes $80 and $100 and fills trkSpeedTbl.
; Five zones come from DT_Sony_SpeedCheckTbl. Each code is clamped to $18F.
; The return is through A4, and D0 is still negative when a measurement failed.
;
; In:    none
; Out:   trkSpeedTbl filled. D0.W 0 or the measurement error
; Uses:  D0-D7, A0-A5
;---------------------------------------------------------------------------------------------------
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
        LEA       trkSpeedTbl(A1,D1.W),A3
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
        MOVE.W    pwrOnTime(A1),D0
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
; jFigTrkSpd points at Sony_FigTrkSpd.
E_Sony_FigTrkSpd:
        MOVE.L    jFigTrkSpd,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_FigTrkSpd                                                                            $001F18
;
; Times one revolution from the tachometer, register 14. SetUpPoll is entered
; with room for 4 bytes on the stack. q7L is the sense bit. Timer 2 is loaded
; with $FFFF, and vIFR bit 5 is the timeout, -64. Fifteen edges are counted.
; The elapsed timer count is complemented into D0. While it waits, a clear bit
; 7 of VIA port A pushes the SCC data byte, the same poll the sector read uses.
;
; In:    none
; Out:   D0.L  the count, or negative
; Uses:  D1-D3, A0-A6
; Doc:   Guide to the Macintosh Family Hardware, the IWM
;---------------------------------------------------------------------------------------------------
Sony_FigTrkSpd:
        MOVE.W    SR,-(SP)
        MOVEM.L   D1-D7/A0-A6,-(SP)
        MOVEQ     #4,D0
        BSR.W     E_Sony_SetUpPoll
        MOVEQ     #14,D0                      ; tachometer
        BSR.W     Sony_AdrDisk
        LEA       ($00DFE1FF).L,A0
        TST.B     q6H(A0)                     ; handshake
        MOVEQ     #-1,D1
        MOVEQ     #5,D3
        MOVEA.L   VIA,A2
        LEA       vIFR(A2),A3                 ; bit 5 is the timer 2 flag
        LEA       q7L(A0),A1                  ; the tachometer sense
        BSR.S     SONY_STARTT2
        BSR.S     SONY_WAITTACH
        BEQ.S     SONY_FIGTRKSPD_CONT_2
SONY_FIGTRKSPD_EXIT:
        TST.B     q6L(A0)                     ; back to read mode
        BSR.W     Sony_EmptyPD
        MOVEM.L   (SP)+,D1-D7/A0-A6
        MOVE.W    (SP)+,SR
        TST.L     D0
        RTS
SONY_STARTT2:
        MOVE.B    D1,vT2C(A2)                 ; low byte of timer 2
        MOVE.B    D1,vT2CH(A2)                ; high byte starts timer 2
        RTS
SONY_FIGTRKSPD_CONT_2:
        BSR.S     SONY_STARTT2
        MOVEQ     #14,D2
SONY_FIGTRKSPD_LOOP:
        BSR.S     SONY_WAITTACH
        BNE.S     SONY_FIGTRKSPD_EXIT
        DBF       D2,SONY_FIGTRKSPD_LOOP
        MOVE.B    vT2CH(A2),D2
        MOVE.B    vT2C(A2),D1
        CMP.B     vT2CH(A2),D2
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
        MOVE.L    (SP)+,DskRtnAdr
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
        MOVE.L    DskRtnAdr,-(SP)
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
;---------------------------------------------------------------------------------------------------
; Sony_DiskVBLTask                                                                          $001FC8
;
; Runs every dskVBLTime ticks. The count is written back into the VBL element.
; active set means a request owns the drive, and the task leaves. timeOut is
; counted down and the motor is turned off at zero. Both drives are then
; checked. A newly inserted disk posts event 7 with the drive number, and the
; track byte is set to $FF so the next request recalibrates.
;
; An installed byte of zero is sensed. Register 13 set means no drive: the
; queue element at dqel is removed and the byte becomes $FF. Register 9 sets
; sides. MOVE.B of the installed byte sets the flags the caller tests. D0 is
; -64 for the caller that treats a missing drive as an error.
;
; In:    A0    the VBL element
; Out:   disk-inserted events, or the motor off
; Uses:  D0-D3, A0, A1, A2
; Doc:   Inside Macintosh Vol II, the Disk Driver
;---------------------------------------------------------------------------------------------------
Sony_DiskVBLTask:
        MOVE.W    SR,-(SP)
        ORI.W     #$0100,SR
        MOVEA.L   SonyVars,A1
        MOVE.W    dskVBLTime(A1),vblCount(A0)
        TST.B     active(A1)
        BNE.S     SONY_DISKVBLTASK_EXIT
        TST.W     timeOut(A1)
        BEQ.S     SONY_DISKVBLTASK_POLL
        SUBQ.W    #1,timeOut(A1)
        BNE.S     SONY_DISKVBLTASK_EXIT
        MOVEQ     #9,D0
        BSR.W     Sony_AdrAndStrb
        TST.B     mtrOff(A0)                  ; motor off
SONY_DISKVBLTASK_POLL:
        MOVEQ     #2,D3
        BSR.S     Sony_Check4Disk
        MOVEQ     #1,D3
        BSR.S     Sony_Check4Disk
SONY_DISKVBLTASK_EXIT:
        RTE
Sony_Check4Disk:
        MOVE.W    D3,drive(A1)
        BSR.W     Sony_GetDrive
        BSR.S     SONY_CKINSTALLED
        BMI.S     SONY_CKEXIT
        BSR.W     SONY_DISKSELECT_1
        TST.B     diskInPlace(A1,D1.W)
        BGT.S     SONY_CKEXIT
        BEQ.S     SONY_CKDIP_SENSE
        ADDQ.B    #1,diskInPlace(A1,D1.W)
        BMI.S     SONY_CKINVAL
SONY_CKDIP_SENSE:
        MOVEQ     #2,D0
        BSR.W     Sony_AdrAndSense
        BMI.S     SONY_CKINVAL
        ADDQ.B    #1,diskInPlace(A1,D1.W)
        MOVEA.W   #7,A0
        MOVE.L    D3,D0
        _PostEvent
SONY_CKINVAL:
        ST.B      track(A1,D1.W)
SONY_CKEXIT:
        RTS
SONY_CKINSTALLED:
        MOVE.B    installed(A1,D1.W),D2
        BNE.S     SONY_CKINSTALLED_SET
        BSR.W     SONY_DISKSELECT_1
        MOVEQ     #13,D0                      ; drive register 13
        MOVEQ     #-1,D2
        BSR.W     Sony_AdrAndSense
        BMI.S     SONY_CKINSTALLED_NONE
        MOVEQ     #1,D2
        MOVEQ     #9,D0
        BSR.W     Sony_AdrAndSense
        SMI.B     sides(A1,D1.W)
SONY_CKINSTALLED_SET:
        MOVEQ     #-64,D0
        MOVE.B    D2,installed(A1,D1.W)
        RTS
SONY_CKINSTALLED_NONE:
        LEA       dqel(A1,D1.W),A0
        LEA       DrvQHdr,A1
        JSR       Dequeue(PC)
        BSR.W     Sony_GetDrv1
        BRA.S     SONY_CKINSTALLED_SET
; Address mark D5 AA 96, then the epilogue DE AA. The last $FF is not compared.
DT_Sony_SectorAdrTbl:
        DC.W      $D5AA,$96DE,$AAFF
E_Sony_SetUpPoll:
        MOVE.L    jSetUpPoll,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_SetUpPoll                                                                            $00207C
;
; Points A6 at SCC channel A data, $9FFFFE, and A5 at VIA port A, $EFFFFE.
; PollStack becomes the stack pointer plus D0, the number of bytes the caller
; may push. Interrupts are then masked.
;
; In:    D0.L  extra stack bytes
; Out:   A5, A6, PollStack. Interrupt mask 7
; Uses:  A5, A6
;---------------------------------------------------------------------------------------------------
Sony_SetUpPoll:
        LEA       ($009FFFFE).L,A6
        LEA       ($00EFFFFE).L,A5
        MOVE.L    SP,PollStack
        ADD.L     D0,PollStack
        ORI.W     #$0300,SR
        RTS
; Register 1, or 3 when bit 11 of sideTrack is set. Bit 3 of the byte at
; sideTrack is that bit. Eight bytes of poll stack are reserved for the read.
Sony_RdAddrSetup:
        MOVEQ     #8,D0
        BSR.S     E_Sony_SetUpPoll
        MOVEQ     #1,D0
        BTST.B    #3,sideTrack(A1)            ; bit 11 of the track word, the second side
        BEQ.S     SONY_RDADDRSETUP_SIDE
        MOVEQ     #3,D0
SONY_RDADDRSETUP_SIDE:
        BSR.W     Sony_AdrDisk
; The address mark, then jRdAddr.
E_Sony_RdAddr:
        LEA       DT_Sony_SectorAdrTbl(PC),A2
        MOVE.L    jRdAddr,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_RdAddr                                                                               $0020B4
;
; Reads a sector address. The read register is the absolute $DFF9FF, which is
; q6L. A byte with bit 7 clear is not a nibble yet. The address mark is the
; first three bytes of DT_Sony_SectorAdrTbl, D5 AA 96. Missing it is -67.
;
; A3 is Sony_DenibBase. A raw byte of $96 or more indexes SONY_DENIBLTBL, and
; $FF in that table is not a data nibble. D2 starts at 48. If it expires before
; a nibble arrives, the result is -66. Five nibbles become the track in D1, the
; sector in D2 and the side in D3. D4 is the checksum; nonzero is -69. The
; epilogue bytes are DE AA, and a mismatch is -70.
;
; In:    the IWM already in read mode, A5 and A6 from SetUpPoll
; Out:   D1 track, D2 sector, D3 side. D0.W 0, or the error
; Uses:  D0-D5, A0, A2-A4
; Doc:   Guide to the Macintosh Family Hardware, the IWM
;---------------------------------------------------------------------------------------------------
Sony_RdAddr:
        MOVEQ     #3,D3
        MOVEQ     #48,D2
        MOVEQ     #0,D5
        MOVEA.L   #$DFF9FF,A4                 ; q6L, read data
        MOVE.L    (SP)+,DskRtnAdr
SONY_RDADDR_SKIP:
        TST.B     (A5)
        BMI.S     SONY_RDADDR_CONT
        MOVE.B    (A6),-(SP)
SONY_RDADDR_CONT:
        MOVE.B    (A4),D5
        DBF       D2,SONY_RDADDR_LOOP
        MOVEQ     #-66,D0                     ; noNybErr
        BRA.W     SONY_RDADDR_ERR
SONY_RDADDR_LOOP:
        BPL.S     SONY_RDADDR_SKIP
        SUBQ.W    #1,D3
        BNE.S     SONY_RDADDR_SKIP
        MOVE.W    #$05DC,D0
        LEA       Sony_DenibBase(PC),A3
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
        MOVEQ     #-67,D0                     ; noAdrMkErr
        BRA.S     SONY_RDADDR_ERR
SONY_RDADDR_LOOP_2:
        CMP.B     (A0)+,D5
        BNE.S     SONY_RDADDR_CONT_3
        SUBQ.W    #1,D1
        BNE.S     SONY_RDADDR_NEXT
; Five nibbles: track, sector, side, and the checksum in D4.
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
        MOVEQ     #-69,D0                     ; badCksmErr
        BRA.S     SONY_RDADDR_ERR
SONY_RDADDR_ERR_3:
        MOVEQ     #-70,D0                     ; badBtSlpErr
        BRA.S     SONY_RDADDR_ERR
; Data mark D5 AA AD, then the epilogue DE AA.
SONY_DTAMKS:
        DC.W      $D5AA,$ADDE,$AAFF
; The data mark, then jRdData.
E_Sony_RdData:
        LEA       SONY_DTAMKS(PC),A1
        MOVE.L    jRdData,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_RdData                                                                               $002170
;
; Reads the sector after its address. The data mark is D5 AA AD, from
; SONY_DTAMKS. Missing it is -71. Four nibbles become three bytes. D0 is $C0,
; the mask for the two bits the previous nibble contributes. The running
; checksum is D5, D6 and D7.
;
; D4 is $01FE000A. Groups of three bytes are counted, the tags first, into the
; byte at ($02FB), one past TagData. SWAP then uses the high word for the data
; bytes, which go to the caller's buffer. A negative table byte on the checksum
; nibbles, or a checksum mismatch, is -72. During
; verify the bytes are compared instead of stored, and a mismatch is -68.
; The epilogue is DE AA, and a mismatch is -73.
;
; In:    A0    the data buffer
;        A3    Sony_DenibBase
;        A4    q6L
; Out:   D0.W  0 or the error, through DskRtnAdr
; Uses:  D0-D7, A0-A2
;---------------------------------------------------------------------------------------------------
Sony_RdData:
        MOVE.L    (SP)+,DskRtnAdr
        MOVEQ     #48,D2
        MOVEQ     #0,D3
        MOVEQ     #-64,D0
        MOVE.L    #$1FE000A,D4                ; low word counts tag bytes, high word counts data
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
        MOVEQ     #-71,D0                     ; noDtaMkErr
        BRA.S     SONY_RDADDR_ERR
SONY_RDDATA_LOOP_2:
        CMP.B     (A2)+,D3
        BNE.S     SONY_RDDATA_CONT
        SUBQ.W    #1,D1
        BNE.S     SONY_RDDATA_LOOP
; Four nibbles become three bytes. D0 is $C0, the two bits the previous nibble
; still holds. The bytes land one past TagData until D4 swaps to the data count.
SONY_RDDATA_CONT_2:
        MOVE.B    (A4),D3
        BPL.S     SONY_RDDATA_CONT_2
        LEA       ($02FB).W,A1                ; the byte after TagData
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
        TST.B     DskVerify                   ; set means compare the sector instead of storing it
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
; Not a routine. The label is $96 bytes before SONY_DENIBLTBL, inside the verify
; loop, so a raw disk byte indexes the table. Verify also executes this instruction.
Sony_DenibBase:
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
        MOVEQ     #-72,D0                     ; badDCksum
        BRA.S     SONY_RDDATA_CONT_13
SONY_RDDATA_ERR_3:
        MOVEQ     #-68,D0                     ; dataVerErr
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
        MOVEQ     #-73,D0                     ; badDBtSlp
        BRA.S     SONY_RDDATA_CONT_13
; Six-bit values for disk bytes $96 through $FF. $FF is not a nibble.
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
; Sync bytes and the data-mark prologue written before the tags.
SONY_WRDATAMKS:
        DC.W      $FF3F,$CFF3,$FCFF,$D5AA
; The write prologue, then jWrData.
E_Sony_WrData:
        LEA       SONY_WRDATAMKS(PC),A2
        MOVE.L    jWrData,-(SP)
        RTS
;---------------------------------------------------------------------------------------------------
; Sony_WrData                                                                               $0023C8
;
; Writes the sector. $DFFBFF is q6H, the write handshake. Bytes go to
; $DFFFFF, which is q7H. The mark, the tags from ($02FB), the data and the
; checksum are looked up in DT_Sony_NiblTbl, six bits at a time. The slip
; bytes are DE AA. Bit 6 of the last handshake byte clear is an underrun, -74.
; $DFFDFF is q7L and leaves write mode.
;
; In:    A0    the data buffer
;        A4    q6L, used to wait for the next nibble window
; Out:   D0.W  0 or -74
; Uses:  D0-D7, A1-A3
; Doc:   Guide to the Macintosh Family Hardware, the IWM
;---------------------------------------------------------------------------------------------------
Sony_WrData:
        MOVE.L    (SP)+,DskRtnAdr
        LEA       ($02FB).W,A1                ; the byte after TagData
        MOVE.L    #$2010009,D4                ; low word counts tag bytes, high word counts data
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEA.L   #$DFFBFF,A3                 ; q6H, write
        TST.B     (A3)
        MOVEQ     #6,D0
        MOVEQ     #0,D5
        MOVE.B    (A2)+,($00DFFFFF).L         ; q7H, the write-data register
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
; Three bytes become four 6-bit values. DT_Sony_NiblTbl turns each into a disk byte.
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
        BTST.B    #6,D1                       ; clear means the write underran
        BNE.S     SONY_WRDATA_OK
        MOVEQ     #-74,D0                     ; wrUnderrun
SONY_WRDATA_OK:
        TST.B     ($00DFFDFF).L               ; q7L, leave write mode
        BRA.W     SONY_DSKRTN
; The slip mark DE AA.
SONY_SLIPMKS:
        DC.W      $DEAA,$FFFF
; The 64 disk bytes for the 6-bit values 0 through $3F.
DT_Sony_NiblTbl:
        DC.W      $9697,$9A9B,$9D9E,$9FA6,$A7AB,$ACAD,$AEAF,$B2B3
        DC.W      $B4B5,$B6B7,$B9BA,$BBBC,$BDBE,$BFCB,$CDCE,$CFD3
        DC.W      $D6D7,$D9DA,$DBDC,$DDDE,$DFE5,$E6E7,$E9EA,$EBEC
        DC.W      $EDEE,$EFF2,$F3F4,$F5F6,$F7F9,$FAFB,$FCFD,$FEFF
