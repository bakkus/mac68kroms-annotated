; _DRVR_4_.Sony.s
; DRVR 4: the disk driver .Sony, for the internal 800 KB floppy disk drives (Drivers/Sony)
; $02D724-$02F008
;
; This driver reads, writes, formats and ejects floppy disks of 400K and 800K bytes, through the IWM
; chip. At the start, InitIOMgr opens the driver. The Device Manager in
; IOCORE.s gives it the requests.
;
; The Mac II has 1 or 2 internal drives and no connector for an external one. The driver has no code
; for the HD20, and none that sets or measures the speed of a drive. Thus it does not support a 400K
; drive, but some routines continue to have a different wait for it. An 800K drive (newIntf is $FF)
; controls its speed and has a /READY signal.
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
; DRIVES. The reference number is -5. Physical drive 1 is the right one, and it uses the first
; enable line of the IWM. Physical drive 2 is the left one, and it uses the second line. If only the
; left drive is there, it gets the drive number 1. Thus GetDrv1 changes each drive number to that of
; the physical drive with the table driveXlatII.
;
; VARIABLES. SonyVars, in low memory, points to a block of $130 bytes. Most routines have it in A1,
; and D1 has the offset of the variables of the current drive in it.
;
;     0      the address of the DCE              $D0    the registers during a wait
;     4      the VBL task                        $F4    the address of the tag buffer
;     $12    the number of the current drive     $100   the track cache, 18 bytes
;     $19    active: the driver has a request    $118   the task of the Time Manager
;     $22    sectMap, see below                  $12A   driveXlatII
;     $4A    drives 1 and 2, 66 bytes for each
;
; The variables of a drive start with these fields:
;
;     0      the track of the head, or a negative number if it is not known
;     2      $FF = the disk is write-protected
;     3      diskInPlace: 0 = no disk, 1 = a new disk, 2 = the driver used it, negative = the drive
;            ejected a disk a short time before
;     4      installed: $FF = there is no such drive
;     5      $FF = the drive has 2 heads
;     6      the element of the drive queue, 12 bytes
;     $12    twoSideFmt: $FF = the disk has 2 sides
;     $13    newIntf
;     $14    the number of errors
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
; Thus a routine that waits keeps its return address in a register, and not on the stack. The times
; are in units of 100 microseconds, but the shortest wait is 1 ms. The format or verify of a disk
; waits in a loop (SyncCall), and returns only at its end.
;
; INTERRUPTS. The bytes of a sector come each 16 microseconds. Thus the interrupts are off while the
; driver looks for an address mark and moves the data. During this time it also reads channel A of
; the SCC, the modem port, and puts these bytes on the stack. EmptyPD gives them to the serial
; driver through PollProc, or removes them if PollProc is 0. Thus these routines keep their return
; address in DskRtnAdr.
;
; ERRORS. After a bad address mark or bad data, a read tries again with the next sector. At the 9th
; error on a track, DoRecal moves the head to track 0, and the driver starts this track again. After
; 9 more errors, the request ends. A write goes to DoRecal at the first error, and ends at the
; second one. A failed seek, an incorrect track and 65 sectors without use also go to DoRecal.
;
; THE TRACK CACHE. It has a maximum of 12 sectors, all of one track. The start code sets it on with
; control call 9. On the last track of a synchronous read, sectors go by that the request does not
; use. OnTrack reads them into the cache, until the request is complete. The next read of these
; sectors gets them from the cache. But the driver starts the motor before it examines the cache. A
; write removes its sectors from the cache, if the cache is on. An eject or a Recal of the same
; drive makes the cache empty. A read-verify does not use it.
;
; FORMAT. CtlFormat makes 2 sides if the drive has 2 heads and csParam is not 1. FormatTrack writes
; one side without a stop, and then measures the space between the last sector and the first one. If
; it is too small, the routine writes the side again with less space between the sectors.
;
; THE VBL TASK. DiskVBLTask operates 2 times in a second, but not while active is set. It stops the
; motor. When no motor waits for its stop, the task looks for a new disk in each drive that has
; none, and for the eject signal in the others. It tells the programs of the 2 with a disk event.
;
; VECTORS. DiskOpen writes 16 vectors into low memory, from jFigTrkSpd ($0222) to $025A, and
; jDiskSel ($0B40). They have the addresses of 14 routines and of the table Nibl. The driver calls
; most of these routines through the vectors, for example jtRdData through jRdData. A patch or a
; copy protection program can put its routine there. If jRdData has a different routine, OnTrack
; does not fill the cache. Three vectors stay from the drivers that control the speed. The routine
; at jFigTrkSpd gives only an error, and the one at jMakeSpdTbl only waits 0.8 seconds. The vector
; jSetSpeed has the address of the table InitDskTbl, which is not code. This ROM does not call it.
;
; ICONS. The module has 4 icons with masks: a disk, an external drive, the left drive and the right
; drive. DrvTbl gives 2 of them for each drive. No code uses the icon of the external drive.
;
; FAULTS. DiskClose, DiskOpen, jtControl, ctlTrkCache, CkDrvNum, jtDiskPrime, EmptyPD, jtWakeUp,
; SetIWMMode, Check4Disk, CkEjSw, jtWrData, SpdSeek, FormatTrack, CtlVerify and FmtVerSeek have
; faults.

        DC.L      $C00018E4,$000000CC
_DRVR_4_.Sony:
        DC.W      $4F00                         ; drvrFlags: lock the driver. It can read, write, and do control and status calls
        DC.W      0,0,0                         ; no periodic calls, no events, no menu
        DC.W      DiskOpen-_DRVR_4_.Sony        ; open
        DC.W      DiskPrime-_DRVR_4_.Sony       ; prime: read and write
        DC.W      DiskControl-_DRVR_4_.Sony     ; control
        DC.W      DiskStatus-_DRVR_4_.Sony      ; status
        DC.W      DiskClose-_DRVR_4_.Sony       ; close
        DC.B      5,'.Sony'

;---------------------------------------------------------------------------------------------------
; DiskClose                                                                                 $02D744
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
        DC.W      jtFigTrkSpd-InitDskTbl        ; jFigTrkSpd: measure the speed of the disk. Here it only gives an error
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
        DC.W      jtMakeSpdTbl-InitDskTbl       ; jMakeSpdTbl: make the speed table of a drive. Here it only waits
        DC.W      AdrDisk-InitDskTbl            ; jAdrDisk: select a signal of the drive
        ; A fault: this machine has no routine for the speed, and the offset is 0. Thus the vector
        ; points to this table, and a program that calls through jSetSpeed executes data. No code of
        ; the ROM uses the vector. A later version of the driver lets it point to an RTS
        ; (Sony.a:117-122).
        DC.W      0                             ; jSetSpeed: set the speed for a track
        DC.W      Nibl-InitDskTbl               ; the table that changes 6 bits to a disk byte
        ; This one is for $0B40.
        DC.W      jtDiskSel-InitDskTbl          ; jDiskSel: select a drive
InitParams:
        ; The initial values for SonyVars, from readErrInit to ejectWait. Byte 2 of each
        ; pair is the counter. The unit of most times is 100 microseconds.
        DC.B      8,0                           ; readErrInit: after 8 new tries to read, move the head to track 0
        DC.B      2,0                           ; recalInit: at the 2nd such problem on a track, stop with an error
        DC.B      64,0                          ; wrgSectInit: let 64 incorrect sectors go by
        DC.B      8,0                           ; badSpdInit: 8 tries for the speed of a 400K drive. No code reads the counter
        DC.W      0                             ; command
        DC.W      kHdSetTime                    ; headSettle: 30 ms until the head is stable
        DC.W      kSpdChgTime                   ; spdChgTime: 150 ms for a change of speed. No code uses it
        DC.W      kPowerOn                      ; pwrOnTime: 400 ms until the motor has its speed
        DC.W      kRWPOff                       ; pwrOffTime: stop the motor after 5 VBL calls, 2.5 s
        DC.W      kSeekTime                     ; seekTime: 12 ms for one step of the head
        DC.W      kSectTime                     ; sectTime: 10 ms for one sector
        DC.W      kDskVBLTime                   ; dskVBLTime: 30 ticks
        DC.W      kEjectTime                    ; ejectTime: 750 ms
        DC.L      kCkDelta                      ; ckDelta: 14400 ticks, 4 minutes between 2 measurements of the speed. No code uses it
        DC.B      kEjectWait,0                  ; ejectWait: after an eject, the first 3 VBL calls do not look for a disk, the 4th does

;---------------------------------------------------------------------------------------------------
; DispSetUp                                                                                 $02D788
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
; DiskOpen                                                                                  $02D796
;
; The open routine of .Sony. It makes the variables of the driver (SonyVars), writes the RAM vectors
; and starts the VBL task. Then it puts each drive that it finds into the drive queue.
;
; The Mac II has 1 or 2 internal drives and no connector for an external one. Each drive that is
; there gets the next number. If only physical drive 2 is there, it gets the number 1. For this, 2
; entries of the table driveXlatII change places.
;
; The driver has no code for the HD20 or for the speed of a 400K drive. But some routines look at
; newIntf, and have a different wait for a drive that is not an 800K drive.
;
; The routine does not examine if the memory for SonyVars is available. Without it, A0 is 0, and the
; variables go to address 0 and up. $2A is a part of the A-line vector there. Thus the next trap
; goes to an incorrect address.
;
; In:    A1.L  the device control entry (DCE) of .Sony
; Out:   D0.L  0
; Uses:  D0-D3, D5, A0-A2
; Name:  Apple, Sony.a:253
; Apple: Drivers/Sony/Sony.a:253-429 (later: also for the SWIM)
;---------------------------------------------------------------------------------------------------
DiskOpen:
        MOVE.L    #sonyVarsSizeII,D0
        _NewPtrSysClear
        MOVE.L    A0,SonyVars
        MOVE.L    A1,(A0)                       ; diskUnitPtr: the DCE
        MOVE.B    #1,dCtlQueue+1(A1)            ; the version of the driver: 1
        ST        active(A0)                    ; the VBL task must not operate at this time
        ; Start the table of drive numbers with 0, 1, 2: no changes.
        LEA       driveXlatII(A0),A2
        MOVEQ     #0,D0
DiskOpen.xlat:
        MOVE.W    D0,(A2)+
        ADDQ.W    #1,D0
        CMPI.W    #lastDrvNumII,D0
        BLE.S     DiskOpen.xlat
        MOVEA.L   A0,A2                         ; A2 = SonyVars, for the next steps
        ; Write the RAM vectors.
        LEA       InitDskTbl(PC),A0
        LEA       jFigTrkSpd,A1
        MOVEQ     #$E,D1                        ; 15 vectors
        MOVE.L    A0,D0                         ; the offsets are from the start of the table
        BSR.S     DispSetUp
        LEA       jDiskSel,A1
        MOVEQ     #0,D1                         ; 1 vector. A0 is at its offset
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
        LEA       timeQElII(A2),A0              ; the timer for all the waits of the driver
        _InsTime
        MOVEA.L   SonyVars,A1
        ; Look for each drive. D2 = number of the physical drive. D5 = the number that the next
        ; drive gets in the drive queue.
        MOVEQ     #1,D2
        MOVE.L    D2,D5
ChkConnect:
        MOVE.W    D2,drive(A1)
        BSR.W     GetDrive                      ; A1 + D1 = the variables of this drive
        ST        installed(A1,D1.W)            ; start with: there is no drive
        BSR.W     DiskSelect
        MOVEQ     #drvExstAdr,D0
        BSR.W     AdrAndSense
        BMI.S     ChkNextDrive                  ; no drive
        MOVEQ     #sidesAdr,D0
        BSR.W     AdrAndSense
        SMI       sides(A1,D1.W)                ; $FF: the drive has 2 heads
ChkNewIntf:
        ; ChkNewIntf: does the drive have the new interface (the 800K drive)? Such a drive controls
        ;             its speed, and its /READY signal shows when it can operate.
        MOVEQ     #newIntfAdr,D0
        BSR.W     AdrAndSense
        SMI       newIntf(A1,D1.W)              ; $FF: the new interface
        MOVEQ     #dskRfN,D3
AddSonyDrive:
        ; AddSonyDrive: put the drive into the drive queue. D1 = offset of its variables, D2 =
        ; number of the physical drive, D3 = reference number, D5 = the number for the drive queue.
        LEA       driveXlatII(A1),A1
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
        CMPI.W    #lastDrvNumII,D2
        BLE.S     ChkConnect
        CLR.B     active(A1)                    ; the VBL task can operate
        MOVEQ     #0,D0
        RTS
DiskCtlErr:
        MOVEQ     #controlErr,D0
DiskDone:
        ; The end of each call. D0 is the result. The routine goes to jIODone, with the DCE in A1.
        ; Control, status, read and write all come here.
        TST.W     D0
        BEQ.S     DiskOpen.noErr                ; no error: keep the last error
        MOVE.W    D0,DskErr
DiskOpen.noErr:
        MOVEA.L   SonyVars,A1
        CLR.B     active(A1)
        MOVEA.L   (A1),A1                       ; diskUnitPtr: the DCE
        MOVE.L    JIODone,-(SP)
        RTS
CtlTbl:
        ; The control calls: csCode, offset of the routine.
        DC.W      killCode,ctlKillIO-CtlTbl
        DC.W      verifyCC,ctlSonyVer-CtlTbl
        DC.W      formatCC,ctlSonyFmt-CtlTbl
        DC.W      ejectCode,ctlSonyEjc-CtlTbl
        DC.W      tagBufCC,ctlTagBuf-CtlTbl
        DC.W      tCacheCC,ctlTrkCache-CtlTbl
        DC.W      iconCC,ctlPhysIcon-CtlTbl
        DC.W      iconLogCC,ctlLogIcon-CtlTbl
        DC.W      infoCC,ctlDrvInfo-CtlTbl
        DC.W      0                             ; the end

;---------------------------------------------------------------------------------------------------
; DiskControl                                                                               $02D8C4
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
; jtControl                                                                                 $02D8CA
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
        ADDA.W    (A3),A4
        TST.W     D0                            ; the flags for the routine
CtlJump:
        JMP       (A4)
jtControl.skip:
        ADDQ.W    #4,A3
        BRA.S     jtControl.next
jtControl.unknown:
        MOVEQ     #controlErr,D0
        BRA.S     DiskDone
ctlKillIO:
        ; KillIO: the driver cannot stop a request. There is a fault here. DiskDone goes to IODone,
        ;         and IODone completes the first request of the queue with -1 and starts the next
        ;         one. But the timer continues the work of the first request. If the queue is then
        ;         empty, OnTrack adds 512 to the A-line vector at $28. A second request has
        ;         incorrect counts only if the timer interrupt comes before its first wait.
        ; The .Sony drivers of 1985 and 1986 return with an RTS here, as the other drivers of this
        ; ROM do. The 1994 version has the same fault (Sony.a:553).
        MOVEQ     #-1,D0
        BRA.S     DiskDone
ctlSonyFmt:
        ; Format a floppy disk, or examine its data.
        BNE.S     DiskDone                      ; no drive
        BRA.W     CtlFormat
ctlSonyVer:
        BNE.S     DiskDone                      ; no drive
        BRA.W     CtlVerify
ctlTagBuf:
        MOVE.L    csParam(A0),tagBufPtrII(A1)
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
        TST.L     tcBufferII(A1)
        BNE.S     jtControl.ctlTCEnb            ; there is one
        ; Only for a machine with sufficient memory. The word at MemTop is the high word of the
        ; address. Thus the limit is $30000: a 128K machine gets no cache.
        CMPI.W    #2,MemTop
        BLE.S     jtControl.ctlTCEnb            ; not sufficient memory
        MOVE.L    #tcEntry*maxGCRSectors,D0
        _NewPtrSysClear
        BNE.S     jtControl.ctlTCEnb            ; no memory: no cache and no error
        MOVE.L    A0,tcBufferII(A1)
        CLR.W     tcDriveII(A1)                 ; the cache is empty
        ; A fault: the data of the cache stays while it is off, and a write then does not remove its
        ; sectors. If the cache is on again, the next read of them gets the old data.
jtControl.ctlTCEnb:
        TST.L     tcBufferII(A1)
        SNE       tcInstalledII(A1)
        BEQ.S     jtControl.good                ; no buffer: always off
        TST.B     D1
        SNE       tcInstalledII(A1)
jtControl.good:
        MOVEQ     #0,D0
        BRA.W     DiskDone

;---------------------------------------------------------------------------------------------------
; TCdispose                                                                                 $02D95E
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
        MOVE.L    tcBufferII(A1),D0
        BEQ.S     TCdispose.exit
        MOVEA.L   D0,A0
        _GetPtrSize
        MOVE.L    D0,(SP)
        _DisposPtr
        CLR.L     tcBufferII(A1)
        CLR.B     tcInstalledII(A1)
TCdispose.exit:
        MOVE.L    (SP)+,D0
        RTS
ctlSonyEjc:
        ; The control call eject for a floppy disk (Sony.a:623-719). It first stops the motor and
        ; waits. Then it sets the strobe line LSTRB while the address of the eject signal is on the
        ; control lines.
        ; The head stays on its track. A patch of System 6.0.4 first moves it to track 40. Most of
        ; the 800K drives that came back for repair had damage to the head. There is less damage if
        ; the head moves to the inner tracks (SonyPatches.a:6-8).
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
        MOVE.W    ejectTime(A1),D0              ; for a 400K drive, which this machine cannot use: keep LSTRB on for 750 ms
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

;---------------------------------------------------------------------------------------------------
; DiskStatus                                                                                $02D9DC
;
; The status routine of .Sony. It knows only call 8: it gives a copy of the first 22 bytes of the
; variables of the drive. These are the track, the flags for write protection, disk and sides, the
; drive queue element, 2 flags and the error count.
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
; CkDrvNum                                                                                  $02DA00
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
        CMPI.W    #lastDrvNumII,D0
        BGT.S     CkDrvNum.bad
        MOVE.W    drive(A1),lastDriveII(A1)     ; the drive that the driver or its VBL task used last
        MOVE.W    D0,drive(A1)
        BSR.W     GetDrv1
        MOVEQ     #0,D0
        RTS
CkDrvNum.bad:
        MOVEQ     #nsDrvErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DiskPrime                                                                                 $02DA2A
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
; jtDiskPrime                                                                               $02DA30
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
; Apple: Drivers/Sony/SonyRWT.a:156-207 (later: also for the SWIM)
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
PrepNewDisk:
        BSR.W     FastPower                     ; motor on. If it was off, an 800K drive waits for /READY
        BSR.W     Recal                         ; the head to track 0
        BMI.S     jtDiskPrime.DskImmOff
        BSR.W     MakeSpdTbl                    ; 0.8 s of delay, until the disk sits correctly
        BNE.S     jtDiskPrime.DskImmOff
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
        BEQ.S     jtDiskPrime.RWPower
        MOVE.W    BufTgFBkNum,firstFSeq(A1)     ; the tags of a write have the number of the block in the file: this is the first one
        TST.B     writeProt(A1,D1.W)
        BPL.S     jtDiskPrime.RWPower
        MOVEQ     #wPrErr,D0
DskRWOff:
        ; The ends of a request. After a usual request, the motor stops after 2.5 seconds. Thus the
        ; next request does not have to wait for it. After an error of Recal or
        ; MakeSpdTbl for a new disk, it stops immediately.
        MOVE.W    pwrOffTime(A1),D2
        BRA.S     POffExit
jtDiskPrime.DskImmOff:
        MOVEQ     #0,D2                         ; stop the motor without a delay
POffExit:
        MOVE.W    D0,-(SP)                      ; keep the result
        MOVE.W    D2,D0
        BSR.W     PowerDown
        MOVE.W    (SP)+,D0
DiskErr:
        ANDI.W    #$F8FF,SR                     ; interrupts on
        BRA.W     DiskDone
jtDiskPrime.RWPower:
        MOVE.W    track(A1,D1.W),D6             ; without use here. In the SE, SetSpeed gets this track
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
        BEQ.S     jtDiskPrime.sides
        MOVEQ     #1,D4                         ; 1: with 2 sides. The shifts below multiply by 2
jtDiskPrime.sides:
        MOVEQ     #$64,D2
        LSL.W     #3,D2
        LSL.W     D4,D2                         ; D2 = 800 or 1600 blocks
        CMP.L     D2,D0                         ; is the block on the disk?
        BLT.S     jtDiskPrime.NxtClass
jtDiskPrime.DskParmErr:
        MOVEQ     #paramErr,D0
jtDiskPrime.ToDRWOff:
        BRA.S     DskRWOff
        ; A disk has 5 speed classes of 16 tracks, with 12, 11, 10, 9 and 8 sectors on each track.
        ; Start with the last class and go down to the class that has the block.
jtDiskPrime.NxtClass:
        MOVEQ     #7,D3                         ; 7 * 16 blocks, one sector less than the last class
        LSL.W     #4,D3
        LSL.W     D4,D3
        MOVEQ     #$10,D5                       ; one more sector on each track gives 16 more blocks
        LSL.W     D4,D5
jtDiskPrime.nextClass:
        ADD.W     D5,D3                         ; D3 = number of blocks in this class
        SUB.L     D3,D2                         ; D2 = its first block
        CMP.L     D2,D0
        BLT.S     jtDiskPrime.nextClass         ; the block is in a lower class
        ; Go up through the tracks of this class. D5 counts them.
jtDiskPrime.NxtTrack:
        LSR.W     #4,D3                         ; D3 = blocks for one position of the head
        MOVEQ     #-1,D5
jtDiskPrime.nextTrack:
        ADD.W     D3,D2
        ADDQ.W    #1,D5
        CMP.W     D2,D0
        BGE.S     jtDiskPrime.nextTrack
        LSR.W     D4,D3                         ; D3 = sectors on one track and side
        MOVEQ     #$C,D6
        SUB.W     D3,D6                         ; 12 sectors: class 0, 8 sectors: class 4
        LSL.W     #4,D6                         ; 16 tracks in each class
        ADD.W     D6,D5                         ; D5 = the track
        MOVE.L    D4,D6                         ; D6 = side 1, if the disk has 2 sides
        SUB.W     D3,D2                         ; D2 = the first block of the last side
        CMP.L     D2,D0
        BGE.S     jtDiskPrime.gtResume          ; the block is on that side
        SUB.W     D3,D2                         ; the other side
        MOVEQ     #0,D6                         ; side 0
jtDiskPrime.gtResume:
        TST.B     D6                            ; is it side 1?
        BEQ.S     jtDiskPrime.place
        BSET      #$B,D5                        ; bit 11 of the track number is the side
        TST.B     sides(A1,D1.W)
        BNE.S     jtDiskPrime.place
        MOVEQ     #twoSideErr,D0                ; a disk with 2 sides in a drive with one head
        BRA.S     jtDiskPrime.ToDRWOff
jtDiskPrime.place:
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
        BEQ.S     jtDiskPrime.DskParmErr
        CMP.W     D5,D3
        SLT       D6                            ; D6 = $FF: the request continues on the next track
        BLE.S     jtDiskPrime.map
        MOVE.W    D5,D3                         ; the request ends on this track
        ; Make a map with one bit for each necessary sector. The disk turns all the time, thus the
        ; driver takes the sectors in the sequence in which they come.
jtDiskPrime.map:
        MOVEQ     #0,D5
        MOVE.W    D0,D4                         ; D4 = the first sector, for the cache
        MOVE.W    D3,-(SP)
jtDiskPrime.setBit:
        BSET      D0,D5
        ADDQ.W    #1,D0
        SUBQ.W    #1,D3
        BNE.S     jtDiskPrime.setBit
        MOVE.W    (SP)+,D3
        MOVE.L    D5,sectMap(A1)
        MOVEA.L   ioBuffer(A0),A3
        ADDA.L    D2,A3                         ; A3 = where the first sector goes in the buffer of the caller
        MOVE.L    A3,diskBuffer(A1)
        LSR.L     D7,D2
        MOVE.W    D2,fBlksDone(A1)              ; blocks before this track
        MOVE.B    recalInit(A1),recalCnt(A1)
        CLR.B     tcRdEnableII(A1)              ; do not put sectors into the cache at this time
        BSR.W     CheckRead
        BEQ.S     jtDiskPrime.readCache         ; a read
        BSR.W     CacheValid                    ; does the cache have this track?
        BNE.S     jtDiskPrime.toReSeek
        MOVE.L    D5,D0                         ; a write: remove the new sectors from the cache
        NOT.L     D0
        AND.L     D0,tcSectMapII(A1)
jtDiskPrime.toReSeek:
        BRA.W     ReSeek
jtDiskPrime.readCache:
        TST.B     DskVerify                     ; read-verify must read the disk
        BNE.S     jtDiskPrime.toReSeek
        BSR.W     CacheValid
        BNE.W     jtDiskPrime.rdCacheNV         ; the cache does not have this track
        MOVE.L    D5,D2
        AND.L     tcSectMapII(A1),D2            ; D2 = the necessary sectors that are in the cache
        BEQ.S     jtDiskPrime.rc_Cont           ; none
        MOVEQ     #2,D7
        ASL.L     #8,D7                         ; D7 = 512
        MOVE.W    D4,D0
        MULU.W    #tcEntry,D0
        MOVEA.L   tcBufferII(A1),A4
        ADDA.W    D0,A4                         ; A4 = the first sector in the cache: 12 bytes of tags, then 512 of data
        ; Move each sector from the cache to the caller.
jtDiskPrime.rc_Loop:
        BTST      D4,D2
        BEQ.S     jtDiskPrime.skip
        BCLR      D4,D5                         ; not necessary from the disk
        MOVEM.L   A0-A1,-(SP)
        TST.L     tagBufPtrII(A1)
        BEQ.S     jtDiskPrime.lowMem            ; no tag buffer
        MOVE.W    D4,D0
        SUB.W     firstSect(A1),D0
        ADD.W     fBlksDone(A1),D0              ; number of the block in this request
        MULU.W    #tcEntry-512,D0
        MOVEA.L   tagBufPtrII(A1),A1
        ADDA.L    D0,A1
        BRA.S     jtDiskPrime.moveTags
jtDiskPrime.lowMem:
        LEA       BufTgFNum,A1
jtDiskPrime.moveTags:
        MOVEA.L   A4,A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   A3,A1
        MOVE.L    D7,D0
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        ADDQ.W    #1,tcNumUsedII(A1)
        ADD.L     D7,dCtlPosition(A2)
        ADD.L     D7,ioNumDone(A0)
jtDiskPrime.skip:
        ADDA.L    D7,A3
        ADDA.L    D7,A4
        ADDA.W    #tcEntry-512,A4
        ADDQ.W    #1,D4
        SUBQ.W    #1,D3
        BNE.S     jtDiskPrime.rc_Loop
        MOVE.L    D5,sectMap(A1)
        BNE.S     jtDiskPrime.rc_Cont           ; some sectors must come from the disk
        MOVE.L    ioNumDone(A0),D0
        CMP.L     ioByteCount(A0),D0
        BLT.W     GetTrack                      ; go to the next track
        MOVEQ     #0,D0                         ; all done, and this track did not use the disk
        BRA.W     DskRWOff
jtDiskPrime.rc_Cont:
        BSR.S     TCRdEnbChk                    ; on the last track of a synchronous read, the cache gets the other sectors
        BRA.S     ReSeek
jtDiskPrime.rdCacheNV:
        BSR.S     TCRdEnbChk                    ; a different track is in the cache
        BNE.S     ReSeek                        ; do not use the cache
        MOVE.W    drive(A1),tcDriveII(A1)       ; start the cache for this track
        MOVE.W    sideTrack(A1),tcSideTrackII(A1)
        CLR.L     tcSectMapII(A1)               ; it has no sector
        BRA.S     ReSeek

;---------------------------------------------------------------------------------------------------
; TCRdEnbChk                                                                                $02DC50
;
; Calculates if the sectors that go by the head must go into the track cache. They do this only for
; a synchronous request, on its last track.
;
; In:    D6.B  0 = the request ends on this track
;        A1.L  SonyVars
; Out:   Z flag  1 = use the cache. tcRdEnableII has the same result
; Uses:  D6
; Name:  Apple, SonyRWT.a:534
; Apple: Drivers/Sony/SonyRWT.a:534-543
;---------------------------------------------------------------------------------------------------
TCRdEnbChk:
        TST.B     tcInstalledII(A1)
        BEQ.S     TCRdEnbChk.off                ; off or no cache
        BTST      #asyncTrpBit,command(A1)      ; bit 10 of the trap word. BTST uses it as bit 2 of the high byte
        BNE.S     TCRdEnbChk.set
        TST.B     D6
TCRdEnbChk.set:
        SEQ       tcRdEnableII(A1)              ; SEQ does not change the flags
        RTS
TCRdEnbChk.off:
        MOVEQ     #1,D6                         ; makes the Z flag 0
        BRA.S     TCRdEnbChk.set

;---------------------------------------------------------------------------------------------------
; CacheValid                                                                                $02DC6A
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
        TST.B     tcInstalledII(A1)
        BEQ.S     CacheValid.no
        MOVE.W    tcDriveII(A1),D0
        BEQ.S     CacheValid.no                 ; the cache is empty
        CMP.W     drive(A1),D0
        BNE.S     CacheValid.no
        MOVE.W    sideTrack(A1),D0
        SUB.W     tcSideTrackII(A1),D0
        BEQ.S     CacheValid.exit
CacheValid.no:
        MOVEQ     #-1,D0
CacheValid.exit:
        RTS
ReSeek:
        ; ReSeek goes to jtReSeek through the RAM vector.
        MOVE.L    jReSeek,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtReSeek                                                                                  $02DC90
;
; Moves the head to the track in sideTrack, and then reads or writes the necessary sectors of that
; track. The SE also has a test of the disk speed here, for a 400K drive. This ROM has only the
; counter badSpdCnt of that test.
;
; In:    A1.L  SonyVars: sideTrack, sectMap, firstSect, diskBuffer, fBlksDone
;        D1.W  offset of the variables of the drive
; Out:   none. The request continues with GetTrack or ends in DiskDone
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyRWT.a:581
; Apple: Drivers/Sony/SonyRWT.a:581-848
;---------------------------------------------------------------------------------------------------
jtReSeek:
        MOVE.B    badSpdInit(A1),badSpdCnt(A1)  ; no code reads this counter
jtReSeek.ReSeek1:
        MOVE.W    sideTrack(A1),D6
        BSR.W     Seek_Sony                     ; move the head
        BMI.S     jtReSeek.toDoRecal            ; error
        MOVE.B    readErrInit(A1),readErrCnt(A1)
        BRA.S     OnTrack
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
        MOVE.W    D2,curSectorII(A1)
        MOVE.W    D2,TagData                    ; WrData writes the sector number from here
        MOVE.L    sectMap(A1),D0
        BTST      D2,D0
        BNE.W     jtReSeek.OTSetUp              ; this sector is necessary
        TST.B     tcRdEnableII(A1)
        BEQ.W     WrgSectAdr
        MOVE.L    tcSectMapII(A1),D0
        BTST      D2,D0
        BNE.W     WrgSectAdr                    ; it is in the cache
        ; If a program has replaced the vector jRdData, do not use the cache. Copy protection does
        ; this (SonyRWT.a:654-656). The driver of 1986 has the cache, but not this test.
        LEA       jtRdData(PC),A0
        CMPA.L    jRdData,A0
        SNE       tcRdEnableII(A1)              ; $FF if there is a different routine, or 0. RdData sets the flag again below
        BNE.W     WrgSectAdr
        MOVE.W    D2,D1
        MULU.W    #tcEntry,D2
        MOVEA.L   tcBufferII(A1),A0
        ADDA.L    D2,A0
        ADDA.W    #tcEntry-512,A0               ; the data comes after the tags
        BSR.W     RdData                        ; read the data
        MOVEA.L   SonyVars,A1
        SPL       tcRdEnableII(A1)              ; after an error, no more cache for this track
        BMI.S     jtReSeek.polled               ; ignore the error: copy protection can make a bad sector (SonyRWT.a:679)
        ADDQ.W    #1,tcNumCachedII(A1)
        MOVE.W    curSectorII(A1),D2
        MOVEA.L   tcBufferII(A1),A0
        MOVE.W    D2,D1
        MULU.W    #tcEntry,D1
        ADDA.L    D1,A0
        LEA       BufTgFNum,A2                  ; the tags
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    tcSectMapII(A1),D4
        BSET      D2,D4                         ; the cache has this sector
        MOVE.L    D4,tcSectMapII(A1)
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
        MOVE.W    D1,tagBufOSII(A1)
        BSR.W     CheckRead
        BEQ.S     jtReSeek.OTRead               ; a read
        MOVE.L    tagBufPtrII(A1),D3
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
        MOVE.L    tagBufPtrII(A1),D0
        BEQ.S     jtReSeek.gotSect
        MOVEA.L   D0,A0
        ADDA.W    tagBufOSII(A1),A0
        LEA       BufTgFNum,A2                  ; also give the tags to the caller
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        MOVE.L    (A2)+,(A0)+
        ; The sector is done. Update the counts.
jtReSeek.gotSect:
        BSR.W     GetDrv1
        MOVE.L    sectMap(A1),D4
        MOVE.W    curSectorII(A1),D2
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
; CheckRead                                                                                 $02DE5E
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
; EmptyPD                                                                                   $02DE66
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
        MOVEM.L   D0/D2-D3/A0/A4,saveRegsII(A1)
        RTS                                     ; jump to PollProc
EmptyPD.afterProc:
        BSR.W     GetDrv1
        MOVEM.L   saveRegsII(A1),D0/D2-D3/A0/A4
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
        ADDQ.W    #1,diskErrsII(A1)             ; counts the errors of all drives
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
        BSR.W     MakeSpdTbl                    ; only a wait of 0.8 s in this ROM
        BPL.W     ReSeek
GiveUpRW:
        BRA.W     ToDskRWOff
        ; The offsets of the variables of each drive in SonyVars, for the physical drives 1 and 2.
DrvVarOS:
        DC.W      drive1                        ; the right drive
        DC.W      drive2                        ; the left drive
GetRDrive:
        ; GetRDrive. Dead code: no routine in this ROM uses it. It is the same as GetDrive, but the
        ; drive number in SonyVars is that of the physical drive (SonyUtil.a:200-204).
        MOVEA.L   IWM,A0
        MOVEA.L   VIA,A2
        BSR.S     GetDrv2
        MOVE.W    DrvVarOS-2(PC,D1.W),D1
        RTS

;---------------------------------------------------------------------------------------------------
; GetDrive                                                                                  $02DF0C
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
; GetDrv1                                                                                   $02DF14
;
; Finds the variables of the current drive. The table driveXlatII changes the drive number to the
; number of the physical drive. The table DrvVarOS then gives the offset.
;
; In:    SonyVars: drive
; Out:   A1.L  SonyVars
;        D1.W  offset of the variables of the drive
; Uses:  D1, A1
; Name:  Apple, SonyUtil.a:211
; Apple: Drivers/Sony/SonyUtil.a:211-215 (there without driveXlatII)
;---------------------------------------------------------------------------------------------------
GetDrv1:
        BSR.S     GetDrv2
        LEA       driveXlatII(A1),A1
        MOVE.W    0(A1,D1.W),D1                 ; the physical drive
        ADD.W     D1,D1
        MOVE.W    DrvVarOS-2(PC,D1.W),D1        ; -2, because drive 0 is not in the table
        MOVEA.L   SonyVars,A1
        RTS

;---------------------------------------------------------------------------------------------------
; GetDrv2                                                                                   $02DF2A
;
; Gets the number of the current drive as an offset into a table of words. A number above 2 becomes
; 2. In this ROM, no routine writes such a number.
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
        CMPI.W    #lastDrvNumII,D1
        BLE.S     GetDrv2.GetDrv3
        MOVE.W    #lastDrvNumII,D1
GetDrv2.GetDrv3:
        ADD.W     D1,D1
        RTS

;---------------------------------------------------------------------------------------------------
; AdrDisk                                                                                   $02DF40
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
; AdrAndSense                                                                               $02DF7A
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
Sense:
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR                      ; no interrupt while the IWM is in status mode
        TST.B     q6H(A0)                       ; status mode
        MOVE.B    q7L(A0),D0
        TST.B     q6L(A0)                       ; back to read mode
        MOVE.W    (SP)+,SR
        TST.B     D0                            ; the flags for the caller
        RTS

;---------------------------------------------------------------------------------------------------
; AdrAndStrb                                                                                $02DF94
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
; Pulse                                                                                     $02DF96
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
        ORI.W     #$700,SR                      ; no interrupt can make the pulse longer
        TST.B     ph3H(A0)
        NOP                                     ; the pulse must have a minimum length
        NOP
        TST.B     ph3L(A0)
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; Seek_Sony                                                                                 $02DFAC
;
; Moves the head of the current drive to a track. It continues in jtSeek through a RAM vector. In
; the SE, it also sets the speed.
;
; In:    D6.W  the track. The routine clears bit 11, the side
; Out:   see jtSeek. D6 is the track without the side
; Uses:  D0-D2, D5-D7, A0-A2, A4-A6
; Name:  Apple, SonyUtil.a:328 (Seek)
; Apple: Drivers/Sony/SonyUtil.a:328-331
;---------------------------------------------------------------------------------------------------
Seek_Sony:
        BCLR      #$B,D6
        MOVE.L    jSeek,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtSeek                                                                                    $02DFB6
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
        BEQ.S     jtSeek.SeekEnd1               ; the head is there: wait only for /READY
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
        BSR.S     AdrAndStrb                    ; send the direction
        MOVE.W    D7,track(A1,D1.W)
        MOVEQ     #stepLAdr,D0
        BSR.S     AdrAndSense
        BMI.S     jtSeek.doStep                 ; 1: the drive is ready for a step
        MOVEQ     #cantStepErr,D7
        BRA.S     jtSeek.SeekEnd
jtSeek.doStep:
        BSR.S     Pulse                         ; one step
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
        MOVE.W    wait(A1),D0                   ; always 0: no code in this driver writes a time there
        MOVEQ     #0,D2                         ; test /READY immediately
        BSR.W     WaitReady
        MOVE.W    D7,D0                         ; also sets the N flag
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; Wait100                                                                                   $02E016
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
; CheckNew                                                                                  $02E02A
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
; WaitReady                                                                                 $02E03C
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
; WakeUp                                                                                    $02E05E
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
; jtWakeUp                                                                                  $02E064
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
; WakeRet turns the interrupts on before its RTS, thus the timer interrupt can occur before that
; RTS. The shortest wait is 1 ms, but this code is much shorter. Thus this occurs only if
; a different interrupt routine uses the processor for the rest of the time. On the SE, a patch of
; Apple turns the interrupts off first (PatchSEROM.a:474-497).
;
; In:    D0.W  the time, in units of 100 microseconds
;        A1.L  SonyVars
; Out:   after the wait, D0.L = 0. A0-A2 and D1 are as from GetDrive
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:457
; Apple: Drivers/Sony/SonyUtil.a:441-460
;---------------------------------------------------------------------------------------------------
jtWakeUp:
        MOVEM.L   D3-D7/A3-A6,saveRegsII(A1)
        MOVE.L    (SP)+,DskRtnAdr
        BSR.S     WakeSetUp
        BRA.S     WakeRet                       ; to the end of WakeGo

;---------------------------------------------------------------------------------------------------
; WakeGo                                                                                    $02E072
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
        MOVEM.L   D3-D7/A3-A6,saveRegsII(A1)
        MOVE.L    (SP)+,DskRtnAdr
WakeRet:
        MOVEQ     #0,D0                         ; no error, for the Device Manager
        ANDI.W    #$F8FF,SR                     ; interrupts on. From here, the timer interrupt can occur
        RTS                                     ; to the caller of the caller

;---------------------------------------------------------------------------------------------------
; WakeSetUp                                                                                 $02E084
;
; Starts the timer for a wait. It also subtracts the time from wait in SonyVars, because the motor
; continues to change its speed during this wait.
;
; The drivers of 1985 and 1986 use timer 2 of the VIA directly, with 78 counts for each unit. There,
; the waits of 500 and 700 microseconds have their correct length. The Time Manager makes them 1 ms.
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
        LEA       timeQElII(A1),A0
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
; GoWakeIt                                                                                  $02E0BE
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
        MOVEM.L   saveRegsII(A1),D3-D7/A3-A6
        MOVEQ     #0,D0                         ; no error
        BSR.W     DskRtn                        ; jump to the address in DskRtnAdr
        MOVEM.L   (SP)+,D0-A6
        RTS

;---------------------------------------------------------------------------------------------------
; Recal                                                                                     $02E0D8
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
; jtRecal                                                                                   $02E0DE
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
; SetIWMMode                                                                                $02E12C
;
; Sets the mode register of the IWM for the Sony drives, if it is not correct. InitIWM sets
; the same mode at the start. The IWM accepts a new mode only while its drive enable is off.
; Thus the routine stops the drive, waits until the enable is off, writes the mode and reads it
; again. At the end it starts the drive. See the fault in jtRecal.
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
        MOVEQ     #8,D2
        SWAP      D2                            ; D2 = $80000 tries. The slower SE has $20000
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
; PowerDown                                                                                 $02E17E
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
        MOVE.W    drive(A1),timeOutDriveII(A1)
        RTS
PowerDown.stopIt:
        MOVEQ     #mtrOffAdr,D0                 ; the command to the drive
        BSR.W     AdrAndStrb
        TST.B     mtrOff(A0)                    ; and the enable line of the IWM
        RTS

;---------------------------------------------------------------------------------------------------
; InvalTrkCache                                                                             $02E19C
;
; Makes the track cache empty if it has a track of the current drive.
;
; In:    A1.L  SonyVars
; Uses:  D0
; Name:  Apple, SonyUtil.a:649
; Apple: Drivers/Sony/SonyUtil.a:649-654
;---------------------------------------------------------------------------------------------------
InvalTrkCache:
        MOVE.W    tcDriveII(A1),D0              ; the drive whose track is in the cache
        CMP.W     drive(A1),D0
        BNE.S     InvalTrkCache.exit
        CLR.W     tcDriveII(A1)
InvalTrkCache.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FastPower                                                                                 $02E1AC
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
; RWPowerUp                                                                                 $02E1B0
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
; DiskSelect                                                                                $02E1D0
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
; DiskSel1                                                                                  $02E1D4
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
; jtDiskSel                                                                                 $02E1DA
;
; Selects a drive. If a different drive waits for its motor to stop, the routine stops it
; immediately.
;
; The IWM has 2 enable lines. The first is for physical drive 1, and the second, which other
; machines use for an external drive, is for the second internal drive. Thus this machine has no
; selection bit in the VIA, as the SE has.
;
; In:    A0-A2, D1  as from GetDrive
; Out:   A1.L  SonyVars
; Uses:  D0, D1, A0-A2
; Name:  Apple, SonyUtil.a:735
; Apple: Drivers/Sony/SonyUtil.a:735-768
;---------------------------------------------------------------------------------------------------
jtDiskSel:
        TST.W     timeOut(A1)
        BEQ.S     jtDiskSel.select              ; no motor waits for its stop
        MOVE.W    timeOutDriveII(A1),D0
        CMP.W     drive(A1),D0
        BEQ.S     jtDiskSel.select              ; it is this drive: it can continue
        MOVEQ     #0,D0
        BSR.S     PowerDown
jtDiskSel.select:
        CLR.W     timeOut(A1)
        CMPI.W    #drive1,D1
        BNE.S     jtDiskSel.drive2              ; physical drive 2
        TST.B     intDrive(A0)
        TST.B     mtrOn(A0)
        RTS
        ; The second drive. Set all 4 control lines for the address drvExstAdr: CA0, CA1 and CA2 =
        ; 1, SEL = 0. The sequence is important if a drive is on in state 2, with only CA1 = 1. It
        ; then goes through state 6 to state 7, and not through the other states
        ; (SonyUtil.a:757-759).
jtDiskSel.drive2:
        TST.B     ph2H(A0)
        TST.B     ph1H(A0)
        TST.B     ph0H(A0)
        BCLR      #vHeadSel,vBufD(A2)
        TST.B     extDrive(A0)
        TST.B     mtrOn(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; MakeSpdTbl                                                                                $02E21E
;
; Goes to the routine at the RAM vector jMakeSpdTbl. In this ROM that is jtMakeSpdTbl, which only
; waits. The name comes from the 400K drive, which needs a table of speeds.
;
; In:    A1.L  SonyVars. The drive must turn
; Out:   D0.W  0. The condition codes agree with it
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:808
; Apple: Drivers/Sony/SonyUtil.a:808-809
;---------------------------------------------------------------------------------------------------
MakeSpdTbl:
        MOVE.L    jMakeSpdTbl,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtMakeSpdTbl                                                                              $02E224
;
; Waits 0.8 seconds until the disk sits correctly. A driver for a 400K drive makes its speed table
; here.
;
; In:    A1.L  SonyVars
; Out:   see jtWakeUp
; Uses:  D0-D2, A0-A2
; Name:  Apple, SonyUtil.a:811
;---------------------------------------------------------------------------------------------------
jtMakeSpdTbl:
        MOVE.W    #8000,D0                      ; 800 ms, in units of 100 microseconds
        BRA.W     WakeUp

;---------------------------------------------------------------------------------------------------
; FigTrkSpeed                                                                               $02E22C
;
; Goes to the routine at the RAM vector jFigTrkSpd. In this ROM that is jtFigTrkSpd, which gives an
; error. No routine of this ROM calls FigTrkSpeed.
;
; Out:   D0.L  -1. The condition codes agree with it
; Uses:  D0
; Name:  Apple, SonyUtil.a:833
; Apple: Drivers/Sony/SonyUtil.a:833-834
;---------------------------------------------------------------------------------------------------
FigTrkSpeed:
        MOVE.L    jFigTrkSpd,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; jtFigTrkSpd                                                                               $02E232
;
; Gives an error for programs that measure the speed of the disk through the vector jFigTrkSpd. In
; the SE, the routine at this vector measures the time of a quarter turn with the tach signal and a
; timer of the VIA.
;
; Out:   D0.L  -1, and N = 1
; Uses:  D0
; Name:  Apple, SonyUtil.a:836
;---------------------------------------------------------------------------------------------------
jtFigTrkSpd:
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DskRtn                                                                                    $02E236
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
; DiskVBLTask                                                                               $02E23E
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
        ORI.W     #$700,SR                      ; also prevents interrupts from the SCC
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
        CMPI.W    #lastDrvNumII,D3              ; the last drive
        BLE.S     DiskVBLTask.drive
        TST.B     mtrOff(A0)                    ; A0 = IWM, but not after an eject event of drive 2
DiskVBLTask.DiskVBLExit:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; Check4Disk                                                                                $02E27A
;
; Looks for a new disk in one drive, or for the eject signal if there is a disk. It tells the result
; to the application with a disk event. The low word of the event message is the drive number. The
; high word is 0 for a new disk and -1 for the eject signal.
;
; In:    D3.W  drive number, 1 or 2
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
Check4Disk.CkEject:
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
        MOVEQ     #dipAdr,D0
        BSR.W     AdrAndSense
        BMI.S     Check4Disk.CkExit             ; no disk
        BSR.S     CkEjSw                        ; removes an eject signal from before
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
; CkEjSw                                                                                    $02E2DA
;
; Reads the eject signal of the selected drive, and resets it in the drive if it is on.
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
        ; The table for the 3 routines below: 2 entries of 3 words, one for each physical drive. The
        ; first 2 words are offsets from DrvTbl. Drive 1 is the right one and drive 2 the left one,
        ; as their icons show. In the last word, the low byte is the type of the drive: 3 = 800K
        ; drive. The 8 in the high byte = second drive of this type (SonyIcon.a:160-191).
        DC.W      DisketteIcon-DrvTbl,Right6SlotIcon-DrvTbl,$0003 ; 1: icon of the disk, icon of the drive, type
        DC.W      DisketteIcon-DrvTbl,Left6SlotIcon-DrvTbl,$0803 ; 2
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
        ; SonyIcon.a:244). A fault: this call and the calls 22 and 23 ignore the error for a bad
        ; drive number. The variable drive then has the last drive, and the caller gets the data
        ; of that drive.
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
        NOP                                     ; no effect
CkEjSw.CtlParam:
        MOVE.L    D0,csParam(A0)
        MOVEQ     #noErr,D0
CkEjSw.ctlRet:
        BRA.W     DiskDone

;---------------------------------------------------------------------------------------------------
; getDrvTbl                                                                                 $02E32C
;
; Finds the entry of the current drive in DrvTbl. The driver can give a drive another number, thus
; the routine first gets the number of the physical drive from driveXlatII.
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
        CMPI.W    #lastDrvNumII,D0
        BGT.S     getDrvTbl.bad
        TST.B     installed(A1,D1.W)
        BMI.S     getDrvTbl.bad                 ; $FF: no such drive
        LSL.W     #1,D0                         ; 2 bytes for each number
        LEA       driveXlatII(A1),A3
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
        ; The icon of an external drive, to the right of a Macintosh. This machine has no such
        ; drive, and no entry of DrvTbl uses the icon.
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
        ; The icon of the left drive: the front of a Mac II, with an arrow below the left opening.
Left6SlotIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $903FC7F9                     ; #..#......########...########..#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80040001                     ; #............#.................#
        DC.L      $800E0001                     ; #...........###................#
        DC.L      $801F0001                     ; #..........#####...............#
        DC.L      $80040001                     ; #............#.................#
        DC.L      $80040001                     ; #............#.................#
        DC.L      $80040001                     ; #............#.................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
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
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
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
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.W      0                             ; an empty string
        ; The icon of the right drive.
Right6SlotIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $903FC7F9                     ; #..#......########...########..#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000081                     ; #.......................#......#
        DC.L      $800001C1                     ; #......................###.....#
        DC.L      $800003E1                     ; #.....................#####....#
        DC.L      $80000081                     ; #.......................#......#
        DC.L      $80000081                     ; #.......................#......#
        DC.L      $80000081                     ; #.......................#......#
        DC.L      $80000001                     ; #..............................#
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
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
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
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
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.W      0                             ; an empty string
AdrMks:
        ; The bytes that start and end an address mark. jtRdAddr gets this address in A2.
        DC.B      $D5,$AA,$96,$DE,$AA,$FF       ; start: D5 AA 96. End: DE AA. No code reads the FF

;---------------------------------------------------------------------------------------------------
; SetUpPoll                                                                                 $02E774
;
; Prepares the registers and the stack to collect serial data during disk access. The work is in the
; routine at the RAM vector jSetUpPoll. In this ROM that is jtSetUpPoll.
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
; jtSetUpPoll                                                                               $02E77A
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
        LEA       $50F04006,A6                  ; the data register of SCC channel A
        LEA       $50F01E00,A5                  ; port A of VIA1
        ORI.W     #$700,SR                      ; no interrupts
        MOVE.L    SP,PollStack
        ADD.L     D0,PollStack
        RTS

;---------------------------------------------------------------------------------------------------
; RdAddrSetup                                                                               $02E794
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
; RdAddr                                                                                    $02E7A8
;
; Reads the next address mark. The work is in the routine at the RAM vector jRdAddr. In this ROM that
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
; jtRdAddr                                                                                  $02E7B2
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
;                  before the mark -66 = no disk data, -67 = no mark, -69 = bad checksum, -70 = bad
;                  end of the mark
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
        MOVEQ     #0,D2
        MOVE.W    #$200,D2                      ; 4 times as many tries as in the SE, because the processor is faster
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
        MOVEQ     #0,D2                         ; the high byte must be 0, because the sector number is only a byte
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
; RdData                                                                                    $02E876
;
; Reads the data of a sector. The work is in the routine at the RAM vector jRdData. In this ROM that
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
; jtRdData                                                                                  $02E880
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
; All this occurs while the sector goes by, with 16 microseconds for each disk byte. The code does
; not test for illegal disk bytes in the data. The checksum finds them.
;
; In:    A0        buffer for 512 bytes
;        A1        DtaMks
;        A3        DNib - $96
;        A4        address of the IWM data register
;        A5, A6    as from jtSetUpPoll. Interrupts are off
;        DskVerify  0 = read, other = compare
; Out:   D0.W      0, or -71 = no data mark, -72 = bad checksum, -73 = bad end of the mark, -68 =
;                  the buffer has other data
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
        BNE.S     jtRdData.toDiff               ; this branch goes to the BNE at $02E9D8, because the error exit is too far away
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
DNib:
        ; The table from disk bytes to 6-bit values. The first entry is for the disk byte $96. $FF =
        ; not a legal disk byte. Nibl is the opposite table.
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
; SonyWrData                                                                                $02EACE
;
; Writes the data of a sector. The work is in the routine at the RAM vector jWrData. In this ROM that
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
; jtWrData                                                                                  $02EAD8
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
        ; The table from 6-bit values to disk bytes. Each disk byte has bit 7 = 1 and never more
        ; than 2 bits of value 0 in sequence, because the IWM finds the bit position from the 1
        ; bits. DNib is the opposite table.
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
CtlFormat:
        SUBA.W    #512,SP                       ; the marks of all sectors: 12 * 27 = 324 bytes of the 512
        MOVE.L    SP,diskBuffer(A1)
        TST.B     sides(A1,D1.W)                ; bit 7 = 1: a drive with 2 heads
        SMI       twoSided(A1)
        BPL.S     jtWrData.sides                ; a 400K drive has one side only
        CMPI.W    #1,csParam(A0)
        BNE.S     jtWrData.sides
        CLR.B     twoSided(A1)
jtWrData.sides:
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
jtWrData.copy:
        MOVEQ     #27-1,D1
        MOVEA.L   A1,A2
jtWrData.byte:
        MOVE.B    (A2)+,(A0)+
        DBF       D1,jtWrData.byte
        DBF       D0,jtWrData.copy
        BSR.W     GetDrv1
        CLR.W     sideTrack(A1)                 ; track 0
        ; Format the tracks, from 0 to 79.
jtWrData.TrackLoop:
        BSR.S     SpdSeek                       ; a seek
        BNE.S     FmtVerExit
        BSR.W     FormatTrack                   ; all sides
        BNE.S     FmtVerExit
        BSR.W     GetDrv1
        BCLR      #3,sideTrack(A1)              ; back to side 0
        ADDQ.W    #1,sideTrack(A1)
        CMPI.W    #80,sideTrack(A1)
        BLT.S     jtWrData.TrackLoop
        MOVEQ     #0,D0
FmtVerExit:
        ; The end of CtlFormat and CtlVerify.
        MOVE.W    pwrOffTime(A1),D2             ; the motor stops after this time
        ADDA.W    #512,SP                       ; release the buffer
        BRA.W     POffExit

;---------------------------------------------------------------------------------------------------
; SpdSeek                                                                                   $02ED00
;
; Moves the head to a track and waits until it is there. The driver of the SE also corrects the
; speed of a 400K drive here. This driver has only the counter badSpdCnt of that code.
;
; This routine has a bug. If the seek fails, it returns with the condition "not equal", but D0 is 0
; from the wait in FmtVerSeek. The error code is only in the variable track. Thus CtlFormat stops
; and tells its caller that all is correct. The drivers of 1985 and 1986 have the same bug.
;
; In:    A1    SonyVars. sideTrack = the track
; Out:   D0.W  0. The condition codes: Z = 1 if there is no error
; Uses:  D0-D2, D5-D7, A0-A2, A4-A6, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:220
; Apple: Drivers/Sony/SonyFormat.a:220-230, without the part for the speed
;---------------------------------------------------------------------------------------------------
SpdSeek:
        MOVE.B    badSpdInit(A1),badSpdCnt(A1)  ; no code reads this counter
SpdSeek.CkDrift:
        MOVE.W    sideTrack(A1),D6
        BSR.W     FmtVerSeek
        BSR.W     GetDrv1
        MOVE.W    0(A1,D1.W),D6                 ; the track, or a negative error code
        BMI.S     SpdSeekXit                    ; an error: D6 has the code, but D0 does not
SpdSeekOK:
        MOVEQ     #noErr,D0
SpdSeekXit:
        RTS

;---------------------------------------------------------------------------------------------------
; FormatTrack                                                                               $02ED1C
;
; Formats a track, on one side or on 2. After the write, it reads the first address mark that comes.
; That must be sector 0. The gap before it can have one sync group less than the others, but not 2.
; If there is too little gap, the last sector can overwrite the first one. The routine then
; decreases the number of sync groups and writes this side again. The gap can also be longer than
; necessary by 2 sync groups or more for each sector. Then the next side gets one sync group more
; before each sector.
;
; In:    A1    SonyVars. sideTrack = side 0 and the track, twoSided, gapSync = sync groups before
;              each sector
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
        ; and D2 below is 32 too small. The format starts with 7 in gapSync.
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
        MOVE.W    DskErr,D0                     ; D0 = 1468 (1500 for 9 or 10 sync groups) - number of bytes before the mark
        BMI.S     FormatTrack.DecrSn1           ; an error: try again with a smaller gap
        MOVE.L    #mustFindCt+4,D2
        SUB.W     D0,D2                         ; the number of disk bytes before the mark of sector 0, plus 36 (plus 4 for 9 or 10 sync groups)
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
; DoFormat                                                                                  $02EDB8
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
        ; 0.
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
; FillInMarks                                                                               $02EE94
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
CtlVerify:
        ; Control call 5: reads all sectors of a disk, from track 79 to track 0, to see if the
        ; format is good.
        ;
        ; There is a fault here. If the position of the head is not known, as for a new disk, the
        ; first seek stops at track 0. VerTrack does not compare the track. Thus the routine reads
        ; track 0 and not track 79, and gives no error for a bad track 79.
        SUBA.W    #512,SP                       ; a buffer for one sector
        MOVE.L    SP,diskBuffer(A1)
        BSR.W     FVPowerUp                     ; gives power to the motor and waits
        MOVEQ     #4,D2                         ; 5 speed classes
        MOVE.W    #$7F,D4                       ; sector map: 7 bits, but 8 after the next instructions
        MOVEQ     #79,D6
FillInMarks.NxtVClass:
        LSL.W     #1,D4                         ; one sector more for each class
        ADDQ.W    #1,D4
        MOVEQ     #$F,D3                        ; 16 tracks in a class
FillInMarks.NxtVTrk:
        MOVEM.L   D2-D6,-(SP)
        BSR.W     FmtVerSeek
        MOVEM.L   (SP)+,D2-D6
        BSR.W     GetDrv1
        MOVE.W    0(A1,D1.W),D0                 ; the track, or the error code of the seek
        BMI.S     FillInMarks.exit              ; the seek failed: D0 = the error code
        BSR.S     VerTrack
        BNE.S     FillInMarks.exit
        SUBQ.W    #1,D6
        DBF       D3,FillInMarks.NxtVTrk
        DBF       D2,FillInMarks.NxtVClass
FillInMarks.exit:
        BRA.W     FmtVerExit

;---------------------------------------------------------------------------------------------------
; VerTrack                                                                                  $02EF42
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
        ORI.W     #$700,SR                      ; no interrupts while the disk turns below the head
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
; toEmptyPD                                                                                 $02EFE0
;
; Saves the error code in DskErr and gives the collected serial data to its owner.
;
; In:    D0.W  error code
; Out:   SP    above the serial data
; Uses:  D1, A1, A4, and what the routine in PollProc changes, but not D0, D2, D3 and A0
; Name:  Apple, SonyFormat.a:720
; Apple: Drivers/Sony/SonyFormat.a:720-721
;---------------------------------------------------------------------------------------------------
toEmptyPD:
        MOVE.W    D0,DskErr
        BRA.W     EmptyPD

;---------------------------------------------------------------------------------------------------
; FmtVerSeek                                                                                $02EFE8
;
; Moves the head to a track and waits until it is there. The usual seek routine does not wait: it
; goes back to its caller, and a timer interrupt continues it. If the position of the head is not
; known, the head goes only to track 0.
;
; In:    D6.W  track
;        A1    SonyVars
; Out:   track(A1,D1.W) of the drive  the track, or a negative error code. D0 does not have the
;                                     error code
; Uses:  D0-D2, D5-D7, A0-A2, A4-A6, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:723
; Apple: Drivers/Sony/SonyFormat.a:723-733. That version uses the byte active as the flag
;---------------------------------------------------------------------------------------------------
FmtVerSeek:
        LEA       Seek_Sony(PC),A0
SyncCall:
        ; The call has one level more than usual. The seek takes its return address ($02EFFC) from
        ; the stack. At its first wait it returns to the next address, $02EFF2, and the loop starts.
        ; A timer interrupt continues the seek. At the end, the seek jumps to $02EFFC, which sets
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
; SyncCallGo                                                                                $02EFFA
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
; FVPowerUp                                                                                 $02F002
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
