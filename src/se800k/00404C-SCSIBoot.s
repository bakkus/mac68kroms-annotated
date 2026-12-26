; 00404C-SCSIBoot.s
; Start-up from SCSI disks, and the queue of the file calls (OS/SCSIMgr/SCSIBoot.a, OS/HFS/TFS.a)
; $00404C-$0044AE
;
; This module has 2 parts that have no relation. The first part, up to DoCksum, loads the drivers of
; the SCSI disks at the start. The second part, from TURBOFS, is the start of the file system: the
; trap _HFSDispatch and the queue of the file calls. The file system continues in 0044AE-TFS.s.
;
; SCSI DRIVERS. The ROM has no driver for SCSI disks. The driver is on each disk, and SCSIBoots
; loads it. FindStartupDevice (000C8E-StartSearch.s) causes a call of SCSIBoots before each cycle
; through the drives, because a disk can start slowly. SCSIDrvrs has a bit for each SCSI ID that
; SCSIBoots must ignore. These are the ID of the Macintosh, and each ID for which OpenIt found a
; driver in block 0, also if this driver did not start.
;
; ON THE DISK. OpenIt reads block 0 first. It has the signature 'ER', the block size, and a list of
; drivers with the first block and the length of each one. The partition map starts at block 1, with
; one block for each partition. OpenIt uses these fields of a map block:
;
;     0    the signature 'PM'            $10  the name of the partition
;     4    the number of map blocks      $30  the type of the partition
;     8    the first block               $60  the length of the driver in bytes
;     $C   the number of blocks          $74  the checksum of the driver
;
; OpenIt reads the driver into the system heap. If the map has an entry for this driver, the
; checksum must be correct. Then OpenIt finds the first partition of the type Apple_HFS, and calls
; the driver at its first byte. If block 1 has no 'PM', it calls the driver without these checks.
; The driver must add its drive to the drive queue, where FindStartupDevice looks for it.
;
; FILE CALLS. The file system does one call at a time. A file call starts with a BSR to FSQueue or
; FSQueueSync, which puts its parameter block into the queue at FSQHdr. When the call is the first
; one, FSAsync jumps to the code after that BSR. The address is in ioCmdAddr of the parameter block.
; Thus CmdDone can also do the same call again, with the next directory of the search path.
;
; A file call ends with a jump to CmdDone. This routine removes the call from the queue, writes
; ioResult, calls the completion routine, and starts the next call. A synchronous call waits in
; FSQueue until ioResult is 0 or negative. If its volume is not in a drive, FSQueue goes to the
; routine in DskSwtchHook. This is usually DSHook, which tells the user to insert the disk.
;
; FAULTS. OpenIt, SRead and CmdDone have faults.

;---------------------------------------------------------------------------------------------------
; SCSIBoots                                                                                 $00404C
;
; Loads the drivers of the SCSI disks, at start-up. The caller gives the SCSI IDs to try as bits.
; The start-up code can call this routine many times, until a disk is available. The routine does
; not load a driver again.
;
; The patches of the System file call this routine one more time, at .scsi, for all IDs but 0. For
; this call, the time limit of SCSISelect is not 250 ms. It is 5 ms in System 4.1, 4.2 and 4.3, and
; 25 ms in System 6.0.8. The call is for CD-ROM drives (PMAB295, PatchSEROM.a:5144-5180,
; SCSIMgrOld.a:92-94).
;
; Map:   SCSIBOOTS and SCSILOAD
; In:    D0.B  one bit for each SCSI ID to try
; Out:   D0.W  the bits of the IDs that have a driver, or that did not send data and can be
;        available after some time. If the driver of a disk did not start, its
;        bit is 0. If the routine ignores an ID, its bit does not change
;        CCR   from D0
; Uses:  D0
; Apple: OS/SCSIMgr/SCSIBoot.a:146-193, SCSILoad
;---------------------------------------------------------------------------------------------------
SCSIBoots:
SCSILOAD:
        BTST      #hwCbSCSI-8,HWCfgFlags
        BNE.S     SCSIBoots.scsi                ; this machine has a SCSI chip
        MOVEQ     #0,D0                         ; no chip: no IDs to try again
        RTS
SCSIBoots.scsi:
        MOVEM.L   D1-A6,-(SP)
        MOVE.B    D0,-(SP)                      ; keep the bits on the stack
        MOVEQ     #7,D5                         ; start at ID 7
SCSIBoots.nextID:
        BTST      D5,(SP)
        BEQ.S     SCSIBoots.skip                ; the caller does not want this ID
        BTST      D5,SCSIDrvrs
        BNE.S     SCSIBoots.skip                ; OpenIt found a driver for it before, or it is the ID of the Macintosh
        BSR.S     OpenIt
        BEQ.S     SCSIBoots.skip                ; it has a driver, or is not available: keep the bit
        BCLR      D5,(SP)                       ; no correct driver: do not try this ID again
SCSIBoots.skip:
        DBF       D5,SCSIBoots.nextID
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0                      ; D0 = the bits that stay
        MOVEM.L   (SP)+,D1-A6
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; OpenIt                                                                                    $004080
;
; Loads and starts the driver of one SCSI disk. Block 0 of the disk tells where the driver is. If
; the disk has a partition map, the routine also makes sure that the checksum of the driver is
; correct. Then it gives the map entry of the HFS partition to the driver.
;
; The driver gets D5 = the SCSI ID, A0 = the map entry, and D7 = sbData of block 0. But if DoCksum
; examined the driver, D7 has the last byte of the driver. Inside Macintosh gives a driver only D5,
; and it gives no function for sbData. Thus a driver that agrees with it does not use D7.
;
; The SCSI driver in the program Apple HD SC Setup 1.1 to 1.5 (1987) gives D7 to its start routine
; as an argument. That routine loads the argument into D0, but it does not use it. Then it puts a different
; value into D0. Thus D7 has no effect. The SCSI driver 7.3.5 (1988-1995) does not read the D7 of its
; caller.
;
; The SCSI driver of Storage Dimensions, on 4 Developer CDs of 1992, does not read this D7. It uses D5 and A0.
; The start code of the other drivers of Apple does not use this D7. The drivers of FWB, La Cie, Surf City
; and Transoft also do not use it.
;
; In:    D5.W  the SCSI ID
; Out:   D0.L  0 if the driver started, or if the disk did not give block 0. -1 if the disk has no
;        correct driver, or if the routine cannot load it
;        CCR   Z = 1 if D0 is 0. It comes from the last instruction before UNLK
; Uses:  D0-D4, D6, D7, A0-A3, and what the driver changes
; Apple: OS/SCSIMgr/SCSIBoot.a:218-410
; Doc:   Inside Macintosh: Devices (1994), page 4-11
; Name:  Apple, SCSIBoot.a:218
;---------------------------------------------------------------------------------------------------
OpenIt:
        ; The stack frame has a block of 512 bytes at (SP), and 4 longs:
        ;  -4(A6)   the first block of the driver
        ;  -8(A6)   the number of blocks of the driver
        ;  -$C(A6)  the number of blocks in the partition map
        ;  -$10(A6) the number of the current map block
        LINK.W    A6,#-$210
        MOVEA.L   SP,A2                         ; read into the stack frame
        MOVEQ     #0,D3                         ; block 0
        MOVEQ     #1,D2
        MOVE.W    #$200,D4                      ; 512 bytes
        BSR.W     SRead
        BNE.W     OpenIt.exitOK                 ; no data: the disk can be available after some time
        CMPI.W    #sbSigWord,(SP)
        BNE.S     OpenIt.exitBad                ; not a disk for a Macintosh
        MOVE.W    sbBlkSize(SP),D4              ; the size of a block on this disk
        MOVE.W    sbDrvCount(SP),D0
        BEQ.S     OpenIt.exitBad                ; no drivers on this disk
        LEA       sbDrvrs(SP),A0
        MOVE.L    sbData(SP),D7                 ; for the driver, but DoCksum changes D7
OpenIt.nextDriver:
        CMPI.W    #sbMac,ddType(A0)
        BEQ.S     OpenIt.foundDriver            ; a driver for the Macintosh operating system
        ADDQ.L    #ddLen,A0
        ; The count is a word, but this instruction subtracts from a long. A high word that is not 0
        ;   stops the loop only after the end of the list. But in this ROM the high word is 0 here:
        ;   SCSIComplete ends with D0 = 12, and SRead then changes only D0.W. The note of January
        ;   1987 in SCSIBoot.a:48 is about this change.
        SUBQ.L    #1,D0
        BNE.S     OpenIt.nextDriver
        BRA.S     OpenIt.exitBad                ; no driver for the Macintosh
OpenIt.foundDriver:
        BSET      D5,SCSIDrvrs                  ; do not load this ID again, also after an error
        MOVE.L    (A0),D3                       ; ddBlock: the first block of the driver
        MOVE.L    D3,DriverStart(A6)
        MOVEQ     #0,D2
        MOVE.W    ddSize(A0),D2
        MOVE.L    D2,DriverBlks(A6)
        MOVE.L    D4,D0                         ; D0 = the size in bytes
        MULU.W    D2,D0
        _NewPtrSys
        BNE.S     OpenIt.exitBad                ; not sufficient memory
        MOVEA.L   A0,A3                         ; A3 = the driver
        MOVEA.L   A0,A2
        BSR.W     SRead                         ; read the driver
        BNE.S     OpenIt.release
        MOVEQ     #1,D3                         ; block 1: the first block of the partition map
        MOVE.L    D3,CurMapBlk(A6)
        MOVEQ     #1,D2
        MOVE.W    #$200,D4                      ; 512 bytes
        MOVEA.L   SP,A2                         ; it replaces block 0 in the stack frame
        BSR.W     SRead
        BNE.S     OpenIt.release
        CMPI.W    #pdSigWord,(A2)
        BEQ.S     OpenIt.callDriver             ; this first type of map has no checksum: start the driver
        CMPI.W    #PMSigWord,(A2)
        BNE.S     OpenIt.callDriver             ; an unknown map: start the driver, which possibly knows it
        MOVE.L    pmMapBlkCnt(A2),D0
        MOVE.L    D0,MapCnt(A6)
        BRA.S     OpenIt.isDriver
OpenIt.callDriver:
        MOVEA.L   A2,A0                         ; A0 = the block of the map. D5 = the SCSI ID
        JSR       (A3)                          ; start the driver
OpenIt.exitOK:
        MOVEQ     #0,D0
        BRA.S     OpenIt.exit
OpenIt.release:
        MOVEA.L   A3,A0                         ; remove the driver from memory
        _DisposPtr
OpenIt.exitBad:
        MOVEQ     #-1,D0
OpenIt.exit:
        UNLK      A6
        RTS
        ; Step 1: find the map entry of the driver that block 0 gave. Its type is Apple_Driver, and
        ;         its name starts with Maci.
OpenIt.isDriver:
        CMPI.L    #'Appl',pmParType(A2)
        BNE.S     OpenIt.nextEntry
        CMPI.L    #'e_Dr',pmParType+4(A2)
        BNE.S     OpenIt.nextEntry
        CMPI.L    #'iver',pmParType+8(A2)
        BNE.S     OpenIt.nextEntry
        CMPI.L    #'Maci',pmPartName(A2)
        BNE.S     OpenIt.nextEntry
        MOVE.L    DriverStart(A6),D0
        CMP.L     pmPyPartStart(A2),D0
        BNE.S     OpenIt.nextEntry              ; a different driver
        MOVE.L    DriverBlks(A6),D0
        CMP.L     pmPartBlkCnt(A2),D0
        BNE.S     OpenIt.nextEntry
        MOVEA.L   A3,A0
        MOVE.L    pmBootSize(A2),D1
        BSR.W     DoCksum                       ; D0 = the checksum of the driver in memory
        CMP.L     pmBootCksum(A2),D0            ; the checksum in the map entry
        BEQ.S     OpenIt.findHFS                ; correct
        BRA.S     OpenIt.release                ; damaged: an incorrect driver can stop the start-up
OpenIt.nextEntry:
        ADDQ.L    #1,CurMapBlk(A6)
        MOVE.L    CurMapBlk(A6),D3
        CMP.L     MapCnt(A6),D3
        BHI.S     OpenIt.findHFS                ; no entry for the driver: accept it without a checksum
        MOVEQ     #1,D2
        MOVE.W    #$200,D4
        BSR.S     SRead
        BNE.S     OpenIt.nextEntry              ; read error: go to the next one
        CMPI.W    #PMSigWord,(A2)
        BNE.S     OpenIt.nextEntry
        BRA.S     OpenIt.isDriver
        ; Step 2: find the first partition of the type Apple_HFS. The driver gets its map entry.
OpenIt.findHFS:
        MOVEQ     #0,D0
        MOVE.L    D0,CurMapBlk(A6)
OpenIt.nextHFS:
        ADDQ.L    #1,CurMapBlk(A6)
        MOVE.L    CurMapBlk(A6),D3
        CMP.L     MapCnt(A6),D3
        BHI.W     OpenIt.release                ; no HFS partition: the driver has no use
        MOVEQ     #1,D2
        MOVE.W    #$200,D4
        BSR.S     SRead
        BNE.S     OpenIt.nextHFS                ; read error: go to the next one
        CMPI.W    #PMSigWord,(A2)
        BNE.S     OpenIt.nextHFS
        CMPI.L    #'Appl',pmParType(A2)
        BNE.S     OpenIt.nextHFS
        CMPI.L    #'e_HF',pmParType+4(A2)
        BNE.S     OpenIt.nextHFS
        CMPI.B    #'S',pmParType+8(A2)
        BNE.S     OpenIt.nextHFS
        BRA.W     OpenIt.callDriver             ; A2 = the map entry

;---------------------------------------------------------------------------------------------------
; SRead                                                                                     $0041D4
;
; Reads blocks from a SCSI disk, with the SCSI Manager. If the disk gives the status Check
; Condition, the routine tries one more time. Try 2 has 2 errors. It allocates its stack space
; again, but the end of the routine releases this space only one time. Thus the RTS finds the buffer
; pointer of try 1 as its return address, and the 68000 executes what is after the buffer. (SCSIRead
; adds the byte count to that pointer.) Also, the code multiplies the byte count by the block count
; again. The note of February 1987 in SCSIBoot.a:47 is about the correction of the stack. Try 2
; occurs only if SCSIRead had no error, SCSIComplete gave scComplPhaseErr, and the status is 2. Thus
; it is not frequent. If the disk sends its status and no data, SCSIRead gives scPhaseErr. Then the
; routine does not look at the status, and there is no try 2. The 1994 source looks at the status
; after that error too (SCSIBoot.a:481-482).
;
; In:    D2.W  number of blocks
;        D3.L  number of the first block
;        D4.W  size of a block
;        D5.W  the SCSI ID
;        A2.L  where to put the data
; Out:   D0.W  0, or the error of the SCSI Manager, or the status of the disk
;        CCR   from D0
;        D4.L  number of bytes
; Uses:  D0, D1, D3, D4, D6, A0, A1
; Apple: OS/SCSIMgr/SCSIBoot.a:420-519
; Name:  Apple, SCSIBoot.a:420
;---------------------------------------------------------------------------------------------------
SRead:
        MOVE.L    D7,-(SP)
        MOVEQ     #0,D7                         ; D7 = the error. Bit 31 is 1 for try 2
        ; Make the 6 bytes of the SCSI command Read: command, block number (3 bytes), number of
        ; blocks, 0.
SRead.try:
        LEA       Scratch8,A0
        MOVE.B    #8,(A0)+                      ; the command Read
        SWAP      D3
        ANDI.B    #$1F,D3                       ; only 5 bits of the high byte are for the block number
        MOVE.B    D3,(A0)+
        SWAP      D3
        MOVE.W    D3,(A0)+
        MOVE.B    D2,(A0)+                      ; a maximum of 255 blocks
        CLR.B     (A0)+
        MULU.W    D2,D4                         ; D4 = the number of bytes
        SUBA.W    #2*scSize,SP                  ; space for 2 transfer instructions
        MOVE.L    SP,D6
        SUBQ.L    #2,SP                         ; space for the result of each call
        MOVE.W    #scsiGet,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SRead.done                    ; a different program uses the SCSI port
        MOVE.W    D5,-(SP)
        MOVE.W    #scsiSelect,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.W     SRead.done                    ; no disk has this ID, or it is off
        PEA       Scratch8
        MOVE.W    #6,-(SP)                      ; the number of command bytes
        MOVE.W    #scsiCmd,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SRead.complete                ; error: but first complete the command
        ; Make 2 transfer instructions: scInc (read D4 bytes to A2), and scStop.
        MOVEA.L   D6,A0
        MOVE.W    #scInc,(A0)+
        MOVE.L    A2,(A0)+
        MOVE.L    D4,(A0)+
        MOVE.W    #scStop,(A0)
        MOVE.L    D6,-(SP)
        MOVE.W    #scsiRead,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
SRead.complete:
        PEA       Scratch8                      ; for the status byte
        PEA       Scratch8+2                    ; for the message byte
        MOVE.L    #oneSecTicks,-(SP)            ; wait for a maximum of 60 ticks
        MOVE.W    #scsiComplete,-(SP)
        _SCSIDispatch
        TST.W     D7
        BNE.S     SRead.done                    ; the command or the read had an error
        MOVE.W    (SP),D7
        ; The error scComplPhaseErr only tells that the disk had more bytes than 512. This is usual
        ; for disks with blocks of 532 bytes (SCSIBoot.a:484-490).
        CMPI.W    #scComplPhaseErr,D7
        BNE.S     SRead.done                    ; no error, or a different error
        MOVE.W    Scratch8,D7                   ; the status: SCSIComplete writes it as a word
        BEQ.S     SRead.done
        CMPI.W    #2,D7                         ; 2 = Check Condition
        BNE.S     SRead.done
        BSET      #$1F,D7                       ; was this try 2?
        BEQ.W     SRead.try                     ; no: try again. The stack space is not released
SRead.done:
        ADDA.W    #2*scSize+2,SP
        MOVE.W    D7,D0
        MOVE.L    (SP)+,D7
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DoCksum                                                                                   $00427C
;
; Calculates the checksum of a driver. The partition map has the same value. A result of 0 becomes
; $FFFF. Thus the value 0 does not occur.
;
; In:    A0.L  the data
;        D1.W  number of bytes. The routine does not use the high word
; Out:   D0.L  the checksum, 16 bits
; Uses:  D0, D1, D7, A0
; Apple: OS/SCSIMgr/SCSIBoot.a:531-545
;---------------------------------------------------------------------------------------------------
DoCksum:
        MOVEQ     #0,D0
        MOVEQ     #0,D7
        BRA.S     DoCksum.next                  ; for a length of 0
DoCksum.add:
        MOVE.B    (A0)+,D7
        ADD.W     D7,D0
        ROL.W     #1,D0                         ; the rotation makes the sequence of the bytes important
DoCksum.next:
        DBF       D1,DoCksum.add
        TST.W     D0
        BNE.S     DoCksum.done
        SUBQ.W    #1,D0                         ; 0 becomes $FFFF
DoCksum.done:
        RTS

;---------------------------------------------------------------------------------------------------
; TURBOFS                                                                                   $004294
;
; The trap _HFSDispatch ($A060). It goes to the routine for the selector in D0. These are the calls
; that HFS added.
;
; Map:   TURBOFS and TFSDISPATCH
; In:    D0.W  the selector, 0 to 17
;        D1.W  the trap word
;        A0.L  the parameter block
; Out:   D0.W  the result of the call, or -50 (paramErr) for an unknown selector
; Uses:  D0-D2, A0-A2, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFS.a:219-260, TFSDispatch, which has more selectors
;---------------------------------------------------------------------------------------------------
TURBOFS:
TFSDISPATCH:
        TST.W     D0
        BLT.S     TURBOFS.bad
        CMPI.W    #$11,D0
        BLS.S     TURBOFS.good
TURBOFS.bad:
        BSR.S     FSQueue                       ; wait for the file system, then return the error
        MOVEQ     #paramErr,D0
        BRA.W     CmdDone
TURBOFS.good:
        MOVE.W    D0,D2
        LEA       FSTrapTable(PC),A2
        ADD.W     D2,D2
        ADDA.W    0(A2,D2.W),A2                 ; the table has offsets from its start
FSTrapJump:
        JMP       (A2)
FSTrapTable:
        DC.W      FSControl-FSTrapTable         ; 0  wait for the file system, return its version
        DC.W      OPENWD-FSTrapTable            ;  1  OpenWD
        DC.W      CLOSEWD-FSTrapTable           ;  2  CloseWD
        DC.W      SETDIR-FSTrapTable            ;  3  set the default directory
        DC.W      GetDir-FSTrapTable            ;  4  get the default directory
        DC.W      TFMOVE-FSTrapTable            ;  5  CatMove
        DC.W      CreateDir-FSTrapTable         ;  6  DirCreate
        DC.W      GETWDINFO-FSTrapTable         ;  7  GetWDInfo
        DC.W      GetFCBInfo-FSTrapTable        ;  8  GetFCBInfo
        DC.W      GetCatInfo-FSTrapTable        ;  9  GetCatInfo
        DC.W      SetCatInfo-FSTrapTable        ; 10  SetCatInfo
        DC.W      SetVolInfo-FSTrapTable        ; 11  SetVInfo
        DC.W      SetPMSP-FSTrapTable           ; 12  set the search path (PMSP)
        DC.W      SetUpWDCB-FSTrapTable         ; 13  make a working directory, internal
        DC.W      SetupDef-FSTrapTable          ; 14  set the default volume and directory, internal
        DC.W      ReadWDCB-FSTrapTable          ; 15  read a working directory block, internal
        DC.W      LockRng-FSTrapTable           ; 16  LockRng
        DC.W      LockRng-FSTrapTable           ; 17  UnlockRng, the same code
FSControl:
        ; Selector 0. The completion routine of this call operates between 2 file calls. A program
        ; can then look at the data of the file system. But an interrupt can start a new call.
        BSR.S     FSQueue
        MOVE.L    #'1.2A',ioFSVrsn(A0)          ; the version of the file system
        MOVEQ     #0,D0
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; FSQueueSync                                                                               $0042E8
;
; The same as FSQueue, but always synchronous. A file call uses it if it must call the Memory
; Manager, which is not permitted at interrupt level.
;
; In:    the same as FSQueue
; Uses:  D0-D2, A1, A6, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFS.a:619-620
; Name:  Apple, TFS.a:619
;---------------------------------------------------------------------------------------------------
FSQueueSync:
        BCLR      #asyncTrpBit,D1

;---------------------------------------------------------------------------------------------------
; FSQueue                                                                                   $0042EC
;
; Puts a file call into the queue of the file system, because the file system does only one call at
; a time. Each file call starts with a BSR to this routine. The routine removes the return address
; from the stack and keeps it in ioCmdAddr. When the call is first in the queue, the file system
; jumps to that address, and the code after the BSR continues. All calls end with a jump to CmdDone.
; For a synchronous call, the routine waits for the result and returns to the caller of the trap.
; For an asynchronous call it returns before the result is known.
;
; In:    A0.L  the parameter block
;        D0.B  the selector, if the trap is _HFSDispatch
;        D1.W  the trap word
;        (SP).L  the address where the call continues
; Out:   to the caller of the trap: D0.L  the result, or 0 for an asynchronous call in the queue
; Uses:  D0-D2, A0, A1, A6, and what the routines in FSQueueHook and DskSwtchHook
;        change. FSAsync gives A6 back to the caller of the trap
; Apple: OS/HFS/TFS.a:659-704
; Name:  Apple, TFS.a:659
;---------------------------------------------------------------------------------------------------
FSQueue:
        MOVE.L    FSQueueHook,D2
        BLE.S     FSQueue.noHook
        MOVEA.L   D2,A1
        ; A program can look at each file call here. The hook of Apple for System 7 does not come back.
        ; It removes this return address and replaces FSQueue and FSAsync. For a synchronous call, it
        ; puts the address of a different routine into ioCmdAddr. When the call is the first in the
        ; queue, it puts the correct address back (OS/HFS/FileMgrHooks.a:69-109).
        JSR       (A1)
FSQueue.noHook:
        MOVE.W    #1,ioResult(A0)               ; 1 = in progress
        MOVE.W    D1,ioTrap(A0)
        CMPI.B    #$60,D1                       ; _HFSDispatch?
        BNE.S     FSQueue.queueIt
        ANDI.B    #$F,ioTrap(A0)                ; yes: keep the modifier bits of the trap
        MOVE.B    D0,ioTrap+1(A0)               ; the selector replaces $60
FSQueue.queueIt:
        MOVE.L    (SP)+,ioCmdAddr(A0)           ; the address where the call continues
        MOVE.W    #fsQType,qType(A0)
        BTST      #asyncTrpBit,D1
        BEQ.S     FSQueue.sync
        TST.B     FrcSync                       ; is a flag set that makes all calls synchronous?
        BEQ.S     FSAsync                       ; no: FSAsync returns to the caller of the trap
        BRA.S     FSQueue.syncCall
FSQueue.sync:
        CLR.L     ioCompletion(A0)              ; only asynchronous calls have a completion routine
FSQueue.syncCall:
        MOVE.L    A0,-(SP)
        BSR.S     FSAsync                       ; put it into the queue. If the queue was empty, this also does the call
        MOVEA.L   (SP)+,A0
FSQueue.wait:
        MOVE.W    ioResult(A0),D0               ; interrupts complete the call
        BGT.S     FSQueue.wait
        EXT.L     D0
        ; The volume is not in a drive. Tell the user to put the disk in, and then do the call
        ; again.
        CMPI.W    #volOffLinErr,D0
        BNE.S     FSQueue.exit
        MOVE.L    DskSwtchHook,-(SP)            ; the hook is on the stack: the RTS jumps to it
        BGT.S     FSQueue.exit
        ADDQ.W    #4,SP                         ; there is no hook
        BTST      #7,DSAlertRect                ; is the alert on the screen at this time?
        BNE.W     DSHook                        ; no: show the ROM's alert
FSQueue.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FSAsync                                                                                   $004354
;
; Adds a file call to the queue of the file system. If the file system is not busy, the routine also
; starts the call.
;
; It does not look at the SCSI bus or at the interrupt mask. A call from an interrupt routine can
; thus start while a different SCSI operation is not complete. A note in FileMgrPatches.a (2831-2904)
; tells that a SCSI driver cannot wait for the bus. In System 7, a call waits until the bus is free.
; An asynchronous call also waits until the interrupt mask is 0.
;
; In:    A0.L  the parameter block
; Out:   D0.L  0 if the call waits in the queue. If not, the result of the call
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/TFS.a:706-747
; Name:  Apple, TFS.a:706
;---------------------------------------------------------------------------------------------------
FSAsync:
        LEA       FSQHdr,A1
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        JSR       Enqueue(PC)                   ; put the call at the end of the queue
ToFSDispatch:
        ; CmdDone also comes here for the next call. The SR of the caller is on the stack.
        BSET      #0,FSBusy
        BEQ.S     FSAsync.start                 ; not busy: start the call
        MOVEQ     #0,D0                         ; busy: CmdDone starts this call when the others are complete
        MOVE.W    (SP)+,SR
        RTS
FSAsync.start:
        MOVE.W    (SP)+,SR
        MOVEA.L   FSQHead,A0
        MOVEA.L   ioCmdAddr(A0),A1
        MOVEM.L   D3-D7/A2-A6,-(SP)             ; the code of the call can change all registers
        MOVEA.L   PMSPPtr,A6
        CLR.W     PMSPIndx(A6)                  ; start at the first entry of the search path
        BTST      #asyncTrpBit,ioTrap(A0)
        SNE       FSCallAsync                   ; if the call is asynchronous, its disk input and output is too
        MOVEA.L   HFSStkTop,A6                  ; A6 = the stack of the file system, for data that stays during disk input and output
        JSR       (A1)                          ; continue the call. It ends in CmdDone
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
toDSFSErr:
        MOVEQ     #dsFSErr,D0                   ; there is an error in the queue: system error 27
        _SysError

;---------------------------------------------------------------------------------------------------
; CmdDone                                                                                   $0043A0
;
; The end of each file call. The routine removes the call from the queue, puts the result into the
; parameter block, and calls the completion routine. Then it starts the next call. But in 2
; conditions the call continues. If the result is "file not found", the call starts again with the
; next directory of the search path (PMSP, "Poor Man's Search Path"). If the volume is of an
; external file system, that system gets the call.
;
; In:    D0.W  the result: 0, a negative error, or a positive internal error
;        FSQHead  the parameter block of the call
; Out:   ioResult and D0.L  the result
; Uses:  D0-D2, A0, A1, and what the call, its completion routine and the hooks change
; Apple: OS/HFS/TFS.a:753-898
; Name:  Apple, TFS.a:753
;---------------------------------------------------------------------------------------------------
CmdDone:
        CLR.B     CacheFlag
        EXT.L     D0
        BLE.S     CmdDone.haveError             ; 0 or a usual error
        MOVE.W    D0,HFSDSErr                   ; keep the internal error code for debug work
        MOVEQ     #fsDSIntErr,D0                ; the caller sees only this code
CmdDone.haveError:
        MOVEA.L   FSQHead,A0
        CMPI.W    #fsQType,qType(A0)            ; is this a file call?
        BNE.S     toDSFSErr
        CMPI.W    #fnfErr,D0
        BNE.S     CmdDone.tryExt
        ; File not found. Use the search path, but not if the caller gave a directory.
        BTST      #HFSBit,ioTrap(A0)
        BEQ.S     CmdDone.tryPath               ; a call without a directory ID
        TST.L     ioDirID(A0)
        BNE.S     CmdDone.tryExt                ; the caller gave a directory
CmdDone.tryPath:
        BTST      #noPMSP,HFSFlags
        BNE.S     CmdDone.tryExt                ; the search path is off
        BTST      #skipPMSP,HFSFlags            ; the call does not want the search path
        BNE.S     CmdDone.tryExt
        ; A fault: for a name such as Disk:File, there is no new list, and PMSPIndx is 0. But the
        ; first entry has the offset 2. Thus the code reads the list of a previous call at incorrect
        ; positions. It can look for the file again, one time for each entry of that list. The
        ; result stays fnfErr.
        MOVEA.L   PMSPPtr,A1
        MOVEM.L   D1/A2,-(SP)
        MOVE.W    PMSPIndx(A1),D1               ; the last entry that the file system tried
CmdDone.nextEntry:
        ADDQ.W    #SPEntLen,D1
        CMP.W     (A1),D1                       ; the first word of the table is its length
        BGE.S     CmdDone.haveEntry             ; end of the table
        MOVE.W    SPVRefNum(A1,D1.W),D0         ; the volume or working directory of this entry
        BEQ.S     CmdDone.haveEntry             ; end of the entries
        BSR.W     GetVCBRfn                     ; A2 = the volume
        BNE.S     CmdDone.haveEntry
        MOVE.W    vcbDrvNum(A2),D0
        BLE.S     CmdDone.nextEntry             ; the volume is offline: use the next entry
CmdDone.haveEntry:
        MOVE.W    D1,PMSPIndx(A1)               ; the call uses this entry as its default directory
        MOVE.W    D1,D0
        MOVEM.L   (SP)+,D1/A2
        CMP.W     (A1),D0
        BGE.S     CmdDone.notFound              ; no more entries
        TST.W     SPVRefNum(A1,D0.W)
        BEQ.S     CmdDone.notFound
        MOVEQ     #0,D0                         ; make D0 as it was at the start of the call
        MOVE.B    ioTrap+1(A0),D0
        MOVEA.L   ioCmdAddr(A0),A1
        JMP       (A1)                          ; do the call again
CmdDone.notFound:
        MOVEQ     #fnfErr,D0
CmdDone.tryExt:
        BCLR      #skipPMSP,HFSFlags
        MOVE.L    ExtFSHook,D2
        BLE.S     CmdDone.noHook
        MOVEA.L   D2,A1
        JSR       (A1)                          ; a program can look at the result
        ; A fault: MountVol gives noMacDskErr for a disk with a different format, and that error does
        ; not go to the external file system. Thus such a system cannot mount the disk, but for a
        ; drive with a number in dQFSID. The patches of System 4.1, 4.2, 4.3 and 6.0.8 correct this
        ; for the SE through ExtFSHook. Those of 4.2, 4.3 and 6.0.8 also clear the FCB if the external
        ; file system gives volGoneErr for a _Close. The 1994 source tests the 2 errors
        ; (TFS.a:845-849).
CmdDone.noHook:
        CMPI.W    #extFSErr,D0
        BNE.S     CmdDone.dequeue
        MOVE.L    ToExtFS,D2
        BLE.S     CmdDone.dequeue               ; there is no external file system
        MOVEA.L   D2,A1
        MOVEA.L   FSQHead,A0
        CMPI.W    #fsQType,qType(A0)
        BNE.W     toDSFSErr                     ; not a file call: system error
        TST.W     ioTrap(A0)
        BLT.S     CmdDone.callExt               ; a usual trap word: $Axxx
        ; For _HFSDispatch, FSQueue changed the trap word. Make it $A060 again, with the selector in
        ; D0.
        MOVEQ     #0,D0
        MOVE.B    ioTrap+1(A0),D0
        CLR.B     ioTrap+1(A0)
        ORI.W     #$A060,ioTrap(A0)
CmdDone.callExt:
        JSR       (A1)                          ; the external file system does the call
CmdDone.dequeue:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        CLR.W     FSBusy
        MOVEA.L   FSQHead,A0
        CMPI.W    #fsQType,qType(A0)
        BNE.W     toDSFSErr                     ; not a file call: system error
        MOVE.L    (A0),FSQHead                  ; remove the call from the queue
        BNE.S     CmdDone.setResult
        CLR.L     FSQTail                       ; the queue is empty
CmdDone.setResult:
        MOVE.W    (SP)+,SR
        MOVE.W    D0,ioResult(A0)               ; a synchronous call waits for this value
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     CmdDone.nextCall              ; no completion routine
        MOVEA.L   D1,A1
        TST.W     D0                            ; the completion routine can use the condition codes
        ; A bug: D0 is not on the stack during this call. If an asynchronous call is
        ;        complete immediately, the program gets the D0 of the completion routine.
        JSR       (A1)
CmdDone.nextCall:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        TST.L     FSQHead
        BNE.W     ToFSDispatch                  ; start the next call
        MOVE.W    (SP)+,SR
        RTS
