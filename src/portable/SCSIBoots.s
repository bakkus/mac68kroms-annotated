; SCSIBoots.s
; Start-up from SCSI disks (OS/SCSIMgr/SCSIBoot.a)
; $007316-$0075B6
;
; The ROM has no driver for SCSI disks. The driver is on each disk, and SCSIBoots loads it.
; FindStartupDevice, the search for a startup disk, calls LoadDrivers before each cycle through the
; drives, because a disk can start slowly. WaitForInternal calls SCSIBoots for the internal disk
; only. LoadDrivers.s and WaitForInternal.s have them. SCSIDrvrs has a bit for each SCSI ID that
; SCSIBoots must ignore. These are the ID of the Macintosh, and each ID for which OpenIt found a
; driver in block 0, also if this driver did not start.
;
; Each call of SCSIBoots first sends the command Start Unit to ID 0. Then it waits until the disk
; completes the command, for a maximum of 15 seconds. SCSIGet switches the power of the internal
; disk on.
;
; ON THE DISK. OpenIt reads block 0 first. It has the signature 'ER', the block size, and a list of
; drivers with the first block, the length and the type of each one. OpenIt uses the first driver of
; the type 1, the Macintosh system. The partition map starts at block 1, with one block for each
; partition. OpenIt uses these fields of a map block:
;
;     0    the signature 'PM'            $30  the type of the partition
;     4    the number of map blocks      $60  the length of the driver in bytes
;     8    the first block               $74  the checksum of the driver
;     $10  the name of the partition
;
; OpenIt reads the driver into the system heap. If the map has an entry for this driver, the
; checksum must be correct. Then OpenIt finds the first partition of the type Apple_HFS, and calls
; the driver at its first byte. Without such a partition, it releases the driver. If block 1 has no
; 'PM', it calls the driver without these checks. The driver must add its drive to the drive queue,
; where the start-up code looks for it.
;
; FAULTS. OpenIt and SRead have faults.

;---------------------------------------------------------------------------------------------------
; SCSIBoots                                                                                 $007316
;
; Loads the drivers of the SCSI disks, at start-up. The caller gives the SCSI IDs to try as bits.
; The start-up code can call this routine many times, until a disk is available. The routine does
; not load a driver again.
;
; First the routine starts the motor of the disk with ID 0, which is usually the internal disk. It
; does not look at SCSIPoll. It waits until the disk is ready. This is necessary because SCSIGet can
; switch its power on only a moment before. An error of these calls has no effect: OpenIt then tries
; to read block 0. The 1994 source does not have this step any more (SCSIBoot.a:170).
;
; Map:   SCSIBOOTS and SCSILOAD
; In:    D0.B  one bit for each SCSI ID to try
; Out:   D0.W  the bits of the IDs that have a driver, or that did not send data and can be
;              available after some time. If the driver of a disk did not start, its bit is 0. If
;              the routine ignores an ID, its bit does not change
;        CCR   from D0
; Uses:  D0
; Apple: OS/SCSIMgr/SCSIBoot.a:146-193, SCSILoad
;---------------------------------------------------------------------------------------------------
SCSIBoots:
SCSILOAD:
        BTST      #hwCbSCSI-8,HWCfgFlags
        BNE.S     SCSIBoots.Start               ; this machine has a SCSI chip
        MOVEQ     #0,D0                         ; no chip: no IDs to try again
        RTS
SCSIBoots.Start:
        MOVEM.L   D1-A6,-(SP)
        MOVE.B    D0,-(SP)                      ; keep the bits on the stack
        ; The SCSI command Start Unit for ID 0.
        SUBQ.L    #2,SP                         ; space for the result of each call
        MOVE.W    #scsiGet,-(SP)                ; it also switches the power of the disk on
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SCSIBoots.started
        CLR.W     -(SP)                         ; ID 0
        MOVE.W    #scsiSelect,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SCSIBoots.started
        ; The 6 bytes of the command: $1B, 0, 0, 0, 1 (start the motor), 0. Bit 0 of byte 1 is 0:
        ; the disk gives its status when the motor has its speed.
        LEA       Scratch8,A0
        MOVE.W    #$1B00,(A0)+
        CLR.W     (A0)+
        MOVE.W    #$100,(A0)+
        PEA       Scratch8
        MOVE.W    #6,-(SP)                      ; the number of command bytes
        MOVE.W    #scsiCmd,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SCSIBoots.started
        PEA       Scratch8                      ; for the status
        PEA       TempRect+2                    ; for the message
        MOVE.L    #15*oneSecTicks,-(SP)         ; wait for a maximum of 15 seconds
        MOVE.W    #scsiComplete,-(SP)
        _SCSIDispatch
SCSIBoots.started:
        ADDQ.W    #2,SP                         ; remove the result
        MOVEQ     #7,D5                         ; start at ID 7
SCSIBoots.CheckNext:
        BTST      D5,(SP)                       ; the next SCSI ID
        BEQ.S     SCSIBoots.skip                ; the caller does not want this ID
        BTST      D5,SCSIDrvrs
        BNE.S     SCSIBoots.skip                ; OpenIt found a driver for it before, or it is the ID of the Macintosh
        BSR.S     OpenIt
        BEQ.S     SCSIBoots.skip                ; it has a driver, or is not available: keep the bit
        BCLR      D5,(SP)                       ; no correct driver: do not try this ID again
SCSIBoots.skip:
        DBF       D5,SCSIBoots.CheckNext
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0                      ; D0 = the bits that stay
        MOVEM.L   (SP)+,D1-A6
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; OpenIt                                                                                    $007398
;
; Loads and starts the driver of one SCSI disk. Block 0 of the disk tells where the driver is. If
; the disk has a partition map with an entry for the driver, the checksum of the driver must be
; correct. Then it gives the map entry of the HFS partition to the driver, if there is a map.
;
; The driver gets D5 = the SCSI ID, A0 = the map entry, and D7 = sbData of block 0. If block 1 has
; no signature PM, A0 points to block 1. If DoCksum examined the driver, D7 has the last byte of the
; driver. Inside Macintosh gives a driver only D5, and it gives no function for sbData. Thus a
; driver that agrees with it does not use D7.
;
; The SCSI driver in the program Apple HD SC Setup 1.1 to 1.5 (1987) gives D7 to its start routine
; as an argument. That routine loads the argument into D0, but it does not use it. Then it puts a
; different value into D0. Thus D7 has no effect. The SCSI driver 7.3.5 (1988-1995) does not read
; the D7 of its caller.
;
; The SCSI driver of Storage Dimensions, on 4 Developer CDs of 1992, does not read this D7. It uses
; D5 and A0. The start code of the other drivers of Apple does not use this D7. The drivers of FWB,
; La Cie, Surf City and Transoft also do not use it.
;
; In:    D5.W  the SCSI ID
; Out:   D0.L  0 if the driver started, or if the disk did not give block 0. -1 if the disk has no
;              correct driver, if the routine cannot load it, or if the map has no HFS partition
;        CCR   Z = 1 if D0 is 0. It comes from the last instruction before UNLK
; Uses:  D0-D4, D6, D7, A0-A3, and what the driver changes
; Apple: OS/SCSIMgr/SCSIBoot.a:218-410
; Doc:   Inside Macintosh: Devices (1994), page 4-11
; Name:  Apple, SCSIBoot.a:218
;---------------------------------------------------------------------------------------------------
OpenIt:
        ; The stack frame has a block of 512 bytes at (SP), and 4 longs:
        ; -4(A6)   the first block of the driver
        ; -8(A6)   the number of blocks of the driver
        ; -$C(A6)  the number of blocks in the partition map
        ; -$10(A6) the number of the current map block
        LINK.W    A6,#-$210
        MOVEA.L   SP,A2                         ; read into the stack frame
        MOVEQ     #0,D3                         ; block 0
        MOVEQ     #1,D2
        MOVE.W    #$200,D4                      ; 512 bytes
        BSR.W     SRead
        BNE.W     OpenIt.ZeroExit               ; no data: the disk can be available after some time
        CMPI.W    #sbSigWord,(SP)
        BNE.W     OpenIt.NonZeroExit            ; not a disk for a Macintosh
        MOVE.W    sbBlkSize(SP),D4              ; the size of a block on this disk
        MOVE.W    sbDrvCount(SP),D0
        BEQ.S     OpenIt.NonZeroExit            ; no drivers on this disk
        LEA       sbDrvrs(SP),A0
        MOVE.L    sbData(SP),D7                 ; for the driver, but DoCksum changes D7
OpenIt.NextDD:
        CMPI.W    #sbMac,ddType(A0)
        BEQ.S     OpenIt.FoundDD                ; a driver for the Macintosh operating system
        ADDQ.L    #ddLen,A0
        ; The count is a word, but this instruction subtracts from a long. A high word that is not 0
        ; stops the loop only after the end of the list. But in this ROM the high word is 0 here:
        ; SCSIComplete ends with D0 = 12, and SRead then changes only D0.W. The note of January
        ; 1987 in SCSIBoot.a:48 is about this change.
        SUBQ.L    #1,D0
        BNE.S     OpenIt.NextDD
        BRA.S     OpenIt.NonZeroExit            ; no driver for the Macintosh
OpenIt.FoundDD:
        BSET      D5,SCSIDrvrs                  ; do not load this ID again, also after an error
        MOVE.L    (A0),D3                       ; ddBlock: the first block of the driver
        MOVE.L    D3,DriverStart(A6)
        MOVEQ     #0,D2
        MOVE.W    ddSize(A0),D2
        MOVE.L    D2,DriverBlks(A6)
        MOVE.L    D4,D0                         ; D0 = the size in bytes
        MULU.W    D2,D0
        _NewPtrSys
        BNE.S     OpenIt.NonZeroExit            ; not sufficient memory
        MOVEA.L   A0,A3                         ; A3 = the driver
        MOVEA.L   A0,A2
        BSR.W     SRead                         ; read the driver
        BNE.S     OpenIt.DisposExit
        MOVEQ     #1,D3                         ; block 1: the first block of the partition map
        MOVE.L    D3,CurMapBlk(A6)
        MOVEQ     #1,D2
        MOVE.W    #$200,D4                      ; 512 bytes
        MOVEA.L   SP,A2                         ; it replaces block 0 in the stack frame
        BSR.W     SRead
        BNE.S     OpenIt.DisposExit
        CMPI.W    #pdSigWord,(A2)
        BEQ.S     OpenIt.callDriver             ; this first type of map has no checksum: start the driver
        CMPI.W    #PMSigWord,(A2)
        BNE.S     OpenIt.callDriver             ; an unknown map: start the driver, which possibly knows it
        MOVE.L    pmMapBlkCnt(A2),D0
        MOVE.L    D0,MapCnt(A6)
        BRA.S     OpenIt.DoNewPartition
OpenIt.callDriver:
        MOVEA.L   A2,A0                         ; A0 = the block of the map. D5 = the SCSI ID
        JSR       (A3)                          ; start the driver
OpenIt.ZeroExit:
        MOVEQ     #0,D0
        BRA.S     OpenIt.OpenItRts
OpenIt.DisposExit:
        MOVEA.L   A3,A0                         ; remove the driver from memory
        _DisposPtr
OpenIt.NonZeroExit:
        MOVEQ     #-1,D0
OpenIt.OpenItRts:
        UNLK      A6
        RTS
        ; Step 1: find the map entry of the driver that block 0 gave. Its type starts with
        ;         Apple_Driver, and
        ; its name starts with Maci.
OpenIt.DoNewPartition:
        CMPI.L    #'Appl',pmParType(A2)
        BNE.S     OpenIt.NextMapEntry
        CMPI.L    #'e_Dr',pmParType+4(A2)
        BNE.S     OpenIt.NextMapEntry
        CMPI.L    #'iver',pmParType+8(A2)
        BNE.S     OpenIt.NextMapEntry
        CMPI.L    #'Maci',pmPartName(A2)
        BNE.S     OpenIt.NextMapEntry
        MOVE.L    DriverStart(A6),D0
        CMP.L     pmPyPartStart(A2),D0
        BNE.S     OpenIt.NextMapEntry           ; a different driver
        MOVEA.L   A3,A0
        MOVE.L    pmBootSize(A2),D1
        BSR.W     DoCksum                       ; D0 = the checksum of the driver in memory
        CMP.L     pmBootCksum(A2),D0            ; the checksum in the map entry
        BEQ.S     OpenIt.CkSumOK                ; correct
        BRA.S     OpenIt.DisposExit             ; damaged: an incorrect driver can stop the start-up
OpenIt.NextMapEntry:
        ADDQ.L    #1,CurMapBlk(A6)
        MOVE.L    CurMapBlk(A6),D3
        CMP.L     MapCnt(A6),D3
        BHI.S     OpenIt.CkSumOK                ; no entry for the driver: accept it without a checksum
        MOVEQ     #1,D2
        MOVE.W    #$200,D4
        BSR.S     SRead
        BNE.S     OpenIt.NextMapEntry           ; read error: go to the next one
        CMPI.W    #PMSigWord,(A2)
        BNE.S     OpenIt.NextMapEntry
        BRA.S     OpenIt.DoNewPartition
        ; Step 2: find the first partition with a type that starts with Apple_HFS. The
        ;         driver gets its map entry.
OpenIt.CkSumOK:
        MOVEQ     #0,D0
        MOVE.L    D0,CurMapBlk(A6)
OpenIt.LookForDataPt:
        ADDQ.L    #1,CurMapBlk(A6)
        MOVE.L    CurMapBlk(A6),D3
        CMP.L     MapCnt(A6),D3
        BHI.W     OpenIt.DisposExit             ; no HFS partition: the driver has no use
        MOVEQ     #1,D2
        MOVE.W    #$200,D4
        BSR.S     SRead
        BNE.S     OpenIt.LookForDataPt          ; read error: go to the next one
        CMPI.W    #PMSigWord,(A2)
        BNE.S     OpenIt.LookForDataPt
        CMPI.L    #'Appl',pmParType(A2)
        BNE.S     OpenIt.LookForDataPt
        CMPI.L    #'e_HF',pmParType+4(A2)
        BNE.S     OpenIt.LookForDataPt
        CMPI.B    #'S',pmParType+8(A2)
        BNE.S     OpenIt.LookForDataPt
        BRA.W     OpenIt.callDriver             ; A2 = the map entry

;---------------------------------------------------------------------------------------------------
; SRead                                                                                     $0074E4
;
; Reads blocks from a SCSI disk, with the SCSI Manager. If the disk gives the status Check
; Condition, the routine tries one more time.
;
; D2 has the number of blocks, 255 or less and the size of a block. Thus try 2 calculates the byte
; count again from good values. In the SE and the Mac II, try 2 asks for too many bytes.
;
; Try 2 occurs if the status is 2 and SCSICmd or SCSIRead gave scPhaseErr, or SCSIComplete gave
; scComplPhaseErr. The first case is usual: the disk sends its status and no data.
;
; There is an error. If SCSICmd or SCSIRead gives an error other than scPhaseErr, the result of
; SCSIComplete replaces it. Thus a command that stops with scCommErr can give the result 0 without
; data. After scPhaseErr, the status is the result, and it can also be 0. The 1994 source has the
; same sequence (SCSIBoot.a:479-498).
;
; In:    D2.W  number of blocks, 255 or less
;        D3.L  number of the first block
;        D4.W  size of a block
;        D5.W  the SCSI ID
;        A2.L  where to put the data
; Out:   D0.W  0, or the error of the SCSI Manager, or the status of the disk
;        CCR   from D0
;        D4.L  number of bytes
; Uses:  D0-D4, D6, A0, A1. D2 = the number of blocks and the size of a block
; Apple: OS/SCSIMgr/SCSIBoot.a:420-519
; Name:  Apple, SCSIBoot.a:420
;---------------------------------------------------------------------------------------------------
SRead:
        MOVE.L    D7,-(SP)
        MOVEQ     #0,D7                         ; D7 = the error. Bit 31 is 1 for try 2
        SWAP      D2                            ; the number of blocks goes to the high word
        MOVE.W    D4,D2                         ; the size of a block
        ; Make the 6 bytes of the SCSI command Read: command, block number (3 bytes), number of
        ; blocks, 255 or less, 0.
SRead.SReadAgain:
        LEA       Scratch8,A0
        MOVE.B    #8,(A0)+                      ; the command Read
        SWAP      D3
        ANDI.B    #$1F,D3                       ; only 5 bits of the high byte are for the block number
        MOVE.B    D3,(A0)+
        SWAP      D3
        MOVE.W    D3,(A0)+
        MOVE.L    D2,D4                         ; both values, new for each try
        SWAP      D4
        MOVE.B    D4,(A0)+                      ; the low byte of the number of blocks
        CLR.B     (A0)+                         ; the control byte
        MULU.W    D2,D4                         ; size * number of blocks: D4 = the number of bytes
        SUBA.W    #2*scSize,SP                  ; space for 2 transfer instructions
        MOVE.L    SP,D6
        SUBQ.L    #2,SP                         ; space for the result of each call
        MOVE.W    #scsiGet,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SRead.RdDone                  ; a different program uses the SCSI Manager, or the chip cannot start (scArbNBErr)
        MOVE.W    D5,-(SP)
        MOVE.W    #scsiSelect,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SRead.RdDone                  ; no disk has this ID, or it is off
        PEA       Scratch8
        MOVE.W    #6,-(SP)                      ; the number of command bytes
        MOVE.W    #scsiCmd,-(SP)
        _SCSIDispatch
        MOVE.W    (SP),D7
        BNE.S     SRead.Compl                   ; error: but first complete the command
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
SRead.Compl:
        PEA       Scratch8                      ; for the status byte
        PEA       Scratch8+2                    ; for the message byte
        MOVE.L    #oneSecTicks,-(SP)            ; wait for a maximum of 60 ticks
        MOVE.W    #scsiComplete,-(SP)
        _SCSIDispatch
        ; Which error counts?
        TST.W     D7
        BEQ.S     SRead.ChkComplErr             ; no error before SCSIComplete
        CMPI.W    #scPhaseErr,D7
        BEQ.S     SRead.ChkStat                 ; the disk has no data for us: the status tells why
SRead.ChkComplErr:
        MOVE.W    (SP),D7                       ; no error, but also each other error of SCSICmd or SCSIRead: the code loses it here
        ; The error scComplPhaseErr only tells that the disk had more bytes than D4. This is usual
        ; for disks with blocks of 532 bytes (SCSIBoot.a:484-490).
        CMPI.W    #scComplPhaseErr,D7
        BNE.S     SRead.RdDone                  ; no error, or a different error
SRead.ChkStat:
        MOVE.W    Scratch8,D7                   ; the status: SCSIComplete writes it as a word
        BEQ.S     SRead.RdDone
        CMPI.W    #2,D7                         ; 2 = Check Condition
        BNE.S     SRead.RdDone
        BSET      #$1F,D7                       ; was this try 2?
        BNE.S     SRead.RdDone                  ; yes: the status is the error
        ADDA.W    #2*scSize+2,SP                ; release the stack space of try 1
        BRA.W     SRead.SReadAgain              ; try again
SRead.RdDone:
        ADDA.W    #2*scSize+2,SP
        MOVE.W    D7,D0
        MOVE.L    (SP)+,D7
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DoCksum                                                                                   $00759E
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
        BRA.S     DoCksum.CkDecr                ; for a length of 0
DoCksum.CkLoop:
        MOVE.B    (A0)+,D7
        ADD.W     D7,D0
        ROL.W     #1,D0                         ; the rotation makes the sequence of the bytes important
DoCksum.CkDecr:
        DBF       D1,DoCksum.CkLoop
        TST.W     D0
        BNE.S     DoCksum.done
        SUBQ.W    #1,D0                         ; 0 becomes $FFFF
DoCksum.done:
        RTS
