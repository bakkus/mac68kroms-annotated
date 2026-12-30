; _DRVR_4_.Sony.s
; DRVR 4: the disk driver .Sony, for floppy disks and the HD20 (Drivers/Sony)
; $034678-$036C88
;
; This driver reads, writes, formats and ejects floppy disks of 400K and 800K bytes, through the IWM
; chip. It also operates the HD20, a hard disk on the floppy port, which Apple calls a DCD. At the
; start, InitIOMgr opens the driver. The Device Manager in IOCORE.s gives it the requests. The SE
; FDHD has its own version of this file.
;
; CALLS. All calls but open and close end in DiskDone, which goes to IODone.
;
;     open       DiskOpen makes the variables, starts the VBL task, and looks for the drives
;     prime      _Read and _Write. Bit 6 of ioPosMode: compare a floppy disk with the buffer
;     control    1  KillIO           7  eject                  21  the icon of the drive
;                5  verify a disk    8  set the tag buffer     22  the icon of the disk
;                6  format a disk    9  set the track cache    23  the type of the drive
;     status     8  the first 22 bytes of the variables of a drive
;     close      gives closErr
;
; DRIVES. Drives 1 and 2 are the internal drives, and drive 3 is the external floppy drive. Drives 4
; and 5 are for the HD20. The reference number is -5 for a floppy drive and -2 for an HD20. If there
; is no drive 2, the external drive gets the number 2. Thus GetDrv1 changes each drive number with
; the table driveXlat.
;
; An 800K drive controls its speed and has a /READY signal (newIntf is $FF). For a 400K drive, the
; driver sets the speed through the low bytes of the sound buffer (SetASpeed). It also measures the
; speed (GetFreq1) and keeps a table of speed codes.
;
; VARIABLES. SonyVars, in low memory, points to a block of $344 bytes. Most routines have it in A1,
; and D1 has the offset of the variables of the current drive in it.
;
;     0      the address of the DCE              $112   the registers during a wait
;     4      the VBL task                        $14C   the address of the track cache
;     $12    the number of the current drive     $15A   the task of the Time Manager
;     $19    active: the driver has a request    $16C   driveXlat
;     $22    sectMap, see below                  $178   drives 4 and 5, 28 bytes for each
;     $4A    drives 1 to 3, 66 bytes for each    $1D0   the commands and replies of the HD20
;
; The variables of a drive start with these fields:
;
;     0      the track of the head, or a negative number if it is not known
;     2      $FF = the disk is write-protected
;     3      diskInPlace: 0 = no disk, 1 = a new disk, 2 = the driver used it, 8 = a fixed disk,
;            negative = the drive ejected a disk a short time before
;     4      installed: $FF = there is no such drive
;     5      $FF = the drive has 2 heads
;     6      the element of the drive queue
;     $12    floppy drive: $FF = the disk has 2 sides. HD20: the number of blocks, low word first
;
; THE DISK. A disk has 80 tracks on 1 side (400K) or 2 sides (800K). The first 16 tracks have 12
; sectors on each side, and each next group of 16 has one less. A sector has an address mark (D5 AA
; 96) with its track, side and number. Then comes a data mark (D5 AA AD) with 12 bytes of file tags
; and 512 bytes of data. On the disk, 3 bytes become 4, each with 6 bits of data. The table Nibl
; changes the 6 bits to a disk byte, and DNib does the opposite.
;
; HOW A READ OR WRITE WORKS.
;
;     1. jtDiskPrime selects the drive and makes sure that it has a disk. For a new disk,
;        PrepNewDisk moves the head to track 0 and reads the write protection.
;     2. GetTrack finds the track and the side of the next block. In sectMap it sets one bit for
;        each sector that the request uses there.
;     3. jtReSeek moves the head.
;     4. OnTrack reads the next address mark that comes. If sectMap has this sector, RdData or
;        SonyWrData moves the data, and the bit becomes 0. Thus the order is that of the disk.
;     5. When sectMap is 0, the driver does step 2 again for the next track. After the last one, the
;        motor stays on until the 5th call of the VBL task, for the next request.
;
; WAITS. For a long wait, the driver calls WakeUp. This routine keeps D3-D7, A3-A6 and its return
; address, starts a Time Manager task, and returns to the caller of its caller. Then the processor
; is free. When the time ends, GoWakeIt continues the driver after the call, in the timer interrupt.
; Thus a routine that waits keeps its return address in a register, and not on the stack. The format
; or verify of a floppy disk waits in a loop (SyncCall), and returns only at its end.
;
; INTERRUPTS. The bytes of a sector come each 16 microseconds. Thus the interrupts are off while the
; driver looks for an address mark and moves the data. During this time it also reads the modem
; port, and puts these bytes on the stack. EmptyPD gives them to the serial driver, through
; PollProc. Thus these routines keep their return address in DskRtnAdr.
;
; ERRORS. After a bad address mark or bad data, a read tries again with the next sector. At the 9th
; error on a track, DoRecal moves the head to track 0, and the driver starts this track again. After
; 9 more errors, the request ends. A write goes to DoRecal at the first error, and ends at the
; second one. A failed seek, an incorrect track and 65 sectors without use also go to DoRecal.
;
; THE TRACK CACHE. It has the sectors of one track. The start code sets it on with control call 9.
; On the last track of a synchronous read, sectors go by that the request does not use. OnTrack
; reads them into the cache, until the request is complete. A read of these sectors then does not
; use the disk.
;
; FORMAT. CtlFormat makes 2 sides if the drive has 2 heads and csParam is not 1. FormatTrack writes
; one side without a stop, and then measures the space between the last sector and the first one. If
; it is too small, the routine writes the side again with less space between the sectors.
;
; THE VBL TASK. DiskVBLTask operates 2 times in a second, but not while active is set. It stops the
; motor. When no motor waits for its stop, the task looks for a new disk in each drive. It tells the
; programs with a disk event.
;
; THE HD20. The code from DCDPrime to the end is for this disk. The driver sends a command and gets
; a reply, in packets where 7 bytes become 8. One command moves a maximum of 255 blocks, with one
; reply for each block. The lines ph0 to ph2 give the state of the driver, and the HD20 answers on
; one line. The interrupts are off during a packet. But if the SCC has an interrupt, the driver
; stops the transfer after a group of bytes and lets the interrupt occur. The first read or write
; also gets the status of the disk, with its size and its icon. Each read or write command has a
; maximum of 4 tries. For a format or a verify, the driver sends one command, and the HD20 does
; the work.
;
; VECTORS. DiskOpen writes the addresses of 17 routines and of the table Nibl into low memory. The
; driver calls most of these routines through the vectors, for example jtRdData through jRdData. A
; patch or a copy protection program can put its routine there. If jRdData has a different routine,
; OnTrack does not fill the cache.
;
; WHERE TO START. Read DiskOpen, jtDiskPrime, GetTrack, OnTrack and jtWakeUp first. Then read
; jtRdAddr and jtRdData for the bytes on the disk, and FormatTrack. For the HD20, start with
; DCDReadWrite, jtSendCmd and DCDGetReply.
;
; FAULTS. These routines have faults: DiskOpen, ctlKillIO, ctlPhysIcon, ctlTrkCache, CkDrvNum,
; AdrDtaErr, jtWakeUp, SetIWMMode, jtDiskSel, Wait15Pulses, SpdSeek, CtlFormat, CtlVerify,
; Check4Disk, FormatTrack, PrepNewDisk and SyncCall. In the code for the HD20, DCDGotStatus,
; DCDReadWrite, jtSendCmd, DCDGetReply and DCDFormatDisk have faults.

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
        ; vector. These 15 are for $0222-$025A.
        DC.W      jtFigTrkSpd-InitDskTbl        ; jFigTrkSpd: measure the speed of the disk
        DC.W      jtDiskPrime-InitDskTbl        ; jDiskPrime: start a read or write
        DC.W      jtRdAddr-InitDskTbl           ; jRdAddr: read the address of a sector
        DC.W      jtRdData-InitDskTbl           ; jRdData: read the data of a sector
        DC.W      jtWrData-InitDskTbl           ; jWrData: write the data of a sector
        DC.W      jtSeek-InitDskTbl             ; jSeek: move the head to a track
        DC.W      jtSetUpPoll-InitDskTbl        ; jSetUpPoll: prepare to poll the serial port
        DC.W      jtRecal-InitDskTbl            ; jRecal: move the head to track 0
        DC.W      jtControl-InitDskTbl          ; jControl: control calls
        DC.W      jtWakeUp-InitDskTbl           ; jWakeUp: wait without use of the processor
        DC.W      jtReSeek-InitDskTbl           ; jReSeek: read or write on one track
        DC.W      jtMakeSpdTbl-InitDskTbl       ; jMakeSpdTbl: make the speed table of a drive
        DC.W      AdrDisk-InitDskTbl            ; jAdrDisk: select a signal of the drive
        DC.W      SetSpeed-InitDskTbl           ; jSetSpeed: set the speed for a track
        DC.W      Nibl-InitDskTbl               ; the table that changes 6 bits to a disk byte
        ; These 3 are for $0B40-$0B48.
        DC.W      jtDiskSel-InitDskTbl          ; jDiskSel: select a drive
        DC.W      jtSendCmd-InitDskTbl          ; jSendCmd: send a command to a DCD
        DC.W      jtDCDReset-InitDskTbl         ; jDCDReset: reset a DCD
InitParams:
        ; The initial values for SonyVars, from readErrInit to ejectWait. Byte 2 of each
        ; pair is the counter. The unit of most times is 100 microseconds.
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
; DispSetUp                                                                                 $0346E0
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
; DiskOpen                                                                                  $0346EE
;
; The open routine of .Sony. It makes the variables of the driver (SonyVars), writes the RAM vectors
; and starts the VBL task. Then it puts each drive that it finds into the drive queue.
;
; The SE can have 5 drives on its floppy port: 1 and 2 are internal, 3 is an external floppy drive.
; Drives 4 and 5 are DCDs, hard disks of the HD 20 type. They come before the external floppy drive
; in the cable, and each can connect the next one (the passThru function).
;
; The routine does not examine if the memory for SonyVars is available. Without it, A0 is 0, and the
; variables go to address 0 and up. $2A is a part of the A-line vector there. Thus the next trap
; goes to an incorrect address.
;
; In:    A1.L  the device control entry (DCE) of .Sony
; Out:   D0.L  0
; Uses:  D0-D3, D5, A0-A2
; Name:  Apple, Sony.a:253
; Apple: Drivers/Sony/Sony.a:253-429 (later: also for the SWIM, but without DCDs)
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
        MOVE.B    #1,dCtlQueue+1(A1)            ; the version of the driver: 1
        ST        active(A0)                    ; the VBL task must not operate at this time
        ; Start the table of drive numbers with 0, 1, 2, 3, 4, 5: no changes.
        LEA       driveXlat(A0),A2
        MOVEQ     #0,D0
DiskOpen.xlat:
        MOVE.W    D0,(A2)+
        ADDQ.W    #1,D0
        CMPI.W    #lastDrvNum,D0
        BLE.S     DiskOpen.xlat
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
        ; See if passThru operates. Select drive 6. There is no such drive. If the test finds a DCD
        ; there, a DCD does not connect the next drive, and the chain has no end.
        MOVEA.L   SonyVars,A1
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
        BMI.S     ChkNextDrive                  ; no passThru: there is only one DCD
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
; ChkNewIntf                                                                                $0347CE
;
; A part of DiskOpen: examines if the floppy drive has the new interface (the 800K drive). Such a
; drive controls its speed, and its /READY signal shows when it can operate.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Out:   D3.W  the reference number for the drive queue
; Uses:  D0-D3, D5, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
ChkNewIntf:
        MOVEQ     #newIntfAdr,D0
        BSR.W     AdrAndSense
        SMI       newIntf(A1,D1.W)              ; $FF: the new interface
        MOVEQ     #dskRfN,D3

;---------------------------------------------------------------------------------------------------
; AddSonyDrive                                                                              $0347DA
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
        LSL.W     #1,D5                         ; offsets of words
        LSL.W     #1,D2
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
        DC.W      iconCC,ctlPhysIcon-CtlTbl,DCDGetIcon-CtlTbl
        DC.W      iconLogCC,ctlLogIcon-CtlTbl,DCDGetIcon-CtlTbl
        DC.W      infoCC,ctlDrvInfo-CtlTbl,ctlDrvInfo-CtlTbl
        DC.W      0                             ; the end

;---------------------------------------------------------------------------------------------------
; DiskControl                                                                               $034876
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
; jtControl                                                                                 $03487C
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
        BNE.W     jtControl.find                ; a bad drive number: D0 = the error
        TST.B     installed(A1,D1.W)
        BPL.S     jtControl.find                ; D0 = 0
        MOVEQ     #noDriveErr,D0
jtControl.find:
        LEA       CtlTbl(PC),A3                 ; A3 goes through the table
        MOVEA.L   A3,A4                         ; A4 = the base for the offsets
jtControl.next:
        MOVE.W    (A3),D2
        BEQ.S     jtControl.unknown             ; the end: not a known call
        CMP.W     csCode(A0),D2
        BNE.S     jtControl.skip
        ADDQ.W    #2,A3                         ; to the offset for a floppy drive
        CMPI.W    #firstDCDNum,drive(A1)
        BLT.S     jtControl.jump
        ADDQ.W    #2,A3                         ; to the offset for a DCD
jtControl.jump:
        ADDA.W    (A3),A4
        TST.W     D0                            ; the flags for the routine
CtlJump:
        JMP       (A4)
jtControl.skip:
        ADDQ.W    #6,A3
        BRA.S     jtControl.next
jtControl.unknown:
        MOVEQ     #controlErr,D0
        BRA.W     DiskDone
ctlKillIO:
        ; KillIO: the driver cannot stop a request. There is a fault here. DiskDone goes to IODone,
        ; and IODone completes the first request of the queue with -1 and starts the next one. But
        ; the timer continues the work of the first request. If the queue is then empty, OnTrack adds
        ; 512 to the long at $28, the vector of the A-line traps. With a second request, the counts
        ; of that request can become incorrect. The vector changes
        ; one time for each sector that the driver reads or writes after that.
        ; The .Sony drivers of 1985 and 1986 return with an RTS here,
        ; as the other drivers of this ROM do. The 1994 version has the same fault (Sony.a:553).
        MOVEQ     #-1,D0
        BRA.W     DiskDone
ctlSonyFmt:
        ; Format a floppy disk, or examine its data.
        BNE.W     DiskDone                      ; no drive
        BRA.W     CtlFormat
ctlSonyVer:
        BNE.W     DiskDone                      ; no drive
        BRA.W     CtlVerify
ctlTagBuf:
        ; Set the tag buffer. Each sector has 12 bytes of tags. With an address here, the driver
        ; moves them to and from this buffer. With 0, it uses the low-memory variables at BufTgFNum.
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
        BSR.W     TCdispose
        BRA.S     jtControl.ctlTCEnb
jtControl.ctlTCInst:
        TST.L     tcBuffer(A1)
        BNE.S     jtControl.ctlTCEnb            ; there is one
        ; Only for a machine with sufficient memory. The word at MemTop is the high word of the
        ; address. Thus the limit is $30000: a 128K machine gets no cache.
        CMPI.W    #2,MemTop
        BLE.S     jtControl.ctlTCEnb            ; not sufficient memory
        MOVE.L    #tcEntry*maxGCRSectors,D0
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
; TCdispose                                                                                 $034922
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
        ; The head stays on its track. A patch of System 6.0.4 first moves it to track 40.
        ; Most of the 800K drives that came back for repair had damage to the head. There is less
        ; damage if the head moves to the inner tracks (SonyPatches.a:6-8).
        BNE.W     DiskDone                      ; no drive
        BSR.W     InvalTrkCache                 ; if the cache has data of this disk, remove it
        MOVEQ     #0,D0                         ; stop the motor without a delay
        BSR.W     PowerDown
        BSR.W     DiskSelect                    ; but keep the drive selected
        MOVE.W    #2000,D0                      ; wait 200 ms
        BSR.W     WakeUp
        MOVEQ     #ejectHAdr,D0
        BSR.W     AdrDisk
        TST.B     ph3H(A0)                      ; LSTRB on: the eject starts
        TST.B     newIntf(A1,D1.W)
        BMI.S     TCdispose.newDrive            ; the 800K drive
        MOVE.W    ejectTime(A1),D0              ; a 400K drive: keep LSTRB on for 750 ms
        BSR.W     WakeUp
        TST.B     ph3L(A0)
        BRA.S     TCdispose.CtlEjtOK
        ; A pulse is sufficient for the 800K drive. But it must stay selected until the disk is out.
        ; Examine this each 100 ms, 16 times at most.
TCdispose.newDrive:
        TST.B     ph3L(A0)
        MOVEQ     #$F,D3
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

;---------------------------------------------------------------------------------------------------
; DiskStatus                                                                                $0349BE
;
; The status routine of .Sony. It knows only call 8: it gives a copy of the first 22 bytes of the
; variables of the drive. These are the track, the flags for write protection, disk and sides, and
; the drive queue element. Then come, for a floppy drive, 2 flags and the error count. For an HD20,
; the last 4 bytes are the number of blocks.
;
; In:    A0.L  the parameter block
; Out:   none. The call ends in DiskDone, with nsDrvErr for a bad drive
;              number, or statusErr for other calls
; Uses:  D0, D1, A0, A1, and what the driver and the completion routine change
; Name:  Apple, Sony.a:768
; Apple: Drivers/Sony/Sony.a:768-797 (later, with more calls)
;---------------------------------------------------------------------------------------------------
DiskStatus:
        MOVEQ     #statusErr,D0
        CMPI.W    #drvStsCode,csCode(A0)
        BNE.W     DiskDone
        BSR.S     CkDrvNum
        BNE.W     DiskDone                      ; a bad drive number
        LEA       csParam(A0),A0
        MOVEQ     #$B,D0                        ; 11 words
        ADDA.W    D1,A1
DiskStatus.copy:
        MOVE.W    (A1)+,(A0)+
        SUBQ.W    #1,D0
        BGT.S     DiskStatus.copy
        BRA.W     DiskDone                      ; D0 = 0

;---------------------------------------------------------------------------------------------------
; CkDrvNum                                                                                  $0349E2
;
; Gets the drive number from a parameter block, makes this drive the current drive, and finds its
; variables. It also marks the driver as active. The VBL task then does not touch the hardware.
;
; There is a fault in this routine. It compares the number with its limit as a signed number, thus
; it accepts a negative drive number. GetDrv1 then reads its offsets from a location before the
; tables. The 1994 version of the driver corrects this (Sony.a:902).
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
        BGT.S     CkDrvNum.bad
        MOVE.W    drive(A1),lastDrive(A1)       ; the drive that the driver or its VBL task used last
        MOVE.W    D0,drive(A1)
        BSR.W     GetDrv1
        MOVEQ     #0,D0
        RTS
CkDrvNum.bad:
        MOVEQ     #nsDrvErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DiskPrime                                                                                 $034A0C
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
; jtDiskPrime                                                                               $034A12
;
; Starts a read or a write. This part examines the drive and sees if a disk is in it.
;
; The parts of a request follow each other: jtDiskPrime, PrepNewDisk (only for a new disk),
; CkWrProt, GetTrack (what is necessary from one track), jtReSeek (move the head), OnTrack (read or
; write the sectors). Then GetTrack starts again for the next track.
;
; The driver does not use the processor during a long wait. It starts a timer and returns to the
; Device Manager. The timer interrupt then continues the request. See jtWakeUp.
;
; In:    A0.L  the parameter block
; Out:   none. The request ends in DiskDone
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyRWT.a:156
; Apple: Drivers/Sony/SonyRWT.a:156-207 (later: also for the SWIM, but without DCDs)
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
        BMI.S     DiskErr                       ; no drive has this number
        BSR.W     DiskSelect
        CMPI.W    #firstDCDNum,drive(A1)
        BGE.W     DCDPrime                      ; a hard disk on the floppy port: a different routine
        ; The user can remove a disk by hand. Thus examine the signal of the drive.
        MOVEQ     #dipAdr,D0
        BSR.W     AdrAndSense
        BPL.S     jtDiskPrime.hasDisk           ; 0: there is a disk
        CLR.B     diskInPlace(A1,D1.W)
        TST.B     mtrOff(A0)                    ; release the drive. If not, it makes a noise (SonyRWT.a:202)
        MOVEQ     #offLinErr,D0
        BRA.S     DiskErr
jtDiskPrime.hasDisk:
        CMPI.B    #2,diskInPlace(A1,D1.W)
        BEQ.S     CkWrProt                      ; not a new disk

;---------------------------------------------------------------------------------------------------
; PrepNewDisk                                                                               $034A60
;
; A part of jtDiskPrime, for the first access to a new disk. It starts the motor, moves the head to
; track 0, measures the speed of a 400K drive and reads the write protection. After that come the
; parts for all requests.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  ours, @10 in SonyRWT.a:215
; Apple: Drivers/Sony/SonyRWT.a:217-530
;---------------------------------------------------------------------------------------------------
PrepNewDisk:
        BSR.W     FastPower                     ; motor on. Only a 400K drive does not wait here: MakeSpdTbl waits
        BSR.W     Recal                         ; the head to track 0
        BMI.S     PrepNewDisk.DskImmOff
        BSR.W     MakeSpdTbl                    ; the speed table, or 0.8 s of delay for an 800K drive
        BNE.S     PrepNewDisk.DskImmOff
        MOVEQ     #wrProtAdr,D0
        BSR.W     AdrAndSense
        SPL       writeProt(A1,D1.W)            ; $FF: the disk is write-protected
        MOVE.B    #2,diskInPlace(A1,D1.W)       ; the disk is ready
        CLR.B     twoSideFmt(A1,D1.W)           ; OnTrack finds the correct value at the first sector that a request uses
        ; There is a fault here. For a new disk, the driver assumes 1 side until a request uses the
        ; first sector. This first request can start at block 12 or higher, on a GCR disk with
        ; 2 sides. Then it uses an incorrect block and gives no error: block 24 for block 12. A
        ; block from 800 gives paramErr.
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
PrepNewDisk.DskParmErr:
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
        BGE.S     PrepNewDisk.gtResume          ; the block is on that side
        SUB.W     D3,D2                         ; the other side
        MOVEQ     #0,D6                         ; side 0
PrepNewDisk.gtResume:
        TST.B     D6                            ; which side?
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
        BEQ.S     PrepNewDisk.DskParmErr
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
        BEQ.S     PrepNewDisk.rc_Cont           ; none
        MOVEQ     #2,D7
        ASL.L     #8,D7                         ; D7 = 512
        MOVE.W    D4,D0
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
; TCRdEnbChk                                                                                $034C40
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
; CacheValid                                                                                $034C5A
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
; ReSeek                                                                                    $034C7A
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
; jtReSeek                                                                                  $034C80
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
        BSR.W     RdAddrSetup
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
        LEA       jtRdData(PC),A0
        CMPA.L    jRdData,A0
        SNE       tcRdEnable(A1)
        BNE.W     WrgSectAdr
        MOVE.W    D2,D1
        MULU.W    #tcEntry,D2
        MOVEA.L   tcBuffer(A1),A0
        ADDA.L    D2,A0
        ADDA.W    #tcEntry-512,A0               ; the data comes after the tags
        BSR.W     RdData                        ; read the data
        MOVEA.L   SonyVars,A1
        SPL       tcRdEnable(A1)                ; after an error, no more cache for this track
        BMI.S     jtReSeek.polled               ; ignore the error: copy protection can make a bad sector (SonyRWT.a:679)
        ADDQ.W    #1,tcNumCached(A1)
        MOVE.W    curSector(A1),D2
        MOVEA.L   tcBuffer(A1),A0
        MOVE.W    D2,D1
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
        BSR.W     RdData                        ; the tags go to BufTgFNum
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
        ; ms. After a different write, or if AppleTalk did not receive all its data, wait for one
        ; sector.
        BSET      #7,IntFlag
        BEQ.S     jtReSeek.waitSect             ; AppleTalk did not receive all its data
        BSR.S     CheckRead
        BEQ.S     jtReSeek.noDelay              ; a read
        TST.L     D4                            ; are there more sectors on this track?
        BNE.S     jtReSeek.waitSect
        BSR.W     EmptyPD
        MOVEQ     #7,D0                         ; 700 microseconds, but WakeSetUp makes this 1 ms
        BSR.W     WakeUp
        BRA.S     jtReSeek.next
jtReSeek.waitSect:
        MOVE.W    sectTime(A1),D0
        BSR.W     WakeSetUp                     ; start the timer first
        BSR.W     EmptyPD
        BSR.W     WakeGo
        BRA.S     jtReSeek.next
jtReSeek.noDelay:
        BSR.W     EmptyPD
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
; CheckRead                                                                                 $034EA2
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
; EmptyPD                                                                                   $034EAA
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
        ; This sector is not necessary. Wait until most of it went by the head. The other programs
        ; get this time.
        MOVEA.L   SonyVars,A1
        MOVE.W    sectTime(A1),D0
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
        BSR.W     MakeSpdTbl                    ; a 400K drive: make the speed table again. An 800K drive: wait 0.8 s
        BPL.W     ReSeek
GiveUpRW:
        BRA.W     ToDskRWOff
        ; The offsets of the variables of each drive in SonyVars, for the physical drives 1 to 5.
DrvVarOS:
        DC.W      drive1                        ; lower internal drive
        DC.W      drive2                        ; upper internal drive
        DC.W      drive3                        ; external floppy drive
        DC.W      $178                          ; DCD 1
        DC.W      $194                          ; DCD 2
        ; Dead code: no routine in this ROM uses it. It is the same as GetDrive, but the drive number
        ; in SonyVars is that of the physical drive. Apple calls it GetRDrive (SonyUtil.a:200-204).
GetRDrive:
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2
        BSR.S     GetDrv2
        MOVE.W    DrvVarOS-2(PC,D1.W),D1
        RTS

;---------------------------------------------------------------------------------------------------
; GetDrive                                                                                  $034F56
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
; GetDrv1                                                                                   $034F5E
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
        ADD.W     D1,D1
        MOVE.W    DrvVarOS-2(PC,D1.W),D1        ; -2, because drive 0 is not in the table
        MOVEA.L   SonyVars,A1
        RTS

;---------------------------------------------------------------------------------------------------
; GetDrv2                                                                                   $034F74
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
        BLE.S     GetDrv2.GetDrv3
        MOVE.W    #lastDrvNum,D1
GetDrv2.GetDrv3:
        ADD.W     D1,D1
        RTS

;---------------------------------------------------------------------------------------------------
; AdrDisk                                                                                   $034F8A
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
; In:    D0.B  the address: bit 3 = CA1, bit 2 = CA0, bit 1 = SEL, bit 0 = CA2
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:244
; Apple: Drivers/Sony/SonyUtil.a:242-279
;---------------------------------------------------------------------------------------------------
AdrDisk:
        BSR.S     GetDrive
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
; AdrAndSense                                                                               $034FC4
;
; Selects a signal of the drive and reads it. It continues into Sense.
;
; In:    D0.B  address of the signal, see AdrDisk
; Out:   D0.B, N flag  bit 7 is the signal. Most signals are active when it is 0
;        A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:281
; Apple: Drivers/Sony/SonyUtil.a:281-293
;---------------------------------------------------------------------------------------------------
AdrAndSense:
        BSR.S     AdrDisk

;---------------------------------------------------------------------------------------------------
; Sense                                                                                     $034FC6
;
; Reads the signal that AdrDisk selected. The IWM gives it in bit 7 of its status register.
;
; In:    A0.L  the IWM
; Out:   D0.B, N flag  bit 7 is the signal
; Uses:  D0
; Name:  Apple, SonyUtil.a:282
; Apple: Drivers/Sony/SonyUtil.a:282-293
;---------------------------------------------------------------------------------------------------
Sense:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; no interrupt while the IWM is in status mode
        TST.B     q6H(A0)                       ; status mode
        MOVE.B    q7L(A0),D0
        TST.B     q6L(A0)                       ; back to read mode
        MOVE.W    (SP)+,SR
        TST.B     D0                            ; the flags for the caller
        RTS

;---------------------------------------------------------------------------------------------------
; AdrAndStrb                                                                                $034FDE
;
; Selects a command of the drive and sends it. It continues into Pulse.
;
; In:    D0.B  address of the command, see AdrDisk
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:295
; Apple: Drivers/Sony/SonyUtil.a:295-309
;---------------------------------------------------------------------------------------------------
AdrAndStrb:
        BSR.S     AdrDisk

;---------------------------------------------------------------------------------------------------
; Pulse                                                                                     $034FE0
;
; Sends the command that AdrDisk selected. The strobe line LSTRB (phase 3 of the IWM) goes to 1 and
; back to 0.
;
; In:    A0.L  the IWM
; Uses:  none
; Name:  Apple, SonyUtil.a:296
; Apple: Drivers/Sony/SonyUtil.a:296-309
;---------------------------------------------------------------------------------------------------
Pulse:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; no interrupt can make the pulse longer
        TST.B     ph3H(A0)
        NOP                                     ; the pulse must have a minimum length
        NOP
        TST.B     ph3L(A0)
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; CkDCDExist                                                                                $034FF6
;
; Examines if the selected drive is a DCD, a hard disk on the floppy port. It reads 3 signals. On a
; DCD, the addresses 13 and 9 read 1 and the address 5 reads 0. A floppy drive reads 0 at address
; 13. If there is no drive, all 3 read 1.
;
; Doc:   Apple, Directly Connected Disks Specification 1.2a (May 1985), section II, states 5 to 7
; In:    SonyVars: drive. The drive must be selected
; Out:   D0.B, N flag  N = 0: there is a DCD. N = 1: there is none
;        A0-A2, D1  see GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:28. Only a change note there has the name, not the code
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
; SetSpeed                                                                                  $035012
;
; Sets the disk speed for a track. Only a 400K drive uses the result. The Macintosh controls the
; speed of that drive with a signal of variable pulse width. The outer tracks have more sectors, and
; the disk turns slower there.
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
;        drives"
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
; SetASpeed                                                                                 $03506C
;
; Sets a speed code. The BBU chip reads one word from a buffer in RAM for each of the 370 lines of a
; picture. The high byte is for sound. The low byte goes into the counter that makes the speed
; pulse. The routine fills the low bytes of the buffers at PWMBuf1 and PWMBuf2. On the SE these 2
; pointers are equal: there is one buffer.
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
        MOVE.B    D6,(A0)
        MOVE.B    D6,(A2)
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
; Seek_Sony                                                                                 $0350DE
;
; Moves the head of the current drive to a track, and sets the speed for it. It continues in jtSeek
; through a RAM vector.
;
; In:    D6.W  the track. The routine clears bit 11, the side
; Out:   see jtSeek. D6 is the track without the side
; Uses:  D0-D2, D5-D7, A0-A2, A4-A6
; Name:  Apple, SonyUtil.a:328 (Seek)
; Apple: Drivers/Sony/SonyUtil.a:328-331. That version does not call SetSpeed here.
;---------------------------------------------------------------------------------------------------
Seek_Sony:
        BCLR      #$B,D6                        ; the side has no function here
        BSR.W     SetSpeed
        MOVE.L    jSeek,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtSeek                                                                                    $0350EC
;
; Moves the head one step at a time to a track. The variable track of the drive always has the
; current position. A negative value shows that the position is not known. After an error, the error
; code is there and has the same function.
;
; If the position is not known, the routine moves the head to track 0 and stops there. It does not
; continue to the track. If that is not the correct track, OnTrack sees this, and DoRecal
; tries again. CtlVerify does not compare the track: see the fault there.
;
; The routine waits through WakeUp, thus the first return can go to the caller of the caller. It
; keeps its return address in A6.
;
; In:    D6.W  the track
; Out:   D0.W, N flag  the track, or a negative error code
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, D5, D7, A0-A2, A4-A6
; Name:  Apple, SonyUtil.a:333
; Apple: Drivers/Sony/SonyUtil.a:333-389
;---------------------------------------------------------------------------------------------------
jtSeek:
        MOVEA.L   (SP)+,A6
        BSR.W     GetDrv1
        MOVE.W    track(A1,D1.W),D7             ; D7 = the current track
        BPL.S     jtSeek.known                  ; it is known
        BSR.W     Recal
        MOVE.W    D0,D7                         ; 0 or an error code
        BRA.S     jtSeek.SeekEnd
jtSeek.known:
        CMP.W     D6,D7
        BEQ.S     jtSeek.SeekEnd1               ; the head is there: wait only for the speed
jtSeek.nextStep:
        MOVEQ     #dirLAdr,D0                   ; in, to a higher track
        MOVEQ     #1,D1
        MOVE.W    D7,D2
        SUB.W     D6,D2
        BEQ.S     jtSeek.SeekEnd                ; the head is there
        BMI.S     jtSeek.step
        MOVEQ     #dirHAdr,D0                   ; out, to a lower track
        MOVEQ     #-1,D1
jtSeek.step:
        ADD.W     D1,D7                         ; D7 = the next track
        BSR.W     AdrAndStrb                    ; send the direction
        MOVE.W    D7,track(A1,D1.W)
        MOVEQ     #stepLAdr,D0
        BSR.W     AdrAndSense
        BMI.S     jtSeek.doStep                 ; 1: the drive is ready for a step
        MOVEQ     #cantStepErr,D7
        BRA.S     jtSeek.SeekEnd
jtSeek.doStep:
        BSR.W     Pulse                         ; one step
        BSR.S     Wait100
        BRA.S     jtSeek.nextStep
        ; The head moved. Wait until it is stable: 30 ms for a 400K drive, or until an 800K drive
        ; shows /READY.
jtSeek.SeekEnd:
        BSR.W     GetDrv1
        MOVE.W    D7,track(A1,D1.W)             ; or the error code
        MOVE.W    headSettle(A1),D0
        MOVEQ     #5,D2                         ; 500 microseconds before the first test of /READY, but WakeSetUp makes this 1 ms
        BSR.W     WaitReady
jtSeek.SeekEnd1:
        MOVE.W    wait(A1),D0                   ; the time for the change of speed
        MOVEQ     #0,D2                         ; test /READY immediately
        BSR.W     WaitReady
        MOVE.W    D7,D0                         ; also sets the N flag
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; Wait100                                                                                   $035152
;
; Waits after a step of the head. A 400K drive gets 12 ms. An 800K drive shows the end of the step
; with its step signal, and the routine reads this signal up to 81 times.
;
; In:    A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D0-D2, D5, A0-A2
; Name:  Apple, SonyUtil.a:391
; Apple: Drivers/Sony/SonyUtil.a:391-412 (later)
;---------------------------------------------------------------------------------------------------
Wait100:
        MOVE.W    seekTime(A1),D0
        BSR.S     CheckNew                      ; a 400K drive does not come back from here
        MOVEQ     #$50,D5
Wait100.poll:
        MOVEQ     #stepLAdr,D0
        BSR.W     AdrAndSense
        DBMI      D5,Wait100.poll               ; 1: the step is complete
        RTS

;---------------------------------------------------------------------------------------------------
; CheckNew                                                                                  $035166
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
        BPL.S     CheckNew.old
        RTS
CheckNew.old:
        ADDQ.W    #4,SP                         ; remove the return address
        TST.W     D0
        BEQ.S     CheckNew.noWait               ; no time to wait
        BRA.S     WakeUp
CheckNew.noWait:
        RTS

;---------------------------------------------------------------------------------------------------
; WaitReady                                                                                 $035178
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
; WakeUp                                                                                    $03519A
;
; Waits for a time, through the RAM vector jWakeUp. See jtWakeUp.
;
; In:    D0.W  the time, in units of 100 microseconds
;        A1.L  SonyVars
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:453
; Apple: Drivers/Sony/SonyUtil.a:453-455
;---------------------------------------------------------------------------------------------------
WakeUp:
        MOVE.L    jWakeUp,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtWakeUp                                                                                  $0351A0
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
; A patch of Apple for the SE turns the interrupts off before this routine (PatchSEROM.a:474-497). It
; prevents a second entry into the driver through _PrimeTime. Without the patch, a file server with
; an HD20 stops after some weeks. WakeRet turns the interrupts on before its RTS, thus the timer
; interrupt can occur before that RTS. _PrimeTime cannot call GoWakeIt: the time of
; the new task is always more than 0 there. The shortest wait is 1 ms, but this code is much
; shorter. Thus the timer interrupt can occur here only if a different interrupt routine uses the
; processor for the rest of the time.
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
; WakeGo                                                                                    $0351AE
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
; WakeSetUp                                                                                 $0351C0
;
; Starts the timer for a wait. It also subtracts the time from wait in SonyVars, because the motor
; continues to change its speed during this wait.
;
; The drivers of 1985 and 1986 use timer 2 of the VIA directly, with 78 counts for each unit. There,
; the waits of 500 and 700 microseconds have their correct length. The Time Manager of the SE makes
; them 1 ms.
;
; In:    D0.W  the time, in units of 100 microseconds. The minimum is 1 ms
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
        BSR.W     GetDrv1
        RTS

;---------------------------------------------------------------------------------------------------
; GoWakeIt                                                                                  $0351FA
;
; The timer calls this routine at the end of a wait. It continues the code after the call of WakeUp.
; That code returns here when it starts the next wait or when the request is complete.
;
; Uses:  none. It keeps all registers
; Name:  Apple, SonyUtil.a:490
; Apple: Drivers/Sony/SonyUtil.a:490-496
;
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
; Recal                                                                                     $035214
;
; Moves the head to track 0, through the RAM vector jRecal. See jtRecal.
;
; Uses:  D0-D2, D5, D7, A0-A2, A4, A5
; Name:  Apple, SonyUtil.a:512
; Apple: Drivers/Sony/SonyUtil.a:512-513
;---------------------------------------------------------------------------------------------------
Recal:
        MOVE.L    jRecal,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtRecal                                                                                   $03521A
;
; Moves the head out to track 0, where the drive gives a signal. This is necessary when the position
; of the head is not known.
;
; The routine also makes sure that the IWM has the correct mode. There is a fault in this step.
; After a change of the mode, SetIWMMode starts the motor, and for this it can wait. WakeUp then
; returns to its caller of the caller, which is this routine. D0 is 0, and the routine continues
; before the motor has its speed. It then starts the timer again for its first step. PrimeTime
; does not start the timer again for the active task. Thus the wait ends in this routine, after the
; first load of the timer (75 ms, or 83 ms for a 400K drive). The tests of /READY after it do not
; occur.
;
; The fault has no effect in the usual requests. The start code of the ROM sets the correct mode, and
; the callers of this routine start the motor first. Then SetIWMMode finds that the motor is on, and
; does not wait. The 1994 version does not start the motor in SetIWMMode (SonyUtil.a:573). The
; drivers of 1985 and 1986 do not have this fault. There, the code of SetIWMMode is a part of
; jtRecal, thus the wait returns to the correct address.
;
; In:    SonyVars: drive. The drive must be selected
; Out:   D0.W, N flag  0, cantStepErr, tk0BadErr or initIWMErr
;        A1.L  SonyVars
;        D1.W  offset of the variables of the drive
;        track of the drive has the same value as D0
; Uses:  D0-D2, D5, D7, A0-A2, A4, A5
; Name:  Apple, SonyUtil.a:515
; Apple: Drivers/Sony/SonyUtil.a:515-564
;---------------------------------------------------------------------------------------------------
jtRecal:
        MOVEA.L   (SP)+,A5                      ; the waits use the stack
        BSR.W     GetDrive
        BSR.W     InvalTrkCache
        BSR.S     SetIWMMode
        BNE.S     jtRecal.RecalExit             ; it does not operate
        MOVEQ     #$50,D7                       ; 80 tracks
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
        MOVEQ     #dirHAdr,D0                   ; direction: out
        BSR.W     AdrAndStrb
        MOVEQ     #stepLAdr,D0
        BSR.W     AdrAndSense
        BPL.S     jtRecal.RecalFail             ; 0: the drive does not step
        MOVEQ     #tk0BadErr,D0
        SUBQ.W    #1,D7
        BEQ.S     jtRecal.RecalExit             ; 80 tests and no track 0
        BSR.W     Pulse                         ; one step
        BRA.S     jtRecal.SlowLoop
jtRecal.ReCalled:
        MOVEQ     #0,D0
        BRA.S     jtRecal.RecalExit
jtRecal.RecalFail:
        MOVEQ     #cantStepErr,D0
jtRecal.RecalExit:
        MOVE.W    D0,track(A1,D1.W)             ; 0, or a negative code: the position is not known
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; SetIWMMode                                                                                $035268
;
; Sets the mode register of the IWM for the Sony drives, if it is not correct. InitIWM sets the same
; mode at the start, thus the mode is usually correct. The IWM accepts a new mode only while its
; drive enable is off. Thus the routine stops the drive, waits until the enable is off, writes the
; mode and reads it again. At the end it starts the drive. See the fault in jtRecal.
;
; In:    A0.L  the IWM
;        A1.L  SonyVars, for RWPowerUp after a change of the mode
; Out:   Z flag  1 = the mode is correct
;        D0.L  initIWMErr, if the mode is not correct
; Uses:  D0. If it changes the mode, also D1, D2, D5, A0-A2, A4
; Name:  Apple, SonyUtil.a:576
; Apple: Drivers/Sony/SonyUtil.a:566-609
;---------------------------------------------------------------------------------------------------
SetIWMMode:
        TST.B     q6H(A0)                       ; status mode
        MOVE.B    q7L(A0),D0
        TST.B     q6L(A0)                       ; back to read mode
        ANDI.B    #$1F,D0                       ; the mode is in the low 5 bits
        CMPI.B    #iwmMode,D0
        BEQ.S     SetIWMMode.exit               ; correct. The Z flag is 1
        MOVEQ     #2,D2
        SWAP      D2                            ; D2 = $20000 tries
SetIWMMode.try:
        MOVEQ     #initIWMErr,D0
        SUBQ.L    #1,D2
        BMI.S     SetIWMMode.exit
        TST.B     mtrOff(A0)                    ; stop the drive
        TST.B     q6H(A0)
        MOVE.B    q7L(A0),D0
        BTST      #5,D0                         ; is the enable on?
        BNE.S     SetIWMMode.try                ; yes: the IWM stays on for some time. Try again
        ANDI.B    #$1F,D0
        CMPI.B    #iwmMode,D0
        BEQ.S     SetIWMMode.correct
        MOVE.B    #iwmMode,q7H(A0)
        TST.B     q7L(A0)
        BRA.S     SetIWMMode.try                ; read the mode again
SetIWMMode.correct:
        TST.B     q6L(A0)
        BSR.S     RWPowerUp                     ; the mode change stopped the drive
        MOVEQ     #0,D0
SetIWMMode.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; PowerDown                                                                                 $0352BA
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
        TST.B     mtrOff(A0)                    ; and the enable line of the IWM
        RTS

;---------------------------------------------------------------------------------------------------
; InvalTrkCache                                                                             $0352D8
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
; FastPower                                                                                 $0352E8
;
; Starts the motor of the current drive without the usual wait. It continues in PowerUp. There, an
; 800K drive waits for its /READY signal.
;
; Uses:  D0-D2, D5, A0-A2, A4
; Name:  Apple, SonyUtil.a:669
; Apple: Drivers/Sony/SonyUtil.a:669-670
;---------------------------------------------------------------------------------------------------
FastPower:
        MOVEQ     #0,D0
        BRA.S     PowerUp

;---------------------------------------------------------------------------------------------------
; RWPowerUp                                                                                 $0352EC
;
; Selects the current drive and starts its motor. If the motor was off, the routine waits until the
; speed is correct. This is 400 ms for a 400K drive. An 800K drive gives the /READY signal. If the
; motor is on, there is no wait.
;
; In:    A1.L  SonyVars
; Out:   A0-A2, D1  see GetDrive
; Uses:  D0-D2, D5, A0-A2, A4
; Name:  Apple, SonyUtil.a:672
; Apple: Drivers/Sony/SonyUtil.a:672-710 (later)
;---------------------------------------------------------------------------------------------------
RWPowerUp:
        MOVE.W    pwrOnTime(A1),D0
PowerUp:
        MOVE.W    D0,D2                         ; D0 = the wait for a 400K drive
        BSR.S     DiskSelect
        MOVEQ     #mtrOnAdr,D0
        BSR.W     AdrAndSense
        BPL.S     RWPowerUp.isOn                ; 0: the motor is on
        BSR.W     Pulse                         ; the same address is the command to start it
        MOVE.W    D2,D0
        MOVE.W    #750,D2                       ; 75 ms before the first test of /READY
        BRA.W     WaitReady
RWPowerUp.isOn:
        RTS

;---------------------------------------------------------------------------------------------------
; DiskSelect                                                                                $03530C
;
; Selects the current drive: the IWM sets the enable line of that drive. It continues into DiskSel1.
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
; DiskSel1                                                                                  $035310
;
; Goes to jtDiskSel through a RAM vector. This entry is for callers that have the registers from
; GetDrive.
;
; In:    A0-A2, D1  as from GetDrive
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:732
; Apple: Drivers/Sony/SonyUtil.a:732-734
;---------------------------------------------------------------------------------------------------
DiskSel1:
        MOVE.L    jDiskSel,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtDiskSel                                                                                 $035316
;
; Selects a drive. If a different drive waits for its motor to stop, the routine stops it
; immediately.
;
; The SE has 2 internal drives on one enable line. A bit of the VIA selects one of them. All
; external drives are on the other enable line, as a chain: the DCDs first, then the floppy drive. A
; pulse on the strobe line LSTRB moves the selection to the next drive in the chain.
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
        BSR.S     PowerDown
jtDiskSel.select:
        CLR.W     timeOut(A1)
        CMPI.W    #drive2,D1
        BGT.S     jtDiskSel.external            ; an external drive
        ; An internal drive. Bit 4 of VIA port A is 1 for the lower drive (HardwareEqu.a:681). Thus
        ; drive 1 is the lower one. The icons agree: the arrow in SonyLowIcon points to the lower
        ; slot.
        ; There is a fault here. When the driver selects drive 2, it first selects drive 1 for a
        ; short time. A patch of Apple for the SE writes the bit only one time, to correct the
        ; performance of drive 2 (PatchSEROM.a:2233-2266). The patch also has a fault. If a
        ; different drive waits for its stop, the patch calls this routine, and not PowerDown. Then
        ; the short selection of drive 1 occurs again.
        BSET      #vDriveSel,vBufA(A2)
        CMPI.W    #drive1,D1
        BEQ.S     jtDiskSel.internal
        BCLR      #vDriveSel,vBufA(A2)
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
; MakeSpdTbl                                                                                $0353D8
;
; Makes the table of speed codes for the current drive. The work is in the routine at the RAM vector
; jMakeSpdTbl. On the SE that is jtMakeSpdTbl.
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
; jtMakeSpdTbl                                                                              $0353DE
;
; Finds which speed code makes the disk turn at which speed, and makes a table for the 5 speed
; classes of the tracks. Only the old 400K drive needs this. It gets its speed from the Macintosh,
; through the pulse width in the sound buffer. An 800K drive controls its own speed, and the routine
; only waits 0.8 seconds until the disk sits correctly (SonyUtil.a:814).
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
;        agree with it
;        trkSpeedTbl  5 entries of 8 bytes: speed code, change of the code for 2 percent of speed,
;        time of the last speed check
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
; SetGetFreq                                                                                $035452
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
; GetFreq1                                                                                  $035460
;
; Measures the speed of the disk. It adds 4 measurements. Each of them is the time of a quarter
; turn, in counts of the VIA timer (783,360 counts in a second). The result is 2^26 divided by 1/8
; of the sum. Thus a larger value is a faster disk, and the value * 0.0875 is the speed in turns per
; minute.
;
; In:    A3    return address
; Out:   D0.W  0, or a negative error code if the drive gives no speed pulses. The condition codes
;        agree with it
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
; FigTrkSpeed                                                                               $03547E
;
; Measures the time of a quarter turn of the disk. The work is in the routine at the RAM vector
; jFigTrkSpd. On the SE that is jtFigTrkSpd.
;
; In:    none. The disk must turn
; Out:   D0.L  the time in counts of the VIA timer, or a negative error code. The condition codes
;        agree with it
; Uses:  D0
; Name:  Apple, SonyUtil.a:833
; Apple: Drivers/Sony/SonyUtil.a:833-834
;---------------------------------------------------------------------------------------------------
FigTrkSpeed:
        MOVE.L    jFigTrkSpd,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtFigTrkSpd                                                                               $035484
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
        BSR.W     SetUpPoll                     ; prevents interrupts
        MOVEQ     #tachAdr,D0
        BSR.W     AdrDisk                       ; the sense line of the drive gives the pulses
        LEA       DBase,A0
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
; StrtTimer                                                                                 $0354D0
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
; GetNxtEdge                                                                                $03550A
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
; DskRtn                                                                                    $03553A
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
; DiskVBLTask                                                                               $035542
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
        TST.B     mtrOff(A0)                    ; A0 = IWM
DiskVBLTask.DiskVBLExit:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; Check4Disk                                                                                $03558A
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
; Apple: Drivers/Sony/SonyUtil.a:932-990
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
        MOVEQ     #0,D0
        SUBQ.L    #1,D0                         ; high word -1: eject
        MOVE.W    drive(A1),D0
        MOVEA.W   #diskInsertEvt,A0
        _PostEvent
        BRA.S     Check4Disk.CkExit
        ; There is no disk. Look for a new one.
Check4Disk.CkDIP:
        BSR.W     DiskSel1
        CMPI.W    #4,drive(A1)
        BLT.S     Check4Disk.floppy             ; a floppy disk drive
        TST.B     (A0)                          ; HD20: ph0 and ph2 low, the idle state
        TST.B     ph2L(A0)
        BSR.W     Sense
        BMI.S     Check4Disk.new                ; the handshake line is high: there is an HD20
        BRA.S     Check4Disk.CkExit
Check4Disk.floppy:
        MOVEQ     #dipAdr,D0
        BSR.W     AdrAndSense
        BMI.S     Check4Disk.CkExit             ; no disk
Check4Disk.new:
        BSR.S     CkEjSw                        ; floppy drive: removes an eject signal from before
        MOVEQ     #0,D0                         ; high word 0: new disk
        MOVE.W    drive(A1),D0
        MOVEA.W   #diskInsertEvt,A0
        _PostEvent
        BNE.S     Check4Disk.CkInval            ; the event queue does not take it: the next call tries again
        ADDQ.B    #1,diskInPlace(A1,D1.W)       ; 1 = there is a disk, but the driver did not read it
Check4Disk.CkInval:
        ST        0(A1,D1.W)                    ; the track of the head is not known
        MOVEA.L   IWM,A0                        ; A0 had the event number
Check4Disk.CkExit:
        RTS

;---------------------------------------------------------------------------------------------------
; CkEjSw                                                                                    $035608
;
; Reads the eject signal of the selected drive, and resets it in the drive if it is on.
;
; Check4Disk also calls this routine for a new HD20, which has no such signal. If the line /HSHK is
; high at that time, the routine sets the lines to the reset state of the HD20 (see DCDPrime). The
; specification of Apple (1.2a, page 2) tells that the HD20 then does the same as at power on. It is
; not known if this short time is sufficient. The driver of the SE FDHD does not do this.
;
; In:    the driver must select the drive before the call
; Out:   condition codes: N = 1 if the signal is on
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:995
; Apple: Drivers/Sony/SonyUtil.a:995-1007, without the test for a 400K drive
;---------------------------------------------------------------------------------------------------
CkEjSw:
        MOVEQ     #ejectLAdr,D0
        BSR.W     AdrAndSense
        BPL.S     CkEjSw.exit                   ; off
        MOVEQ     #rdDta1Adr,D0                 ; a pulse at this address resets the signal
        BSR.W     AdrAndStrb
        MOVEQ     #0,D0
        SUBQ.W    #1,D0                         ; N = 1
CkEjSw.exit:
        RTS
DrvTbl:
        ; The table for the 3 routines below: 5 entries of 3 words, one for each physical drive. The
        ; first 2 words are offsets from DrvTbl. On the SE with 2 internal drives, drive 1 is the
        ; lower one and drive 2 the upper one. In the last word, the low byte is the type of the
        ; drive: 3 = 800K drive, 7 = HD20. The bits of the high byte are: 8 = second drive of this
        ; type, 4 = fixed disk, 1 = external (SonyIcon.a:160-188).
        DC.W      DisketteIcon-DrvTbl,SonyLowIcon-DrvTbl,$0003 ; 1: icon of the disk, icon of the drive, type
        DC.W      DisketteIcon-DrvTbl,SonyHighIcon-DrvTbl,$0803 ; 2: the upper internal drive
        DC.W      DisketteIcon-DrvTbl,SonyExtIcon-DrvTbl,$0103 ; 3: the external drive
        DC.W      DisketteIcon-DrvTbl,DisketteIcon-DrvTbl,$0507 ; 4: the first HD20. Its icon comes from the HD20
        DC.W      DisketteIcon-DrvTbl,DisketteIcon-DrvTbl,$0D07 ; 5: the second HD20
ctlLogIcon:
        ; Control call 22: gives the address of the icon for the disk in the drive, in csParam. The
        ; control dispatcher jumps here with A0 = parameter block and A1 = SonyVars (ctlLogIcon in
        ; SonyIcon.a:228).
        BSR.S     getDrvTbl
        BNE.S     CkEjSw.ctlRet                 ; no such drive
        MOVE.W    (A3),D0                       ; D0.L = offset of the icon
        LEA       DrvTbl(PC),A3
        ADD.L     A3,D0
        BRA.S     CkEjSw.CtlParam
ctlPhysIcon:
        ; Control call 21: gives the address of the icon for the drive, in csParam (ctlPhysIcon in
        ; SonyIcon.a:244). This call and the calls 22 and 23 ignore the error for a bad drive
        ; number. They then use the drive number that was in SonyVars before.
        BSR.S     getDrvTbl
        BNE.S     CkEjSw.ctlRet                 ; no such drive
        MOVE.W    dvtPhysIcon(A3),D0            ; offset of the icon
        LEA       DrvTbl(PC),A3
        ADD.L     A3,D0
        BRA.S     CkEjSw.CtlParam
ctlDrvInfo:
        ; Control call 23: gives the type of the drive, in csParam (ctlDrvInfo in SonyIcon.a:263).
        ; See DrvTbl for the bits.
        BSR.S     getDrvTbl
        BNE.S     CkEjSw.ctlRet                 ; no such drive
        MOVE.W    dvtInfo(A3),D0                ; the high word of D0 is 0
        CMPI.W    #4,drive(A1)
        BGE.S     CkEjSw.CtlParam               ; HD20
        TST.B     newIntf(A1,D1.W)
        BMI.S     CkEjSw.CtlParam               ; an 800K drive, as in the table
        MOVE.B    #2,D0                         ; type 2 = 400K drive
        NOP                                     ; no effect
CkEjSw.CtlParam:
        MOVE.L    D0,csParam(A0)
        MOVEQ     #noErr,D0
CkEjSw.ctlRet:
        BRA.W     DiskDone

;---------------------------------------------------------------------------------------------------
; getDrvTbl                                                                                 $03567E
;
; Finds the entry of the current drive in DrvTbl. The driver can give a drive another number, thus
; the routine first gets the number of the physical drive from driveXlat.
;
; In:    SonyVars  drive = drive number
; Out:   D0.L  0, or statusErr if there is no such drive. The condition codes agree with it
;        A3    the entry
;        A1    SonyVars
; Uses:  D0, D1, A1, A3
; Name:  Apple, SonyIcon.a:293
;---------------------------------------------------------------------------------------------------
getDrvTbl:
        BSR.W     GetDrv1                       ; A1 = SonyVars, D1 = offset of the drive
        MOVE.W    drive(A1),D0
        BEQ.W     getDrvTbl.bad                 ; 0 is not a drive number
        CMPI.W    #5,D0
        BGT.S     getDrvTbl.bad
        TST.B     installed(A1,D1.W)
        BMI.S     getDrvTbl.bad                 ; $FF: no such drive
        LSL.W     #1,D0                         ; 2 bytes for each number
        LEA       driveXlat(A1),A3
        MOVE.W    0(A3,D0.W),D0                 ; number of the physical drive
        SUBQ.W    #1,D0                         ; from 0
        LSL.W     #1,D0                         ; n * 2
        MOVEA.W   D0,A3
        LSL.W     #1,D0                         ; n * 4
        ADD.W     A3,D0                         ; n * 6, the size of an entry
        LEA       DrvTbl(PC),A3
        ADDA.W    D0,A3
        MOVEQ     #0,D0
        RTS
getDrvTbl.bad:
        MOVEQ     #statusErr,D0
        RTS
        ; The icon of a 3.5-inch disk. An icon here has 32 rows of 32 bits, then a mask of the same
        ; size, then an empty string of 2 bytes.
DisketteIcon:
        DC.L      $7FFFFFF8                     ; .############################...
        DC.L      $81000104                     ; #......#...............#.....#..
        DC.L      $81007102                     ; #......#.........###...#......#.
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81007101                     ; #......#.........###...#.......#
        DC.L      $81000101                     ; #......#...............#.......#
        DC.L      $80FFFE01                     ; #.......###############........#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $87FFFFE1                     ; #....######################....#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $7FFFFFFE                     ; .##############################.
        ; The mask.
        DC.L      $7FFFFFF8                     ; .############################...
        DC.L      $FFFFFFFC                     ; ##############################..
        DC.L      $FFFFFFFE                     ; ###############################.
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $7FFFFFFE                     ; .##############################.
        DC.W      0                             ; an empty string
        ; The icon of the external drive, to the right of a Macintosh.
SonyExtIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $7FFF8000                     ; .################...............
        DC.L      $80004000                     ; #................#..............
        DC.L      $9FFE4000                     ; #..############..#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014040                     ; #.#............#.#.......#......
        DC.L      $A0014040                     ; #.#............#.#.......#......
        DC.L      $A0014040                     ; #.#............#.#.......#......
        DC.L      $9FFE4040                     ; #..############..#.......#......
        DC.L      $800041F0                     ; #................#.....#####....
        DC.L      $800040E0                     ; #................#......###.....
        DC.L      $80004040                     ; #................#.......#......
        DC.L      $80FE4000                     ; #.......#######..#..............
        DC.L      $80005FFF                     ; #................#.#############
        DC.L      $80005001                     ; #................#.#...........#
        DC.L      $80005001                     ; #................#.#...........#
        DC.L      $800053F9                     ; #................#.#..#######..#
        DC.L      $7FFF9001                     ; .################..#...........#
        DC.L      $40009001                     ; .#..............#..#...........#
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $7FFF8000                     ; .################...............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.W      0                             ; an empty string
        ; The icon of the lower internal drive of an SE.
SonyLowIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09555090                     ; ....#..#.#.#.#.#.#.#....#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09550090                     ; ....#..#.#.#.#.#........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09540090                     ; ....#..#.#.#.#..........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $0800FF10                     ; ....#...........########...#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08FCFF10                     ; ....#...######..########...#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $03FFFFC0                     ; ......####################......
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $03FFFFC0                     ; ......####################......
        DC.W      0                             ; an empty string
        ; The icon of the upper internal drive of an SE.
SonyHighIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09555090                     ; ....#..#.#.#.#.#.#.#....#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09550090                     ; ....#..#.#.#.#.#........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09540090                     ; ....#..#.#.#.#..........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08FCFF10                     ; ....#...######..########...#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $0800FF10                     ; ....#...........########...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $03FFFFC0                     ; ......####################......
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $03FFFFC0                     ; ......####################......
        DC.W      0                             ; an empty string
AdrMks:
        ; The bytes that start and end an address mark. jtRdAddr gets this address in A2.
        DC.B      $D5,$AA,$96,$DE,$AA,$FF       ; start: D5 AA 96. End: DE AA. No code reads the FF

;---------------------------------------------------------------------------------------------------
; SetUpPoll                                                                                 $035AC6
;
; Prepares the registers and the stack to collect serial data during disk access. The work is in the
; routine at the RAM vector jSetUpPoll. On the SE that is jtSetUpPoll.
;
; In:    D0.L  number of bytes on the stack that are not serial data, at the time of the call
; Out:   see jtSetUpPoll
; Uses:  A5, A6, SR
; Name:  Apple, SonyRead.a:139
; Apple: Drivers/Sony/SonyRead.a:139-140
;---------------------------------------------------------------------------------------------------
SetUpPoll:
        MOVE.L    jSetUpPoll,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtSetUpPoll                                                                               $035ACC
;
; Prepares the registers and the stack to collect serial data during disk access.
;
; The disk needs all the time of the processor, thus interrupts are off while a sector goes by. The
; SCC can keep only 3 received bytes. To lose no data of the modem port, the disk routines look at
; the SCC again and again. They put each received byte on the stack. When the sector is complete,
; EmptyPD gives the bytes to the routine in PollProc: PollDtaIn, if the serial driver is open.
;
; In:    D0.L  number of bytes on the stack that are not serial data
; Out:   A5         address of port A of the VIA. Bit 7 is 0 if the SCC has a byte
;        A6         address of the data register of SCC channel A
;        PollStack  the address where the serial data starts. The data grows down from there
;        SR         no interrupts
; Uses:  A5, A6, SR
; Name:  Apple, SonyRead.a:144
; Apple: Drivers/Sony/SonyRead.a:144-158, without the test of PollProc
;---------------------------------------------------------------------------------------------------
jtSetUpPoll:
        LEA       kSCCDataA,A6
        LEA       AVBufA,A5
        ORI.W     #hiIntMask,SR
        MOVE.L    SP,PollStack
        ADD.L     D0,PollStack
        RTS

;---------------------------------------------------------------------------------------------------
; RdAddrSetup                                                                               $035AE6
;
; Selects the side of the disk, prevents interrupts, and reads the next address mark. It continues
; into RdAddr.
;
; In:    A1  SonyVars; sideTrack = the side and the track
; Out:   see jtRdAddr
; Uses:  D0-D5, A0, A2-A6, DskRtnAdr
; Name:  Apple, SonyRead.a:160
; Apple: Drivers/Sony/SonyRead.a:160-167
;---------------------------------------------------------------------------------------------------
RdAddrSetup:
        MOVEQ     #8,D0                         ; 2 return addresses are on the stack. The two come off before the serial data
        BSR.S     SetUpPoll
        MOVEQ     #rdDtaAdr,D0                  ; the data of side 0
        BTST      #3,sideTrack(A1)              ; bit 11 of the word is the side
        BEQ.S     RdAddrSetup.select
        MOVEQ     #rdDta1Adr,D0                 ; the data of side 1
RdAddrSetup.select:
        BSR.W     AdrDisk

;---------------------------------------------------------------------------------------------------
; RdAddr                                                                                    $035AFA
;
; Reads the next address mark. The work is in the routine at the RAM vector jRdAddr. On the SE that
; is jtRdAddr.
;
; In:    A1, D1.W  SonyVars and the offset of the drive in it
;        A5, A6    as from jtSetUpPoll
; Out:   see jtRdAddr
; Uses:  D0-D5, A0, A2-A4, DskRtnAdr
; Name:  Apple, SonyRead.a:169
; Apple: Drivers/Sony/SonyRead.a:169-177
;---------------------------------------------------------------------------------------------------
RdAddr:
        LEA       AdrMks(PC),A2
        MOVE.L    jRdAddr,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtRdAddr                                                                                  $035B04
;
; Reads the next address mark that goes by under the head. Each sector starts with one. It tells
; where the head is:
;
;     D5 AA 96  track  sector  side  format  checksum  DE AA
;
; The disk cannot store all values of a byte, thus each of the 5 bytes in the middle contains only 6
; bits. The table DNib changes a disk byte into its 6 bits. The bytes come each 16 microseconds. Bit
; 7 is 1 in each disk byte, and the IWM sets bit 7 of its register only when the byte is complete.
;
; In:    A1, D1.W  SonyVars and the offset of the drive in it
;        A2        AdrMks
;        A5, A6    as from jtSetUpPoll. Interrupts are off
; Out:   D0.W      0 or more: no error. 1500 (1468 for an 800K drive) - D0 is the number of bytes
;        before the mark
;                  -66 = no disk data, -67 = no mark, -69 = bad checksum, -70 = bad end of the mark
;        D1.W      bit 11 = side, bits 0-10 = track
;        D2.W      sector
;        D3.B      format: bit 5 = 2 sides, bits 0-4 = interleave
;        A3        DNib - $96
;        A4        address of the IWM data register
;        SP        lower by 2 for each serial byte
;        The condition codes agree with D0.W
; Uses:  D0-D5, A0, A3, A4, DskRtnAdr
; Name:  Apple, SonyRead.a:179
; Apple: Drivers/Sony/SonyRead.a:179-289
;---------------------------------------------------------------------------------------------------
jtRdAddr:
        ; First see if any data comes. After a write, the drive gives no data for a short time
        ; (SonyRead.a:181).
        MOVEQ     #3,D3                         ; 3 bytes are sufficient
        MOVEQ     #$7F,D2                       ; the number of tries
        MOVEQ     #0,D5                         ; D5 becomes an index into the table
        MOVEA.L   IWM,A4
        ADDA.W    #q6L,A4                       ; a read of this address gives the next byte
        MOVE.L    (SP)+,DskRtnAdr               ; the stack must be free for the serial data
jtRdAddr.any:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdAddr.anyByte
        MOVE.B    (A6),-(SP)                    ; yes: keep it. These 3 instructions come again and again below
jtRdAddr.anyByte:
        MOVE.B    (A4),D5
        DBF       D2,jtRdAddr.tested
        MOVEQ     #noNybErr,D0
        BRA.W     RdAddrXit
jtRdAddr.tested:
        BPL.S     jtRdAddr.any                  ; bit 7 = 0: no byte is complete
        SUBQ.W    #1,D3
        BNE.S     jtRdAddr.any
        ; Now look for the 3 bytes that start the mark.
        MOVE.W    #mustFindCt,D0                ; after 1500 bytes, there is no mark on the track
        TST.B     newIntf(A1,D1.W)
        BEQ.S     jtRdAddr.table
        MOVE.W    #mustFindCt-32,D0
        ; The table starts at the disk byte $96, the first legal one. Thus A3 gets the address DNib
        ; - $96, and the disk byte is the index. That address is in the middle of jtRdData.
jtRdAddr.table:
        LEA       DNibBase(PC),A3
jtRdAddr.RdAddr1:
        MOVEA.L   A2,A0                         ; the first byte of the mark again
        MOVEQ     #3,D1
jtRdAddr.find:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.find
        TST.B     (A5)
        BMI.S     jtRdAddr.count
        MOVE.B    (A6),-(SP)
jtRdAddr.count:
        DBF       D0,jtRdAddr.compare
        MOVEQ     #noAdrMkErr,D0
        BRA.S     RdAddrXit
jtRdAddr.compare:
        CMP.B     (A0)+,D5
        BNE.S     jtRdAddr.RdAddr1              ; a different byte: start again
        SUBQ.W    #1,D1
        BNE.S     jtRdAddr.find
        ; The mark is here. Read its 5 bytes. D4 collects the checksum, the exclusive OR of all.
jtRdAddr.RdAddrMk:
        MOVE.B    (A4),D5                       ; the track byte
        BPL.S     jtRdAddr.RdAddrMk
        MOVE.B    0(A3,D5.W),D1                 ; the low 6 bits of the track
        MOVE.B    D1,D4
        ROR.W     #6,D1                         ; go to bits 10-15, thus bits 0-5 are free for the side
jtRdAddr.sector:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.sector
        MOVE.B    0(A3,D5.W),D2
        EOR.B     D2,D4
jtRdAddr.side:
        MOVE.B    (A4),D5                       ; the side and the high bit of the track
        BPL.S     jtRdAddr.side
        MOVE.B    0(A3,D5.W),D1
        EOR.B     D1,D4
        ROL.W     #6,D1                         ; D1 = side in bit 11, track in bits 0-10
        TST.B     (A5)
        BMI.S     jtRdAddr.format
        MOVE.B    (A6),-(SP)
jtRdAddr.format:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.format
        MOVE.B    0(A3,D5.W),D3
        EOR.B     D3,D4
jtRdAddr.sum:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.sum
        MOVE.B    0(A3,D5.W),D5
        EOR.B     D5,D4                         ; the checksum makes the total 0
        BNE.S     jtRdAddr.BadCkSum
        ; Two more bytes must follow. If the IWM lost the bit position during the mark, they are
        ; wrong.
        MOVEQ     #1,D4
jtRdAddr.RdAddrEnd:
        MOVE.B    (A4),D5                       ; the 2 end bytes
        BPL.S     jtRdAddr.RdAddrEnd
        TST.B     (A5)
        BMI.S     jtRdAddr.endByte
        MOVE.B    (A6),-(SP)
jtRdAddr.endByte:
        CMP.B     (A0)+,D5
        BNE.S     jtRdAddr.NoSlip
        DBF       D4,jtRdAddr.RdAddrEnd
RdAddrXit:
        BRA.W     DskRtn
jtRdAddr.BadCkSum:
        MOVEQ     #badCksmErr,D0
        BRA.S     RdAddrXit
jtRdAddr.NoSlip:
        MOVEQ     #badBtSlpErr,D0
        BRA.S     RdAddrXit
DtaMks:
        ; The bytes that start and end a data mark. jtRdData gets this address in A1.
        DC.B      $D5,$AA,$AD,$DE,$AA           ; start: D5 AA AD. End: DE AA
        DC.B      $FF                           ; the byte after the end. jtRdData does not read it

;---------------------------------------------------------------------------------------------------
; RdData                                                                                    $035BC2
;
; Reads the data of a sector. The work is in the routine at the RAM vector jRdData. On the SE that
; is jtRdData. Copy protection programs put their own routine there (SonyRWT.a:654-656). The driver
; sees that and then does not use its track cache.
;
; In:    as from jtRdAddr; A0 = buffer for 512 bytes
; Out:   see jtRdData
; Uses:  D0-D7, A0-A2, DskRtnAdr
; Name:  Apple, SonyRead.a:331
; Apple: Drivers/Sony/SonyRead.a:331-339
;---------------------------------------------------------------------------------------------------
RdData:
        LEA       DtaMks(PC),A1
        MOVE.L    jRdData,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtRdData                                                                                  $035BCC
;
; Reads the data mark after an address mark. The mark has 3 start bytes, the sector number, 524 data
; bytes, a checksum of 3 bytes, and 2 end bytes. The first 12 data bytes are the file tags. They go
; to BufTgFNum. The other 512 go to the buffer, or the routine compares them with the buffer if
; DskVerify is not 0.
;
; The disk has 4 bytes for each 3 bytes of data A, B and C. The first disk byte contains the 2 high
; bits of each: 00 A7 A6 B7 B6 C7 C6. The next 3 contain the 6 low bits of A, B and C.
;
; The data is also scrambled with the checksum. The checksum has 3 parts, SA, SB and SC. For each
; group, SC first rotates left by 1 bit. Then A = byte XOR SC, SA = SA + A, B = byte XOR SA, SB = SB
; + B, C = byte XOR SB, SC = SC + C. Each addition also adds the X flag: for SA, this is the bit
; that went around in SC, for SB the carry of SA, and for SC the carry of SB.
;
; All this occurs while the sector goes by, with 16 microseconds for each disk byte. The loops do
; not test for illegal disk bytes. The checksum finds them. There is time for a test: 4 disk bytes
; are 501 clock cycles. The compare loop uses 340 of them or less for 4 bytes, without wait states.
; The 4 tests add 44.
;
; In:    A0        buffer for 512 bytes
;        A1        DtaMks
;        A3        DNib - $96
;        A4        address of the IWM data register
;        A5, A6    as from jtSetUpPoll. Interrupts are off
;        DskVerify  0 = read, other = compare
; Out:   D0.W      0, or -71 = no data mark, -72 = bad checksum, -73 = bad end of the mark, -68 =
;        the buffer has other data
;        TagData+1  sector number, then the 12 bytes of tags
;        SP        lower by 2 for each serial byte
;        The condition codes agree with D0.W
; Uses:  D0-D7, A0-A2, DskRtnAdr
; Name:  Apple, SonyRead.a:341
; Apple: Drivers/Sony/SonyRead.a:341-604
;---------------------------------------------------------------------------------------------------
jtRdData:
        MOVE.L    (SP)+,DskRtnAdr
        MOVEQ     #$30,D2                       ; the mark must come in the next 48 bytes
        MOVEQ     #0,D3                         ; D3 becomes an index into the table
        MOVEQ     #$FFFFFFC0,D0                 ; mask for the 2 high bits of a byte
        MOVE.L    #$1FE000A,D4                  ; 2 counters: 12 tag bytes in the low word, 512 bytes in the high word
        MOVEQ     #0,D5                         ; SA
        MOVEQ     #0,D6                         ; SB
        MOVEQ     #0,D7                         ; SC
jtRdData.RdData1:
        MOVEA.L   A1,A2                         ; the first byte of the mark again
        MOVEQ     #3,D1
jtRdData.find:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.find
        TST.B     (A5)
        BMI.S     jtRdData.count
        MOVE.B    (A6),-(SP)
jtRdData.count:
        DBF       D2,jtRdData.compare
        MOVEQ     #noDtaMkErr,D0
        BRA.S     RdAddrXit
jtRdData.compare:
        CMP.B     (A2)+,D3
        BNE.S     jtRdData.RdData1
        SUBQ.W    #1,D1
        BNE.S     jtRdData.find
jtRdData.sector:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sector
        LEA       TagData+1,A1
        MOVE.B    0(A3,D3.W),(A1)+
        ; The loop for the tags. Each pass reads 4 disk bytes and makes 3 bytes.
jtRdData.RdData2:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.tagHigh
        MOVE.B    (A6),-(SP)
jtRdData.tagHigh:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.RdData2
        MOVE.B    0(A3,D3.W),D1                 ; 00 A7 A6 B7 B6 C7 C6
        ROL.B     #2,D1                         ; the bits of A go to the top
        MOVE.B    D1,D2
        AND.B     D0,D2                         ; only A7 and A6
jtRdData.tagA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.tagA
        OR.B      0(A3,D3.W),D2                 ; the 6 low bits of A
        MOVE.B    D7,D3                         ; these 2 instructions only copy bit 7 of SC into the X flag
        ADD.B     D7,D3
        ROL.B     #1,D7                         ; SC rotates
        EOR.B     D7,D2                         ; A
        MOVE.B    D2,(A1)+
        ADDX.B    D2,D5                         ; SA = SA + A + X
        ROL.B     #2,D1                         ; the bits of B go to the top
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.tagB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.tagB
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2                         ; B
        MOVE.B    D2,(A1)+
        ADDX.B    D2,D6                         ; SB = SB + B + X
        ROL.B     #2,D1                         ; the bits of C go to the top
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     jtRdData.tagC
        MOVE.B    (A6),-(SP)
jtRdData.tagC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.tagC
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1                         ; C
        MOVE.B    D1,(A1)+
        ADDX.B    D1,D7                         ; SC = SC + C + X
        ; SUBQ changes the X flag. This has no effect, because the next pass sets X from bit 7 of
        ; SC.
        SUBQ.W    #3,D4
        BPL.S     jtRdData.RdData2              ; 4 passes
        SWAP      D4                            ; now the counter for the 512 bytes
        TST.B     DskVerify
        BEQ.S     jtRdData.RdData3A             ; read
        BRA.S     jtRdData.RdVer1               ; compare
        ; The loop for the 512 bytes of data. It is the same as above, but with the buffer of the
        ; caller.
jtRdData.RdData3:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.RdData3A
        MOVE.B    (A6),-(SP)
jtRdData.RdData3A:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.RdData3
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.dataA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.dataA
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2                         ; A
        MOVE.B    D2,(A0)+
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.dataB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.dataB
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2                         ; B
        MOVE.B    D2,(A0)+
        ADDX.B    D2,D6
        TST.W     D4                            ; 512 = 170 * 3 + 2
        BEQ.S     jtRdData.RdCkSum              ; the last group has no C
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     jtRdData.dataC
        MOVE.B    (A6),-(SP)
jtRdData.dataC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.dataC
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1                         ; C
        MOVE.B    D1,(A0)+
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BRA.S     jtRdData.RdData3
        ; The same loop again, but it compares the data with the buffer.
jtRdData.RVerify:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.RdVer1
        MOVE.B    (A6),-(SP)
jtRdData.RdVer1:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.RVerify
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.verA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.verA
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2                         ; A
        CMP.B     (A0)+,D2
        BNE.S     jtRdData.toDiff               ; this branch goes to the BNE at $035D24, because the error exit is too far away
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.verB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.verB
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2                         ; B
        CMP.B     (A0)+,D2
        BNE.S     jtRdData.RdVerErr
        ADDX.B    D2,D6
        TST.W     D4
        BEQ.S     jtRdData.RdCkSum
        ROL.B     #2,D1
        AND.B     D0,D1
DNibBase:
        TST.B     (A5)                          ; serial data? (The label is for jtRdAddr: this address is also DNib - $96)
        BMI.S     jtRdData.verC
        MOVE.B    (A6),-(SP)
jtRdData.verC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.verC
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1                         ; C
        CMP.B     (A0)+,D1
jtRdData.toDiff:
        BNE.S     jtRdData.RdVerErr             ; a different byte
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BRA.S     jtRdData.RVerify
        ; Read the 3 parts of the checksum, again as 4 disk bytes. Here the code tests for illegal
        ; bytes: their table value is $FF.
jtRdData.RdCkSum:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.sumHigh
        MOVE.B    (A6),-(SP)
jtRdData.sumHigh:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumHigh
        MOVE.B    0(A3,D3.W),D1
        BMI.S     jtRdData.DCkSumBad
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.sumA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumA
        MOVE.B    0(A3,D3.W),D3
        BMI.S     jtRdData.DCkSumBad
        OR.B      D3,D2
        CMP.B     D2,D5                         ; SA must agree
        BNE.S     jtRdData.DCkSumBad
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.sumB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumB
        MOVE.B    0(A3,D3.W),D3
        BMI.S     jtRdData.DCkSumBad
        OR.B      D3,D2
        CMP.B     D2,D6                         ; SB must agree
        BNE.S     jtRdData.DCkSumBad
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     jtRdData.sumC
        MOVE.B    (A6),-(SP)
jtRdData.sumC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumC
        MOVE.B    0(A3,D3.W),D3
        BMI.S     jtRdData.DCkSumBad
        OR.B      D3,D1
        CMP.B     D1,D7                         ; SC must agree
        BEQ.S     jtRdData.RdSlip
jtRdData.DCkSumBad:
        MOVEQ     #badDCksum,D0
        BRA.S     jtRdData.RdDataXit
jtRdData.RdVerErr:
        MOVEQ     #dataVerErr,D0
        BRA.S     jtRdData.RdDataXit
        ; At the end, 2 more bytes must follow.
jtRdData.RdSlip:
        MOVEQ     #1,D4
jtRdData.end:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.end
        TST.B     (A5)
        BMI.S     jtRdData.endByte
        MOVE.B    (A6),-(SP)
jtRdData.endByte:
        CMP.B     (A2)+,D3
        BNE.S     jtRdData.NoDSlip
        DBF       D4,jtRdData.end
        MOVEQ     #0,D0
jtRdData.RdDataXit:
        BRA.W     DskRtn
jtRdData.NoDSlip:
        MOVEQ     #badDBtSlp,D0
        BRA.S     jtRdData.RdDataXit
        ; The table from disk bytes to 6-bit values. The first entry is for the disk byte $96. $FF =
        ; not a legal disk byte. Nibl is the opposite table.
DNib:
        DC.B      $00,$01,$FF,$FF,$02,$03,$FF,$04,$05,$06 ; $96-$9F
        DC.B      $FF,$FF,$FF,$FF,$FF,$FF,$07,$08,$FF,$FF,$FF,$09,$0A,$0B,$0C,$0D ; $A0-$AF
        DC.B      $FF,$FF,$0E,$0F,$10,$11,$12,$13,$FF,$14,$15,$16,$17,$18,$19,$1A ; $B0-$BF
        DC.B      $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$1B,$FF,$1C,$1D,$1E ; $C0-$CF
        DC.B      $FF,$FF,$FF,$1F,$FF,$FF,$20,$21,$FF,$22,$23,$24,$25,$26,$27,$28 ; $D0-$DF
        DC.B      $FF,$FF,$FF,$FF,$FF,$29,$2A,$2B,$FF,$2C,$2D,$2E,$2F,$30,$31,$32 ; $E0-$EF
        DC.B      $FF,$FF,$33,$34,$35,$36,$37,$38,$FF,$39,$3A,$3B,$3C,$3D,$3E,$3F ; $F0-$FF
MarkTbl:
        ; The bytes that go before the data: 6 sync bytes and the start of a data mark. The IWM
        ; needs the sync bytes to find the bit position. Together they are 48 bits, and the IWM
        ; reads them as 5 bytes of value $FF. It sees two 0 bits more after each $FF, but not after
        ; the last one. Thus it moves by 2 bits until it is correct.
        DC.B      $FF,$3F,$CF,$F3,$FC,$FF,$D5,$AA ; the last byte of the mark, $AD, comes from Nibl

;---------------------------------------------------------------------------------------------------
; SonyWrData                                                                                $035E1A
;
; Writes the data of a sector. The work is in the routine at the RAM vector jWrData. On the SE that
; is jtWrData.
;
; In:    A0      buffer with 512 bytes
;        A4-A6   as from jtRdAddr
; Out:   see jtWrData
; Uses:  D0-D7, A1-A3, DskRtnAdr
; Name:  Apple (WrData, SonyWrite.a:122)
; Apple: Drivers/Sony/SonyWrite.a:122-129
;---------------------------------------------------------------------------------------------------
SonyWrData:
        LEA       MarkTbl(PC),A2
        MOVE.L    jWrData,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtWrData                                                                                  $035E24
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
jtWrData.24:
        ; The table from 6-bit values to disk bytes. Each disk byte has bit 7 = 1 and never more
        ; than 2 bits of value 0 in sequence, because the IWM finds the bit position from the 1
        ; bits. DNib is the opposite table.
Nibl:
        DC.B      $96,$97,$9A,$9B,$9D,$9E,$9F,$A6,$A7,$AB,$AC,$AD,$AE,$AF,$B2,$B3 ; $00-$0F
        DC.B      $B4,$B5,$B6,$B7,$B9,$BA,$BB,$BC,$BD,$BE,$BF,$CB,$CD,$CE,$CF,$D3 ; $10-$1F
        DC.B      $D6,$D7,$D9,$DA,$DB,$DC,$DD,$DE,$DF,$E5,$E6,$E7,$E9,$EA,$EB,$EC ; $20-$2F
        DC.B      $ED,$EE,$EF,$F2,$F3,$F4,$F5,$F6,$F7,$F9,$FA,$FB,$FC,$FD,$FE,$FF ; $30-$3F
AdrMkTbl:
        ; The empty marks of one sector, 27 bytes. FillInMarks puts the values in the place of the
        ; zeros. DoFormat also uses the first 6 bytes as a sync group, and the bytes DE AA FF FF as
        ; the end of the data.
        DC.B      $FF,$3F,$CF,$F3,$FC,$FF       ; sync group
        DC.B      $D5,$AA,$96,0,0,0,0,0,$DE,$AA,$FF ; address mark: track, sector, side, format, checksum
        DC.B      $FF,$3F,$CF,$F3,$FC,$FF       ; sync group
        DC.B      $D5,$AA,$AD,0                 ; data mark: sector
        DC.B      0                             ; makes the length even

;---------------------------------------------------------------------------------------------------
; CtlFormat                                                                                 $035FCA
;
; Control call 6: formats the disk in a drive. An 800K drive makes 2 sides, unless csParam is 1. The
; data of all sectors is 0.
;
; In contrast to the later version of this routine, it does not look if the disk is write-protected
; (SonyFormat.a:63).
;
; In:    A0        the parameter block; csParam = 1: make only one side
;        A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      result. The driver ends at POffExit. A failed seek gives 0, see SpdSeek
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyFormat.a:105
; Apple: Drivers/Sony/SonyFormat.a:105-205
;---------------------------------------------------------------------------------------------------
CtlFormat:
        SUBA.W    #512,SP                       ; the marks of all sectors: 12 * 27 = 324 bytes of the 512
        MOVE.L    SP,diskBuffer(A1)
        TST.B     sides(A1,D1.W)                ; bit 7 = 1: a drive with 2 heads
        SMI       twoSided(A1)
        BPL.S     CtlFormat.sides               ; a 400K drive has one side only
        CMPI.W    #1,csParam(A0)
        BNE.S     CtlFormat.sides
        CLR.B     twoSided(A1)
CtlFormat.sides:
        TST.B     twoSided(A1)
        SNE       twoSideFmt(A1,D1.W)           ; reads and writes use this
        ; There is a fault here, if the driver used the disk before (diskInPlace is 2). If the
        ; format gives an error, twoSideFmt keeps the new value. If the sectors did not change, for
        ; example on a protected disk, the next request uses the incorrect number of sides. After
        ; csParam 1 on an 800K disk, a read of block 12 gives block 24 without an error. The first
        ; sector that a request uses corrects the value.
        MOVE.W    #7,gapSync(A1)                ; the number of sync groups between 2 sectors, at the start
        BSR.W     FVPowerUp                     ; gives power to the motor and waits
        MOVEA.L   SonyVars,A1
        MOVEA.L   diskBuffer(A1),A0
        LEA       AdrMkTbl(PC),A1
        ; Fill the buffer with 12 copies of the empty marks. No track has more sectors.
        MOVEQ     #12-1,D0
CtlFormat.copy:
        MOVEQ     #27-1,D1
        MOVEA.L   A1,A2
CtlFormat.byte:
        MOVE.B    (A2)+,(A0)+
        DBF       D1,CtlFormat.byte
        DBF       D0,CtlFormat.copy
        BSR.W     GetDrv1
        CLR.W     sideTrack(A1)                 ; track 0
        ; Format the tracks, from 0 to 79.
CtlFormat.TrackLoop:
        BSR.S     SpdSeek                       ; a seek, with a test of the speed
        BNE.S     FmtVerExit
        BSR.W     FormatTrack                   ; all sides
        BNE.S     FmtVerExit
        BSR.W     GetDrv1
        BCLR      #3,sideTrack(A1)              ; back to side 0
        ADDQ.W    #1,sideTrack(A1)
        CMPI.W    #80,sideTrack(A1)
        BLT.S     CtlFormat.TrackLoop
        MOVEQ     #0,D0
FmtVerExit:
        ; The end of CtlFormat and CtlVerify.
        MOVE.W    pwrOffTime(A1),D2             ; the motor stops after this time
        ADDA.W    #512,SP                       ; release the buffer
        BRA.W     POffExit
FmtFreqTbl:
        ; The speed limits for the format, as values of GetFreq1. Each pair is 1 percent above and 1
        ; percent below the correct speed of the class. For a usual access the limits are 2 percent.
        DC.W      $11BC,$1162                   ; tracks 0-15: 394 turns per minute
        DC.W      $1359,$12F7                   ; tracks 16-31: 429
        DC.W      $1549,$14DD                   ; tracks 32-47: 472
        DC.W      $17A6,$172E                   ; tracks 48-63: 525
        DC.W      $1A9A,$1A14                   ; tracks 64-79: 590

;---------------------------------------------------------------------------------------------------
; SpdSeek                                                                                   $036060
;
; Moves the head to a track and waits until it is there. For a 400K drive, it also measures the
; speed at the first track of each speed class. It corrects the speed code until the speed is in the
; limits.
;
; This routine has a bug. If the seek fails, it returns with the condition "not equal", but D0 is 0
; from the wait in FmtVerSeek. The error code is only in the variable track. Thus CtlFormat stops
; and tells its caller that all is correct. The drivers of 1985 and 1986 have the same bug.
;
; In:    A1    SonyVars. sideTrack = the track
; Out:   D0.W  0, or spdAdjErr. The condition codes: Z = 1 if there is no error
; Uses:  D0-D2, D4-D7, A0-A6, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:220
; Apple: Drivers/Sony/SonyFormat.a:220-230, without the part for the speed
;---------------------------------------------------------------------------------------------------
SpdSeek:
        MOVE.B    badSpdInit(A1),badSpdCnt(A1)  ; for 8 new tries
SpdSeek.CkDrift:
        MOVE.W    sideTrack(A1),D6              ; one more try
        BSR.W     FmtVerSeek
        BSR.W     GetDrv1
        MOVE.W    0(A1,D1.W),D6                 ; the track, or a negative error code
        BMI.S     SpdSeekXit                    ; an error: D6 has the code, but D0 does not
        TST.B     newIntf(A1,D1.W)
        BMI.S     SpdSeekOK                     ; an 800K drive controls its own speed
        MOVEQ     #$F,D0                        ; 16 tracks in each class
        AND.B     D6,D0
        BNE.S     SpdSeekOK                     ; not the first track of a class
        LSR.W     #4,D6
        LSL.W     #3,D6                         ; 8 * class, for the table of the drive
        LEA       trkSpeedTbl(A1,D1.W),A2
        LEA       tSTblTicks(A2,D6.W),A2        ; A2 = time of the last speed check
        MOVE.L    Ticks,D2
        MOVE.L    D2,(A2)
        LEA       SpdSeek.measured(PC),A3       ; GetFreq1 returns to this address
        BRA.W     GetFreq1
SpdSeek.measured:
        BMI.S     SpdSeekErr                    ; no speed pulses
        MOVE.W    -(A2),D0                      ; D0 = change of the code for 2 percent
        LSR.W     #1,D0                         ; here for 1 percent
        LEA       FmtFreqTbl(PC),A0
        LSR.W     #1,D6                         ; 4 * class
        ADDA.W    D6,A0
        CMP.W     (A0)+,D4                      ; D4 = the speed value
        BGT.S     SpdSeek.adjust                ; above the upper limit: a lower code
        NEG.W     D0                            ; the other case: a higher code
        CMP.W     (A0),D4
        BGT.S     SpdSeekOK                     ; above the lower limit: correct
SpdSeek.adjust:
        SUB.W     D0,-(A2)                      ; correct the speed code of the class
        CLR.L     tSTblTicks(A2)                ; time of the last check = 0: not valid
        SUBQ.B    #1,badSpdCnt(A1)
        BPL.S     SpdSeek.CkDrift

;---------------------------------------------------------------------------------------------------
; SpdSeekErr                                                                                $0360C2
;
; The error exit of SpdSeek: the speed is not in the limits after all tries, or the drive gives no
; speed pulses.
;
; In:    none
; Out:   D0.W  spdAdjErr. The condition codes agree with it
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SpdSeekErr:
        MOVEQ     #spdAdjErr,D0
        BRA.S     SpdSeekXit
SpdSeekOK:
        MOVEQ     #noErr,D0
SpdSeekXit:
        RTS

;---------------------------------------------------------------------------------------------------
; FormatTrack                                                                               $0360CA
;
; Formats a track, on one side or on 2. After the write, it reads the first address mark that comes.
; That must be sector 0. The gap before it can have one sync group less than the others, but not 2.
; If there is too little gap, the last sector can overwrite the first one. The routine then
; decreases the number of sync groups and writes this side again. The gap can also be longer than
; necessary by 2 sync groups or more for each sector. Then the next side gets one sync group more
; before each sector.
;
; In:    A1    SonyVars. sideTrack = side 0 and the track, twoSided, gapSync = sync groups before
;        each sector
; Out:   D0.W  0 or an error code, also in DskErr. The condition codes agree with it
;        gapSync  the number for the next side
; Uses:  D0-D6, A0-A6
; Name:  Apple, SonyFormat.a:241
; Apple: Drivers/Sony/SonyFormat.a:241-312
;---------------------------------------------------------------------------------------------------
FormatTrack:
        BSR.W     GetDrv1
        MOVE.W    sideTrack(A1),D6
        MOVE.W    D6,D1
        BCLR      #11,D1                        ; remove the side
        LSR.W     #4,D1                         ; speed class, 0-4
        MOVEQ     #$C,D0                        ; 12 sectors in the tracks 0-15, then 1 less for each class
        SUB.W     D1,D0
        MOVE.W    D0,sectCnt(A1)
        BSR.W     FillInMarks                   ; put track, side and sectors into the marks
FormatTrack.FmtTrk1:
        BSR.W     DoFormat                      ; this prevents interrupts
        BEQ.S     FormatTrack.check             ; no error
        BSR.W     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        BRA.W     FormatTrack.FTExit            ; a write error: stop
        ; Interrupts are off until here, thus this is the first mark after the end of the write.
        ; There is a fault here. RdAddr looks at newIntf(A1,D1.W), but DoFormat left A1 = AdrMkTbl
        ; and D1 = gapSync - 2. For a gap of 4 to 8 sync groups, the byte there is not 0. Thus the
        ; count starts at 1468, as for an 800K drive, also if the drive is a 400K drive. If
        ; gapSync is 9 or 10, the byte is 0. Then the count starts at 1500, also for an 800K drive,
        ; and D2 below is 32 too small. The format starts with 7 in gapSync. It can become 9 in
        ; tracks with 8 and 10 sectors. In some tracks with 8 sectors, the fault then causes one more
        ; write of the next side.
        ; The 1994 version calls GetDrv1 in RdAddr (SonyRead.a:171). The driver of 1986 has
        ; the same fault. That of 1985 reads a different byte of the table. That byte is 0 for 6 to
        ; 10 sync groups, and then the count starts at 1500.
FormatTrack.check:
        BSR.W     RdAddr
        BMI.S     FormatTrack.checked           ; no mark, or a bad one
        TST.B     D2
        BEQ.S     FormatTrack.checked           ; sector 0: correct
        MOVEQ     #fmt1Err,D0                   ; the first mark is not there, because the last sector is in its place
FormatTrack.checked:
        BSR.W     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        LEA       gapSync(A1),A0
        ; There is one more fault here. The interrupts are on again, thus a different driver can
        ; change DskErr before this read. D0 also has the value, thus the read is not necessary
        ; (SonyPatches.a:15-18).
        MOVE.W    DskErr,D0                     ; D0 = 1468 (1500 for a gap of 9 or 10) - number of bytes before the mark
        BMI.S     FormatTrack.DecrSn1           ; an error: try again with a smaller gap
        MOVE.L    #mustFindCt+4,D2
        SUB.W     D0,D2                         ; the number of disk bytes before the mark of sector 0, plus 36 (plus 4 for a gap of 9 or 10)
        DIVU.W    #5,D2                         ; the IWM reads a sync group as 5 bytes
        MOVE.W    #fmt2Err,DskErr               ; the error, if the gap is too small
        SUB.W     (A0),D2                       ; the difference from the usual gap
        BMI.S     FormatTrack.DecrSync
        EXT.L     D2
        DIVU.W    sectCnt(A1),D2                ; divide it by the number of sectors
        BEQ.S     FormatTrack.FTExitOK          ; no change
        SUBQ.W    #1,D2
        BEQ.S     FormatTrack.FTExitOK          ; only 1 for each sector: no change
        ADDQ.W    #1,(A0)                       ; next time 1 more
FormatTrack.FTExitOK:
        BSR.W     GetDrv1                       ; this side is complete
        BSET      #3,sideTrack(A1)              ; bit 11 of the word: side 1
        BNE.S     FormatTrack.good              ; side 1 is complete
        TST.B     twoSided(A1)
        BNE.W     FormatTrack                   ; format side 1
FormatTrack.good:
        CLR.W     DskErr
FormatTrack.FTExit:
        MOVE.W    DskErr,D0
        RTS
FormatTrack.DecrSync:
        ADDQ.W    #1,D2
        BEQ.S     FormatTrack.FTExitOK          ; only one sync group less: good
FormatTrack.DecrSn1:
        SUBQ.W    #1,(A0)                       ; use one sync group less
        CMPI.W    #minSync,(A0)
        BLT.S     FormatTrack.FTExit            ; a smaller gap is not possible: an error
        BRA.S     FormatTrack.FmtTrk1

;---------------------------------------------------------------------------------------------------
; DoFormat                                                                                  $036166
;
; Writes one side of a track: 200 sync groups, and then all sectors, without a stop. For each sector
; it writes the sync groups of the gap and the marks from the buffer. Then come 703 bytes of data
; and checksum for zeros, and the end bytes.
;
; In:    D6.W  side and track. the head is there and the speed is correct
;        A1    not used. SonyVars has twoSided, diskBuffer = the marks, sectCnt, gapSync
; Out:   D0.W  0, or wrUnderrun. The condition codes agree with it
;        SP    lower by 2 for each serial byte
;        SR    no interrupts
; Uses:  D0-D4, A0-A6, DskRtnAdr
; Name:  Apple, SonyFormat.a:343
; Apple: Drivers/Sony/SonyFormat.a:343-510
;---------------------------------------------------------------------------------------------------
DoFormat:
        MOVE.L    (SP)+,DskRtnAdr               ; the stack must be free for the serial data
        MOVEQ     #rdDtaAdr,D0                  ; side 0
        MOVEA.L   SonyVars,A1
        TST.B     twoSided(A1)
        BEQ.S     DoFormat.select
        BTST      #11,D6                        ; side 1?
        BEQ.S     DoFormat.select
        MOVEQ     #rdDta1Adr,D0                 ; yes
DoFormat.select:
        BSR.W     AdrDisk
        MOVEQ     #4,D0
        BSR.W     SetUpPoll
        MOVEA.L   IWM,A4
        LEA       q6H(A4),A3
        MOVEA.L   diskBuffer(A1),A0
        MOVE.W    sectCnt(A1),D0
        MOVE.W    gapSync(A1),D1
        SUBQ.W    #2,D1                         ; 1 less for DBF, and 1 less because the marks start with a sync group
        LEA       AdrMkTbl(PC),A1
        MOVE.W    #200-1,D3
        TST.B     (A3)
        MOVE.B    D3,q7H(A4)                    ; this starts the write. The value is not important
        LEA       q6L(A4),A4                    ; bit 7 = 1: the IWM can get a byte
        ; The sync groups at the start of the track.
DoFormat.WrStrtSync:
        MOVEA.L   A1,A2
        MOVEQ     #2,D2
DoFormat.WSS1:
        MOVE.B    (A2)+,D4
DoFormat.wait1:
        TST.B     (A4)
        BPL.S     DoFormat.wait1
        MOVE.B    D4,(A3)
        MOVE.B    (A2)+,D4
        TST.B     (A5)                          ; serial data?
        BMI.S     DoFormat.wait2
        MOVE.B    (A6),-(SP)                    ; yes: keep it
DoFormat.wait2:
        TST.B     (A4)
        BPL.S     DoFormat.wait2
        MOVE.B    D4,(A3)
        DBF       D2,DoFormat.WSS1
        DBF       D3,DoFormat.WrStrtSync
        ; The gap before a sector.
DoFormat.WrNxtSect:
        MOVE.W    D1,D3
DoFormat.gap:
        MOVEA.L   A1,A2
        MOVEQ     #5,D2
DoFormat.gapByte:
        TST.B     (A4)
        BPL.S     DoFormat.gapByte
        MOVE.B    (A2)+,(A3)
        TST.B     (A5)
        BMI.S     DoFormat.gapNext
        MOVE.B    (A6),-(SP)
DoFormat.gapNext:
        DBF       D2,DoFormat.gapByte
        DBF       D3,DoFormat.gap
        ; The marks, from the buffer.
        MOVEQ     #27-1,D2
DoFormat.marks:
        TST.B     (A4)
        BPL.S     DoFormat.marks
        MOVE.B    (A0)+,(A3)
        TST.B     (A5)
        BMI.S     DoFormat.marksNext
        MOVE.B    (A6),-(SP)
DoFormat.marksNext:
        DBF       D2,DoFormat.marks
        ; The data: 699 bytes for 524 zeros and 4 bytes for the checksum. $96 is the disk byte for
        ;           0.
        MOVE.W    #703-1,D2
DoFormat.data:
        TST.B     (A4)
        BPL.S     DoFormat.data
        MOVE.B    #$96,(A3)
        TST.B     (A5)
        BMI.S     DoFormat.dataNext
        MOVE.B    (A6),-(SP)
DoFormat.dataNext:
        DBF       D2,DoFormat.data
        MOVEQ     #3,D2
        ADDQ.W    #8,A2                         ; the bytes DE AA FF FF in AdrMkTbl
DoFormat.end:
        TST.B     (A4)
        BPL.S     DoFormat.end
        MOVE.B    (A2)+,(A3)
        DBF       D2,DoFormat.end
        SUBQ.W    #1,D0
        BGT.S     DoFormat.WrNxtSect
        MOVE.B    (A4),D0                       ; the state of the IWM
        MOVEQ     #0,D2
        BTST      #6,D0                         ; bit 6 = 0: the IWM had no byte to write
        BNE.S     DoFormat.noError
        MOVEQ     #wrUnderrun,D0
        BRA.S     DoFormat.off
DoFormat.noError:
        MOVEQ     #0,D0
DoFormat.off:
        TST.B     q7L-q6H(A3)                   ; the write stops
        MOVE.L    DskRtnAdr,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FillInMarks                                                                               $036242
;
; Puts the values for one side of a track into the marks in the buffer. The sectors of the second
; half go between those of the first half: 0, 6, 1, 7, 2, 8 and so on for 12 or 11 sectors. For 10
; or 9 sectors the sequence is 0, 5, 1, 6, and for 8 it is 0, 4, 1, 5. Thus the Macintosh has the
; time of one sector to process the data before the next sector number comes.
;
; In:    D0.W  number of sectors on this track
;        D6.W  side and track
;        SonyVars  diskBuffer, twoSided
; Out:   the buffer
; Uses:  no registers
; Name:  Apple, SonyFormat.a:536
; Apple: Drivers/Sony/SonyFormat.a:536-586
;---------------------------------------------------------------------------------------------------
FillInMarks:
        MOVEM.L   D0-A1,-(SP)
        MOVEA.L   SonyVars,A1
        MOVEA.L   diskBuffer(A1),A0
        MOVEQ     #fmtByte,D3                   ; one side, interleave 2
        TST.B     twoSided(A1)
        BEQ.S     FillInMarks.format
        MOVEQ     #fmt2Byte,D3
FillInMarks.format:
        MOVEA.L   niblTbl,A1
        MOVE.B    0(A1,D3.W),D7                 ; D7 = disk byte for the format
        MOVE.B    D3,D5                         ; D5 collects the checksum
        MOVEQ     #$3F,D3
        AND.B     D6,D3                         ; the 6 low bits of the track
        MOVE.B    0(A1,D3.W),D2                 ; D2 = disk byte for the track
        EOR.B     D3,D5
        LSR.W     #6,D6                         ; the side and the high bit of the track
        EOR.B     D6,D5
        MOVE.B    0(A1,D6.W),D6                 ; D6 = disk byte for the side
        MOVE.W    D0,D1                         ; half of the sectors, up to the next integer
        SUBQ.W    #1,D1
        LSR.W     #1,D1
        ADDQ.W    #1,D1
        SWAP      D1                            ; the high word of D1 = the next sector of the second half
        CLR.W     D1                            ; the low word of D1 = the next sector of the first half
FillInMarks.sector:
        MOVE.B    0(A1,D1.W),D3                 ; D3 = disk byte for the sector
        MOVEQ     #0,D4
        MOVE.B    D5,D4
        EOR.B     D1,D4                         ; D4 = checksum
        ADDA.W    #9,A0                         ; after the sync group and the bytes D5 AA 96
        MOVE.B    D2,(A0)+
        MOVE.B    D3,(A0)+
        MOVE.B    D6,(A0)+
        MOVE.B    D7,(A0)+
        MOVE.B    0(A1,D4.W),(A0)+
        ADDA.W    #$C,A0                        ; after the end bytes, the sync group, and the bytes D5 AA AD
        MOVE.B    D3,(A0)+
        ADDQ.W    #1,D1
        SWAP      D1                            ; the other half
        SUBQ.W    #1,D0
        BNE.S     FillInMarks.sector
        MOVEM.L   (SP)+,D0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; CtlVerify                                                                                 $0362AE
;
; Control call 5: reads all sectors of a disk, from track 79 to track 0, to see if the format is
; good.
;
; There is a fault here. If the position of the head is not known, as for a new disk, the first seek
; stops at track 0. VerTrack does not compare the track. Thus the routine reads track 0 and not
; track 79, and gives no error for a bad track 79.
;
; In:    A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      result. The driver ends at POffExit
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyFormat.a:603
; Apple: Drivers/Sony/SonyFormat.a:603-650
;---------------------------------------------------------------------------------------------------
CtlVerify:
        SUBA.W    #512,SP                       ; a buffer for one sector
        MOVE.L    SP,diskBuffer(A1)
        BSR.W     FVPowerUp                     ; gives power to the motor and waits
        MOVEQ     #4,D2                         ; 5 speed classes
        MOVE.W    #$7F,D4                       ; sector map: 7 bits, but 8 after the next instructions
        MOVEQ     #79,D6
CtlVerify.NxtVClass:
        LSL.W     #1,D4                         ; one sector more for each class
        ADDQ.W    #1,D4
        MOVEQ     #$F,D3                        ; 16 tracks in a class
CtlVerify.NxtVTrk:
        MOVEM.L   D2-D6,-(SP)
        BSR.W     FmtVerSeek
        MOVEM.L   (SP)+,D2-D6
        BSR.W     GetDrv1
        MOVE.W    0(A1,D1.W),D0                 ; the track, or the error code of the seek
        BMI.S     CtlVerify.exit                ; the seek failed: D0 = the error code
        BSR.S     VerTrack
        BNE.S     CtlVerify.exit
        SUBQ.W    #1,D6
        DBF       D3,CtlVerify.NxtVTrk
        DBF       D2,CtlVerify.NxtVClass
CtlVerify.exit:
        BRA.W     FmtVerExit

;---------------------------------------------------------------------------------------------------
; VerTrack                                                                                  $0362F0
;
; Reads each sector of a track, on one side or on 2. It reads the sectors in the order in which they
; come, and marks each one in a bit map. The sector is good if it has no error. The routine does not
; compare the data, but RdData examines the checksum.
;
; The number of tries is 4 times the number of sectors, as one count for each side. Each sector that
; the routine finds uses one try, also a good one. A read error ends the routine immediately.
;
; In:    D2.W      12 - number of sectors
;        D4.W      a bit map with 1 for each sector
;        A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      0 or an error code. The condition codes agree with it
; Uses:  D0, D1, D7, A0-A6
; Name:  Apple, SonyFormat.a:652
; Apple: Drivers/Sony/SonyFormat.a:652-718
;---------------------------------------------------------------------------------------------------
VerTrack:
        MOVEM.L   D2-D6,-(SP)
        ORI.W     #hiIntMask,SR
        LEA       sectMapSave(A1),A0
        MOVE.W    D4,(A0)                       ; the bit map for side 0
        MOVEQ     #$C,D3
        SUB.W     D2,D3                         ; number of sectors
        LSL.W     #2,D3                         ; 4 for each sector, as one count
        MOVE.W    D3,smTries(A0)                ; the number of tries for side 0
        MOVE.L    (A0)+,(A0)+                   ; the same 2 words for side 1
        BCLR      #3,sideTrack(A1)              ; side 0
VerTrack.VTLoop:
        MOVE.L    D1,D6                         ; jtRdAddr changes D1
        BSR.W     RdAddrSetup
        BPL.S     VerTrack.mark                 ; a good address mark
        BSR.S     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        BRA.S     VerTrack.VTExit
VerTrack.mark:
        LEA       sectSave(A1),A0
        MOVE.W    D2,(A0)+
        MOVE.W    (A0)+,D0
        BCLR      D2,D0                         ; is this sector in the map?
        BNE.S     VerTrack.read                 ; yes: read it
        BSR.S     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        LEA       sectMapSave+smTries(A1),A0
        BRA.S     VerTrack.tries                ; no: it was good before, or it is not a sector of this track. It uses a try
VerTrack.read:
        CMPI.B    #$1F,D3                       ; the format byte: more than $1F = 2 sides
        SGT       twoSideFmt(A1,D6.W)
        MOVEA.L   diskBuffer(A1),A0
        CLR.B     DskVerify                     ; read, not compare
        BSR.W     RdData
        BSR.S     toEmptyPD
        TST.W     D0
        BNE.S     VerTrack.VTExit               ; an error
        LEA       sectSave(A1),A0
        MOVE.W    (A0)+,D2
        MOVE.W    (A0),D0
        BCLR      D2,D0                         ; this sector is good
        MOVE.W    D0,(A0)+
        BEQ.S     VerTrack.VTExitOK             ; all sectors are good
VerTrack.tries:
        SUBQ.W    #1,(A0)
        BNE.S     VerTrack.VTLoop
        MOVEQ     #verErr,D0
        BRA.S     VerTrack.VTExit
VerTrack.VTExitOK:
        BSR.W     GetDrv1                       ; this side is complete
        TST.B     twoSideFmt(A1,D1.W)
        BEQ.S     VerTrack.good                 ; a disk with one side
        BSET      #3,sideTrack(A1)              ; side 1
        BNE.S     VerTrack.good                 ; side 1 is complete
        ADDQ.W    #2,A0                         ; to the map and the tries for side 1
        MOVE.L    (A0),-(A0)                    ; copy them to the place for side 0
        BRA.S     VerTrack.VTLoop
VerTrack.good:
        MOVEQ     #0,D0
VerTrack.VTExit:
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        MOVEM.L   (SP)+,D2-D6
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; toEmptyPD                                                                                 $03638E
;
; Saves the error code in DskErr and gives the collected serial data to its owner.
;
; In:    D0.W  error code
; Out:   SP    above the serial data
; Uses:  D1, A1, A4, and what the routine in PollProc changes, but not D0, D2, D3 and A0
; Name:  Apple, SonyFormat.a:720
; Apple: Drivers/Sony/SonyFormat.a:720-721
;
;---------------------------------------------------------------------------------------------------
toEmptyPD:
        MOVE.W    D0,DskErr
        BRA.W     EmptyPD

;---------------------------------------------------------------------------------------------------
; FmtVerSeek                                                                                $036396
;
; Moves the head to a track and waits until it is there. The usual seek routine does not wait: it
; goes back to its caller, and a timer interrupt continues it. If the position of the head is not
; known, the head goes only to track 0.
;
; In:    D6.W  track
;        A1    SonyVars
; Out:   track(A1,D1.W) of the drive  the track, or a negative error code. D0 does not have the
;        error code
; Uses:  D0-D2, D5-D7, A0-A2, A4-A6, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:723
; Apple: Drivers/Sony/SonyFormat.a:723-733. That version uses the byte active as the flag
;---------------------------------------------------------------------------------------------------
FmtVerSeek:
        LEA       Seek_Sony(PC),A0
SyncCall:
        ; The call has one level more than usual. The seek takes its return address ($0363AA) from
        ; the stack. At its first wait it returns to the next address, $0363A0, and the loop starts.
        ; A timer interrupt continues the seek. At the end, the seek jumps to $0363AA, which sets
        ; the flag, and the RTS there ends the interrupt. If no wait is necessary, the same
        ; instructions are a usual return.
        ; There is a fault here. DskErr is in low memory, and all drivers can write to it. If a
        ; different driver writes an error there from an interrupt, the loop ends before the seek
        ; does. A patch of Apple uses the byte active as the flag (SonyPatches.a:10-13).
        CLR.B     DskErr                        ; only the high byte is the flag
        BSR.S     SyncCallGo
FmtVerSeek.wait:
        TST.B     DskErr
        BEQ.S     FmtVerSeek.wait
        RTS

;---------------------------------------------------------------------------------------------------
; SyncCallGo                                                                                $0363A8
;
; The inner level of SyncCall. It starts the routine at A0 and sets the flag when that routine is
; complete.
;
; In:    A0      address of a routine that waits with the timer
; Out:   DskErr  the high byte is $FF
; Uses:  none, and what the routine at A0 changes
; Name:  ours, @2 in SonyFormat.a:731
;---------------------------------------------------------------------------------------------------
SyncCallGo:
        JSR       (A0)
        ST        DskErr                        ; here the work is complete. This can be in an interrupt
        RTS

;---------------------------------------------------------------------------------------------------
; FVPowerUp                                                                                 $0363B0
;
; Gives power to the motor for a format or a verify. If the motor was off, the routine waits until
; the speed is correct, but for a maximum of approximately 1 second.
;
; In:    A1  SonyVars
; Out:   none
; Uses:  D0-D2, D5, A0-A2, A4, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:735
; Apple: Drivers/Sony/SonyFormat.a:735-736
;---------------------------------------------------------------------------------------------------
FVPowerUp:
        LEA       RWPowerUp(PC),A0
        BRA.S     SyncCall                      ; waits, as for a seek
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
        ; with the specification in all details, and the notes show the differences. This code agrees
        ; with the notes.
        ; The source of this part is not in Apple's 1994 source. SonyEqu.a has the names of its
        ; variables and error codes.
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        MOVE.W    lastDrive(A1),D0
        CMP.W     drive(A1),D0
        BEQ.S     FVPowerUp.idle                ; the same drive as before
        MOVEQ     #$A,D0                        ; after a change of the drive, wait 1 ms
        BSR.W     WakeUp
FVPowerUp.idle:
        MOVEA.L   IWM,A0
        TST.B     (A0)                          ; ph0 and ph2 low: the idle state
        TST.B     ph2L(A0)
        CMPI.B    #2,diskInPlace(A1,D1.W)
        BGE.S     DCDReadWrite                  ; the driver knows this HD20
        LEA       DCDGotStatus(PC),A0           ; if not, first get its status. The status command goes on at DCDGotStatus
        MOVE.L    A0,stsRtnAddr(A1)
        BRA.W     DCDReadStatus

;---------------------------------------------------------------------------------------------------
; DCDGotStatus                                                                              $0363E8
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
        ; without a reset. The driver of 1986 and the SE have different codes: rdChksumErr is $26,
        ; without bit 6, and noResp is $40. Thus the SE does a reset after a checksum error. After
        ; no reply, it does a reset only before the last try.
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
; DCDWaitReply                                                                              $036538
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
; DCDSetRW                                                                                  $03655C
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
        TST.B     dcdCmd(A1)
        BNE.S     DCDSetRW.exit                 ; write: data goes out
        EXG       D6,D7                         ; read: data comes in
DCDSetRW.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SendCmd                                                                                   $03658C
;
; Sends a command to the HD20. The work is in the routine at the RAM vector jSendCmd. On the SE that
; is jtSendCmd.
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
; jtSendCmd                                                                                 $036592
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
;        bytes in the last one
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
; DCDGetReply                                                                               $036636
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
        ; command $3F. The drivers of 1985 and 1986 have the same code.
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
        BEQ.S     DCDGetReply.lowMem            ; no tag buffer
        ; A5 goes on before the test of the status below. If the status shows an error, the new try
        ; puts the tags 12 bytes too far into the buffer.
        ADDA.W    #tagBytes,A1
        MOVE.L    (A1)+,(A5)+
        MOVE.L    (A1)+,(A5)+
        MOVE.L    (A1)+,(A5)+
        MOVEA.L   SonyVars,A1
DCDGetReply.lowMem:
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
; DCDReadPacket                                                                             $0366EC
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
;        the last group
;        A0    IWM
;        A1    SonyVars
;        A3    address of the IWM data register
;        A4    buffer for the data
; Out:   D0.B  0, or rdHsHi, rdSyncTO, rdGroupTO, rdHoffSyncTO, rdHsHiTO, rdChksumErr. The condition
;        codes agree with it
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
        MOVEQ     #1,D6
        SWAP      D6                            ; 65535 tries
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
        ; $BF is the response $7F (or $7E). $7F shows that the checksum of the command was incorrect.
        ; This reply has only one group with 6 data bytes. DCDGetReply then finds that it does not
        ; agree with the command, and gives the error invalidResp.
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
        TST.B     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DCDWrite                                                                                  $0368FE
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
;        comes from A4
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
        BLT.S     DCDWrite.start                ; commands 0 to 3. Only a write sends tags
        MOVEQ     #-1,D7                        ; no tags: A1 does not change in the loop
        MOVEA.L   A4,A1
DCDWrite.start:
        MOVEQ     #4,D0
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
        TST.B     D0                            ; the MOVE to SR changed the condition codes: set them again
        RTS

;---------------------------------------------------------------------------------------------------
; DCDReset                                                                                  $036B44
;
; Resets the controller of the HD20, through the RAM vector jDCDReset. On the SE that is jtDCDReset.
; The RTS is the jump: it removes the address of the routine from the stack.
;
; Name:  Apple, SonyEqu.a:647. Only the name is in the 1994 source
; In:    A0.L  base address of the IWM
; Out:   see jtDCDReset
; Uses:  D0-D2, D5, A0-A4
;---------------------------------------------------------------------------------------------------
DCDReset:
        MOVE.L    jDCDReset,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtDCDReset                                                                                $036B4A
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
; Uses:  D0-D2, D5, A0-A4
;---------------------------------------------------------------------------------------------------
jtDCDReset:
        MOVEA.L   (SP)+,A3
        BSR.W     SetIWMMode                    ; set the mode register of the IWM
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
; DCDIconReady                                                                              $036BA4
;
; The end of the Control call that gets the icon of the HD20. DCDCommand comes here through
; stsRtnAddr, when the status of the disk is in tagBytes and stsBuffer. The icon is a part of that
; status. The caller gets a pointer to it.
;
; The start of the call is below, at DCDGetIcon. The Control codes 21 and 22 (iconCC and iconLogCC)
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
; DCDVerifyDisk                                                                             $036BCE
;
; The verify command for the HD20, from Control call 5. The disk does the work, and this routine
; sends only the command.
;
; Name:  ours
; In:    A1.L  SonyVars
; Out:   the driver completes the call
; Uses:  D0-D7, A0-A5, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
DCDVerifyDisk:
        MOVEQ     #dcScan,D3
        BRA.S     DCDCommand

;---------------------------------------------------------------------------------------------------
; DCDFormatDisk                                                                             $036BD2
;
; Formats the HD20, for Control call 6. The other entry, DCDCommand, does all commands that have no
; data for the disk: status, format and `verify`. After an error, it resets the controller one time
; and tries the command again. The code for a try without a reset is not correct, see $036C32.
;
; Name:  ours
; In:    A1.L  SonyVars
;        D3.B  DCDCommand: the command
; Out:   D0.W  0, or controlErr after the last try. The driver completes the call, but for the
;        status command the code at stsRtnAddr gets control
; Uses:  D0-D7, A0-A5, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
DCDFormatDisk:
        MOVEQ     #dcInit,D3
DCDCommand:
        MOVEA.L   IWM,A0
        TST.B     mtrOff(A0)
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
        ; sends
        ; 336 bytes in the same number of groups, 49, and the driver ignores the last 4. They are
        ; the end of a string of 16 bytes: the location that the Finder shows for the disk.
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
        ; and the read and write code at $0364C4 looks there. This has no effect: if the byte is 2,
        ; its bit 6 is 0, and the next test goes to the same label.
        ; The test of bChksum does not find the checksum error, because rdChksumErr ($26) does not
        ; have that bit. See DCDReadWrite. Thus a checksum error gets one reset and one more try.
        ; The branch after BSET has the opposite condition. At the first error with bit 6 the code
        ; does a reset. At each one after that, it tries again without a limit. The loop does not
        ; end in 2 conditions:
        ; 1. The HD20 sends a status with the bits 0 and 6 each time.
        ; 2. A read or write before this command got no reply, and the HD20 does not reply to this
        ;    command, but it answers the reset. The timeout at $036C5E does not write lastStatus.
        ;    Thus it keeps the code noResp
        ; ($40) of the read or write.
        ; The HD20 driver of 1986 has the same code and the same error codes. It is in the file Hard
        ; Disk 20 of System 3.2. In the driver of 1985, the loop does not end
        ; if each try has a checksum error.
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
        BEQ.S     DCDFormatDisk.status
        BRA.W     DCDDone                       ; not the status command: complete the call
DCDFormatDisk.status:
        MOVEA.L   stsRtnAddr(A1),A0             ; the code that sent for the status
        TST.W     D0                            ; the condition codes for this code
        JMP       (A0)
