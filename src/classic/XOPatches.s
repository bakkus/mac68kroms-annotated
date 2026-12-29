; XOPatches.s
; The description of the machine, and the changes for the start and the disk driver
; $03F65A-$03F920
;
; XO was the name of the Macintosh Classic at Apple before its release. The ROM is that of the SE
; FDHD with changes, and this file has the routines for the changes. The other modules call them
; through the jumps at the start of Screen.s.
;
; WHICH MACHINE. SetXOBox reads bit 3 of VIA register A. It is 0 in a Classic, and BoxFlag then
; becomes 11 (boxMacClassic). CkIntf, PWMStore, DriveSel and OpenXODrivers examine BoxFlag. Without
; this value, PWMStore and DriveSel do the same as the ROM of the SE FDHD. Thus the ROM can also
; operate in that machine.
;
; THE DISK DRIVER. A Classic has one internal drive, and 2 signals of the SE for the disk drives
; have a different use.
;
;     CkIntf      ignores drive 2 of a Classic, and all 400K drives
;     PWMStore    does not write the disk speed, because the same bytes control the brightness
;     DriveSel    does not select an internal drive, because .Screen uses the same bit
;
; THE DRIVERS. OpenXODrivers opens .Sound, and in a Classic also these:
;
;     .Screen     -52   InstallScreen. The brightness, in Screen.s
;     .netBOOT    -50   CallNetBoot. The start from a server, in NetBoot.s. Only if a bit
;                       of the parameter RAM is 1: see InstallNetBoot
;     .EDisk      -53   InstallEDisk. The ROM disk, in EDisk.s. Only for a start from it: see
;                       WantsEDisk
;
; THE TABLES. XODecoderInfo and XOProductInfo describe the machine: the addresses of the chips,
; the RAM and the screen. The universal ROM of later Macintoshes uses the same form. OpenXODrivers
; puts the address into UnivInfoPtr. No code of this ROM reads the tables through it.
;
; BurnIn.s tells about BurnInCheck. No code calls SeekTrack0.

XODecoderInfo:
        ; The description of the machine, in the form of Apple's universal ROM for later
        ; Macintoshes. This is the record DecoderInfo: the addresses of the chips. An address that
        ; is 0 has no chip. The number of a long is the number of its bit in BasesValid. Apple's
        ; source of 1994 has more fields before and after them (UniversalEqu.a:278-310).
        DC.L      $400000                       ; 0: ROM
        DC.L      $F80000                       ; 1: diagnostic ROM
        DC.L      VBase                         ; 2: VIA
        DC.L      SCCRBase                      ; 3: SCC, for reads
        DC.L      SCCWBase                      ; 4: SCC, for writes
        DC.L      DBase                         ; 5: disk chip
        DC.L      PWMBuffer                     ; 6: buffer of the disk speed. In the Classic it is for the brightness
        DC.L      PWMBuffer-1                   ; 7: sound buffer
        DC.L      MacSCSIBase                   ; 8: SCSI chip
        DC.L      0                             ; 9: SCSI chip, with the signal DACK
        DC.L      MacSCSIBase+$200              ; 10: SCSI chip, with DACK, and with a wait for DREQ
        DC.L      0,0,0,0,0                     ; 11 to 15: chips of other machines
        DC.L      0,0,0,0,0,0,0,0               ; 16 to 23
        DC.L      0,0,0,0,0,0,0,0               ; 24 to 31
XOProductInfo:
        ; The record ProductInfo. UnivInfoPtr points to it. Its offsets start at XOProductInfo.
        DC.L      XODecoderInfo-XOProductInfo   ; DecoderInfoPtr
        DC.L      rom.ramInfo-XOProductInfo     ; RamInfoPtr
        DC.L      rom.videoInfo-XOProductInfo   ; VideoInfoPtr
        DC.L      0                             ; NuBusInfoPtr: no slots
        DC.W      $C400                         ; HwCfgWord: SCSI, the new clock chip, ADB
        DC.B      boxMacClassic                 ; ProductKind
        DC.B      2                             ; DecoderKind
        DC.W      $7FFF                         ; Rom85Word
        DC.B      1                             ; DefaultRSRCs
        DC.B      0                             ; the version of this record. The source of 1994 has 1 (UniversalTables.a:663)
        DC.L      $000005FF                     ; BasesValid: addresses 0 to 8, and 10
        DC.L      0                             ; xoExtValid
        DC.L      0                             ; VIAIdMask
        DC.L      0                             ; VIAIdMatch
        DC.L      rom.viaInfo-XOProductInfo     ; VIA1InitPtr
        DC.L      0                             ; VIA2InitPtr: no second VIA
        DC.L      0,0,0,0                       ; in the later source: SndControlPtr to PowerManagerPtr
        ; The first values of the VIA. No code of this ROM reads them, thus their order is not
        ; known. $69 and $C7 are also the values that InitVIA writes to the ports. $6F is possibly
        ; the direction of port A. InitVIA has $7F there: bit 4 is different.
rom.viaInfo:
        DC.B      $6F,$69,$C7,$C7,0,0
        ; The RAM banks: the smallest size, then the start and the end of a bank. -1 is the end.
rom.ramInfo:
        DC.L      $80000
        DC.L      0,$400000
        DC.L      -1
        ; The screen: address, size in bytes, top, left, bottom, right, bytes in a line, pictures in
        ; a second, dots per inch horizontally and vertically.
rom.videoInfo:
        DC.L      $3FA700
        DC.L      342*64
        DC.W      0,0,342,512                   ; top, left, bottom, right
        DC.W      64,60,72,72                   ; bytes in a line, pictures in a second, dots per inch

;---------------------------------------------------------------------------------------------------
; BurnInCheck                                                                               $03F748
;
; Goes to the burn-in if the 4 letters 'chin' are at $C8 to $CB of the parameter RAM. If not, the
; start-up tests continue. StartTest1 calls this only if PA0 of the VIA is 0.
;
; In:    A6.L  the return address. The code uses no stack
; Out:   none. It returns only if a letter is different. Then D4, D6, D7, A2 and A4 do not change
; Uses:  D0-D7, A0-A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
BurnInCheck:
        MOVEA.L   A6,A5                         ; A6 is necessary for the calls below
        LEA       BurnInSign(PC),A1
        MOVE.L    #btRamSign,D5
BurnInCheck.next:
        CMPI.W    #btRamSign+4,D5
        BEQ.W     BurnIn                        ; all 4 letters are correct
        MOVE.L    D5,D1
        ADDI.B    #1,D5
        LEA       BurnInCheck.gotLetter(PC),A6
        JMP       BIRdXByte(PC)
BurnInCheck.gotLetter:
        CMP.B     (A1)+,D2
        BEQ.S     BurnInCheck.next
        JMP       (A5)                          ; a different letter: return

;---------------------------------------------------------------------------------------------------
; SetXOBox                                                                                  $03F770
;
; Finds out if the machine is a Macintosh Classic, and writes HWCfgFlags. The ROM can also operate
; in an SE FDHD: the changes for the Classic examine BoxFlag.
;
; The routine makes PA3 of the VIA an input and reads it. If it is 0, the machine is a Classic. In
; the SE this line selects the clock of the modem port. The Classic does not have this function,
; thus the line can show the type of the machine. In an SE, PA3 becomes an output again, and BoxFlag
; stays $FF.
;
; Out:   BoxFlag  boxMacClassic, or no change
;        HWCfgFlags  SCSI, the new clock chip, ADB
; Uses:  A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
SetXOBox:
        LEA       VBase,A2
        BCLR      #vSync,vDIRA(A2)              ; an input
        BTST      #vSync,vBufA(A2)
        BNE.S     SetXOBox.se
        MOVE.B    #boxMacClassic,BoxFlag        ; PA3 stays an input
        BRA.S     SetXOBox.config
SetXOBox.se:
        BSET      #vSync,vDIRA(A2)              ; an output again
SetXOBox.config:
        MOVE.W    #(1<<hwCbSCSI)+(1<<hwCbClock)+(1<<hwCbADB),HWCfgFlags
        RTS

;---------------------------------------------------------------------------------------------------
; CkIntf                                                                                    $03F79A
;
; A part of the open routine of the disk driver: tells if a drive has an interface that the machine
; can use. The 800K drive and the SuperDrive control their own speed. A 400K drive does not, and the
; routine gives 0 for it. The driver then ignores the drive. It also ignores drive 2 of a Classic,
; because there is no second internal drive.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Out:   Z     1 = do not use the drive
;        newIntf  $FF if the drive has the new interface
; Uses:  D0, D1, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
CkIntf:
        CMPI.W    #2,drive(A1)
        BNE.S     CkIntf.look
        CMPI.B    #boxMacClassic,BoxFlag
        BEQ.S     CkIntf.done                   ; drive 2 of a Classic: Z is 1
CkIntf.look:
        MOVEQ     #newIntfAdr,D0
        BSR.W     xoAdrAndSense
        SMI       newIntf(A1,D1.W)              ; Scc does not change the flags of the read
        BMI.S     CkIntf.done                   ; the new interface: Z is 0
        MOVEQ     #mfmDrvAdr,D0
        BSR.W     xoAdrAndSense
        BMI.S     CkIntf.done                   ; a SuperDrive: Z is 0
        MOVEQ     #0,D0                         ; a 400K drive: Z is 1
CkIntf.done:
        RTS

;---------------------------------------------------------------------------------------------------
; SeekTrack0                                                                                $03F7C2
;
; Moves the head of a drive to track 0, from an unknown track. No code of the ROM calls this
; routine.
;
; It writes 80 as the track of the drive. The seek to track 0 then makes 80 steps, and the head
; comes to track 0 from each position. The return address goes from the stack to A5 for the call of
; RWPowerUp, because that routine can wait: see WakeUp in the disk driver.
;
; In:    SonyVars: drive
; Out:   D0.W, track.W  0, or the negative error code of SetChipMode or jtSeek
; Uses:  D0-D2, D4-D7, A0-A2, A4-A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
SeekTrack0:
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2
        BSR.W     xoGetDrv1
        BSR.W     xoInvalTrkCache
        BSR.W     xoSetChipMode
        BNE.S     SeekTrack0.error              ; an error
        MOVEA.L   (SP)+,A5                      ; the return address
        BSR.W     xoRWPowerUp
        MOVE.L    A5,-(SP)
        MOVE.W    #80,track(A1,D1.W)
        MOVEQ     #0,D6                         ; to track 0
        BRA.W     xoSonySeek
SeekTrack0.error:
        MOVE.W    D0,track(A1,D1.W)             ; a negative number
        RTS

;---------------------------------------------------------------------------------------------------
; PWMStore                                                                                  $03F7F2
;
; Writes one speed value into the 2 speed buffers of the disk driver, but not in a Classic. There
; the same bytes control the brightness of the screen. For a Classic the routine also clears the 2
; loop counters of SetASpeed, and its loops stop immediately.
;
; In:    D6.B  the value
;        A0.L, A2.L  the addresses in the 2 buffers
; Out:   D2, D3  0 in a Classic
; Uses:  D2, D3
; Name:  ours
;---------------------------------------------------------------------------------------------------
PWMStore:
        CMPI.B    #boxMacClassic,BoxFlag
        BNE.S     PWMStore.store
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        BRA.S     PWMStore.done
PWMStore.store:
        MOVE.B    D6,(A0)
        MOVE.B    D6,(A2)
PWMStore.done:
        RTS

;---------------------------------------------------------------------------------------------------
; DriveSel                                                                                  $03F806
;
; Selects one of the 2 internal drives of an SE. In a Classic it has no effect. There is only
; one internal drive, and the driver .Screen uses the same bit of the VIA for 'screen off'.
;
; In:    A2.L  VBase
;        D1.W  offset of the variables of the drive: drive1 or drive2
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
DriveSel:
        CMPI.B    #boxMacClassic,BoxFlag
        BEQ.S     DriveSel.done
        CMPI.W    #drive1,D1
        BEQ.S     DriveSel.lower
        BCLR      #vDriveSel,vBufA(A2)          ; drive 2, the upper one
        BRA.S     DriveSel.done
DriveSel.lower:
        BSET      #vDriveSel,vBufA(A2)
DriveSel.done:
        RTS

;---------------------------------------------------------------------------------------------------
; OpenXODrivers                                                                             $03F824
;
; Opens the drivers of the Classic. The first is .Sound, as in the SE. Only in a Classic, .Screen,
; .netBOOT and .EDisk come after it. The driver .EDisk opens only if the user wants to start from
; the ROM disk. InstallNetBoot tells when .netBOOT opens.
;
; Then the routine writes the description of the machine to 3 variables of Apple's universal ROM. It
; does this in an SE too. The ROM does not read these variables.
;
; In:    A0.L  a parameter block
;        A1.L  the name '.Sound'
; Out:   UnivInfoPtr, AddrMapFlags, UnivROMFlags
; Uses:  D0, A0-A2, and what the open routines of the drivers change
; Name:  ours
;---------------------------------------------------------------------------------------------------
OpenXODrivers:
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        CMPI.B    #boxMacClassic,BoxFlag
        BNE.S     OpenXODrivers.info            ; an SE
        BSR.S     InstallScreen
        BSR.W     CallNetBoot                   ; the start over the network
        BSR.W     WantsEDisk                    ; does the user want the ROM disk?
        BNE.S     OpenXODrivers.info
        BSR.S     InstallEDisk
OpenXODrivers.info:
        LEA       XOProductInfo(PC),A2
        MOVE.L    A2,UnivInfoPtr
        MOVE.L    BasesValid(A2),AddrMapFlags
        MOVE.L    xoExtValid(A2),UnivROMFlags
        RTS

;---------------------------------------------------------------------------------------------------
; InstallScreen                                                                             $03F856
;
; Makes a DCE for .Screen with reference number -52 and opens the driver. _Open finds a driver by
; its name in the unit table. The code puts the address of the driver itself into the DCE, and not a
; handle, because the driver is in the ROM.
;
; If _DrvrInstall gives an error, A0 keeps the parameter block, because the trap dispatcher
; saves it. The 2 tests after that go to .failed with a different A0. They cannot find an error:
; DrvrInstall puts a good handle into the unit table before it gives the result 0.
;
; In:    A0.L  a parameter block
; Out:   D0.W  the result
; Uses:  D0, A1, and what the open routine of the driver changes. A0 only after a failed test of
;        the handle
; Name:  ours
;---------------------------------------------------------------------------------------------------
InstallScreen:
        MOVE.L    A0,-(SP)
        MOVEQ     #-52,D0
        _DrvrInstall
        BNE.S     InstallScreen.failed
        MOVEA.L   UTableBase,A0
        MOVE.L    51*4(A0),D0                   ; the handle of the DCE, unit 51
        BEQ.S     InstallScreen.failed
        MOVEA.L   D0,A0
        MOVE.L    (A0),D0
        BEQ.S     InstallScreen.failed
        MOVEA.L   D0,A1
        LEA       ScreenDRVR(PC),A0
        MOVE.L    A0,dCtlDriver(A1)
        MOVE.W    drvrFlags(A0),dCtlFlags(A1)   ; clears the flag for a driver in RAM
        MOVE.W    drvrDelay(A0),dCtlDelay(A1)
        MOVE.L    drvrEMask(A0),dCtlEMask(A1)   ; also the menu
        MOVEA.L   (SP)+,A0
        LEA       ScreenName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        RTS
InstallScreen.failed:
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; InstallEDisk                                                                              $03F898
;
; Makes a DCE for .EDisk with reference number -53 and opens the driver. The code is that
; of InstallScreen.
;
; In:    A0.L  a parameter block
; Out:   D0.W  the result
; Uses:  D0, A1, and what the open routine of the driver changes. A0 only after a failed test of
;        the handle
; Name:  ours
;---------------------------------------------------------------------------------------------------
InstallEDisk:
        MOVE.L    A0,-(SP)
        MOVEQ     #-53,D0
        _DrvrInstall
        BNE.S     InstallEDisk.failed
        MOVEA.L   UTableBase,A0
        MOVE.L    52*4(A0),D0                   ; the handle of the DCE, unit 52
        BEQ.S     InstallEDisk.failed
        MOVEA.L   D0,A0
        MOVE.L    (A0),D0
        BEQ.S     InstallEDisk.failed
        MOVEA.L   D0,A1
        LEA       EDiskDRVR(PC),A0
        MOVE.L    A0,dCtlDriver(A1)
        MOVE.W    drvrFlags(A0),dCtlFlags(A1)
        MOVE.W    drvrDelay(A0),dCtlDelay(A1)
        MOVE.L    drvrEMask(A0),dCtlEMask(A1)
        MOVEA.L   (SP)+,A0
        LEA       EDiskName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        RTS
InstallEDisk.failed:
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; CallNetBoot                                                                               $03F8DA
;
; Calls InstallNetBoot, which opens .netBOOT if the parameter RAM permits it. If only the keys
; Command-Option-N-B are down, it does not open it. The routine keeps A0.
;
; In:    A0.L  a parameter block
; Out:   D0.W  the result of InstallNetBoot
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
CallNetBoot:
        MOVE.L    A0,-(SP)
        JSR       InstallNetBoot.L
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; WantsEDisk                                                                                $03F8E6
;
; Tells if the user wants to start from the ROM disk. There are 2 ways: the keys Command-Option-X-O
; at the start, or the ROM disk as the default start-up device in the parameter RAM. The control
; panel Startup Device writes this value.
;
; In:    A0.L  a parameter block
; Out:   Z     1 = open .EDisk
; Uses:  D0, A1, A2
; Name:  ours
; Doc:   Tech Info Library 6702 names the keys. Apple does not support this start
;---------------------------------------------------------------------------------------------------
WantsEDisk:
        LEA       WantsEDisk.keys(PC),A1
        ; Compare all 128 bits of the key map. One more key that is down stops the match.
        LEA       KeyMap,A2
        MOVEQ     #3,D0
WantsEDisk.compare:
        CMPM.L    (A2)+,(A1)+
        DBNE      D0,WantsEDisk.compare
        BEQ.S     WantsEDisk.done
        MOVE.L    A0,-(SP)
        SUBQ.L    #4,SP
        MOVEA.L   SP,A0
        MOVE.L    #xoDefaultPRAM,D0
        _ReadXPRam
        CMPI.L    #xoStartEDisk,(SP)+
        MOVEA.L   (SP)+,A0                      ; MOVEA does not change the condition codes
WantsEDisk.done:
        RTS
WantsEDisk.keys:
        DC.L      $80000080                     ; X, O
        DC.L      $00008004                     ; Command, Option
        DC.L      0,0                           ; no key from $40 to $7F
