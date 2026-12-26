; 0044AE-TFS.s
; File system: Disk Switch alert, eject and common code (OS/HFS/TFS.a, TFSCOMMON.a)
; $0044AE-$004838
;
; This is the first of the 8 files of the file system. The queue of its calls is in the file before
; it. The file system can use HFS and MFS volumes. This introduction first describes the full file
; system, and then this file.
;
; THE LAYERS. A file call goes down through these modules, and each call uses only some of them:
;
;     module                  its work                                  the main routines
;     002DBA-DeviceMgr.s      _Open, _Close, _Read, _Write: a file      OPEN, CLOSE, Read, WRITE
;                             or a driver?
;     00404C-SCSIBoot.s       the queue of the file calls               FSQueue, CmdDone
;     005A8C-TFSDIR.s         calls with a name: open, create, delete   VFILEOPEN, FndFilName
;     006968-TFSRFN.s         calls for an open file: read, write,      FileRead, FILEWRITE, FClose
;                             close, size
;     004838-TFSVOL.s         volumes and working directories           MountVolOnce, DtrmV3
;     007B12-Catalog.s        the record of a file or a directory       CMGETCN, CMCreateCN
;     007262-Extents.s        where a file is on the disk, free space   MapFBlock, EXTENDFILE
;     0081AC-BTree.s          the 2 trees of an HFS volume              BTSearch, GetNode
;     0091EE-Cache.s          blocks of 512 bytes in RAM, disk access   GetBlock, VBASICIO
;     the disk driver         the disk
;
; The layers are not strict. GetBlock calls Lg2Phys in 006968-TFSRFN.s to find a block of a file,
; and MapFBlock can read the extents tree through the B*-tree code.
;
; _OPEN ON AN HFS VOLUME. OPEN sees that it is not a driver and goes to VFILEOPEN. FSQueue makes
; the call wait for its turn. VFILEOPEN looks for a free FCB. FndFilName finds the volume (DtrmV3)
; and gets the record of each name in the path from the catalog (CMGETCN). The catalog is a B*-tree.
; BTSearch goes through its nodes, and GetNode gets each node from GetBlock. If the block is not in
; the cache, Lg2Phys finds its position on the disk, and VBASICIO calls the driver. VFILEOPEN copies
; the record into the FCB. The call ends at CmdDone.
;
; _READ AND _WRITE. A positive reference number is a file, and Read goes to FileRead. After FSQueue,
; RfNCall finds the FCB, and Seek calculates the position. FileRead gets a part of a block through
; GetBlock. It reads full blocks directly into the buffer of the program (CacheRdIP). For the two,
; Lg2Phys finds the disk block and VBASICIO calls the driver. FILEWRITE does the same for a write,
; but first it gets more space for the file if this is necessary.
;
; RECORDS. InitFS (000666-BootSetup.s) makes the tables and the caches at the start.
;
; Each mounted volume has a volume control block (VCB) in the queue at VCBQHdr. A part of the VCB is
; a copy of the master directory block (MDB), which is block 2 of the disk.
;
;     0    the next VCB                          $4C  0 = a volume of this file system
;     8    the signature: HFS or MFS             $4E  the volume reference number
;     $1C  the size of an allocation block       $A4  HFS: the FCB of the extents tree
;     $48  the drive number, 0 = offline         $A6  HFS: the FCB of the catalog tree
;
; A file control block (FCB) is for one open path to a fork. FCBSPtr points to the table: a word
; with its size, then the FCBs of 94 bytes. The file reference number is the offset in this table.
; The 2 trees of an HFS volume are also files, and each has an FCB.
;
;     0    the file number, 0 = a free FCB       $14  the VCB
;     4    flags: changed, fork, permission      $26  HFS: the first 3 extents
;     8    the logical size                      $3A  HFS: the ID of the directory
;     $C   the physical size                     $3E  HFS: the name
;     $10  the mark, where the next read or write starts
;
; A working directory control block (WDCB) contains a VCB, a directory ID and a process ID. The
; table at WDCBsPtr is similar, with 16 bytes for each WDCB. The reference number is the offset plus
; WDRfnMin. This is a negative number, and a program can use it as a volume reference number.
;
; The 3 caches are for the bitmap (SysBMCPtr), for the MDB and the data of files (SysVolCPtr), and
; for the nodes of the trees (SysCtlCPtr). See 0091EE-Cache.s.
;
; THE STACK AT A6. The file system has a second stack, 1280 bytes below HFSStkTop. An asynchronous
; call returns to the program while the disk operates, and the program then uses the A7 stack. Thus
; a routine that can use the disk moves its return address and its registers to the stack at A6. The
; description of VBASICIO tells how the call continues.
;
; VECTORS. Many routines only jump to an address in low memory. For example, GetBlock goes through
; JGetBlock to VGETBLOCK. Thus a patch can replace the routine. The routine in the ROM usually has
; the same name with a V before it.
;
; THIS FILE. If the volume of a synchronous call is offline, FSQueue usually goes to DSHook. This
; routine tells the user to insert the disk, mounts it, and does the call again. DoEject ejects a
; disk for the keyboard, the eject button and DSHook. The other routines find a VCB or a WDCB,
; calculate allocation blocks, and write the MDB.
;
; WHERE TO START. Read FSQueue and CmdDone in 00404C-SCSIBoot.s first. Then follow a read from
; FileRead down to VBASICIO.
;
; FAULTS. DSHook and FlushMDB have faults.

;---------------------------------------------------------------------------------------------------
; FInitQueue                                                                                $0044AE
;
; Empties the queue of File Manager calls, but keeps the call in progress. The routine unlinks the
; calls behind it. They do not start, and their completion routines get no call.
;
; Out:   D0.L  0, always
; Uses:  D0, A0
; Apple: OS/HFS/TFS.a:914-924
;---------------------------------------------------------------------------------------------------
FInitQueue:
        MOVE.W    SR,-(SP)
        ORI.W     #$300,SR                      ; no interrupt can add a call
        MOVE.L    FSQHead,D0                    ; the call in progress
        BEQ.S     FInitQueue.done               ; none: the queue is empty
        MOVEA.L   D0,A0
        CLR.L     qLink(A0)                     ; unlink all calls behind it
        MOVE.L    A0,FSQTail                    ; it is also the last one
FInitQueue.done:
        MOVEQ     #0,D0                         ; no error
        MOVE.W    (SP)+,SR                      ; the interrupt mask of the caller again
        RTS

;---------------------------------------------------------------------------------------------------
; DSHook                                                                                    $0044C8
;
; Tells the user to put back a disk that is not in a drive, then does the call that gave the error
; again. This is the Disk Switch alert. Command-period stops the wait, and the caller gets
; volOffLinErr. The new call must get the same registers. Thus the routine writes the trap word and
; an RTS into low memory, and jumps there at the end.
;
; In:    A0.L  parameter block of the call with the error. ioTrap has its trap word
;        A5.L  pointer to the pointer to the QuickDraw variables, if QuickDraw is in use
;        ReqstVol  VCB of the volume that the call uses
; Out:   D0.W  volOffLinErr, or the result of the new call
; Uses:  D0, and what the new call changes
; Apple: OS/HFS/TFS.a:945-1116. That source does not save the screen behind the alert
;---------------------------------------------------------------------------------------------------
DSHook:
        MOVEM.L   D0-A3/A6,-(SP)
        ; Put the trap word into RAM, with an RTS behind it.
        LEA       TrapAgain,A1
        MOVE.W    ioTrap(A0),(A1)+
        MOVE.W    #$4E75,(A1)                   ; the word of an RTS instruction
        BSR.W     MakeStkPB                     ; A0 = a parameter block on the stack, all zero
        MOVE.L    A0,D7                         ; D7 = this block, until the end
        ; The disk can be in its drive although the volume is offline. Then a mount is sufficient.
        MOVEA.L   ReqstVol,A2
        MOVE.W    vcbDRefNum(A2),D3             ; an offline volume keeps its drive number here
        BPL.S     DSHook.alert                  ; positive: the disk is out of the drive
        NEG.W     D3                            ; negative: the disk is in the drive
        MOVE.W    D3,ioDrvNum(A0)
        ; MountVol makes heap blocks: a VCB, and 2 BTCBs (HFS). Thus a file call that comes here can
        ; move memory, also _Read. The list in Inside Macintosh (SpInside, Appendix B) has MountVol,
        ; but not PBRead or PBWrite. In System 7, a volume that comes back uses its old blocks again,
        ; and this MountVol gets no new memory (FileMgrPatches.a:2059-2066, 2392-2416).
        _MountVol
        BNE.S     DSHook.alert                  ; no mount: tell the user
        MOVEQ     #0,D3                         ; 0 = do the call again
        BRA.W     DSHook.exit
        ; Set the rectangle of the alert. Bit 7 of its first byte becomes clear: the alert uses this
        ; rectangle, and one more Disk Switch alert cannot start.
DSHook.alert:
        MOVE.L    #$500078,DSAlertRect          ; top 80, left 120
        MOVE.L    #$980195,DSAlertRect+4        ; bottom 152, right 405
        MOVEQ     #0,D4                         ; D4 = the port of the caller: none
        MOVEQ     #0,D5                         ; D5 = the initial SP, or 0 = no copy of the screen
        TST.B     QDExist                       ; 0 = QuickDraw is in use
        BNE.S     DSHook.ask                    ; no QuickDraw: no port and no screen to save
        ; Save the screen behind the alert on the stack, if 4798 bytes below SP are above the
        ; application zone.
        MOVEA.L   (A5),A0
        MOVE.L    (A0),D4                       ; D4 = the current port
        MOVE.L    SP,D0
        SUBI.L    #$12BE,D0
        MOVEA.L   ApplZone,A0
        CMP.L     bkLim(A0),D0                  ; the end of the zone
        BLE.S     DSHook.ask                    ; too near to the heap: do not save
        MOVE.L    SP,D5                         ; D5 = the SP to go back to
        ; The block has 2750 bytes: 14 bytes of BitMap, then 72 rows of 36 bytes. The last 144 bytes
        ; stay free.
        ADDI.L    #$800,D0
        MOVEA.L   D0,SP
        MOVE.L    D0,D6                         ; D6 = the BitMap
        MOVEA.L   SP,A0
        PEA       bitmapRec(A0)                 ; the pixels start behind the BitMap
        MOVE.L    (SP)+,(A0)+                   ; baseAddr
        MOVE.W    #$24,(A0)+                    ; rowBytes: 36
        CLR.L     (A0)+                         ; bounds: top and left 0
        MOVE.L    #$48011D,(A0)+                ; bounds: bottom 72, right 285
        SUBA.W    #$74,SP                       ; a GrafPort of 108 bytes, and 2 simulated master pointers
        MOVEA.L   SP,A6
        JSR       AllocFakeRgns(PC)             ; give it a visRgn and a clipRgn without the heap
        MOVE.L    SP,-(SP)
        _InitPort
        MOVEA.L   (A5),A0
        MOVE.L    A6,(A0)                       ; make it the current port
        PEA       screenBits(A0)                ; from the screen
        MOVE.L    D6,-(SP)                      ; to the BitMap
        PEA       DSAlertRect
        MOVEA.L   D6,A0
        PEA       bounds(A0)
        CLR.W     -(SP)                         ; mode srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
        ; After the Resume button of an alert, this trap returns with SP 4 bytes lower (see SysErr2).
        ; The MOVEA.L D5,SP at .restore corrects this. If the screen was not saved, the MOVEM at
        ; .exit gets incorrect registers, and the RTS goes to an incorrect address.
DSHook.ask:
        MOVEQ     #dsReinsert,D0
        _SysError                               ; show the alert
        ; If the drive of the volume has a different disk, eject that disk.
        MOVE.L    DrvQHdr+qHead,D0
DSHook.nextDrive:
        BEQ.S     DSHook.wait                   ; drive not found
        MOVEA.L   D0,A1
        CMP.W     dQDrive(A1),D3
        BEQ.S     DSHook.found
        MOVE.L    qLink(A1),D0
        BRA.S     DSHook.nextDrive
        ; The .Sony driver writes 1 when it finds a new disk. It writes 2 at the first read or write
        ; of that disk. The first SE does this at $0355FA and $034A7A. The SE FDHD and the Classic do
        ; it at $03584A and $034C08. Their driver also writes 3, for a 2 MB disk with a GCR format
        ; ($035C0C). SonyEqu.a:457-461 gives the values 1 and 2. This code ejects a disk with the
        ; value 1 or 2, but not with the value 3.
DSHook.found:
        MOVE.B    dqDIP(A1),D0                  ; is a disk in the drive?
        CMPI.B    #1,D0                         ; 1 = a disk is in the drive
        BEQ.S     DSHook.eject
        CMPI.B    #2,D0                         ; 2 = the same, after the first read or write of this disk
        BNE.S     DSHook.wait                   ; no disk, the value 3, or a disk that does not eject
DSHook.eject:
        MOVE.W    D3,D1
DSHook.ejectD1:
        MOVEQ     #2,D2                         ; 2 = the caller is the Disk Switch
        BSR.W     DoEject
        ; Wait for a disk or a key.
DSHook.wait:
        SUBA.W    #evtBlkSize,SP                ; space for an event record
DSHook.poll:
        MOVE.W    #$88,D0                       ; only disk events and key-down events
        MOVEA.L   SP,A0
        _GetOSEvent
        BNE.S     DSHook.poll                   ; no event: look again
        MOVE.L    evtMessage(SP),D0             ; drive number, or key and ASCII code
        MOVE.W    evtNum(SP),D3
        MOVE.W    evtMeta(SP),D1                ; modifier keys
        ADDA.W    #evtBlkSize,SP
        SUBQ.W    #7,D3                         ; is it diskEvt (7)?
        BEQ.S     DSHook.disk                   ; yes: a disk came in
        CMPI.B    #$2E,D0                       ; the period key?
        BEQ.S     DSHook.period
        ; Command-Shift with a number ejects a disk. The Event Manager does not do this here,
        ; because GetNextEvent gets no call.
        MOVEQ     #$B,D2                        ; look at Command, Shift and Option
        LSR.W     #8,D1
        AND.B     D1,D2
        SUBQ.B    #3,D2                         ; Command and Shift, and not Option?
        BNE.S     DSHook.wait                   ; no: ignore the key
        ; A bug: the code compares with 0, 1 and 2, but the event has the ASCII code, $31 for "1".
        ;        GetNextEvent subtracts $30 before its compare ($00B698). This code does not, thus
        ;        the keys have no effect here.
        CMPI.B    #2,D0
        BGT.S     DSHook.wait                   ; not a drive number
        TST.B     D0
        BMI.S     DSHook.wait                   ; not a drive number
        BNE.S     DSHook.drive
        MOVEQ     #3,D0                         ; key 0 is drive 3
DSHook.drive:
        MOVE.B    D0,D1                         ; D1 = the drive
        MOVEQ     #kEjectFromKeyboard,D2        ; 1 = the caller is a key
        MOVEA.L   JDoEject,A0
        JSR       (A0)                          ; a patch can replace the eject code
        BRA.S     DSHook.wait
DSHook.period:
        BTST      #cmdKey,D1
        BEQ.S     DSHook.wait                   ; a period without Command: ignore it
        BRA.S     DSHook.restore                ; the user gives up. D3 is not zero here
DSHook.disk:
        MOVEA.L   D7,A0                         ; the parameter block on the stack
        MOVE.W    D0,ioDrvNum(A0)
        MOVE.W    D0,D1                         ; keep the drive number for an eject
        _MountVol
        BEQ.S     DSHook.restore                ; mounted: D3 is 0, do the call again
        CMPI.W    #memFullErr,D0
        BNE.S     DSHook.ejectD1                ; not a disk that we can read: eject it and wait
        MOVEQ     #-1,D3                        ; no memory: give up, more disks do not help
        ; Put back the screen and the port of the caller.
DSHook.restore:
        TST.L     D5                            ; was the screen saved?
        BEQ.S     DSHook.repaint                ; no
        MOVE.L    D6,-(SP)                      ; from the BitMap
        MOVEA.L   (A5),A0
        MOVE.L    A6,(A0)
        PEA       screenBits(A0)                ; to the screen
        MOVEA.L   D6,A0
        PEA       bounds(A0)
        PEA       DSAlertRect
        CLR.W     -(SP)                         ; mode srcCopy
        CLR.L     -(SP)                         ; no mask
        _CopyBits
        MOVEA.L   D5,SP                         ; remove the port and the BitMap
        BRA.S     DSHook.setPort
DSHook.repaint:
        CLR.B     DSWndUpdate                   ; GetNextEvent must draw the windows behind the alert
        TST.L     D4
        BEQ.S     DSHook.exit                   ; no port to set
DSHook.setPort:
        MOVE.L    D4,-(SP)                      ; the port of the caller
        _SetPort
        ; The next system alert uses its usual rectangle again, and a new Disk Switch alert can
        ; start.
DSHook.exit:
        BSET      #7,DSAlertRect
        ADDA.W    #ioVQElSize,SP                ; remove the parameter block
        TST.W     D3                            ; 0 = do the call again
        MOVEM.L   (SP)+,D0-A3/A6                ; this does not change the condition codes
        BEQ.S     DSHook.again
        MOVEQ     #volOffLinErr,D0              ; the volume stays offline
        RTS
        ; Do the call again. The RTS behind the trap returns to the caller of this routine.
DSHook.again:
        MOVE.W    ioTrap(A0),D0
        BGT.S     DSHook.hfs                    ; positive: an HFSDispatch call
        JMP       TrapAgain
        ; For an HFSDispatch call, ioTrap is $0mNN: m = flags, NN = the call. Make the trap word
        ; $Am60 from it, and put NN into D0.
DSHook.hfs:
        ORI.B     #$A0,TrapAgain
        MOVE.B    #$60,TrapAgain+1              ; $A060 is HFSDispatch
        ANDI.W    #$FF,D0                       ; D0 = the number of the call
        JMP       TrapAgain

;---------------------------------------------------------------------------------------------------
; DoEject                                                                                   $004664
;
; Ejects the disk from a drive. A routine of the user in EjectNotify can stop the eject.
;
; In:    D1.W  drive number
;        D2.W  who asks: 1 = the eject key or button, 2 = the Disk Switch hook
; Out:   none
; Uses:  D0, A0, and what the routine in EjectNotify changes
; Apple: OS/HFS/TFS.a:1256-1295
; Map:   DOEJECT and VDOEJECT
;---------------------------------------------------------------------------------------------------
DoEject:
VDOEJECT:
        BSR.W     MakeStkPB                     ; A0 = a parameter block on the stack, all zero
        MOVE.W    D1,ioVRefNum(A0)              ; the drive
        MOVE.L    EjectNotify,D0                ; is there a routine to ask?
        BLE.S     DoEject.eject                 ; no: eject
        MOVEM.L   D2/A0-A2,-(SP)                ; yes: ask it
        CLR.W     -(SP)                         ; room for its Boolean result
        MOVE.W    D1,-(SP)
        MOVE.W    D2,-(SP)
        MOVEA.L   D0,A0
        JSR       (A0)
        ; The MOVEM does not change the condition codes. The branch still sees the result.
        TST.B     (SP)+
        MOVEM.L   (SP)+,D2/A0-A2
        BEQ.S     DoEject.done
DoEject.eject:
        _Eject
        BEQ.S     DoEject.done                  ; no error
        MOVE.W    #8,-(SP)                      ; an error: beep
        _SysBeep
DoEject.done:
        ADDA.W    #ioVQElSize,SP                ; remove the parameter block
        RTS

;---------------------------------------------------------------------------------------------------
; DivUp                                                                                     $004698
;
; Calculates how many allocation blocks are necessary for a number of bytes: a division with the
; quotient increased if there is a remainder.
;
; In:    D0.L  number of bytes
;        D1.W  block size in bytes. The quotient must fit in 16 bits
; Out:   D0.L  number of blocks, high word 0. If the quotient does not fit in 16 bits, the
;        result is incorrect: the low word of the number of bytes, plus 1
; Uses:  D0
; Apple: OS/HFS/TFSCOMMON.a:64-73
;---------------------------------------------------------------------------------------------------
DivUp:
        DIVU.W    D1,D0
        SWAP      D0                            ; the remainder comes to the low word
        TST.W     D0
        BEQ.S     DivUp.full                    ; no remainder: the blocks are full
        CLR.W     D0
        SWAP      D0                            ; the quotient
        ADDQ.W    #1,D0                         ; one more block for the remainder
        BRA.S     DivUp.done
DivUp.full:
        SWAP      D0                            ; the quotient, with the zero remainder above it
DivUp.done:
        RTS

;---------------------------------------------------------------------------------------------------
; RoundAlloc                                                                                $0046AC
;
; Converts a number of bytes to allocation blocks, and increases it to full clumps. A file always
; gets full clumps, thus its blocks stay together.
;
; In:    D0.L  number of bytes
;        D1.L  clump size in bytes
;        A2.L  VCB
; Out:   D0.L  number of allocation blocks, always full clumps
; Uses:  D0
; Apple: OS/HFS/TFSCOMMON.a:89-107
;---------------------------------------------------------------------------------------------------
RoundAlloc:
        MOVE.L    D1,-(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D1,D0
        MOVE.L    vcbAlBlkSiz(A2),D1
        BSR.S     DivUp                         ; the clump in allocation blocks
        MOVE.L    D0,D1
        MOVE.L    (SP)+,D0
        MOVE.L    D1,-(SP)
        MOVE.L    vcbAlBlkSiz(A2),D1
        BSR.S     DivUp                         ; the file in allocation blocks
        MOVE.L    (SP)+,D1
        BSR.S     DivUp                         ; the file in clumps
        MULU.W    D1,D0                         ; the clumps in allocation blocks
        MOVE.L    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; QWordSearch                                                                               $0046CE
;
; Looks in a queue of the system for the first element that has a given word at a given offset.
;
; In:    A0.L  queue header
;        D0.W  the word to find
;        D1.W  offset of the word in an element
; Out:   D0.W  0 = found, -1 = not found. The condition codes agree with it
;        A0.L  the element, if found
; Uses:  D0, A0
; Apple: OS/HFS/TFSCOMMON.a:125-141
;---------------------------------------------------------------------------------------------------
QWordSearch:
        MOVE.L    D2,-(SP)
        MOVE.L    qHead(A0),D2
QWordSearch.next:
        BEQ.S     QWordSearch.none              ; end of the queue: not found
        MOVEA.L   D2,A0
        CMP.W     0(A0,D1.W),D0
        BEQ.S     QWordSearch.found
        MOVE.L    qLink(A0),D2
        BRA.S     QWordSearch.next
QWordSearch.found:
        MOVEQ     #0,D0
QWordSearch.done:
        MOVE.L    (SP)+,D2
        TST.W     D0                            ; Z = found
        RTS
QWordSearch.none:
        MOVEQ     #-1,D0
        BRA.S     QWordSearch.done

;---------------------------------------------------------------------------------------------------
; GetVCBRfn                                                                                 $0046EE
;
; Finds the mounted volume that has a given volume reference number.
;
; In:    D0.W  volume reference number
; Out:   D0.W  0 or nsvErr. The condition codes agree with it
;        A2.L  VCB, if found
; Uses:  D0, A2
; Apple: OS/HFS/TFSCOMMON.a:166-177
;---------------------------------------------------------------------------------------------------
GetVCBRfn:
        MOVEM.L   D1/A0,-(SP)
        MOVEQ     #vcbVRefNum,D1                ; compare this field
        LEA       VCBQHdr,A0
        BSR.S     QWordSearch
        BNE.S     GetVCBRfn.none                ; no such volume
        MOVEA.L   A0,A2
GetVCBRfn.done:
        MOVEM.L   (SP)+,D1/A0                   ; this does not change the condition codes
        RTS
GetVCBRfn.none:
        MOVEQ     #nsvErr,D0
        BRA.S     GetVCBRfn.done

;---------------------------------------------------------------------------------------------------
; GetVCBDrv                                                                                 $004708
;
; Finds the volume of a drive, also when the volume is offline. An offline volume has drive number
; 0. If its disk is in the drive, vcbDRefNum has the negative drive number.
;
; In:    D0.W  drive number
; Out:   D0.L  0 or nsvErr. The condition codes agree with it
;        A2.L  VCB, if found
; Uses:  D0, A2
; Apple: OS/HFS/TFSCOMMON.a:179-202
;---------------------------------------------------------------------------------------------------
GetVCBDrv:
        MOVEM.L   D1-D2,-(SP)
        MOVE.W    D0,D1                         ; D1 = the drive
        MOVE.W    D0,D2
        NEG.W     D2                            ; D2 = the negative number, for an offline volume
        MOVEA.L   VCBQHdr+qHead,A2
GetVCBDrv.check:
        MOVE.L    A2,D0
        BEQ.S     GetVCBDrv.none                ; end of the queue
        CMP.W     vcbDrvNum(A2),D1
        BEQ.S     GetVCBDrv.found               ; the volume is in this drive
        TST.W     vcbDrvNum(A2)                 ; 0 = offline
        BNE.S     GetVCBDrv.next                ; the volume is in a different drive
        CMP.W     vcbDRefNum(A2),D2
        BEQ.S     GetVCBDrv.found               ; offline, but the disk is in this drive
GetVCBDrv.next:
        MOVEA.L   qLink(A2),A2
        BRA.S     GetVCBDrv.check
GetVCBDrv.found:
        MOVEQ     #0,D0
GetVCBDrv.done:
        MOVEM.L   (SP)+,D1-D2
        RTS
GetVCBDrv.none:
        MOVEQ     #nsvErr,D0
        BRA.S     GetVCBDrv.done

;---------------------------------------------------------------------------------------------------
; GetWDCBRfn                                                                                $00473C
;
; Finds a working directory and its volume from a working directory reference number.
;
; In:    D0.W  working directory reference number
; Out:   D0.W  0, or rfNumErr from CkWDRefNum. The condition codes agree with it
;        A2.L  VCB of the volume, if there is no error
;        A3.L  WDCB, if there is no error
; Uses:  D0, A2, A3
; Apple: OS/HFS/TFSCOMMON.a:207-225
;---------------------------------------------------------------------------------------------------
GetWDCBRfn:
        MOVEA.L   WDCBsPtr,A3                   ; the table of WDCBs
        MOVEM.L   D1/A1,-(SP)
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        BSR.W     CkWDRefNum                    ; is it a correct number?
        BNE.S     GetWDCBRfn.done               ; no: D0 = the error
        SUBI.W    #WDRfnMin,D1                  ; the number is this constant plus the offset in the table
        ADDA.W    D1,A3
        MOVEQ     #nsvErr,D0                    ; no effect: CkWDRefNum has this test
        MOVE.L    WDVCBPtr(A3),D1
        BEQ.S     GetWDCBRfn.done               ; does not branch: a free WDCB gave rfNumErr before
        MOVEA.L   D1,A2
        MOVEQ     #0,D0
GetWDCBRfn.done:
        MOVEM.L   (SP)+,D1/A1
        TST.W     D0                            ; Z = no error
        RTS

;---------------------------------------------------------------------------------------------------
; MarkVCB                                                                                   $004766
;
; Marks a VCB as changed. FlushMDB uses the mark to write the VCB to the disk. The routine continues
; into MarkVCBTime, which sets the time of the change.
;
; In:    A2.L  VCB
; Uses:  none
; Apple: OS/HFS/TFSCOMMON.a:232-233
;---------------------------------------------------------------------------------------------------
MarkVCB:
        BSR.S     MarkVCBDirty                  ; then continue into MarkVCBTime

;---------------------------------------------------------------------------------------------------
; MarkVCBTime                                                                               $004768
;
; Sets the modification date of a volume to the current time. The VCB does not become dirty by this.
;
; In:    A2.L  VCB
; Uses:  none
; Apple: OS/HFS/TFSCOMMON.a:234-249
;---------------------------------------------------------------------------------------------------
MarkVCBTime:
        MOVE.L    Time,vcbLsMod(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; MarkVCBDirty                                                                              $004770
;
; Marks a VCB as dirty, but does not change the modification date. The instruction sets all 8 bits
; of the byte. FlushMDB looks only at bit 7, and clears all bits.
;
; Name:  Apple, TFSCOMMON.a:251
; In:    A2.L  VCB
; Uses:  none
; Apple: OS/HFS/TFSCOMMON.a:251-262
;---------------------------------------------------------------------------------------------------
MarkVCBDirty:
        ST        vcbFlags(A2)                  ; bit 7 = dirty
        RTS

;---------------------------------------------------------------------------------------------------
; FlushMDB                                                                                  $004776
;
; Writes the master directory block (MDB) of a volume to block 2 of the disk, if the VCB is dirty.
; It makes the MDB from the VCB and from the FCBs of the 2 B*-trees. The caller gets no error: D0
; does not change, also after a disk error.
;
; In:    A2.L  VCB
;        A6.L  the stack of the File Manager
; Out:   The condition codes show D0.W, which is not changed
; Uses:  A3
; Apple: OS/HFS/TFSCOMMON.a:267-356
;---------------------------------------------------------------------------------------------------
FlushMDB:
        ; The return address goes to the A6 stack. The disk access can be asynchronous, and the A7
        ; stack does not stay the same then.
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D0-D2/A0-A1,-(A6)
        TST.B     vcbFlags(A2)                  ; bit 7 = dirty
        BPL.W     FlushMDB.done                 ; not dirty: do not write
        MOVEA.L   vcbBufAdr(A2),A1              ; the cache of this volume
        MOVE.W    vcbVRefNum(A2),D0
        MOVEQ     #0,D1                         ; no flags
        MOVEQ     #2,D2                         ; the MDB is block 2
        JSR       GetBlock(PC)                  ; A0 = the cache buffer with the block
        BNE.W     FlushMDB.done                 ; error: the VCB stays dirty
        ; Copy the 2 parts of the VCB that are the same in the MDB.
        MOVEA.L   A0,A1
        LEA       vcbDInfoSt(A2),A0             ; the first part starts with the signature
        MOVE.L    #$A2,D0
        _BlockMove
        LEA       vcbTDInfoSt(A2),A0            ; the part that only HFS has
        LEA       drTInfoSt(A1),A1
        MOVEQ     #vcbTDILen,D0
        _BlockMove
        SUBA.W    #drTInfoSt,A1                 ; A1 = the start of the buffer again
        ; Copy the first extents and the length of the extents B*-tree from its FCB.
        MOVEA.L   FCBSPtr,A3
        MOVE.W    vcbXTRef(A2),D1
        MOVEM.L   A0-A1,-(SP)
        MOVEQ     #$C,D0                        ; 3 extents of 4 bytes
        LEA       fcbExtRec(A3,D1.W),A0
        LEA       drXTExtRec(A1),A1
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        MOVE.L    fcbPLen(A3,D1.W),D0
        MOVE.L    D0,drXTFlSize(A1)
        BCLR      #fcbModBit,fcbMdRByt(A3,D1.W) ; the FCB is clean
        MOVE.L    vcbAlBlkSiz(A2),D1
        JSR       DivUp(PC)
        MOVE.W    D0,vcbXTAlBks(A2)             ; its length in allocation blocks
        ; Do the same for the catalog B*-tree.
        MOVE.W    vcbCTRef(A2),D1
        MOVEM.L   A0-A1,-(SP)
        MOVEQ     #$C,D0
        LEA       fcbExtRec(A3,D1.W),A0
        LEA       drCTExtRec(A1),A1
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        MOVE.L    fcbPLen(A3,D1.W),D0
        MOVE.L    D0,drCTFlSize(A1)
        BCLR      #fcbModBit,fcbMdRByt(A3,D1.W)
        MOVE.L    vcbAlBlkSiz(A2),D1
        JSR       DivUp(PC)
        MOVE.W    D0,vcbCTAlBks(A2)
        ; Release the buffer, and write it to the disk immediately.
        MOVEQ     #kRBwrite,D1                  ; write the block immediately
        MOVEA.L   A1,A0
        MOVEA.L   vcbBufAdr(A2),A1
        JSR       RelBlock(PC)
        ; The code ignores the result of RelBlock. After a write error the VCB is clean, but the
        ; disk has the previous MDB.
        CLR.B     vcbFlags(A2)
FlushMDB.done:
        MOVEM.L   (A6)+,D0-D2/A0-A1
        MOVE.L    (A6)+,-(SP)                   ; the return address
        TST.W     D0
        RTS
