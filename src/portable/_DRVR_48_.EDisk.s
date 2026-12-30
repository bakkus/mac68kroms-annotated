; _DRVR_48_.EDisk.s
; DRVR 48: the driver .EDisk for RAM disks and ROM disks (Drivers/EDisk/EDiskDriver.a)
; $029C24-$02A93C
;
; .EDisk makes a drive of memory, thus the File Manager can use the memory as a disk. InitIOMgr
; (InitIOMgr.s) opens the driver at each start, after .Sony. Its reference number is -49.
;
; THE DISKS. EDiskOpen makes the drives in this order:
;
;     SLIM card, lower   memory at $700000, registers at $F00030   only if bit 3 of $FC0200 is 1
;     SLIM card, upper   memory at $500000, registers at $F00000   the same
;     RAM disk           from MemTop down                          size in byte $76 of the
;                                                                  parameter RAM, * 64 KB
;     ROM disks          at a multiple of 64 KB                    from ROMBase to $E00000
;
; The start code keeps the memory of the RAM disk only if 512 KB or more stay for programs. If not,
; the area starts below BufPtr, and EDiskOpen makes no RAM disk. A ROM disk starts with a header
; that has the text 'EDisk Gary D'.
;
; RECORDS. Each drive has a record of 72 bytes. Its last part is the drive queue element, and the
; other fields have negative offsets from it, for example edHeader. A3 points to the element in most
; routines. The field edHandler has the address of the routine for the hardware: SLIMHandler,
; RAMDiskHandler or ROMDiskHandler. HWDependent calls it with the number of a function, from
; edIsInserted (0) to edEjectIt (4). The driver has 324 bytes of variables, with the VBL task and a
; buffer for an icon.
;
; edInPlace has the state of a drive: 0 = no disk, 2 = a card, 8 = a ROM disk, $48 = the RAM disk.
; It is negative during the eject of a card.
;
; THE HEADER. A ROM disk and a card have a header of 512 bytes. The offsets in it start at the
; header, and 0 = none.
;
;     $80   size of the header, 512        $9C   offset of the table of the checksums
;     $82   version, 1                     $A0   offset of the first block
;     $84   'EDisk Gary D'                 $A4   offset of the end of the last block
;     $90   size of the disk               $A8   offsets of the 2 icons and of the text
;     $94   time and ticks of the format   $B4   type of the drive
;
; A format call writes the header of a card with RAM. The RAM disk has no header: the table of the
; checksums is at its start, and the blocks come after it.
;
; CHECKSUMS. The table has a long for each block of 512 bytes. For each long of the block, the code
; rotates the sum by 1 bit to the left and adds the long. A read compares the sum with the table. A
; write puts it there. A disk can also have no table.
;
; THE POLL. EDiskPollTask, the VBL task, looks at each drive at intervals of 17 ticks. If it finds a
; new disk, it gets the addresses from the header, or calculates them for a disk in RAM. Then it
; gives the disk-inserted event. After an eject of the RAM disk or a ROM disk it gives the event
; again, thus the disk comes back. During a call of the driver, the task only waits.
;
; CALLS.
;
;     control   1 KillIO, 5 verify, 6 format, 7 eject, 21 and 22 icons, 23 type of the drive.
;               The table is ControlDecode
;     status    6 list of formats, 8 state of the drive, $4544 size of the RAM disk. The table is
;               StatusDecode
;
; FindDQE finds the drive for each call, but not for an unknown csCode. EDiskDone ends each call.
; The variables edFindPatch and edPrimePatch are for the code of a patch. EDiskOpen puts an RTS into
; each of them.
;
; FAULTS. EDiskOpen, CreateEDrive, EDiskPrime, EDiskStatus and EDiskFormat have faults.

        DC.L      $C0000D18,$0000006C           ; block header of the Memory Manager: size, and offset of the master pointer in the zone
        ; The header of the driver .EDisk.
EDiskDRVR:
        DC.W      $4F00                         ; drvrFlags: lock in memory, and accept all types of calls
        DC.W      0,0,0                         ; no drvrDelay, no events, no menu
        DC.W      EDiskOpen-EDiskDRVR           ; open
        DC.W      EDiskPrime-EDiskDRVR          ; prime
        DC.W      EDiskControl-EDiskDRVR        ; control
        DC.W      EDiskStatus-EDiskDRVR         ; status
        DC.W      EDiskClose-EDiskDRVR          ; close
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
        DC.W      -1,controlErr
InitTable:
        ; The first values for the records of the drives, 18 bytes for each. The offsets start at
        ; the end of their word. EDiskOpen and CreateEDrive use the 4 tables one after the other,
        ; and the table after them for each other ROM disk.
        ; 1. A memory card in the lower SLIM drive.
        DC.L      slim1RegBase                  ; edSLIMReg: the registers of the drive
        DC.W      SLIMHandler-InitTable-6       ; edHandler
        DC.W      SLIMMediaIcon-InitTable-8     ; edMediaIcon
        DC.W      SLIMLowerIcon-InitTable-10    ; edDriveIcon
        DC.W      SlimDrive1Name-InitTable-12   ; edWhere
        DC.L      edSLIMType                    ; edDriveInfo: primary, ejectable
        DC.B      1<<edSumTable                 ; edFlags
        DC.B      2                             ; edInPlaceInit: an ejectable disk
EDiskInitUpper:
        ; 2. A memory card in the upper SLIM drive.
        DC.L      slim0RegBase
        DC.W      SLIMHandler-EDiskInitUpper-6
        DC.W      SLIMMediaIcon-EDiskInitUpper-8
        DC.W      SLIMUpperIcon-EDiskInitUpper-10
        DC.W      SlimDrive0Name-EDiskInitUpper-12
        DC.L      $800+edSLIMType               ; $800 = a secondary drive
        DC.B      1<<edSumTable,2
EDiskInitRAM:
        ; 3. The RAM disk.
        DC.L      0                             ; no registers
        DC.W      RAMDiskHandler-EDiskInitRAM-6
        DC.W      ROMDiskMediaIcon-EDiskInitRAM-8
        DC.W      ROMDiskMediaIcon-EDiskInitRAM-10
        DC.W      RAMDiskName-EDiskInitRAM-12
        DC.L      $400+edRAMType                ; $400 = not ejectable
        DC.B      1<<edSumTable
        DC.B      $48                           ; not ejectable, and it comes back after an eject call
PrimaryROMdisk:
        ; 4. The first ROM disk.
        DC.L      0
        DC.W      ROMDiskHandler-PrimaryROMdisk-6
        DC.W      ROMDiskMediaIcon-PrimaryROMdisk-8
        DC.W      ROMDiskMediaIcon-PrimaryROMdisk-10
        DC.W      ROMDiskName-PrimaryROMdisk-12
        DC.L      $400+edROMType
        DC.B      1<<edSumTable,8
SecondaryROMdisk:
        ; All other ROM disks.
        DC.L      0
        DC.W      ROMDiskHandler-SecondaryROMdisk-6
        DC.W      ROMDiskMediaIcon-SecondaryROMdisk-8
        DC.W      ROMDiskMediaIcon-SecondaryROMdisk-10
        DC.W      ROMDiskName-SecondaryROMdisk-12
        DC.L      $C00+edROMType                ; the only difference: $800 is a secondary drive
        DC.B      1<<edSumTable,8

;---------------------------------------------------------------------------------------------------
; EDiskOpen                                                                                 $029CD0
;
; The open routine of .EDisk. It makes a drive for each disk that has no motor: 2 drives for memory
; cards (SLIM), the RAM disk, and each ROM disk. Then the routine makes the variables of the driver
; and starts the VBL task, which gives the File Manager a disk-inserted event.
;
; The cards need an adapter in the slot. Bit 3 of slimAdapterInfo tells if it is there. The size of
; the RAM disk is in the parameter RAM, in units of 64 KB, and the disk ends at MemTop. A ROM disk
; can start at each 64 KB from the start of the ROM to $E00000.
;
; There is an error if the RAM disk gets no memory. The code goes past CreateEDrive, and A6 stays
; at the table EDiskInitRAM. The first ROM disk gets this table: the type, the name and the handler
; of a RAM disk. EDiskPollTask does not read its header, and the disk has the size 0. If the same
; ROM also appears at a higher address, that copy makes a correct drive, because CheckForRomDisk
; only compares with drives of the type of a ROM disk.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W, ioResult  0, or openErr if there is no drive
; Uses:  D0-D7, A1-A4, A6, and what the ROM of the SLIM adapter changes
; Name:  Apple, EDiskDriver.a:284
; Apple: Drivers/EDisk/EDiskDriver.a:284-383 (later, without the SLIM drives)
;---------------------------------------------------------------------------------------------------
EDiskOpen:
        MOVE.L    A0,-(SP)
        ; Find the highest drive number, but at a minimum 5. The first drive gets the next number.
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
        LEA       InitTable(PC),A6              ; the table for the lower card
        ; Is there an adapter for memory cards? D6 and D5 = the memory of the 2 cards, or 0. A bus
        ; error in this step continues at .noAdapter, with the stack as before.
        MOVEQ     #0,D6
        MOVEQ     #0,D5
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVE.L    BusErrVct,-(SP)
        LEA       EDiskOpen.noAdapter(PC),A0
        MOVE.L    A0,BusErrVct
        MOVEA.L   SP,A2                         ; keep the stack for the bus error
        MOVEQ     #8,D0
        AND.W     slimAdapterInfo,D0
        BEQ.S     EDiskOpen.noAdapter           ; no adapter
        TST.W     slim0RegBase                  ; look at the registers of the 2 drives: a bus error if they are not there
        TST.W     slim1RegBase
        MOVE.L    #slim1RamBase,D6
        MOVE.L    #slim0RamBase,D5
        ; If the ROM of the adapter starts with 'SLIM ROM', call the code after this text.
        LEA       slimAdapterROM,A0
        CMPI.L    #'SLIM',(A0)+
        BNE.S     EDiskOpen.noAdapter
        CMPI.L    #$20524F4D,(A0)+              ; ' ROM'
        BNE.S     EDiskOpen.noAdapter
        JSR       (A0)
EDiskOpen.noAdapter:
        MOVEA.L   A2,SP                         ; a bus error comes here too
        MOVE.L    (SP)+,BusErrVct
        MOVE.W    (SP)+,SR
        ; Make the 2 drives for the cards, first the lower one. The memory of a card starts with its
        ; header. The other addresses are 0 until the poll task finds a card.
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEA.L   D6,A2
        TST.L     D6                            ; Z = 1: no adapter, make no drive
        BSR.W     CreateEDrive
        MOVEA.L   D5,A2
        TST.L     D5                            ; the same for the upper drive
        BSR.W     CreateEDrive
        ; The RAM disk. The start-up code keeps memory for it between BufPtr and MemTop.
        SUBQ.L    #2,SP                         ; space for 1 byte
        MOVEA.L   SP,A0
        MOVE.L    #$10076,D0                    ; 1 byte at address $76
        _ReadXPRam
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0
        SWAP      D0                            ; units of 64 KB
        SUBA.L    A2,A2                         ; a RAM disk has no header
        MOVE.L    MemTop,D3
        MOVE.L    D3,D1
        SUB.L     D0,D1                         ; D1 = its start. The table of the checksums comes first
        CMP.L     BufPtr,D1
        BGE.S     EDiskOpen.haveStart           ; above BufPtr: correct
        MOVE.L    D3,D1                         ; the memory is in use by the system: no RAM disk
EDiskOpen.haveStart:
        CMP.L     D1,D3
        BEQ.S     EDiskOpen.noDisk              ; the size is 0. An error: A6 stays at the table of the RAM disk
        MOVE.L    D0,D6                         ; for edRAMSize
        BSR.W     CreateEDrive
        ; Search the ROM space for ROM disks.
EDiskOpen.noDisk:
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
        ADDA.L    #RomDiskAlign,A2              ; the next 64 KB
        CMPA.L    #edSearchEndHc,A2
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
        MOVE.L    D6,edRAMSize(A2)              ; the size of the RAM disk. If there is none, this is slim1RamBase or 0
        ; Call the poll task 8 times. edInserted starts with $55. If a disk is there, its last 3
        ; bits are 1 after the second poll. Then the task gets the addresses from the header.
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
; CreateEDrive                                                                              $029E14
;
; Makes the record of a drive, with its first values from a table, and puts the drive into the drive
; queue. The record ends with a usual drive queue element, and the fields of the driver have
; negative offsets from it.
;
; In:    Z     1 = make no drive
;        A2.L  the header of the disk, or 0 for the RAM disk
;        A6.L  the table with the first values, 18 bytes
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
        ADDA.W    #$12,A6
        RTS

;---------------------------------------------------------------------------------------------------
; CheckForRomDisk                                                                           $029E5C
;
; Examines if there is the header of a ROM disk at an address, and if it is a new one. A ROM can
; appear more than once in the address space: the 256 KB of this one appear 4 times. Thus a header
; that is equal to the header of a drive that exists is no new disk.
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
        ORI.W     #hiIntMask,SR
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
; EDiskClose                                                                                $029EBC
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
; EDiskPrime                                                                                $029EC0
;
; The prime routine of .EDisk, for all types of disks. If the disk has a table of checksums, the
; routine moves 1 block at a time and calculates its checksum. A read compares it with the table,
; and a write puts it there. Without a table, one _BlockMove does a full read or write.
;
; There are 12 ways to do the work: read, compare (read-verify) or write, for an even or an odd
; buffer address, with or without checksums. The code selects one from a table before the first
; block. The disk is always at even addresses. For an odd buffer, the 68000 cannot move a long, and
; the code moves the 4 bytes of each long by one position in the registers.
;
; There is an error at .PrimeAbort: the MOVEM gives D4 the value 0 that the start put on the stack, and
; not the number of bytes. Thus ioActCount is 0 also after a good call, and dCtlPosition stays.
; After a compare, D4 gets the last checksum, because .VerifyGood puts it at the same position. A
; patch of the System corrects this for a good call (PatchPortableROM.a:1970-2006).
;
; In:    A0.L  the parameter block
;        A1.L  the DCE. dCtlPosition is the position on the disk
; Out:   D0.W  0, nsDrvErr, offLinErr, paramErr, wPrErr, badDCksum or dataVerErr
;        ioActCount  see the error
; Uses:  D0-D7, A0-A6, and what the code in edPrimePatch changes
; Name:  Apple, EDiskDriver.a:566
; Apple: Drivers/EDisk/EDiskDriver.a:566-822 (later)
;---------------------------------------------------------------------------------------------------
EDiskPrime:
        MOVE.W    ioTrap(A0),-(SP)              ; EDiskDone examines the bit for an immediate call
        MOVEQ     #0,D4                         ; the number of bytes that are complete
        MOVEM.L   D4/A0-A1,-(SP)                ; D4 is a position for a long that .VerifyGood writes
        BSR.W     FindDQE
        BNE.W     EDiskPrime.PrimeAbort         ; no such drive, or no disk
        ; Make sure that the request is in the disk, and that it is for full blocks.
        MOVEQ     #paramErr,D0
        MOVE.L    ioByteCount(A0),D1
        BEQ.S     EDiskPrime.PrimeAbort         ; 0 bytes
        MOVE.L    dCtlPosition(A1),D2
        MOVEM.L   edBlockTbl(A3),A4-A6          ; the table, the start and the end
        ADDA.L    D2,A5                         ; A5 = the first byte on the disk
        SUBA.L    A5,A6                         ; A6 = the bytes from there to the end
        CMPA.L    D1,A6
        BLT.S     EDiskPrime.PrimeAbort         ; the request is too long
        MOVE.L    D1,D7
        OR.L      D2,D7
        ANDI.W    #512-1,D7
        BNE.S     EDiskPrime.PrimeAbort
        ; D7 = 0 for a read, 1 for a compare, 2 for a write. A0 = the source, A1 = the destination.
        MOVE.L    ioBuffer(A0),D6
        MOVEQ     #rdVerify,D7
        AND.W     ioPosMode(A0),D7
        SNE       D7
        NEG.B     D7                            ; $FF becomes 1
        CMPI.B    #aWrCmd,ioTrap+1(A0)
        MOVEA.L   A5,A0                         ; this does not change the flags
        MOVEA.L   D6,A1
        BNE.S     EDiskPrime.paramsOK           ; a read or a compare
        MOVEQ     #2,D7
        EXG       A0,A1                         ; a write: from the buffer to the disk
        MOVEQ     #wPrErr,D0
        TST.B     edWrProtect(A3)
        BMI.S     EDiskPrime.PrimeAbort         ; the disk is write-protected
        MOVEQ     #edWritesOn,D0
        BSR.W     HWDependent
        ; Make the number of the way in D7: * 2, + 1 for an odd buffer, * 2, + 1 without a table.
        ; The two bits come through the X flag. The last rotation also multiplies by 2, for the
        ; words of the table.
EDiskPrime.paramsOK:
        ROXR.B    #1,D6                         ; X = 1: the buffer address is odd
        ADDX.B    D7,D7
        MOVE.L    A4,D6
        SUBQ.L    #1,D6                         ; X = 1: A4 was 0, there is no table
        ROXL.W    #2,D7
        LSR.L     #7,D2                         ; D2 / 512 is the number of the block, and each checksum has 4 bytes
        ADDA.L    D2,A4                         ; A4 = the checksum of the first block
        LEA       EDiskPrime.DispatchTable(PC),A5
        ADDA.W    0(A5,D7.W),A5                 ; A5 = the code for this way
        JSR       edPrimePatch(A2)
        MOVE.L    #$200,D3
EDiskPrime.BlockLoop:
        MOVEQ     #0,D5                         ; D5 = the checksum
        MOVEQ     #512/4-1,D2
        JMP       (A5)
EDiskPrime.blockDone:
        ADD.L     D3,D4
        SUB.L     D3,D1                         ; the bytes that are left
        BHI.S     EDiskPrime.BlockLoop
EDiskPrime.PrimeDone:
        MOVEQ     #edWritesOff,D0
        BSR.W     HWDependent
        MOVEQ     #0,D0
EDiskPrime.PrimeAbort:
        MOVEM.L   (SP)+,D4/A0-A1                ; an error: D4 = 0, or the checksum of a compare
        MOVE.L    D4,ioActCount(A0)
        ADD.L     D4,dCtlPosition(A1)
        BRA.W     EDiskDone
        ; Without a table, for a read or a write: all blocks in one step.
EDiskPrime.ReadWrite:
        MOVE.L    D1,D0
        _BlockMove
        MOVE.L    D1,D4
        BRA.S     EDiskPrime.PrimeDone
        ; Read to an even address, with checksums.
EDiskPrime.ReadEvenXsum:
        MOVEQ     #512/8-1,D2
EDiskPrime.ReadEvenLoop:
        MOVE.L    (A0)+,D7
        ADD.L     D5,D5                         ; the checksum rotates by 1 bit to the left
        ADDX.L    D7,D5                         ; and the data comes to it
        MOVE.L    D7,(A1)+
        MOVE.L    (A0)+,D7
        ADD.L     D5,D5
        ADDX.L    D7,D5
        MOVE.L    D7,(A1)+
        DBF       D2,EDiskPrime.ReadEvenLoop
EDiskPrime.ReadDone:
        CMP.L     (A4)+,D5                      ; the checksum from the table
        BEQ.S     EDiskPrime.blockDone
        MOVEQ     #badDCksum,D0
        BRA.S     EDiskPrime.PrimeAbort
        ; Read to an odd address, with checksums. The code writes longs from the even address 3
        ; bytes below. D7 keeps the last 3 bytes for the next long. Letters show the data: D6 =
        ; A B C D.
EDiskPrime.ReadOddXsum:
        SUBQ.L    #3,A1
        MOVE.L    (A1),D7                       ; the 3 bytes before the buffer must stay
        ADDQ.L    #6,A5                         ; for the next block, go past these 3 instructions
EDiskPrime.readOddLoop:
        MOVE.L    (A0)+,D6                      ; A B C D
        ADD.L     D5,D5
        ADDX.L    D6,D5
        ROL.L     #8,D6                         ; B C D A
        MOVE.B    D6,D7                         ; the A comes after the 3 bytes from before
        MOVE.L    D7,(A1)+
        MOVE.L    D6,D7                         ; B C D for the next long
        DBF       D2,EDiskPrime.readOddLoop
        MOVE.B    3(A1),D7                      ; the last long: keep the byte after the buffer
        MOVE.L    D7,(A1)
        BRA.S     EDiskPrime.ReadDone
        ; Compare with an even address. Without a table, the checksum goes to the stack, and the
        ; test at .ReadDone looks there.
EDiskPrime.VerifyEven:
        MOVEA.L   SP,A4
EDiskPrime.VerifyEvenLoop:
        MOVE.L    (A0)+,D7
        ADD.L     D5,D5
        ADDX.L    D7,D5
        CMP.L     (A1)+,D7
        DBNE      D2,EDiskPrime.VerifyEvenLoop
        BEQ.S     EDiskPrime.VerifyGood
EDiskPrime.VerifyError:
        MOVEQ     #dataVerErr,D0
        BRA.S     EDiskPrime.PrimeAbort
        ; Compare with an odd address.
EDiskPrime.VerifyOddXsum:
        LEA       EDiskPrime.VerifyOddLoop(PC),A5 ; for the next block, start at the loop
EDiskPrime.VerifyOddSetup:
        SUBQ.L    #1,A1
        MOVE.L    (A1)+,D6                      ; x A B C
        ROL.L     #8,D6                         ; A B C x
        JMP       (A5)
EDiskPrime.VerifyOdd:
        ADDQ.L    #4,A5                         ; for the next block, start 4 bytes after here
        BRA.S     EDiskPrime.VerifyOddSetup
        MOVEA.L   SP,A4                         ; no table: the checksum goes to the stack
EDiskPrime.VerifyOddLoop:
        MOVE.L    D6,D7                         ; A B C x
        MOVE.L    (A1)+,D6                      ; D E F G
        ROL.L     #8,D6                         ; E F G D
        MOVE.B    D6,D7                         ; A B C D
        ADD.L     D5,D5
        ADDX.L    D7,D5
        CMP.L     (A0)+,D7
        DBNE      D2,EDiskPrime.VerifyOddLoop
        BNE.S     EDiskPrime.VerifyError
EDiskPrime.VerifyGood:
        MOVE.L    D5,(SP)                       ; for the ways without a table. It also changes the long that .PrimeAbort gives to D4
        BRA.S     EDiskPrime.ReadDone
        ; Write from an even address, with checksums.
EDiskPrime.WriteEvenXsum:
        MOVEQ     #512/8-1,D2
EDiskPrime.WriteEvenLoop:
        MOVE.L    (A0)+,D7
        ADD.L     D5,D5
        ADDX.L    D7,D5
        MOVE.L    D7,(A1)+
        MOVE.L    (A0)+,D7
        ADD.L     D5,D5
        ADDX.L    D7,D5
        MOVE.L    D7,(A1)+
        DBF       D2,EDiskPrime.WriteEvenLoop
EDiskPrime.WriteDone:
        MOVE.L    D5,(A4)+                      ; into the table
        BRA.W     EDiskPrime.blockDone
        ; Write from an odd address, with checksums.
EDiskPrime.WriteOddXsum:
        SUBQ.L    #1,A0
        MOVE.L    (A0)+,D7                      ; x A B C
        ROL.L     #8,D7                         ; A B C x
        ADDQ.L    #8,A5                         ; for the next block, go past these 4 instructions
EDiskPrime.writeOddLoop:
        MOVE.L    (A0)+,D6                      ; D E F G
        ROL.L     #8,D6                         ; E F G D
        MOVE.B    D6,D7                         ; A B C D
        ADD.L     D5,D5
        ADDX.L    D7,D5
        MOVE.L    D7,(A1)+
        MOVE.L    D6,D7
        DBF       D2,EDiskPrime.writeOddLoop
        BRA.S     EDiskPrime.WriteDone
EDiskPrime.DispatchTable:
        DC.W      EDiskPrime.ReadEvenXsum-EDiskPrime.DispatchTable ; read, even address, checksums
        DC.W      EDiskPrime.ReadWrite-EDiskPrime.DispatchTable ; read, even
        DC.W      EDiskPrime.ReadOddXsum-EDiskPrime.DispatchTable ; read, odd address, checksums
        DC.W      EDiskPrime.ReadWrite-EDiskPrime.DispatchTable ; read, odd
        DC.W      EDiskPrime.VerifyEvenLoop-EDiskPrime.DispatchTable ; compare, even, checksums
        DC.W      EDiskPrime.VerifyEven-EDiskPrime.DispatchTable ; compare, even
        DC.W      EDiskPrime.VerifyOddXsum-EDiskPrime.DispatchTable ; compare, odd, checksums
        DC.W      EDiskPrime.VerifyOdd-EDiskPrime.DispatchTable ; compare, odd
        DC.W      EDiskPrime.WriteEvenXsum-EDiskPrime.DispatchTable ; write, even, checksums
        DC.W      EDiskPrime.ReadWrite-EDiskPrime.DispatchTable ; write, even
        DC.W      EDiskPrime.WriteOddXsum-EDiskPrime.DispatchTable ; write, odd, checksums
        DC.W      EDiskPrime.ReadWrite-EDiskPrime.DispatchTable ; write, odd

;---------------------------------------------------------------------------------------------------
; EDiskControl                                                                              $02A03A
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
; EDiskStatus                                                                               $02A040
;
; The status routine of .EDisk. It finds the csCode in a table and calls the routine for it, after
; FindDQE. The routine then returns to EDiskDone.
;
; There is a fault. For a csCode that is not in the table, the routine does not call FindDQE, but it
; goes to EDiskDone. FindDQE adds 1 to edActive and EDiskDone subtracts 1. Thus edActive becomes
; -1, and EDiskPollTask only waits at each tick. After that, the driver does not find a new card. If
; a program ejects the RAM disk or a ROM disk, the disk can come back only during a different call
; of the driver, when edActive is 0. After a second unknown csCode edActive is -2. It is then -1
; during a call, and the disk does not come back. Version H6 of Apple's source corrects this.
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
; EDiskKillIO                                                                               $02A068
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
; EDiskEject                                                                                $02A072
;
; Control call 7, eject. The routine clears edMounted, and EDiskPollTask thus gives an event for the
; next disk. For a card, the handler also starts the eject of the drive. The RAM disk goes offline,
; and the poll task finds it again as a new disk. A ROM disk stays, and only the event comes again.
;
; In:    A3.L, D1.L  as from FindDQE
; Out:   D0.L  0, or nsDrvErr
; Uses:  D0
; Name:  Apple, EDiskDriver.a:874 (ctlEject)
; Apple: Drivers/EDisk/EDiskDriver.a:874-892 (later)
;---------------------------------------------------------------------------------------------------
EDiskEject:
        MOVE.L    D1,D0                         ; a drive without a disk is no error
        BNE.S     EDiskEject.EjectErr           ; no such drive
        BCLR      #edMounted,edFlags(A3)
        MOVE.B    edInPlace(A3),D0
        BLE.S     EDiskEject.EjectDone          ; no disk
        SUBQ.B    #8,D0                         ; 0 for a ROM disk
        BEQ.S     EDiskEject.EjectDone          ; it has no eject
        MOVEQ     #edEjectIt,D0
        BSR.W     HWDependent
EDiskEject.EjectDone:
        MOVEQ     #0,D0
EDiskEject.EjectErr:
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskFormat                                                                               $02A090
;
; Control call 6, format. It writes a new header to a card, tests the RAM, and clears all blocks and
; their checksums. A program can also give the parameter -1 for the RAM disk. Then the routine
; removes the drive from the drive queue and clears the memory without a test.
;
; There is an error for a drive number that does not exist, or that belongs to a different driver.
; Then A3 is the last element of the drive queue, and .done calls the handler of this element. If
; the element is not a drive of .EDisk, the long at -$34 is not the address of a handler, and the
; code jumps to a random address.
;
; In:    Z, D0.L, A3.L, A4.L  as from FindDQE
;        (A4).W  0 or 1 = format, -1 = remove the RAM disk
; Out:   D0.L  0, paramErr, wPrErr, fmt1Err, or an error of FindDQE
; Uses:  D0-D3, D6, D7, A0, A1, A4
; Name:  Apple, EDiskDriver.a:896 (ctlFormat)
; Apple: Drivers/EDisk/EDiskDriver.a:896-970 (later)
;---------------------------------------------------------------------------------------------------
EDiskFormat:
        BNE.W     EDiskFormat.done              ; no drive, or no disk. An error: this also goes to .done
        MOVEQ     #edWritesOn,D0
        BSR.W     HWDependent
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
        MOVEQ     #fmt1Err,D0                   ; the RAM is damaged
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
        MOVE.L    D0,-(SP)                      ; keep the result
        MOVEQ     #edWritesOff,D0
        BSR.W     HWDependent
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskVerify                                                                               $02A11C
;
; Control call 5, verify. The routine calculates the checksum of each block and compares it with the
; table of the disk. If there is no table, there is no test.
;
; In:    Z, D0.L, A3.L  as from FindDQE
; Out:   D0.L  0, verErr, offLinErr or nsDrvErr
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
; EDiskFmtList                                                                              $02A142
;
; Status call 6: gives the list of formats. A disk of this driver has one: its size.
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
; EDiskDrvStatus                                                                            $02A162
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
; EDiskRAMSize                                                                              $02A174
;
; Status call $4544 ('ED'): gives the size of the RAM disk. The size comes from the parameter RAM at
; the start, thus a new value there has no effect until the next start.
;
; If there is no RAM disk, the value is not correct if the SLIM adapter is there: it is $700000.
;
; In:    A2.L, A4.L  as from FindDQE
; Out:   (A4).L  the size in bytes, with the table of the checksums, or 0
;        D0.L  0, also after an error of FindDQE
; Uses:  D0
; Name:  Apple, EDiskDriver.a:1035 (statDrvSize)
; Apple: Drivers/EDisk/EDiskDriver.a:1035-1037 (later, from the record of the drive)
;---------------------------------------------------------------------------------------------------
EDiskRAMSize:
        MOVE.L    edRAMSize(A2),(A4)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskDriveInfo                                                                            $02A17C
;
; Control call 23: gives the type of the drive.
;
; In:    D1.L, A3.L, A4.L  as from FindDQE
; Out:   (A4).L  the low byte is $10 for the RAM disk, $11 for a ROM disk and $12 for a card. $400 =
;                not ejectable, $800 = a secondary drive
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
; EDiskDriveIcon                                                                            $02A186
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
; EDiskMediaIcon                                                                            $02A18C
;
; Control call 22: gives the icon of the disk. The routine copies the icon, its mask and the text
; for Get Info into the variables, and gives the address of the copy. The RAM disk and the ROM disks
; have the same icon for the disk and the drive. A SLIM drive has 2 icons.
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
; FindDQE                                                                                   $02A1C6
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
        MOVEQ     #edIsInserted,D0
        BSR.S     HWDependent
        BEQ.S     FindDQE.offLine               ; a drive for cards without a card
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
; HWDependent                                                                               $02A22E
;
; Calls the routine for the hardware of a drive, edHandler of its record. A RAM disk, a ROM disk and
; a SLIM drive each have their own one.
;
; In:    D0.W  the function, edIsInserted to edEjectIt
;        A3.L  the drive queue element
; Out:   D0.L  for edIsInserted: -1 = there is a disk, 0 = none. For edIsReadOnly: -1 = no writes.
;              The Z flag agrees, but not for edIsReadOnly of a SLIM drive. For the other functions
;              there is no result
; Uses:  D0
; Name:  Apple, EDiskDriver.a:1200
; Apple: Drivers/EDisk/EDiskDriver.a:1200-1202
;---------------------------------------------------------------------------------------------------
HWDependent:
        MOVE.L    edHandler(A3),-(SP)
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; SLIMHandler                                                                               $02A234
;
; The handler of a SLIM drive. The drive has 3 registers, each of 16 bits: the state at offset 0,
; slimEjectReg and slimProtectReg. In the 2 others, only bit 3 has a function.
;
; In:    D0.W  the function
;        A3.L  the drive queue element
; Out:   D0.L, Z  as HWDependent
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SLIMHandler:
        MOVE.L    A0,-(SP)
        MOVEA.L   edSLIMReg(A3),A0
        MOVE.B    SLIMHandler.ways(PC,D0.W),D0  ; the table has an offset for each function
        JMP       SLIMHandler.ways(PC,D0.W)
SLIMHandler.ways:
        DC.B      SLIMHandler.isInserted-SLIMHandler.ways,SLIMHandler.isReadOnly-SLIMHandler.ways,SLIMHandler.writesOn-SLIMHandler.ways
        DC.B      SLIMHandler.writesOff-SLIMHandler.ways,SLIMHandler.ejectIt-SLIMHandler.ways,0
SLIMHandler.isInserted:
        MOVE.W    #8,slimProtectReg(A0)         ; no writes, until a call permits them
        MOVEQ     #8,D0                         ; bit 3 of the state: a card is in the drive
        AND.W     (A0),D0
        BEQ.S     SLIMHandler.done              ; no card
        TST.B     edInPlace(A3)
        BLE.S     SLIMHandler.inserted          ; a new card, or an eject is in progress
        MOVE.W    #8,slimEjectReg(A0)           ; no eject: connect the card to the bus
SLIMHandler.inserted:
        MOVEQ     #-1,D0
SLIMHandler.done:
        MOVEA.L   (SP)+,A0                      ; this does not change the flags
        RTS
SLIMHandler.isReadOnly:
        MOVE.W    (A0),D0                       ; the state
        LSR.W     #3,D0                         ; X = bit 2: the card is ROM or has write protection
        SUBX.L    D0,D0                         ; D0 = -X. SUBX does not set Z for a result of 0
        BRA.S     SLIMHandler.done
SLIMHandler.writesOn:
        CLR.W     slimProtectReg(A0)
        BRA.S     SLIMHandler.done
SLIMHandler.writesOff:
        MOVE.W    #8,slimProtectReg(A0)
        BRA.S     SLIMHandler.done
SLIMHandler.ejectIt:
        MOVE.B    #$100-edEjectPolls,edInPlace(A3) ; EDiskPollTask counts up to 0 and then takes the card back
        CLR.W     slimEjectReg(A0)              ; start the eject
        BRA.S     SLIMHandler.done

;---------------------------------------------------------------------------------------------------
; RAMDiskHandler                                                                            $02A288
;
; The handler of the RAM disk. The disk is always there, and it always permits writes.
;
; In:    D0.W  the function
;        A3.L  the drive queue element
; Out:   D0.L, Z  as HWDependent
; Uses:  D0
; Name:  Apple, EDiskDriver.a:1204
; Apple: Drivers/EDisk/EDiskDriver.a:1204-1244 (later, with a write protection by the MMU)
;---------------------------------------------------------------------------------------------------
RAMDiskHandler:
        MOVE.B    RAMDiskHandler.decode(PC,D0.W),D0
        JMP       RAMDiskHandler.decode(PC,D0.W)
RAMDiskHandler.decode:
        DC.B      RAMDiskHandler.checkInserted-RAMDiskHandler.decode,RAMDiskHandler.checkReadOnly-RAMDiskHandler.decode,RAMDiskHandler.enableWrites-RAMDiskHandler.decode
        DC.B      RAMDiskHandler.enableWrites-RAMDiskHandler.decode,RAMDiskHandler.eject-RAMDiskHandler.decode,0
RAMDiskHandler.checkInserted:
        MOVEQ     #-1,D0                        ; yes
        RTS
RAMDiskHandler.checkReadOnly:
        MOVEQ     #0,D0                         ; no
RAMDiskHandler.enableWrites:
        RTS                                     ; also the entry for writes off
RAMDiskHandler.eject:
        CLR.B     edInPlace(A3)                 ; no disk. EDiskPollTask finds it again as a new disk
        RTS

;---------------------------------------------------------------------------------------------------
; ROMDiskHandler                                                                            $02A2A4
;
; The handler of a ROM disk. The disk is always there, and it never permits writes.
;
; In:    D0.W  the function
;        A3.L  the drive queue element
; Out:   D0.L, Z  as HWDependent
; Uses:  D0
; Name:  Apple, EDiskDriver.a:1313
; Apple: Drivers/EDisk/EDiskDriver.a:1313-1337
;---------------------------------------------------------------------------------------------------
ROMDiskHandler:
        MOVE.B    ROMDiskHandler.decode(PC,D0.W),D0
        JMP       ROMDiskHandler.decode(PC,D0.W)
ROMDiskHandler.decode:
        DC.B      ROMDiskHandler.checkInserted-ROMDiskHandler.decode,ROMDiskHandler.checkInserted-ROMDiskHandler.decode,ROMDiskHandler.enableWrites-ROMDiskHandler.decode
        DC.B      ROMDiskHandler.enableWrites-ROMDiskHandler.decode,ROMDiskHandler.eject-ROMDiskHandler.decode,0
ROMDiskHandler.checkInserted:
        MOVEQ     #-1,D0                        ; it is there, and it is write-protected
ROMDiskHandler.enableWrites:
        RTS                                     ; no function for a ROM disk
ROMDiskHandler.eject:
        CLR.B     edInPlace(A3)                 ; not in use: EDiskEject does not call it for a ROM disk
        RTS

;---------------------------------------------------------------------------------------------------
; EDiskPollTask                                                                             $02A2BC
;
; The VBL task of .EDisk. It examines each drive of the driver at intervals of 17 ticks, and gives a
; disk-inserted event for a disk that is not mounted. It finds a card that comes into a SLIM drive,
; and it completes an eject.
;
; When it finds a new disk, the task gets the addresses and the size of the disk. For a ROM disk or
; a write-protected card they are in the header. For a card with RAM, the task tests how large it
; is. For the RAM disk, EDiskOpen calculated them. The changes of the state of a drive are:
;
;        edInserted  the last 3 polls are 0           no disk: after an eject, edInPlace becomes 0
;                    the last 3 polls are not equal   wait
;                    the last 3 polls are 1           a disk: get its data if edInPlace is 0
;
; If an eject is not complete after 11 polls, the task takes the disk as a new one. If the driver
; does a call, the task waits for 1 tick and tries again.
;
; In:    A0.L  the VBL task in the variables of the driver
; Out:   none
; Uses:  D0-D3, A0-A3
; Name:  Apple, EDiskDriver.a:1354
; Apple: Drivers/EDisk/EDiskDriver.a:1354-1525 (later)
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
EDiskPollTask.CheckDrive:
        MOVEQ     #edIsInserted,D0
        BSR.W     HWDependent
        ADDQ.W    #1,D0                         ; X = 1 if D0 is -1: there is a disk
        MOVE.B    edInserted(A3),D1
        ADDX.B    D1,D1                         ; the new bit
        MOVE.B    D1,edInserted(A3)
        MOVEQ     #7,D0                         ; the last 3 polls
        AND.B     D0,D1
        BNE.S     EDiskPollTask.CheckOnLine     ; not 3 times 0
        ; No disk in the drive. An eject is complete now.
        TST.B     edInPlace(A3)
        BPL.S     EDiskPollTask.next            ; there is no eject in progress
        CLR.B     edInPlace(A3)
        BRA.S     EDiskPollTask.next
EDiskPollTask.CheckOnLine:
        CMP.B     D0,D1
        BNE.S     EDiskPollTask.next            ; not stable
        TST.B     edInPlace(A3)
        BPL.S     EDiskPollTask.inserted        ; no eject is in progress. edInPlace = 0 is a new disk
        ADDQ.B    #1,edInPlace(A3)              ; count the polls of the eject, from -11 to 0
        BMI.S     EDiskPollTask.next            ; an eject is in progress
EDiskPollTask.inserted:
        BEQ.S     EDiskPollTask.OnLine          ; a new disk, or an eject that did not operate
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
        ; A new disk. Assume that it is RAM.
EDiskPollTask.OnLine:
        MOVE.B    edInPlaceInit(A3),edInPlace(A3) ; a new disk
        CLR.B     edWrProtect(A3)
        MOVE.L    edHeader(A3),D0
        BEQ.S     EDiskPollTask.SetupRAMDisk    ; no header: the RAM disk
        MOVEA.L   D0,A0
        MOVE.L    HdrFormatTime(A0),edFmtTime(A3)
        MOVE.L    HdrFormatTicks(A0),edFmtTicks(A3)
        MOVEQ     #edIsReadOnly,D0
        BSR.W     HWDependent
        MOVE.B    D0,edWrProtect(A3)
        BNE.S     EDiskPollTask.SetupROMDisk    ; a ROM disk or a protected card: the header has all
        TST.L     edSLIMReg(A3)
        BEQ.S     EDiskPollTask.SetupRAMDisk    ; not a card: the addresses are there. This is also the way of the first ROM disk without a RAM disk
        ; A card with RAM. Its size decides where the data ends. The table comes after the header.
        MOVEQ     #edWritesOn,D0
        BSR.W     HWDependent
        BSR.W     ComputeSLIMSize               ; D0 = the size
        ADD.L     A0,D0
        MOVE.L    D0,edDataEnd(A3)
        ADDA.W    #edhSize,A0
        MOVE.L    A0,edBlockTbl(A3)
        MOVEQ     #edWritesOff,D0
        BSR.W     HWDependent
        ; A disk in RAM. The table of the checksums is at the start, and the blocks come after it.
        ; The size of the table is 1/128 of the full size, as a multiple of 512 bytes.
EDiskPollTask.SetupRAMDisk:
        MOVEM.L   edBlockTbl(A3),D0-D2
        TST.L     D0
        BEQ.S     EDiskPollTask.BaseFound       ; there is no address of a table: D1 = the start
        MOVE.L    D0,D1                         ; the table is the start
        MOVEQ     #0,D0
EDiskPollTask.BaseFound:
        BTST      #edSumTable,edFlags(A3)       ; a table?
        BEQ.S     EDiskPollTask.UpdateBasePtrs  ; no
        MOVE.L    D1,D0                         ; D0 = the table
        SUB.L     D2,D1
        NEG.L     D1                            ; the size of the disk
        ADDI.L    #512*128-1,D1
        LSR.L     #7,D1                         ; 4 bytes for each 512
        ANDI.W    #$FE00,D1                     ; full blocks
        ADD.L     D0,D1                         ; D1 = the first block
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
        BRA.W     EDiskPollTask.mount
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
        ; A good header. Change each offset to an address. An offset that is 0, or past the end of
        ; the disk, does not change the record. For a card, only the table, the start and the end
        ; come from the header, and the icons, the text and the type stay.
EDiskPollTask.SigOK:
        MOVE.L    (A0)+,D0                      ; the size of the disk
        ADDQ.W    #8,A0                         ; now at edhBlockTbl
        LEA       edBlockTbl(A3),A1
        MOVEQ     #2,D2
        TST.L     edSLIMReg(A3)
        BNE.S     EDiskPollTask.offsetLoop      ; a card: 3 offsets
        MOVEQ     #5,D2                         ; the 6 offsets, for edBlockTbl to edWhere
        MOVE.L    HdrDriveInfo-edhBlockTbl(A0),D1
        BEQ.S     EDiskPollTask.offsetLoop      ; 0: the value of the table stays
        MOVE.L    D1,edDriveInfo(A3)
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
; ComputeSLIMSize                                                                           $02A424
;
; Finds the size of a card with RAM. A card has 1 to 4 parts of 512 KB. The routine writes a
; different value to the start of each part, from the last to the first, and reads it again. Then it
; looks at all parts a second time. If a part has the value of a different part, the address lines
; of the card do not reach it, and it is not RAM of its own. At the end the routine puts the initial
; contents back.
;
; In:    A0.L  the memory of the card
; Out:   A0.L  the same address
;        D0.L  the size in bytes. If the parts with RAM do not follow one another from the first
;              one, it is 0
; Uses:  D0-D2, A1
; Name:  Apple, EDiskDriver.a:1543
; Apple: Drivers/EDisk/EDiskDriver.a:1543-1604
;---------------------------------------------------------------------------------------------------
ComputeSLIMSize:
        ADDA.L    #4*slimSegment,A0             ; the end of the last part
        MOVEA.L   A0,A1
        MOVEQ     #0,D0                         ; one bit for each part with RAM
        MOVE.L    #'Gary',D1
        MOVEQ     #3,D2
ComputeSLIMSize.FillLoop:
        SUBA.L    #slimSegment,A0
        MOVE.L    (A0),-(SP)                    ; the initial contents
        ROL.L     #8,D1                         ; a different value for each part
        MOVE.L    D1,(A0)
        CMP.L     (A0),D1
        BNE.S     ComputeSLIMSize.NotRAM1       ; no memory
        NOT.L     D1                            ; and the value with all bits changed
        MOVE.L    D1,(A0)
        CMP.L     (A0),D1
        BNE.S     ComputeSLIMSize.NotRAM2
        BSET      D2,D0                         ; this part is RAM
ComputeSLIMSize.NotRAM2:
        NOT.L     D1
ComputeSLIMSize.NotRAM1:
        DBF       D2,ComputeSLIMSize.FillLoop
        ; Look again. The value of the last part comes first.
        NOT.L     D1
        MOVEQ     #3,D2
ComputeSLIMSize.CheckLoop:
        SUBA.L    #slimSegment,A1
        ROL.L     #8,D1
        CMP.L     (A1),D1
        BEQ.S     ComputeSLIMSize.IsRAM         ; its own value
        BCLR      D2,D0                         ; a different part wrote here
ComputeSLIMSize.IsRAM:
        DBF       D2,ComputeSLIMSize.CheckLoop
        ; Put the contents back, from the first part to the last.
        MOVEQ     #3,D2
ComputeSLIMSize.RestoreLoop:
        MOVE.L    (SP)+,(A1)
        ADDA.L    #slimSegment,A1
        DBF       D2,ComputeSLIMSize.RestoreLoop
        MOVE.B    ComputeSLIMSize.SizesTable(PC,D0.W),D0 ; the number of parts
        MOVEQ     #$13,D1                       ; * 512 KB
        LSL.L     D1,D0
        RTS
        ; The number of parts for each combination of the 4 bits. Bit 0 is the first part.
ComputeSLIMSize.SizesTable:
        DC.B      0,1,0,2,0,0,0,3
        DC.B      0,0,0,0,0,0,0,4

;---------------------------------------------------------------------------------------------------
; CreateEDiskHeader                                                                         $02A494
;
; Writes a new header to a card with RAM, with the time of the format as an identification. The RAM
; disk has no header, and the routine does nothing for it.
;
; In:    A3.L  the drive queue element
; Out:   none
; Uses:  D0-D3, A0, A1
; Name:  Apple, EDiskDriver.a:1619
; Apple: Drivers/EDisk/EDiskDriver.a:1619-1659
;---------------------------------------------------------------------------------------------------
CreateEDiskHeader:
        MOVE.L    edHeader(A3),D0
        BEQ.S     CreateEDiskHeader.done        ; the RAM disk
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
        ; The texts for Get Info in the Finder.
SlimDrive0Name:
        DC.B      16,'Upper SLIM Drive',0
SlimDrive1Name:
        DC.B      16,'Lower SLIM Drive',0
ROMDiskName:
        DC.B      17,'Internal ROM Disk'
RAMDiskName:
        DC.B      17,'Internal RAM Disk'
ROMDiskMediaIcon:
        ; The icon of the RAM disk and the ROM disks, and of their drives.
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
SLIMMediaIcon:
        ; The icon of a memory card.
        DC.L      $03FFFFC0                     ; ......####################......
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04200020                     ; .....#....#...............#.....
        DC.L      $04700020                     ; .....#...###..............#.....
        DC.L      $04700020                     ; .....#...###..............#.....
        DC.L      $04F80020                     ; .....#..#####.............#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $03FFFFE0                     ; ......#####################.....
        ; Its mask.
        DC.L      $03FFFFC0                     ; ......####################......
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
SLIMUpperIcon:
        ; The icon of the upper SLIM drive.
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000100                     ; .......................#........
        DC.L      $00000280                     ; ......................#.#.......
        DC.L      $000004C0                     ; .....................#..##......
        DC.L      $00000920                     ; ....................#..#..#.....
        DC.L      $00001240                     ; ...................#..#..#......
        DC.L      $00002480                     ; ..................#..#..#.......
        DC.L      $00004900                     ; .................#..#..#........
        DC.L      $00009200                     ; ................#..#..#.........
        DC.L      $00012400                     ; ...............#..#..#..........
        DC.L      $00024800                     ; ..............#..#..#...........
        DC.L      $00049000                     ; .............#..#..#............
        DC.L      $00092000                     ; ............#..#..#.............
        DC.L      $00124000                     ; ...........#..#..#..............
        DC.L      $000CFF84                     ; ............##..#########....#..
        DC.L      $0007804C                     ; .............####........#..##..
        DC.L      $0004BE5F                     ; .............#..#.#####..#.#####
        DC.L      $0004804C                     ; .............#..#........#..##..
        DC.L      $1CFB3E44                     ; ...###..#####.##..#####..#...#..
        DC.L      $23010040                     ; ..#...##.......#.........#......
        DC.L      $7FFFFFC0                     ; .#########################......
        DC.L      $80007F40                     ; #................#######.#......
        DC.L      $80000040                     ; #........................#......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        ; Its mask.
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000100                     ; .......................#........
        DC.L      $00000380                     ; ......................###.......
        DC.L      $000007C0                     ; .....................#####......
        DC.L      $00000FE0                     ; ....................#######.....
        DC.L      $00001FC0                     ; ...................#######......
        DC.L      $00003F80                     ; ..................#######.......
        DC.L      $00007F00                     ; .................#######........
        DC.L      $0000FE00                     ; ................#######.........
        DC.L      $0001FC00                     ; ...............#######..........
        DC.L      $0003F800                     ; ..............#######...........
        DC.L      $0007F000                     ; .............#######............
        DC.L      $000FE000                     ; ............#######.............
        DC.L      $001FC000                     ; ...........#######..............
        DC.L      $000FFF84                     ; ............#############....#..
        DC.L      $0007FFCC                     ; .............#############..##..
        DC.L      $0007FFDF                     ; .............#############.#####
        DC.L      $0007FFCC                     ; .............#############..##..
        DC.L      $1CFFFFC4                     ; ...###..##################...#..
        DC.L      $3FFFFFC0                     ; ..########################......
        DC.L      $7FFFFFC0                     ; .#########################......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
SLIMLowerIcon:
        ; The icon of the lower SLIM drive.
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000100                     ; .......................#........
        DC.L      $00000280                     ; ......................#.#.......
        DC.L      $000004C0                     ; .....................#..##......
        DC.L      $00000920                     ; ....................#..#..#.....
        DC.L      $00001240                     ; ...................#..#..#......
        DC.L      $00002480                     ; ..................#..#..#.......
        DC.L      $00004900                     ; .................#..#..#........
        DC.L      $00009200                     ; ................#..#..#.........
        DC.L      $00012400                     ; ...............#..#..#..........
        DC.L      $00024800                     ; ..............#..#..#...........
        DC.L      $00049000                     ; .............#..#..#............
        DC.L      $00092000                     ; ............#..#..#.............
        DC.L      $00124000                     ; ...........#..#..#..............
        DC.L      $000CFF80                     ; ............##..#########.......
        DC.L      $00078040                     ; .............####........#......
        DC.L      $0004BE44                     ; .............#..#.#####..#...#..
        DC.L      $0004804C                     ; .............#..#........#..##..
        DC.L      $1CFB3E5F                     ; ...###..#####.##..#####..#.#####
        DC.L      $2301004C                     ; ..#...##.......#.........#..##..
        DC.L      $7FFFFFC4                     ; .#########################...#..
        DC.L      $80007F40                     ; #................#######.#......
        DC.L      $80000040                     ; #........................#......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        ; Its mask.
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000100                     ; .......................#........
        DC.L      $00000380                     ; ......................###.......
        DC.L      $000007C0                     ; .....................#####......
        DC.L      $00000FE0                     ; ....................#######.....
        DC.L      $00001FC0                     ; ...................#######......
        DC.L      $00003F80                     ; ..................#######.......
        DC.L      $00007F00                     ; .................#######........
        DC.L      $0000FE00                     ; ................#######.........
        DC.L      $0001FC00                     ; ...............#######..........
        DC.L      $0003F800                     ; ..............#######...........
        DC.L      $0007F000                     ; .............#######............
        DC.L      $000FE000                     ; ............#######.............
        DC.L      $001FC000                     ; ...........#######..............
        DC.L      $000FFF80                     ; ............#############.......
        DC.L      $0007FFC0                     ; .............#############......
        DC.L      $0007FFC4                     ; .............#############...#..
        DC.L      $0007FFCC                     ; .............#############..##..
        DC.L      $1CFFFFDF                     ; ...###..##################.#####
        DC.L      $3FFFFFCC                     ; ..########################..##..
        DC.L      $7FFFFFC4                     ; .#########################...#..
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $FFFFFFC0                     ; ##########################......
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.W      0                             ; fills the block to a multiple of 4
