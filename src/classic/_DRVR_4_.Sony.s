; _DRVR_4_.Sony.s
; DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
; $034678-$036C88
;
; .Sony reads and writes the floppy disks, and the HD20, a hard disk on the floppy disk port. This
; is the version of the SE FDHD, for the SWIM chip and SuperDrives, with changes for the Macintosh
; Classic. InitIOMgr opens the driver at the start. The Device Manager in
; IOCORE.s calls it, for the File Manager and for programs.
;
; THE 2 PARTS. SonyDriver2.s has the read of GCR sectors, the format, the verify, and the
; control calls 21 to 23. All other code of the driver is here, also the write of GCR sectors, the
; sectors and tracks of MFM disks, and the HD20. The name xName is a jump to Name in the other part,
; or in XOPatches.s. eName is the entry there. The jumps are at the end of this part and at
; the start of the other.
;
; CHANGES. Compared with the SE FDHD, 6 parts of the code in this file are different. 4 of them call
; a routine in XOPatches.s through xCkIntf, xPWMStore and xDriveSel. These routines examine BoxFlag,
; and the driver can operate on an SE and on a Classic. In the second part, SyncCall has a different
; flag, and there is one more table of icons. The jumps at the end of this file have 4 new entries.
;
; CALLS.
;
;     open      DiskOpen makes the variables and puts each drive that it can use into the drive queue
;     prime     DiskPrime starts a read or a write
;     control   1 KillIO, 5 verify, 6 format, 7 eject, 8 tag buffer, 9 track cache, 21 and 22 icons,
;               23 type of the drive. CtlTbl has a routine for a floppy drive and one for the HD20
;     status    6 list of formats, 8 state of the drive, 10 MFM flags. The table is StatusTbl
;     close     always the error closErr
;
; Prime, control and status end in DiskDone, which jumps to IODone of the Device Manager.
;
; DRIVES. 1 is the internal drive, 3 is the external floppy drive, and 4 and 5 are HD20s. Drive 2 is
; the second internal drive of an SE, and the Classic does not have it. If there is no drive 2, the
; external drive gets the number 2. driveXlat has the physical number for
; each number. The reference number is -5 for a floppy drive and -2 for an HD20.
;
; FORMATS. All of them have 80 tracks.
;
;     400K    GCR, 1 side,  800 blocks    12 sectors on the outer tracks, 8 on the inner tracks
;     800K    GCR, 2 sides, 1600 blocks   the same on each side
;     720K    MFM, 2 sides, 1440 blocks   9 sectors, on a 1 MB disk in a SuperDrive
;     1440K   MFM, 2 sides, 2880 blocks   18 sectors, on a 2 MB disk in a SuperDrive
;
; A 2 MB disk with a GCR format gives the error gcrOnMFMErr. The code for a 400K drive is here too,
; but xCkIntf does not accept such a drive.
;
; THE 2 MODES OF THE CHIP. The SWIM has 2 sets of registers. SetChipMode selects the set for the
; disk in the drive. For a GCR disk, the chip operates as an IWM: it gives only disk bytes, and the
; program finds the marks and decodes the data. For an MFM disk, mfmMode is $FF, and the chip has
; the registers of the SWIM. Then the chip finds the marks and calculates the CRC. The routines for
; this mode start with m or jtM. Routines for the 2 modes, for example AdrDisk and Sense, examine
; mfmMode. Check4SWIM finds the type of the chip. The driver can also operate with an IWM.
;
; VARIABLES. SonyVars in low memory points to a block of $34A bytes. GetDrive puts this address into
; A1, and the offset of the variables of the current drive into D1.
;
;     0     the DCE of the driver             $136  the tag buffer
;     4     the VBL task                      $142  the track cache
;     $12   the drive and the request         $15A  the timer task
;     $2A   the numbers of tries, the times   $16C  driveXlat
;     $4A   drive 1, 66 bytes                 $17C  isSWIM and mfmMode
;     $8C   drive 2, 66 bytes                 $17E  drive 4
;     $CE   drive 3, 66 bytes                 $19A  drive 5
;     $112  the registers during a wait       $1D6  the command and the status of the HD20
;
; The variables of a drive start with the track. Its drive queue element is at 6. diskInPlace at 3
; is 0 for no disk, 1 for a new disk, and 2 for a floppy disk after its first access. 3 is a 2 MB
; disk with a GCR format, and 8 is an HD20 whose disk stays in it. After an eject, the value goes up
; from -4 to 0.
;
; HOW A READ OR A WRITE WORKS.
;
;     1. jtDiskPrime selects the drive. For an HD20 it goes to DCDPrime.
;     2. For a new disk, PrepNewDisk starts the motor and moves the head to track 0. In a
;        SuperDrive, ChkDiskType tries to read a GCR sector. If this fails, it tries MFM.
;     3. CkWrProt gives an error for a write to a protected disk. It starts the motor if necessary.
;     4. GetTrack calculates the track, the side and the sectors of the next part of the request.
;        sectMap gets one bit for each sector.
;     5. jtReSeek moves the head to the track.
;     6. OnTrack reads the next address mark. If the bit of this sector is 1, it reads or writes the
;        data. If not, it waits until the sector goes by. The sequence of the sectors is free.
;     7. When sectMap is 0, step 4 starts for the next track. At the end, DskRWOff sets a time of
;        2.5 seconds, after which the VBL task stops the motor.
;
; WAITS. WakeUp does not keep the processor during a wait. It saves the registers and the return
; address, starts a task of the Time Manager, and returns to the caller of its caller. The first
; wait of a read or write thus ends the call of the driver. The timer interrupt then continues the
; code after the call of WakeUp. The stack is different there. Thus a routine that waits keeps its
; return address in a register, A3 to A6 or D4. The format and the verify of a floppy disk are
; different: they wait for the head and the motor in a loop, SyncCall.
;
; INTERRUPTS. For a floppy disk, they are off from the wait for an address mark to the end of the
; sector. During this time the disk routines read the bytes of the modem port from the SCC and put
; them on the stack. EmptyPD then gives them to the serial driver through PollProc. Thus these
; routines keep their return address in DskRtnAdr.
;
; ERRORS. After a bad address or bad data, a read tries again with the next sector. After 9 errors
; on a track, DoRecal moves the head to track 0 and back. After 9 more, the request ends. A write
; moves the head after the first error and ends at the second. DoRecal also comes after an incorrect
; track, or after 65 sectors in sequence that are not necessary.
;
; TRACK CACHE. The driver can keep the sectors of one track that go by but are not in the request. A
; subsequent read then gets them without the disk. Only a synchronous read puts sectors into the
; cache, on its last track. The cache is off until control call 9 installs it and sets it on.
;
; VBL TASK. DiskVBLTask operates 2 times each second. While a request is active, it does nothing. If
; not, it stops the motor at the end of its time, and then looks for new disks. It sends a disk
; event for each one.
;
; HD20. Its code starts at DCDPrime. Apple calls this type of disk a DCD. The driver sends a command
; in a packet, and the disk sends a reply. The transfer uses the registers of the IWM, with 8 bytes
; on the line for 7 bytes of data. DCDCommand does the status, the format and the verify.
;
; VECTORS. DiskOpen writes the addresses of the routines into RAM, at $0222-$025A, $0680-$0688 and
; $0B40-$0B48. The driver calls most of them through these vectors, thus a patch can replace them.
; It uses jWakeUp and jDiskSel only if the code there starts with a NOP.
;
; WHERE TO START. Read jtDiskPrime, GetTrack, OnTrack and jtWakeUp first.
;
; FAULTS. DiskOpen, PrepNewDisk, jtSeek and mFmtTrack have faults. ctlKillIO, ctlTrkCache,
; AdrDtaErr, jtWakeUp, Wait15Pulses and jtMRdData have faults. The code for the HD20 has faults in
; DCDGotStatus, DCDReadWrite, jtSendCmd, DCDGetReply and DCDFormatDisk.

        DC.L      $C0002610                     ; the header of a heap block: a tag byte and the size, with this header
        DC.L      $00000074                     ; the offset of the master pointer in the zone for ROM resources
_DRVR_4_.Sony:
        DC.W      $4F00                         ; drvrFlags: lock the driver. It can read, write, and do control and status calls
        DC.W      0                             ; drvrDelay: no periodic calls
        DC.W      0                             ; drvrEMask
        DC.W      0                             ; drvrMenu
        DC.W      DiskOpen-_DRVR_4_.Sony        ; open
        DC.W      DiskPrime-_DRVR_4_.Sony       ; prime: read and write
        DC.W      DiskControl-_DRVR_4_.Sony     ; control
        DC.W      DiskStatus-_DRVR_4_.Sony      ; status
        DC.W      DiskClose-_DRVR_4_.Sony       ; close
        DC.B      5,'.Sony'

;---------------------------------------------------------------------------------------------------
; DiskClose                                                                                 $034698
;
; The close routine of .Sony. The driver cannot close.
;
; Out:   D0.L  closErr
; Uses:  D0
; Apple: Drivers/Sony/Sony.a:194-195
; Name:  Apple, Sony.a:194
;---------------------------------------------------------------------------------------------------
DiskClose:
        MOVEQ     #closErr,D0
        RTS
InitDskTbl:
        ; The offsets of the routines that DiskOpen writes into RAM vectors. A patch can replace a
        ; vector. The first 15 are for $0222-$025A, 3 are for $0B40-$0B48, and the last 3 are for
        ; the MFM routines at $0680-$0688. The driver of the first SE does not have the last 3.
        DC.W      jtFigTrkSpd-InitDskTbl        ; jFigTrkSpd: measure the speed of the disk
        DC.W      jtDiskPrime-InitDskTbl        ; jDiskPrime: start a read or write
        DC.W      xjtRdAddr-InitDskTbl          ; jRdAddr: read the address of a sector
        DC.W      xjtRdData-InitDskTbl          ; jRdData: read the data of a sector
        DC.W      jtWrData-InitDskTbl           ; jWrData: write the data of a sector
        DC.W      jtSeek-InitDskTbl             ; jSeek: move the head to a track
        DC.W      xjtSetUpPoll-InitDskTbl       ; jSetUpPoll: prepare to poll the serial port
        DC.W      jtRecal-InitDskTbl            ; jRecal: move the head to track 0
        DC.W      jtControl-InitDskTbl          ; jControl: control calls
        DC.W      jtWakeUp-InitDskTbl           ; jWakeUp: wait without use of the processor
        DC.W      jtReSeek-InitDskTbl           ; jReSeek: read or write on one track
        DC.W      jtMakeSpdTbl-InitDskTbl       ; jMakeSpdTbl: make the speed table of a drive
        DC.W      AdrDisk-InitDskTbl            ; jAdrDisk: select a signal of the drive
        DC.W      SetSpeed-InitDskTbl           ; jSetSpeed: set the speed for a track
        DC.W      Nibl-InitDskTbl               ; the table that changes 6 bits to a disk byte
        DC.W      jtDiskSel-InitDskTbl          ; jDiskSel: select a drive
        DC.W      jtSendCmd-InitDskTbl          ; jSendCmd: send a command to a DCD
        DC.W      jtDCDReset-InitDskTbl         ; jDCDReset: reset a DCD
        DC.W      jtMRdAddr-InitDskTbl          ; jMRdAddr: read the address of an MFM sector
        DC.W      jtMRdData-InitDskTbl          ; jMRdData: read the data of an MFM sector
        DC.W      jtMWrData-InitDskTbl          ; jMWrData: write the data of an MFM sector
InitParams:
        ; The initial values for SonyVars, from readErrInit to ejectWait. Byte 2 of each pair is the
        ; counter. The unit of most times is 100 microseconds.
        DC.B      8,0                           ; readErrInit: after 8 new tries to read, move the head to track 0
        DC.B      2,0                           ; recalInit: at the 2nd such problem on a track, stop with an error
        DC.B      64,0                          ; wrgSectInit: let 64 incorrect sectors go by
        DC.B      8,0                           ; badSpdInit: change the speed 8 times
        DC.W      0                             ; command
        DC.W      kHdSetTime                    ; headSettle: 30 ms until the head is stable
        DC.W      kSpdChgTime                   ; spdChgTime: 150 ms for a change of speed
        DC.W      kPowerOn                      ; pwrOnTime: 400 ms until the motor has its speed
        DC.W      kRWPOff                       ; pwrOffTime: stop the motor after 5 VBL calls, 2.5 s
        DC.W      kSeekTime                     ; seekTime: 12 ms for one step of the head
        DC.W      kSectTime                     ; sectTime: 10 ms for one sector
        DC.W      kDskVBLTime                   ; dskVBLTime: 30 ticks
        DC.W      kEjectTime                    ; ejectTime: 750 ms
        DC.L      kCkDelta                      ; ckDelta: measure the speed again after 14400 ticks, 4 minutes
        DC.B      kEjectWait,0                  ; ejectWait: after an eject, the first 3 VBL calls do not look for a disk, the 4th does

;---------------------------------------------------------------------------------------------------
; DispSetUp                                                                                 $0346E6
;
; Writes addresses into a table of RAM vectors. Each address is the sum of an offset from a ROM
; table and a base.
;
; In:    D0.L  the base address
;        D1.W  number of entries less 1
;        A0.L  the table of offsets, words
;        A1.L  the table of vectors, longs
; Out:   A0.L  address after the last offset
; Uses:  D1, D2, A0, A1
; Name:  Apple, Sony.a:243
; Apple: Drivers/Sony/Sony.a:243-248
;---------------------------------------------------------------------------------------------------
DispSetUp:
        MOVEQ     #0,D2                         ; the offset has no sign
        MOVE.W    (A0)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A1)+
        DBF       D1,DispSetUp
        RTS

;---------------------------------------------------------------------------------------------------
; DiskOpen                                                                                  $0346F4
;
; The open routine of .Sony. It makes the variables of the driver (SonyVars), writes the RAM vectors
; and starts the VBL task. Then it puts each drive that it can use into the drive queue. An SE can
; have 5 drives on its floppy port: 1 and 2 are internal, 3 is an external floppy drive. The Classic
; does not have drive 2. Drives 4 and 5 are DCDs, hard disks of the HD 20 type. They come before the
; external floppy drive in the cable, and each can connect the next one (the passThru function). The
; routine also finds the type of the disk chip, and for each drive if it is a SuperDrive. The
; routine does not examine if the memory for SonyVars is available. If it is not, the routine writes
; the variables from address 0 up, also into the vector of the A-line traps.
;
; In:    A1.L  the device control entry (DCE) of .Sony
; Out:   D0.L  0
; Uses:  D0-D3, D5, A0-A2
; Name:  Apple, Sony.a:253
; Apple: Drivers/Sony/Sony.a:253-429 (later: without DCDs)
;---------------------------------------------------------------------------------------------------
DiskOpen:
        MOVE.L    #sonyVarsSize,D0
        _NewPtrSysClear
        MOVE.L    A0,SonyVars
        MOVE.L    A1,(A0)                       ; diskUnitPtr: the DCE
        ; Put the handle of the DCE also in entry 1 of the unit table. Thus the reference number -2
        ; is this driver too. The DCDs use that number.
        MOVEA.L   UTableBase,A2
        MOVE.L    4*4(A2),4(A2)
        MOVE.B    #2,dCtlQueue+1(A1)            ; the version of the driver: 2
        ST        active(A0)                    ; the VBL task must not operate at this time
        ; Start the table of drive numbers with 0, 1, 2, 3, 4, 5: no changes.
        LEA       driveXlat(A0),A2
        MOVEQ     #0,D0
DiskOpen.xlat:
        MOVE.W    D0,(A2)+
        ADDQ.W    #1,D0
        CMPI.W    #lastDrvNum,D0
        BLE.S     DiskOpen.xlat
        BSR.W     xInitIcon                     ; the address of the icon table in the variables
        MOVEA.L   A0,A2                         ; A2 = SonyVars, for the next steps
        ; Write the RAM vectors.
        LEA       InitDskTbl(PC),A0
        LEA       jFigTrkSpd,A1
        MOVEQ     #$E,D1                        ; 15 vectors
        MOVE.L    A0,D0                         ; the offsets are from the start of the table
        BSR.S     DispSetUp
        LEA       jDiskSel,A1
        MOVEQ     #2,D1                         ; 3 vectors. A0 is at their offsets
        BSR.S     DispSetUp
        MOVEQ     #2,D1                         ; 3 vectors for the MFM routines
        LEA       jMRdAddr,A1
        BSR.S     DispSetUp
        ST        oneToOne(A2)                  ; no code of the 1994 driver uses this
        LEA       readErrInit(A2),A1
        LEA       InitParams(PC),A0
        MOVEQ     #$20,D0                       ; the tries and the times
        _BlockMove
        ; Start the VBL task. It stops the motors and looks for new disks.
        LEA       diskQVE(A2),A0
        MOVE.W    #vType,vblType(A0)
        LEA       DiskVBLTask(PC),A1
        MOVE.L    A1,vblAddr(A0)
        MOVE.W    #kDskVBLTime,vblCount(A0)
        _VInstall
        LEA       timeQEl(A2),A0                ; the timer for all the waits of the driver
        _InsTime
        BSR.W     Check4SWIM                    ; which disk chip? Also gives A1 = SonyVars
        MOVE.W    #lastDrvNum+1,drive(A1)
        BSR.W     DiskSelect
        BSR.W     CkDCDExist
        SPL       passThru(A1)                  ; $FF: there is a DCD, thus no passThru. 0: good
        ; Look for each drive. D2 = number of the physical drive. D5 = the number that the next
        ; drive gets in the drive queue.
        MOVEQ     #1,D2
        MOVE.L    D2,D5
ChkConnect:
        MOVE.W    D2,drive(A1)
        BSR.W     GetDrive                      ; A1 + D1 = the variables of this drive
        ST        installed(A1,D1.W)            ; start with: there is no drive
        CMPI.W    #firstDCDNum,D2
        BLE.S     DiskOpen.look                 ; drives 1 to 4
        TST.B     passThru(A1)
        BMI.W     ChkNextDrive                  ; no passThru: there is only one DCD
DiskOpen.look:
        TST.B     mtrOff(A0)
        BSR.W     DiskSelect
        CMPI.W    #firstDCDNum,D2
        BLT.S     DiskOpen.floppy               ; a floppy drive
        MOVE.W    drive(A1),D5                  ; a DCD keeps its number
        BSR.W     CkDCDExist
        BMI.S     ChkNextDrive                  ; no DCD
        MOVE.W    #1,dqel+qType(A1,D1.W)        ; the number of blocks has 32 bits
        MOVEQ     #dcdRefNum,D3
        BRA.S     AddSonyDrive
DiskOpen.floppy:
        MOVEQ     #drvExstAdr,D0
        BSR.W     AdrAndSense
        BMI.S     ChkNextDrive                  ; no drive
        MOVEQ     #sidesAdr,D0
        BSR.W     AdrAndSense
        SMI       sides(A1,D1.W)                ; $FF: the drive has 2 heads

;---------------------------------------------------------------------------------------------------
; ChkNewIntf                                                                                $0347E2
;
; A part of DiskOpen: examines if the floppy drive has the new interface (the 800K drive), and if it
; is a SuperDrive, which also uses MFM disks. The first type controls its speed, and its /READY
; signal shows when it can operate. A SuperDrive has this interface too. A SuperDrive counts as one
; only if the disk chip is a SWIM. The driver ignores a drive that is not one of these types, thus a
; 400K drive. On a Classic it also ignores drive 2.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Out:   D3.W  the reference number for the drive queue
; Uses:  D0-D3, D5, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
ChkNewIntf:
        BSR.W     xCkIntf                       ; sets newIntf
        BEQ.S     ChkNextDrive                  ; not a drive for this driver
        NOP                                     ; the SE FDHD has longer code here
        NOP
        MOVEQ     #mfmDrvAdr,D0                 ; a SuperDrive?
        BSR.W     AdrAndSense
        BPL.S     ChkNewIntf.queue              ; no
        ST        newIntf(A1,D1.W)              ; a SuperDrive has the new interface
        TST.B     isSWIM(A1)
        BPL.S     ChkNewIntf.queue              ; an IWM: the drive can use only GCR disks
        ST        mfmDrive(A1,D1.W)             ; $FF: MFM is possible
        ST        hasSuperDrives(A1)
ChkNewIntf.queue:
        MOVEQ     #dskRfN,D3

;---------------------------------------------------------------------------------------------------
; AddSonyDrive                                                                              $034808
;
; A part of DiskOpen: puts the drive into the drive queue, and then goes to the next one.
;
; Each floppy drive gets the next number. If there is no drive 2, the external drive gets the number
; 2. For this, 2 entries of the table driveXlat change places. The reason is copy protection: some
; programs use number 2 for the drive after the first (Sony.a:361-366).
;
; In:    D1.W  offset of the variables of the drive
;        D2.W  number of the physical drive
;        D3.W  reference number, -5 or -2
;        D5.W  the number for the drive queue
;        A1.L  SonyVars
; Uses:  D0-D3, D5, A0-A2
; Name:  ours, @4 in Sony.a:404, which does not use driveXlat
;---------------------------------------------------------------------------------------------------
AddSonyDrive:
        LEA       driveXlat(A1),A1
        ADD.W     D5,D5                         ; offsets of words
        ADD.W     D2,D2
        MOVE.W    0(A1,D2.W),D0
        SWAP      D0
        MOVE.W    0(A1,D5.W),D0
        MOVE.W    D0,0(A1,D2.W)                 ; entry D2 gets the number of entry D5
        SWAP      D0
        MOVE.W    D0,0(A1,D5.W)                 ; and the opposite
        LSR.W     #1,D2                         ; the numbers again
        LSR.W     #1,D5
        MOVEA.L   SonyVars,A1
        MOVE.B    #1,installed(A1,D1.W)
        MOVE.W    D5,D0                         ; the drive number in the high word
        SWAP      D0
        MOVE.W    D3,D0                         ; the reference number in the low word
        LEA       dqel(A1,D1.W),A0
        _AddDrive
        ADDQ.W    #1,D5
ChkNextDrive:
        ADDQ.W    #1,D2
        CMPI.W    #lastDrvNum,D2
        BLE.W     ChkConnect
        CLR.B     active(A1)                    ; the VBL task can operate
        MOVEQ     #0,D0
        RTS
DiskCtlErr:
        MOVEQ     #controlErr,D0
DiskDone:
        ; The end of each call. D0 is the result. The routine goes to jIODone, with the DCE in A1.
        ; Control, status, read and write all come here.
        TST.W     D0
        BEQ.S     AddSonyDrive.noErr            ; no error: keep the last error
        MOVE.W    D0,DskErr
AddSonyDrive.noErr:
        MOVEA.L   SonyVars,A1
        CLR.B     active(A1)
        MOVEA.L   (A1),A1                       ; diskUnitPtr: the DCE
        MOVE.L    JIODone,-(SP)
        RTS
CtlTbl:
        ; The control calls: csCode, offset of the routine for a floppy drive, offset for a DCD.
        DC.W      killCode,ctlKillIO-CtlTbl,ctlKillIO-CtlTbl
        DC.W      verifyCC,ctlSonyVer-CtlTbl,ctlDCDVer-CtlTbl
        DC.W      formatCC,ctlSonyFmt-CtlTbl,ctlDCDFmt-CtlTbl
        DC.W      ejectCode,ctlSonyEjc-CtlTbl,ctlDCDEjc-CtlTbl
        DC.W      tagBufCC,ctlTagBuf-CtlTbl,ctlTagBuf-CtlTbl
        DC.W      tCacheCC,ctlTrkCache-CtlTbl,ctlTrkCache-CtlTbl
        DC.W      iconCC,xctlPhysIcon-CtlTbl,ctlDCDIcon-CtlTbl
        DC.W      iconLogCC,xctlLogIcon-CtlTbl,ctlDCDIcon-CtlTbl
        DC.W      infoCC,xctlDrvInfo-CtlTbl,xctlDrvInfo-CtlTbl
        DC.W      0                             ; the end

;---------------------------------------------------------------------------------------------------
; DiskControl                                                                               $0348A4
;
; The control routine of .Sony. It jumps through a RAM vector. A patch can replace the vector.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   none. See jtControl
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, Sony.a:524
; Apple: Drivers/Sony/Sony.a:524-525
;---------------------------------------------------------------------------------------------------
DiskControl:
        MOVE.L    jControl,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtControl                                                                                 $0348AA
;
; Finds the routine for a control call in the table CtlTbl and jumps to it. Each routine gets the
; result of the drive test in the flags. Thus a call that does not use a drive can ignore the error.
;
; In:    A0.L  the parameter block
; Out:   none. Each call ends in DiskDone
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, Sony.a:527
; Apple: Drivers/Sony/Sony.a:527-605
;---------------------------------------------------------------------------------------------------
jtControl:
        BSR.W     CkDrvNum                      ; A1 + D1 = the variables of the drive
        BNE.S     jtControl.find                ; a bad drive number: D0 = the error
        TST.B     installed(A1,D1.W)
        BPL.S     jtControl.find                ; D0 = 0
        MOVEQ     #noDriveErr,D0
jtControl.find:
        LEA       CtlTbl(PC),A3                 ; A3 goes through the table
        MOVEA.L   A3,A4                         ; A4 = the base for the offsets
jtControl.next:
        MOVE.W    (A3)+,D2
        BEQ.S     jtControl.unknown             ; the end: not a known call
        CMP.W     csCode(A0),D2
        BNE.S     jtControl.skip                ; a different call
        CMPI.W    #firstDCDNum,drive(A1)
        BLT.S     jtControl.jump
        ADDQ.W    #2,A3                         ; to the offset for a DCD
jtControl.jump:
        ADDA.W    (A3),A4
        TST.W     D0                            ; the flags for the routine
CtlJump:
        JMP       (A4)
jtControl.skip:
        ADDQ.W    #4,A3                         ; past the 2 offsets
        BRA.S     jtControl.next
jtControl.unknown:
        MOVEQ     #controlErr,D0
        BRA.W     DiskDone
ctlKillIO:
        ; KillIO: the driver cannot stop a request. There is a fault here. DiskDone goes to IODone,
        ; and IODone completes the first request of the queue with -1 and starts the next one. But
        ; the timer continues the work of the first request. If the queue is then empty, OnTrack
        ; adds 512 to the long at $28, the vector of the A-line traps. With a second request, the
        ; counts of that request can become incorrect. The vector changes one time for each sector
        ; that the driver reads or writes after that. The .Sony drivers of 1985 and 1986 return with
        ; an RTS here, as most drivers of this ROM do. .Screen, .netBOOT and .ATBOOT also go to
        ; IODone. The 1994 version has the same fault (Sony.a:553).
        MOVEQ     #-1,D0
        BRA.W     DiskDone
ctlSonyFmt:
        ; Format a floppy disk, or examine its data.
        BNE.W     DiskDone                      ; no drive
        BRA.W     xCtlFormat
ctlSonyVer:
        BNE.W     DiskDone                      ; no drive
        BRA.W     xCtlVerify
ctlTagBuf:
        ; Set the tag buffer. Each sector of a GCR disk has 12 bytes of tags. With an address here,
        ; the driver moves them to and from this buffer. An MFM disk has no tags: a read gives the
        ; bytes of the address mark there. With 0, it uses the low-memory variables at BufTgFNum.
        MOVE.L    csParam(A0),tagBufPtr(A1)
        MOVEQ     #0,D0
        BRA.W     DiskDone
ctlTrkCache:
        ; Control of the track cache. Byte 1 sets the cache on, or off if it is 0. Byte 2 is
        ; positive to install the cache, negative to remove it, and 0 for no change.
        ADDA.W    #csParam,A0
        MOVE.B    (A0)+,D1                      ; D1 = on or off
        MOVE.B    (A0)+,D0
        BEQ.S     jtControl.ctlTCEnb            ; do not install or remove
        BPL.S     jtControl.ctlTCInst           ; install
        BSR.S     TCdispose
        BRA.S     jtControl.ctlTCEnb
jtControl.ctlTCInst:
        TST.L     tcBuffer(A1)
        BNE.S     jtControl.ctlTCEnb            ; there is one
        ; Only for a machine with sufficient memory. The word at MemTop is the high word of the
        ; address. Thus the limit is $30000: a 128K machine gets no cache.
        CMPI.W    #2,MemTop
        BLE.S     jtControl.ctlTCEnb            ; not sufficient memory
        MOVE.L    #tcEntry*maxGCRSectors,D0
        TST.B     hasSuperDrives(A1)
        BPL.S     jtControl.size                ; only GCR disks: 12 sectors
        MOVE.L    #tcEntry*maxMFMSectors,D0     ; an MFM track has 18 sectors
jtControl.size:
        _NewPtrSysClear
        BNE.S     jtControl.ctlTCEnb            ; no memory: no cache and no error
        MOVE.L    A0,tcBuffer(A1)
        CLR.W     tcDrive(A1)                   ; the cache is empty
        ; A fault: the data of the cache stays while it is off, and a write then does not remove its
        ; sectors. If the cache is on again, the next read of them gets the old data.
jtControl.ctlTCEnb:
        TST.L     tcBuffer(A1)
        SNE       tcInstalled(A1)
        BEQ.S     jtControl.good                ; no buffer: always off
        TST.B     D1
        SNE       tcInstalled(A1)
jtControl.good:
        MOVEQ     #0,D0
        BRA.W     DiskDone

;---------------------------------------------------------------------------------------------------
; TCdispose                                                                                 $034956
;
; Releases the buffer of the track cache and gives its size.
;
; In:    A1.L  SonyVars
; Out:   D0.L  number of bytes that are free again, or 0
; Uses:  D0, A0
; Name:  Apple, Sony.a:607
; Apple: Drivers/Sony/Sony.a:607-617
;---------------------------------------------------------------------------------------------------
TCdispose:
        CLR.L     -(SP)                         ; no buffer: 0 bytes
        MOVE.L    tcBuffer(A1),D0
        BEQ.S     TCdispose.exit
        MOVEA.L   D0,A0
        _GetPtrSize
        MOVE.L    D0,(SP)
        _DisposPtr
        CLR.L     tcBuffer(A1)
        CLR.B     tcInstalled(A1)
TCdispose.exit:
        MOVE.L    (SP)+,D0
        RTS
ctlSonyEjc:
        ; The control call eject for a floppy disk (Sony.a:623-719). It first stops the motor and
        ; waits. Then it sets the strobe line LSTRB while the address of the eject signal is on the
        ; control lines.
        ; Before that, it moves the head to track 79, away from the important tracks. The driver of
        ; the first SE does not do this. The 1994 version uses track 40 (Sony.a:635-636).
        ; Most of the 800K drives that came back for repair had damage to the head. There is less
        ; damage if the head moves to the inner tracks (SonyPatches.a:6-8).
        BNE.W     DiskDone                      ; no drive
        ; First move the head to track 79.
        TST.B     diskInPlace(A1,D1.W)
        BLE.S     TCdispose.atTrack             ; no disk
        BSR.W     RWPowerUp                     ; the motor on
        MOVEQ     #79,D6
        BSR.W     Seek_Sony
        BGT.S     TCdispose.atTrack             ; the head is there
        BEQ.S     TCdispose.again               ; the seek had to go to track 0 first: seek again
        BSR.W     Recal                         ; error: go to track 0
        BMI.S     TCdispose.atTrack
TCdispose.again:
        MOVEQ     #79,D6
        BSR.W     Seek_Sony
TCdispose.atTrack:
        BSR.W     InvalTrkCache                 ; if the cache has data of this disk, remove it
        MOVEQ     #0,D0                         ; stop the motor without a delay
        BSR.W     PowerDown
        BSR.W     DiskSelect                    ; but keep the drive selected
        MOVEQ     #dipAdr,D0                    ; is there a disk?
        BSR.W     AdrAndSense
        BPL.S     TCdispose.pulse               ; yes: eject it
        MOVEQ     #0,D0
        BSR.W     PowerDown                     ; no: only stop the motor
        BRA.S     TCdispose.CtlEjtOK
TCdispose.pulse:
        MOVE.W    #2000,D0                      ; wait 200 ms
        BSR.W     WakeUp
        MOVEQ     #ejectHAdr,D0
        BSR.W     AdrDisk
        TST.B     mfmMode(A1)
        BPL.S     TCdispose.iwmOn               ; the registers of the IWM
        MOVE.B    #$FF,wPhase(A0)               ; LSTRB on, with the registers of the SWIM
        BRA.S     TCdispose.isOn
TCdispose.iwmOn:
        TST.B     ph3H(A0)                      ; LSTRB on: the eject starts
TCdispose.isOn:
        TST.B     newIntf(A1,D1.W)
        BMI.S     TCdispose.quick               ; the 800K drive
        MOVE.W    ejectTime(A1),D0              ; a 400K drive: keep LSTRB on for 750 ms
        BSR.W     WakeUp
        TST.B     mfmMode(A1)
        BPL.S     TCdispose.iwmOff
        MOVE.B    #$F7,wPhase(A0)               ; LSTRB off
        BRA.S     TCdispose.CtlEjtOK
TCdispose.iwmOff:
        TST.B     ph3L(A0)
        BRA.S     TCdispose.CtlEjtOK
TCdispose.quick:
        TST.B     mfmMode(A1)                   ; the 800K drive and the SuperDrive
        BPL.S     TCdispose.newDrive
        MOVE.B    #$F7,wPhase(A0)               ; LSTRB off
        BRA.S     TCdispose.out
        ; A pulse is sufficient for the 800K drive. But it must stay selected until the disk is out.
        ; Examine this each 100 ms, 26 times at
        ; most. The SE FDHD does this 16 times.
TCdispose.newDrive:
        TST.B     ph3L(A0)
TCdispose.out:
        MOVEQ     #$19,D3
TCdispose.waitOut:
        MOVE.W    #1000,D0
        BSR.W     WakeUp
        MOVEQ     #dipAdr,D0
        BSR.W     AdrAndSense
        DBMI      D3,TCdispose.waitOut          ; wait while the signal is 0 (disk in place). 1: the disk is out
        MOVEQ     #$A,D0                        ; wait 1 ms more
        BSR.W     WakeUp
TCdispose.CtlEjtOK:
        MOVE.B    ejectWait(A1),diskInPlace(A1,D1.W) ; -4: the VBL task counts this to 0, then looks for a disk again
        MOVEQ     #0,D0
        BRA.W     DiskDone
ctlDCDFmt:
        BNE.W     DiskDone                      ; no drive
        BRA.W     DCDFormatDisk
ctlDCDVer:
        BNE.W     DiskDone                      ; no drive
        BRA.W     DCDVerifyDisk
ctlDCDEjc:
        BNE.W     DiskDone                      ; no drive
        ; There is no disk to eject. Mark the drive as empty, then the driver reads its status again
        ; at the next request.
        CLR.B     diskInPlace(A1,D1.W)
        MOVEQ     #0,D0
        BRA.W     DiskDone
StatusTbl:
        ; The status calls: csCode, offset of the routine.
        DC.W      fmtLstCode,PassportSts-StatusTbl
        DC.W      drvStsCode,DriveStatus-StatusTbl
        DC.W      mfmStsCode,MFMStatus-StatusTbl
        DC.W      0                             ; the end

;---------------------------------------------------------------------------------------------------
; DiskStatus                                                                                $034A5A
;
; The status routine of .Sony. It knows 3 calls: Call 6 gives the list of formats that the disk in
; the drive can have, see PassportSts. Call 8 gives a copy of the first 22 bytes of the variables of
; the drive. The bytes are the track, the flags for write protection, disk, drive and heads, and the
; drive queue element. Then come 2 flags, for the sides of the disk and the new interface, and the
; error count. For an HD20, the last 4 bytes are its size. Call 10 gives 4 flags about MFM:
; SuperDrive, MFM disk, 1440K, SWIM. Each routine gets the result of the drive test in the condition
; codes.
;
; In:    A0.L  the parameter block
; Out:   none. The call ends in DiskDone, with nsDrvErr for a bad drive
;              number, or statusErr for other calls. Call 6 also gives noDriveErr, offLinErr
;              or paramErr
; Uses:  D0-D3, A0-A4, and what the driver and the completion routine change
; Name:  Apple, Sony.a:768
; Apple: Drivers/Sony/Sony.a:768-890
;---------------------------------------------------------------------------------------------------
DiskStatus:
        MOVEQ     #statusErr,D0
        LEA       StatusTbl(PC),A3              ; A3 goes through the table
        MOVEA.L   A3,A4                         ; A4 = the base for the offsets
        BRA.S     DiskStatus.next
DiskStatus.skip:
        ADDQ.W    #2,A3
DiskStatus.next:
        MOVE.W    (A3)+,D2
        BEQ.S     DiskStatus.done               ; the end: not a known call
        CMP.W     csCode(A0),D2
        BNE.S     DiskStatus.skip
        BSR.W     CkDrvNum
        BNE.S     DiskStatus.done               ; a bad drive number
        MOVEQ     #noDriveErr,D0                ; call 6: the result for a drive that is not there. Calls 8 and 10 do not test this, and give no error
        TST.B     installed(A1,D1.W)            ; the condition codes for the routine
        LEA       csParam(A0),A0
        ADDA.W    (A3),A4
        JSR       (A4)                          ; D0 = the result
DiskStatus.done:
        BRA.W     DiskDone
DriveStatus:
        ; Call 8: 11 words of the variables of the drive, from track to driveErrs.
        MOVEQ     #$B,D0                        ; 11 words
        ADDA.W    D1,A1
DiskStatus.copy:
        MOVE.W    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BGT.S     DiskStatus.copy
        RTS                                     ; D0 = 0
PassportSts:
        ; Call 6: the list of formats that the disk can have. csParam has the number of entries in
        ;         the list of the caller, and then the address of the list. Each entry has 2 longs.
        ;         The first is the number of blocks. In the second, bit 31 = the other fields are
        ;         good, bit 30 = the disk has this format now, bit 28 = high density, bits 24-27 =
        ;         sides, bits 16-23 = sectors, bits 0-15 = tracks.
        BLE.S     DiskStatus.test
        MOVEQ     #offLinErr,D0                 ; the driver must know the disk
        CMPI.B    #2,diskInPlace(A1,D1.W)
        BLT.S     DiskStatus.test               ; there is no disk, or no request read it
        MOVEQ     #paramErr,D0
        MOVE.W    (A0),D2                       ; the number of entries
DiskStatus.test:
        BLE.S     DiskStatus.exit               ; 0 or less: an error
        CMPI.W    #firstDCDNum,drive(A1)
        BLT.S     DiskStatus.floppy             ; a floppy drive
        ; An HD20 has one format, with the number of blocks from the drive queue element.
        MOVE.L    driveSize(A1,D1.W),D0         ; the low word is first
        SWAP      D0
        MOVE.W    #1,(A0)+
        MOVEA.L   (A0),A0
        MOVE.L    D0,(A0)+
        MOVE.L    #$40000000,(A0)+              ; only bit 30: this is the format
        BRA.S     DiskStatus.good               ; D0 = 0
DiskStatus.floppy:
        LEA       diskFmtTbl(PC),A2             ; the formats of a 1 MB disk
        MOVEQ     #1,D3                         ; D3 = number of formats: a 400K drive has 1
        MOVEQ     #0,D0                         ; D0 = number of the present format, from 0
        TST.B     sides(A1,D1.W)
        BPL.S     DiskStatus.count              ; a drive with one head
        MOVE.B    twoSideFmt(A1,D1.W),D0        ; $FF = 2 sides
        NEG.B     D0                            ; 1 = 800K, 0 = 400K
        MOVEQ     #2,D3                         ; an 800K drive has 2
        TST.B     mfmDrive(A1,D1.W)
        BPL.S     DiskStatus.count
        MOVEQ     #3,D3                         ; a SuperDrive has 3
        TST.B     mfmDisk(A1,D1.W)
        BPL.S     DiskStatus.count              ; the disk has a GCR format
        MOVEQ     #2,D0                         ; 720K
        TST.B     twoMegFmt(A1,D1.W)
        BPL.S     DiskStatus.count
        LEA       MFMFmtTbl(PC),A2              ; a 2 MB disk: only 1440K
        MOVEQ     #0,D0
        MOVEQ     #1,D3
DiskStatus.count:
        CMP.W     D3,D2                         ; not more than the caller has space for
        BLE.S     DiskStatus.give
        MOVE.W    D3,D2
DiskStatus.give:
        MOVE.W    D2,(A0)+                      ; tell the caller how many
        SUBQ.W    #1,D2
        MOVE.W    D2,D3                         ; the entries count down: D3 = the count at the present format
        SUB.W     D0,D3
        MOVEA.L   (A0),A0                       ; the list of the caller
DiskStatus.entry:
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,D0
        CMP.W     D2,D3
        BNE.S     DiskStatus.store              ; not the present format
        BSET      #30,D0
DiskStatus.store:
        MOVE.L    D0,(A0)+
        DBF       D2,DiskStatus.entry
DiskStatus.good:
        MOVEQ     #0,D0
DiskStatus.exit:
        RTS
diskFmtTbl:
        DC.L      800,$810A0050                 ; 400K: 1 side, 10 sectors on average, 80 tracks
        DC.L      1600,$820A0050                ; 800K: 2 sides
        DC.L      1440,$82090050                ; 720K: 2 sides, 9 sectors
MFMFmtTbl:
        DC.L      2880,$92120050                ; 1440K: 2 sides, 18 sectors, 80 tracks
MFMStatus:
        ; Call 10: one long. The first 3 bytes are mfmDrive, mfmDisk and twoMegFmt, and the last one
        ;          is isSWIM. For an HD20, the first 3 are a part of its type and manufacturer.
        MOVE.L    mfmDrive(A1,D1.W),D0
        MOVE.B    isSWIM(A1),D0
        MOVE.L    D0,(A0)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CkDrvNum                                                                                  $034B4C
;
; Gets the drive number from a parameter block, makes this drive the current drive, and finds its
; variables. It also marks the driver as active. The VBL task then does not touch the hardware. The
; routine compares the number without a sign, thus a negative number is an error. The driver of the
; first SE accepts a negative number (Sony.a:902).
;
; In:    A0.L  the parameter block
; Out:   D0.L  0 or nsDrvErr. The Z flag agrees with it
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive, if there is no error
; Uses:  D0, D1, A1
; Name:  Apple, Sony.a:895
; Apple: Drivers/Sony/Sony.a:895-917
;---------------------------------------------------------------------------------------------------
CkDrvNum:
        MOVEA.L   SonyVars,A1
        ST        active(A1)
        MOVE.W    ioDrvNum(A0),D0
        BEQ.S     CkDrvNum.bad                  ; 0 is not a drive
        CMPI.W    #lastDrvNum,D0
        BHI.S     CkDrvNum.bad                  ; a larger number, or a negative one
        MOVE.W    drive(A1),lastDrive(A1)       ; the drive that the driver or its VBL task used last
        MOVE.W    D0,drive(A1)
        BSR.W     GetDrv1
        MOVEQ     #0,D0
        RTS
CkDrvNum.bad:
        MOVEQ     #nsDrvErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DiskPrime                                                                                 $034B76
;
; The read and write routine of .Sony. It jumps through a RAM vector. A patch or a copy protection
; program can replace the vector.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   none. See jtDiskPrime
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyRWT.a:153
; Apple: Drivers/Sony/SonyRWT.a:153-154
;---------------------------------------------------------------------------------------------------
DiskPrime:
        MOVE.L    jDiskPrime,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtDiskPrime                                                                               $034B7C
;
; Starts a read or a write. This part examines the drive and sees if a disk is in it. The parts of a
; request follow each other: jtDiskPrime, PrepNewDisk and ChkDiskType (only for a new disk),
; CkWrProt, GetTrack (what is necessary from one track), jtReSeek (move the head), OnTrack (read or
; write the sectors). Then GetTrack starts again for the next track. The driver does not use the
; processor during a long wait. It starts a timer and returns to the Device Manager. The timer
; interrupt then continues the request. See jtWakeUp.
;
; In:    A0.L  the parameter block
; Out:   none. The request ends in DiskDone
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyRWT.a:156
; Apple: Drivers/Sony/SonyRWT.a:156-207 (later: also for the SWIM2, but without DCDs)
;---------------------------------------------------------------------------------------------------
jtDiskPrime:
        ORI.W     #viaIntMask,SR                ; no VBL interrupt: the VBL task also uses the drives
        MOVE.W    ioTrap(A0),D3                 ; the trap word shows if this is a read or a write
        BTST      #6,ioPosMode+1(A0)            ; the bit for read-verify
        SNE       DskVerify
        BSR.S     CkDrvNum                      ; finds SonyVars and the variables of the drive
        BNE.W     DiskErr                       ; a bad drive number
        MOVE.W    D3,command(A1)
        MOVEQ     #noDriveErr,D0
        TST.B     installed(A1,D1.W)
        BMI.W     DiskErr                       ; no drive has this number
        TST.B     isSWIM(A1)
        BPL.S     jtDiskPrime.selected          ; an IWM: it has only one set of registers
        BSR.W     SetChipMode                   ; the registers for the disk in this drive
jtDiskPrime.selected:
        BSR.W     DiskSelect
        CMPI.W    #firstDCDNum,drive(A1)
        BGE.W     DCDPrime                      ; a hard disk on the floppy port: a different routine
        ; The user can remove a disk by hand. Thus examine the signal of the drive.
        MOVEQ     #dipAdr,D0
        BSR.W     AdrAndSense
        BPL.S     jtDiskPrime.hasDisk           ; 0: there is a disk
        CLR.B     diskInPlace(A1,D1.W)
        MOVE.B    #$80,wZeroes(A0)              ; the motor bit of the SWIM. This has no effect on an IWM
        TST.B     mtrOff(A0)                    ; release the drive. If not, it makes a noise (SonyRWT.a:202)
        MOVEQ     #offLinErr,D0
        BRA.S     DiskErr
jtDiskPrime.hasDisk:
        CMPI.B    #2,diskInPlace(A1,D1.W)
        BEQ.S     CkWrProt                      ; not a new disk
        CLR.B     mfmDisk(A1,D1.W)              ; try a new disk as GCR first
        TST.B     isSWIM(A1)
        BPL.S     PrepNewDisk                   ; an IWM
        BSR.W     SetChipMode

;---------------------------------------------------------------------------------------------------
; PrepNewDisk                                                                               $034BEA
;
; A part of jtDiskPrime, for the first access to a new disk. It starts the motor, moves the head to
; track 0, waits 0.8 seconds and reads the write protection. The disk is a GCR disk for these steps.
; ChkDiskType then finds the format. After that come the parts for all requests.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  ours, @10 in SonyRWT.a:215
; Apple: Drivers/Sony/SonyRWT.a:217-530
;---------------------------------------------------------------------------------------------------
PrepNewDisk:
        BSR.W     FastPower                     ; motor on. For a read, only a 400K drive does not wait here: MakeSpdTbl waits
        BSR.W     Recal                         ; the head to track 0
        BMI.S     PrepNewDisk.DskImmOff
        BSR.W     MakeSpdTbl                    ; the speed table, or 0.8 s of delay for an 800K drive
        BNE.S     PrepNewDisk.DskImmOff
        MOVEQ     #wrProtAdr,D0
        BSR.W     AdrAndSense
        SPL       writeProt(A1,D1.W)            ; $FF: the disk is write-protected
        CLR.B     twoSideFmt(A1,D1.W)           ; not known yet
        ; There is a fault here. For a new disk, the driver assumes 1 side until a request uses the
        ; first sector. This first request can start at block 12 or higher, on a GCR disk with
        ; 2 sides. Then it uses an incorrect block and gives no error: block 24 for block 12. A
        ; block from 800 gives paramErr.
        MOVE.B    #2,diskInPlace(A1,D1.W)       ; the disk is ready
        BRA.W     ChkDiskType                   ; find the format
CkWrProt:
        ; A write to a protected disk is an error.
        BSR.W     CheckRead                     ; read?
        BEQ.S     PrepNewDisk.RWPower
        MOVE.W    BufTgFBkNum,firstFSeq(A1)     ; the tags of a write have the number of the block in the file: this is the first one
        TST.B     writeProt(A1,D1.W)
        BPL.S     PrepNewDisk.RWPower
        MOVEQ     #wPrErr,D0
DskRWOff:
        ; The ends of a request. After a usual request, the motor stops after 2.5 seconds. Thus the
        ; next request does not have to wait for it. After an error of Recal or
        ; MakeSpdTbl for a new disk, it stops immediately.
        MOVE.W    pwrOffTime(A1),D2
        BRA.S     POffExit
PrepNewDisk.DskImmOff:
        MOVEQ     #0,D2                         ; stop the motor without a delay
POffExit:
        MOVE.W    D0,-(SP)                      ; keep the result
        MOVE.W    D2,D0
        BSR.W     PowerDown
        MOVE.W    (SP)+,D0
DiskErr:
        ANDI.W    #$F8FF,SR                     ; interrupts on
        BRA.W     DiskDone
PrepNewDisk.RWPower:
        MOVE.W    track(A1,D1.W),D6             ; the speed of the track where the head is
        BSR.W     SetSpeed
        BSR.W     RWPowerUp                     ; motor on. If it was off, wait until the speed is correct
GetTrack:
        ; Find the part of the request that is on one track. A0 = the parameter block, A2 = the DCE,
        ; D0 = the number of the first block on the disk.
        MOVEA.L   (A1),A2                       ; diskUnitPtr: the DCE
        MOVEA.L   dCtlQHead(A2),A0
        MOVE.L    dCtlPosition(A2),D0
        MOVEQ     #9,D7                         ; 2^9 = 512 bytes in a block
        LSR.L     D7,D0
        TST.B     mfmDisk(A1,D1.W)
        BMI.W     mGetTrack                     ; an MFM disk: the calculation is not difficult
        MOVEQ     #0,D4                         ; D4 = 0: a disk with one side
        TST.B     twoSideFmt(A1,D1.W)
        BEQ.S     PrepNewDisk.sides
        MOVEQ     #1,D4                         ; 1: with 2 sides. The shifts below multiply by 2
PrepNewDisk.sides:
        MOVEQ     #$64,D2
        LSL.W     #3,D2
        LSL.W     D4,D2                         ; D2 = 800 or 1600 blocks
        CMP.L     D2,D0                         ; is the block on the disk?
        BLT.S     PrepNewDisk.NxtClass
DskParmErr:
        ; A block that is not on the disk, or a request for less than one block.
        MOVEQ     #paramErr,D0
PrepNewDisk.ToDRWOff:
        BRA.S     DskRWOff
        ; A disk has 5 speed classes of 16 tracks, with 12, 11, 10, 9 and 8 sectors on each track.
        ; Start with the last class and go down to the class that has the block.
PrepNewDisk.NxtClass:
        MOVEQ     #7,D3                         ; 7 * 16 blocks, one sector less than the last class
        LSL.W     #4,D3
        LSL.W     D4,D3
        MOVEQ     #$10,D5                       ; one more sector on each track gives 16 more blocks
        LSL.W     D4,D5
PrepNewDisk.nextClass:
        ADD.W     D5,D3                         ; D3 = number of blocks in this class
        SUB.L     D3,D2                         ; D2 = its first block
        CMP.L     D2,D0
        BLT.S     PrepNewDisk.nextClass         ; the block is in a lower class
        ; Go up through the tracks of this class. D5 counts them.
PrepNewDisk.NxtTrack:
        LSR.W     #4,D3                         ; D3 = blocks for one position of the head
        MOVEQ     #-1,D5
PrepNewDisk.nextTrack:
        ADD.W     D3,D2
        ADDQ.W    #1,D5
        CMP.W     D2,D0
        BGE.S     PrepNewDisk.nextTrack
        LSR.W     D4,D3                         ; D3 = sectors on one track and side
        MOVEQ     #$C,D6
        SUB.W     D3,D6                         ; 12 sectors: class 0, 8 sectors: class 4
        LSL.W     #4,D6                         ; 16 tracks in each class
        ADD.W     D6,D5                         ; D5 = the track
        MOVE.L    D4,D6                         ; D6 = side 1, if the disk has 2 sides
        SUB.W     D3,D2                         ; D2 = the first block of the last side
        CMP.L     D2,D0
        BGE.S     gtResume                      ; the block is on that side
        SUB.W     D3,D2                         ; the other side
        MOVEQ     #0,D6                         ; side 0
gtResume:
        ; The code for GCR and MFM. D0 = the block, D2 = the first block of this side, D3 = sectors
        ; on it, D5 = the track, D6 = the side. For MFM: D0 = the sector from 0, D2 = -1, D3 =
        ; sectors + 1. Thus the first sector gets the number 1.
        TST.B     D6
        BEQ.S     PrepNewDisk.place
        BSET      #$B,D5                        ; bit 11 of the track number is the side
        TST.B     sides(A1,D1.W)
        BNE.S     PrepNewDisk.place
        MOVEQ     #twoSideErr,D0                ; a disk with 2 sides in a drive with one head
        BRA.S     PrepNewDisk.ToDRWOff
PrepNewDisk.place:
        MOVE.W    D5,sideTrack(A1)
        SUB.W     D2,D0                         ; D0 = number of the first sector on the track
        SUB.W     D0,D3                         ; D3 = number of sectors from there to the end of the track
        MOVE.W    D0,firstSect(A1)
        ; How many sectors? The request must have a minimum of one full block. If the byte count is
        ; not a multiple of 512, the last part gives paramErr, after the full blocks.
        MOVE.L    ioByteCount(A0),D5
        MOVE.L    ioNumDone(A0),D2
        SUB.L     D2,D5
        LSR.L     D7,D5                         ; D5 = blocks that remain
        BEQ.S     DskParmErr
        CMP.W     D5,D3
        SLT       D6                            ; D6 = $FF: the request continues on the next track
        BLE.S     PrepNewDisk.map
        MOVE.W    D5,D3                         ; the request ends on this track
        ; Make a map with one bit for each necessary sector. The disk turns all the time, thus the
        ; driver takes the sectors in the sequence in which they come.
PrepNewDisk.map:
        MOVEQ     #0,D5
        MOVE.W    D0,D4                         ; D4 = the first sector, for the cache
        MOVE.W    D3,-(SP)
PrepNewDisk.setBit:
        BSET      D0,D5
        ADDQ.W    #1,D0
        SUBQ.W    #1,D3
        BNE.S     PrepNewDisk.setBit
        MOVE.W    (SP)+,D3
        MOVE.L    D5,sectMap(A1)
        MOVEA.L   ioBuffer(A0),A3
        ADDA.L    D2,A3                         ; A3 = where the first sector goes in the buffer of the caller
        MOVE.L    A3,diskBuffer(A1)
        LSR.L     D7,D2
        MOVE.W    D2,fBlksDone(A1)              ; blocks before this track
        MOVE.B    recalInit(A1),recalCnt(A1)
        ; The track cache. It keeps one track. A read can put a sector that goes by the head into
        ; it, if the request does not use that sector.
        CLR.B     tcRdEnable(A1)
        BSR.W     CheckRead
        BEQ.S     PrepNewDisk.readCache         ; a read
        BSR.W     CacheValid                    ; does the cache have this track?
        BNE.S     PrepNewDisk.toReSeek
        MOVE.L    D5,D0                         ; a write: remove the new sectors from the cache
        NOT.L     D0
        AND.L     D0,tcSectMap(A1)
PrepNewDisk.toReSeek:
        BRA.W     ReSeek
PrepNewDisk.readCache:
        TST.B     DskVerify                     ; read-verify must read the disk
        BNE.S     PrepNewDisk.toReSeek
        BSR.W     CacheValid
        BNE.W     PrepNewDisk.rdCacheNV         ; the cache does not have this track
        MOVE.L    D5,D2
        AND.L     tcSectMap(A1),D2              ; D2 = the necessary sectors that are in the cache
        BEQ.W     PrepNewDisk.rc_Cont           ; none
        MOVEQ     #2,D7
        ASL.L     #8,D7                         ; D7 = 512
        MOVE.W    D4,D0
        TST.B     mfmDisk(A1,D1.W)
        BPL.S     PrepNewDisk.offset            ; a GCR disk: the first sector is 0
        SUBQ.W    #1,D0                         ; an MFM disk: the first sector is 1
PrepNewDisk.offset:
        MULU.W    #tcEntry,D0
        MOVEA.L   tcBuffer(A1),A4
        ADDA.W    D0,A4                         ; A4 = the first sector in the cache: 12 bytes of tags, then 512 of data
        ; Move each sector from the cache to the caller.
PrepNewDisk.rc_Loop:
        BTST      D4,D2
        BEQ.S     PrepNewDisk.skip
        BCLR      D4,D5                         ; not necessary from the disk
        MOVEM.L   A0-A1,-(SP)
        TST.L     tagBufPtr(A1)
        BEQ.S     PrepNewDisk.lowMem            ; no tag buffer
        MOVE.W    D4,D0
        SUB.W     firstSect(A1),D0
        ADD.W     fBlksDone(A1),D0              ; number of the block in this request
        MULU.W    #tcEntry-512,D0
        MOVEA.L   tagBufPtr(A1),A1
        ADDA.L    D0,A1
        BRA.S     PrepNewDisk.moveTags
PrepNewDisk.lowMem:
        LEA       BufTgFNum,A1
PrepNewDisk.moveTags:
        MOVEA.L   A4,A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   A3,A1
        MOVE.L    D7,D0
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        ADDQ.W    #1,tcNumUsed(A1)
        ADD.L     D7,dCtlPosition(A2)
        ADD.L     D7,ioNumDone(A0)
PrepNewDisk.skip:
        ADDA.L    D7,A3
        ADDA.L    D7,A4
        ADDA.W    #tcEntry-512,A4
        ADDQ.W    #1,D4
        SUBQ.W    #1,D3
        BNE.S     PrepNewDisk.rc_Loop
        MOVE.L    D5,sectMap(A1)
        BNE.S     PrepNewDisk.rc_Cont           ; some sectors must come from the disk
        MOVE.L    ioNumDone(A0),D0
        CMP.L     ioByteCount(A0),D0
        BLT.W     GetTrack                      ; go to the next track
        MOVEQ     #0,D0                         ; all done, and this track did not use the disk
        BRA.W     DskRWOff
PrepNewDisk.rc_Cont:
        BSR.S     TCRdEnbChk                    ; on the last track of a synchronous read, the cache gets the other sectors
        BRA.S     ReSeek
PrepNewDisk.rdCacheNV:
        BSR.S     TCRdEnbChk                    ; the cache does not have this track
        BNE.S     ReSeek                        ; do not use the cache
        MOVE.W    drive(A1),tcDrive(A1)         ; start the cache for this track
        MOVE.W    sideTrack(A1),tcSideTrack(A1)
        CLR.L     tcSectMap(A1)                 ; it has no sector
        BRA.S     ReSeek

;---------------------------------------------------------------------------------------------------
; TCRdEnbChk                                                                                $034DE0
;
; Calculates if the sectors that go by the head must go into the track cache. They do this only for
; a synchronous request, on its last track.
;
; In:    D6.B  0 = the request ends on this track
;        A1.L  SonyVars
; Out:   Z flag  1 = use the cache. tcRdEnable has the same result
; Uses:  D6
; Name:  Apple, SonyRWT.a:534
; Apple: Drivers/Sony/SonyRWT.a:534-543
;---------------------------------------------------------------------------------------------------
TCRdEnbChk:
        TST.B     tcInstalled(A1)
        BEQ.S     TCRdEnbChk.off                ; off or no cache
        BTST      #asyncTrpBit,command(A1)      ; bit 10 of the trap word. BTST uses it as bit 2 of the high byte
        BNE.S     TCRdEnbChk.set
        TST.B     D6
TCRdEnbChk.set:
        SEQ       tcRdEnable(A1)                ; SEQ does not change the flags
        RTS
TCRdEnbChk.off:
        MOVEQ     #1,D6                         ; makes the Z flag 0
        BRA.S     TCRdEnbChk.set

;---------------------------------------------------------------------------------------------------
; CacheValid                                                                                $034DFA
;
; Examines if the track cache has the current track.
;
; In:    A1.L  SonyVars
; Out:   Z flag  1 = yes
; Uses:  D0
; Name:  Apple, SonyRWT.a:547
; Apple: Drivers/Sony/SonyRWT.a:547-559
;---------------------------------------------------------------------------------------------------
CacheValid:
        TST.B     tcInstalled(A1)
        BEQ.S     CacheValid.no                 ; off or no cache
        MOVE.W    tcDrive(A1),D0
        BEQ.S     CacheValid.no                 ; the cache is empty
        CMP.W     drive(A1),D0
        BNE.S     CacheValid.no
        MOVE.W    sideTrack(A1),D0
        SUB.W     tcSideTrack(A1),D0
        BEQ.S     CacheValid.exit
CacheValid.no:
        MOVEQ     #-1,D0
CacheValid.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; ReSeek                                                                                    $034E1A
;
; Goes to jtReSeek through a RAM vector.
;
; In:    A1.L  SonyVars
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyRWT.a:578
; Apple: Drivers/Sony/SonyRWT.a:578-579
;---------------------------------------------------------------------------------------------------
ReSeek:
        MOVE.L    jReSeek,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtReSeek                                                                                  $034E20
;
; Moves the head to the track in sideTrack, and then reads or writes the necessary sectors of that
; track. For a 400K drive, it first measures the speed of the disk and corrects it, if the last test
; was 4 minutes before or more. A class with a new speed code also gets this test.
;
; In:    A1.L  SonyVars: sideTrack, sectMap, firstSect, diskBuffer, fBlksDone
;        D1.W  offset of the variables of the drive
; Out:   none. The request continues with GetTrack or ends in DiskDone
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyRWT.a:581
; Apple: Drivers/Sony/SonyRWT.a:581-848 (there without the speed test)
;---------------------------------------------------------------------------------------------------
jtReSeek:
        MOVE.B    badSpdInit(A1),badSpdCnt(A1)
jtReSeek.ReSeek1:
        MOVE.W    sideTrack(A1),D6
        BSR.W     Seek_Sony                     ; move the head and set the speed
        BMI.S     jtReSeek.toDoRecal            ; error
        MOVE.B    readErrInit(A1),readErrCnt(A1)
        TST.B     newIntf(A1,D1.W)
        BMI.S     OnTrack                       ; an 800K drive controls its speed
        ; A 400K drive. The speed table has 8 bytes for each speed class: the speed code, the change
        ; of the code for 2 % of speed, and the time of the last test. Do the test again after 4
        ; minutes.
        LSR.W     #4,D6
        LSL.W     #3,D6                         ; 16 tracks in a class, 8 bytes in an entry
        LEA       trkSpeedTbl(A1,D1.W),A2
        LEA       tSTblTicks(A2,D6.W),A2
        MOVE.L    Ticks,D2
        MOVE.L    (A2),D0                       ; the last test
        BEQ.S     jtReSeek.test                 ; 0: measure the speed
        SUB.L     D2,D0
        NEG.L     D0
        CMP.L     ckDelta(A1),D0
        BLT.S     OnTrack                       ; the last test was less than 4 minutes before
jtReSeek.test:
        MOVE.L    D2,(A2)                       ; write the new time
        LEA       jtReSeek.measured(PC),A3      ; GetFreq1 returns through A3
        BRA.W     GetFreq1                      ; D4 = the speed
jtReSeek.measured:
        BMI.S     jtReSeek.toDoRecal            ; no speed pulses
        MOVE.W    -(A2),D0                      ; D0 = the change of the code
        LEA       SpdLimits(PC),A0              ; 2 words for each class: the largest and the smallest speed
        LSR.W     #1,D6
        ADDA.W    D6,A0
        CMP.W     (A0)+,D4
        BGT.S     jtReSeek.adjust               ; too fast: a smaller code
        NEG.W     D0
        CMP.W     (A0),D4
        BGT.S     OnTrack                       ; in the limits
jtReSeek.adjust:
        SUB.W     D0,-(A2)                      ; too slow: a larger code, because D0 is negative
        CLR.L     tSTblTicks(A2)                ; measure again
        ADDQ.W    #1,spdAdjCnt(A1,D1.W)
        SUBQ.B    #1,badSpdCnt(A1)
        BPL.S     jtReSeek.ReSeek1              ; seek again. The head is on the track, thus this only sets the new speed
        MOVEQ     #spdAdjErr,D0
jtReSeek.toDoRecal:
        BRA.W     DoRecal
OnTrack:
        ; The head is on the track. Read the address of the next sector that comes. RdAddrSetup
        ; gives D1 = side and track, D2 = sector, D3 = format byte. It also turns the interrupts
        ; off.
        MOVE.B    wrgSectInit(A1),wrgSectCnt(A1)
OnTrack1:
        MOVE.W    D1,D6                         ; D6 = offset of the variables of the drive
        BSR.W     xRdAddrSetup
        BMI.W     AdrDtaErr
        CMP.W     sideTrack(A1),D1
        BNE.W     WrgSideTrk                    ; the head is on a different track
        MOVE.W    D2,curSector(A1)
        MOVE.W    D2,TagData                    ; WrData writes the sector number from here
        MOVE.L    sectMap(A1),D0
        BTST      D2,D0
        BNE.W     jtReSeek.OTSetUp              ; this sector is necessary
        ; The request does not use this sector. Read it into the track cache, if tcRdEnable is on
        ; and the cache does not have it.
        TST.B     tcRdEnable(A1)
        BEQ.W     WrgSectAdr
        MOVE.L    tcSectMap(A1),D0
        BTST      D2,D0
        BNE.W     WrgSectAdr                    ; it is in the cache
        ; If a program has replaced the vector jRdData, do not use the cache. Copy protection does
        ; this (SonyRWT.a:654-656). The driver of 1986 has the cache, but not this test.
        LEA       xjtRdData(PC),A0
        CMPA.L    jRdData,A0
        SNE       tcRdEnable(A1)
        BNE.W     WrgSectAdr
        MOVE.W    D2,D1
        TST.B     mfmDisk(A1,D6.W)
        BPL.S     jtReSeek.inBuf
        SUBQ.W    #1,D2                         ; the sectors of an MFM disk start with 1
jtReSeek.inBuf:
        MULU.W    #tcEntry,D2
        MOVEA.L   tcBuffer(A1),A0
        ADDA.L    D2,A0
        ADDA.W    #tcEntry-512,A0               ; the data comes after the tags
        BSR.W     xRdData                       ; read the data
        BSR.W     GetDrv1                       ; the read changed A1 and D1
        MOVE.W    D1,D6                         ; D6 = the offset, as before
        TST.W     D0                            ; the result of the read
        SPL       tcRdEnable(A1)                ; after an error, no more cache for this track
        BMI.S     jtReSeek.polled               ; ignore the error: copy protection can make a bad sector (SonyRWT.a:679)
        ADDQ.W    #1,tcNumCached(A1)
        MOVE.W    curSector(A1),D2
        MOVEA.L   tcBuffer(A1),A0
        MOVE.W    D2,D1
        TST.B     mfmDisk(A1,D6.W)
        BPL.S     jtReSeek.tagsAt
        SUBQ.W    #1,D1                         ; the sectors of an MFM disk start with 1
jtReSeek.tagsAt:
        MULU.W    #tcEntry,D1
        ADDA.L    D1,A0
        LEA       BufTgFNum,A2                  ; the tags
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    tcSectMap(A1),D4
        BSET      D2,D4                         ; the cache has this sector
        MOVE.L    D4,tcSectMap(A1)
        ; If bit 7 of IntFlag is 0, AppleTalk did not receive all its data, because the interrupts
        ; were off too long. Then wait for the time of one sector, with the interrupts on.
jtReSeek.polled:
        BSET      #7,IntFlag
        BNE.S     jtReSeek.noWait               ; AppleTalk has no problem
        MOVE.W    sectTime(A1),D0
        TST.B     mfmDisk(A1,D6.W)
        BPL.S     jtReSeek.wait
        MOVEQ     #mfmSectTime,D0               ; 7.5 ms on an MFM disk, but WakeSetUp makes this 7 ms
jtReSeek.wait:
        BSR.W     WakeSetUp                     ; start the timer first
        BSR.W     EmptyPD                       ; then give the serial data to its driver
        BSR.W     WakeGo                        ; return and wait for the timer
        BRA.S     jtReSeek.toOnTrack
jtReSeek.noWait:
        BSR.W     EmptyPD
        ANDI.W    #$F8FF,SR
jtReSeek.toOnTrack:
        BRA.W     OnTrack
        ; The request uses this sector. The format byte shows if the disk has 2 sides: $22, or $02
        ; for one side.
jtReSeek.OTSetUp:
        CMPI.B    #$1F,D3
        SGT       twoSideFmt(A1,D6.W)
        SUB.W     firstSect(A1),D2              ; D2 = position of the sector in this part of the request
        MOVE.W    D2,D1
        ASL.L     #8,D1
        ADD.L     D1,D1                         ; * 512
        ADD.L     diskBuffer(A1),D1             ; A0 = where the data goes or comes from
        MOVEA.L   D1,A0
        MOVE.W    fBlksDone(A1),D1
        ADD.W     D2,D1                         ; number of the block in this request
        MOVE.W    D1,D0
        ADD.W     D1,D1
        ADD.W     D0,D1                         ; * 3
        ASL.W     #2,D1                         ; * 12: the offset in the tag buffer
        MOVE.W    D1,tagBufOS(A1)
        BSR.W     CheckRead
        BEQ.S     jtReSeek.OTRead               ; a read
        MOVE.L    tagBufPtr(A1),D3
        BEQ.S     jtReSeek.makeTag              ; no tag buffer
        MOVEA.L   D3,A1
        ADDA.W    D1,A1
        LEA       BufTgFNum,A2                  ; write the tags of the caller
        MOVE.L    (A1)+,(A2)+
        MOVE.L    (A1)+,(A2)+
        MOVE.L    (A1)+,(A2)+
        BRA.S     jtReSeek.write
jtReSeek.makeTag:
        ADD.W     firstFSeq(A1),D0              ; write a tag with the block number in the file
        MOVE.W    D0,BufTgFBkNum
jtReSeek.write:
        BSR.W     SonyWrData
        BMI.W     AdrDtaErr
        BRA.S     jtReSeek.gotSect
jtReSeek.OTRead:
        BSR.W     xRdData                       ; the tags go to BufTgFNum
        BMI.W     AdrDtaErr
        MOVEA.L   SonyVars,A1
        MOVE.L    tagBufPtr(A1),D0
        BEQ.S     jtReSeek.gotSect
        MOVEA.L   D0,A0
        ADDA.W    tagBufOS(A1),A0
        LEA       BufTgFNum,A2                  ; also give the tags to the caller
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        ; The sector is done. Update the counts.
jtReSeek.gotSect:
        BSR.W     GetDrv1
        MOVE.L    sectMap(A1),D4
        MOVE.W    curSector(A1),D2
        BCLR      D2,D4
        MOVE.L    D4,sectMap(A1)
        MOVEA.L   (A1),A2                       ; diskUnitPtr: the DCE
        MOVEA.L   dCtlQHead(A2),A0
        MOVEQ     #2,D3
        ASL.L     #8,D3                         ; 512
        ADD.L     D3,dCtlPosition(A2)
        ADD.L     D3,ioNumDone(A0)
        MOVE.L    ioByteCount(A0),D3
        SUB.L     ioNumDone(A0),D3              ; D3 = bytes that remain
        ; How long to wait before the next sector. After a read, do not wait: the next sector can be
        ; the next one on the track. After the last write on a track, wait until the erase head is
        ; off (SonyRWT.a:800). The code asks for 700 microseconds, but the minimum of WakeSetUp is 1
        ; ms. After a different write there is no wait, because each drive has the new interface.
        ; The SE FDHD waits for one sector on a GCR disk. If AppleTalk did not receive all its data,
        ; wait for one sector.
        BSET      #7,IntFlag
        BEQ.S     jtReSeek.waitSect             ; AppleTalk did not receive all its data
        BSR.S     CheckRead
        BEQ.S     jtReSeek.noDelay              ; a read
        TST.L     D4                            ; are there more sectors on this track?
        BNE.S     jtReSeek.moreWr
        BSR.S     EmptyPD
        MOVEQ     #7,D0                         ; 700 microseconds, but WakeSetUp makes this 1 ms
        BSR.W     WakeUp
        BRA.S     jtReSeek.next
jtReSeek.moreWr:
        TST.B     newIntf(A1,D1.W)
        BMI.S     jtReSeek.noDelay              ; the new interface: no wait
jtReSeek.waitSect:
        MOVE.W    sectTime(A1),D0
        TST.B     mfmDisk(A1,D1.W)
        BPL.S     jtReSeek.wait2
        MOVEQ     #mfmSectTime,D0               ; 7.5 ms on an MFM disk, but WakeSetUp makes this 7 ms
jtReSeek.wait2:
        BSR.W     WakeSetUp                     ; start the timer first
        BSR.S     EmptyPD
        BSR.W     WakeGo
        BRA.S     jtReSeek.next
jtReSeek.noDelay:
        BSR.S     EmptyPD
        ANDI.W    #$F8FF,SR
jtReSeek.next:
        MOVE.L    D4,D0
        BNE.W     OnTrack                       ; more sectors on this track
        TST.L     D3
        BGT.W     GetTrack                      ; more tracks
        TST.B     twoSideFmt(A1,D1.W)
        BEQ.S     ToDskRWOff
        TST.B     sides(A1,D1.W)
        BNE.S     ToDskRWOff
        MOVEQ     #twoSideErr,D0                ; all data is good, but this drive cannot read side 1 of the disk
ToDskRWOff:
        BRA.W     DskRWOff

;---------------------------------------------------------------------------------------------------
; CheckRead                                                                                 $035066
;
; Shows if the current request is a read.
;
; In:    A1.L  SonyVars
; Out:   Z flag  1 = read
; Uses:  none
; Name:  Apple, SonyRWT.a:850
; Apple: Drivers/Sony/SonyRWT.a:850-851
;---------------------------------------------------------------------------------------------------
CheckRead:
        CMPI.B    #aRdCmd,command+1(A1)         ; the low byte of the trap word _Read
        RTS

;---------------------------------------------------------------------------------------------------
; EmptyPD                                                                                   $03506E
;
; Gives the serial data that came during a disk access to the serial driver.
;
; The interrupts are off while the driver reads or writes a sector. During that time it polls the
; SCC and puts each byte that it receives on the stack. PollStack has the stack address from before.
; If the serial driver has a routine in PollProc, this routine calls it with those bytes on the
; stack. If not, it removes the bytes. The routine of the serial driver, PollDtaIn, also changes A2
; and A3.
;
; In:    PollStack, PollProc
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D1, A1, A4, and what the routine in PollProc changes, but not D0, D2, D3 and A0
; Name:  Apple, SonyRWT.a:859
; Apple: Drivers/Sony/SonyRWT.a:859-936 (with the error parts)
;---------------------------------------------------------------------------------------------------
EmptyPD:
        MOVEA.L   (SP)+,A4                      ; the bytes are below the return address. Thus keep it in a register
        PEA       EmptyPD.afterProc(PC)         ; PollProc returns to this address
        MOVE.L    PollProc,-(SP)
        BEQ.S     EmptyPD.noProc                ; no routine
        MOVEA.L   SonyVars,A1
        MOVEM.L   D0/D2-D3/A0/A4,saveRegs(A1)
        RTS                                     ; jump to PollProc
EmptyPD.afterProc:
        BSR.W     GetDrv1
        MOVEM.L   saveRegs(A1),D0/D2-D3/A0/A4
        JMP       (A4)
EmptyPD.noProc:
        MOVEA.L   PollStack,SP                  ; remove all the bytes, and the 2 longs from above
        BSR.W     GetDrv1
        JMP       (A4)
AdrDtaErr:
        ; The errors of OnTrack. D0 is the error code. After an error in an address or in data, try
        ; the next sector that comes. After 9 errors, move the head to track 0 and try again. A
        ; write does not try again: it moves the head after the first error, because a small
        ; distance from the track can be the cause.
        ; There is a fault here. The test of recalCnt is there to give a write 8 more tries after
        ; the last move to track 0 (SonyRWT.a:890). But recalCnt is 2 at the start of a track and 1
        ; after DoRecal, and at 0 the request ends. Thus this test never finds 0. A write ends with
        ; an error at the second bad sector, and a read ends at bad sector 18. The test came with
        ; the driver of 1986. In that of 1985, a write has as many tries as a read.
        BSR.S     EmptyPD
        ANDI.W    #$F8FF,SR
        ADDQ.W    #1,diskErrs(A1)
        ADDQ.W    #1,driveErrs(A1,D1.W)
        TST.B     recalCnt(A1)
        BEQ.S     EmptyPD.retry
        BSR.S     CheckRead
        BNE.S     DoRecal                       ; a write: move the head
EmptyPD.retry:
        SUBQ.B    #1,readErrCnt(A1)
        BPL.W     OnTrack
        BRA.S     DoRecal
WrgSectAdr:
        ; This sector is not necessary. Wait while it goes by the head. The time for an MFM disk is
        ; the same with 9 and with 18 sectors on a track. The other programs get this time.
        MOVEA.L   SonyVars,A1
        MOVE.W    sectTime(A1),D0
        TST.B     mfmDisk(A1,D6.W)
        BPL.S     EmptyPD.wait
        MOVEQ     #mfmSectTime,D0               ; 7.5 ms on an MFM disk, but WakeSetUp makes this 7 ms
EmptyPD.wait:
        BSR.W     WakeSetUp
        BSR.S     EmptyPD
        BSR.W     WakeGo
        ADDQ.L    #1,RndSeed                    ; a random number: the number of sectors that went by
        MOVEQ     #sectNFErr,D0                 ; the error, if this was the last try
        SUBQ.B    #1,wrgSectCnt(A1)
        BMI.S     DoRecal                       ; 65 incorrect sectors: the necessary one is not on the track
        BRA.W     OnTrack1
WrgSideTrk:
        BSR.S     EmptyPD
        MOVEQ     #seekErr,D0
DoRecal:
        ; Move the head to track 0 and start again with this track. This occurs one time for each
        ; track. At problem number 2, the request ends with the error in D0.
        ANDI.W    #$F8FF,SR                     ; interrupts on
        SUBQ.B    #1,recalCnt(A1)
        BLE.S     GiveUpRW
        BSR.W     Recal
        BMI.S     GiveUpRW
        BSR.W     MakeSpdTbl                    ; wait 0.8 s. Only a 400K drive gets a new speed table
        BPL.W     ReSeek
GiveUpRW:
        BRA.W     ToDskRWOff
DrvVarOS:
        ; The offsets of the variables of each drive in SonyVars, for the physical drives 1 to 5.
        DC.W      drive1                        ; internal drive, the lower one in an SE
        DC.W      drive2                        ; upper internal drive of an SE
        DC.W      drive3                        ; external floppy drive
        DC.W      drive4                        ; DCD 1
        DC.W      drive5                        ; DCD 2
        ; Dead code: no routine in this ROM uses it. It is the same as GetDrive, but the drive number
        ; in SonyVars is that of the physical drive. Apple calls it GetRDrive (SonyUtil.a:200-204).
GetRDrive:
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2
        BSR.S     GetDrv2
        MOVE.W    DrvVarOS-2(PC,D1.W),D1
        RTS

;---------------------------------------------------------------------------------------------------
; GetDrive                                                                                  $035122
;
; Gives the 4 registers that most routines of the driver use. It continues into GetDrv1.
;
; In:    SonyVars: drive
; Out:   A0.L  the IWM, the disk controller
;        A1.L  SonyVars
;        A2.L  the VIA
;        D1.W  offset of the variables of the current drive in SonyVars
; Uses:  D1, A0-A2
; Name:  Apple, SonyUtil.a:208
; Apple: Drivers/Sony/SonyUtil.a:208-223
;---------------------------------------------------------------------------------------------------
GetDrive:
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2

;---------------------------------------------------------------------------------------------------
; GetDrv1                                                                                   $03512A
;
; Finds the variables of the current drive. The table driveXlat changes the drive number to the
; number of the physical drive. The table DrvVarOS then gives the offset.
;
; In:    SonyVars: drive
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D1, A1
; Name:  Apple, SonyUtil.a:211
; Apple: Drivers/Sony/SonyUtil.a:211-215 (there without driveXlat)
;---------------------------------------------------------------------------------------------------
GetDrv1:
        BSR.S     GetDrv2
        LEA       driveXlat(A1),A1
        MOVE.W    0(A1,D1.W),D1                 ; the physical drive
        MOVEA.L   SonyVars,A1                   ; the table gave A1 a different value
        ADD.W     D1,D1
        MOVE.W    DrvVarOS-2(PC,D1.W),D1        ; -2, because drive 0 is not in the table
        RTS

;---------------------------------------------------------------------------------------------------
; GetDrv2                                                                                   $035140
;
; Gets the number of the current drive as an offset into a table of words. DiskOpen uses drive 6 for
; its passThru test. The routine changes this number to 5.
;
; Out:   A1.L  SonyVars
;        D1.W  2 * the drive number
; Uses:  D1, A1
; Name:  Apple, SonyUtil.a:217
; Apple: Drivers/Sony/SonyUtil.a:217-223
;---------------------------------------------------------------------------------------------------
GetDrv2:
        MOVEA.L   SonyVars,A1
        MOVE.W    drive(A1),D1
        CMPI.W    #lastDrvNum,D1
        BLS.S     GetDrv2.GetDrv3               ; without a sign, thus a negative number also becomes 5
        MOVEQ     #lastDrvNum,D1
GetDrv2.GetDrv3:
        ADD.W     D1,D1
        RTS

;---------------------------------------------------------------------------------------------------
; AdrDisk                                                                                   $035154
;
; Puts the address of a drive signal on the 4 control lines of the drive. The 4 bits of the
; address select 1 of 16 signals to read, or a command. Only some addresses have a command.
;
; CA0, CA1 and CA2 come from the IWM. A read of one IWM address sets a line to 1, and a read of a
; different address sets it to 0. The data of the read has no function. The line SEL comes from the
; VIA, where it also selects the head.
;
; SEL must change from 1 to 0 only while CA0 and CA1 are 1 (SonyUtil.a:249). Thus the routine
; first sets these 2 lines.
;
; In:    D0.W  the address: bit 3 = CA1, bit 2 = CA0, bit 1 = SEL, bit 0 = CA2
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:244
; Apple: Drivers/Sony/SonyUtil.a:242-279
;---------------------------------------------------------------------------------------------------
AdrDisk:
        BSR.S     GetDrive
        TST.B     mfmMode(A1)
        BMI.W     mAdrDisk                      ; the registers of the SWIM: a different way
        TST.B     ph0H(A0)                      ; CA0 = 1
        TST.B     ph1H(A0)                      ; CA1 = 1
        LSR.B     #1,D0                         ; bit 0
        BCC.S     AdrDisk.ca2Low
        TST.B     ph2H(A0)                      ; CA2 = 1
        BRA.S     AdrDisk.sel
AdrDisk.ca2Low:
        TST.B     ph2L(A0)                      ; CA2 = 0
AdrDisk.sel:
        LSR.B     #1,D0                         ; bit 1
        BCC.S     AdrDisk.selLow
        BSET      #vHeadSel,vBufD(A2)
        BRA.S     AdrDisk.ca0
AdrDisk.selLow:
        BCLR      #vHeadSel,vBufD(A2)
AdrDisk.ca0:
        LSR.B     #1,D0                         ; bit 2
        BCS.S     AdrDisk.ca1
        TST.B     (A0)                          ; CA0 = 0
AdrDisk.ca1:
        LSR.B     #1,D0                         ; bit 3
        BCS.S     AdrDisk.exit
        TST.B     ph1L(A0)                      ; CA1 = 0
AdrDisk.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; AdrAndSense                                                                               $035196
;
; Selects a signal of the drive and reads it. It continues into Sense.
;
; In:    D0.W  address of the signal, see AdrDisk
; Out:   D0.B, N flag  bit 7 is the signal. Most signals are active when it is 0
;        A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:281
; Apple: Drivers/Sony/SonyUtil.a:281-293
;---------------------------------------------------------------------------------------------------
AdrAndSense:
        BSR.S     AdrDisk

;---------------------------------------------------------------------------------------------------
; Sense                                                                                     $035198
;
; Reads the signal that AdrDisk selected. The IWM gives it in bit 7 of its status register. If the
; chip has the registers of the SWIM, mSense does the work.
;
; In:    A0.L  the disk chip
;        A1.L  SonyVars
; Out:   D0.B, N flag  bit 7 is the signal
; Uses:  D0
; Name:  Apple, SonyUtil.a:282
; Apple: Drivers/Sony/SonyUtil.a:282-293
;---------------------------------------------------------------------------------------------------
Sense:
        TST.B     mfmMode(A1)                   ; the registers of the SWIM?
        BMI.W     mSense
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; no interrupt while the IWM is in status mode
        TST.B     q6H(A0)                       ; status mode
        MOVE.B    q7L(A0),D0
        TST.B     q6L(A0)                       ; back to read mode
        MOVE.W    (SP)+,SR
        TST.B     D0                            ; the flags for the caller
        RTS

;---------------------------------------------------------------------------------------------------
; AdrAndStrb                                                                                $0351B8
;
; Selects a command of the drive and sends it. It continues into Pulse.
;
; In:    D0.W  address of the command, see AdrDisk
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:295
; Apple: Drivers/Sony/SonyUtil.a:295-309
;---------------------------------------------------------------------------------------------------
AdrAndStrb:
        BSR.S     AdrDisk

;---------------------------------------------------------------------------------------------------
; Pulse                                                                                     $0351BA
;
; Sends the command that AdrDisk selected. The strobe line LSTRB (phase 3 of the disk chip) goes to
; 1 and back to 0. If the chip has the registers of the SWIM, mPulse does the work.
;
; In:    A0.L  the disk chip
;        A1.L  SonyVars
; Uses:  none
; Name:  Apple, SonyUtil.a:296
; Apple: Drivers/Sony/SonyUtil.a:296-309
;---------------------------------------------------------------------------------------------------
Pulse:
        TST.B     mfmMode(A1)                   ; the registers of the SWIM?
        BMI.W     mPulse
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; no interrupt can make the pulse longer
        TST.B     ph3H(A0)
        NOP                                     ; the pulse must have a minimum length
        NOP
        TST.B     ph3L(A0)
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; CkDCDExist                                                                                $0351D8
;
; Examines if the selected drive is a DCD, a hard disk on the floppy port. It reads 3 signals. On a
; DCD, the addresses 13 and 9 read 1 and the address 5 reads 0. A floppy drive reads 0 at address
; 13. If there is no drive, all 3 read 1.
;
; In:    SonyVars: drive. The drive must be selected
; Out:   D0.B, N flag  N = 0: there is a DCD. N = 1: there is none
;        A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:28. Only a change note there has the name, not the code
; Doc:   Apple, Directly Connected Disks Specification 1.2a (May 1985), section II, states 5 to 7
;---------------------------------------------------------------------------------------------------
CkDCDExist:
        MOVEQ     #drvExstAdr,D0
        BSR.S     AdrAndSense
        BPL.S     CkDCDExist.none               ; 0: this is a floppy drive
        TST.B     (A0)                          ; CA0 = 0: address 9, sidesAdr
        BSR.S     Sense
        BPL.S     CkDCDExist.none               ; 0: no DCD
        TST.B     ph0H(A0)
        TST.B     ph1L(A0)                      ; address 5, dcdExist
        BSR.S     Sense
        BRA.S     CkDCDExist.exit               ; the result is that of the last signal
CkDCDExist.none:
        MOVEQ     #-1,D0
CkDCDExist.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SetSpeed                                                                                  $0351F4
;
; Sets the disk speed for a track. Only a 400K drive uses the result, and the driver does not accept
; such a drive (xCkIntf). The first SE controls its speed with a signal of variable pulse width. The
; outer tracks have more sectors, and the disk turns slower there. The driver has the code of the
; first SE, but on a Classic xPWMStore does not write the values.
;
; A change of the motor speed is not immediate. The routine adds the time for it to wait in
; SonyVars. WaitReady then waits for this time.
;
; In:    D6.W  the track
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, A0, A1
; Name:  Apple, SonyUtil.a:155. Only the name is in the 1994 source
; Doc:   Guide to the Macintosh Family Hardware, chapter 9, "Compatibility with single-sided disk
;        drives", and chapter 2, "Disk-speed control" and "IWM and SWIM"
;---------------------------------------------------------------------------------------------------
SetSpeed:
        BSR.W     GetDrv1
        MOVE.W    D6,D2
        LSR.W     #4,D2                         ; 16 tracks in a speed class
        LSL.W     #3,D2                         ; 8 bytes in an entry of the speed table
        ADD.W     D1,D2
        MOVE.W    trkSpeedTbl(A1,D2.W),D2       ; D2 = the speed code
        TST.B     newIntf(A1,D1.W)
        BMI.S     SetSpeed.zero                 ; an 800K drive controls its speed: code 0
        TST.W     D2
        BPL.S     SetSpeed.limit
SetSpeed.zero:
        MOVEQ     #0,D2
SetSpeed.limit:
        CMPI.W    #maxSpdCode,D2
        BLE.S     SetSpeed.change
        MOVE.W    #maxSpdCode,D2
SetSpeed.change:
        MOVE.W    PWMValue,D0                   ; the current code
        BPL.S     SetSpeed.known
        MOVE.W    pwrOnTime(A1),D0              ; it is not known: wait as for a motor that starts
        BRA.S     SetSpeed.addWait
SetSpeed.known:
        SUB.W     D2,D0
        BEQ.W     GetDrv1                       ; the same speed: no change and no wait
        BPL.S     SetSpeed.positive
        NEG.W     D0                            ; D0 = the difference
SetSpeed.positive:
        LSL.W     #5,D0                         ; * 3.2 ms
        CMP.W     spdChgTime(A1),D0             ; the minimum is 150 ms
        BGT.S     SetSpeed.addWait
        MOVE.W    spdChgTime(A1),D0
SetSpeed.addWait:
        ADD.W     wait(A1),D0
        CMP.W     pwrOnTime(A1),D0              ; the maximum is 400 ms
        BLT.S     SetSpeed.setWait
        MOVE.W    pwrOnTime(A1),D0
SetSpeed.setWait:
        MOVE.W    D0,wait(A1)

;---------------------------------------------------------------------------------------------------
; SetASpeed                                                                                 $03524E
;
; Sets a speed code. The BBU chip of the SE reads one word from a buffer in RAM for each of the 370
; lines of a picture. The high byte is for sound. The low byte goes into the counter that makes the
; speed pulse. The routine fills the low bytes of the buffers at PWMBuf1 and PWMBuf2. These 2
; pointers are equal: there is one buffer. On a Classic the routine does not write into it.
;
; The values are not usual numbers. They come from a 6-bit shift register, which gets a new high bit
; from its 2 low bits. The routine starts with 30 and does (440 - code) / 10 steps of this register
; to get the value.
;
; One step is equal to 10 speed codes. For the codes between, the routine mixes 2 values that are
; one step apart. The remainder of the division is the number of bytes, in each group of 10, that
; get the value of the next step.
;
; In:    D2.W  the speed code, 0 to 440. A larger code gives a negative number of steps
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, A0, A1
; Name:  Apple, SonyUtil.a:155. Only the name is in the 1994 source
; Doc:   Designing Cards and Drivers for the Macintosh Family, chapter 13 (the sound and disk-speed
;        counters of the BBU). Guide to the Macintosh Family Hardware, chapter 13, "Sound" (each
;        sound buffer has 370 words: sound in the high byte, disk speed in the low byte)
;---------------------------------------------------------------------------------------------------
SetASpeed:
        MOVE.W    D2,PWMValue
        MOVEM.L   D3-D6/A2,-(SP)
        SUBI.W    #maxSpdCode,D2
        NEG.W     D2
        EXT.L     D2
        DIVU.W    #pwmSteps,D2                  ; the steps, and the remainder in the high word
        MOVEQ     #$1E,D0                       ; the first value of the register
        ; One step of the shift register, which has 6 bits. The new bit 5 is the exclusive OR of
        ; bits 0 and 1.
SetASpeed.regStep:
        MOVE.B    D0,D1                         ; D1 = the value before this step
        MOVE.B    D0,D3
        LSR.B     #1,D0
        EOR.B     D0,D3                         ; bit 0 = bit 0 XOR bit 1 of the value before
        LSR.B     #1,D3
        BCC.S     SetASpeed.stepped
        BSET      #5,D0                         ; the new bit 5
SetASpeed.stepped:
        DBF       D2,SetASpeed.regStep
        ; Get the pattern for a group: 10 bits, with a 1 for each byte that gets the value D0. The 2
        ; tables use the same bytes: table 2 starts one byte after table 1. The bytes have values
        ; that are correct for the 2 tables.
        SWAP      D2                            ; the remainder, 0 to 9
        MOVE.B    SetASpeed.patHigh(PC,D2.W),D5
        ASL.W     #8,D5
        MOVE.B    SetASpeed.patLow(PC,D2.W),D5
        MOVEQ     #$24,D3                       ; 37 groups of 10 bytes
        MOVEA.L   PWMBuf1,A0
        MOVEA.L   PWMBuf2,A2
SetASpeed.group:
        MOVEQ     #pwmSteps-1,D2
        MOVE.W    D5,D4
SetASpeed.nextByte:
        LSL.W     #1,D4
        BCC.S     SetASpeed.lastValue
        MOVE.B    D0,D6                         ; 1: the value of the next step
        BRA.S     SetASpeed.store
SetASpeed.lastValue:
        MOVE.B    D1,D6
SetASpeed.store:
        JSR       xPWMStore(PC)                 ; an SE: write D6 to the 2 buffers. A Classic: end the 2 loops
        ADDQ.W    #2,A0                         ; to the next word
        ADDQ.W    #2,A2
        DBF       D2,SetASpeed.nextByte
        DBF       D3,SetASpeed.group
        MOVEM.L   (SP)+,D3-D6/A2
        BRA.W     GetDrv1
SetASpeed.patHigh:
        DC.B      $00                           ; the first 8 bits of the pattern, for a remainder of 0 to 9
SetASpeed.patLow:
        DC.B      $20,$21,$24,$94,$AA,$B5,$B7,$7B,$FF,$40 ; the last 2 bits of the pattern, in bits 7 and 6
        DC.B      $00                           ; makes the length even

;---------------------------------------------------------------------------------------------------
; Seek_Sony                                                                                 $0352C0
;
; Moves the head of the current drive to a track, and sets the speed for it. It continues in jtSeek
; through a RAM vector.
;
; In:    D6.W  the track. The routine clears bit 11, the side
; Out:   see jtSeek. D6 is the track without the side
; Uses:  D0-D2, D4-D7, A0-A2, A4-A6
; Name:  Apple, SonyUtil.a:328 (Seek)
; Apple: Drivers/Sony/SonyUtil.a:328-331. That version does not call SetSpeed here.
;---------------------------------------------------------------------------------------------------
Seek_Sony:
        BCLR      #$B,D6                        ; the side has no function here
        BSR.W     SetSpeed
        MOVE.L    jSeek,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtSeek                                                                                    $0352CE
;
; Moves the head one step at a time to a track. The variable track of the drive has the position
; before the move, and gets the new one at the end. A negative value shows that the position is not
; known. After an error, the error code is there and has the same function. If the position is not
; known, the routine moves the head to track 0 and stops there. It does not continue to the track.
; If that is not the correct track, OnTrack sees this, and DoRecal tries again. CtlVerify does not
; compare the track of a GCR disk: see the fault there. After the move, the SWIM gets the parameters
; for the new track, if it uses its own registers. The routine waits through WakeUp, thus the first
; return can go to the caller of the caller. It keeps its return address in A6.
;
; In:    D6.W  the track
; Out:   D0.W, N flag  the track, or a negative error code
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, D4, D5, D7, A0-A2, A4-A6
; Name:  Apple, SonyUtil.a:333
; Apple: Drivers/Sony/SonyUtil.a:333-389
;---------------------------------------------------------------------------------------------------
jtSeek:
        MOVEA.L   (SP)+,A6
        BSR.W     GetDrv1
        MOVE.W    track(A1,D1.W),D7             ; D7 = the current track
        BPL.S     jtSeek.SeekLp                 ; it is known
        BSR.W     Recal
        MOVE.W    D0,D7                         ; 0 or an error code
        BRA.S     jtSeek.SeekEnd
jtSeek.SeekLp:
        MOVEQ     #0,D0                         ; dirLAdr: in, to a higher track
        MOVE.W    D6,D5
        SUB.W     D7,D5                         ; D5 = number of steps, with a sign
        BEQ.S     jtSeek.SeekEnd1               ; the head is there: wait only for the speed
        BGT.S     jtSeek.direct                 ; to a higher track
        MOVEQ     #dirHAdr,D0                   ; out, to a lower track
        NEG.W     D5                            ; the number without its sign
jtSeek.direct:
        BSR.W     AdrAndStrb                    ; send the direction
        MOVEQ     #cantStepErr,D7               ; the error, if one of the steps fails
        SUBQ.W    #1,D5
jtSeek.SeekLp1:
        MOVEQ     #stepLAdr,D0                  ; 1: the drive is ready for a step
        BSR.W     AdrAndSense
        BPL.S     jtSeek.SeekEnd                ; not ready: cantStepErr
        BSR.W     Pulse                         ; one step
        BSR.S     Wait100                       ; until the drive completes it
        DBF       D5,jtSeek.SeekLp1
        MOVE.W    D6,D7                         ; all steps are complete: the new track
        ; The end of the move. Wait until the head is stable: 30 ms for a 400K drive, or until a
        ; different drive shows /READY.
jtSeek.SeekEnd:
        BSR.W     GetDrv1
        MOVE.W    D7,track(A1,D1.W)
        TST.B     mfmMode(A1)
        BPL.S     jtSeek.settle                 ; the registers of the IWM
        BSR.W     SetParams                     ; the parameters for this track
        BEQ.S     jtSeek.settle
        MOVE.W    D0,D7                         ; an error of the chip
jtSeek.settle:
        MOVE.W    headSettle(A1),D0
        MOVEQ     #5,D2                         ; 500 microseconds before the first test of /READY, but WakeSetUp makes this 1 ms
        BSR.S     WaitReady
jtSeek.SeekEnd1:
        MOVE.W    wait(A1),D0                   ; the time for the change of speed
        MOVEQ     #0,D2                         ; test /READY immediately
        BSR.S     WaitReady
        MOVE.W    D7,D0                         ; also sets the N flag
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; Wait100                                                                                   $035336
;
; Waits after a step of the head. A 400K drive gets 12 ms. An 800K drive shows the end of the step
; with its step signal, and the routine reads this signal up to 81 times.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:391
; Apple: Drivers/Sony/SonyUtil.a:391-412 (later)
;---------------------------------------------------------------------------------------------------
Wait100:
        MOVE.W    seekTime(A1),D0
        BSR.S     CheckNew                      ; a 400K drive does not come back from here
        MOVEQ     #81-1,D2
Wait100.poll:
        MOVEQ     #stepLAdr,D0
        BSR.W     AdrAndSense
        DBMI      D2,Wait100.poll               ; 1: the step is complete
        RTS

;---------------------------------------------------------------------------------------------------
; CheckNew                                                                                  $03534A
;
; Selects how to wait. For an 800K drive, it returns and the caller reads a signal of the drive. For
; a 400K drive, it removes its return address from the stack. It then waits for the time in D0 and
; returns to the caller of the caller.
;
; In:    D0.W  the time for a 400K drive, in units of 100 microseconds
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  none for an 800K drive. For a 400K drive, D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:414
; Apple: Drivers/Sony/SonyUtil.a:414-419
;---------------------------------------------------------------------------------------------------
CheckNew:
        TST.B     newIntf(A1,D1.W)
        BMI.S     CheckNew.noWait
        ADDQ.W    #4,SP                         ; remove the return address
        TST.W     D0
        BNE.S     WakeUp
CheckNew.noWait:
        RTS

;---------------------------------------------------------------------------------------------------
; WaitReady                                                                                 $035358
;
; Waits until the drive is ready. For a 400K drive, this is the time in D0. For an 800K drive, the
; routine reads the /READY signal each millisecond, for a maximum of 1 second. If the drive is not
; ready after that time, the routine continues without an error.
;
; In:    D0.W  the time for a 400K drive, in units of 100 microseconds
;        D2.W  the time before the first test of /READY, 0 = none
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Out:   SonyVars: wait = 0, for an 800K drive
; Uses:  D0-D2, D5, A0-A2, A4
; Name:  Apple, SonyUtil.a:421
; Apple: Drivers/Sony/SonyUtil.a:421-436
;---------------------------------------------------------------------------------------------------
WaitReady:
        BSR.S     CheckNew                      ; a 400K drive does not come back from here
        MOVEA.L   (SP)+,A4                      ; the waits use the stack
        MOVE.W    #1000,D5
        MOVE.W    D2,D0
        BEQ.S     WaitReady.test
WaitReady.wait:
        BSR.S     WakeUp
WaitReady.test:
        MOVEQ     #readyAdr,D0
        BSR.W     AdrAndSense
        BPL.S     WaitReady.ready               ; 0: ready
        MOVEQ     #$A,D0                        ; 1 ms
        DBF       D5,WaitReady.wait
WaitReady.ready:
        CLR.W     wait(A1)
        JMP       (A4)

;---------------------------------------------------------------------------------------------------
; WakeUp                                                                                    $03537A
;
; Waits for a time, through the RAM vector jWakeUp or with jtWakeUp. See jtWakeUp. The vector is
; used only if the code there starts with a NOP. The System has patches for this routine and for
; DiskSel1, which are for the driver of the first SE. They would stop the machine with this driver
; (SonyUtil.a:89-93). A new patch can start with a NOP, and then the driver uses it.
;
; In:    D0.W  the time, in units of 100 microseconds
;        A1.L  SonyVars
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:453
; Apple: Drivers/Sony/SonyUtil.a:453-455, without the test for the NOP
;---------------------------------------------------------------------------------------------------
WakeUp:
        MOVE.L    A0,-(SP)
        MOVEA.L   jWakeUp,A0
        CMPI.W    #$4E71,(A0)                   ; a NOP?
        MOVEA.L   (SP)+,A0
        BNE.S     jtWakeUp                      ; no: use the code of this ROM
        MOVE.L    jWakeUp,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtWakeUp                                                                                  $03538E
;
; Waits for a time, but gives the processor to other programs during the wait.
;
; This is the base of the full driver. The routine keeps D3-D7, A3-A6 and its return address in
; memory and starts a timer. It then returns, but the return address is not on the stack. Thus it
; returns to the caller of the caller, with D0 = 0. At the end of the time, the timer interrupt
; calls GoWakeIt, which jumps to the return address from memory. The code after the call then
; continues, as after a usual wait. But the stack is different, and D0-D2 and A0-A2 have new values.
;
; Thus a routine that waits must remove its return address from the stack before the wait. Most of
; them keep it in A3 to A6.
;
; A patch of Apple for the SE turns the interrupts off before this routine (PatchSEROM.a:474-497).
; It prevents a second entry into the driver through _PrimeTime. Without the patch, a file server
; with an HD20 stops after some weeks. This driver does not use the patch, because it does not start
; with a NOP (see WakeUp). WakeRet turns the interrupts on before its RTS, thus the timer interrupt
; can occur before that RTS. _PrimeTime cannot call GoWakeIt: the time of the new task is always
; more than 0 there. The shortest wait is 1 ms, but this code is much shorter. Thus the timer
; interrupt can occur here only if a different interrupt routine uses the processor for the rest of
; the time.
;
; The driver continues correctly after such an interrupt. If it occurs at each wait through jWakeUp,
; the read and write calls for a floppy disk give no error. For an HD20 the code shows the same. The
; driver writes saveRegs and DskRtnAdr before the timer interrupt can occur. GoWakeIt gives back all
; registers, and the stack of the callers does not change. Thus an interrupt here has the same
; effect as one directly after the RTS. The sequence that stops the machine is not known. An error
; in PrimeTime can also prevent the start of GoWakeIt (see PrimeTime). Then the request does not
; end. It is not known if this is the cause.
;
; In:    D0.W  the time, in units of 100 microseconds
;        A1.L  SonyVars
; Out:   after the wait, D0.L = 0. A0-A2 and D1 are as from GetDrive
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:457
; Apple: Drivers/Sony/SonyUtil.a:441-460
;---------------------------------------------------------------------------------------------------
jtWakeUp:
        MOVEM.L   D3-D7/A3-A6,saveRegs(A1)
        MOVE.L    (SP)+,DskRtnAdr
        BSR.S     WakeSetUp
        BRA.S     WakeRet                       ; to the end of WakeGo

;---------------------------------------------------------------------------------------------------
; WakeGo                                                                                    $03539C
;
; Part 2 of jtWakeUp. A caller that has work to do first calls WakeSetUp, does the work, and then
; calls WakeGo. The time of the work is then part of the wait. The interrupts must be off between
; the 2 calls.
;
; In:    A1.L  SonyVars
; Out:   see jtWakeUp
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:462
; Apple: Drivers/Sony/SonyUtil.a:462-466
;---------------------------------------------------------------------------------------------------
WakeGo:
        MOVEM.L   D3-D7/A3-A6,saveRegs(A1)
        MOVE.L    (SP)+,DskRtnAdr
WakeRet:
        MOVEQ     #0,D0                         ; no error, for the Device Manager
        ANDI.W    #$F8FF,SR                     ; interrupts on. From here, the timer interrupt can occur
        RTS                                     ; to the caller of the caller

;---------------------------------------------------------------------------------------------------
; WakeSetUp                                                                                 $0353AE
;
; Starts the timer for a wait. It also subtracts the time from wait in SonyVars, because the motor
; continues to change its speed during this wait.
;
; The drivers of 1985 and 1986 use timer 2 of the VIA directly, with 78 counts for each unit. There,
; the waits of 500 and 700 microseconds have their correct length. The Time Manager of the SE makes
; them 1 ms.
;
; In:    D0.W  the time, in units of 100 microseconds. The minimum is 1 ms
;              The timer gets full milliseconds: 75 units become 7 ms
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0, D1, A0, A1, and what the Time Manager tasks change, but not D2 and A2
; Name:  Apple, SonyUtil.a:468
; Apple: Drivers/Sony/SonyUtil.a:468-488
;---------------------------------------------------------------------------------------------------
WakeSetUp:
        MOVEA.L   SonyVars,A1
        SUB.W     D0,wait(A1)
        BGT.S     WakeSetUp.setTimer
        CLR.W     wait(A1)                      ; not less than 0
WakeSetUp.setTimer:
        LEA       timeQEl(A1),A0
        LEA       GoWakeIt(PC),A1
        MOVE.L    A1,tmAddr(A0)
        ANDI.L    #$FFFF,D0
        CMPI.W    #$A,D0                        ; less than 1 ms?
        BCC.S     WakeSetUp.convert
        MOVEQ     #$A,D0
WakeSetUp.convert:
        DIVU.W    #$A,D0                        ; the Time Manager uses milliseconds
        EXT.L     D0                            ; remove the remainder
        MOVEA.L   JPrimeTime,A1                 ; _PrimeTime without the trap dispatcher
        JSR       (A1)
        BRA.W     GetDrv1

;---------------------------------------------------------------------------------------------------
; GoWakeIt                                                                                  $0353E6
;
; The timer calls this routine at the end of a wait. It continues the code after the call of WakeUp.
; That code returns here when it starts the next wait or when the request is complete.
;
; Uses:  none. It keeps all registers
; Name:  Apple, SonyUtil.a:490
; Apple: Drivers/Sony/SonyUtil.a:490-496
;---------------------------------------------------------------------------------------------------
GoWakeIt:
        MOVEM.L   D0-A6,-(SP)
        BSR.W     GetDrive
        MOVEM.L   saveRegs(A1),D3-D7/A3-A6
        MOVEQ     #0,D0                         ; no error
        BSR.W     DskRtn                        ; jump to the address in DskRtnAdr
        MOVEM.L   (SP)+,D0-A6
        RTS

;---------------------------------------------------------------------------------------------------
; Recal                                                                                     $035400
;
; Moves the head to track 0, through the RAM vector jRecal. See jtRecal.
;
; Uses:  D0-D2, D4, D5, D7, A0-A2, A4, A5
; Name:  Apple, SonyUtil.a:512
; Apple: Drivers/Sony/SonyUtil.a:512-513
;---------------------------------------------------------------------------------------------------
Recal:
        MOVE.L    jRecal,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtRecal                                                                                   $035406
;
; Moves the head out to track 0, where the drive gives a signal. This is necessary when the position
; of the head is not known. The routine first gives the disk chip its correct mode, and starts the
; motor. In the driver of the first SE, the routine for the mode starts the motor itself, and its
; wait then returns to an incorrect address. This driver does not have that fault, because
; SetIWMMode does not start the motor.
;
; In:    SonyVars: drive. The drive must be selected
; Out:   D0.W, N flag  0, cantStepErr, tk0BadErr or initIWMErr
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
;        track of the drive has the same value as D0
; Uses:  D0-D2, D4, D5, D7, A0-A2, A4, A5
; Name:  Apple, SonyUtil.a:515
; Apple: Drivers/Sony/SonyUtil.a:515-564
;---------------------------------------------------------------------------------------------------
jtRecal:
        MOVEA.L   (SP)+,A5                      ; the waits use the stack
        BSR.W     GetDrive
        BSR.W     InvalTrkCache
        BSR.W     SetChipMode                   ; the correct mode of the disk chip
        BNE.S     jtRecal.RecalExit             ; it does not operate
        BSR.W     RWPowerUp                     ; the motor on. This can wait
        MOVEQ     #$50,D7                       ; 80 tracks
        MOVEQ     #dirHAdr,D0                   ; out, to a lower track
        BSR.W     AdrAndStrb
jtRecal.SlowLoop:
        MOVE.W    seekTime(A1),D0               ; 12 ms for a 400K drive
        TST.B     newIntf(A1,D1.W)
        BPL.S     jtRecal.recalSlow
        LSR.W     #1,D0                         ; 6 ms for an 800K drive
jtRecal.recalSlow:
        BSR.W     WakeUp
        MOVEQ     #tk0Adr,D0
        BSR.W     AdrAndSense
        BPL.S     jtRecal.ReCalled              ; 0: the head is at track 0
        MOVEQ     #stepLAdr,D0
        BSR.W     AdrAndSense
        BPL.S     jtRecal.RecalFail             ; 0: the drive does not step
        MOVEQ     #tk0BadErr,D0
        SUBQ.W    #1,D7
        BEQ.S     jtRecal.RecalExit             ; 80 tests and no track 0
        BSR.W     Pulse                         ; one step
        BRA.S     jtRecal.SlowLoop
jtRecal.RecalFail:
        MOVEQ     #cantStepErr,D0
        BRA.S     jtRecal.RecalExit
jtRecal.ReCalled:
        MOVEQ     #0,D0
jtRecal.RecalExit:
        MOVE.W    D0,track(A1,D1.W)             ; 0, or a negative code: the position is not known
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; SetIWMMode                                                                                $03545A
;
; Sets the mode register of the IWM for the Sony drives, if it is not correct. InitIWM sets
; the same mode at the start. The IWM accepts a new mode only while its drive enable is off.
; Thus the routine stops the drive, waits until the enable is off, writes the mode and reads it
; again. It does not start the drive again: the caller must do it.
;
; In:    A0.L  the IWM
; Out:   Z flag  1 = the mode is correct
;        D0.L  initIWMErr, if the mode is not correct
; Uses:  D0, D2
; Name:  Apple, SonyUtil.a:576
; Apple: Drivers/Sony/SonyUtil.a:566-609
;---------------------------------------------------------------------------------------------------
SetIWMMode:
        TST.B     q6H(A0)                       ; status mode
        MOVEQ     #$1F,D0                       ; the 5 bits of the mode
        AND.B     q7L(A0),D0
        TST.B     q6L(A0)                       ; back to read mode
        CMPI.B    #iwmMode,D0
        BEQ.S     SetIWMMode.correct            ; correct. The Z flag is 1
        MOVEQ     #2,D2
        SWAP      D2                            ; D2 = $20000 tries
SetIWMMode.try:
        MOVEQ     #initIWMErr,D0
        SUBQ.L    #1,D2
        BMI.S     SetIWMMode.exit
        TST.B     mtrOff(A0)                    ; stop the drive
        TST.B     q6H(A0)
        MOVEQ     #$3F,D0                       ; the enable bit and the mode
        AND.B     q7L(A0),D0
        BCLR      #5,D0                         ; bit 5 = 1: the enable is on
        BNE.S     SetIWMMode.try                ; yes: the IWM stays on for some time. Try again
        CMPI.B    #iwmMode,D0
        BEQ.S     SetIWMMode.correct
        MOVE.B    #iwmMode,q7H(A0)
        TST.B     q7L(A0)
        BRA.S     SetIWMMode.try                ; read the mode again
SetIWMMode.correct:
        TST.B     q6L(A0)
        MOVEQ     #0,D0
SetIWMMode.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; PowerDown                                                                                 $0354A6
;
; Stops the motor of the selected drive, immediately or after some time. For a delay, it only writes
; the time in SonyVars. The VBL task counts it down.
;
; In:    D0.W  the time in VBL calls of 0.5 seconds, 0 = no delay
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0, D1, A1. If it stops the motor, also A0 and A2
; Name:  Apple, SonyUtil.a:621
; Apple: Drivers/Sony/SonyUtil.a:621-636
;---------------------------------------------------------------------------------------------------
PowerDown:
        BSR.W     GetDrv1
        MOVE.W    D0,timeOut(A1)
        BEQ.S     PowerDown.stopIt
        MOVE.W    drive(A1),timeOutDrive(A1)
        RTS
PowerDown.stopIt:
        MOVEQ     #mtrOffAdr,D0                 ; the command to the drive
        BSR.W     AdrAndStrb
        MOVE.B    #$80,wZeroes(A0)              ; the motor bit of the SWIM. This has no effect on an IWM
        TST.B     mtrOff(A0)                    ; and the enable line of the IWM
        RTS

;---------------------------------------------------------------------------------------------------
; InvalTrkCache                                                                             $0354CA
;
; Makes the track cache empty if it has a track of the current drive.
;
; In:    A1.L  SonyVars
; Uses:  D0
; Name:  Apple, SonyUtil.a:649
; Apple: Drivers/Sony/SonyUtil.a:649-654
;---------------------------------------------------------------------------------------------------
InvalTrkCache:
        MOVE.W    tcDrive(A1),D0
        CMP.W     drive(A1),D0
        BNE.S     InvalTrkCache.exit
        CLR.W     tcDrive(A1)
InvalTrkCache.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FastPower                                                                                 $0354DA
;
; Starts the motor of the current drive without the usual wait. It continues in PowerUp. There, an
; 800K drive waits for its /READY signal. If the request is a write, all drives also wait 600 ms
; after a start.
;
; Uses:  D0-D2, D4, D5, A0-A2, A4
; Name:  Apple, SonyUtil.a:669
; Apple: Drivers/Sony/SonyUtil.a:669-670
;---------------------------------------------------------------------------------------------------
FastPower:
        MOVEQ     #0,D0
        BRA.S     PowerUp

;---------------------------------------------------------------------------------------------------
; RWPowerUp                                                                                 $0354DE
;
; Selects the current drive and starts its motor. If the motor was off, the routine waits until the
; speed is correct. This is 400 ms for a 400K drive. The other drives give the /READY signal. If the
; motor is on, there is no wait. A SuperDrive also gets the command for the type of its disk: a
; constant speed for MFM, or the speeds for GCR. After a change of this type, the routine waits as
; after a start of the motor. After a start, it waits 600 ms more if the last _Read or _Write call
; was a write, or if there was no such call. The speed is then correct to 1.5 percent
; (SonyUtil.a:98). A format does not change the field for this test. Thus a format after a read does
; not get this wait.
;
; In:    A1.L  SonyVars
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0-D2, D4, D5, A0-A2, A4
; Name:  Apple, SonyUtil.a:672
; Apple: Drivers/Sony/SonyUtil.a:672-710 (later)
;---------------------------------------------------------------------------------------------------
RWPowerUp:
        MOVE.W    pwrOnTime(A1),D0
PowerUp:
        MOVE.W    D0,D2                         ; D0 = the wait for a 400K drive
        BSR.S     DiskSelect
        MOVE.B    mfmDrive(A1,D1.W),D5          ; is this a SuperDrive?
        BPL.S     RWPowerUp.motor               ; no: it has no command for the type of the disk
        MOVEQ     #gcrModeAdr,D0                ; the present mode of the drive: 1 = MFM
        BSR.W     AdrAndSense
        MOVE.B    D0,-(SP)
        MOVEQ     #gcrModeAdr,D0
        MOVE.B    mfmDisk(A1,D1.W),D5
        BPL.S     RWPowerUp.setMode             ; a GCR disk
        MOVEQ     #mfmModeAdr,D0
RWPowerUp.setMode:
        BSR.W     AdrAndStrb                    ; set the mode
        MOVE.B    (SP)+,D0
        EOR.B     D0,D5                         ; bit 7 of D5 = 1: the mode changed
RWPowerUp.motor:
        MOVEQ     #mtrOnAdr,D0
        BSR.W     AdrAndSense
        OR.B      D5,D0                         ; the motor is off, or the mode changed?
        BPL.S     RWPowerUp.isOn                ; 0: the motor is on
        BSR.W     Pulse                         ; the same address is the command to start it
        MOVE.W    D2,D0
        MOVE.W    #750,D2                       ; 75 ms before the first test of /READY
        MOVE.L    (SP)+,D4                      ; WaitReady can return to the caller of the caller, thus remove one address
        BSR.W     WaitReady
        MOVE.L    D4,-(SP)
        CMPI.B    #aRdCmd,command+1(A1)         ; was the last call a read?
        BEQ.S     RWPowerUp.isOn                ; yes: ready
        MOVE.W    #6000,D0                      ; a write, or no _Read or _Write before: 600 ms more
        BRA.W     WakeUp
RWPowerUp.isOn:
        RTS

;---------------------------------------------------------------------------------------------------
; DiskSelect                                                                                $035534
;
; Selects the current drive: the disk chip sets the enable line of that drive. It continues
; into DiskSel1.
;
; In:    SonyVars: drive
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:730
; Apple: Drivers/Sony/SonyUtil.a:730-734
;---------------------------------------------------------------------------------------------------
DiskSelect:
        BSR.W     GetDrive

;---------------------------------------------------------------------------------------------------
; DiskSel1                                                                                  $035538
;
; Goes to jtDiskSel, or through the RAM vector jDiskSel if the code there starts with a NOP. See
; WakeUp for the reason. This entry is for callers that have the registers from GetDrive.
;
; In:    A0-A2, D1  as from GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:732
; Apple: Drivers/Sony/SonyUtil.a:732-734, without the test for the NOP
;---------------------------------------------------------------------------------------------------
DiskSel1:
        MOVE.L    A0,-(SP)
        MOVEA.L   jDiskSel,A0
        CMPI.W    #$4E71,(A0)                   ; a NOP?
        MOVEA.L   (SP)+,A0
        BNE.S     jtDiskSel                     ; no: use the code of this ROM
        MOVE.L    jDiskSel,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtDiskSel                                                                                 $03554C
;
; Selects a drive. If a different drive waits for its motor to stop, the routine stops it
; immediately. If the chip has the registers of the SWIM, mDiskSelect does the work. The code after
; that is for the registers of the IWM. The SE has 2 internal drives on one enable line. A bit of
; the VIA selects one of them, and xDriveSel sets it. The Classic has 1 internal drive. All external
; drives are on the other enable line, as a chain: the DCDs first, then the floppy drive. A pulse on
; the strobe line LSTRB moves the selection to the next drive in the chain.
;
; In:    A0-A2, D1  as from GetDrive
; Out:   A1.L  SonyVars
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:735
; Apple: Drivers/Sony/SonyUtil.a:735-768 (there without DCDs)
;---------------------------------------------------------------------------------------------------
jtDiskSel:
        TST.W     timeOut(A1)
        BEQ.S     jtDiskSel.select              ; no motor waits for its stop
        MOVE.W    timeOutDrive(A1),D0
        CMP.W     drive(A1),D0
        BEQ.S     jtDiskSel.select              ; it is this drive: it can continue
        MOVEQ     #0,D0
        BSR.W     PowerDown
jtDiskSel.select:
        CLR.W     timeOut(A1)
        TST.B     mfmMode(A1)
        BMI.W     mDiskSelect                   ; the registers of the SWIM
        CMPI.W    #drive2,D1
        BGT.S     jtDiskSel.external            ; an external drive
        BSR.W     xDriveSel                     ; only an SE: select one of its 2 internal drives
        NOP                                     ; the SE FDHD has longer code here
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
jtDiskSel.internal:
        TST.B     intDrive(A0)
        TST.B     mtrOn(A0)
        RTS
        ; An external drive. Set all 4 control lines for the address drvExstAdr: CA0, CA1 and CA2 =
        ; 1, SEL = 0. The sequence is important if a drive is on in state 2, with only CA1 = 1. It
        ; then goes through state 6 to state 7, and not through the other states
        ; (SonyUtil.a:757-759).
jtDiskSel.external:
        TST.B     ph2H(A0)
        TST.B     ph1H(A0)
        TST.B     ph0H(A0)
        BCLR      #vHeadSel,vBufD(A2)
        TST.B     extDrive(A0)
        TST.B     passThru(A1)
        BEQ.S     jtDiskSel.chain               ; the chain operates
        TST.B     mtrOn(A0)                     ; no chain: there is only one drive
        RTS
jtDiskSel.chain:
        CMPI.W    #drive3,D1
        BNE.S     jtDiskSel.dcd                 ; a DCD
        TST.B     mtrOn(A0)
        MOVEQ     #2,D0                         ; the floppy drive is the last one. Go through a maximum of 2 DCDs
jtDiskSel.walk:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; no interrupt during the walk
        TST.B     q6H(A0)                       ; status mode
jtDiskSel.test:
        TST.B     q7L(A0)
        DBPL      D0,jtDiskSel.nextDrive        ; stop at a floppy drive (0), or after the correct number of DCDs
        TST.B     q6L(A0)                       ; back to read mode
        MOVE.W    (SP)+,SR
        RTS
jtDiskSel.nextDrive:
        TST.B     ph3H(A0)                      ; LSTRB: select the next drive in the chain
        MOVE.L    (SP),(SP)                     ; a short delay
        TST.B     ph3L(A0)
        MOVE.L    (SP),(SP)
        TST.B     ph1L(A0)                      ; CA1 low and high again
        MOVE.L    (SP),(SP)
        TST.B     ph1H(A0)
        MOVE.L    (SP),(SP)
        BRA.S     jtDiskSel.test
        ; A DCD. Remove the enable first, then the chain starts at the first DCD again. Drive 4 is
        ; the first one, and drive 5 is the next.
jtDiskSel.dcd:
        TST.B     mtrOff(A0)
        MOVE.W    drive(A1),D0
        MOVE.L    (SP),(SP)                     ; a short delay
        TST.B     mtrOn(A0)
        SUBQ.W    #firstDCDNum,D0               ; D0 = number of DCDs before this one
        BRA.S     jtDiskSel.walk
SpdLimits:
        ; The limits for the speed of a 400K drive, as values from GetFreq1. There is one row for
        ; each speed class: the largest and the smallest value, 2 % from the correct speed.
        DC.W      $11E9,$1135                   ; tracks 0-15, 12 sectors
        DC.W      $138A,$12C6                   ; tracks 16-31, 11 sectors
        DC.W      $157F,$14A7                   ; tracks 32-47, 10 sectors
        DC.W      $17E2,$16F2                   ; tracks 48-63, 9 sectors
        DC.W      $1ADE,$19D0                   ; tracks 64-79, 8 sectors

;---------------------------------------------------------------------------------------------------
; MakeSpdTbl                                                                                $03561A
;
; Makes the table of speed codes for the current drive. The work is in the routine at the RAM vector
; jMakeSpdTbl. In this ROM that is jtMakeSpdTbl.
;
; In:    A1.L  SonyVars, with drive = the current drive
;        D1.W  offset of the variables of the drive. The drive must turn
; Out:   D0.W      0 or an error code. The condition codes agree with it
; Uses:  D0-D7, A0-A5
; Name:  Apple, SonyUtil.a:808
; Apple: Drivers/Sony/SonyUtil.a:808-809
;---------------------------------------------------------------------------------------------------
MakeSpdTbl:
        MOVE.L    jMakeSpdTbl,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtMakeSpdTbl                                                                              $035620
;
; Finds which speed code makes the disk turn at which speed, and makes a table for the 5 speed
; classes of the tracks. Only the old 400K drive needs this. It gets its speed from the Macintosh,
; through the pulse width in the sound buffer (but see SetSpeed). An 800K drive controls its own
; speed, and the routine only waits 0.8 seconds until the disk sits correctly (SonyUtil.a:814).
;
; The routine measures the speed for the codes $80 and $100 and puts a straight line through the 2
; points. For a speed value f, with f1 and f2 for the two codes, the code is 128 * (f - f1) / (f2 -
; f1) + 128. The result goes up by 1, because a drive becomes slower when it is warm
; (SonyUtil.a:801-804).
;
; The largest code that this routine writes is 399. SetASpeed accepts codes up to 440, maxSpdCode.
; The limit of 399 is only for the first estimate. jtReSeek and SpdSeek measure the speed again and
; correct the code in the table. They do not compare it with 399. Thus a code can go above 399, and
; SetSpeed then limits it to 440. The code 399 is 90.7 % of 440. The specification of the 400K
; drive (Apple 699-0285-A, 2.17.1) gives the speed for pulses from 9.4 to 91 %. This is possibly the
; cause for 399. The Plus has the same limit ($018A3A).
;
; In:    A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      0, or a negative code if the drive gives no speed pulses. The condition codes
;                  agree with it
;        trkSpeedTbl  5 entries of 8 bytes: speed code, change of the code for 2 percent of speed,
;                     time of the last speed check
; Uses:  D0-D7, A0-A5
; Name:  Apple, SonyUtil.a:811
;---------------------------------------------------------------------------------------------------
jtMakeSpdTbl:
        TST.B     newIntf(A1,D1.W)
        BPL.S     jtMakeSpdTbl.old              ; 0 = a 400K drive
        MOVE.W    #8000,D0                      ; 800 ms, in units of 100 microseconds
        BRA.W     WakeUp                        ; the wait returns to the caller with D0 = 0
jtMakeSpdTbl.old:
        MOVEA.L   (SP)+,A4                      ; return address: the waits below use the stack
        MOVE.W    #$80,D2                       ; speed code 128
        BSR.S     SetGetFreq
        BMI.S     jtMakeSpdTbl.exit             ; no speed pulses
        MOVE.L    D4,D3                         ; D3 = f1
        MOVE.W    #$100,D2                      ; speed code 256
        BSR.S     SetGetFreq
        BMI.S     jtMakeSpdTbl.exit
        MOVE.L    D4,D5                         ; D4 = f2
        SUB.L     D3,D5                         ; D5 = f2 - f1
        BGT.S     jtMakeSpdTbl.slope
        MOVEQ     #1,D5                         ; prevents a division by 0
        ; The loop below makes one entry for each speed class. The limits in the table are 2 percent
        ; above and 2 percent below the correct speed.
jtMakeSpdTbl.slope:
        LSL.L     #1,D3                         ; D3 = 2 * f1
        MOVEQ     #4,D6                         ; 5 speed classes
        LEA       SpdLimits(PC),A5              ; the speed limits
        BSR.W     GetDrv1                       ; the waits changed A1 and D1
        LEA       trkSpeedTbl(A1,D1.W),A3
jtMakeSpdTbl.class:
        MOVEQ     #0,D2
        MOVE.W    (A5)+,D2
        MOVE.L    D2,D7                         ; D7 = upper limit
        ADD.W     (A5)+,D2                      ; upper + lower limit
        LSR.W     #1,D2                         ; D2 = f, the correct speed
        ; This part goes two times for each class: first for the correct speed, then for the upper
        ; limit. D0 is 0 at the start, -1 after the first time, and 0 again after the second time.
jtMakeSpdTbl.code:
        ADD.L     D4,D2                         ; f + f2
        SUB.L     D3,D2                         ; f + f2 - 2 * f1
        LSL.L     #7,D2                         ; * 128
        BGT.S     jtMakeSpdTbl.divide           ; a code below 1 is not possible
        MOVEQ     #1,D2
jtMakeSpdTbl.divide:
        DIVU.W    D5,D2                         ; the speed code
        ADDQ.W    #1,D2                         ; a little faster
        CMPI.W    #399,D2                       ; the largest code for the table, not maxSpdCode
        BLE.S     jtMakeSpdTbl.store
        MOVE.W    #$18F,D2
jtMakeSpdTbl.store:
        MOVE.W    D2,(A3)+
        EXG       D7,D2                         ; D2 = upper limit, D7 = the code that the loop found
        NOT.W     D0
        BNE.S     jtMakeSpdTbl.code             ; now the code for the upper limit
        SUBQ.W    #4,A3                         ; back to the first code of the entry
        SUB.W     (A3)+,D7                      ; D7 = code for the upper limit - code for the correct speed
        MOVE.W    D7,(A3)+                      ; this difference replaces the second code
        CLR.L     (A3)+                         ; time of the last check = 0: the driver checks the speed at the next access
        DBF       D6,jtMakeSpdTbl.class
jtMakeSpdTbl.exit:
        TST.W     D0                            ; condition codes for the caller
        JMP       (A4)

;---------------------------------------------------------------------------------------------------
; SetGetFreq                                                                                $035694
;
; Sets a speed code for the drive, waits until the speed is stable, and measures the speed. It
; continues into GetFreq1.
;
; In:    D2.W  speed code
; Out:   D0.W  0 or a negative error code. The condition codes agree with it
;        D4.W  speed value, see GetFreq1
; Uses:  D0-D2, D4, D5, A0-A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
SetGetFreq:
        MOVEA.L   (SP)+,A3                      ; GetFreq1 returns through A3
        BSR.W     SetASpeed                     ; gets A1 = SonyVars also
        MOVE.W    pwrOnTime(A1),D0              ; 400 ms
        ; The wait takes its return address from the stack and goes back to the caller of the
        ; caller. A timer interrupt continues here after the wait. This is the reason why the
        ; routines of this driver keep return addresses in A3-A6.
        BSR.W     WakeUp

;---------------------------------------------------------------------------------------------------
; GetFreq1                                                                                  $0356A2
;
; Measures the speed of the disk. It adds 4 measurements. Each of them is the time of a quarter
; turn, in counts of the VIA timer (783,360 counts in a second). The result is 2^26 divided by 1/8
; of the sum. Thus a larger value is a faster disk, and the value * 0.0875 is the speed in turns per
; minute.
;
; In:    A3    return address
; Out:   D0.W  0, or a negative error code if the drive gives no speed pulses. The condition codes
;              agree with it
;        D4.W  speed value. If there is an error, D4 is not a speed
; Uses:  D0, D4, D5
; Name:  Apple, SonyUtil.a:773. Only the name is in the 1994 source
;---------------------------------------------------------------------------------------------------
GetFreq1:
        MOVEQ     #0,D4                         ; the sum
        MOVEQ     #3,D5                         ; 4 measurements, together one turn
GetFreq1.again:
        BSR.S     FigTrkSpeed
        BMI.S     GetFreq1.exit                 ; no pulses
        ADD.L     D0,D4
        DBF       D5,GetFreq1.again
        LSR.L     #3,D4                         ; 1/8 of the sum
        MOVE.L    #kGCRFreq,D0
        DIVU.W    D4,D0
        MOVE.W    D0,D4
        MOVEQ     #0,D0
GetFreq1.exit:
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; FigTrkSpeed                                                                               $0356C0
;
; Measures the time of a quarter turn of the disk. The work is in the routine at the RAM vector
; jFigTrkSpd. In this ROM that is jtFigTrkSpd.
;
; In:    none. The disk must turn
; Out:   D0.L  the time in counts of the VIA timer, or a negative error code. The condition codes
;              agree with it
; Uses:  D0
; Name:  Apple, SonyUtil.a:833
; Apple: Drivers/Sony/SonyUtil.a:833-834
;---------------------------------------------------------------------------------------------------
FigTrkSpeed:
        MOVE.L    jFigTrkSpd,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtFigTrkSpd                                                                               $0356C6
;
; Measures the time of a quarter turn of the disk with timer 2 of the VIA. The drive gives 60 pulses
; in each turn (the tach signal). The routine waits for the start of a pulse, starts the timer, and
; reads it 15 pulses later. If the timer comes to its end first, there is no drive, or the disk
; turns too slowly.
;
; In:    none. The disk must turn
; Out:   D0.L  the time in counts of the VIA timer, or noDriveErr. The condition codes agree with it
; Uses:  D0
; Name:  Apple, SonyUtil.a:836
; Apple: Drivers/Sony/Sony.a:1214-1301 (gFindSpeed). The result there is the time of a
;        full turn in milliseconds
;---------------------------------------------------------------------------------------------------
jtFigTrkSpd:
        MOVE.W    SR,-(SP)
        MOVEM.L   D1-A6,-(SP)
        MOVEQ     #4,D0                         ; the return address of SetUpPoll comes off the stack before the serial data
        BSR.W     xSetUpPoll                    ; prevents interrupts
        MOVEQ     #tachAdr,D0
        BSR.W     AdrDisk                       ; the sense line of the drive gives the pulses
        MOVEA.L   IWM,A0                        ; the same address as from AdrDisk
        TST.B     q6H(A0)                       ; the IWM shows the sense line
        MOVEQ     #-1,D1                        ; the timer starts at 65535 and counts down: 84 ms
        MOVEQ     #5,D3                         ; the bit of timer 2 in vIFR
        MOVEA.L   VIA,A2
        LEA       vIFR(A2),A3
        LEA       q7L(A0),A1                    ; bit 7 of this IWM register is the sense line
        BSR.S     StrtTimer
        BSR.S     GetNxtEdge                    ; the start of a pulse
        BEQ.S     Wait15Pulses                  ; found: measure 15 more
gFSExit:
        TST.B     q6L(A0)                       ; the IWM reads data again
        BSR.W     EmptyPD                       ; gives the collected serial data to its owner
        ; The Time Manager also uses timer 2. This starts the timer with a very small value. Then
        ; the interrupt comes, and the Time Manager can start the timer again.
        MOVEQ     #1,D1
        MOVEA.L   VIA,A2
        BSR.S     StrtTimer
        MOVEM.L   (SP)+,D1-A6
        MOVE.W    (SP)+,SR
        TST.L     D0
        RTS

;---------------------------------------------------------------------------------------------------
; StrtTimer                                                                                 $035710
;
; Starts timer 2 of the VIA. The write of the high byte starts the count and clears the flag of the
; timer.
;
; In:    D1.W  start value
;        A2    address of the VIA
; Out:   none
; Uses:  no registers
; Name:  Apple, Sony.a:1404
; Apple: Drivers/Sony/Sony.a:1404-1409
;---------------------------------------------------------------------------------------------------
StrtTimer:
        MOVE.B    D1,vT2C(A2)                   ; low byte
        ROR.W     #8,D1                         ; high byte
        MOVE.B    D1,vT2CH(A2)
        ROR.W     #8,D1                         ; D1 as before
        RTS
Wait15Pulses:
        ; This is the end of jtFigTrkSpd. It waits for 15 pulses and reads the timer.
        BSR.S     StrtTimer                     ; D1 = 65535
        MOVEQ     #$E,D2                        ; 15 pulses
StrtTimer.pulse:
        BSR.S     GetNxtEdge
        BNE.S     gFSExit                       ; too slow
        DBF       D2,StrtTimer.pulse
        MOVE.B    vT2CH(A2),D2
        MOVE.B    vT2C(A2),D1
        CMP.B     vT2CH(A2),D2
        BEQ.S     StrtTimer.read                ; the high byte did not change between the 2 reads
        MOVEQ     #0,D1                         ; it changed: the low byte was about 0 at the first read of the high byte
        ; There is a fault here. The read of vT2C above clears the flag of the timer. Thus this test
        ; sees only an end of the timer after that read. An end between the last pulse and the read
        ; gives a small time and no error. The errors occur in a range of 19 counts, or 24
        ; microseconds. They occur only if the disk turns at less than half of its correct speed.
StrtTimer.read:
        BTST      D3,(A3)                       ; did the timer come to its end after the read of vT2C? That read clears the flag
        BNE.S     gFSExit                       ; yes, and D0 is 0 here: the caller gets the time 0 and no error
        LSL.W     #8,D2                         ; D2 = value of the timer
        OR.B      D1,D2
        NOT.W     D2                            ; 65535 - value = the time
        MOVEQ     #0,D0
        MOVE.W    D2,D0
        BRA.S     gFSExit

;---------------------------------------------------------------------------------------------------
; GetNxtEdge                                                                                $03574A
;
; Waits until the tach signal of the drive changes from low to high. A level counts only if 2 reads
; in sequence show it. While the routine waits, it puts the bytes that come in on the modem port on
; the stack, because interrupts are off.
;
; In:    A1    address of the IWM register with the sense line in bit 7
;        D3.W  bit number of timer 2 in vIFR
;        A3    address of vIFR
;        A5    address with the flag "the SCC has data" in bit 7, 0 = yes
;        A6    address of the data register of the SCC
; Out:   D0.L  0, or noDriveErr if the timer came to its end. The condition codes agree with it
;        SP    lower by 2 for each serial byte
; Uses:  D0, DskRtnAdr
; Name:  Apple, Sony.a:1413
; Apple: Drivers/Sony/Sony.a:1413-1435
;---------------------------------------------------------------------------------------------------
GetNxtEdge:
        MOVE.L    (SP)+,DskRtnAdr               ; the stack must be free for the serial data
        ; Wait until the signal is low.
GetNxtEdge.WaitForLow:
        TST.B     (A5)                          ; serial data?
        BMI.S     GetNxtEdge.test
        MOVE.B    (A6),-(SP)                    ; yes: keep it
GetNxtEdge.test:
        TST.B     (A1)
        BMI.S     GetNxtEdge.timer
        TST.B     (A1)                          ; low: read it again
        BPL.S     GetNxtEdge.WaitForHigh
GetNxtEdge.timer:
        BTST      D3,(A3)                       ; did the timer come to its end?
        BEQ.S     GetNxtEdge.WaitForLow
GetNxtEdge.noPulse:
        MOVEQ     #noDriveErr,D0
        BRA.S     DskRtn
        ; Wait until the signal is high.
GetNxtEdge.WaitForHigh:
        TST.B     (A5)                          ; serial data?
        BMI.S     GetNxtEdge.timer2
        MOVE.B    (A6),-(SP)
GetNxtEdge.timer2:
        BTST      D3,(A3)
        BNE.S     GetNxtEdge.noPulse            ; the timer came to its end
        TST.B     (A1)
        BPL.S     GetNxtEdge.WaitForHigh        ; low
        TST.B     (A1)
        BPL.S     GetNxtEdge.WaitForHigh        ; that was only noise
        MOVEQ     #0,D0
        NOP

;---------------------------------------------------------------------------------------------------
; DskRtn                                                                                    $03577A
;
; The common exit of the routines that read and write the disk. These routines collect serial data
; on the stack, thus they keep their return address in DskRtnAdr.
;
; In:    D0.W  result
; Out:   the condition codes agree with D0.W
; Uses:  no registers
; Name:  Apple, SonyUtil.a:839
; Apple: Drivers/Sony/SonyUtil.a:839-841
;---------------------------------------------------------------------------------------------------
DskRtn:
        MOVE.L    DskRtnAdr,-(SP)
        TST.W     D0
        RTS                                     ; returns to the address in DskRtnAdr

;---------------------------------------------------------------------------------------------------
; DiskVBLTask                                                                               $035782
;
; The VBL task of the disk driver. It goes 2 times in a second. It stops the motor of a drive some
; time after the last access. When no drive has power, it looks in each drive for a new disk, and
; looks for the eject signal of a drive.
;
; In:    A0  the VBL task block
; Out:   none
; Uses:  D0, D1, D3, A0-A2
; Name:  Apple, SonyUtil.a:861
; Apple: Drivers/Sony/SonyUtil.a:861-927
;---------------------------------------------------------------------------------------------------
DiskVBLTask:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; also prevents interrupts from the SCC
        MOVEA.L   SonyVars,A1
        MOVE.W    dskVBLTime(A1),vblCount(A0)   ; 30 ticks until the next time
        TST.B     active(A1)
        BNE.S     DiskVBLTask.DiskVBLExit       ; the driver does a request: go away
        TST.W     timeOut(A1)
        BEQ.S     DiskVBLTask.check             ; no motor waits for its stop
        SUBQ.W    #1,timeOut(A1)
        BNE.S     DiskVBLTask.DiskVBLExit       ; no test for new disks while the motor has power
        MOVEQ     #mtrOffAdr,D0
        BSR.W     AdrAndStrb
DiskVBLTask.check:
        MOVEQ     #1,D3                         ; first drive
DiskVBLTask.drive:
        BSR.S     Check4Disk
        ADDQ.W    #1,D3
        CMPI.W    #5,D3                         ; 5 = the last possible drive
        BGT.S     DiskVBLTask.off
        TST.B     passThru(A1)
        BEQ.S     DiskVBLTask.drive             ; 0: a second HD20, drive 5, is possible
        CMPI.W    #4,D3                         ; if not, 4 is the last drive
        BLE.S     DiskVBLTask.drive
DiskVBLTask.off:
        MOVE.B    #$80,wZeroes(A0)              ; the motor bit of the SWIM. This has no effect on an IWM
        TST.B     mtrOff(A0)                    ; A0 = IWM
DiskVBLTask.DiskVBLExit:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; Check4Disk                                                                                $0357D0
;
; Looks for a new disk in one drive, or for the eject signal if there is a disk. It tells the result
; to the application with a disk event. The low word of the event message is the drive number. The
; high word is 0 for a new disk and -1 for the eject signal.
;
; In:    D3.W  drive number, 1-5
;        A1    SonyVars
; Out:   A1    SonyVars
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:932
; Apple: Drivers/Sony/SonyUtil.a:932-990. That version also has code for the Power Manager
;---------------------------------------------------------------------------------------------------
Check4Disk:
        MOVE.W    D3,drive(A1)
        BSR.W     GetDrive                      ; A0 = IWM, A1 = SonyVars, A2 = VIA, D1 = offset of the drive
        TST.B     installed(A1,D1.W)
        BMI.S     Check4Disk.CkExit             ; $FF: no such drive
        TST.B     diskInPlace(A1,D1.W)
        BGT.S     Check4Disk.CkEject            ; a disk: look for the eject signal
        BEQ.S     Check4Disk.CkDIP              ; no disk: look for a new one
        ; A negative value: the drive ejected its disk a short time before. The driver counts
        ; up to 0 before it looks for a disk again, because that disk can be in the drive until
        ; then.
        ADDQ.B    #1,diskInPlace(A1,D1.W)
        BMI.S     Check4Disk.CkInval            ; wait more
        BRA.S     Check4Disk.CkDIP
        ; There is a disk. Look for the eject signal.
Check4Disk.CkEject:
        CMPI.W    #4,drive(A1)
        BGE.S     Check4Disk.CkExit             ; an HD20 has no such signal
        BSR.W     DiskSel1
        BSR.S     CkEjSw
        BPL.S     Check4Disk.CkExit             ; no signal
        MOVEQ     #-1,D0                        ; the high word -1: the eject signal
        MOVE.W    drive(A1),D0
        MOVEA.W   #diskInsertEvt,A0
        _PostEvent
        BRA.S     Check4Disk.CkExit
        ; There is no disk. Look for a new one.
Check4Disk.CkDIP:
        BSR.W     DiskSel1
        CMPI.W    #4,drive(A1)
        BLT.S     Check4Disk.floppy             ; a floppy disk drive
        TST.B     mfmMode(A1)
        BPL.S     Check4Disk.iwm                ; the registers of the IWM
        MOVE.B    #$F2,wPhase(A0)               ; CA1 = 1, the others 0: the idle state of the HD20
        BRA.S     Check4Disk.sense
Check4Disk.iwm:
        TST.B     (A0)                          ; HD20: ph0 and ph2 low, the idle state
        TST.B     ph2L(A0)
Check4Disk.sense:
        BSR.W     Sense
        BMI.S     Check4Disk.new                ; the handshake line is high: there is an HD20
        BRA.S     Check4Disk.CkExit
Check4Disk.floppy:
        MOVEQ     #dipAdr,D0
        BSR.W     AdrAndSense
        BMI.S     Check4Disk.CkExit             ; no disk
Check4Disk.new:
        BSR.S     CkEjSw                        ; removes an eject signal from before
        MOVEQ     #diskInsertEvt,D0
        MOVEA.L   D0,A0                         ; the high word of D0 is 0: a new disk
        MOVE.W    drive(A1),D0
        _PostEvent
        BNE.S     Check4Disk.CkInval            ; the event queue does not take it: the next call tries again
        ADDQ.B    #1,diskInPlace(A1,D1.W)       ; 1 = there is a disk, but the driver did not read it
Check4Disk.CkInval:
        ST        0(A1,D1.W)                    ; the track of the head is not known
        MOVEA.L   IWM,A0                        ; A0 had the event number
Check4Disk.CkExit:
        RTS

;---------------------------------------------------------------------------------------------------
; CkEjSw                                                                                    $035858
;
; Reads the eject signal of the selected drive, and resets it in the drive if it is on. An HD20 and
; a drive with one head have no such signal.
;
; In:    the driver must select the drive before the call
;        A1, D1.W  SonyVars and the offset of the drive in it
; Out:   condition codes: N = 1 if the signal is on
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:995
; Apple: Drivers/Sony/SonyUtil.a:995-1007. In 1994 it also ignores the signal of a SuperDrive
;---------------------------------------------------------------------------------------------------
CkEjSw:
        TST.B     sides(A1,D1.W)
        BPL.S     CkEjSw.exit                   ; an HD20, or one head: a 400K drive. N = 0
        MOVEQ     #ejectLAdr,D0
        BSR.W     AdrAndSense
        BPL.S     CkEjSw.exit                   ; off
        MOVEQ     #rdDta1Adr,D0                 ; a pulse at this address resets the signal
        BSR.W     AdrAndStrb
        MOVEQ     #-1,D0                        ; N = 1
CkEjSw.exit:
        RTS
MarkTbl:
        ; The bytes that go before the data: 6 sync bytes and the start of a data mark. The IWM
        ; needs the sync bytes to find the bit position. Together they are 48 bits, and the IWM
        ; reads them as 5 bytes of value $FF. It sees two 0 bits more after each $FF, but not after
        ; the last one. Thus it moves by 2 bits until it is correct.
        DC.B      $FF,$3F,$CF,$F3,$FC,$FF,$D5,$AA ; the last byte of the mark, $AD, comes from Nibl

;---------------------------------------------------------------------------------------------------
; SonyWrData                                                                                $035878
;
; Writes the data of a sector. For a GCR disk the work is in the routine at the RAM vector jWrData.
; In this ROM that is jtWrData. For an MFM disk it is mWrData.
;
; In:    A0      buffer with 512 bytes
;        A4-A6   as from jtRdAddr
;        SonyVars: drive
; Out:   see jtWrData, jtMWrData
; Uses:  D0-D7, A0-A4, DskRtnAdr
; Name:  Apple (WrData, SonyWrite.a:122)
; Apple: Drivers/Sony/SonyWrite.a:122-129
;---------------------------------------------------------------------------------------------------
SonyWrData:
        BSR.W     GetDrv1
        TST.B     mfmDisk(A1,D1.W)
        BMI.W     mWrData                       ; an MFM disk
        LEA       MarkTbl(PC),A2
        MOVE.L    jWrData,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtWrData                                                                                  $03588E
;
; Writes the data mark after an address mark: 6 sync bytes, 3 start bytes, the sector number, 524
; data bytes, a checksum of 3 bytes, and 2 end bytes. The first 12 data bytes are the file tags from
; BufTgFNum. The other 512 come from the buffer. See jtRdData for the form of the data and for the
; checksum.
;
; While one disk byte goes to the disk, the routine prepares the next one. Thus the instructions for
; the bytes A, B and C of a group are mixed. The sector number goes through the loop as byte C of a
; group before the data.
;
; In:    A0         buffer with 512 bytes
;        A2         MarkTbl
;        A4         address of the IWM data register
;        A5, A6     as from jtSetUpPoll. Interrupts are off
;        TagData+1  sector number, then the 12 bytes of tags
; Out:   D0.W       0, or -74 = the processor was too slow for the disk
;        SP         lower by 2 for each serial byte
;        The condition codes agree with D0.W
; Uses:  D0-D7, A1-A3, DskRtnAdr
; Name:  Apple, SonyWrite.a:131
; Apple: Drivers/Sony/SonyWrite.a:131-420
;---------------------------------------------------------------------------------------------------
jtWrData:
        MOVE.L    (SP)+,DskRtnAdr               ; the stack must be free for the serial data
        LEA       TagData+1,A1
        MOVE.L    #$2010009,D4                  ; 2 counters: the tags in the low word, the 512 bytes in the high word
        MOVEQ     #0,D2                         ; D2 and D3 become indexes into the table
        MOVEQ     #0,D3
        MOVEA.L   IWM,A3
        TST.B     q6H(A3)
        MOVEQ     #6,D0                         ; 6 bytes in the first loop
        MOVEQ     #0,D5                         ; SA
        MOVE.B    (A2)+,q7H(A3)                 ; this starts the write, with the first sync byte
        LEA       q6H(A3),A3                    ; a write to this address gives the IWM its next byte
        MOVEQ     #0,D6                         ; SB
        MOVEQ     #0,D7                         ; SC
jtWrData.WrHead:
        MOVE.B    (A2)+,D1                      ; the next sync byte or mark byte
jtWrData.wait:
        TST.B     (A4)                          ; bit 7 = 1: the IWM can get a byte
        BPL.S     jtWrData.wait
        MOVE.B    D1,(A3)
        TST.B     (A5)                          ; serial data?
        BMI.S     jtWrData.count
        MOVE.B    (A6),-(SP)                    ; yes: keep it
jtWrData.count:
        SUBQ.W    #1,D0
        BNE.S     jtWrData.WrHead
        MOVE.B    (A2)+,D1                      ; the last one of the 8 bytes: $AA
        LEA       Nibl(PC),A2
jtWrData.waitAA:
        TST.B     (A4)
        BPL.S     jtWrData.waitAA
        MOVE.B    D1,(A3)
        MOVEQ     #$B,D1                        ; the 6-bit value for the disk byte $AD, as if it were byte B
        MOVE.B    (A1)+,D2                      ; the sector number, as if it were byte C
        BRA.S     jtWrData.WrData2              ; into the middle of the loop
        ; The tags are complete. Go on with the buffer.
jtWrData.WrDataSw:
        MOVEA.L   A0,A1
        ; The loop. Each pass writes 4 disk bytes, for 3 bytes of data.
jtWrData.WrData1:
        ADDX.B    D2,D7                         ; SC = SC + C + X
        EOR.B     D6,D2                         ; C XOR SB
        MOVE.B    D2,D3                         ; D3 = A7 A6 B7 B6, then the byte C
        LSR.W     #6,D3                         ; D3 = 00 A7 A6 B7 B6 C7 C6
jtWrData.waitHigh:
        TST.B     (A4)
        BPL.S     jtWrData.waitHigh
        MOVE.B    0(A2,D3.W),(A3)               ; the 2 high bits of A, B and C
        SUBQ.W    #3,D4                         ; this destroys the X flag
        MOVE.B    D7,D3                         ; these 2 instructions only copy bit 7 of SC into the X flag
        ADD.B     D7,D3
        ROL.B     #1,D7                         ; SC rotates
        ANDI.B    #$3F,D0                       ; the 6 low bits of A
jtWrData.serialA:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtWrData.waitA
        MOVE.B    (A6),-(SP)
jtWrData.waitA:
        TST.B     (A4)
        BPL.S     jtWrData.serialA
        MOVE.B    0(A2,D0.W),(A3)               ; A goes out
jtWrData.WrData2:
        MOVE.B    (A1)+,D0                      ; the next A
        ADDX.B    D0,D5                         ; SA = SA + A + X
        EOR.B     D7,D0                         ; A XOR SC
        MOVE.B    D0,D3
        ROL.W     #2,D3                         ; D3 collects the high bits of A
        ANDI.B    #$3F,D1
jtWrData.waitB:
        TST.B     (A4)
        BPL.S     jtWrData.waitB
        MOVE.B    0(A2,D1.W),(A3)               ; B of the group before goes out
        MOVE.B    (A1)+,D1                      ; the next B
        ADDX.B    D1,D6                         ; SB = SB + B + X
        EOR.B     D5,D1                         ; B XOR SA
        MOVE.B    D1,D3
        ROL.W     #2,D3                         ; D3 collects the high bits of B
        ANDI.B    #$3F,D2
        TST.B     (A5)                          ; serial data?
        BMI.S     jtWrData.waitC
        MOVE.B    (A6),-(SP)
jtWrData.waitC:
        TST.B     (A4)
        BPL.S     jtWrData.waitC
        MOVE.B    0(A2,D2.W),(A3)               ; C of the group before goes out
        MOVE.B    (A1)+,D2                      ; the next C
        TST.W     D4                            ; the end of this buffer?
        BNE.S     jtWrData.WrData1
        SWAP      D4                            ; the counter for the 512 bytes, or 0
        BNE.S     jtWrData.WrDataSw
        ; The end. 524 is not a multiple of 3, thus the last group has only A and B.
jtWrData.WrLast2:
        CLR.B     D3                            ; no byte C
        LSR.W     #6,D3
jtWrData.lastHigh:
        TST.B     (A4)
        BPL.S     jtWrData.lastHigh
        MOVE.B    0(A2,D3.W),(A3)
        MOVE.B    D5,D3                         ; the high bits of the checksum, while the disk byte goes out
        ROL.W     #2,D3
        MOVE.B    D6,D3
        ROL.W     #2,D3
        ANDI.B    #$3F,D0
jtWrData.lastA:
        TST.B     (A4)
        BPL.S     jtWrData.lastA
        MOVE.B    0(A2,D0.W),(A3)
        ANDI.B    #$3F,D1
        TST.B     (A5)
        BMI.S     jtWrData.lastB
        MOVE.B    (A6),-(SP)
jtWrData.lastB:
        TST.B     (A4)
        BPL.S     jtWrData.lastB
        MOVE.B    0(A2,D1.W),(A3)
        ; Write the 3 parts of the checksum as 4 disk bytes.
        MOVE.B    D7,D3
        LSR.W     #6,D3                         ; the 2 high bits of SA, SB and SC
jtWrData.sumHigh:
        TST.B     (A4)
        BPL.S     jtWrData.sumHigh
        MOVE.B    0(A2,D3.W),(A3)
        ANDI.B    #$3F,D5
jtWrData.sumA:
        TST.B     (A4)
        BPL.S     jtWrData.sumA
        MOVE.B    0(A2,D5.W),(A3)
        ANDI.B    #$3F,D6
        TST.B     (A5)
        BMI.S     jtWrData.sumB
        MOVE.B    (A6),-(SP)
jtWrData.sumB:
        TST.B     (A4)
        BPL.S     jtWrData.sumB
        MOVE.B    0(A2,D6.W),(A3)
        ANDI.B    #$3F,D7
jtWrData.sumC:
        TST.B     (A4)
        BPL.S     jtWrData.sumC
        MOVE.B    0(A2,D7.W),(A3)
        ; Write the 2 end bytes and 2 bytes more, because the drive must have power for the write
        ; until the end bytes are complete.
        LEA       jtWrData.TrailMks(PC),A2
        MOVEQ     #3,D2
jtWrData.WrSlip:
        MOVE.B    (A4),D1                       ; the last value of D1 tells if all bytes came in time
        BPL.S     jtWrData.WrSlip
        MOVE.B    (A2)+,(A3)
        TST.B     (A5)                          ; serial data?
        BMI.S     jtWrData.endNext
        MOVE.B    (A6),-(SP)
jtWrData.endNext:
        DBF       D2,jtWrData.WrSlip
        MOVEQ     #0,D0
        BTST      #6,D1                         ; bit 6 = 0: the IWM had no byte to write
        BNE.S     jtWrData.off
        MOVEQ     #wrUnderrun,D0
jtWrData.off:
        TST.B     q7L-q6H(A3)                   ; the write stops
        BRA.W     DskRtn
jtWrData.TrailMks:
        DC.B      $DE,$AA,$FF,$FF               ; the 2 end bytes, and 2 bytes more
Nibl:
        DC.B      $96,$97,$9A,$9B,$9D,$9E,$9F,$A6,$A7,$AB,$AC,$AD,$AE,$AF,$B2,$B3 ; $00-$0F
        DC.B      $B4,$B5,$B6,$B7,$B9,$BA,$BB,$BC,$BD,$BE,$BF,$CB,$CD,$CE,$CF,$D3 ; $10-$1F
        DC.B      $D6,$D7,$D9,$DA,$DB,$DC,$DD,$DE,$DF,$E5,$E6,$E7,$E9,$EA,$EB,$EC ; $20-$2F
        DC.B      $ED,$EE,$EF,$F2,$F3,$F4,$F5,$F6,$F7,$F9,$FA,$FB,$FC,$FD,$FE,$FF ; $30-$3F

;---------------------------------------------------------------------------------------------------
; Check4SWIM                                                                                $035A18
;
; Finds which disk chip the machine has, an IWM or a SWIM, and writes the result into isSWIM. A SWIM
; starts as an IWM. A sequence of 4 writes to the mode register changes it to its own registers. An
; IWM does not change. The test then writes 3 values into the phase register and reads them again.
; Only a SWIM gives them back. At the end the chip has the registers of the IWM again. The 3 values
; are safe for an HD20 on the port, because they are the states in which it tells its type
; (SonyMFM.a:357).
;
; In:    none
; Out:   A1.L  SonyVars, with isSWIM = $FF if there is a SWIM
; Uses:  D0, A0, A1
; Apple: Drivers/Sony/SonyMFM.a:264-343 (later, with the SWIM2 also)
; Name:  Apple, SonyMFM.a:264
;---------------------------------------------------------------------------------------------------
Check4SWIM:
        MOVEA.L   SonyVars,A1
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVEA.L   IWM,A0
        TST.B     intDrive(A0)                  ; select the internal drive
        TST.B     q7L(A0)                       ; q7 low, motor off, q6 high: a write goes to the mode register
        TST.B     mtrOff(A0)
        TST.B     q6H(A0)
        MOVEQ     #$40+iwmMode,D0               ; bit 6 is the key
        MOVE.B    D0,q7H(A0)                    ; bit 6 = 1, 0, 1, 1: the chip changes to its own registers
        MOVE.B    #$17,q7H(A0)
        MOVE.B    D0,q7H(A0)
        MOVE.B    D0,q7H(A0)
        MOVEQ     #-$B,D0                       ; $F5: the 4 lines are outputs, with the state 5
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0                 ; the same value?
        BNE.S     Check4SWIM.isIWM              ; no: an IWM
        MOVEQ     #-$A,D0                       ; $F6
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.S     Check4SWIM.isIWM
        MOVEQ     #-9,D0                        ; $F7
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.S     Check4SWIM.isIWM
        ST        isSWIM(A1)                    ; all 3 are correct
        MOVE.B    #$F8,wZeroes(A0)              ; clear the 5 high bits of the mode. Bit 6 = 0: back to the registers of the IWM
Check4SWIM.isIWM:
        TST.B     q7L(A0)                       ; go out of the write state
        TST.B     q6L(A0)
        TST.B     mtrOn(A0)                     ; the drive has its enable again
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; SetChipMode                                                                               $035A88
;
; Gives the disk chip the correct registers for the disk in the drive: those of the IWM for a GCR
; disk (400K or 800K), or those of the SWIM for an MFM disk (720K or 1440K). mfmDisk of the drive
; tells which. With an IWM in the machine it calls only SetIWMMode. The chip can have the incorrect
; registers. Thus the routine first finds the present state with the same 3 values as Check4SWIM.
;
; In:    SonyVars: drive, and mfmDisk of that drive
;        A0.L  the IWM. The routine uses it only if isSWIM is 0
; Out:   D0.W  0, or initIWMErr. The condition codes agree with it
;        A1.L  SonyVars, with the new mfmMode
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, A0-A2
; Apple: Drivers/Sony/SonyMFM.a:361-472 (later, with the SWIM2 also)
; Name:  Apple, SonyMFM.a:361
;---------------------------------------------------------------------------------------------------
SetChipMode:
        BSR.W     GetDrv1
        TST.B     isSWIM(A1)                    ; a SWIM?
        BPL.W     SetIWMMode                    ; no
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVEQ     #1,D2                         ; 2 tries to change to the registers of the SWIM
SetChipMode.try:
        MOVEA.L   IWM,A0                        ; the chip
        MOVE.B    #$38,wZeroes(A0)              ; stop a transfer: clear HDSEL, write and ACTION
        MOVEQ     #-$B,D0                       ; $F5
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.S     SetChipMode.iwmRegs           ; not the same: the registers are those of the IWM
        MOVEQ     #-$A,D0                       ; $F6
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.S     SetChipMode.iwmRegs
        MOVEQ     #-9,D0                        ; $F7
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.S     SetChipMode.iwmRegs
        ; The chip has the registers of the SWIM.
        TST.B     mfmDisk(A1,D1.W)              ; an MFM disk?
        BMI.S     SetChipMode.setUp             ; yes: they are correct
        MOVE.B    #$F8,wZeroes(A0)              ; no: change to the registers of the IWM
        TST.B     q7L(A0)                       ; and go out of the write state
        ; The chip has the registers of the IWM.
SetChipMode.iwmRegs:
        CLR.B     mfmMode(A1)
        MOVE.L    D2,-(SP)                      ; SetIWMMode changes D2. Without this save, a bad chip can cause an endless loop
        BSR.W     SetIWMMode
        MOVE.L    (SP)+,D2
        TST.W     D0
        BNE.S     SetChipMode.done              ; the chip does not accept its mode
        TST.B     mfmDisk(A1,D1.W)
        BPL.S     SetChipMode.done              ; a GCR disk: this is correct
        TST.B     q7L(A0)
        TST.B     mtrOff(A0)
        TST.B     q6H(A0)
        MOVEQ     #$40+iwmMode,D0               ; the 4 writes that change the registers, as in Check4SWIM
        MOVE.B    D0,q7H(A0)
        MOVE.B    #$17,q7H(A0)
        MOVE.B    D0,q7H(A0)
        MOVE.B    D0,q7H(A0)
        DBF       D2,SetChipMode.try            ; examine the registers again
        BRA.S     SetChipMode.failed            ; after 2 tries: an error
        ; The registers are those of the SWIM, and the disk is an MFM disk.
SetChipMode.setUp:
        MOVE.B    #$38,wZeroes(A0)              ; stop a transfer
        MOVE.B    #$C0,wIWMConfig(A0)           ; the IWM timer can stop early, and it takes twice the time, for a clock of 16 MHz
        MOVEQ     #$20,D0                       ; bit 4 = 0: the error correction is off
        MOVE.B    D0,wSetup(A0)
        CMP.B     rSetup(A0),D0                 ; the same value?
        BNE.S     SetChipMode.bad               ; no
        BSR.S     SetParams                     ; write the 16 parameters, if the chip has different ones
        BEQ.S     SetChipMode.setMode
SetChipMode.bad:
        MOVE.B    #$F8,wZeroes(A0)              ; back to the registers of the IWM
SetChipMode.failed:
        TST.B     q7L(A0)                       ; go out of the write state
        MOVEQ     #initIWMErr,D0
SetChipMode.setMode:
        SEQ       mfmMode(A1)                   ; $FF if there was no error
SetChipMode.done:
        MOVE.W    (SP)+,SR
        TST.W     D0                            ; the condition codes for the caller
        RTS

;---------------------------------------------------------------------------------------------------
; SetParams                                                                                 $035B48
;
; Writes the 16 parameters of the SWIM. They tell the chip how long the times between 2 pulses can
; be, for a read, and when to make the pulses, for a write. If the chip has the correct values, the
; routine does not write. The table mParamZones can give each zone of tracks its own set. But it
; uses the first set for all 80 tracks, and the two sets are equal.
;
; In:    A0.L  the disk chip, with the registers of the SWIM
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive. The track is there
; Out:   D0.W  0, or initIWMErr after 5 tries. The condition codes agree with it
; Uses:  D0, D2, A2
; Apple: Drivers/Sony/SonyMFM.a:491-571. That version also has code for the SWIM2, but
;        no zones
; Name:  Apple, SonyMFM.a:491
;---------------------------------------------------------------------------------------------------
SetParams:
        MOVE.W    track(A1,D1.W),D0
        LEA       SetParams.zones(PC),A2        ; 2 bytes before mParamZones
        ; Find the zone: each entry has the last track plus 1, and the offset of the set.
SetParams.zone:
        ADDQ.W    #2,A2
        CMP.W     (A2)+,D0
        BGE.S     SetParams.zone                ; the track is in a later zone
        MOVE.W    (A2),D0
        LEA       mParamZones(PC,D0.W),A2       ; A2 = the set
        MOVEQ     #5-1,D2                       ; 5 tries
SetParams.try:
        MOVE.B    #$38,wZeroes(A0)              ; a write to the mode register also sets the counter of the parameters to 0
        SWAP      D2                            ; keep the number of tries in the high word
        MOVEQ     #16-1,D0
        ; Read the 16 values. The table has them from 15 to 0, thus D0 counts down.
SetParams.compare:
        MOVE.W    (SP),(SP)                     ; no effect, but it takes time. The SWIM needs time between 2 accesses
        MOVE.B    rParams(A0),D2
        CMP.B     0(A2,D0.W),D2
        DBNE      D0,SetParams.compare
        BNE.S     SetParams.write               ; one is different
        MOVEQ     #0,D0                         ; all are correct
        RTS
SetParams.write:
        MOVE.B    #$38,wZeroes(A0)              ; the counter to 0 again
        MOVEQ     #16-1,D0
SetParams.next:
        MOVE.W    (SP),(SP)                     ; time for the chip
        MOVE.B    0(A2,D0.W),wParams(A0)
        DBF       D0,SetParams.next
        SWAP      D2                            ; the number of tries
        DBF       D2,SetParams.try              ; read them again
        MOVEQ     #initIWMErr,D0
SetParams.zones:
        RTS
mParamZones:
        ; The zones of tracks, for SetParams: the last track plus 1, and the offset of the set.
        DC.W      80,mParams-mParamZones        ; tracks 0 to 79: the first set
        DC.W      80,mParams2-mParamZones       ; the other 3 zones have no tracks, thus the second set has no use
        DC.W      80,mParams-mParamZones
        DC.W      80,mParams-mParamZones
mParams:
        ; The parameters of the SWIM, from 15 to 0. A time has a unit of half a clock, and the chip
        ; adds 2 clocks (3 for MIN). S is a short time between 2 pulses, 2 microseconds. L is a long
        ; one, 3 or 4 microseconds. A name such as LSS has the time before, this time, and the next
        ; one.
        DC.B      $3B,$57,$1B,$97               ; 15: TIME1, 14: EARLY/NORMAL, 13: TIME0, 12: LATE/NORMAL
        DC.B      $19,$19,$2F,$2F               ; 11: LLS, 10: LLL, 9: LSS, 8: LSL
        DC.B      $1B,$1B,$18,$18               ; 7: CSLS, 6: RPT, 5: SLS, 4: SLL
        DC.B      $2E,$2E,$41,$18               ; 3: SSS, 2: SSL, 1: MULT, 0: MIN
mParams2:
        ; The second set. It is the same as the first one.
        DC.B      $3B,$57,$1B,$97               ; 15: TIME1, 14: EARLY/NORMAL, 13: TIME0, 12: LATE/NORMAL
        DC.B      $19,$19,$2F,$2F               ; 11: LLS, 10: LLL, 9: LSS, 8: LSL
        DC.B      $1B,$1B,$18,$18               ; 7: CSLS, 6: RPT, 5: SLS, 4: SLL
        DC.B      $2E,$2E,$41,$18               ; 3: SSS, 2: SSL, 1: MULT, 0: MIN
        ; 32 bytes without a use. The 1994 source says that they keep space for 2 more sets
        ; (SonyMFM.a:627-632).
        DC.B      'SO...WHAT ARE YOU STARING AT?   '

;---------------------------------------------------------------------------------------------------
; ChkDiskType                                                                               $035BEA
;
; Finds the format of a new disk. PrepNewDisk jumps here before the first access. The format can be
; MFM only if the machine has a SWIM and a SuperDrive. The routine first tries to read a GCR sector.
; If there is no such sector, it changes the drive to MFM. For a 1 MB disk, it then tries to read an
; MFM sector. The drive tells if the disk is a 2 MB disk. Such a disk with a GCR format gives the
; error gcrOnMFMErr. The driver does not accept it. This code is no subroutine. Recal can return to
; the caller of the caller, thus the stack must be the same as in jtDiskPrime.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive, with mfmDisk = 0
; Out:   to CkWrProt, with mfmDisk and twoMegFmt set, or to DskRWOff with an error
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Apple: Drivers/Sony/SonyMFM.a:659-691
; Name:  Apple, SonyMFM.a:659
;---------------------------------------------------------------------------------------------------
ChkDiskType:
        MOVE.B    isSWIM(A1),D0
        AND.B     mfmDrive(A1,D1.W),D0          ; a SWIM and a SuperDrive?
        BPL.S     ChkDiskType.done              ; no: it is a GCR disk
        MOVEQ     #twoMegAdr,D0
        BSR.W     AdrAndSense
        SPL       twoMegFmt(A1,D1.W)            ; $FF: a 2 MB disk
        BSR.S     GetASector                    ; read a GCR sector
        TST.W     D0
        BMI.S     ChkDiskType.notGCR            ; there is none
        MOVE.B    twoMegFmt(A1,D1.W),mfmDisk(A1,D1.W) ; a 1 MB disk: GCR. A 2 MB disk: mark it as MFM
        BPL.S     ChkDiskType.done              ; a 1 MB disk
        ADDQ.B    #1,diskInPlace(A1,D1.W)       ; 3: the disk is ready, but its format is not usual. The next read or write examines it again, because it is not 2
        MOVE.W    #gcrOnMFMErr,D0
        BRA.W     DskRWOff
ChkDiskType.notGCR:
        ST        mfmDisk(A1,D1.W)              ; try MFM
        BSR.W     Recal                         ; also changes the chip and the drive to MFM
        BNE.S     ChkDiskType.noMFM             ; error
        TST.B     twoMegFmt(A1,D1.W)
        BMI.S     ChkDiskType.done              ; a 2 MB disk can only be MFM
        BSR.S     GetASector                    ; read an MFM sector
        SUBI.B    #$22,D3                       ; $22 = a sector of 512 bytes
        OR.W      D3,D0
        BEQ.S     ChkDiskType.done              ; correct, and no error: a 720K disk
ChkDiskType.noMFM:
        MOVE.B    twoMegFmt(A1,D1.W),mfmDisk(A1,D1.W) ; a 1 MB disk is GCR, or it has no format
ChkDiskType.done:
        BRA.W     CkWrProt                      ; continue the request

;---------------------------------------------------------------------------------------------------
; GetASector                                                                                $035C3C
;
; Tries up to 6 times to read the address of a sector on side 0. ChkDiskType uses it to see if a
; format is on the disk.
;
; In:    A1.L  SonyVars, with drive = the current drive
; Out:   D0.W  0 or positive, or the last error
;        D3.B  the format byte of the sector
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D5, A0-A6, and what the routine in PollProc changes
; Apple: Drivers/Sony/SonyMFM.a:693-703
; Name:  Apple, SonyMFM.a:693
;---------------------------------------------------------------------------------------------------
GetASector:
        MOVEQ     #6-1,D1
GetASector.try:
        MOVE.W    D1,-(SP)
        MOVE.W    SR,-(SP)
        CLR.W     sideTrack(A1)                 ; side 0, because the disk can be a 400K disk
        BSR.W     xRdAddrSetup                  ; stops the interrupts and reads
        BSR.W     EmptyPD                       ; the serial data goes to its driver
        MOVE.W    (SP)+,SR
        MOVE.W    (SP)+,D1
        TST.W     D0
        DBPL      D1,GetASector.try             ; again after an error
        BRA.W     GetDrv1

;---------------------------------------------------------------------------------------------------
; mAdrDisk                                                                                  $035C5C
;
; Puts the address of a drive signal on the 4 control lines, if the chip has the registers of the
; SWIM. AdrDisk jumps here. One write to the phase register sets CA0, CA1 and CA2. SEL comes from
; the VIA.
;
; In:    D0.W  the address: bit 3 = CA1, bit 2 = CA0, bit 1 = SEL, bit 0 = CA2
;        A0.L  the disk chip
;        A2.L  the VIA
; Out:   none
; Uses:  no register
; Apple: Drivers/Sony/SonyMFM.a:722-740
; Name:  Apple, SonyMFM.a:722
;---------------------------------------------------------------------------------------------------
mAdrDisk:
        MOVE.B    #$F3,wPhase(A0)               ; CA0 = CA1 = 1, because SEL must change only then
        BTST      #1,D0
        BEQ.S     mAdrDisk.selLow
        BSET      #vHeadSel,vBufD(A2)           ; SEL = 1
        BRA.S     mAdrDisk.others
mAdrDisk.selLow:
        BCLR      #vHeadSel,vBufD(A2)
mAdrDisk.others:
        MOVE.B    mPhaseTbl(PC,D0.W),wPhase(A0) ; the other 3 lines for this address
        RTS
mPhaseTbl:
        ; The values for the phase register. The lines are outputs, thus the high 4 bits are 1.
        DC.B      $F0,$F4,$F0,$F4,$F1,$F5,$F1,$F5 ; addresses 0 to 7
        DC.B      $F2,$F6,$F2,$F6,$F3,$F7,$F3,$F7 ; addresses 8 to 15
        DC.B      'SWC!'                        ; the initials of Steve Christensen, who wrote this code (SonyMFM.a:6)

;---------------------------------------------------------------------------------------------------
; mSense                                                                                    $035C92
;
; Reads the signal of the drive that the control lines select, if the chip has the registers of the
; SWIM. Sense jumps here.
;
; In:    A0.L  the disk chip
; Out:   D0.B, N flag  $FF if the signal is 1, or 0
; Uses:  D0
; Apple: Drivers/Sony/SonyMFM.a:759-762
; Name:  Apple, SonyMFM.a:759
;---------------------------------------------------------------------------------------------------
mSense:
        BTST      #3,rHandshake(A0)             ; bit 3 is the sense line
        SNE       D0                            ; the same form as the IWM: the result in bit 7
        TST.B     D0
        RTS

;---------------------------------------------------------------------------------------------------
; mPulse                                                                                    $035C9E
;
; Gives a pulse on the strobe line LSTRB, if the chip has the registers of the SWIM. The drive then
; does the command that the control lines select. Pulse jumps here.
;
; In:    A0.L  the disk chip
; Out:   none
; Uses:  no register
; Apple: Drivers/Sony/SonyMFM.a:780-797
; Name:  Apple, SonyMFM.a:780
;---------------------------------------------------------------------------------------------------
mPulse:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVE.L    D0,-(SP)
        MOVEQ     #-8,D0                        ; $F8: phase 3 = LSTRB
        OR.B      rPhase(A0),D0                 ; with the 3 other lines as they are
        MOVE.B    D0,wPhase(A0)                 ; LSTRB = 1
        NOP                                     ; makes the pulse longer
        SUBQ.B    #8,D0
        MOVE.B    D0,wPhase(A0)                 ; LSTRB = 0
        MOVE.L    (SP)+,D0
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; mDiskSelect                                                                               $035CBE
;
; Selects a drive, if the chip has the registers of the SWIM. jtDiskSel jumps here. The steps are
; those of jtDiskSel: xDriveSel for the 2 internal drives of an SE, and pulses on LSTRB for the
; chain of external drives.
;
; In:    A0-A2, D1  as from GetDrive
; Out:   none
; Uses:  D0, and SR for a short time
; Apple: Drivers/Sony/SonyMFM.a:814-837 (later, for one internal and one external drive)
; Name:  Apple, SonyMFM.a:814
;---------------------------------------------------------------------------------------------------
mDiskSelect:
        CMPI.W    #drive2,D1
        BGT.S     mDiskSelect.external          ; an external drive
        BSR.W     xDriveSel                     ; only an SE: select one of its 2 internal drives
        NOP                                     ; the SE FDHD has longer code here
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
mDiskSelect.internal:
        MOVE.B    #4,wZeroes(A0)                ; external enable off
        MOVE.B    #$82,wOnes(A0)                ; internal enable and motor bit on
        RTS
mDiskSelect.external:
        MOVE.B    #$F7,wPhase(A0)               ; CA0 = CA1 = CA2 = 1, the address drvExstAdr, in case the port is on
        BCLR      #vHeadSel,vBufD(A2)
        TST.B     passThru(A1)
        BEQ.S     mDiskSelect.chain             ; the chain operates
        MOVE.B    #2,wZeroes(A0)                ; no chain: internal enable off
        MOVE.B    #$84,wOnes(A0)                ; external enable and motor bit on
        RTS
mDiskSelect.chain:
        CMPI.W    #drive3,D1
        BNE.S     mDiskSelect.dcd               ; a DCD
        MOVE.B    #2,wZeroes(A0)
        MOVE.B    #$84,wOnes(A0)
        MOVEQ     #2,D0                         ; the floppy drive is the last one. Go through a maximum of 2 DCDs
mDiskSelect.walk:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        BRA.S     mDiskSelect.test
mDiskSelect.nextDrive:
        MOVE.B    #$FF,wPhase(A0)               ; LSTRB = 1: select the next drive in the chain
        MOVE.L    (SP),(SP)                     ; a short delay
        MOVE.B    #$F7,wPhase(A0)               ; LSTRB = 0
        MOVE.L    (SP),(SP)
        MOVE.B    #$F5,wPhase(A0)               ; CA1 low and high again
        MOVE.L    (SP),(SP)
        MOVE.B    #$F7,wPhase(A0)
        MOVE.L    (SP),(SP)
mDiskSelect.test:
        BTST      #3,rHandshake(A0)             ; the sense line
        DBEQ      D0,mDiskSelect.nextDrive      ; stop at a floppy drive (0), or after the correct number of DCDs
        MOVE.W    (SP)+,SR
        RTS
        ; A DCD. Remove the enable first, then the chain starts at the first DCD again. In contrast
        ; to the 2 paths above, this one does not set the enable of the internal drives to 0.
mDiskSelect.dcd:
        MOVE.B    #4,wOnes(A0)                  ; external enable
        MOVE.B    #$80,wZeroes(A0)              ; motor bit off
        MOVE.W    drive(A1),D0
        MOVE.L    (SP),(SP)                     ; a short delay
        MOVE.B    #$80,wOnes(A0)                ; motor bit on
        SUBQ.W    #firstDCDNum,D0               ; D0 = number of DCDs before this one
        BRA.S     mDiskSelect.walk

;---------------------------------------------------------------------------------------------------
; mGetTrack                                                                                 $035D6C
;
; Finds the track, the side and the sector of a block on an MFM disk. GetTrack jumps here. All
; tracks of an MFM disk have the same number of sectors, thus one division is sufficient.
;
; In:    D0.L  number of the block on the disk
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Out:   to gtResume, or to DskParmErr for a block that is not on the disk
;        D0.W  number of the first sector, less 1
;        D2.W  -1, because the sectors of an MFM disk start with 1
;        D3.W  sectors on a track, plus 1
;        D5.W  the track
;        D6.B  $FF for side 1, or 0
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Apple: Drivers/Sony/SonyMFM.a:859-877
; Name:  Apple, SonyMFM.a:859
;---------------------------------------------------------------------------------------------------
mGetTrack:
        MOVEQ     #$5A,D2                       ; 90 * 16 = 1440 blocks: a 720K disk
        LSL.W     #4,D2
        MOVEQ     #9,D3                         ; 9 sectors on a track
        TST.B     twoMegFmt(A1,D1.W)
        BPL.S     mGetTrack.size
        ADD.W     D2,D2                         ; a 1440K disk: 2880 blocks
        MOVEQ     #$12,D3                       ; and 18 sectors
mGetTrack.size:
        CMP.L     D2,D0                         ; is the block on the disk?
        BGE.W     DskParmErr
        DIVU.W    D3,D0                         ; low word: 2 * track + side. High word: the sector
        LSR.W     #1,D0                         ; the side goes into the carry flag
        SCS       D6
        MOVE.W    D0,D5
        SWAP      D0                            ; D0 = the sector, from 0
        MOVEQ     #-1,D2
        ADDQ.W    #1,D3
        BRA.W     gtResume                      ; the common code for GCR and MFM
mAddrMarks:
        ; The address mark of an MFM sector. The 3 bytes $A1 are mark bytes, which have a missing
        ; pulse.
        DC.B      $A1,$A1,$A1,$FE

;---------------------------------------------------------------------------------------------------
; mRdAddr                                                                                   $035D98
;
; Reads the next address mark of an MFM disk, through the RAM vector jMRdAddr. RdAddr jumps here.
;
; In:    A5.L, A6.L  as from SetUpPoll
; Out:   as jtMRdAddr
; Uses:  D0-D5, A0, A2-A4
; Apple: Drivers/Sony/SonyMFM.a:906-908
; Name:  Apple, SonyMFM.a:906
;---------------------------------------------------------------------------------------------------
mRdAddr:
        LEA       mAddrMarks(PC),A2
        MOVE.L    jMRdAddr,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtMRdAddr                                                                                 $035DA2
;
; Reads the next address mark that comes, with the track, side, sector and size of its sector. The
; SWIM finds the start of a mark, thus the routine only compares the 4 bytes. It then examines the
; CRC. While it waits, it looks at the SCC and puts each serial byte on the stack. For this it
; cannot keep its return address there.
;
; In:    A2.L  the 4 bytes of an address mark
;        A5.L  the VIA register that shows if the SCC has data
;        A6.L  the data register of SCC channel A
; Out:   D0.W  0, noAdrMkErr, noNybErr (no byte in time) or badCksmErr. The condition codes agree
;              with it
;        D1.W  the track, with bit 11 = side
;        D2.W  the sector, from 1
;        D3.B  the size code + $20: $22 for a sector of 512 bytes
;        A3.L  rHandshake, A4.L  rMark, for mRdData
;        TagData+2  track, side, sector, size as in D3, CRC and 2 status bytes
; Uses:  D0-D5, A0, A3, A4
; Apple: Drivers/Sony/SonyMFM.a:910-1002
; Name:  Apple, SonyMFM.a:910
;---------------------------------------------------------------------------------------------------
jtMRdAddr:
        MOVE.L    (SP)+,DskRtnAdr               ; the serial data goes on the stack
        LEA       BufTgFNum,A0                  ; clear the tags
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVEA.L   IWM,A4
        LEA       rHandshake(A4),A3
        LEA       rMark(A4),A4
        MOVEQ     #noAdrMkErr,D0
        MOVE.W    #$4E20,D2                     ; 20001 tests, then there is no mark
jtMRdAddr.RdAddrMark:
        TST.B     rError-rMark(A4)              ; a read clears the error register
        MOVE.B    #$18,wZeroes-rMark(A4)        ; write and ACTION off
        MOVE.B    #1,wOnes-rMark(A4)            ; clear the FIFO: the bit on and off
        MOVE.B    #1,wZeroes-rMark(A4)
        TST.B     rError-rMark(A4)              ; clear the errors again
        MOVE.B    #8,wOnes-rMark(A4)            ; ACTION: start
        MOVEA.L   A2,A0                         ; the first byte of the mark
        MOVEQ     #4-1,D1
jtMRdAddr.markByte:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMRdAddr.noSerial
        MOVE.B    (A6),-(SP)
jtMRdAddr.noSerial:
        TST.B     (A3)                          ; a byte from the disk?
        DBMI      D2,jtMRdAddr.markByte
        BPL.W     ReadExit                      ; none in time: noAdrMkErr
        MOVE.B    (A4),D5
        CMP.B     (A0)+,D5
        DBNE      D1,jtMRdAddr.markByte
        BNE.S     jtMRdAddr.RdAddrMark          ; a different byte: start again
        ; The mark is correct. For each byte that follows, the routine waits for a maximum of 31
        ; tests.
        MOVEQ     #31-1,D0
jtMRdAddr.RdAddrField:
        TST.B     (A3)                          ; wait for the track number
        DBMI      D0,jtMRdAddr.RdAddrField
        BPL.S     jtMRdAddr.RdAddrTO
        MOVEQ     #0,D1
        MOVE.B    (A4),D1                       ; the track
        LEA       BufTgFNum,A0
        MOVE.B    D1,(A0)+                      ; also give it to the caller in TagData
        MOVEQ     #31-1,D0
jtMRdAddr.waitSide:
        TST.B     (A3)
        DBMI      D0,jtMRdAddr.waitSide
        BPL.S     jtMRdAddr.RdAddrTO
        MOVE.B    (A4),(A0)+                    ; the side
        BEQ.S     jtMRdAddr.side0
        BSET      #$B,D1                        ; side 1
jtMRdAddr.side0:
        MOVEQ     #31-1,D0
        MOVEQ     #0,D2
jtMRdAddr.waitSect:
        TST.B     (A3)
        DBMI      D0,jtMRdAddr.waitSect
        BPL.S     jtMRdAddr.RdAddrTO
        MOVE.B    (A4),D2                       ; the sector
        MOVE.B    D2,(A0)+
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMRdAddr.sizeByte
        MOVE.B    (A6),-(SP)
jtMRdAddr.sizeByte:
        MOVEQ     #31-1,D0
        MOVEQ     #$20,D3                       ; the same bit as in the format byte of a GCR disk with 2 sides
jtMRdAddr.waitSize:
        TST.B     (A3)
        DBMI      D0,jtMRdAddr.waitSize
        BPL.S     jtMRdAddr.RdAddrTO
        OR.B      (A4),D3                       ; the size code: 2 = 512 bytes
        MOVE.B    D3,(A0)+
        MOVEQ     #badCksmErr,D0                ; the result if the CRC is bad
        BRA.W     CheckCRC
jtMRdAddr.RdAddrTO:
        BRA.W     ReadTOErr
mDataMarks:
        ; The data mark of an MFM sector.
        DC.B      $A1,$A1,$A1,$FB

;---------------------------------------------------------------------------------------------------
; mRdData                                                                                   $035E5A
;
; Reads the data of an MFM sector, through the RAM vector jMRdData. RdData jumps here.
;
; In:    A0.L  the buffer, 512 bytes
;        A3-A6  as from mRdAddr
; Out:   as jtMRdData
; Uses:  D0-D2, D4, D5, A0, A1
; Apple: Drivers/Sony/SonyMFM.a:1031-1033
; Name:  Apple, SonyMFM.a:1031
;---------------------------------------------------------------------------------------------------
mRdData:
        LEA       mDataMarks(PC),A1
        MOVE.L    jMRdData,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtMRdData                                                                                 $035E64
;
; Reads the 512 data bytes of a sector, or compares them with the buffer if DskVerify is on. The
; caller must call it immediately after jtMRdAddr, because the data mark comes a short time after
; the address. There is a fault here. The CRC, the error register and the state go into BufTgDate.
; GetBlock uses that long as the write count of an HFS block.
;
; In:    A0.L  the buffer, 512 bytes
;        A1.L  the 4 bytes of a data mark
;        A3.L  rHandshake, A4.L  rMark
;        A5.L, A6.L  as from SetUpPoll
; Out:   D0.W  0, noDtaMkErr, noNybErr (no byte in time), dataVerErr or badDCksum. The condition
;              codes agree with it
; Uses:  D0-D2, D4, D5, A0, A1
; Apple: Drivers/Sony/SonyMFM.a:1035-1155
; Name:  Apple, SonyMFM.a:1035
;---------------------------------------------------------------------------------------------------
jtMRdData:
        MOVE.L    (SP)+,DskRtnAdr               ; the serial data goes on the stack
        MOVE.W    #512-1,D4
        TST.B     rError-rMark(A4)              ; a read clears the error register
        MOVE.B    #$18,wZeroes-rMark(A4)        ; write and ACTION off
        MOVE.B    #1,wOnes-rMark(A4)            ; clear the FIFO: the bit on and off
        MOVE.B    #1,wZeroes-rMark(A4)
        TST.B     rError-rMark(A4)
        MOVE.B    #8,wOnes-rMark(A4)            ; ACTION: start
        MOVEQ     #noDtaMkErr,D0
        MOVEQ     #4-1,D1
        MOVEQ     #-1,D2                        ; 65536 tests for the first byte
jtMRdData.RdDataMark:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMRdData.noSerial
        MOVE.B    (A6),-(SP)
jtMRdData.noSerial:
        TST.B     (A3)                          ; a byte from the disk?
        DBMI      D2,jtMRdData.RdDataMark
        BPL.S     jtMRdData.jReadTOErr
        MOVEQ     #31-1,D2                      ; the next bytes must come sooner
        MOVE.B    (A4),D5
        CMP.B     (A1)+,D5
        DBNE      D1,jtMRdData.RdDataMark
        BNE.S     ReadExit                      ; not a data mark: noDtaMkErr
        TST.B     DskVerify
        BNE.S     jtMRdData.VfyDataBlk          ; compare, do not read
        ; Read. Look at the SCC only when the next byte is not there. Thus the routine is fast
        ; enough.
jtMRdData.RdDataBlk:
        TST.B     (A3)
        BMI.S     jtMRdData.take
        MOVEQ     #31-1,D1
        TST.B     (A5)
        BMI.S     jtMRdData.wait
        MOVE.B    (A6),-(SP)
jtMRdData.wait:
        TST.B     (A3)
        DBMI      D1,jtMRdData.wait
        BPL.S     jtMRdData.jReadTOErr
jtMRdData.take:
        MOVE.B    (A4),(A0)+
        DBF       D4,jtMRdData.RdDataBlk
        BRA.S     jtMRdData.CheckDCRC
jtMRdData.jReadTOErr:
        BRA.S     ReadTOErr
        ; Compare the data with the buffer. A read uses this if the caller wants read-verify.
jtMRdData.VfyDataBlk:
        TST.B     (A3)
        BMI.S     jtMRdData.takeOne
        MOVEQ     #31-1,D1
        TST.B     (A5)
        BMI.S     jtMRdData.waitOne
        MOVE.B    (A6),-(SP)
jtMRdData.waitOne:
        TST.B     (A3)
        DBMI      D1,jtMRdData.waitOne
        BPL.S     jtMRdData.jReadTOErr
jtMRdData.takeOne:
        MOVE.B    (A4),D2
        CMP.B     (A0)+,D2
        DBNE      D4,jtMRdData.VfyDataBlk
        BNE.S     jtMRdData.VerifyErr
jtMRdData.CheckDCRC:
        MOVEQ     #badDCksum,D0                 ; the result if the CRC is bad
        LEA       BufTgDate,A0                  ; a fault: this is behind the 8 bytes of jtMRdAddr
CheckCRC:
        ; The end of an address and of the data: read the 2 CRC bytes. A0 = where they go, D0 = the
        ; error code for a bad CRC.
        MOVEQ     #31-1,D4
jtMRdData.crc1:
        TST.B     (A3)
        DBMI      D4,jtMRdData.crc1
        BPL.S     ReadTOErr
        MOVE.B    (A4),(A0)+
        MOVEQ     #31-1,D4
jtMRdData.crc2:
        MOVE.B    (A3),D5                       ; the state before the last byte shows if the CRC is correct
        DBMI      D4,jtMRdData.crc2
        BPL.S     ReadTOErr
        MOVE.B    (A4),(A0)+
        MOVE.B    rError-rMark(A4),(A0)+        ; the error register
        MOVE.B    D5,(A0)
        ANDI.B    #$22,D5                       ; bit 5 = an error, bit 1 = CRC error
        BNE.S     ReadExit
        MOVEQ     #0,D0
ReadExit:
        MOVE.B    #$18,wZeroes-rMark(A4)        ; write and ACTION off
        MOVE.L    DskRtnAdr,-(SP)
        TST.W     D0                            ; the condition codes
        RTS
ReadTOErr:
        MOVEQ     #noNybErr,D0                  ; no byte in time
        BRA.S     ReadExit
jtMRdData.VerifyErr:
        MOVEQ     #dataVerErr,D0
        BRA.S     ReadExit

;---------------------------------------------------------------------------------------------------
; mWrData                                                                                   $035F30
;
; Writes the data of an MFM sector, through the RAM vector jMWrData. SonyWrData jumps here.
;
; In:    A0.L  the data, 512 bytes
;        A5.L, A6.L  as from SetUpPoll
; Out:   as jtMWrData
; Uses:  D0-D2, A0, A2-A4
; Apple: Drivers/Sony/SonyMFM.a:1179-1181
; Name:  Apple, SonyMFM.a:1179
;---------------------------------------------------------------------------------------------------
mWrData:
        LEA       mDataMarks(PC),A2
        MOVE.L    jMWrData,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtMWrData                                                                                 $035F3A
;
; Writes a data field: 12 sync bytes, the data mark, 512 bytes, and the CRC. The caller must call it
; immediately after it reads the address of the sector. The routine keeps the FIFO of the SWIM full.
; Bit 7 of the handshake register is 1 when there is space for a byte. Before most bytes it looks at
; the SCC, and puts a serial byte on the stack.
;
; In:    A0.L  the data, 512 bytes
;        A2.L  the 4 bytes of a data mark
;        A5.L, A6.L  as from SetUpPoll
; Out:   D0.W  0, or wrUnderrun if a byte came too late. The condition codes agree with it
; Uses:  D0-D2, A0, A2-A4
; Apple: Drivers/Sony/SonyMFM.a:1183-1305
; Name:  Apple, SonyMFM.a:1183
;---------------------------------------------------------------------------------------------------
jtMWrData:
        MOVE.L    (SP)+,DskRtnAdr               ; the serial data goes on the stack
        MOVEA.L   IWM,A4
        LEA       (A4),A3                       ; A3 = the data register, which is the first one
        LEA       rHandshake(A4),A4
        MOVE.B    #$F5,wPhase(A3)               ; select a different signal of the drive. The index pulse makes noise in the write (SonyMFM.a:89)
        TST.B     rError(A3)                    ; a read clears the error register
        MOVE.B    #$18,wZeroes(A3)              ; write and ACTION off
        MOVE.B    #$10,wOnes(A3)                ; write on. The CRC then starts with the value for a write
        MOVE.B    #1,wOnes(A3)                  ; clear the FIFO: the bit on and off
        MOVE.B    #1,wZeroes(A3)
        TST.B     rError(A3)
        ; The new data must start about 22 bytes after the address, 352 microseconds. The code above
        ; and the read of the CRC take a part of this time. $2C26 / 65536 = 0.172 ms remain.
        ; TimeSCCDB is the number of loops in 1 ms if the loop reads the SCC ($00048E). This loop
        ; reads the VIA, which is slower. Thus the wait is longer than 0.172 ms.
        MOVE.W    #$2C26,D0
        MULU.W    TimeSCCDB,D0
        SWAP      D0
jtMWrData.gap:
        BTST      #7,(A5)                       ; serial data?
        DBEQ      D0,jtMWrData.gap
        BNE.S     jtMWrData.sync                ; the time is over
        MOVE.B    (A6),-(SP)
        SUBQ.W    #2,D0                         ; this path takes the time of 2 loops more
        BPL.S     jtMWrData.gap
jtMWrData.sync:
        MOVEQ     #12-2-1,D0
        MOVEQ     #0,D1                         ; the sync byte
        MOVE.B    D1,(A3)                       ; the FIFO takes 2 bytes
        MOVE.B    D1,(A3)
        MOVE.B    #8,wOnes(A3)                  ; ACTION: start
jtMWrData.WriteSync:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMWrData.space
        MOVE.B    (A6),-(SP)
jtMWrData.space:
        TST.B     (A4)                          ; space for a byte?
        BPL.S     jtMWrData.space
        MOVE.B    D1,(A3)
        DBF       D0,jtMWrData.WriteSync
        MOVEQ     #4-1-1,D0
jtMWrData.WrDataMark:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMWrData.markSpace
        MOVE.B    (A6),-(SP)
jtMWrData.markSpace:
        TST.B     (A4)
        BPL.S     jtMWrData.markSpace
        MOVE.B    (A2)+,wMark(A3)               ; the 3 mark bytes
        DBF       D0,jtMWrData.WrDataMark
jtMWrData.lastMark:
        TST.B     (A4)
        BPL.S     jtMWrData.lastMark
        MOVE.B    (A2),(A3)                     ; the last byte of the mark is a usual byte
        MOVE.W    #512-1,D0
jtMWrData.WrDataBlk:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMWrData.dataSpace
        MOVE.B    (A6),-(SP)
jtMWrData.dataSpace:
        TST.B     (A4)
        BPL.S     jtMWrData.dataSpace
        MOVE.B    (A0)+,(A3)
        DBF       D0,jtMWrData.WrDataBlk
jtMWrData.WriteCRC:
        TST.B     (A4)
        BPL.S     jtMWrData.WriteCRC
        MOVE.B    D0,wCRC(A3)                   ; the chip writes its 2 CRC bytes. The value has no function
        ; Write 4 gap bytes, so that the CRC goes out of the chip before the write ends.
        MOVEQ     #4-1,D0
jtMWrData.WrtGap3:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtMWrData.gapSpace
        MOVE.B    (A6),-(SP)
jtMWrData.gapSpace:
        MOVE.B    (A4),D2                       ; keep the state for the test below
        BPL.S     jtMWrData.gapSpace
        MOVE.B    #$4E,(A3)
        DBF       D0,jtMWrData.WrtGap3
        MOVEQ     #0,D0
        BTST      #5,D2                         ; an error?
        BEQ.S     jtMWrData.WriteExit
        MOVEQ     #wrUnderrun,D0
jtMWrData.WriteExit:
        MOVE.B    #$18,wZeroes(A3)              ; write and ACTION off
        MOVE.L    DskRtnAdr,-(SP)
        TST.W     D0                            ; the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; mFmtTrack                                                                                 $036008
;
; Formats a track of an MFM disk on side 0 and then on side 1. CtlFormat uses it for each track.
;
; In:    SonyVars: sideTrack = the track, with side 0
; Out:   D0.W  0 or an error. The condition codes agree with it
; Uses:  D0-D6, A0-A6, and what the routine in PollProc changes
; Apple: Drivers/Sony/SonyMFM.a:1320-1351
; Name:  Apple, SonyMFM.a:1320
;---------------------------------------------------------------------------------------------------
mFmtTrack:
        BSR.W     GetDrv1
        MOVE.W    sideTrack(A1),D4
        MOVEQ     #0,D5                         ; D5 = the side
        BCLR      #$B,D4                        ; D4 = the track without the side bit
        BEQ.S     mFmtTrack.noWait              ; side 0
        MOVEQ     #1,D5
        ; Before side 1, wait 0.75 ms. If not, the drive ignores the change of the head.
        MOVEQ     #0,D2
        MOVE.W    TimeDBRA,D2
        MOVE.L    D2,D0
        ADD.L     D2,D0
        ADD.L     D2,D0
        LSR.L     #2,D0
mFmtTrack.wait:
        DBF       D0,mFmtTrack.wait
mFmtTrack.noWait:
        MOVEQ     #9-1,D2                       ; 9 sectors
        MOVE.B    twoMegFmt(A1,D1.W),D0
        BPL.S     mFmtTrack.format
        MOVEQ     #18-1,D2                      ; a 1440K disk has 18
        BSET      #$1F,D2                       ; bit 31 = 1: a 1440K disk
mFmtTrack.format:
        BSR.S     mDoFormat                     ; format this side. It also stops the interrupts
        BSR.W     xtoEmptyPD
        ANDI.W    #$F8FF,SR
        MOVE.W    DskErr,D0
        BNE.S     mFmtTrack.exit                ; error
        BSR.W     GetDrv1
        BSET      #3,sideTrack(A1)              ; go to side 1
        BEQ.S     mFmtTrack                     ; it was side 0: format side 1
        MOVEQ     #noErr,D0
mFmtTrack.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; mDoFormat                                                                                 $03605A
;
; Formats one side of an MFM track. The track starts at the index pulse, which the drive gives one
; time in each turn. A track has: 80 gap bytes, 12 sync bytes, an index mark, 50 gap bytes, and then
; the sectors. A sector has: 12 sync bytes, the address mark with track, side, sector, size and CRC,
; 22 gap bytes, 12 sync bytes, the data mark with 512 bytes $F6 and a CRC, and a gap (80 bytes, or
; 101 on a 1440K disk). The last sector has no such gap. On side 1, gap bytes fill the track to the
; next index pulse. On side 0, the write ends 6 gap bytes after the last sector. The routine looks
; at the SCC and waits for space in the FIFO before most bytes.
;
; In:    D2.L  number of sectors less 1. Bit 31 = 1 for a 1440K disk
;        D4.B  the track
;        D5.W  the side, 0 or 1
; Out:   D0.W  0, wrUnderrun, or fmt2Err if there is no index pulse. The condition codes agree with
;              it
; Uses:  D0-D3, D6, A0-A6
; Apple: Drivers/Sony/SonyMFM.a:1397-1725
; Name:  Apple, SonyMFM.a:1397
;---------------------------------------------------------------------------------------------------
mDoFormat:
        MOVE.L    (SP)+,DskRtnAdr               ; the serial data goes on the stack
        MOVEQ     #rdDtaAdr,D0                  ; side 0
        TST.W     D5
        BEQ.S     mDoFormat.select
        MOVEQ     #rdDta1Adr,D0                 ; side 1
mDoFormat.select:
        BSR.W     AdrDisk
        MOVEQ     #4,D0                         ; only the return address of SetUpPoll is above the serial data
        BSR.W     xSetUpPoll
        MOVEA.L   IWM,A4
        LEA       (A4),A3                       ; A3 = the data register, which is the first one
        LEA       rHandshake(A4),A4
        TST.B     rError(A3)                    ; a read clears the error register
        MOVE.B    #$18,wZeroes(A3)              ; write and ACTION off
        MOVE.B    #$10,wOnes(A3)                ; write on
        MOVE.B    #1,wOnes(A3)                  ; clear the FIFO: the bit on and off
        MOVE.B    #1,wZeroes(A3)
        MOVEQ     #$4E,D1                       ; the gap byte
        MOVE.B    D1,(A3)                       ; the FIFO takes 2 bytes
        MOVE.B    D1,(A3)
        MOVE.B    #8,wOnes(A3)                  ; ACTION: start
        ; Write gap bytes until the index pulse starts: first the signal must be 0, then 1. 13500
        ; bytes are more than one turn.
        MOVE.W    #$34BC,D3
mDoFormat.WtIndexLo:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.lowSpace
        MOVE.B    (A6),-(SP)
mDoFormat.lowSpace:
        MOVE.B    (A4),D0
        BPL.S     mDoFormat.lowSpace
        MOVE.B    D1,(A3)
        BTST      #3,D0                         ; the sense line = the index pulse
        BEQ.S     mDoFormat.WtIndexHi           ; 0: now wait for 1
        DBF       D3,mDoFormat.WtIndexLo
        BRA.W     mDoFormat.NoFmtIndex
mDoFormat.WtIndexHi:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.highSpace
        MOVE.B    (A6),-(SP)
mDoFormat.highSpace:
        MOVE.B    (A4),D0
        BPL.S     mDoFormat.highSpace
        MOVE.B    D1,(A3)
        BTST      #3,D0
        BNE.S     mDoFormat.FmtStart            ; the start of the pulse
        DBF       D3,mDoFormat.WtIndexHi
        BRA.W     mDoFormat.NoFmtIndex
        ; The first gap, 80 bytes. The code above wrote one of them.
mDoFormat.FmtStart:
        MOVE.B    #$F5,wPhase(A3)               ; no index signal while the format continues, because of its noise
        MOVEQ     #80-1-1,D0
mDoFormat.gap4a:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.gap4aSpace
        MOVE.B    (A6),-(SP)
mDoFormat.gap4aSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.gap4aSpace
        MOVE.B    D1,(A3)
        DBF       D0,mDoFormat.gap4a
        MOVEQ     #12-1,D0
        MOVEQ     #0,D1                         ; sync bytes
mDoFormat.sync1:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.sync1Space
        MOVE.B    (A6),-(SP)
mDoFormat.sync1Space:
        TST.B     (A4)
        BPL.S     mDoFormat.sync1Space
        MOVE.B    D1,(A3)
        DBF       D0,mDoFormat.sync1
        ; The index mark: C2 C2 C2 FC.
        MOVEQ     #4-1-1,D0
mDoFormat.WrIndexMark:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.indexSpace
        MOVE.B    (A6),-(SP)
mDoFormat.indexSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.indexSpace
        MOVE.B    #$C2,wMark(A3)
        DBF       D0,mDoFormat.WrIndexMark
mDoFormat.indexLast:
        TST.B     (A4)
        BPL.S     mDoFormat.indexLast
        MOVE.B    #$FC,(A3)
        MOVEQ     #50-1,D0
mDoFormat.FmtGap1:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.gap1Space
        MOVE.B    (A6),-(SP)
mDoFormat.gap1Space:
        TST.B     (A4)
        BPL.S     mDoFormat.gap1Space
        MOVE.B    #$4E,(A3)
        DBF       D0,mDoFormat.FmtGap1
        MOVEQ     #1,D6                         ; the first sector is 1
        BRA.S     mDoFormat.FmtAddrSync
        ; The gap between 2 sectors.
mDoFormat.FmtNextSect:
        MOVEQ     #80-1,D0
        TST.L     D2
        BPL.S     mDoFormat.FmtGap3
        MOVEQ     #101-1,D0                     ; a 1440K disk
mDoFormat.FmtGap3:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.gap3Space
        MOVE.B    (A6),-(SP)
mDoFormat.gap3Space:
        TST.B     (A4)
        BPL.S     mDoFormat.gap3Space
        MOVE.B    #$4E,(A3)
        DBF       D0,mDoFormat.FmtGap3
        ; The address of a sector: 12 sync bytes, A1 A1 A1 FE, track, side, sector, size, CRC.
mDoFormat.FmtAddrSync:
        MOVEQ     #12-1,D0
        MOVEQ     #0,D1
mDoFormat.sync2:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.sync2Space
        MOVE.B    (A6),-(SP)
mDoFormat.sync2Space:
        TST.B     (A4)
        BPL.S     mDoFormat.sync2Space
        MOVE.B    D1,(A3)
        DBF       D0,mDoFormat.sync2
        MOVEQ     #4-1-1,D0
mDoFormat.FmtAddrMark:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.addrSpace
        MOVE.B    (A6),-(SP)
mDoFormat.addrSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.addrSpace
        MOVE.B    #$A1,wMark(A3)
        DBF       D0,mDoFormat.FmtAddrMark
mDoFormat.addrLast:
        TST.B     (A4)
        BPL.S     mDoFormat.addrLast
        MOVE.B    #$FE,(A3)
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.trackSpace
        MOVE.B    (A6),-(SP)                    ; yes: keep it
mDoFormat.trackSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.trackSpace
        MOVE.B    D4,(A3)                       ; the track
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.sideSpace
        MOVE.B    (A6),-(SP)
mDoFormat.sideSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.sideSpace
        MOVE.B    D5,(A3)                       ; the side
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.sectSpace
        MOVE.B    (A6),-(SP)
mDoFormat.sectSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.sectSpace
        MOVE.B    D6,(A3)                       ; the sector
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.sizeSpace
        MOVE.B    (A6),-(SP)
mDoFormat.sizeSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.sizeSpace
        MOVE.B    #2,(A3)                       ; the size code for 512 bytes
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.crcSpace
        MOVE.B    (A6),-(SP)
mDoFormat.crcSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.crcSpace
        MOVE.B    D0,wCRC(A3)                   ; the chip writes the 2 CRC bytes
        MOVEQ     #22-1,D0
mDoFormat.FmtGap2:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.gap2Space
        MOVE.B    (A6),-(SP)
mDoFormat.gap2Space:
        TST.B     (A4)
        BPL.S     mDoFormat.gap2Space
        MOVE.B    #$4E,(A3)
        DBF       D0,mDoFormat.FmtGap2
        ; The data of the sector: 12 sync bytes, A1 A1 A1 FB, 512 bytes, CRC.
        MOVEQ     #12-1,D0
        MOVEQ     #0,D1
mDoFormat.sync3:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.sync3Space
        MOVE.B    (A6),-(SP)
mDoFormat.sync3Space:
        TST.B     (A4)
        BPL.S     mDoFormat.sync3Space
        MOVE.B    D1,(A3)
        DBF       D0,mDoFormat.sync3
        MOVEQ     #4-1-1,D0
mDoFormat.FmtDataMark:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.dataSpace
        MOVE.B    (A6),-(SP)                    ; yes: keep it
mDoFormat.dataSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.dataSpace
        MOVE.B    #$A1,wMark(A3)
        DBF       D0,mDoFormat.FmtDataMark
mDoFormat.dataLast:
        TST.B     (A4)
        BPL.S     mDoFormat.dataLast
        MOVE.B    #$FB,(A3)
        MOVE.W    #512-1,D0
mDoFormat.FmtDataBlk:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.fillSpace
        MOVE.B    (A6),-(SP)
mDoFormat.fillSpace:
        TST.B     (A4)
        BPL.S     mDoFormat.fillSpace
        MOVE.B    #$F6,(A3)                     ; the format byte
        DBF       D0,mDoFormat.FmtDataBlk
mDoFormat.FmtDataCRC:
        TST.B     (A4)
        BPL.S     mDoFormat.FmtDataCRC
        MOVE.B    D0,wCRC(A3)
        ADDQ.W    #1,D6                         ; the next sector
        DBF       D2,mDoFormat.FmtNextSect
        ; The end of the track. 5 gap bytes send the last CRC out of the chip. Side 1 then continues
        ; to the index pulse. Side 0 stops after 6 bytes. Thus there is time to change the head, and
        ; a cylinder needs 3 turns and not 4 (SonyMFM.a:1675-1681).
        MOVEQ     #5-1,D0
        MOVEQ     #$4E,D1
        MOVE.W    #$3E8,D3                      ; a maximum of 1002 bytes
        TST.W     D5
        BNE.S     mDoFormat.FmtLastGap          ; side 1
        MOVEQ     #5-1,D3
        BRA.S     mDoFormat.FmtLastGap
mDoFormat.TurnIndexOn:
        MOVE.B    #$F4,wPhase(A3)               ; the index signal on again. The data is complete, thus noise has no effect
mDoFormat.FmtLastGap:
        TST.B     (A5)                          ; serial data?
        BMI.S     mDoFormat.endSpace
        MOVE.B    (A6),-(SP)
mDoFormat.endSpace:
        MOVE.B    (A4),D2
        BPL.S     mDoFormat.endSpace
        MOVE.B    D1,(A3)
        SUBQ.W    #1,D0
        BGT.S     mDoFormat.more                ; not 4 bytes yet
        BEQ.S     mDoFormat.TurnIndexOn         ; after the 4th byte
        BTST      #3,D2                         ; the index pulse?
        BNE.S     mDoFormat.FmtDone             ; yes: the track is full
mDoFormat.more:
        DBF       D3,mDoFormat.FmtLastGap
        TST.W     D5
        BEQ.S     mDoFormat.FmtDone             ; side 0
mDoFormat.NoFmtIndex:
        MOVEQ     #fmt2Err,D0
        BRA.S     mDoFormat.DoFmtExit
mDoFormat.FmtDone:
        MOVEQ     #0,D0
        BTST      #5,D2                         ; an error in the chip?
        BEQ.S     mDoFormat.DoFmtExit
        MOVEQ     #wrUnderrun,D0
mDoFormat.DoFmtExit:
        MOVE.B    #$18,wZeroes(A3)              ; write and ACTION off
        MOVE.L    DskRtnAdr,-(SP)
        TST.W     D0                            ; the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; mVerTrack                                                                                 $036284
;
; Reads all sectors of an MFM track, on the 2 sides, to see if they are good. CtlVerify uses it. It
; takes the sectors in the sequence in which they come. A map has one bit for each sector that it
; did not read.
;
; In:    A1.L  SonyVars, with diskBuffer
;        D1.W  offset of the variables of the drive
;        D6.W  the track
; Out:   D0.W  0, or verErr if a sector is not good after 37 tries, or 73 on a 1440K disk. The
;              condition codes agree with it
; Uses:  D0, D1, A0-A6, and what the routine in PollProc changes
; Apple: Drivers/Sony/SonyMFM.a:1741-1779
; Name:  Apple, SonyMFM.a:1741
;---------------------------------------------------------------------------------------------------
mVerTrack:
        MOVEM.L   D2-D7,-(SP)
        ORI.W     #hiIntMask,SR
        MOVE.W    D6,sideTrack(A1)              ; start with side 0
mVerTrack.side:
        MOVEQ     #4*9,D7                       ; 37 tries: 4 turns of 9 sectors, and 1 more
        MOVE.L    #$3FE,D6                      ; the bits 1 to 9
        TST.B     twoMegFmt(A1,D1.W)
        BPL.S     mVerTrack.sector
        MOVEQ     #4*18,D7                      ; a 1440K disk: 18 sectors
        MOVE.L    #$7FFFE,D6                    ; the bits 1 to 18
mVerTrack.sector:
        BSR.W     xRdAddrSetup                  ; read the next address
        BNE.S     mVerTrack.next                ; error
        BTST      D2,D6                         ; did we read this sector before?
        BEQ.S     mVerTrack.next                ; yes
        CMP.W     sideTrack(A1),D1
        BNE.S     mVerTrack.next                ; an incorrect track or side
        MOVE.W    D2,D3
        MOVEA.L   diskBuffer(A1),A0
        CLR.B     DskVerify                     ; read, do not compare
        BSR.W     mRdData
        BNE.S     mVerTrack.next                ; error
        BCLR      D3,D6                         ; this sector is good
mVerTrack.next:
        BSR.W     xtoEmptyPD                    ; the serial data goes to its driver
        TST.L     D6
        DBEQ      D7,mVerTrack.sector           ; all sectors, or no more tries
        BEQ.S     mVerTrack.good
        MOVEQ     #verErr,D0
        BRA.S     mVerTrack.exit
mVerTrack.good:
        BSET      #3,sideTrack(A1)              ; the next side
        BEQ.S     mVerTrack.side                ; it was side 0
mVerTrack.exit:
        ANDI.W    #$F8FF,SR                     ; interrupts on
        MOVEM.L   (SP)+,D2-D7
        TST.W     D0
        RTS
DCDPrime:
        ; DCDPrime: reads and writes of an HD20. jtDiskPrime jumps here for the drives 4 and 5.
        ;           A1 = SonyVars, and D1 = the offset of the drive. A0 is the IWM, not the request.
        ; The HD20 is a hard disk on the floppy disk port. Apple calls this type of drive a DCD, a
        ; "direct-connect" drive (MPW SonyEqu.a:517). Its controller speaks with the driver in
        ; packets, through the data register of the IWM. Each packet has groups of 7 bytes.
        ;
        ; The lines ph2, ph1 and ph0 tell the HD20 the state of the driver. Only one line can change
        ; at a time:
        ;   0 1 0  idle. The read line shows /HSHK
        ;   0 1 1  HOST: the driver wants a transfer. The read line shows /HSHK
        ;   0 0 1  HOST: the data moves
        ;   0 0 0  HOST and HOFF (holdoff): stop after this group of bytes
        ;   1 0 0  RESET
        ;   1 x x  the other 3 tell that this is a DCD (see CkDCDExist)
        ; /HSHK is the handshake line of the HD20. It is low when the HD20 can receive, or when it
        ; has a reply. IWM bit 7 shows it. The driver always starts: a command goes out, and then a
        ; reply comes back.
        ; A packet to the HD20 has the sync byte $AA, 2 numbers, and the groups. Number 1 is the
        ; number of groups in this packet, and number 2 is that of the reply. A packet from the HD20
        ; has only $AA and the groups.
        ; Commands: 0 = read, 1 = write, 3 = status, $19 = format, $1A = VERIFY. Bit 6 = the next
        ; block of a write. The HD20 also has a command 2, a write with a test. This driver does not
        ; send it.
        ; Doc: Apple, Directly Connected Disks Specification 1.2a (May 1985), and the notes of
        ; Tashtari, github.com/lampmerchant/tashnotes, macintosh/floppy/dcd. The HD20 does not agree
        ; with the specification in all details, and the notes show the differences. This code
        ; agrees with the notes.
        ; The source of this part is not in Apple's 1994 source. SonyEqu.a has the names of its
        ; variables and error codes.
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        MOVE.W    lastDrive(A1),D0
        CMP.W     drive(A1),D0
        BEQ.S     mVerTrack.idle                ; the same drive as before
        MOVEQ     #$A,D0                        ; after a change of the drive, wait 1 ms
        BSR.W     WakeUp
mVerTrack.idle:
        MOVEA.L   IWM,A0
        TST.B     (A0)                          ; ph0 and ph2 low: the idle state
        TST.B     ph2L(A0)
        CMPI.B    #2,diskInPlace(A1,D1.W)
        BGE.S     DCDReadWrite                  ; the driver knows this HD20
        LEA       DCDGotStatus(PC),A0           ; if not, first get its status. The status command goes on at DCDGotStatus
        MOVE.L    A0,stsRtnAddr(A1)
        BRA.W     DCDReadStatus

;---------------------------------------------------------------------------------------------------
; DCDGotStatus                                                                              $03631E
;
; Continues the first read or write of an HD20, after its status came. It puts the size and the
; properties of the hard disk into the variables of the drive, and goes on with the request.
;
; In:    D0.W  result of the status command. The condition codes agree with it
;        A1    SonyVars, with the status from tagBytes up
; Out:   D0.W  result. The driver ends at DiskDone
; Uses:  D0-D7, A0-A5, and what the driver and the completion routine change
; Name:  ours
;---------------------------------------------------------------------------------------------------
DCDGotStatus:
        BNE.W     DCDDone                       ; an error: the request fails
        BSR.W     GetDrive
        MOVE.B    #8,diskInPlace(A1,D1.W)       ; 8 = a disk that the user cannot eject
        MOVE.L    tagBytes(A1),driveType(A1,D1.W) ; type and manufacturer
        MOVE.L    devBlks(A1),D0                ; properties in the high byte, then the number of blocks
        SWAP      D0                            ; the drive queue element has the low word of the size first
        MOVE.L    D0,driveSize(A1,D1.W)
        CLR.B     driveS1(A1,D1.W)              ; the properties are not a part of the size
        LSR.W     #8,D0                         ; D0.B = properties
        MOVE.B    D0,driveChar(A1,D1.W)
        BTST      #devChWP,D0
        SNE       writeProt(A1,D1.W)
        BTST      #devChEject,D0
        BEQ.S     DCDReadWrite                  ; the user cannot eject the disk
        MOVE.B    #2,diskInPlace(A1,D1.W)
DCDReadWrite:
        ; The driver knows the HD20. Read the request.
        MOVEA.L   (A1),A2                       ; the device control entry
        MOVE.L    dCtlPosition(A2),D5
        MOVEQ     #9,D1
        LSR.L     D1,D5                         ; D5 = first block
        MOVEA.L   dCtlQHead(A2),A0              ; the request
        MOVEA.L   tagBufPtr(A1),A5              ; A5 = 0, or a tag buffer
        MOVEA.L   ioBuffer(A0),A4               ; A4 = the data
        MOVE.L    ioByteCount(A0),D3
        MOVEQ     #paramErr,D0
        ANDI.W    #$1FF,D3
        BNE.W     DCDDone                       ; the number of bytes is not a multiple of 512
        MOVE.L    ioByteCount(A0),D3
        ; The driver does not do a read with verify on an HD20. The driver tells its caller that all
        ; bytes agree, but it did not compare them. The HD20 driver of 1985 (HD20 Startup disk) has
        ; no test for a read here. If DskVerify is not 0, it also ignores a write and gives no
        ; error.
        TST.B     DskVerify
        BEQ.S     DCDGotStatus.start            ; a usual read or write
        BSR.W     CheckRead
        BNE.S     DCDGotStatus.start            ; a write
        MOVE.L    D3,ioNumDone(A0)
        ADD.L     D3,dCtlPosition(A2)
        MOVEQ     #0,D0
        BRA.W     DCDDone
DCDGotStatus.start:
        MOVE.B    command+1(A1),dcdCmd(A1)      ; 2 = read, 3 = write
        SUBQ.B    #2,dcdCmd(A1)                 ; here dcRead = 0, dcWrite = 1
        ; One command can move 255 blocks or less. The high word of D3 keeps the number of blocks in
        ; this command. The low word counts down.
DCDGotStatus.command:
        MOVEQ     #9,D1
        LSR.L     D1,D3
        MOVEQ     #0,D0                         ; 255
        SUBQ.B    #1,D0
        CMP.L     D0,D3
        BLT.S     DCDGotStatus.count
        MOVE.L    D0,D3
DCDGotStatus.count:
        MOVE.W    D3,D2
        SWAP      D3
        MOVE.W    D2,D3
        MOVE.B    #maxTries-1,recalCnt(A1)
        CLR.B     dcdFlags(A1)
        ; Send the command. This is also the start of a new try, with the blocks that are not
        ; complete.
DCDGotStatus.try:
        BSR.W     DCDSetRW
        BSR.W     SendCmd
        BNE.S     DCDGotStatus.error            ; an error during the transmission
DCDGotStatus.wait:
        BSR.W     DCDWaitReply                  ; wait for a reply
        BPL.S     DCDGotStatus.reply
        ; No reply. This path has a bug: it does not add D4, the number of complete blocks, to D5.
        ; If the HD20 stops in the middle of a request, A4 and D3 are correct for the remaining
        ; blocks. But the new try starts again at the first block. A read thus puts wrong blocks
        ; into the buffer, and a write puts the remaining data into incorrect blocks.
        MOVE.B    #comErr,lastResult(A1)
        CLR.L     lastStatus(A1)
        MOVE.B    #noResp,lastStatus(A1)
        BRA.S     DCDGotStatus.error
DCDGotStatus.reply:
        BSR.W     DCDGetReply
        BEQ.S     DCDGotStatus.wait             ; a good reply, and more blocks to come
        ADD.L     D4,D5                         ; the blocks that are complete
        TST.W     D0
        BEQ.S     DCDGotStatus.done             ; all are complete
        ; An error. There is a maximum of 4 tries. After an error in the data transfer, the driver
        ; does a reset of the HD20 before the next try. After the 2nd error of this type it does one
        ; more reset and the last try. The test of bChksum agrees with the error codes of the driver
        ; of 1985. There, only the checksum error ($41) has bit 6, and the driver tries again
        ; without a reset. The driver of 1986 and this driver have different codes: rdChksumErr is
        ; $26, without bit 6, and noResp is $40. Thus this driver does a reset after a checksum
        ; error. After no reply, it does a reset only before the last try.
DCDGotStatus.error:
        SUBQ.B    #1,recalCnt(A1)
        BLT.S     DCDGotStatus.fail             ; no more tries
        BEQ.S     DCDGotStatus.reset            ; the last try: do a reset first
        CMPI.B    #comErr,lastResult(A1)
        BNE.S     DCDGotStatus.again            ; the HD20 tells of an error: try again without a reset
        BTST      #bChksum,lastStatus(A1)
        BNE.S     DCDGotStatus.again            ; no reply (noResp has this bit): try again without a reset
        TST.B     dcdFlags(A1)
        BEQ.S     DCDGotStatus.reset            ; the first reset
        CLR.B     recalCnt(A1)                  ; the 2nd reset: this is the last try
DCDGotStatus.reset:
        BSR.W     DCDReset
        BNE.S     DCDGotStatus.fail             ; the HD20 does not answer
        ST        dcdFlags(A1)
DCDGotStatus.again:
        BRA.S     DCDGotStatus.try
DCDGotStatus.fail:
        MOVEQ     #readErr,D0
        CMPI.B    #2,command+1(A1)              ; a read?
        BEQ.S     DCDGotStatus.failed
        MOVEQ     #writErr,D0
DCDGotStatus.failed:
        BRA.S     DCDDone
        ; The blocks of this command are complete. Update the request.
DCDGotStatus.done:
        MOVEQ     #9,D1
        CLR.W     D3
        SWAP      D3                            ; the number of blocks in this command
        CMPI.B    #2,command+1(A1)              ; a read?
        BEQ.S     DCDGotStatus.update           ; its tags came from the disk. The driver of 1985 adds here too
        ADD.L     D3,BufTgFFlg                  ; the block number in the file tags, for the next command
DCDGotStatus.update:
        LSL.L     D1,D3                         ; blocks * 512
        MOVEA.L   (A1),A3
        ADD.L     D3,dCtlPosition(A3)
        MOVEA.L   dCtlQHead(A3),A0
        ADD.L     D3,ioNumDone(A0)
        MOVE.L    ioByteCount(A0),D3
        SUB.L     ioNumDone(A0),D3
        BGT.W     DCDGotStatus.command          ; more blocks: the next command
        MOVEQ     #0,D0
DCDDone:
        MOVEA.L   IWM,A0
        TST.B     mtrOff(A0)
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        BRA.W     DiskDone

;---------------------------------------------------------------------------------------------------
; DCDWaitReply                                                                              $03646E
;
; Waits until the HD20 has a reply. The HD20 shows this with a low level on its handshake line. The
; routine looks 101 times, then it gives the processor back to the system for the time in chkTime.
;
; In:    A0  IWM
;        A1  SonyVars. chkTime, maxTime
; Out:   condition codes: N = 0 if there is a reply, N = 1 if the HD20 was too slow
; Uses:  D0-D2, A0-A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
DCDWaitReply:
        MOVEA.L   (SP)+,A3                      ; return address: the wait uses the stack
DCDWaitReply.look:
        MOVEQ     #$64,D0
DCDWaitReply.test:
        TST.B     q6H(A0)                       ; the IWM shows the handshake line in bit 7
        TST.B     q7L(A0)
        DBPL      D0,DCDWaitReply.test
        BPL.S     DCDWaitReply.exit             ; low: there is a reply
        SUBQ.W    #1,maxTime(A1)
        BMI.S     DCDWaitReply.exit             ; the HD20 was too slow
        MOVE.W    chkTime(A1),D0
        BSR.W     WakeUp
        BRA.S     DCDWaitReply.look
DCDWaitReply.exit:
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; DCDSetRW                                                                                  $036492
;
; Prepares a read or write command for the HD20.
;
; In:    D3.B  number of blocks
;        D5.L  first block
;        A1    SonyVars. dcdCmd = dcRead or dcWrite. Other bits can be there from the try before
; Out:   D6.L  number of data bytes in a packet to the HD20, without tags
;        D7.L  number of data bytes in a packet from the HD20, without tags
;        dcdCmd, seqNum, dcdStatus  the command
;        chkTime, maxTime         the HD20 gets 10 seconds
; Uses:  D0, D6, D7
; Name:  ours
;---------------------------------------------------------------------------------------------------
DCDSetRW:
        MOVE.L    D5,D0
        LSL.L     #8,D0                         ; a block number has 3 bytes
        MOVE.L    D0,dcdStatus(A1)
        MOVE.B    D3,seqNum(A1)                 ; the number of blocks is also the first sequence number
        MOVE.W    #tSeekChk,chkTime(A1)         ; look each millisecond
        MOVE.W    #tSeekMax,maxTime(A1)
        MOVE.L    #blkSize,D6
        MOVEQ     #0,D7
        ANDI.B    #$3F,dcdCmd(A1)               ; removes the bit for "next block"
        BNE.S     DCDSetRW.exit                 ; write: data goes out
        EXG       D6,D7                         ; read: data comes in
DCDSetRW.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SendCmd                                                                                   $0364BE
;
; Sends a command to the HD20. The work is in the routine at the RAM vector jSendCmd. In this ROM
; that is jtSendCmd.
;
; In:    see jtSendCmd
; Out:   see jtSendCmd
; Uses:  D0-D2, D4, D6, D7, A0, A3, A5
; Name:  Apple, PatchPlusROM.a:2324. Only the name is in the 1994 source
;---------------------------------------------------------------------------------------------------
SendCmd:
        MOVE.L    jSendCmd,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtSendCmd                                                                                 $0364C4
;
; Sends a command to the HD20. A write also sends its first block of data. A packet has 6 bytes of
; header (command, sequence number, 4 bytes for the first block), then the data, then a checksum.
; The data of a block is 20 bytes of file tags and 512 bytes. The routine calculates how many groups
; of 7 bytes the packet and its reply have.
;
; In:    D1.B  only at DCDNextBlock: the command
;        D3.B  only at DCDNextBlock: number of blocks that remain
;        D6.L  number of data bytes to send
;        D7.L  number of data bytes to receive
;        A1    SonyVars, with the command from dcdCmd up
;        A4    the data
;        A5    0, or a tag buffer, with 12 bytes for each block
; Out:   D0    the condition codes: Z = 1 if there is no error. If not, see DCDError
;        D4.L  0 = no block is complete
;        D6    low word: number of groups to send after the first one. High word: number of data
;              bytes in the last one
;        D7    the same for the reply
;        A0    IWM
;        A3    address of the IWM data register
;        A5    12 higher, if it is not 0 and this is a write
; Uses:  D0-D2, D4, D6, D7, A0, A3, A5
; Name:  ours
;---------------------------------------------------------------------------------------------------
jtSendCmd:
        MOVEA.L   IWM,A0
        LEA       q6L(A0),A3
        MOVE.L    D6,bufSize(A1)
        ADD.L     D7,bufSize(A1)
        MOVE.B    dcdCmd(A1),D1
        CMPI.B    #dcStatus,D1
        BGE.S     jtSendCmd.groups              ; not a read or a write: no file tags
        TST.B     D1                            ; dcRead = 0
        BNE.S     jtSendCmd.write
        ADDI.W    #tagSize,D7                   ; read: the reply has the tags also
        BRA.S     jtSendCmd.groups
jtSendCmd.write:
        ADDI.W    #tagSize,D6                   ; write: the packet has the tags also
        MOVE.L    A5,D0
        BNE.S     jtSendCmd.groups              ; the tags come from the tag buffer
        ; The tags come from low memory. After an error in the middle of a request, BufTgFFlg has
        ; the number of the first block again. The tags of the new try thus have a block number that
        ; is too small.
        ADDA.W    #tagBytes,A1
        MOVE.L    BufTgFNum,(A1)+
        MOVE.L    BufTgFFlg,(A1)+
        MOVE.L    BufTgDate,(A1)+
        MOVE.L    HFSTagData,(A1)+              ; 8 bytes more, for HFS
        MOVE.L    HFSTagData+4,(A1)+
        MOVEA.L   SonyVars,A1
        ; A packet has n data bytes, 6 header bytes and the checksum, thus (n + 6) / 7 groups after
        ; the first one. DIVU also puts the remainder into the high word.
jtSendCmd.groups:
        ADDQ.W    #6,D6
        DIVU.W    #7,D6
        ANDI.W    #$7F,D6
        ADDQ.W    #6,D7
        DIVU.W    #7,D7
        ANDI.W    #$7F,D7
        MOVEQ     #0,D4                         ; no block is complete
        BRA.S     jtSendCmd.send
DCDNextBlock:
        ; DCDGetReply comes here after each good block but the last. For a read, the HD20 sends the
        ; next block without a command. For a write, the driver sends the next block with bit 6 in
        ; the command.
        TST.B     D1
        BEQ.S     jtSendCmd.exit                ; a read
        ORI.B     #$40,dcdCmd(A1)
        MOVE.B    D3,seqNum(A1)
        ADDQ.L    #1,tagBytes+4(A1)             ; the block number in the file tags
        MOVE.W    #tNextChk,chkTime(A1)
        MOVE.W    #tNextMax,maxTime(A1)
jtSendCmd.send:
        CMPI.B    #dcStatus,D1
        BGE.S     jtSendCmd.go
        TST.B     D1
        BEQ.S     jtSendCmd.go                  ; read
        MOVE.L    A5,D0
        BEQ.S     jtSendCmd.go                  ; no tag buffer
        ; The tags come from the tag buffer. A5 does not go back after an error. Thus a new try
        ; sends the tags of the block after this one.
        ADDA.W    #tagBytes,A1
        MOVE.L    (A5)+,(A1)+
        MOVE.L    (A5)+,(A1)+
        MOVE.L    (A5)+,(A1)+
        MOVEA.L   SonyVars,A1
jtSendCmd.go:
        BSR.W     DCDWrite                      ; sends the packet
        BNE.W     DCDError
jtSendCmd.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; DCDGetReply                                                                               $036568
;
; Reads the reply of the HD20 and examines it. If more blocks must follow, it sends the next block
; of a write, or lets the HD20 send the next block of a read.
;
; In:    D3.B  number of blocks to do
;        D4.L  number of complete blocks
;        D7    size of the reply, from jtSendCmd
;        A1    SonyVars
;        A4    the data
;        A5    0, or a tag buffer
; Out:   condition codes: Z = 1 if the reply is good and more must come
;        D0.L  if Z = 0: 0 = all is complete, 1 = error
;        lastStatus, lastResult  if there is an error
;        D3, D4, A4, A5  updated
; Uses:  D0-D4, A0, A3-A5
; Name:  ours
;---------------------------------------------------------------------------------------------------
DCDGetReply:
        MOVEA.L   IWM,A0
        LEA       q6L(A0),A3
        MOVE.B    dcdCmd(A1),D1
        ANDI.B    #$3F,D1                       ; without the bit for "next block"
        BSR.W     DCDReadPacket
        BNE.W     DCDError                      ; an error, the code is in D0
        MOVE.L    dcdCmd(A1),D0
        MOVE.B    #invalidResp,D0
        ; A bug: the response is now in the position of the command. If the response is not correct,
        ; the driver does not write the command again. The HD20 sends $7F if the checksum of the
        ; command is not correct. Then this subtraction gives $FF, and all other tries send the
        ; command $3F.
        ; The drivers of 1985 and 1986 have the same code.
        SUBI.B    #$80,dcdCmd(A1)               ; the response is the command + $80
        CMP.B     dcdCmd(A1),D1
        BNE.S     DCDError                      ; this is not a reply to the command
        CMPI.B    #dcStatus,D1
        BGE.S     DCDGetReply.status            ; only a read or a write has a sequence number
        MOVE.B    #sqncNumErr,D0
        CMP.B     seqNum(A1),D3
        BEQ.S     DCDGetReply.tags              ; the correct block
        ; Make the error report: response, correct sequence number, the received one, error code.
        SWAP      D0
        MOVE.B    D3,D0
        SWAP      D0
        ROR.L     #8,D0
        MOVE.B    seqNum(A1),D0
        ROL.L     #8,D0
        BRA.S     DCDError
DCDGetReply.tags:
        TST.B     D1
        BNE.S     DCDGetReply.status            ; write
        MOVE.L    A5,D0
        BEQ.S     DCDGetReply.toLow             ; no tag buffer
        ; A5 goes on before the test of the status below. If the status shows an error, the new try
        ; puts the tags 12 bytes too far into the buffer.
        ADDA.W    #tagBytes,A1
        MOVE.L    (A1)+,(A5)+
        MOVE.L    (A1)+,(A5)+
        MOVE.L    (A1)+,(A5)+
        MOVEA.L   SonyVars,A1
DCDGetReply.toLow:
        ADDA.W    #tagBytes,A1
        MOVE.L    (A1)+,BufTgFNum
        MOVE.L    (A1)+,BufTgFFlg
        MOVE.L    (A1)+,BufTgDate
        MOVE.L    (A1)+,HFSTagData
        MOVE.L    (A1)+,HFSTagData+4
        MOVEA.L   SonyVars,A1
        ; The first status byte has one bit for each type of error. The driver uses bit 0, opFailed
        ; (MPW SonyEqu.a:542). The specification of May 1985 has that error in bit 7. It also tells
        ; that the Macintosh does a new try only for that error, and not for the other bits.
DCDGetReply.status:
        MOVEQ     #nonZerStat,D2
        MOVE.L    dcdStatus(A1),D0
        BTST      #opFailed,D0
        BNE.S     DCDGetReply.report            ; the HD20 tells of an error
        ; $A is an error also: bit 3 = read error, bit 1 = servo error, and bit 0 is not set. The
        ; names are from Apple's program HD Diag (HD20 Startup disk, 1985), "Decode Last Error". Its
        ; other names for this byte: bit 2 = header timeout, bit 6 = write buffer overflow. We think
        ; that the HD20 sends $A for a good block. Its program (342-0343-B.asm) corrects a servo
        ; error, and then it reads the block (ServoOk and X_ReadErr). This is not sure: the routines
        ; that set the 2 bits are in the Z8 chip, and we do not have its code. Their names are from
        ; the program for the Widget disk. It is not sure that each name is at the correct address.
        ; If the program cannot correct the error, it goes to Abort, also in the Z8 chip. In Apple's
        ; program for the Widget disk, Abort also sets bit 0 (EXCEPT.ASSEM). The program of the HD20
        ; comes from that program. Bit 3 alone is no error for this driver. An HD20 did send that:
        ; an error list on Apple's disk HD-20 Tests 2.0 has the status $08040086 for a read. The
        ; program HD 20 Test also uses bit 0. With bit 0, it counts a hard error. Without bit 0, it
        ; counts a soft error.
        CMPI.B    #$A,dcdStatus(A1)
        BEQ.S     DCDGetReply.report
        ADDA.L    bufSize(A1),A4                ; the next block in the buffer
        ADDQ.L    #1,D4                         ; one more is complete
        SUBQ.B    #1,D3
        BNE.W     DCDNextBlock
        MOVEQ     #0,D0                         ; all blocks are complete
DCDGetReply.finish:
        ANDI.W    #$FFFB,SR                     ; Z = 0
        RTS
DCDError:
        MOVEQ     #comErr,D2
        ROR.L     #8,D0                         ; the error code goes to the high byte
DCDGetReply.report:
        MOVE.L    D0,lastStatus(A1)
        MOVE.B    D2,lastResult(A1)
        MOVEQ     #1,D0
        BRA.S     DCDGetReply.finish

;---------------------------------------------------------------------------------------------------
; DCDReadPacket                                                                             $03661E
;
; Reads a packet from the HD20. The first 26 bytes (response, sequence number, status, tags) go to
; dcdCmd and up, the others to the buffer.
;
; On the line, each byte has bit 7 = 1, because the IWM finds its bytes from that bit. Thus 7 data
; bytes become 8 bytes: first the 7 high bits of each, then one byte with the 7 low bits. The sum of
; all data bytes and the checksum is 0.
;
; The loop decodes one group while it reads the next one. Interrupts are off. If the SCC gets an
; interrupt, the routine tells the HD20 to stop after the current group. It lets the interrupt
; occur, and then goes on.
;
; In:    D7    low word: number of groups after the first one. High word: number of data bytes in
;              the last group
;        A0    IWM
;        A1    SonyVars
;        A3    address of the IWM data register
;        A4    buffer for the data
; Out:   D0.B  0, or rdHsHi, rdSyncTO, rdGroupTO, rdHoffSyncTO, rdHsHiTO, rdChksumErr. The condition
;              codes agree with it
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
DCDReadPacket:
        MOVE.W    SR,-(SP)
        MOVEM.L   D1-D7/A1/A4-A6,-(SP)
        ADDA.W    #dcdCmd,A1
        MOVEQ     #0,D5                         ; the checksum
        TST.B     q6H(A0)
        MOVEQ     #rdHsHi,D0
        TST.B     q7L(A0)
        BMI.W     DCDReadPacket.exit            ; the handshake line is high: the HD20 has no reply
        MOVEM.L   SCCRd,A5-A6                   ; the read and the write address of the SCC
        ADDQ.W    #2,A5                         ; its control register for channel A, for reads
        ADDQ.W    #2,A6                         ; and for writes
        ORI.W     #$700,SR                      ; no interrupts at all
        TST.B     ph0H(A0)                      ; tells the HD20 to send
        TST.B     ph1L(A0)
        TST.B     (A3)                          ; A3 is q6L: the IWM reads data
        MOVEQ     #rdSyncTO,D0
        MOVEQ     #2,D6
        SWAP      D6                            ; 131071 tries
DCDReadPacket.sync:
        SUBQ.L    #1,D6
        BEQ.W     DCDReadPacket.exit
        CMPI.B    #syncByte,(A3)
        BNE.S     DCDReadPacket.sync
        ; Read the first group. The 81st read without a byte ends it. The 8 bytes have
        ; one count together.
        MOVE.W    #80,D6
DCDReadPacket.byte1:
        MOVE.B    (A3),D1
        DBMI      D6,DCDReadPacket.byte1
        BPL.S     DCDReadPacket.timeOut         ; no byte came
        ; $BF is the response $7F (or $7E). $7F shows that the checksum of the command was
        ; incorrect. This reply has only one group with 6 data bytes. DCDGetReply then finds that it
        ; does not agree with the command, and gives the error invalidResp.
        CMPI.B    #$BF,D1
        BNE.S     DCDReadPacket.store1
        MOVEQ     #6,D7
        SWAP      D7
DCDReadPacket.store1:
        SWAP      D1                            ; 2 bytes in each register
DCDReadPacket.byte2:
        MOVE.B    (A3),D1
        DBMI      D6,DCDReadPacket.byte2
        BPL.S     DCDReadPacket.timeOut
        SWAP      D1
DCDReadPacket.byte3:
        MOVE.B    (A3),D2
        DBMI      D6,DCDReadPacket.byte3
        BPL.S     DCDReadPacket.timeOut
        SWAP      D2
DCDReadPacket.byte4:
        MOVE.B    (A3),D2
        DBMI      D6,DCDReadPacket.byte4
        BPL.S     DCDReadPacket.timeOut
        SWAP      D2
DCDReadPacket.byte5:
        MOVE.B    (A3),D3
        DBMI      D6,DCDReadPacket.byte5
        BPL.S     DCDReadPacket.timeOut
        SWAP      D3
DCDReadPacket.byte6:
        MOVE.B    (A3),D3
        DBMI      D6,DCDReadPacket.byte6
        BPL.S     DCDReadPacket.timeOut
        SWAP      D3
DCDReadPacket.byte7:
        MOVE.B    (A3),D4
        DBMI      D6,DCDReadPacket.byte7
        BPL.S     DCDReadPacket.timeOut
        SWAP      D4
DCDReadPacket.byte8:
        MOVE.B    (A3),D4                       ; the low bits of all 7
        DBMI      D6,DCDReadPacket.byte8
        BPL.S     DCDReadPacket.timeOut
        DBF       D7,DCDReadPacket.prepare      ; more groups follow
        BRA.W     DCDReadPacket.last            ; the reply has only one group
DCDReadPacket.timeOut:
        MOVEQ     #rdGroupTO,D0
        BRA.W     DCDReadPacket.exit
        ; Prepare the loop. The first 3 groups and 5 bytes of the next one are the 26 bytes for the
        ; variables.
DCDReadPacket.prepare:
        MOVEQ     #3,D6
        SWAP      D6
        MOVE.W    #80,D6
        ; The loop. For each byte: the next low bit goes into the X flag, and ADDX puts it below the
        ; 7 high bits. Then the next byte comes from the IWM.
DCDReadPacket.group:
        LSR.B     #1,D4                         ; byte 1
        ADDX.B    D1,D1
        ADD.B     D1,D5
        MOVE.B    D1,(A1)+
DCDReadPacket.next1:
        MOVE.B    (A3),D1
        DBMI      D6,DCDReadPacket.next1
        BPL.S     DCDReadPacket.timeOut
        SWAP      D1
        MOVE.B    #3,(A6)                       ; selects register 3 of the SCC, the interrupts that wait
        LSR.B     #1,D4                         ; byte 2
        ADDX.B    D1,D1
        ADD.B     D1,D5
        MOVE.B    D1,(A1)+
DCDReadPacket.next2:
        MOVE.B    (A3),D1
        DBMI      D6,DCDReadPacket.next2
        BPL.S     DCDReadPacket.timeOut
        SWAP      D1
        TST.W     D7
        BEQ.S     DCDReadPacket.wantStop        ; the last group: do not stop
        TST.B     (A5)                          ; does an interrupt wait?
DCDReadPacket.wantStop:
        SNE       D0                            ; D0.B = $FF: yes
        LSR.B     #1,D4                         ; byte 3
        ADDX.B    D2,D2
        ADD.B     D2,D5
        MOVE.B    D2,(A1)+
DCDReadPacket.next3:
        MOVE.B    (A3),D2
        DBMI      D6,DCDReadPacket.next3
        BPL.S     DCDReadPacket.timeOut
        SWAP      D2
        LSR.B     #1,D4                         ; byte 4
        ADDX.B    D2,D2
        ADD.B     D2,D5
        MOVE.B    D2,(A1)+
DCDReadPacket.next4:
        MOVE.B    (A3),D2
        DBMI      D6,DCDReadPacket.next4
        BPL.S     DCDReadPacket.timeOut
        SWAP      D2
        TST.B     D0
        BEQ.S     DCDReadPacket.byte5out
        TST.B     (A0)                          ; tells the HD20 to stop after this group (ph0 low)
DCDReadPacket.byte5out:
        LSR.B     #1,D4                         ; byte 5
        ADDX.B    D3,D3
        ADD.B     D3,D5
        MOVE.B    D3,(A1)+
DCDReadPacket.next5:
        MOVE.B    (A3),D3
        DBMI      D6,DCDReadPacket.next5
DCDReadPacket.late:
        BPL.S     DCDReadPacket.timeOut         ; no byte came. This is also a step for branches from below
        SWAP      D3
        SWAP      D6                            ; D6 high word = the counter of the groups for the variables
        DBF       D6,DCDReadPacket.byte6out
        MOVEA.L   A4,A1                         ; from here the bytes go to the buffer
DCDReadPacket.byte6out:
        SWAP      D6
        LSR.B     #1,D4                         ; byte 6
        ADDX.B    D3,D3
        ADD.B     D3,D5
        MOVE.B    D3,(A1)+
DCDReadPacket.next6:
        MOVE.B    (A3),D3
        DBMI      D6,DCDReadPacket.next6
        BPL.S     DCDReadPacket.late
        SWAP      D3
        LSR.B     #1,D4                         ; byte 7
        SWAP      D4
        ADDX.B    D4,D4
        ADD.B     D4,D5
        MOVE.B    D4,(A1)+
DCDReadPacket.next7:
        MOVE.B    (A3),D4
        DBMI      D6,DCDReadPacket.next7
        BPL.S     DCDReadPacket.late
        SWAP      D4
        MOVE.W    #80,D6
DCDReadPacket.next8:
        MOVE.B    (A3),D4
        DBMI      D6,DCDReadPacket.next8
        BPL.S     DCDReadPacket.late
        TST.B     D0                            ; must the HD20 stop?
        DBNE      D7,DCDReadPacket.group        ; no: go on
        BEQ.S     DCDReadPacket.last            ; all groups are complete
        ; The HD20 stopped. Let the interrupt occur, and then start the HD20 again.
        TST.B     (A5)                          ; no effect: the SCC is at register 0
        ANDI.W    #$F8FF,SR                     ; the interrupt occurs here
        SUBQ.W    #1,D7                         ; DBNE did not count this group
        MOVEQ     #$10,D0                       ; a short wait
DCDReadPacket.pause:
        DBF       D0,DCDReadPacket.pause
        ORI.W     #$700,SR
        TST.B     ph0H(A0)                      ; tells the HD20 to go on
        TST.B     (A3)                          ; the IWM reads data
        CLR.W     D0
DCDReadPacket.sync2:
        SUBQ.W    #1,D0
        BEQ.S     DCDReadPacket.noSync
        CMPI.B    #syncByte,(A3)
        BNE.S     DCDReadPacket.sync2
        BRA.W     DCDReadPacket.group
DCDReadPacket.noSync:
        MOVEQ     #rdHoffSyncTO,D0
        BRA.S     DCDReadPacket.exit
        ; The last group. It has 0 to 6 data bytes. Its last byte is the checksum, and the driver
        ; does not use the bytes between.
DCDReadPacket.last:
        SWAP      D7                            ; D7 = number of data bytes
        LSR.B     #1,D4
        ADDX.B    D1,D1
        ADD.B     D1,D5
        SUBQ.W    #1,D7
        BMI.S     DCDReadPacket.sum2            ; not a data byte: only add it
        MOVE.B    D1,(A1)+
DCDReadPacket.sum2:
        SWAP      D1
        LSR.B     #1,D4
        ADDX.B    D1,D1
        ADD.B     D1,D5
        SUBQ.W    #1,D7
        BMI.S     DCDReadPacket.sum3
        MOVE.B    D1,(A1)+
DCDReadPacket.sum3:
        LSR.B     #1,D4
        ADDX.B    D2,D2
        ADD.B     D2,D5
        SUBQ.W    #1,D7
        BMI.S     DCDReadPacket.sum4
        MOVE.B    D2,(A1)+
DCDReadPacket.sum4:
        SWAP      D2
        LSR.B     #1,D4
        ADDX.B    D2,D2
        ADD.B     D2,D5
        SUBQ.W    #1,D7
        BMI.S     DCDReadPacket.sum5
        MOVE.B    D2,(A1)+
DCDReadPacket.sum5:
        LSR.B     #1,D4
        ADDX.B    D3,D3
        ADD.B     D3,D5
        SUBQ.W    #1,D7
        BMI.S     DCDReadPacket.sum6
        MOVE.B    D3,(A1)+
DCDReadPacket.sum6:
        SWAP      D3
        LSR.B     #1,D4
        ADDX.B    D3,D3
        ADD.B     D3,D5
        SUBQ.W    #1,D7
        BMI.S     DCDReadPacket.sum7
        MOVE.B    D3,(A1)+
DCDReadPacket.sum7:
        LSR.B     #1,D4                         ; the checksum
        SWAP      D4
        ADDX.B    D4,D4
        ADD.B     D4,D5
        TST.B     ph1H(A0)                      ; tells the HD20 that the driver has the packet
        TST.B     q6H(A0)
        MOVEQ     #rdHsHiTO,D0
        TST.B     q7L(A0)
        BPL.S     DCDReadPacket.exit            ; the handshake line is low: the HD20 is not at the end
        MOVE.B    D5,D0                         ; the sum
        BEQ.S     DCDReadPacket.exit            ; 0: correct
        MOVEQ     #rdChksumErr,D0
DCDReadPacket.exit:
        TST.B     (A5)                          ; the SCC goes back to register 0
        TST.B     ph1H(A0)                      ; the idle state
        TST.B     (A0)                          ; ph0 low
        MOVEM.L   (SP)+,D1-D7/A1/A4-A6
        MOVE.W    (SP)+,SR
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DCDWrite                                                                                  $036830
;
; Sends a command, and the data of a write, to the Hard Disk 20 (HD20). Apple's files also call it
; DCD. This disk connects to the disk port and uses the IWM, the chip for the floppy disks. The IWM
; can send only bytes with bit 7 = 1. Thus each group of 7 bytes goes out as 8 bytes. The first byte
; has the 7 low bits, and the other 7 bytes have bits 1 to 7.
;
; The transfer is a sync byte, 2 size bytes, the groups, a checksum and 2 zeros. The first group
; starts with the 6 command bytes, and the checksum completes the last group. The 68000 sends each
; byte in a loop with interrupts off. If a serial interrupt waits, the routine stops after a group
; and tells the disk to wait. Then it enables the interrupts for a short time.
;
; Name:  ours
; In:    D1.B  command. For a write, the 20 tag bytes follow the command bytes, and then the data
;              comes from A4
;        D6.W  number of full groups after the first group
;        D7.W  number of groups in the answer after the first group
;        A0.L  base address of the IWM
;        A1.L  SonyVars, with the command at dcdCmd
;        A3.L  IWM address q6L, for the status of the transfer
;        A4.L  data for the disk
; Out:   D0.B  0, or an error: wrtHsLw, wrtHSLwTO or wrtHSHighTO. The condition codes agree
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
DCDWrite:
        MOVE.W    SR,-(SP)
        MOVEM.L   D1-D7/A1/A4-A6,-(SP)
        ADDA.W    #dcdCmd,A1
        MOVEM.L   SCCRd,A5-A6                   ; A5 = SCC for reads, A6 = SCC for writes
        ADDQ.W    #aCtl,A5                      ; the control register of channel A
        ADDQ.W    #2,A6
        MOVE.B    D1,D4                         ; keep the command in the high word of D4
        SWAP      D4
        SWAP      D6                            ; D6 high word = size of the answer
        MOVE.W    D7,D6
        SWAP      D6
        MOVEQ     #0,D5                         ; D5 = the sum of all bytes
        ; Prepare the first 6 bytes. ROXR moves the low bit of the byte into the X flag, and then
        ; from X into D4. Each register D1 to D3 holds 2 bytes, one in each word. D4 starts with
        ; $FF, thus its bit 7 is 1 when it is complete.
        ST        D4                            ; D4 collects the low bits
        MOVE.B    (A1)+,D1                      ; byte 1
        ADD.B     D1,D5
        ROXR.B    #1,D1
        ORI.B     #$80,D1                       ; bit 7 must be 1 for the IWM
        ROXR.B    #1,D4                         ; its low bit goes into D4
        SWAP      D1
        MOVE.B    (A1)+,D1                      ; byte 2
        ADD.B     D1,D5
        ROXR.B    #1,D1
        ORI.B     #$80,D1
        ROXR.B    #1,D4
        SWAP      D1
        MOVE.B    (A1)+,D2                      ; byte 3
        ADD.B     D2,D5
        ROXR.B    #1,D2
        ORI.B     #$80,D2
        ROXR.B    #1,D4
        SWAP      D2
        MOVE.B    (A1)+,D2                      ; byte 4
        ADD.B     D2,D5
        ROXR.B    #1,D2
        ORI.B     #$80,D2
        ROXR.B    #1,D4
        SWAP      D2
        MOVE.B    (A1)+,D3                      ; byte 5
        ADD.B     D3,D5
        ROXR.B    #1,D3
        ORI.B     #$80,D3
        ROXR.B    #1,D4
        SWAP      D3
        MOVE.B    (A1)+,D3                      ; byte 6
        ADD.B     D3,D5
        ROXR.B    #1,D3
        ORI.B     #$80,D3
        ROXR.B    #1,D4
        SWAP      D3
        SWAP      D4                            ; the command again, for the test below
        ; First, the handshake line of the disk must be high. Then set the line ph0, the request to
        ; send, and wait until the disk answers with a low level.
        TST.B     q6H(A0)
        MOVEQ     #wrtHsLw,D0
        TST.B     q7L(A0)                       ; bit 7 = the handshake line
        BPL.W     DCDWrite.exit                 ; low: error
        TST.B     ph0H(A0)                      ; we want to send
        MOVEQ     #wrtHSLwTO,D0
        MOVEQ     #$14,D7                       ; $13FFFF tries
        SWAP      D7
DCDWrite.waitReady:
        SUBQ.L    #1,D7
        BEQ.W     DCDWrite.exit                 ; the disk does not answer
        TST.B     q7L(A0)
        BMI.S     DCDWrite.waitReady
        TST.B     ph1L(A0)
        LEA       q6H(A0),A0                    ; from here A0 = the write address of the IWM
        ORI.W     #$700,SR                      ; all interrupts off: the disk does not wait
        ; The first 6 bytes and 20 tag bytes come from SonyVars. The tag bytes end in loop number 3,
        ; before its last byte. D7 counts the loops until this point.
        MOVEQ     #2,D7
        CMPI.B    #4,D4
        BLT.S     DCDWrite.short                ; commands 0 to 3. Only a write sends tags
        MOVEQ     #-1,D7                        ; no tags: A1 does not change in the loop
        MOVEA.L   A4,A1
DCDWrite.short:
        MOVEQ     #$10,D0
DCDWrite.pause:
        DBF       D0,DCDWrite.pause
        ; Send the sync byte and the 2 sizes. A size is a number of groups, plus 1 for the first
        ; group, with bit 7 = 1.
        MOVE.L    D6,D0
        ADDI.L    #$810081,D0
        MOVE.B    #syncByte,q7H-q6H(A0)         ; q7H: the IWM starts to write
DCDWrite.waitSize1:
        TST.B     (A3)                          ; bit 7 = 1: the IWM can get a byte
        BPL.S     DCDWrite.waitSize1
        MOVE.B    D0,(A0)                       ; number of groups that we send
        SWAP      D0
DCDWrite.waitSize2:
        TST.B     (A3)
        BPL.S     DCDWrite.waitSize2
        MOVE.B    D0,(A0)                       ; number of groups in the answer
        MOVEQ     #-$80,D0                      ; D0 = $80, the mask for bit 7
        BRA.W     DCDWrite.nextGroup
        ; The loop sends one group and prepares the next one at the same time. Here D1 to D3 have 6
        ; bytes of the group, and D4 has their low bits.
DCDWrite.group:
        MOVE.B    (A1)+,D4                      ; byte 7
        ADD.B     D4,D5
        ROXR.B    #1,D4
        OR.B      D0,D4
        SWAP      D4                            ; the byte of low bits
        ROXR.B    #2,D4                         ; add the last low bit, and a 1 in bit 7
DCDWrite.waitBits:
        TST.B     (A3)
        BPL.S     DCDWrite.waitBits
        MOVE.B    D4,(A0)                       ; the low bits go first
        ST        D4                            ; start to collect the low bits of the next group
        MOVE.B    #3,(A6)                       ; select SCC read register 3: which interrupts wait?
DCDWrite.wait1:
        TST.B     (A3)
        BPL.S     DCDWrite.wait1
        MOVE.B    D1,(A0)                       ; byte 1 goes out
        MOVE.B    (A1)+,D1                      ; byte 1 of the next group
        ADD.B     D1,D5
        ROXR.B    #1,D1
        OR.B      D0,D1
        ROXR.B    #1,D4
        SWAP      D1
        TST.B     (A5)                          ; does an SCC interrupt wait?
        BEQ.S     DCDWrite.noSerial
        BSET      #$1F,D6                       ; yes: stop for a short time after this group
DCDWrite.noSerial:
        TST.B     (A3)
        BPL.S     DCDWrite.noSerial
        MOVE.B    D1,(A0)                       ; byte 2
        MOVE.B    (A1)+,D1
        ADD.B     D1,D5
        ROXR.B    #1,D1
        OR.B      D0,D1
        ROXR.B    #1,D4
        SWAP      D1
        TST.W     D6                            ; does only the last group follow?
        BNE.S     DCDWrite.wait3
        BCLR      #$1F,D6                       ; yes: do not stop
DCDWrite.wait3:
        TST.B     (A3)
        BPL.S     DCDWrite.wait3
        MOVE.B    D2,(A0)                       ; byte 3
        MOVE.B    (A1)+,D2
        ADD.B     D2,D5
        ROXR.B    #1,D2
        OR.B      D0,D2
        ROXR.B    #1,D4
        SWAP      D2
        BTST      #$1F,D6
        BEQ.S     DCDWrite.wait4
        TST.B     ph0L-q6H(A0)                  ; ph0 low during a group: we stop after it
DCDWrite.wait4:
        TST.B     (A3)
        BPL.S     DCDWrite.wait4
        MOVE.B    D2,(A0)                       ; byte 4
        MOVE.B    (A1)+,D2
        ADD.B     D2,D5
        ROXR.B    #1,D2
        OR.B      D0,D2
        ROXR.B    #1,D4
        SWAP      D2
DCDWrite.wait5:
        TST.B     (A3)
        BPL.S     DCDWrite.wait5
        MOVE.B    D3,(A0)                       ; byte 5
        MOVE.B    (A1)+,D3
        ADD.B     D3,D5
        ROXR.B    #1,D3
        OR.B      D0,D3
        ROXR.B    #1,D4
        SWAP      D3
        DBF       D7,DCDWrite.wait6
        MOVEA.L   A4,A1                         ; the tag bytes end here: go on with the data
DCDWrite.wait6:
        TST.B     (A3)
        BPL.S     DCDWrite.wait6
        MOVE.B    D3,(A0)                       ; byte 6
        MOVE.B    (A1)+,D3
        ADD.B     D3,D5
        ROXR.B    #1,D3
        OR.B      D0,D3
        ROXR.B    #1,D4
        SWAP      D3
        SWAP      D4                            ; byte 7 of the group that goes out
DCDWrite.wait7:
        TST.B     (A3)
        BPL.S     DCDWrite.wait7
        MOVE.B    D4,(A0)                       ; byte 7
        BCLR      #$1F,D6                       ; stop after this group?
        BNE.S     DCDWrite.holdOff
DCDWrite.nextGroup:
        DBF       D6,DCDWrite.group
        BRA.S     DCDWrite.lastGroup
        ; Stop for a short time. Send one zero, then enable the interrupts. The serial driver can
        ; then get its bytes from the SCC.
DCDWrite.holdOff:
        CLR.B     D0
DCDWrite.waitZero:
        TST.B     (A3)
        BPL.S     DCDWrite.waitZero
        MOVE.B    D0,(A0)
        ANDI.W    #$F8FF,SR                     ; interrupts on
        MOVE.W    #$10,D0
DCDWrite.letIn:
        DBF       D0,DCDWrite.letIn
        SUBQ.W    #1,D6                         ; this replaces the count of the DBF above
        TST.B     q7L-q6H(A0)                   ; the IWM stops the write
        TST.B     q6L-q6H(A0)
        TST.B     (A0)                          ; q6H
        TST.B     ph0H-q6H(A0)                  ; we want to send again
        MOVE.W    #$10,D0
DCDWrite.settle:
        DBF       D0,DCDWrite.settle
        MOVEQ     #-$80,D0                      ; $80, the mask for bit 7
        ORI.W     #$700,SR
        MOVE.B    #syncByte,q7H-q6H(A0)         ; write again, with a new sync byte
        BRA.W     DCDWrite.group
        ; The last group. Its byte 7 is the checksum, which makes the sum of all bytes 0.
DCDWrite.lastGroup:
        NEG.B     D5
        ROXR.B    #1,D5
        OR.B      D0,D5
        SWAP      D4
        ROXR.B    #2,D4
DCDWrite.waitLast:
        TST.B     (A3)
        BPL.S     DCDWrite.waitLast
        MOVE.B    D4,(A0)                       ; the low bits
DCDWrite.last1:
        TST.B     (A3)
        BPL.S     DCDWrite.last1
        MOVE.B    D1,(A0)
        SWAP      D1
DCDWrite.last2:
        TST.B     (A3)
        BPL.S     DCDWrite.last2
        MOVE.B    D1,(A0)
DCDWrite.last3:
        TST.B     (A3)
        BPL.S     DCDWrite.last3
        MOVE.B    D2,(A0)
        SWAP      D2
DCDWrite.last4:
        TST.B     (A3)
        BPL.S     DCDWrite.last4
        MOVE.B    D2,(A0)
DCDWrite.last5:
        TST.B     (A3)
        BPL.S     DCDWrite.last5
        MOVE.B    D3,(A0)
        SWAP      D3
DCDWrite.last6:
        TST.B     (A3)
        BPL.S     DCDWrite.last6
        MOVE.B    D3,(A0)
DCDWrite.last7:
        TST.B     (A3)
        BPL.S     DCDWrite.last7
        MOVE.B    D5,(A0)                       ; the checksum
DCDWrite.zero1:
        TST.B     (A3)
        BPL.S     DCDWrite.zero1
        MOVEQ     #0,D0
        MOVE.B    D0,(A0)
DCDWrite.zero2:
        TST.B     (A3)
        BPL.S     DCDWrite.zero2
        ; After the second zero, wait until the handshake line is high again: the disk has all the
        ; bytes.
        MOVE.B    D0,(A0)
        MOVEA.L   IWM,A0
        TST.B     ph1H(A0)
        MOVEQ     #wrtHSHighTO,D0
        MOVEQ     #-1,D7                        ; 65534 tries
DCDWrite.waitHigh:
        SUBQ.W    #1,D7
        BEQ.S     DCDWrite.exit
        TST.B     q7L(A0)
        BPL.S     DCDWrite.waitHigh
        MOVEQ     #0,D0
DCDWrite.exit:
        TST.B     ph1H(A0)
        TST.B     (A0)                          ; ph0 low: the end of the request
        MOVEM.L   (SP)+,D1-D7/A1/A4-A6
        MOVE.W    (SP)+,SR
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DCDReset                                                                                  $036A76
;
; Resets the controller of the HD20, through the RAM vector jDCDReset. In this ROM that is
; jtDCDReset. The RTS is the jump: it removes the address of the routine from the stack.
;
; Name:  Apple, SonyEqu.a:647. Only the name is in the 1994 source
; In:    A0.L  base address of the IWM
; Out:   see jtDCDReset
; Uses:  D0-D2, A0-A3
;---------------------------------------------------------------------------------------------------
DCDReset:
        MOVE.L    jDCDReset,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtDCDReset                                                                                $036A7C
;
; Resets the controller of the HD20. The routine sets the reset state on the lines of the disk port
; for 100 ms and waits 2 seconds. Then it looks at the handshake line each 10 ms, for a maximum of
; 16 seconds.
;
; The routine can wait without a loop: WakeUp returns to the caller of the driver, and a timer calls
; the driver again. The stack does not keep its contents during this time. Thus the return address
; goes into A3, which WakeUp keeps.
;
; Name:  ours
; In:    A0.L  base address of the IWM
; Out:   D0.L  0, or -1 = the controller does not answer. The condition codes agree
;        A0    base address of the IWM
;        A1    SonyVars
; Uses:  D0-D2, A0-A3
;---------------------------------------------------------------------------------------------------
jtDCDReset:
        MOVEA.L   (SP)+,A3
        BSR.W     SetChipMode                   ; the registers of the IWM and their mode, see DCDCommand
        BSR.W     DiskSelect                    ; select the drive. A0 = IWM, A1 = SonyVars
        ; The state ph2 = 1, ph1 = 0, ph0 = 0 is the reset (dcdReset, MPW SonyEqu.a:567).
        TST.B     ph2H(A0)
        TST.B     ph1L(A0)
        TST.B     (A0)                          ; ph0L
        MOVE.W    #1000,D0                      ; 100 ms (tRstAssert, MPW SonyEqu.a:559)
        BSR.W     WakeUp
        TST.B     ph1H(A0)                      ; the end of the reset: select the handshake line
        TST.B     ph2L(A0)
        MOVE.W    #20000,D0                     ; 2 seconds (tRstSettle)
        BSR.W     WakeUp
        MOVE.W    #100,chkTime(A1)              ; 10 ms (tRstChk)
        MOVE.W    #1600,maxTime(A1)             ; 1600 times, 16 seconds (tRstMax)
jtDCDReset.look:
        BSR.W     Sense                         ; D0 = the state of the IWM, with the handshake line in bit 7
        BMI.S     jtDCDReset.ready              ; high: the controller answers
        SUBQ.W    #1,maxTime(A1)
        BMI.S     jtDCDReset.timeOut
        MOVE.W    chkTime(A1),D0
        BSR.W     WakeUp
        BRA.S     jtDCDReset.look
jtDCDReset.ready:
        MOVEQ     #0,D0
        JMP       (A3)
jtDCDReset.timeOut:
        TST.B     q6L(A0)
        MOVEQ     #-1,D0
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; DCDIconReady                                                                              $036AD6
;
; The end of the Control call that gets the icon of the HD20. DCDCommand comes here through
; stsRtnAddr, when the status of the disk is in tagBytes and stsBuffer. The icon is a part of that
; status. The caller gets a pointer to it.
;
; The start of the call is below, at ctlDCDIcon. The Control codes 21 and 22 (iconCC and iconLogCC)
; go there for this disk.
;
; Name:  ours
; In:    D0.W  result of the status command, with its condition codes
;        A1.L  SonyVars
; Out:   csParam of the request: the address of the icon. The driver completes the call
; Uses:  D0, D1, A0-A2, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
DCDIconReady:
        BNE.S     DCDIconReady.done             ; error
        LEA       devIcon(A1),A2
        MOVEA.L   (A1),A0                       ; SonyVars starts with the address of the DCE
        MOVEA.L   dCtlQHead(A0),A0              ; the current request
        MOVE.L    A2,csParam(A0)
DCDIconReady.done:
        BRA.W     DCDDone                       ; complete the call with the result in D0
ctlDCDIcon:
        BNE.W     DiskDone                      ; no drive
DCDGetIcon:
        ; Control calls 21 and 22 for the HD20: get the icon.
        BTST      #devChIcon,driveChar(A1,D1.W) ; does this disk have an icon?
        BEQ.W     DiskCtlErr                    ; no, or no read or write before this call: controlErr
        LEA       DCDIconReady(PC),A0
        MOVE.L    A0,stsRtnAddr(A1)
DCDReadStatus:
        ; Read the status. The driver continues at stsRtnAddr.
        MOVEQ     #dcStatus,D3
        BRA.S     DCDCommand

;---------------------------------------------------------------------------------------------------
; DCDVerifyDisk                                                                             $036B04
;
; The verify command for the HD20, from Control call 5. The disk does the work, and this routine
; sends only the command.
;
; Name:  ours
; In:    A1.L  SonyVars
; Out:   the driver completes the call
; Uses:  D0-D4, D6, D7, A0-A5, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
DCDVerifyDisk:
        MOVEQ     #dcScan,D3
        BRA.S     DCDCommand

;---------------------------------------------------------------------------------------------------
; DCDFormatDisk                                                                             $036B08
;
; Formats the HD20, for Control call 6. The other entry, DCDCommand, does all commands that have no
; data for the disk: status, format and `verify`. After an error, it resets the controller one time
; and tries the command again. The code for a try without a reset is not correct, see $036B72.
;
; Name:  ours
; In:    A1.L  SonyVars
;        D3.B  DCDCommand: the command
; Out:   D0.W  0, or controlErr after the last try. The driver completes the call, but for the
;              status command the code at stsRtnAddr gets control
; Uses:  D0-D4, D6, D7, A0-A5, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
DCDFormatDisk:
        MOVEQ     #dcInit,D3
DCDCommand:
        MOVEA.L   IWM,A0
        TST.B     mtrOff(A0)
        TST.B     isSWIM(A1)
        BPL.S     DCDFormatDisk.select          ; an IWM
        BSR.W     SetChipMode                   ; the registers of the IWM, if the low byte of the type of the HD20 is less than $80: mfmDisk is the same byte
DCDFormatDisk.select:
        BSR.W     DiskSelect
        TST.B     (A0)                          ; ph0L
        TST.B     ph2L(A0)                      ; the idle state of the lines
        CLR.B     dcdFlags(A1)                  ; no second try and no reset before this
        MOVE.B    D3,dcdCmd(A1)
DCDFormatDisk.try:
        MOVEA.L   SonyVars,A1
        ANDI.B    #$3F,dcdCmd(A1)               ; keep only the command number
        SUBA.L    A4,A4                         ; A4 = 0: no data comes back
        SUBA.L    A5,A5                         ; A5 = 0: no special buffer for the tags
        MOVEQ     #1,D3                         ; one block in the answer
        MOVEQ     #0,D6                         ; no data for the disk
        MOVEQ     #0,D7                         ; no data in the answer
        MOVE.W    #100,chkTime(A1)              ; 10 ms
        MOVE.W    #18000,maxTime(A1)            ; 3 minutes, the time for a format
        CMPI.B    #dcStatus,dcdCmd(A1)
        BNE.S     DCDFormatDisk.send
        ; The status command: the answer has 332 bytes, and it must come in 10 seconds. The HD20
        ; sends 336 bytes in the same number of groups, 49, and the driver ignores the last 4. They
        ; are the end of a string of 16 bytes: the location that the Finder shows for the disk.
        MOVE.L    #332,D7
        MOVE.W    #10,chkTime(A1)               ; 1 ms
        MOVE.W    #10000,maxTime(A1)
        LEA       stsBuffer(A1),A4
DCDFormatDisk.send:
        BSR.W     SendCmd                       ; send the command
        BEQ.S     DCDFormatDisk.answer          ; good: wait for the answer
        ; An error. The code has a try without a reset for the checksum error (bChksum). For all
        ; other errors it does a reset. But this code has 3 faults.
        ; The first test reads lastStatus. The type of the error is in lastResult, 4 bytes after it,
        ; and the read and write code at $0363FA looks there. This has no effect: if the byte is 2,
        ; its bit 6 is 0, and the next test goes to the same label.
        ; The test of bChksum does not find the checksum error, because rdChksumErr ($26) does not
        ; have that bit. See DCDReadWrite. Thus a checksum error gets one reset and one more try.
        ; The branch after BSET has the opposite condition. At the first error with bit 6 the code
        ; does a reset. At each one after that, it tries again without a limit.
        ; The loop does not end in 2 conditions:
        ; 1. The HD20 sends a status with the bits 0 and 6 each time.
        ; 2. A read or write before this command got no reply, and the HD20 does not reply to this
        ; command, but it answers the reset. The timeout at $036B9E does not write lastStatus. Thus
        ; it keeps the code noResp ($40) of the read or write.
        ; The HD20 driver of 1986 has the same code and the same error codes. It is in the file Hard
        ; Disk 20 of System 3.2. In the driver of 1985, the loop does not end if each try has a
        ; checksum error.
DCDFormatDisk.error:
        CMPI.B    #comErr,lastStatus(A1)
        BEQ.S     DCDFormatDisk.reset
        BTST      #bChksum,lastStatus(A1)       ; bit 30 of the long is bit 6 of this byte
        BEQ.S     DCDFormatDisk.reset
        BSET      #retryonce,dcdFlags(A1)
        BNE.S     DCDFormatDisk.try             ; taken if the bit was already 1. The correct instruction is BEQ
DCDFormatDisk.reset:
        BSET      #resetonce,dcdFlags(A1)
        BNE.S     DCDFormatDisk.giveUp          ; we did a reset before: give up
        BSR.W     DCDReset
        BNE.S     DCDFormatDisk.giveUp          ; the controller does not answer
        BRA.S     DCDFormatDisk.try
DCDFormatDisk.answer:
        BSR.W     DCDWaitReply                  ; wait for the handshake of the disk
        BMI.S     DCDFormatDisk.error           ; timeout
        BSR.W     DCDGetReply                   ; read the answer
        TST.W     D0
        BNE.S     DCDFormatDisk.error           ; an error in the transfer, or in the disk
        MOVEQ     #0,D0
        BRA.S     DCDFormatDisk.done
DCDFormatDisk.giveUp:
        MOVEQ     #controlErr,D0
DCDFormatDisk.done:
        ANDI.B    #$3F,dcdCmd(A1)
        CMPI.B    #dcStatus,dcdCmd(A1)
        BNE.W     DCDDone
        MOVEA.L   stsRtnAddr(A1),A0             ; the code that asked for the status
        TST.W     D0                            ; the condition codes for that code
        JMP       (A0)
xjtRdAddr:
        ; The jumps to the second part of the driver at $03D000. A name with x is a jump to the
        ; other part, and a name with e is an entry that the other part uses. The 2 tables have
        ; addresses that do not change, thus a change in one part does not change the other.
        JMP       ejtRdAddr.L
xjtRdData:
        JMP       ejtRdData.L
xjtSetUpPoll:
        JMP       ejtSetUpPoll.L
xctlPhysIcon:
        JMP       ectlPhysIcon.L
xctlLogIcon:
        JMP       ectlLogIcon.L
xctlDrvInfo:
        JMP       ectlDrvInfo.L
xCtlFormat:
        JMP       eCtlFormat.L
xCtlVerify:
        JMP       eCtlVerify.L
xRdAddrSetup:
        JMP       eRdAddrSetup.L
xRdData:
        JMP       eRdData.L
xtoEmptyPD:
        JMP       etoEmptyPD.L
xSetUpPoll:
        JMP       eSetUpPoll.L
xInitIcon:
        JMP       eInitIcon.L
        ; These 3 entries are new in the Classic. They go through Screen.s to
        ; XOPatches.s, and not to the second part.
xCkIntf:
        JMP       eCkIntf.L
xPWMStore:
        JMP       ePWMStore.L
xDriveSel:
        JMP       eDriveSel.L
        ; The initials of Steve Christensen, Gary Davidian, Larry Kenyon, and a person JSP, who is
        ; not known.
        DC.B      'SWC GGD LAK JSP '
        DC.W      0                             ; zeros up to the table of entries, which starts at the same address in the SE FDHD
eAdrDisk:
        ; The entries for the second part. Screen.s uses 5 of them too.
        BRA.W     AdrDisk
eGetDrv1:
        BRA.W     GetDrv1
emRdAddr:
        BRA.W     mRdAddr
eDskRtn:
        BRA.W     DskRtn
emRdData:
        BRA.W     mRdData
eSetChipMode:
        BRA.W     SetChipMode
eDiskSelect:
        BRA.W     DiskSelect
eAdrAndSense:
        BRA.W     AdrAndSense
emFmtTrack:
        BRA.W     mFmtTrack
eDskRWOff:
        BRA.W     DskRWOff
emVerTrack:
        BRA.W     mVerTrack
eEmptyPD:
        BRA.W     EmptyPD
eSonySeek:
        BRA.W     Seek_Sony
eRWPowerUp:
        BRA.W     RWPowerUp
eDiskDone:
        BRA.W     DiskDone
eGetFreq1:
        BRA.W     GetFreq1
        ; This entry is new in the Classic. Only Screen.s uses it.
eInvalTrkCache:
        BRA.W     InvalTrkCache
        DC.L      0,0,0                         ; zeros up to the next resource
