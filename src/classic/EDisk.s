; EDisk.s
; The driver .EDisk for the ROM disk (Drivers/EDisk/EDiskDriver.a)
; $03E1BE-$03E9F6
;
; .EDisk makes the ROM disk a drive that the File Manager can use. The disk is in ROMDisk.s
; and ROMDisk2.s. In a Classic, OpenXODrivers opens it only if the user holds Command-Option-X-O
; at the start, or if the ROM disk is the default start-up device. The reference number is -53.
;
; Gary Davidian wrote the driver for the RAM and ROM disks of the Macintosh Portable. This version
; has only the ROM disk. It has 2 new functions: it decodes the blocks of the disk, and it keeps
; one block of the disk in the parameter RAM.
;
; RECORDS. Each drive has a record of 72 bytes. Its last part is the drive queue element, and the
; other fields have negative offsets from it, for example edHeader. The driver has 324 bytes of
; variables, with the VBL task and a copy of the icon. The header of the disk is at $440000, and its
; fields start at offset $80.
;
; THE DISK. EDiskOpen looks for a header with the text 'EDisk Gary D' at the start of each 64 KB,
; from $400000 to $4F0000. Then EDiskPollTask, the VBL task, reads the addresses from the header. It
; also gives an event for the insertion of a disk. After an eject it gives this event again, thus
; the disk comes back to the user, if the fault of EDiskStatus does not prevent it.
;
; A READ. EDiskPrime gets the entry of each block from the table of the disk. The entry has the
; address of the block and the number of its decoder: EDiskInverted, EDiskPacked or EDiskCoded.
; They always decode a full block into the buffer of the program.
;
; THE PARAMETER RAM. A program can write only one block, that of the file AppleShare Prep at
; position $E200. SavePrepBlock puts its server, zone, volume, user and password into the
; parameter RAM, and LoadPrepBlock gets them from there. Control call $504D of the Finder saves
; the name and the folder of a start-up application on a server. The application Launch on the ROM
; disk starts it. Thus a Classic without a disk can start from the ROM, open a server and start a
; program there.
;
;     $20   32 bytes   name of the user          $67   4 bytes    folder of the application
;     $40   27 bytes   name of the volume        $8B   32 bytes   name of the server
;     $5C   10 bytes   password                  $BD   32 bytes   name of the zone
;     $66   1 byte     log-on method             $F0   16 bytes   name of the application
;
; CALLS.
;
;     control   1 KillIO, 5 verify, 6 format, 7 eject, 21 and 22 icons, 23 type of the drive,
;               $504D save the start-up application. The table is ControlDecode
;     status    6 list of formats, 8 state of the drive, $4544 size of a RAM disk. The table is
;               StatusDecode
;
; FindDQE finds the drive for each call, but not for an unknown csCode. EDiskDone ends each call.
;
; FAULTS. EDiskPrime, EDiskStatus, EDiskVerify and CreateEDrive have faults. EDiskFormat gives no
; error, although it cannot change the disk. EDiskOpen stores a random value as the size of a RAM
; disk, and does not test if there is memory for its variables.

EDiskDRVR:
        ; The header of the driver .EDisk. InstallEDisk puts its address into a DCE.
        DC.W      $4F00                         ; drvrFlags: lock in memory, and accept all types of calls
        DC.W      0,0,0                         ; no drvrDelay, no events, no menu
        DC.W      EDiskOpen-EDiskDRVR           ; open
        DC.W      EDiskPrime-EDiskDRVR          ; prime
        DC.W      EDiskControl-EDiskDRVR        ; control
        DC.W      EDiskStatus-EDiskDRVR         ; status
        DC.W      EDiskClose-EDiskDRVR          ; close
EDiskName:
        DC.B      6,'.EDisk',0
StatusDecode:
        ; The status calls. Each row has the offset of the routine from the end of the row, and the
        ; csCode. A negative long ends the table, and its low word is the error code.
        DC.W      EDiskFmtList-StatusDecode-4,fmtLstCode ; 6: list of formats
        DC.W      EDiskDrvStatus-StatusDecode-8,drvStsCode ; 8: state of the drive
        DC.W      EDiskRAMSize-StatusDecode-12,'ED' ; $4544: size of a RAM disk
        DC.W      -1,statusErr
ControlDecode:
        ; The control calls, in the same form.
        DC.W      EDiskKillIO-ControlDecode-4,killCode ; 1: KillIO
        DC.W      EDiskVerify-ControlDecode-8,verifyCC ; 5: verify
        DC.W      EDiskFormat-ControlDecode-12,formatCC ; 6: format
        DC.W      EDiskEject-ControlDecode-16,ejectCode ; 7: eject
        DC.W      EDiskDriveIcon-ControlDecode-20,iconCC ; 21: icon of the drive
        DC.W      EDiskMediaIcon-ControlDecode-24,iconLogCC ; 22: icon of the disk
        DC.W      EDiskDriveInfo-ControlDecode-28,infoCC ; 23: type of the drive
        DC.W      EDiskSaveStart-ControlDecode-32,'PM' ; $504D: save the start-up application
        DC.W      -1,controlErr
PrimaryROMdisk:
        ; The first values for the record of a drive. The offsets start at the end of their word.
        ; This table is for the first ROM disk, and the next table for all others.
        DC.L      0                             ; edSLIMReg: none
        DC.W      0                             ; edHandler: not used. The field gets the address of the next word
        DC.W      ROMDiskMediaIcon-PrimaryROMdisk-8 ; edMediaIcon
        DC.W      ROMDiskMediaIcon-PrimaryROMdisk-10 ; edDriveIcon
        DC.W      ROMDiskName-PrimaryROMdisk-12 ; edWhere
        DC.L      $0400+edROMType               ; edDriveInfo: a primary, internal ROM disk that is not ejectable
        DC.B      2                             ; edFlags. In Apple's source this makes checksums for a RAM disk
        DC.B      8                             ; edInPlaceInit: a disk that is not ejectable
SecondaryROMdisk:
        DC.L      0                             ; edSLIMReg: none
        DC.W      0                             ; edHandler, as above
        DC.W      ROMDiskMediaIcon-SecondaryROMdisk-8
        DC.W      ROMDiskMediaIcon-SecondaryROMdisk-10
        DC.W      ROMDiskName-SecondaryROMdisk-12
        DC.L      $0C00+edROMType               ; the only difference: $800 is a secondary drive
        DC.B      2,8                           ; edFlags and edInPlaceInit, as above

;---------------------------------------------------------------------------------------------------
; EDiskOpen                                                                                 $03E230
;
; The open routine of .EDisk. It examines the start of each block of 64 KB of the ROM space for a
; ROM disk, and makes a drive for each one that it finds. In the Classic there is one, at $440000.
; Then the routine makes the variables of the driver and starts the VBL task, which gives the File
; Manager a disk-inserted event.
;
; The driver is a small version of a driver of Gary Davidian for the ROM and RAM disks of the
; Macintosh Portable. The parts for RAM disks are not here, but the code still stores D6 as the size
; of a RAM disk. No instruction gives D6 a value before that.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W, ioResult  0, or openErr if the routine makes no drive
; Uses:  D0-D4, D7, A1-A4, A6
; Name:  Apple, EDiskDriver.a:284
; Apple: Drivers/EDisk/EDiskDriver.a:284-383 (later, with RAM disks)
;---------------------------------------------------------------------------------------------------
EDiskOpen:
        MOVE.L    A0,-(SP)
        ; Find the highest drive number, but at a minimum 5. The first ROM disk gets the next
        ; number.
        MOVE.L    dCtlRefNum(A1),D7             ; D7 = reference number in the high word, drive number in the low word
        MOVE.W    #5,D7
        MOVE.L    DrvQHdr+qHead,D0
        BEQ.S     EDiskOpen.FoundDriveNumber    ; no drives
EDiskOpen.NextDriveQueue:
        MOVEA.L   D0,A0
        CMP.W     dQDrive(A0),D7
        BCC.S     EDiskOpen.NextDriveNumber
        MOVE.W    dQDrive(A0),D7
EDiskOpen.NextDriveNumber:
        MOVE.L    qLink(A0),D0
        BNE.S     EDiskOpen.NextDriveQueue
EDiskOpen.FoundDriveNumber:
        ADDQ.W    #1,D7
        ; Search the ROM space for ROM disks.
        LEA       PrimaryROMdisk(PC),A6         ; for the first ROM disk
        MOVEA.L   ROMBase,A2
EDiskOpen.RomDiskLoop:
        BSR.W     CheckForRomDisk               ; is there a ROM disk?
        BNE.S     EDiskOpen.NextRomDisk         ; no
        MOVEQ     #0,D1                         ; no table of blocks, until the poll task reads the header
        MOVE.L    A2,D2                         ; start of the data: the header, until then
        MOVE.L    A2,D3                         ; end of the data. The Z flag is 0 now, for CreateEDrive
        BSR.S     CreateEDrive
        LEA       SecondaryROMdisk(PC),A6       ; all other ROM disks are secondary
EDiskOpen.NextRomDisk:
        ADDA.L    #RomDiskAlign,A2
        CMPA.L    #edSearchEnd,A2
        BCS.S     EDiskOpen.RomDiskLoop
        ; Is there a drive with the reference number of this driver? If not, the driver has no work.
        MOVEQ     #openErr,D0
        SWAP      D7                            ; the reference number
        LEA       DrvQHdr+qHead-qLink,A0        ; this address operates as an element: its link is the head
EDiskOpen.CheckNeXTDrive:
        MOVE.L    qLink(A0),D1                  ; the next drive
        BEQ.S     EDiskOpen.OpenDone            ; the end of the queue
        MOVEA.L   D1,A0
        CMP.W     dQRefNum(A0),D7
        BNE.S     EDiskOpen.CheckNeXTDrive
        ; Make the variables.
        MOVE.L    #edVarSize,D0                 ; no test of the result: without memory, the variables are at address 0
        _NewPtrSysClear
        MOVEA.L   A0,A2
        MOVE.L    A2,dCtlStorage(A1)
        MOVE.L    A1,edDCE(A2)
        MOVE.W    EDiskOpen.rts(PC),edFindPatch(A2) ; an RTS: there is no patch yet
        MOVE.W    EDiskOpen.rts(PC),edPrimePatch(A2) ; the same
        MOVE.L    D6,edRAMSize(A2)              ; a fault: D6 has no value here
        ; Call the poll task 8 times. edInserted starts with $55, thus its last 3 bits are 1 after
        ; the second poll. Then the task gets the addresses from the header.
        LEA       EDiskPollTask(PC),A4
        MOVEQ     #7,D4
EDiskOpen.InitPolling:
        LEA       edVTask(A2),A0
        JSR       (A4)
        DBF       D4,EDiskOpen.InitPolling
        LEA       edVTask(A2),A0
        ADDQ.W    #vType,qType(A0)              ; NewPtr cleared the word
        MOVE.L    A4,vblAddr(A0)
        _VInstall
        MOVEQ     #0,D0                         ; no error
EDiskOpen.OpenDone:
        MOVEA.L   (SP)+,A0
        MOVE.W    D0,ioResult(A0)
EDiskOpen.rts:
        RTS                                     ; also the word that goes into the 2 patch places

;---------------------------------------------------------------------------------------------------
; CreateEDrive                                                                              $03E2D6
;
; Makes the record of a drive, with its first values from a table, and puts the drive into the drive
; queue. The record ends with a usual drive queue element, and the fields of the driver have
; negative offsets from it.
;
; In:    Z     1 = make no drive
;        A2.L  the header of the disk
;        A6.L  PrimaryROMdisk or SecondaryROMdisk
;        D1.L, D2.L, D3.L  edBlockTbl, edDataStart, edDataEnd
;        D7    reference number in the high word, drive number in the low word
; Out:   D7.W  the next drive number, also if there is no drive
;        A6.L  the next table
; Uses:  D0, D7, A0, A3, A4, A6
; Name:  Apple, EDiskDriver.a:409
; Apple: Drivers/EDisk/EDiskDriver.a:409-459 (later. It also keeps the size of the RAM disk
;        and disables writes)
;---------------------------------------------------------------------------------------------------
CreateEDrive:
        BEQ.S     CreateEDrive.Done
        MOVEQ     #edDriveSize,D0
        _NewPtrSysClear
        BNE.S     CreateEDrive.Done             ; no memory: no drive
        MOVEA.L   A6,A3
        MOVE.L    (A3)+,(A0)+                   ; edSLIMReg
        MOVEA.W   (A3)+,A4
        ADDA.L    A3,A4                         ; the offset starts after its word
        MOVE.L    A4,(A0)+                      ; edHandler
        MOVE.L    A2,(A0)+                      ; edHeader
        ADDQ.W    #8,A0                         ; past edFmtTime and edFmtTicks
        MOVE.L    D1,(A0)+                      ; edBlockTbl
        MOVE.L    D2,(A0)+                      ; edDataStart
        MOVE.L    D3,(A0)+                      ; edDataEnd
        MOVEQ     #2,D0                         ; the 2 icons and the text
CreateEDrive.address:
        MOVEA.W   (A3)+,A4
        ADDA.L    A3,A4
        MOVE.L    A4,(A0)+
        DBF       D0,CreateEDrive.address
        MOVE.L    (A3)+,(A0)+                   ; edDriveInfo
        MOVE.W    (A3)+,(A0)+                   ; edFlags and edInPlaceInit
        MOVE.B    #$55,(A0)                     ; edInserted: 0 and 1 in turn, as if the disk is not stable
        ADDQ.W    #6,A0                         ; A0 = the drive queue element
        ADDQ.W    #1,qType(A0)                  ; 1: the size of the drive has 32 bits
        ADDQ.W    #1,edInstalled(A0)            ; a fault: a word. This byte stays 0, and the next byte becomes 1
        MOVE.L    D7,D0
        SWAP      D0                            ; drive number in the high word, reference number in the low word
        _AddDrive
CreateEDrive.Done:
        ADDQ.W    #1,D7                         ; the next drive number
        ADDA.W    #SecondaryROMdisk-PrimaryROMdisk,A6
        RTS

;---------------------------------------------------------------------------------------------------
; CheckForRomDisk                                                                           $03E31E
;
; Examines if there is the header of a ROM disk at an address, and if it is a new one. The 512 KB of
; the ROM can appear more than once in the address space. Thus a header that is equal to the header
; of a drive that exists is no new disk.
;
; At some addresses there is possibly no memory. The routine puts its own handler into the bus error
; vector, with the interrupts off, and marks the stack in A4. A bus error continues at the label
; after the loop.
;
; In:    A2.L  the address
;        D7    the reference number of the driver in the high word
; Out:   D0, Z  0 and Z = 1 for a new ROM disk
; Uses:  D0, D1, A0, A3, A4
; Name:  Apple, EDiskDriver.a:483
; Apple: Drivers/EDisk/EDiskDriver.a:483-529
;---------------------------------------------------------------------------------------------------
CheckForRomDisk:
        MOVE.W    SR,-(SP)
        ORI.W     #$400,SR                      ; interrupts off: the mask is now 4 or more
        MOVE.L    BusErrVct,-(SP)
        LEA       CheckForRomDisk.NotFound(PC),A0
        MOVE.L    A0,BusErrVct
        MOVEA.L   SP,A4
        LEA       HeaderTemplate(PC),A3
        LEA       HdrBlockSize(A2),A0
        MOVEQ     #3,D0                         ; the first 16 bytes
CheckForRomDisk.SigCmpLoop:
        CMPM.L    (A0)+,(A3)+
        DBNE      D0,CheckForRomDisk.SigCmpLoop
CheckForRomDisk.NotFound:
        MOVEA.L   A4,SP                         ; a bus error comes here too
        MOVE.L    (SP)+,BusErrVct
        MOVE.W    (SP)+,SR
        ADDQ.W    #1,D0                         ; DBNE counts to -1 if all is equal
        BNE.S     CheckForRomDisk.done          ; no ROM disk
        ; Compare the full header with those of the ROM disks in the drive queue.
        MOVE.L    D7,D1
        SWAP      D1                            ; the reference number
        LEA       DrvQHdr+qHead-qLink,A0
CheckForRomDisk.CheckNeXTDrive:
        MOVE.L    qLink(A0),D0
        BEQ.S     CheckForRomDisk.done          ; the end of the queue: a new disk, D0 = 0
        MOVEA.L   D0,A0
        CMP.W     dQRefNum(A0),D1
        BNE.S     CheckForRomDisk.CheckNeXTDrive
        CMPI.B    #edROMType,edDriveInfo+3(A0)
        BNE.S     CheckForRomDisk.CheckNeXTDrive
        MOVEQ     #edhSize/4-1,D0
        MOVEA.L   A2,A3
        MOVEA.L   edHeader(A0),A4
CheckForRomDisk.HdrCmpLoop:
        CMPM.L    (A3)+,(A4)+
        DBNE      D0,CheckForRomDisk.HdrCmpLoop
        BNE.S     CheckForRomDisk.CheckNeXTDrive ; different: the next drive
CheckForRomDisk.done:
        TST.L     D0                            ; equal headers: D0 is not 0
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskClose                                                                                $03E37E
;
; The close routine of .EDisk. The driver cannot close.
;
; Out:   D0.L  closErr
; Uses:  D0
; Name:  Apple, EDiskDriver.a:547
; Apple: Drivers/EDisk/EDiskDriver.a:547-549
;---------------------------------------------------------------------------------------------------
EDiskClose:
        MOVEQ     #closErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskPrime                                                                                $03E382
;
; The prime routine of .EDisk. For a read, it gets the entry of each block from the table of the
; disk and calls one of 3 routines to decode it. The first byte of the entry is the form of the
; block. The other 3 bytes are its offset from the first block, with a sign, because some of the
; blocks are before the ROM disk in the ROM.
;
; There is one block that a program can write: the only block of the file AppleShare Prep. It is at
; position $E200. This file has the server that AppleShare opens at the start. A write puts the
; names of the server into the parameter RAM, and a read gets them back from there. A write to a
; different position gives the error wPrErr. Thus a user can start from the ROM disk and get the
; usual server.
;
; The code for this block has faults. It examines only the start of the request:
;
;    1. LoadPrepBlock does not put A1 back to the end of the block. If a read of 2 or more blocks
;    starts at this block, the second block replaces the first one, and the last 512 bytes of the
;    buffer do not change.
;    2. A read that starts before this block gives the block of the ROM, with an empty list of
;    servers.
;    3. A write stores ioActCount = 0, and gives no error.
;    4. The 2 routines use words and longs in the buffer. An odd buffer address gives an address
;    error.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE. dCtlPosition is the position on the disk
; Out:   D0.W  0, nsDrvErr, offLinErr, paramErr or wPrErr
;        ioActCount, dCtlPosition
; Uses:  D0-D4, D7, A0, A2-A6, and what the code in edPrimePatch changes
; Name:  Apple, EDiskDriver.a:566
; Apple: Drivers/EDisk/EDiskDriver.a:566-664 has the same start and end. The table, the 3 forms and
;        AppleShare Prep are not there
;---------------------------------------------------------------------------------------------------
EDiskPrime:
        MOVE.W    ioTrap(A0),-(SP)              ; EDiskDone examines the bit for an immediate call
        MOVEQ     #0,D4                         ; the number of bytes that are complete
        MOVEM.L   A0-A1,-(SP)
        BSR.W     FindDQE
        BNE.W     EDiskPrime.PrimeAbort         ; no such drive, or no disk
        ; Make sure that the request is in the disk, and that it is for full blocks.
        MOVEQ     #paramErr,D0
        MOVE.L    ioByteCount(A0),D1
        BEQ.W     EDiskPrime.PrimeAbort         ; 0 bytes
        MOVE.L    dCtlPosition(A1),D2
        MOVEM.L   edBlockTbl(A3),A4-A6          ; the table, the start and the end
        MOVE.L    A5,D7
        ADD.L     D2,D7
        SUBA.L    D7,A6                         ; the number of bytes from the position to the end
        CMPA.L    D1,A6
        BLT.W     EDiskPrime.PrimeAbort         ; the request is too long
        MOVE.L    D1,D7
        OR.L      D2,D7
        ANDI.W    #512-1,D7
        BNE.S     EDiskPrime.PrimeAbort
        MOVE.L    D2,D7                         ; D7 = the position, to find AppleShare Prep
        CMPI.B    #aWrCmd,ioTrap+1(A0)
        MOVEA.L   ioBuffer(A0),A1               ; the condition codes do not change
        BNE.S     EDiskPrime.paramsOK           ; a read
        MOVEQ     #wPrErr,D0
        CMPI.L    #edPrepPos,D7
        BNE.S     EDiskPrime.PrimeAbort
        BSR.W     SavePrepBlock
        BRA.S     EDiskPrime.PrimeDone          ; D4 stays 0
        ; Read. D2 / 512 is the number of the block, and each entry has 4 bytes.
EDiskPrime.paramsOK:
        LSR.L     #7,D2                         ; a read
        ADDA.L    D2,A4
        JSR       edPrimePatch(A2)
        MOVE.L    #$200,D3
EDiskPrime.BlockLoop:
        MOVE.L    (A4)+,D0                      ; the form in the high byte, and the offset
        ROL.L     #8,D0                         ; the form is now in the low byte, and the offset in the 3 high bytes
        MOVE.B    D0,D2
        EXT.W     D2
        LSL.W     #1,D2                         ; an index of words
        ASR.L     #8,D0                         ; the offset with its sign
        MOVEA.L   A5,A0                         ; the first block
        ADDA.L    D0,A0
        LEA       EDiskPrime.forms(PC),A6       ; no range test of the form
        ADDA.W    0(A6,D2.W),A6
        JSR       (A6)                          ; decode 512 bytes to A1
        CMPI.L    #edPrepPos,D7
        BNE.S     EDiskPrime.blockDone
        BSR.W     LoadPrepBlock                 ; D7 is 0 after it: only for the first block
EDiskPrime.blockDone:
        ADD.L     D3,D4
        SUB.L     D3,D1                         ; the bytes that are left
        BHI.S     EDiskPrime.BlockLoop
EDiskPrime.PrimeDone:
        MOVEQ     #0,D0                         ; no error
EDiskPrime.PrimeAbort:
        MOVEM.L   (SP)+,A0-A1
        MOVE.L    D4,ioActCount(A0)
        ADD.L     D4,dCtlPosition(A1)
        BRA.W     EDiskDone
EDiskPrime.forms:
        DC.W      EDiskInverted-EDiskPrime.forms ; form 0: each bit inverted
        DC.W      EDiskPacked-EDiskPrime.forms  ; form 1: PackBits
        DC.W      EDiskCoded-EDiskPrime.forms   ; form 2: codes of 5 and 9 bits

;---------------------------------------------------------------------------------------------------
; EDiskInverted                                                                             $03E42E
;
; Decodes a block of form 0: a copy with all bits inverted. The ROM disk has no block of this form
; in its volume. But an entry of 0 in the table is this form.
;
; In:    A0.L  the block in the ROM
;        A1.L  the buffer
;        D3.L  512
; Out:   A1.L  the end of the block in the buffer
; Uses:  D2, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
EDiskInverted:
        MOVE.L    D3,D2
        BRA.S     EDiskInverted.next
EDiskInverted.byte:
        MOVE.B    (A0)+,(A1)
        NOT.B     (A1)+
EDiskInverted.next:
        DBF       D2,EDiskInverted.byte
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskPacked                                                                               $03E43C
;
; Decodes a block of form 1: PackBits, in 8 pieces of 64 bytes. If the 8 pieces do not give 512
; bytes, the code stops in an endless loop.
;
; In:    A0.L  the block in the ROM
;        A1.L  the buffer
; Out:   A1.L  the end of the block in the buffer
; Uses:  D0, D2, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
EDiskPacked:
        MOVEM.L   D1/D3-D4,-(SP)
        MOVE.L    A0,-(SP)                      ; variable: the address of the packed bytes
        MOVE.L    A1,-(SP)                      ; variable: the address in the buffer
        MOVE.L    A1,D4                         ; the start of the block
        MOVEQ     #7,D3                         ; 8 pieces
EDiskPacked.piece:
        PEA       4(SP)                         ; the address of the first variable
        PEA       4(SP)                         ; the address of the second one, because the stack pointer moved
        MOVE.W    #64,-(SP)
        _UnpackBits
        DBF       D3,EDiskPacked.piece
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,D0
        SUB.L     D4,D0
        CMPI.L    #$200,D0
        BNE.S     EDiskPacked.stop
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D1/D3-D4
        RTS
EDiskPacked.stop:
        JMP       EDiskPacked.stop(PC)          ; the wrong length: stop here

;---------------------------------------------------------------------------------------------------
; EDiskCoded                                                                                $03E474
;
; Decodes a block of form 2. The block starts with a table of 16 bytes. Then there is a string of
; bits, with one code for each byte. The bit 1 and 4 more bits are an index in the table. The bit 0
; and 8 more bits are the byte itself. Thus a byte of the table needs 5 bits, and each other byte
; needs 9 bits.
;
; A code can start at each bit. The routine keeps its position as a number of bits, and gets the 16
; bits from the byte where the code starts. 9 bits are always in them, because the code starts in
; the first 8 bits.
;
; In:    A0.L  the block in the ROM
;        A1.L  the buffer
;        D3.L  512
; Out:   A1.L  the end of the block in the buffer
; Uses:  A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
EDiskCoded:
        MOVEM.L   D0-D6/A0,-(SP)
        MOVEQ     #-16,D5                       ; to make an index from -16 to -1
        MOVEQ     #9,D6
        MOVEQ     #0,D1                         ; the position in the string, in bits
        LEA       16(A0),A0                     ; the string of bits, after the table
        MOVE.W    D3,D0
        SUBQ.W    #1,D0
EDiskCoded.nextCode:
        MOVE.L    D1,D3
        LSR.W     #3,D3                         ; the byte with the start of the code
        ; The code can start at an odd address, thus the routine gets 2 bytes and not a word. MOVE.B
        ; to the stack puts the byte into the high half of a word.
        MOVE.B    0(A0,D3.W),-(SP)
        MOVE.W    (SP)+,D2                      ; the first byte is in bits 8 to 15
        MOVE.B    1(A0,D3.W),D2                 ; the second one is in bits 0 to 7
        MOVEQ     #7,D3                         ; bits of the first byte that are before the code
        AND.W     D1,D3
        MOVEQ     #15,D4
        SUB.W     D3,D4
        BTST      D4,D2                         ; the first bit of the code
        BEQ.S     EDiskCoded.plain              ; 0: the byte itself
        MOVEQ     #11,D4
        SUB.W     D3,D4
        LSR.W     D4,D2                         ; the 4 bits of the index are now the low bits
        OR.W      D5,D2                         ; index - 16. This also removes the bits above
        MOVE.B    0(A0,D2.W),(A1)+              ; A0 is at the end of the table, thus the index is negative
        ADDQ.W    #5,D1                         ; 5 bits
        DBF       D0,EDiskCoded.nextCode
EDiskCoded.done:
        MOVEM.L   (SP)+,D0-D6/A0
        RTS
EDiskCoded.plain:
        MOVEQ     #7,D4
        SUB.W     D3,D4
        LSR.W     D4,D2                         ; the 8 bits of the byte are now the low byte
        MOVE.B    D2,(A1)+
        ADD.W     D6,D1                         ; 9 bits
        DBF       D0,EDiskCoded.nextCode
        BRA.S     EDiskCoded.done

;---------------------------------------------------------------------------------------------------
; SavePrepBlock                                                                             $03E4C8
;
; Writes the parts of an AppleShare Prep block that change into the parameter RAM. The block has a
; resource map and the resource 'BMLS', the list of the servers that AppleShare opens at the start.
; There is space for one server and one volume.
;
; If the list does not have exactly one server with one volume, the routine makes the name of the
; volume empty in the buffer of the program. LoadPrepBlock then gives an empty list.
;
; The fields use 134 bytes of the extended parameter RAM.
;
; In:    A1.L  the block, in the buffer of the program
; Out:   none
; Uses:  D0, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SavePrepBlock:
        LEA       edpLogOn(A1),A0
        MOVE.L    #edRamLogOn,D0
        _WriteXPRam
        LEA       edpPassword(A1),A0
        MOVE.L    #edRamPassword,D0
        _WriteXPRam
        LEA       edpUser(A1),A0
        MOVE.L    #edRamUser,D0
        _WriteXPRam
        LEA       edpServer(A1),A0
        MOVE.L    #edRamServer,D0
        _WriteXPRam
        LEA       edpZone(A1),A0
        MOVE.L    #edRamZone,D0
        _WriteXPRam
        LEA       edpVolume(A1),A0
        CMPI.W    #1,edpServers(A1)
        BNE.S     SavePrepBlock.noServer        ; not one server
        CMPI.W    #1,edpVolumes(A1)
        BEQ.S     SavePrepBlock.volume
SavePrepBlock.noServer:
        CLR.B     (A0)                          ; an empty name of the volume
SavePrepBlock.volume:
        MOVE.L    #edRamVolume,D0
        _WriteXPRam
        RTS

;---------------------------------------------------------------------------------------------------
; LoadPrepBlock                                                                             $03E524
;
; Puts the server from the parameter RAM into the AppleShare Prep block, after EDiskPrime decoded
; the block from the ROM. The resource 'BMLS' in the ROM is empty: its length is 2, and the number
; of servers is 0. If the parameter RAM has a server, the routine changes the length to $A2 and the
; number to 1. The other fields of the entry are in the block of the ROM.
;
; In:    A1.L  the end of the block, in the buffer of the program
; Out:   D7.L  0: no other block of this request is AppleShare Prep
;        A1.L  the start of the block. This is a fault: see EDiskPrime
; Uses:  D0, D7, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
LoadPrepBlock:
        SUBA.W    #512,A1
        LEA       edpLogOn(A1),A0
        MOVE.L    #edRamLogOn,D0
        _ReadXPRam
        LEA       edpPassword(A1),A0
        MOVE.L    #edRamPassword,D0
        _ReadXPRam
        LEA       edpUser(A1),A0
        MOVE.L    #edRamUser,D0
        _ReadXPRam
        LEA       edpServer(A1),A0
        MOVE.L    #edRamServer,D0
        _ReadXPRam
        LEA       edpZone(A1),A0
        MOVE.L    #edRamZone,D0
        _ReadXPRam
        LEA       edpVolume(A1),A0
        MOVE.L    #edRamVolume,D0
        _ReadXPRam
        MOVE.B    (A0),D0                       ; the length of the name of the volume
        LEA       edpLenLow(A1),A0              ; LEA does not change the condition codes
        BNE.S     LoadPrepBlock.server
        MOVE.L    #$20000,(A0)                  ; length 2, no server
        BRA.S     LoadPrepBlock.done
LoadPrepBlock.server:
        MOVE.L    #$A20001,(A0)                 ; length $A2, 1 server
LoadPrepBlock.done:
        MOVEQ     #0,D7
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskControl                                                                              $03E58A
;
; The control routine of .EDisk. It selects the table of the control calls and continues in
; EDiskStatus.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W  the result
; Uses:  D0-D3, D6, D7, A0, A2-A4, and what the code in edFindPatch changes
; Name:  Apple, EDiskDriver.a:840
; Apple: Drivers/EDisk/EDiskDriver.a:840-842
;---------------------------------------------------------------------------------------------------
EDiskControl:
        LEA       ControlDecode(PC),A2
        BRA.S     HandleControlStatus

;---------------------------------------------------------------------------------------------------
; EDiskStatus                                                                               $03E590
;
; The status routine of .EDisk. It finds the csCode in a table and calls the routine for it, after
; FindDQE. The routine then returns to EDiskDone.
;
; There is a fault. For a csCode that is not in the table, the routine does not call FindDQE, but it
; goes to EDiskDone. FindDQE adds 1 to edActive and EDiskDone subtracts 1. Thus edActive becomes
; -1, and EDiskPollTask only waits at each tick. If a program then ejects the ROM disk, the disk
; can come back only during a different call of the driver, when edActive is 0. After a second
; unknown csCode edActive is -2. It is then -1 during a call, and the disk does not come back.
; Version H6 of Apple's source corrects this.
;
; The called routines get:
;
;        D0, Z  0, or the error offLinErr or nsDrvErr
;        D1.L   0, or the error nsDrvErr
;        A0.L   the parameter block
;        A2.L   the variables of the driver
;        A3.L   the drive queue element
;        A4.L   csParam in the parameter block
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W  the result. statusErr or controlErr for a csCode that is not in the table
; Uses:  D0-D3, A0, A2-A4, and what the code in edFindPatch changes
; Name:  Apple, EDiskDriver.a:845
; Apple: Drivers/EDisk/EDiskDriver.a:845-864. The end is different, see the fault
;---------------------------------------------------------------------------------------------------
EDiskStatus:
        LEA       StatusDecode(PC),A2
HandleControlStatus:
        MOVE.W    ioTrap(A0),-(SP)              ; EDiskDone examines the bit for an immediate call
        PEA       EDiskDone(PC)                 ; the return address for the routine of the call
        MOVE.W    csCode(A0),D1
EDiskStatus.search:
        MOVE.L    (A2)+,D0                      ; the offset and the csCode of a row
        BMI.S     EDiskStatus.exit              ; the end of the table: D0 is the error code
        CMP.W     D0,D1
        BNE.S     EDiskStatus.search
        SWAP      D0                            ; the offset
        PEA       0(A2,D0.W)                    ; the return address for FindDQE: the routine of the call
        BRA.W     FindDQE
EDiskStatus.exit:
        MOVEA.L   dCtlStorage(A1),A2            ; for EDiskDone
        RTS                                     ; to EDiskDone. A fault: edActive did not change

;---------------------------------------------------------------------------------------------------
; EDiskKillIO                                                                               $03E5B8
;
; Control call 1, KillIO. The driver does not support it, because each request is complete at its
; return. KillIO is an immediate call. Thus the routine sets the bit for this in the trap word on
; the stack, and EDiskDone returns without IODone.
;
; In:    4(SP).W  the trap word of the call, below the return address
; Out:   D0.L  controlErr
; Uses:  D0
; Name:  Apple, EDiskDriver.a:867 (ctlKillIO)
; Apple: Drivers/EDisk/EDiskDriver.a:867-870
;---------------------------------------------------------------------------------------------------
EDiskKillIO:
        MOVE.W    #1<<noQueueBit,4(SP)
        MOVEQ     #controlErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskEject                                                                                $03E5C2
;
; Control call 7, eject. The disk stays: the routine only clears edMounted. Then EDiskPollTask gives
; a new disk-inserted event, and the ROM disk comes back after less than 1 second. The fault of
; EDiskStatus can prevent it.
;
; In:    A3.L, D1.L  as from FindDQE
; Out:   D0.L  0, or nsDrvErr
; Uses:  D0
; Name:  Apple, EDiskDriver.a:874 (ctlEject)
; Apple: Drivers/EDisk/EDiskDriver.a:874-892 (later). A NOP is in the place of the branch and the
;        call that eject other disks
;---------------------------------------------------------------------------------------------------
EDiskEject:
        MOVE.L    D1,D0                         ; a drive without a disk is no error
        BNE.S     EDiskEject.EjectErr           ; no such drive
        BCLR      #edMounted,edFlags(A3)
        MOVE.B    edInPlace(A3),D0
        BLE.S     EDiskEject.EjectDone          ; no disk
        SUBQ.B    #8,D0                         ; 0 for a disk that is not ejectable. The result has no use here
        NOP
EDiskEject.EjectDone:
        MOVEQ     #0,D0
EDiskEject.EjectErr:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskFormat                                                                               $03E5DA
;
; Control call 6, format. This is code for a RAM disk: it writes a new header, tests the RAM and
; clears all blocks. On a ROM disk the writes have no effect, and the result is 0. The disk keeps
; its files.
;
; EDiskPollTask makes edWrProtect 0 for each disk, thus there is no error wPrErr. The RAM test finds
; no error, because the trap TestManager gives no result back: D6 stays 0.
;
; The value -1 in csParam removes a RAM disk from the drive queue. A ROM disk gives paramErr for it.
;
; In:    Z, D0.L, A3.L, A4.L  as from FindDQE
;        (A4).W  0 or 1 = format, -1 = remove a RAM disk
; Out:   D0.L, Z  0, offLinErr, nsDrvErr, paramErr or wPrErr
; Uses:  D0-D3, D6, D7, A0, A1, A4
; Name:  Apple, EDiskDriver.a:896 (ctlFormat)
; Apple: Drivers/EDisk/EDiskDriver.a:896-970 (later, without the RAM test)
;---------------------------------------------------------------------------------------------------
EDiskFormat:
        BNE.W     EDiskFormat.done              ; no drive, or no disk
        MOVEQ     #paramErr,D0
        MOVE.W    (A4),D1
        SUBQ.W    #1,D1
        BLS.S     EDiskFormat.CheckWrProt       ; 0 or 1: format
        ADDQ.W    #2,D1
        BNE.S     EDiskFormat.done              ; not -1: error
        CMPI.B    #edRAMType,edDriveInfo+3(A3)
        BNE.S     EDiskFormat.done              ; not a RAM disk: error
        LEA       DrvQHdr,A1
        MOVEA.L   A3,A0
        _Dequeue
        MOVEQ     #0,D6                         ; no error in the test
        BRA.S     EDiskFormat.SkipTest
EDiskFormat.CheckWrProt:
        MOVEQ     #wPrErr,D0
        TST.B     edWrProtect(A3)
        BMI.S     EDiskFormat.done
        BSR.W     CreateEDiskHeader             ; write a new header
        ; Test the RAM in pieces of 16 KB. The trap stops the interrupts, and small pieces let the
        ; mouse move between them.
        MOVEM.L   edBlockTbl(A3),A0-A1/A4       ; the table, the start and the end
        MOVE.L    A0,D0
        BNE.S     EDiskFormat.start             ; there is a table: test and clear it too
        MOVEA.L   A1,A0
EDiskFormat.start:
        MOVEQ     #0,D6
        MOVEA.L   A0,A1
EDiskFormat.nextPiece:
        ADDA.W    #$4000,A1                     ; the end of the piece
        MOVEQ     #4,D0                         ; TestManager command 4: the values are in registers
        MOVE.L    #$501,D7                      ; test 5, the fast RAM test from the top down, 1 time
        CMPA.L    A1,A4
        BLT.S     EDiskFormat.SkipTest          ; the piece ends after the end of the disk: stop. The code does not test the rest
        DC.W      $A06B                         ; _TestManager
        MOVEA.L   A1,A0                         ; the next piece starts here
        BRA.S     EDiskFormat.nextPiece
        ; Clear the blocks and the table.
EDiskFormat.SkipTest:
        MOVEM.L   edBlockTbl(A3),A0-A1/A4
        MOVE.L    A0,D2
        BNE.S     EDiskFormat.ClearDisk
        MOVEA.L   A1,A0                         ; no table: the longs below go into blocks that are clear
EDiskFormat.ClearDisk:
        MOVEQ     #0,D0
        TST.L     D6                            ; did the test find an error?
        BEQ.S     EDiskFormat.FormatStart
        MOVEQ     #fmt1Err,D0                   ; this cannot occur
        BRA.S     EDiskFormat.done
EDiskFormat.nextBlock:
        MOVEQ     #512/4-1,D1
EDiskFormat.BlockLoop:
        MOVE.L    D0,(A1)+                      ; the next long
        DBF       D1,EDiskFormat.BlockLoop
        MOVE.L    D0,(A0)+                      ; the entry of the block in the table
EDiskFormat.FormatStart:
        CMPA.L    A1,A4                         ; are there more blocks?
        BHI.S     EDiskFormat.nextBlock
EDiskFormat.done:
        MOVE.L    D0,-(SP)                      ; only sets the condition codes
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskVerify                                                                               $03E65A
;
; Control call 5, verify. In Apple's driver the table has a checksum for each block, and the routine
; compares them. This ROM disk has the form and the offset of the block in the table, and the
; routine is not changed for that. Thus the first comparison fails: the sum of the first 512 bytes
; is $48FB6002, and the entry is $02000000. A verify of the ROM disk always gives verErr.
;
; In:    Z, D0.L, A3.L  as from FindDQE
; Out:   D0.L  verErr, offLinErr or nsDrvErr. 0 for a disk without a table
; Uses:  D0, D1, D3, A0, A1, A4
; Name:  Apple, EDiskDriver.a:976 (ctlVerify)
; Apple: Drivers/EDisk/EDiskDriver.a:976-998
;---------------------------------------------------------------------------------------------------
EDiskVerify:
        BNE.S     EDiskVerify.done              ; no drive, or no disk
        MOVEM.L   edBlockTbl(A3),A0-A1/A4
        MOVE.L    A0,D0
        BEQ.S     EDiskVerify.done              ; no table: no error
        MOVEQ     #0,D0                         ; the sum. After a good block it is 0 again
EDiskVerify.nextBlock:
        CMPA.L    A1,A4
        BLS.S     EDiskVerify.done              ; the end of the disk
        MOVEQ     #512/4-1,D1
EDiskVerify.BlockLoop:
        MOVE.L    (A1)+,D3                      ; the next long
        ADD.L     D0,D0                         ; the sum rotates to the left: ADDX adds the bit that comes out
        ADDX.L    D3,D0
        DBF       D1,EDiskVerify.BlockLoop
        SUB.L     (A0)+,D0                      ; the checksum
        BEQ.S     EDiskVerify.nextBlock
        MOVEQ     #verErr,D0
EDiskVerify.done:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskFmtList                                                                              $03E680
;
; Status call 6: gives the list of formats. A ROM disk has one: its size.
;
; In:    Z, D0.L, A3.L, A4.L  as from FindDQE
;        (A4).W   the number of entries that the program has space for
;        2(A4).L  the address of the list
; Out:   (A4).W  1
;        the list: the number of blocks, and $40000000 for the format that the disk has now
;        D0.L  0, offLinErr, nsDrvErr or paramErr
; Uses:  D0, A4
; Name:  Apple, EDiskDriver.a:1004 (statFmtLst)
; Apple: Drivers/EDisk/EDiskDriver.a:1004-1016
;---------------------------------------------------------------------------------------------------
EDiskFmtList:
        BNE.S     EDiskFmtList.done             ; no drive, or no disk
        MOVEQ     #paramErr,D0
        TST.W     (A4)
        BLE.S     EDiskFmtList.done             ; no space
        MOVE.W    #1,(A4)+
        MOVEA.L   (A4),A4
        MOVE.L    dQDrvSz(A3),D0                ; the low word of the size is first
        SWAP      D0
        MOVE.L    D0,(A4)+
        MOVE.L    #$40000000,(A4)
        MOVEQ     #0,D0
EDiskFmtList.done:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskDrvStatus                                                                            $03E6A0
;
; Status call 8: gives the state of the drive. The first word is the track, always 0. After it come
; the 4 bytes from edWrProtect, and the drive queue element.
;
; In:    D1.L, A3.L, A4.L  as from FindDQE
; Out:   22 bytes at (A4)
;        D0.L  0, or nsDrvErr
; Uses:  D0, A0, A1
; Name:  Apple, EDiskDriver.a:1022 (statDrvSts)
; Apple: Drivers/EDisk/EDiskDriver.a:1022-1030
;---------------------------------------------------------------------------------------------------
EDiskDrvStatus:
        MOVE.L    D1,D0                         ; a drive without a disk is no error
        BNE.S     EDiskDrvStatus.done
        MOVEA.L   A4,A1
        CLR.W     (A1)+                         ; the track
        LEA       edWrProtect(A3),A0
        MOVEQ     #dQDrvSz2+2-edWrProtect,D0
        _BlockMove
EDiskDrvStatus.done:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskRAMSize                                                                              $03E6B2
;
; Status call $4544 ('ED'): gives the size of the RAM disk. The Classic has no RAM disk, and
; EDiskOpen stores a random value. The routine ignores all errors, and the result is that of
; FindDQE.
;
; In:    A2.L, A4.L, D0.L  as from FindDQE
; Out:   (A4).L  the value that D6 had at the open
; Uses:  none
; Name:  Apple, EDiskDriver.a:1035 (statDrvSize)
; Apple: Drivers/EDisk/EDiskDriver.a:1035-1037 (later, from the record of the drive)
;---------------------------------------------------------------------------------------------------
EDiskRAMSize:
        MOVE.L    edRAMSize(A2),(A4)
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskDriveInfo                                                                            $03E6B8
;
; Control call 23: gives the type of the drive.
;
; In:    D1.L, A3.L, A4.L  as from FindDQE
; Out:   (A4).L  $0411: a primary, internal ROM disk that is not ejectable
;        D0.L  0, or nsDrvErr
; Uses:  D0
; Name:  Apple, EDiskDriver.a:1042 (ctlDriveInfo)
; Apple: Drivers/EDisk/EDiskDriver.a:1042-1046
;---------------------------------------------------------------------------------------------------
EDiskDriveInfo:
        MOVE.L    D1,D0
        BNE.S     EDiskDriveInfo.done
        MOVE.L    edDriveInfo(A3),(A4)
EDiskDriveInfo.done:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskDriveIcon                                                                            $03E6C2
;
; Control call 21: gives the icon of the drive. The routine continues in EDiskMediaIcon.
;
; In:    D1.L, A2.L, A3.L, A4.L  as from FindDQE
; Out:   as for EDiskMediaIcon
; Uses:  D0, D1, A0, A1
; Name:  Apple, EDiskDriver.a:1052 (ctlDriveIcon)
; Apple: Drivers/EDisk/EDiskDriver.a:1052-1054
;---------------------------------------------------------------------------------------------------
EDiskDriveIcon:
        MOVEA.L   edDriveIcon(A3),A0
        BRA.S     IconCommon

;---------------------------------------------------------------------------------------------------
; EDiskMediaIcon                                                                            $03E6C8
;
; Control call 22: gives the icon of the disk. The routine copies the icon, its mask and the text
; for Get Info into the variables, and gives the address of the copy. The Classic has the same icon
; for the disk and the drive.
;
; In:    D1.L, A2.L, A3.L, A4.L  as from FindDQE
; Out:   (A4).L  the address of the icon, its mask and the text
;        D0.L  0, nsDrvErr, or controlErr if there is no icon
; Uses:  D0, D1, A0, A1
; Name:  Apple, EDiskDriver.a:1059 (ctlMediaIcon)
; Apple: Drivers/EDisk/EDiskDriver.a:1059-1090
;---------------------------------------------------------------------------------------------------
EDiskMediaIcon:
        MOVEA.L   edMediaIcon(A3),A0
IconCommon:
        MOVE.L    D1,D0                         ; a drive without a disk is no error
        BNE.S     EDiskMediaIcon.done
        MOVEQ     #controlErr,D0
        MOVE.L    A0,D1
        BEQ.S     EDiskMediaIcon.done           ; no icon
        LEA       edIconBuf(A2),A1
        MOVE.L    A1,(A4)
        MOVE.L    #edIconSize,D0
        _BlockMove
        LEA       edWhereBuf(A2),A1
        CLR.B     (A1)                          ; an empty text, if there is none
        MOVE.L    edWhere(A3),D1
        BEQ.S     EDiskMediaIcon.done           ; no text. D0 is 0 from BlockMove
        MOVEA.L   D1,A0
        MOVEQ     #1,D0                         ; the length byte too
        ADD.B     (A0),D0
        CMPI.W    #edWhereMax,D0
        BLS.S     EDiskMediaIcon.CopyString
        MOVEQ     #edWhereMax,D0                ; cut a text that is too long
EDiskMediaIcon.CopyString:
        _BlockMove
EDiskMediaIcon.done:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskSaveStart                                                                            $03E702
;
; Control call $504D ('PM'): writes the start-up application to the parameter RAM. The Finder on the
; ROM disk makes this call if the user selects a start-up application on a server volume. The
; application Launch on the ROM disk reads the values at the start: it looks for a volume of a
; server, opens the folder and launches the application.
;
; In:    A0.L  the parameter block
;        csParam.L    the address of the name of the application. The routine saves 16 bytes
;        csParam+4.L  the directory ID of its folder
; Out:   D0.W  the result of the last WriteXPRam. It replaces an error of FindDQE
; Uses:  D0, A0, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
EDiskSaveStart:
        MOVEA.L   A0,A3
        MOVEA.L   csParam(A3),A0
        MOVE.L    #$1000F0,D0                   ; 16 bytes at $F0
        _WriteXPRam
        LEA       csParam+4(A3),A0              ; the long itself, not its address
        MOVE.L    #$40067,D0                    ; 4 bytes at $67
        _WriteXPRam
        RTS

;---------------------------------------------------------------------------------------------------
; FindDQE                                                                                   $03E71E
;
; Finds the drive queue element of a request. It also adds 1 to edActive, thus EDiskPollTask waits
; until EDiskDone subtracts it.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.L, Z  0, offLinErr or nsDrvErr
;        D1.L  0 or nsDrvErr
;        A2.L  the variables of the driver
;        A3.L  the drive queue element
;        A4.L  csParam in the parameter block
; Uses:  D0-D3, A2-A4, and what the code in edFindPatch changes
; Name:  Apple, EDiskDriver.a:1112
; Apple: Drivers/EDisk/EDiskDriver.a:1112-1156
;---------------------------------------------------------------------------------------------------
FindDQE:
        MOVEA.L   dCtlStorage(A1),A2
        ADDQ.B    #1,edActive(A2)
        JSR       edFindPatch(A2)
        LEA       DrvQHdr+qHead-qLink,A3
        MOVE.W    ioDrvNum(A0),D2
        BPL.S     FindDQE.search
        NEG.W     D2                            ; a negative number means the same drive
FindDQE.search:
        MOVE.L    qLink(A3),D3                  ; the next element of the queue
        BEQ.S     FindDQE.notFound              ; the end of the queue
        MOVEA.L   D3,A3
        CMP.W     dQDrive(A3),D2
        BNE.S     FindDQE.search
        MOVE.W    dCtlRefNum(A1),D2
        CMP.W     dQRefNum(A3),D2
        BNE.S     FindDQE.search                ; the drive of a different driver
        MOVEQ     #0,D1                         ; there is such a drive
        TST.B     edInPlace(A3)
        BLE.S     FindDQE.offLine               ; no disk
        MOVEQ     #0,D0
FindDQE.done:
        LEA       csParam(A0),A4                ; LEA does not change the condition codes
        RTS
FindDQE.offLine:
        MOVEQ     #offLinErr,D0
        BRA.S     FindDQE.done
FindDQE.notFound:
        MOVEQ     #nsDrvErr,D1
        MOVEQ     #nsDrvErr,D0
        BRA.S     FindDQE.done
EDiskDone:
        ; EDiskDone (EDiskDriver.a:1173-1183): the end of each prime, control
        ; and status call. D0.W is the result, A2 the variables, and the trap word is on the stack.
        ; The code goes to IODone, or returns if the call is immediate.
        SUBQ.B    #1,edActive(A2)               ; the poll task can operate again
        MOVEA.L   edDCE(A2),A1
        BTST      #1,(SP)+                      ; the bit noQueueBit of the trap word. The high byte is first
        BNE.S     FindDQE.immed                 ; immediate: no IODone
        MOVE.L    JIODone,-(SP)
FindDQE.immed:
        EXT.L     D0
        BEQ.S     FindDQE.atExit                ; no error
        MOVE.W    D0,DskErr
FindDQE.atExit:
        RTS                                     ; to IODone, or to the caller

;---------------------------------------------------------------------------------------------------
; EDiskPollTask                                                                             $03E780
;
; The VBL task of .EDisk. It examines each drive of the driver at intervals of 17 ticks, and gives a
; disk-inserted event for a disk that is not mounted. In Apple's full driver it also finds the
; insertion of a RAM or ROM card. A ROM disk is always there.
;
; The first time that it finds a disk, the task gets the addresses and the size from the header of
; the disk. The changes of the state of a drive are:
;
;        edInserted  the last 3 polls are 0      no disk: after an eject, edInPlace becomes 0
;                    the last 3 polls are not equal   wait
;                    the last 3 polls are 1      a disk: read the header if edInPlace is 0
;
; If the driver does a call, the task waits for 1 tick and tries again.
;
; In:    A0.L  the VBL task in the variables of the driver
; Out:   none
; Uses:  D0-D3, A0-A3
; Name:  Apple, EDiskDriver.a:1354
; Apple: Drivers/EDisk/EDiskDriver.a:1354-1525 (later, with RAM disks and cards)
;---------------------------------------------------------------------------------------------------
EDiskPollTask:
        LEA       -edVTask(A0),A2               ; the variables of the driver
        LEA       DrvQHdr+qHead-qLink,A3
        MOVEA.L   edDCE(A2),A1
        MOVE.W    dCtlRefNum(A1),D3
        TST.B     edActive(A2)
        BEQ.S     EDiskPollTask.next
        ADDQ.W    #1,edVTask+vblCount(A2)       ; the count is 0 now: come back at the next tick
        RTS
EDiskPollTask.search:
        MOVEA.L   D2,A3                         ; the next element of the queue
        CMP.W     dQRefNum(A3),D3
        BEQ.S     EDiskPollTask.CheckDrive
EDiskPollTask.next:
        MOVE.L    qLink(A3),D2
        BNE.S     EDiskPollTask.search
        MOVE.W    #edPollRate,edVTask+vblCount(A2)
        RTS
        ; Put the result of this poll into edInserted. -1 + 1 sets the X flag, and ADDX moves it
        ; into bit 0. In Apple's full driver a call of the hardware routine gives the -1 or 0.
EDiskPollTask.CheckDrive:
        MOVEQ     #-1,D0                        ; always inserted
        ADDQ.W    #1,D0
        MOVE.B    edInserted(A3),D1
        ADDX.B    D1,D1
        MOVE.B    D1,edInserted(A3)
        MOVEQ     #7,D0                         ; the last 3 polls
        AND.B     D0,D1
        BNE.S     EDiskPollTask.CheckOnLine     ; not 3 times 0
        ; No disk. This cannot occur here.
        TST.B     edInPlace(A3)
        BPL.S     EDiskPollTask.next            ; there is no eject in progress
        CLR.B     edInPlace(A3)
        BRA.S     EDiskPollTask.next
EDiskPollTask.CheckOnLine:
        CMP.B     D0,D1
        BNE.S     EDiskPollTask.next            ; not stable
        TST.B     edInPlace(A3)
        BMI.S     EDiskPollTask.next            ; an eject is in progress
        BEQ.S     EDiskPollTask.OnLine          ; a new disk: read its header
        ; The disk is there. If there was no event for it, make one now. The message has the drive
        ; number in the low word.
EDiskPollTask.mount:
        BTST      #edMounted,edFlags(A3)
        BNE.S     EDiskPollTask.next            ; there was an event
        MOVEQ     #diskInsertEvt,D0
        MOVEA.L   D0,A0
        MOVE.W    dQDrive(A3),D0
        _PostEvent
        BNE.S     EDiskPollTask.next            ; no event: try again at the next poll
        BSET      #edMounted,edFlags(A3)
        BRA.S     EDiskPollTask.next
        ; A new disk. Get its data from the header.
EDiskPollTask.OnLine:
        MOVE.B    edInPlaceInit(A3),edInPlace(A3) ; a new disk
        MOVE.L    edHeader(A3),D0
        MOVEA.L   D0,A0
        MOVE.L    HdrFormatTime(A0),edFmtTime(A3)
        MOVE.L    HdrFormatTicks(A0),edFmtTicks(A3)
        CLR.B     edWrProtect(A3)               ; no write protection, for AppleShare Prep. Apple's later driver writes $FF for a ROM disk
        BRA.S     EDiskPollTask.SetupROMDisk
        ; A disk without a good header becomes an empty disk.
EDiskPollTask.UpdateBasePtrs:
        MOVEM.L   D0-D1,edBlockTbl(A3)          ; also edDataStart
EDiskPollTask.SetupDriveSize:
        SUB.L     D1,D2                         ; end - start
        BCC.S     EDiskPollTask.DriveSizeOK
        MOVE.L    D1,edDataEnd(A3)              ; the end is before the start: size 0
        MOVEQ     #0,D2
EDiskPollTask.DriveSizeOK:
        ROL.L     #7,D2                         ; divides by 512 and changes the 2 words: 16 - 9 = 7
        MOVE.L    D2,dQDrvSz(A3)                ; the low word of the number of blocks, then the high word
        BRA.S     EDiskPollTask.mount
EDiskPollTask.SetupROMDisk:
        MOVE.L    A0,D0                         ; the header
        LEA       HeaderTemplate(PC),A1
        LEA       HdrBlockSize(A0),A0
        MOVEQ     #3,D2
EDiskPollTask.cmpLoop:
        CMPM.L    (A0)+,(A1)+                   ; the first 16 bytes
        DBNE      D2,EDiskPollTask.cmpLoop
        BEQ.S     EDiskPollTask.SigOK
        MOVE.L    D0,D1                         ; not equal: start = end = the header
        MOVE.L    D1,D2
        BRA.S     EDiskPollTask.UpdateBasePtrs
EDiskPollTask.SigOK:
        MOVE.L    (A0)+,D0                      ; the size of the disk
        ADDQ.W    #8,A0                         ; now at edhBlockTbl
        LEA       edBlockTbl(A3),A1
        MOVEQ     #5,D2                         ; the 6 offsets, for edBlockTbl to edWhere
        MOVE.L    HdrDriveInfo-edhBlockTbl(A0),D1
        BEQ.S     EDiskPollTask.offsetLoop      ; 0: the value of PrimaryROMdisk stays
        MOVE.L    D1,edDriveInfo(A3)
        ; Change each offset to an address. An offset that is 0, or past the end of the disk, does
        ; not change the record. The header of this ROM disk has offsets only for the table, the
        ; start and the end.
EDiskPollTask.offsetLoop:
        ADDQ.L    #4,A1
        MOVE.L    (A0)+,D1
        BEQ.S     EDiskPollTask.nextOffset      ; none
        CMP.L     D0,D1
        BHI.S     EDiskPollTask.nextOffset      ; past the end
        ADD.L     edHeader(A3),D1
        MOVE.L    D1,-4(A1)
EDiskPollTask.nextOffset:
        DBF       D2,EDiskPollTask.offsetLoop
        MOVEM.L   edDataStart(A3),D1-D2         ; the start and the end
        BRA.S     EDiskPollTask.SetupDriveSize

;---------------------------------------------------------------------------------------------------
; CreateEDiskHeader                                                                         $03E87A
;
; Writes a new header to a disk, with the time of the format as an identification. On a ROM disk the
; writes have no effect. But the routine also changes edFmtTime and edFmtTicks in the record of the
; drive.
;
; In:    A3.L  the drive queue element
; Out:   none
; Uses:  D0-D3, A0, A1
; Name:  Apple, EDiskDriver.a:1619
; Apple: Drivers/EDisk/EDiskDriver.a:1619-1659
;---------------------------------------------------------------------------------------------------
CreateEDiskHeader:
        MOVE.L    edHeader(A3),D0
        BEQ.S     CreateEDiskHeader.done        ; a disk without a header
        MOVEA.L   D0,A0
        MOVEQ     #edhSize/4-1,D3
CreateEDiskHeader.clrLoop:
        CLR.L     (A0)+
        DBF       D3,CreateEDiskHeader.clrLoop
        LEA       HeaderTemplate(PC),A1
        LEA       HdrBlockSize-edhSize(A0),A0
        MOVEQ     #3,D3                         ; the first 16 bytes
CreateEDiskHeader.cpyLoop:
        MOVE.L    (A1)+,(A0)+
        DBF       D3,CreateEDiskHeader.cpyLoop
        MOVE.L    edDataEnd(A3),D2
        SUB.L     D0,D2                         ; the size of the disk, with the header
        MOVE.L    D2,(A0)+                      ; HdrDeviceSize
        LEA       edFmtTime(A3),A1
        MOVE.L    Time,(A1)
        MOVE.L    (A1)+,(A0)+                   ; HdrFormatTime
        MOVE.L    Ticks,(A1)
        MOVE.L    (A1)+,(A0)+                   ; HdrFormatTicks
        MOVEQ     #5,D3                         ; the 6 addresses from edBlockTbl to edWhere
CreateEDiskHeader.offsetLoop:
        ADDQ.L    #4,A0                         ; if the address is not on the disk, the offset stays 0
        MOVE.L    (A1)+,D1
        SUB.L     D0,D1                         ; the offset from the header
        CMP.L     D1,D2
        BCS.S     CreateEDiskHeader.nextOffset  ; not on the disk
        MOVE.L    D1,-4(A0)
CreateEDiskHeader.nextOffset:
        DBF       D3,CreateEDiskHeader.offsetLoop
CreateEDiskHeader.done:
        RTS
HeaderTemplate:
        ; The first 16 bytes of the header of a disk, from HdrBlockSize.
        DC.W      edhSize                       ; the size of the header
        DC.W      1                             ; its version
        DC.B      'EDisk Gary D'                ; Gary Davidian wrote the driver
ROMDiskName:
        ; The text for Get Info in the Finder. Apple's source has 'Internal ROM Disk' here.
        DC.B      29,'hiding inside this machine...'
ROMDiskMediaIcon:
        ; The icon of the disk and of the drive.
        DC.L      $7FFFFFF0                     ; .###########################....
        DC.L      $81000108                     ; #......#...............#....#...
        DC.L      $81007104                     ; #......#.........###...#.....#..
        DC.L      $81008902                     ; #......#........#...#..#......#.
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $8100BFFD                     ; #......#........#.############.#
        DC.L      $8100C00D                     ; #......#........##..........##.#
        DC.L      $81008015                     ; #......#........#..........#.#.#
        DC.L      $80FF0025                     ; #.......########..........#..#.#
        DC.L      $80020049                     ; #.............#..........#..#..#
        DC.L      $80040099                     ; #............#..........#..##..#
        DC.L      $80080129                     ; #...........#..........#..#.#..#
        DC.L      $80100269                     ; #..........#..........#..##.#..#
        DC.L      $802004A9                     ; #.........#..........#..#.#.#..#
        DC.L      $804009A9                     ; #........#..........#..##.#.#..#
        DC.L      $808012A9                     ; #.......#..........#..#.#.#.#..#
        DC.L      $810026A1                     ; #......#..........#..##.#.#....#
        DC.L      $82004AA1                     ; #.....#..........#..#.#.#.#....#
        DC.L      $84009A81                     ; #....#..........#..##.#.#......#
        DC.L      $8FFF2A81                     ; #...############..#.#.#.#......#
        DC.L      $88016A01                     ; #...#..........#.##.#.#........#
        DC.L      $8801AA01                     ; #...#..........##.#.#.#........#
        DC.L      $8FFFA801                     ; #...#############.#.#..........#
        DC.L      $8540A801                     ; #....#.#.#......#.#.#..........#
        DC.L      $8500A001                     ; #....#.#........#.#............#
        DC.L      $8500A001                     ; #....#.#........#.#............#
        DC.L      $84008001                     ; #....#..........#..............#
        DC.L      $84008001                     ; #....#..........#..............#
        DC.L      $80000001                     ; #..............................#
        DC.L      $FFFFFFFE                     ; ###############################.
        ; Its mask.
        DC.L      $7FFFFFF0                     ; .###########################....
        DC.L      $FFFFFFF8                     ; #############################...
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
        DC.L      $FFFFFFFE                     ; ###############################.
