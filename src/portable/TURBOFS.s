; TURBOFS.s
; File system: the calls, the Disk Switch alert, volumes and files (OS/HFS/TFS*.a, MFS*.a)
; $009540-$00C6EC
;
; This is the first of the 11 files of the file system, from TURBOFS.s to CacheIO.s. The file system
; can use HFS and MFS volumes. This introduction first describes the full file system, and then the
; 5 parts of this file.
;
; THE LAYERS. A file call goes down through these parts, and each call uses only some of them:
;
;     file                    its work                                  the main routines
;     IOCORE.s                _Open, _Close, _Read, _Write: a file      OPEN, CLOSE, Read, WRITE
;                             or a driver?
;     TURBOFS.s, part 1       the queue of the file calls               FSQueue, CmdDone
;     TURBOFS.s, part 4       calls with a name: open, create, delete   VFILEOPEN, FndFilName
;     TURBOFS.s, part 5       calls for an open file: read, write,      FileRead, FILEWRITE, FClose
;                             close, size
;     TURBOFS.s, part 3       volumes and working directories           MountVolOnce, DtrmV3
;     CMSVCS.s, CMMAINT.s     the record of a file or a directory       CMGETCN, CMCreateCN
;     VSM.s, FXM.s            where a file is on the disk, free space   MapFBlock, EXTENDFILE
;     BTSVCS.s to BTMAINT2.s  the 2 trees of an HFS volume              BTSearch, GetNode
;     CACHE.s, CacheIO.s      blocks of 512 bytes in RAM, disk access   GetBlock, VBASICIO
;     the disk driver         the disk
;
; The layers are not strict. GetBlock calls Lg2Phys to find a block of a file, and MapFBlock can
; read the extents tree through the B*-tree code. An MFS volume has no trees. FndMFSFile looks for a
; name in its directory. Lg2Phys and MFSAlloc use its block map.
;
; HOW A CALL WAITS. The file system does one call at a time. Each call but SetUpWDCB, SetupDef and
; ReadWDCB starts with a BSR to FSQueue, which puts the parameter block into the queue at FSQHdr.
; ioCmdAddr of the block keeps the address after the BSR. FSAsync jumps there when the call is first
; in the queue. Each such call ends with a jump to CmdDone, which does these steps:
;
;     1. After fnfErr, it can start the call again with the next directory of the search path.
;     2. It calls the routine in ExtFSHook, and for 2 errors the external file system in ToExtFS.
;     3. It removes the call from the queue, and writes ioResult.
;     4. It calls the completion routine, and starts the next call.
;
; A synchronous call waits in FSQueue until ioResult is 0 or negative.
;
; _OPEN ON AN HFS VOLUME. OPEN sees that it is not a driver and goes to VFILEOPEN. FSQueue makes the
; call wait for its turn. VFILEOPEN looks for a free FCB. FndFilName finds the volume (DtrmV3) and
; gets the record of each name in the path from the catalog (CMGETCN). The catalog is a B*-tree.
; BTSearch goes through its nodes, and GetNode gets each node from GetBlock. If the block is not in
; the cache, Lg2Phys finds its position on the disk, and VBASICIO calls the driver. VFILEOPEN copies
; the sizes and the first extents from the last record into the FCB. The call ends at CmdDone.
;
; _READ AND _WRITE. If the reference number is not negative, it is a file, and Read goes to
; FileRead. After FSQueue, RfNCall finds the FCB, and Seek calculates the position. FileRead gets a
; part of a block through GetBlock. It reads full blocks directly into the buffer of the program
; (CacheRdIP). If the data is not in the cache, Lg2Phys finds the disk block and VBASICIO calls the
; driver. In newline mode, all bytes come through GetBlock. FILEWRITE does the same for a write
; (CacheWrIP), but first it gets more space for the file if this is necessary.
;
; RECORDS. InitFS makes the tables and the caches at the start. BootMe in MYBOOT.s calls it.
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
; with its size, then the FCBs of 94 bytes (FSFCBLen). The file reference number is the offset in
; this table. The 2 trees of an HFS volume are also files, and each has an FCB. Part 5 has the
; fields.
;
; A working directory control block (WDCB) contains a VCB, a directory ID and a process ID. The
; table at WDCBsPtr is similar, with 16 bytes for each WDCB. The reference number is the offset plus
; WDRfnMin. This is a negative number, and a program can use it as a volume reference number.
;
; There are 3 caches with blocks of 512 bytes. All volumes use them.
;
;     SysBMCPtr     1 block      the bitmap of an HFS volume
;     SysVolCPtr    2 blocks     the MDB, the MFS block map and the data of files
;     SysCtlCPtr    16 blocks    the nodes of the 2 trees, and the MFS directory
;
; THE STACK AT A6. The file system has a second stack, 1280 bytes below HFSStkTop. An asynchronous
; call returns to the program while the disk operates, and the program then uses the A7 stack. Thus
; a routine that can use the disk moves its return address and its registers to the stack at A6. The
; description of VBASICIO tells how the call continues.
;
; VECTORS. Many routines only jump to an address in low memory. For example, GetBlock goes through
; JGetBlock to VGETBLOCK. The vectors are entries of the OS trap table, and InitDispatcher writes
; the addresses of the ROM there. Thus a patch can replace the routine. The routine in the ROM
; usually has the same name with a V before it.
;
; PART 1: THE QUEUE OF THE FILE CALLS, from TURBOFS. TURBOFS is the trap _HFSDispatch, which selects
; one of 18 calls. PART 2: THE DISK SWITCH ALERT AND COMMON CODE, from FInitQueue. If the volume of
; a synchronous call is offline, FSQueue goes to the routine in DskSwtchHook, usually DSHook. This
; routine tells the user to insert the disk, mounts it, and does the call again. If QuickDraw is in
; use and the stack has space, it first copies the screen behind the alert.
;
; DoEject ejects a disk for the keyboard, for the eject signal of a drive and for DSHook. The other
; routines find a VCB or a WDCB, calculate allocation blocks, and write the MDB.
;
; PART 3: VOLUMES, from MakeStkPB. This part mounts, flushes and ejects volumes. It also finds the
; volume of each call from a name or a number. It has the calls for the default volume and for
; working directories.
;
; MOUNT. MountVolOnce does these steps for the disk in a drive:
;
;     1.  Make a new VCB in the system heap. Its number is the first free one from -1 down.
;     2.  Read the MDB, which is block 2 of the disk, and copy it to the VCB.
;     3.  HFS: make an FCB for each of the 2 B*-trees and open them (AccessBT).
;         MFS: read the block map into the system heap, and do a check of all files.
;     4.  HFS: if the bit vcbAtVOK is 0, examine the full catalog, and correct the bitmap and the
;         counts (VMTCHECK).
;     5.  Look for an offline volume that is the same disk (VCHECKREMOUNT).
;     6.  HFS: write the MDB with the bit vcbAtVOK at 0, if the disk is not locked.
;
; For an online HFS volume without a lock, _Eject, _OffLine and _UnmountVol set vcbAtVOK to 1 on the
; disk. If the computer stops before that, the bit is 0, and the next mount does step 4. In step 5,
; the signature, the name, the date when the volume was made, and the open files must agree. Then
; the VCB of the offline volume gets the new data and stays, because FCBs and WDCBs point to it. The
; routine releases the new VCB. If there is no memory for the VCB or the MFS map, or no free FCB,
; MOUNTVOL sets a different volume offline and tries again.
;
; ONLINE, OFFLINE, EJECTED. These fields of the VCB tell where the disk is:
;
;                               vcbDrvNum ($48)     vcbDRefNum ($4A)
;     online                    the drive           the driver
;     offline, disk in drive    0                   the drive, as a negative number
;     ejected                   0                   the drive, as a positive number
;
; Eject1 does the work of _Eject and _OffLine. It writes all data and makes the buffers in the
; caches empty. It closes the 2 B*-trees, or releases the MFS block map. The VCB, the WDCBs and the
; FCBs of open files stay. A call that must have the disk then gets volOffLinErr. For a synchronous
; call, DSHook mounts the disk and does the call again.
;
; If the byte dqDIP of the drive is $08 to $7F, the disk cannot come out, and _Eject does an
; _OffLine. From $40 on, the driver also gets the eject call.
;
; _UnmountVol releases the VCB also. It gives fBsyErr if a file on the volume is open. With the HFS
; bit in the trap word it closes the files. The Shutdown Manager uses this form.
;
; HFS AND MFS. TFSVCBTst looks at the signature, and many routines have a branch for each format.
;
;                       HFS                               MFS
;     signature         'BD'                              $D2D7
;     directories       a tree of directories, in the     one list of files, in the blocks from
;                       catalog B*-tree                   vcbDirSt
;     space of a file   extents: 3 in the catalog, more   a chain of allocation blocks in the
;                       in the extents B*-tree            block map, 12 bits for each
;     free space        a bitmap, through its cache       the value 0 in the block map
;     vcbMAdr ($50)     the cache of the bitmap           the block map in RAM
;     length of a VCB   178 bytes                         94 bytes
;
; WHICH VOLUME. DtrmV3 looks for a volume name at the start of the path. If there is none, DtrmV1
; uses ioVRefNum:
;
;     above 0           a drive
;     0                 the default volume and directory
;     $8001 to $F000    a working directory
;     $F001 to $FFFF    a volume
;
; WORKING DIRECTORIES. A program from before HFS knows only volumes. OPENWD gives a number for a
; directory, and the program uses it as the number of a volume. WDCB 1 is the default directory, and
; WDCB 2 is for the search path (PMSP). DtrmV1 makes this list for a call without a directory ID. It
; has the given directory, the startup directory and the System folder. If the call gives fnfErr,
; CmdDone starts it again with the next directory of the list.
;
; EXTERNAL FILE SYSTEMS. If vcbFSID of a volume is not 0, a different file system does its calls,
; for example that of a file server. The field dQFSID of a drive has the same function for a mount.
; The call here ends with extFSErr. CmdDone then calls the routine in ToExtFS. This ROM also calls
; it for a disk with an unknown format (noMacDskErr). That routine can use ReadWDCB, SetUpWDCB and
; SetupDef. These 3 calls do not wait in the queue.
;
; VECTORS. Steps 4 and 5 of a mount start through JMtCheck and JCheckReMount. FindDrive, DtrmV1,
; DtrmV2, DtrmV3, CkExtFS and BMChk also go through a vector. The vectors are entries of the OS trap
; table, and a patch can replace the routine behind each one.
;
; PART 4: FILES BY NAME, from GetMFSVolInfo. This part has the calls that use the name of a file or
; a folder. It finds the item, and then reads or changes its directory entry. _Open comes here from
; the Device Manager. Other traps, such as _Create and _Rename, come directly. _CatMove, _DirCreate,
; _GetCatInfo and _SetCatInfo come through _HFSDispatch. The calls for an open file are in part 5.
;
; Each call starts with FSQueue and ends with a jump to CmdDone.
;
; FROM A NAME TO A FILE. FndFilName does this work for almost all of these calls. It goes through a
; vector to VFNDFILNAME, which continues in FndFN2. The steps are:
;
;     1. DtrmV3 finds the volume. A name such as Disk:Folder:File starts with the
;        volume name. If not, ioVRefNum selects the volume: 0 = the default, above 0 = a drive,
;        $8001 to $F000 = a working directory, other numbers below 0 = a volume.
;     2. VFNDFILNAME selects the first folder. After a volume name, it is the root (ID 2). If not,
;        it is ioDirID, but only if bit 9 of the trap word is 1 and ioDirID is not 0. In all other
;        conditions, it is the folder of the working directory, the default folder or the root.
;     3. FndFN2 reads one name after the other, up to a colon. CMGETCN gets the record of the name
;        from the catalog, and the ID in this record is the folder for the next name. An empty name
;        before a colon is a step up, to the folder that contains the current one.
;
; If the last name is not there, the error is fnfErr. If a folder before it is not there, the error
; is dirNFErr. For _Create, fnfErr is the good result: the name is free.
;
; Programs from before HFS do not know folders. For them, VDTRMV1 makes a list of up to 3 folders:
; the given folder, the startup folder and the System Folder. After fnfErr, CmdDone starts the call
; again with the next folder of the list. The list is not for a call with an ioDirID or an index, or
; for a name with a volume or a folder in it.
;
; THE RESULT. If there is no error, FndFilName gives these registers:
;
;     A1   MFS: the cache buffer with the directory block
;     A2   the VCB
;     A4   the last name in the path, and D2 its length
;     A5   HFS: the record in the catalog. MFS: the directory entry
;     D6   HFS: the ID of the folder in which the code looks for the last name
;     D7   HFS: the number of the catalog node with the record. 0 after a step up at the end
;
; A5 points into a buffer of the cache. A call that sets data changes it there, and then marks the
; buffer with CMUpdateCN (HFS) or MarkBlock (MFS). CkFilMod is FndFilName with a test for a locked
; volume. After an error it does not come back, but ends the call.
;
; HFS AND MFS. TFSVCBTst looks at the signature in the VCB. For HFS, the routines of CMSVCS.s
; change the catalog. For MFS, a branch goes to code in this part, for example to MFSOpen, MFSCreate
; or FndMFSFile. An MFS volume has one directory without folders. It is a group of adjacent blocks,
; and FndMFSFile reads them from the first one. An entry has:
;
;     0     flags: bit 7 = in use, bit 0 = locked    $18   data fork: logical and physical size
;     1     file type, the version byte              $20   resource fork: the same 3 fields
;     2     16 bytes for the Finder                  $2A   date of creation
;     $12   file number                              $2E   date of change
;     $16   data fork: first allocation block        $32   name, with a length byte
;
; The entries of a block have no space between them, and a flags byte of 0 ends them. An entry does
; not continue in the next block. On MFS, 2 files can have the same name if their types are
; different. _SetFilType changes the type, and gives an error for HFS. For MFS, _DirCreate and
; _CatMove give an error. _GetCatInfo makes a record for the root from the VCB.
;
; OPEN. VFILEOPEN looks for a file control block (FCB) that has the file number 0. Its offset in the
; FCB table is the reference number. The routine copies the sizes of one fork from the directory
; entry, and for HFS also the first extents and the name. Thus the FCB has the capital and small
; letters of the disk. PermssnChk lets only one FCB write to a fork, but permission 4 (shared) for
; all of them is an exception. The FCBs of a file have the same file number and VCB, and Gt1stMatch
; and GtNxtMatch find them. _Delete, _Rename and _GetFileInfo use this too. The size of an FCB is in
; FSFCBLen, 94 bytes.
;
; INDEX. _GetCatInfo and _GetFileInfo can also give item n of a folder. The VCB keeps the last
; position, thus the next call can continue from there. _GetFileInfo counts only files, and
; _GetCatInfo counts all items. Thus on HFS, _GetFileInfo starts again from item 1 after a
; _GetCatInfo by index. It also does this after a call that finds an HFS item by its name.
;
; MAIN ROUTINES. VFNDFILNAME and FndFN2 have the search for a name. FILECREATE and VFILEOPEN with
; SetupFCB show its use. RENAME has special parts, because the name of the root is also the name of
; the volume. No code uses GetMFSVolInfo, the first routine.
;
; PART 5: OPEN FILES, from TFSVCBTst. This part has the calls that use the reference number of an
; open file. _Read, _Write and _Close come here from the Device Manager, if the number is not
; negative. The other traps come directly. _GetFCBInfo, _LockRng and _UnlockRng come through
; _HFSDispatch. _Open is in part 4. The routines that read the directory and the block map of an MFS
; volume are also here, and most of those for the space on it.
;
; FCB. The reference number is the offset of a file control block in the table at FCBSPtr. The table
; starts with a word that has its size. Then come FCBs of 94 bytes each (FSFCBLen). Thus the first
; numbers are 2, 96 and 190. RfNCall examines the number and finds the FCB. An FCB is for one fork.
;
;     0     fcbFlNm: the file number, 0 = the FCB is free
;     4     fcbMdRByt: bit 0 = open for write, 1 = resource fork, 4 = shared access,
;           5 = the file has a lock, 7 = changed
;     5     fcbTypByt: the version byte of the file (MFS only)
;     6     fcbSBlk: the first allocation block (MFS only)
;     8     fcbEOF: the logical size                $C    fcbPLen: the physical size
;     $10   fcbCrPs: the mark                       $14   fcbVPtr: the VCB
;     $18   fcbBfAdr: always 0, this ROM has no private buffers for files
;     $1C   fcbFlPos: the block of the directory entry (MFS only)
;     $1E   fcbClmpSize: the clump size             $22   fcbBTCBPtr: for a B*-tree
;     $26   fcbExtRec: the first 3 extents          $32   fcbFType: the type for the Finder
;     $36   fcbCatPos: a node of the catalog        $3A   fcbDirID: the folder
;     $3E   fcbCName: the name, a string of up to 31 characters
;
; For a file on an MFS volume, the fields from $22 stay 0.
;
; While a file is open, the FCB has the correct sizes. A write does not change the directory entry.
; FClose does this. If a fork is open through more than one FCB, AdjEOF gives the sizes and the
; extents of one FCB to the others.
;
; READ AND WRITE. Seek calculates the new mark. Then VFILEREAD or VFILEWRITE divides the request:
;
;     1. The part up to the end of the first block, if the mark is in a block. GetBlock gets this
;        block into the cache, and DoPart copies the bytes.
;     2. The full blocks. CacheRdIP and CacheWrIP move them directly between the disk and the buffer
;        of the program. One transfer has only blocks that are adjacent on the disk.
;     3. The part of the last block, again through the cache.
;
; The cache keeps a block that DoPart changed, for example until the close. Thus CacheRdIP first
; writes the changed blocks of the file, and CacheWrIP removes previous copies from the cache.
;
; There are 2 special modes of _Read. The newline mode copies each byte through the cache, until the
; character or the end. Read-verify compares the disk with the buffer of the program. _GetFPos and
; _SetFPos are reads of 0 bytes.
;
; FROM THE MARK TO THE DISK. Lg2Phys changes a position in the file to a disk block, and tells how
; many bytes after it are adjacent. The cache calls it. For HFS, MapFBlock (FXM.s) looks in the
; 3 extents of the FCB, and then in the extents tree. For MFS, VLG2PHYS follows a chain in the block
; map.
;
; THE BLOCK MAP OF MFS. The map is in memory, and vcbMAdr is its address. It has a link of 12 bits
; for each allocation block, and the first block has the number 2. The link is the number of the
; next block of the same file. 1 = the last block of a file, 0 = a free block. The chain of a file
; starts at fcbSBlk. GtNxBlk reads a link, and SubMrk writes it.
;
; SIZE. If a write ends after fcbPLen, Alloc gets all the necessary space before the first byte
; moves, or gives an error. For HFS, EXTENDFILE does this, and MFSAlloc does it for MFS. New space
; keeps the data that was on the disk. _Allocate also accepts a part, if the disk does not have all
; the space. A smaller _SetEOF frees only full extents on HFS, and all blocks after the new end on
; MFS (MFSShrtnF).
;
; CLOSE. FClose does the work for _Close and _FlushFile. _FlushVol, _UnmountVol, _Eject and _OffLine
; also call it for the open files of a volume. If the file changed, FClose does these steps:
;
;     1. On HFS, it frees the blocks after the physical end, if it is possible to write to the file.
;     2. It writes the sizes, the extents (HFS) and the date into the directory entry.
;     3. On HFS, it puts a copy of the catalog record into the first block of a resource fork of 128
;        bytes or more.
;
; Then it writes the changed blocks of the file, and clears the FCB if FlushOnly is 0. The cache can
; keep the changed blocks of the directory for a longer time (VFLUSHCACHE). FlushBuffers calls
; FClose for the extents tree and the catalog. FClose closes them as B*-trees with BTClose, or
; flushes them with BTFlush if FlushOnly is set.
;
; READBLOCK. After BSR ReadBlock, the next instructions are not the return point. They are a
; subroutine for ReadBlock, which sets the arguments of GetBlock. RdFileBlk is an example.
;
; NAMES. FILEWRITE, FILECLOSE, FClose, RfNCall, TstMod, AdjEOF and Lg2Phys only jump through a
; vector in the OS trap table, and a patch can change the vector. The code is in VFILEWRITE and in
; the other routines with a V before the name. FileRead is an entry in SetFPos that jumps to
; VFILEREAD in the same way.
;
; FAULTS. FSAsync, DSHook, VFLUSHMDB, MOUNTVOL, VCHECKREMOUNT, VMTCHECK, DsposFCBs, OFFLINE,
; FlushBuffers, EJECT, VDTRMV3, SetVolInfo, SetVolName, SETDIR, OPENWD, CkFilLen and MFSFlush have
; faults. VFILEOPEN, CkDirBusy, FILEDELETE, RENAME, TFMOVE, RemovEntry, SetCatInfo, FndFN2,
; GETFILEINFO, VFILEREAD, VFCLOSE, FndFCB and FILEALLOC have faults too.

;---------------------------------------------------------------------------------------------------
; TURBOFS                                                                                   $009540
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
        DC.W      OPENWD-FSTrapTable            ; 1  OpenWD
        DC.W      CLOSEWD-FSTrapTable           ; 2  CloseWD
        DC.W      SETDIR-FSTrapTable            ; 3  set the default directory
        DC.W      GetDir-FSTrapTable            ; 4  get the default directory
        DC.W      TFMOVE-FSTrapTable            ; 5  CatMove
        DC.W      CreateDir-FSTrapTable         ; 6  DirCreate
        DC.W      GETWDINFO-FSTrapTable         ; 7  GetWDInfo
        DC.W      GetFCBInfo-FSTrapTable        ; 8  GetFCBInfo
        DC.W      GetCatInfo-FSTrapTable        ; 9  GetCatInfo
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
; FSQueueSync                                                                               $009594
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
; FSQueue                                                                                   $009598
;
; Puts a file call into the queue of the file system, because the file system does only one call at
; a time. Each file call but SetUpWDCB, SetupDef and ReadWDCB starts with a BSR to this routine.
; These 3 do not use the queue. The routine removes the return address
; from the stack and keeps it in ioCmdAddr. When the call is first in the queue, the file system
; jumps to that address, and the code after the BSR continues. All calls in
; the queue end with a jump to CmdDone.
; For a synchronous call, the routine waits for the result and returns to the caller of the trap.
; For an asynchronous call, it does not wait for the disk. The call can be complete at the return.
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
        ; A program can look at each file call here. The hook of Apple for System 7 does not come
        ; back. It removes this return address and replaces FSQueue and FSAsync
        ; (OS/HFS/FileMgrPatches.a:2710-2830).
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
        BEQ.S     FSQueue.notAsync
        TST.B     FrcSync                       ; is a flag set that makes all calls synchronous?
        BEQ.S     FSAsync                       ; no: FSAsync returns to the caller of the trap
        BRA.S     FSQueue.doItSync
FSQueue.notAsync:
        CLR.L     ioCompletion(A0)              ; only asynchronous calls have a completion routine
FSQueue.doItSync:
        MOVE.L    A0,-(SP)
        BSR.S     FSAsync                       ; put it into the queue. If the queue was empty, this also does the call
        MOVEA.L   (SP)+,A0
FSQueue.SyncWait:
        MOVE.W    ioResult(A0),D0               ; interrupts complete the call
        BGT.S     FSQueue.SyncWait
        EXT.L     D0
        ; The volume is offline. Tell the user to put the disk in, and then do the call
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
; FSAsync                                                                                   $009600
;
; Adds a file call to the queue of the file system. If the file system is not busy, the routine also
; starts the call.
;
; It does not look at the SCSI bus or at the interrupt mask. A call from an interrupt routine can
; thus start while a different SCSI operation is not complete. A note in FileMgrPatches.a
; (2831-2904) tells that a SCSI driver cannot wait for the bus. In System 7, a call waits until the
; bus is free. An asynchronous call also waits until the interrupt mask is 0.
;
; In:    A0.L  the parameter block
; Out:   D0.L  0 if the call waits in the queue. If it waits for the disk, the result of the driver
;              call. If the call is complete at the return, its result. But if CmdDone then starts
;              the next call, D0 comes from that call
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/TFS.a:706-747, 750-898 (CmdDone)
; Name:  Apple, TFS.a:706
;---------------------------------------------------------------------------------------------------
FSAsync:
        LEA       FSQHdr,A1
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        JSR       ENQUEUE(PC)                   ; put the call at the end of the queue
ToFSDispatch:
        ; CmdDone also comes here for the next call. The SR of the caller is on the stack.
        BSET      #0,FSBusy
        BEQ.S     FSAsync.FSDispatch            ; not busy: start the call
        MOVEQ     #0,D0                         ; busy: CmdDone starts this call when the others are complete
        MOVE.W    (SP)+,SR
        RTS
FSAsync.FSDispatch:
        MOVE.W    (SP)+,SR
        MOVEA.L   FSQHead,A0
        MOVEA.L   ioCmdAddr(A0),A1
        MOVEM.L   D3-D7/A2-A6,-(SP)             ; the code of the call can change all registers
        MOVEA.L   PMSPPtr,A6
        CLR.W     PMSPIndx(A6)                  ; 0: VDTRMV1 makes a new search path
        BTST      #asyncTrpBit,ioTrap(A0)
        SNE       FSCallAsync                   ; if the call is asynchronous, its disk input and output is too
        MOVEA.L   HFSStkTop,A6                  ; A6 = the stack of the file system, for data that stays during disk input and output
        JSR       (A1)                          ; continue the call. It ends in CmdDone
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
toDSFSErr:
        MOVEQ     #dsFSErr,D0                   ; there is an error in the queue: system error 27
        _SysError
CmdDone:
        CLR.B     CacheFlag
        EXT.L     D0
        BLE.S     FSAsync.haveError             ; 0 or a usual error
        MOVE.W    D0,HFSDSErr                   ; keep the internal error code for debug work
        MOVEQ     #fsDSIntErr,D0                ; the caller sees only this code
FSAsync.haveError:
        MOVEA.L   FSQHead,A0
        CMPI.W    #fsQType,qType(A0)            ; is this a file call?
        BNE.S     toDSFSErr
        CMPI.W    #fnfErr,D0
        BNE.S     FSAsync.cd_CkExtFS
        ; File not found. Use the search path, but not if the caller gave a directory.
        BTST      #HFSBit,ioTrap(A0)
        BEQ.S     FSAsync.tryPath               ; a call without a directory ID
        TST.L     ioDirID(A0)
        BNE.S     FSAsync.cd_CkExtFS            ; the caller gave a directory
FSAsync.tryPath:
        BTST      #noPMSP,HFSFlags
        BNE.S     FSAsync.cd_CkExtFS            ; the search path is off
        BTST      #skipPMSP,HFSFlags            ; the call does not want the search path
        BNE.S     FSAsync.cd_CkExtFS
        ; A fault: for a name such as Disk:File, there is no new list, and PMSPIndx is 0. But the
        ;          first entry has the offset 2. Thus the code reads the list of a previous call at
        ;          incorrect positions. It can look for the file again, one time for each entry of
        ;          that list. The result stays fnfErr.
        MOVEA.L   PMSPPtr,A1
        MOVEM.L   D1/A2,-(SP)
        MOVE.W    PMSPIndx(A1),D1               ; the last entry that the file system tried
FSAsync.nextEntry:
        ADDQ.W    #SPEntLen,D1
        CMP.W     (A1),D1                       ; the first word of the table is its length
        BGE.S     FSAsync.haveEntry             ; end of the table
        MOVE.W    SPVRefNum(A1,D1.W),D0         ; the volume of this entry
        BEQ.S     FSAsync.haveEntry             ; end of the entries
        BSR.W     GetVCBRfn                     ; A2 = the volume
        BNE.S     FSAsync.haveEntry
        MOVE.W    vcbDrvNum(A2),D0
        BLE.S     FSAsync.nextEntry             ; the volume is offline: use the next entry
FSAsync.haveEntry:
        MOVE.W    D1,PMSPIndx(A1)               ; the call uses this entry as its default directory
        MOVE.W    D1,D0
        MOVEM.L   (SP)+,D1/A2
        CMP.W     (A1),D0
        BGE.S     FSAsync.notFound              ; no more entries
        TST.W     SPVRefNum(A1,D0.W)
        BEQ.S     FSAsync.notFound
        MOVEQ     #0,D0                         ; make D0 as it was at the start of the call
        MOVE.B    ioTrap+1(A0),D0
        MOVEA.L   ioCmdAddr(A0),A1
        JMP       (A1)                          ; do the call again
FSAsync.notFound:
        MOVEQ     #fnfErr,D0
FSAsync.cd_CkExtFS:
        BCLR      #skipPMSP,HFSFlags
        MOVE.L    ExtFSHook,D2
        BLE.S     FSAsync.8
        MOVEA.L   D2,A1
        JSR       (A1)                          ; a program can look at the result
FSAsync.8:
        MOVE.L    ToExtFS,D2
        BLE.S     FSAsync.cd_DeQueue            ; there is no external file system
        MOVEA.L   D2,A1
        ; Only 2 errors go to the external file system: extFSErr (the volume belongs to it), and
        ; noMacDskErr (a new disk has an unknown format). In the SE and the Mac II, a disk with an
        ; unknown format does not go there. A patch of the System corrects them.
        CMPI.W    #extFSErr,D0
        BEQ.S     FSAsync.external
        CMPI.W    #noMacDskErr,D0
        BNE.S     FSAsync.cd_DeQueue            ; a different result: the call is complete
        CLR.L     ReqstVol                      ; a new disk has no VCB
FSAsync.external:
        MOVEA.L   FSQHead,A0
        CMPI.W    #fsQType,qType(A0)
        BNE.W     toDSFSErr                     ; not a file call: system error
        MOVEQ     #extFSErr,D0                  ; the result, if the external file system does not know the call
        TST.W     ioTrap(A0)
        BLT.S     FSAsync.callExt               ; a usual trap word: $Axxx
        ; For _HFSDispatch, FSQueue changed the trap word. Make it $A060 again, with the selector in
        ; D0.
        MOVEQ     #0,D0
        MOVE.B    ioTrap+1(A0),D0
        CLR.B     ioTrap+1(A0)
        ORI.W     #$A060,ioTrap(A0)
FSAsync.callExt:
        JSR       (A1)                          ; the external file system does the call
FSAsync.cd_DeQueue:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        CLR.W     FSBusy
        MOVEA.L   FSQHead,A0
        CMPI.W    #fsQType,qType(A0)
        BNE.W     toDSFSErr                     ; not a file call: system error
        MOVE.L    (A0),FSQHead                  ; remove the call from the queue
        BNE.S     FSAsync.cd_CallComp
        CLR.L     FSQTail                       ; the queue is empty
FSAsync.cd_CallComp:
        MOVE.W    (SP)+,SR
        MOVE.W    D0,ioResult(A0)               ; a synchronous call waits for this value
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     FSAsync.cd_DispNext           ; no completion routine
        MOVEA.L   D1,A1
        TST.W     D0                            ; the completion routine can use the condition codes
        ; A bug: D0 is not on the stack during this call. If an asynchronous call is complete
        ;        immediately, the program gets the D0 of the completion routine.
        JSR       (A1)
FSAsync.cd_DispNext:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        TST.L     FSQHead
        BNE.W     ToFSDispatch                  ; start the next call
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; FInitQueue                                                                                $009766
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
; DSHook                                                                                    $009780
;
; Tells the user to put back a disk that is not in a drive, then does the call that gave the error
; again. This is the Disk Switch alert. Command-period stops the wait, and memFullErr from MountVol
; also stops it. The caller then gets volOffLinErr. The new call must get the same registers. Thus
; the routine writes the trap word and an RTS into low memory, and jumps there at the end.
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
        BPL.S     DSHook.TellUser               ; positive: the disk is out of the drive
        NEG.W     D3                            ; negative: the disk is in the drive
        MOVE.W    D3,ioDrvNum(A0)
        ; MountVol makes heap blocks: a VCB, and 2 BTCBs (HFS). Thus a file call that comes here can
        ; move memory, also _Read. The list in Inside Macintosh (SpInside, Appendix B) has MountVol,
        ; but not PBRead or PBWrite. In System 7, a volume that comes back uses its old blocks
        ; again, and this MountVol gets no new memory (FileMgrPatches.a:2059-2066, 2392-2416).
        _MountVol
        BNE.S     DSHook.TellUser               ; no mount: tell the user
        MOVEQ     #0,D3                         ; 0 = do the call again
        BRA.W     DSHook.DSExit
        ; Set the rectangle of the alert. Bit 7 of its first byte becomes clear: the alert uses this
        ; rectangle. If DskSwtchHook is empty, FSQueue then does not start one more alert.
        ; Usually this hook has the address of DSHook, and FSQueue does not look at the bit.
DSHook.TellUser:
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
DSHook.regions:
        LEA       AllocFakeRgns-DSHook.regions.L,A0 ; AllocFakeRgns: fills the simulated regions of the port
        JSR       DSHook.regions(PC,A0.L)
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
        ; After the Resume button of an alert, this trap returns with SP 4 bytes lower (see
        ; SysErr2).
        ; The MOVEA.L D5,SP at .restore corrects this. If the screen was not saved, the MOVEM at
        ; .DSExit gets incorrect registers, and the RTS goes to an incorrect address.
DSHook.ask:
        MOVEQ     #dsReinsert,D0
        _SysError                               ; show the alert
        ; If the drive of the volume has a different disk, eject that disk.
        MOVE.L    DrvQHdr+qHead,D0
DSHook.nextDrive:
        BEQ.S     DSHook.WaitForDsk             ; drive not found
        MOVEA.L   D0,A1
        CMP.W     dQDrive(A1),D3
        BEQ.S     DSHook.found
        MOVE.L    qLink(A1),D0
        BRA.S     DSHook.nextDrive
        ; The .Sony driver writes 1 when it finds a new disk ($02DCB4). It writes 2 at the first
        ; read or write of that disk ($02D2F0), and 3 for a 2 MB disk with a GCR format ($02ECEE).
        ; SonyEqu.a:457-461 gives the values 1 and 2. This code ejects a disk with the value 1 or 2,
        ; but not with the value 3.
DSHook.found:
        MOVE.B    dqDIP(A1),D0                  ; is a disk in the drive?
        CMPI.B    #1,D0                         ; 1 = a disk is in the drive
        BEQ.S     DSHook.eject
        CMPI.B    #2,D0                         ; 2 = the same, after the first read or write of this disk
        BNE.S     DSHook.WaitForDsk             ; no disk, the value 3, or a disk that does not eject
DSHook.eject:
        MOVE.W    D3,D1
DSHook.EjectMtDisk:
        MOVEQ     #2,D2                         ; 2 = the caller is the Disk Switch
        BSR.W     DoEject
        ; Wait for a disk or a key.
DSHook.WaitForDsk:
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
        BNE.S     DSHook.WaitForDsk             ; no: ignore the key
        ; The keys 0, 1 and 2 give a drive. The ADD.B gives the character code - $33, and the ADDQ.B
        ; makes a carry only for the characters 0, 1 and 2.
        MOVEQ     #-$33,D1
        ADD.B     D0,D1
        ADDQ.B    #3,D1
        BCC.S     DSHook.WaitForDsk             ; a different key: ignore it
        EXT.W     D1                            ; D1 = 0, 1 or 2
        BNE.S     DSHook.haveDrive
        MOVEQ     #3,D1                         ; key 0 is drive 3
DSHook.haveDrive:
        MOVEQ     #kEjectFromKeyboard,D2        ; 1 = the caller is a key
        MOVEA.L   JDoEject,A0
        JSR       (A0)                          ; a patch can replace the eject code
        BRA.S     DSHook.WaitForDsk
DSHook.period:
        BTST      #cmdKey,D1
        BEQ.S     DSHook.WaitForDsk             ; a period without Command: ignore it
        BRA.S     DSHook.restore                ; the user gives up. D3 is not zero here
DSHook.disk:
        MOVEA.L   D7,A0                         ; the parameter block on the stack
        MOVE.W    D0,ioDrvNum(A0)
        MOVE.W    D0,D1                         ; keep the drive number for an eject
        _MountVol
        BEQ.S     DSHook.restore                ; mounted: D3 is 0, do the call again
        CMPI.W    #memFullErr,D0
        BNE.S     DSHook.EjectMtDisk            ; a different error: eject the disk and wait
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
        BEQ.S     DSHook.DSExit                 ; no port to set
DSHook.setPort:
        MOVE.L    D4,-(SP)                      ; the port of the caller
        _SetPort
        ; The next system alert uses its usual rectangle again.
DSHook.DSExit:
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
        BGT.S     DSHook.TFSAgain               ; positive: an HFSDispatch call
        JMP       TrapAgain
        ; For an HFSDispatch call, ioTrap is $0mNN: m = flags, NN = the call. Make the trap word
        ; $Am60 from it, and put NN into D0.
DSHook.TFSAgain:
        ORI.B     #$A0,TrapAgain
        MOVE.B    #$60,TrapAgain+1              ; $A060 is HFSDispatch
        ANDI.W    #$FF,D0                       ; D0 = the number of the call
        JMP       TrapAgain

;---------------------------------------------------------------------------------------------------
; DoEject                                                                                   $009920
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
; InitFS                                                                                    $009954
;
; Starts the file system. It makes the tables for open files and for working directories, a stack,
; the default search path and 3 disk caches. The first error stops it, and it does not release the
; memory.
;
; In:    D0.W  the number of open files, from the boot blocks. A machine with more than 128 KB gets
;              4 times this number
; Out:   D0.W  0 = good, -1 = not sufficient memory
; Uses:  D0-D2, A0-A2
; Apple: OS/HFS/TFS.a:1304-1432
;---------------------------------------------------------------------------------------------------
InitFS:
        TST.W     FSFCBLen
        BPL.W     InitFS.FSInitOK               ; not negative: the file system is there
        MOVE.W    #$5E,FSFCBLen                 ; the length of one entry for an open file, 94 bytes
        LEA       FileVars,A0
        MOVEQ     #$50,D1
InitFS.clear:
        CLR.W     (A0)+                         ; 81 words
        DBF       D1,InitFS.clear
        MOVE.W    #2,DrMstrBlk
        CMPI.W    #2,MemTop                     ; the high word of MemTop: 2 = 128 KB
        BLE.S     InitFS.haveCount
        LSL.W     #2,D0
InitFS.haveCount:
        MOVE.W    D0,D2
        ; The table of open files (FCBs). Its first word is its length.
        MULU.W    #94,D0
        ADDQ.W    #2,D0
        MOVE.W    D0,D1
        _NewPtrSysClear
        BNE.W     InitFS.FSInitErr
        MOVE.W    D1,(A0)
        MOVE.L    A0,FCBSPtr
        ; The table of working directories, with the same number of entries.
        MULU.W    #WDCBLen,D2
        MOVE.L    D2,D0
        ADDQ.W    #2,D0
        MOVE.W    D0,D1
        _NewPtrSysClear
        BNE.W     InitFS.FSInitErr
        MOVE.W    D1,(A0)
        MOVE.L    A0,WDCBsPtr
        ; The table of Switcher has the address of this table too, as its complement, and its
        ; length.
        ; The word at WDCBSWOS is the offset in that table ($28). The reason for the complement is
        ; not known.
InitFS.wdFar:
        LEA       WDCBSWOS-InitFS.wdFar.L,A2
        LEA       InitFS.wdFar(PC,A2.L),A2      ; A2 = the address of WDCBSWOS
        MOVEA.W   (A2),A2
        ADDA.L    SwitcherTPtr,A2               ; the table that InitSwitcherTable made
        MOVE.L    A0,(A2)
        NOT.L     (A2)+
        MOVE.W    D1,(A2)                       ; the length
        ; The stack of the file system: $500 bytes, and $10 bytes above it. HFSStkTop points to the
        ; end of the $500 bytes.
        MOVE.L    #$510,D0
        _NewPtrSysClear
        BNE.S     InitFS.FSInitErr
        ADDA.W    #$500,A0
        MOVE.L    A0,HFSStkTop
        ; The search path (PMSP): a header of 6 bytes, then the length, then the entries.
        MOVEQ     #PMSPSize,D0
        _NewPtrSysClear
        BNE.S     InitFS.FSInitErr
        ; The same for the search path. Its offset is $2E.
InitFS.spFar:
        LEA       PMSPSWOS-InitFS.spFar.L,A2
        LEA       InitFS.spFar(PC,A2.L),A2
        MOVEA.W   (A2),A2                       ; the entry: an offset in the switcher table
        ADDA.L    SwitcherTPtr,A2               ; the address of the variable in the table
        MOVE.L    A0,(A2)                       ; the address of the search path
        NOT.L     (A2)                          ; all bits inverted, as for the other entries
        ADDQ.L    #SPHdrSize,A0
        MOVEQ     #50,D0
        MOVE.W    D0,(A0)
        MOVE.L    A0,PMSPPtr
        ; The 3 caches. Each InitCache gets the number of blocks in D0 and the size of a block in
        ; D1.
        MOVE.W    #512,D1
        MOVEQ     #1,D0                         ; the volume bitmaps: 1 block
        JSR       InitCache(PC)
        BNE.S     InitFS.FSInitErr
        MOVE.L    A1,SysBMCPtr
        MOVEQ     #1,D0                         ; the volume data: 2 blocks, or 1 in a 128 KB machine
        CMPI.W    #2,MemTop
        BLE.S     InitFS.volumeCache
        MOVEQ     #2,D0
InitFS.volumeCache:
        JSR       InitCache(PC)
        BNE.S     InitFS.FSInitErr
        MOVE.L    A1,SysVolCPtr
        MOVEQ     #4,D0                         ; the catalogs: 16 blocks, or 4 in a 128 KB machine
        CMPI.W    #2,MemTop
        BLE.S     InitFS.catalogCache
        MOVEQ     #$10,D0
InitFS.catalogCache:
        JSR       InitCache(PC)
        BNE.S     InitFS.FSInitErr
        MOVE.L    A1,SysCtlCPtr
        LEA       DSHook(PC),A0
        MOVE.L    A0,DskSwtchHook               ; tells the user to put a disk into the drive
InitFS.FSInitOK:
        MOVEQ     #0,D0
        RTS
InitFS.FSInitErr:
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DivUp                                                                                     $009A42
;
; Calculates how many allocation blocks are necessary for a number of bytes: a division with the
; quotient increased if there is a remainder.
;
; In:    D0.L  number of bytes
;        D1.W  block size in bytes. The quotient must fit in 16 bits
; Out:   D0.L  number of blocks, high word 0. If the quotient does not fit in 16 bits, the result is
;              incorrect: the low word of the number of bytes, plus 1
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
; RoundAlloc                                                                                $009A56
;
; Converts a number of bytes to allocation blocks, and increases it to full clumps. VBLKALLOC
; tries to mark this number of blocks, thus the blocks of a file stay together. It stops before
; that at a used block, at the end of the volume, or if no block is free.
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
; QWordSearch                                                                               $009A78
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
; GetVCBRfn                                                                                 $009A98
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
; GetVCBDrv                                                                                 $009AB2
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
; GetWDCBRfn                                                                                $009AE6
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
; MarkVCB                                                                                   $009B10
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
; MarkVCBTime                                                                               $009B12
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
; MarkVCBDirty                                                                              $009B1A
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
; FlushMDB                                                                                  $009B20
;
; Writes the master directory block of a volume, through the vector JFlushMDB. A patch can thus
; replace VFLUSHMDB.
;
; In:    A2.L  VCB
;        A6.L  the stack of the File Manager
; Out:   The condition codes show D0.W, which does not change
; Uses:  A3
; Name:  Apple, FileMgrPatches.a:394 (FlushMDB)
;---------------------------------------------------------------------------------------------------
FlushMDB:
        MOVE.L    JFlushMDB,-(SP)               ; the address of VFLUSHMDB (trap $A0B4), or of a patch
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VFLUSHMDB                                                                                 $009B26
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
VFLUSHMDB:
        ; The return address goes to the A6 stack. The disk access can be asynchronous, and the A7
        ; stack does not stay the same then.
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D0-D2/A0-A1,-(A6)
        TST.B     vcbFlags(A2)                  ; bit 7 = dirty
        BPL.W     VFLUSHMDB.FlMDBExit           ; not dirty: do not write
        MOVEA.L   vcbBufAdr(A2),A1              ; the cache of this volume
        MOVE.W    vcbVRefNum(A2),D0
        MOVEQ     #0,D1                         ; no flags
        MOVEQ     #2,D2                         ; the MDB is block 2
        JSR       GetBlock(PC)                  ; A0 = the cache buffer with the block
        BNE.W     VFLUSHMDB.FlMDBExit           ; error: the VCB stays dirty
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
VFLUSHMDB.FlMDBExit:
        MOVEM.L   (A6)+,D0-D2/A0-A1
        MOVE.L    (A6)+,-(SP)                   ; the return address
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; MakeStkPB                                                                                 $009BE8
;
; Makes a parameter block on the stack of the caller, with zero in all 64 bytes. The caller must
; remove it: ADDA.W #ioVQElSize,SP.
;
; Out:   A0.L  parameter block, the same address as SP
; Uses:  D0, A0
; Apple: OS/HFS/TFSVOL.a:215-222
;---------------------------------------------------------------------------------------------------
MakeStkPB:
        ; Remove the return address first, because the block goes to the same position on the stack.
        MOVEA.L   (SP)+,A0
        MOVEQ     #$1F,D0                       ; 32 words
MakeStkPB.clear:
        CLR.W     -(SP)
        DBF       D0,MakeStkPB.clear
        MOVE.L    A0,-(SP)                      ; the return address again
        MOVEA.L   SP,A0
        ADDQ.W    #4,A0                         ; A0 = the block, behind the return address
        RTS

;---------------------------------------------------------------------------------------------------
; MOUNTVOL                                                                                  $009BFA
;
; The MountVol trap. If there is no memory for the VCB or the MFS map, or no free FCB, it sets a
; different volume offline and tries again. It stops when all volumes of this system are offline.
; If _OffLine gives an error each time for the same volume, this loop has no end.
;
; In:    A0.L  parameter block: ioDrvNum = the drive
; Out:   D0.W  result code
;        ioVRefNum  volume reference number, if there is no error
; Uses:  D0, D2, A1, and what the routines in FSQueueHook and DskSwtchHook change, but
;        not D1 and A0
; Apple: The MountVol of 1994 does not take other volumes offline (OS/HFS/TFSVOL.a:250, 316-650).
;        OS/HFS/FileMgrPatches.a:1915-1935 has a patch that removes this step
;---------------------------------------------------------------------------------------------------
MOUNTVOL:
        MOVE.W    ioDrvNum(A0),D2
        MOVEM.L   D1-D2/A0-A1,-(SP)
        BSR.S     MountVolOnce                  ; one try
        MOVEM.L   (SP)+,D1-D2/A0-A1
        CMPI.W    #memFullErr,D0
        BEQ.S     MOUNTVOL.makeSpace            ; no memory: make space
        CMPI.W    #tmfoErr,D0
        BEQ.S     MOUNTVOL.makeSpace            ; no FCB for the 2 B*-trees: make space
        RTS
MOUNTVOL.makeSpace:
        MOVE.W    D2,ioDrvNum(A0)               ; the try can put ioVRefNum in the same field
        ; Find the first volume that is in a drive and is not for an external file system.
MOUNTVOL.search:
        MOVE.L    VCBQHdr+qHead,D0
MOUNTVOL.check:
        BEQ.S     MOUNTVOL.noMemory             ; no volume that it can set offline: no more space
        MOVEA.L   D0,A1
        TST.W     vcbFSID(A1)
        BNE.S     MOUNTVOL.next                 ; a volume of an external file system: not this one
        MOVE.W    vcbDrvNum(A1),D2
        BNE.S     MOUNTVOL.offline              ; not 0: in a drive
MOUNTVOL.next:
        MOVE.L    qLink(A1),D0
        BRA.S     MOUNTVOL.check
MOUNTVOL.offline:
        MOVE.L    A0,-(SP)
        BSR.S     MakeStkPB
        MOVE.W    D2,ioVRefNum(A0)              ; a drive number is also correct here
        _OffLine                                ; this also moves the VCB to the end of the queue
        ADDA.W    #ioVQElSize,SP                ; this does not change the condition codes
        MOVEA.L   (SP)+,A0
        BNE.S     MOUNTVOL.search               ; an error: start at the first volume again
        BRA.S     MOUNTVOL                      ; try the mount again
MOUNTVOL.noMemory:
        MOVEQ     #memFullErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MountVolOnce                                                                              $009C4A
;
; Tries to mount the volume in a drive. It makes a VCB, reads the master directory block (MDB) and
; opens the extents tree and the catalog tree. The source by Apple calls an HFS volume "TFS"
; (Turbo). If the last unmount was not correct, the routine continues in VMTCHECK, which examines
; the full catalog and corrects the counts in the VCB. This is slow. The end is VCHECKREMOUNT. It
; looks for the same volume in the list of offline volumes. If it finds it, the previous VCB gets
; the new data and stays in use, because open files point to it.
;
; The 2 parts have vectors in low memory, JMtCheck and JCheckReMount. Thus a patch can replace each
; part. In the SE all is one routine without these vectors.
;
; Name:  ours
; In:    A0.L  parameter block: ioDrvNum = the drive
; Out:   D0.W  result code
;        ioVRefNum  volume reference number
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:428-902. The source of 1994 has no code for the remount here
;---------------------------------------------------------------------------------------------------
MountVolOnce:
        ; FSQueueSync keeps the return address in the queue and returns to MOUNTVOL when the call is
        ; complete. The code from here runs as the call at the start of the queue. FSAsync starts
        ; it, or the CmdDone of an earlier call. It does not return, but ends in CmdDone.
        BSR.W     FSQueueSync                   ; wait for the calls before this one
        ST        NewMount                      ; a new volume, until we know better
mv_Start:
        MOVEQ     #paramErr,D0
        MOVE.W    ioDrvNum(A0),D2
        BLE.S     MountVolOnce.toMVDone         ; not a drive number
        MOVE.W    D2,D0
        BSR.W     GetVCBDrv                     ; is there a volume for this drive?
        BNE.S     MountVolOnce.mv_getDrive      ; no
        TST.W     vcbDrvNum(A2)
        BEQ.S     MountVolOnce.mv_getDrive      ; yes, but offline: possibly a remount
        MOVEQ     #volOnLinErr,D0               ; the volume is online
MountVolOnce.toMVDone:
        BRA.W     MtVolDone                     ; D0 = the error
        ; Make a new VCB in the system heap. If the volume is not new, the code releases it at the
        ; end.
MountVolOnce.mv_getDrive:
        BSR.W     FindDrive                     ; D1 = reference number of the disk driver
        BNE.S     MountVolOnce.toMVDone         ; no such drive, or an external file system
        MOVEA.L   A0,A2                         ; keep the parameter block
        MOVE.L    #vcbLength,D0
        _NewPtrSysClear
        BNE.S     MountVolOnce.toMVDone         ; no memory
        LEA       VCBQHdr,A1
        TST.L     qHead(A1)
        BNE.S     MountVolOnce.enqueue          ; there are other volumes
        ; The first volume is also the default volume. The first WDCB in the table is for the
        ; default directory: set it to the root.
        MOVE.L    A0,DefVCBPtr
        MOVEA.L   WDCBsPtr,A1
        MOVE.L    A0,WDVCBPtr+2(A1)             ; the table starts with a word for its size
        MOVEQ     #fsRtDirID,D0
        MOVE.L    D0,WDDirID+2(A1)
        CLR.L     WDCatHint+2(A1)
        CLR.L     WDProcID+2(A1)
        LEA       VCBQHdr,A1
MountVolOnce.enqueue:
        JSR       ENQUEUE(PC)                   ; put the VCB at the end of the queue
        EXG       A0,A2                         ; A2 = the VCB from here
        MOVE.W    D2,vcbDrvNum(A2)
        MOVE.W    D1,vcbDRefNum(A2)
        MOVEA.L   SysVolCPtr,A1                 ; all volumes use one cache
        MOVE.L    A1,vcbBufAdr(A2)
        ; Find a free volume reference number: start at -1 and count down.
        MOVEQ     #0,D0
MountVolOnce.mv_GetVRef:
        SUBQ.W    #1,D0
        MOVEM.L   D0/A2,-(SP)
        BSR.W     GetVCBRfn                     ; does a volume have this number?
        MOVEM.L   (SP)+,D0/A2
        BEQ.S     MountVolOnce.mv_GetVRef       ; yes: try the next number
        MOVE.W    D0,vcbVRefNum(A2)
        CMPA.L    DefVCBPtr,A2
        BNE.S     MountVolOnce.mv_GetMDB        ; not the default volume
        MOVE.W    D0,DefVRefNum
        ; Read the MDB, block 2 of the disk.
MountVolOnce.mv_GetMDB:
        MOVEQ     #0,D1                         ; no flags
        MOVEQ     #2,D2
        JSR       GetBlock(PC)                  ; A0 = the cache buffer
        BNE.W     MtVolEr2                      ; an error of GetBlock
        MOVEA.L   A0,A5                         ; A5 = the MDB in the buffer
        ; Release the buffer and make it empty. A buffer knows its volume only by the address of the
        ; VCB, and a later VCB can get the same address. The data stays in memory until the next
        ; block comes, and the code continues to read it there.
        MOVEQ     #kRBtrash,D1                  ; make the buffer empty and do not write it
        JSR       RelBlock(PC)
        CMPI.W    #$4244,(A5)                   ; "BD": HFS
        BEQ.S     MountVolOnce.mv_GotMDB
        MOVEQ     #noMacDskErr,D0
        CMPI.W    #-$2D29,(A5)                  ; $D2D7: the first file system, MFS
        BNE.W     MtVolEr2                      ; a disk of a different system
        ; The allocation block size must not be 0, and 512 must divide it fully.
MountVolOnce.mv_GotMDB:
        MOVEQ     #badMDBErr,D0
        MOVE.L    drAlBlkSiz(A5),D1
        BEQ.W     MtVolEr1
        ANDI.W    #$1FF,D1
        BNE.W     MtVolEr1
        LEA       vcbDInfoSt(A2),A1
        MOVEQ     #vcbDILen,D0
        _BlockMove                              ; copy the part that MFS and HFS have
MountVolOnce.MV_GetWPStatus:
        MOVEA.L   FSQHead,A0                    ; the parameter block of the user
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)  ; give the number to the user
        ; Get the status of the lock on the disk from the driver. The drive and the driver are in
        ; the block from the read of the MDB.
        LEA       Params,A0
        MOVE.W    #drvStsCode,csCode(A0)
        CLR.B     csParam+2(A0)
        _Status                                 ; the status of the drive
        MOVEQ     #-$80,D0
        AND.B     csParam+2(A0),D0              ; keep only bit 7: the lock of the disk
        MOVE.B    D0,vcbAtrb+1(A2)              ; bit 7 = vcbWrProt. Bits 0-2 become 0: no repairs
        BSR.W     TFSVCBTst                     ; HFS or MFS?
        BNE.W     MV_GetMFSMap                  ; MFS: that code continues at CheckRemount
        ; HFS: copy the remaining part of the MDB.
        LEA       drTInfoSt(A5),A0
        LEA       vcbTDInfoSt(A2),A1
        MOVEQ     #vcbTDILen,D0
        _BlockMove
        MOVE.L    vcbAlBlkSiz(A2),D1
        MOVE.L    drXTFlSize(A5),D0
        JSR       DivUp(PC)
        MOVE.W    D0,vcbXTAlBks(A2)             ; size of the extents tree in allocation blocks
        MOVE.L    drCTFlSize(A5),D0
        JSR       DivUp(PC)
        MOVE.W    D0,vcbCTAlBks(A2)             ; size of the catalog tree
        CLR.W     vcbAllocPtr(A2)               ; look for free blocks from the start of the disk
        ADDQ.L    #1,vcbWrCnt(A2)               ; the source of Apple: the last write of the MDB was not in the count
        ; Make an FCB for each of the 2 B*-trees. Their first 3 extents come from the MDB.
        BSR.W     FindFCB                       ; D1 = reference number, A1 = the table of FCBs
        BNE.W     MtVolErr                      ; too many files open
        MOVE.W    D1,vcbXTRef(A2)
        MOVE.L    drXTFlSize(A5),fcbEOF(A1,D1.W)
        MOVE.L    drXTFlSize(A5),fcbPLen(A1,D1.W)
        MOVEQ     #$C,D0
        LEA       drXTExtRec(A5),A0
        LEA       fcbExtRec(A1,D1.W),A1
        _BlockMove
        BSR.W     FindFCB                       ; the catalog
        BNE.W     MtVolErr                      ; too many files open
        MOVE.W    D1,vcbCTRef(A2)
        MOVE.L    drCTFlSize(A5),fcbEOF(A1,D1.W)
        MOVE.L    drCTFlSize(A5),fcbPLen(A1,D1.W)
        MOVEQ     #$C,D0
        LEA       drCTExtRec(A5),A0
        LEA       fcbExtRec(A1,D1.W),A1
        _BlockMove
        MOVE.L    SysBMCPtr,vcbMAdr(A2)         ; the cache for the bitmap
        MOVE.L    SysCtlCPtr,vcbCtlBuf(A2)      ; the cache for the B*-trees
        ; Open the 2 B*-trees.
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #fsXTCNID,D1
        MOVE.L    vcbXTClpSiz(A2),D2
        MOVEA.L   vcbCtlBuf(A2),A1
        LEA       FXMKeyCmp(PC),A3              ; the routine that compares 2 keys of this tree
        BSR.W     AccessBT
        BNE.W     MtChkErr                      ; damaged, no memory or a disk error: all give badMDBErr
        MOVE.W    vcbCTRef(A2),D0
        MOVEQ     #fsCTCNID,D1
        MOVE.L    vcbCTClpSiz(A2),D2
        MOVEA.L   vcbCtlBuf(A2),A1
        LEA       CMKeyCmp(PC),A3
        BSR.W     AccessBT
        BNE.W     MtChkErr                      ; damaged, no memory or a disk error: all give badMDBErr
        ; The bit vcbAtVOK in the MDB is 1 only after a correct _UnmountVol, _Eject or _OffLine. If
        ; it is 0, the computer stopped with the volume in use: examine it.
        BCLR      #vcbAtVOK,vcbAtrb(A2)
        BEQ.W     MtCheck                       ; 0: do the slow test
CheckRemount:
        MOVE.L    JCheckReMount,-(SP)           ; the address of VCHECKREMOUNT (trap $A0B0), or of a patch
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VCHECKREMOUNT                                                                             $009E10
;
; The last part of a mount. It looks for an offline volume that is the same as the new one. If it
; finds one, the previous VCB gets the new data, and the new VCB goes away. If not, the new VCB
; stays. Then, for an HFS disk without a lock, the routine writes the MDB with the mark for a volume
; in use. The error exits of the mount are here too.
;
; In:    A2.L  the new VCB
;        A6.L  the stack of the File Manager
; Out:   D0.W  result code, for CmdDone
;        ioVRefNum  volume reference number of the previous VCB, for a remount
; Uses:  not applicable: the code does not return. It goes to CmdDone, the end of the file call
; Apple: OS/HFS/FileMgrPatches.a and TFSVOL.a have a different form of this code
;---------------------------------------------------------------------------------------------------
VCHECKREMOUNT:
        ; Is this an offline volume that comes back? Compare with all other VCBs. The code for MFS
        ; volumes also continues here.
        MOVE.L    VCBQHdr+qHead,D0
VCHECKREMOUNT.nextVCB:
        BEQ.W     VCHECKREMOUNT.MtVolOK         ; none: a new volume
        MOVEA.L   D0,A4                         ; A4 = a VCB, A2 = the new VCB
        CMPA.L    A4,A2
        BEQ.S     VCHECKREMOUNT.notSame         ; the new VCB itself
        MOVE.W    vcbSigWord(A4),D0
        CMP.W     vcbSigWord(A2),D0
        BNE.S     VCHECKREMOUNT.notSame         ; a different file system
        MOVE.L    vcbCrDate(A4),D0
        CMP.L     vcbCrDate(A2),D0
        BNE.S     VCHECKREMOUNT.notSame         ; a different creation date
        LEA       vcbVN(A4),A1
        LEA       vcbVN(A2),A3
        ; The compare includes the characters after the end of a short name.
        MOVEQ     #$D,D0                        ; 14 words: the length and 27 characters of the name
VCHECKREMOUNT.compare:
        CMPM.W    (A1)+,(A3)+
        DBNE      D0,VCHECKREMOUNT.compare
        BNE.S     VCHECKREMOUNT.notSame         ; a different name
        ; A1 is behind the name. The next field is vcbDrvNum: 0 = the volume is offline.
        TST.W     (A1)
        BEQ.S     VCHECKREMOUNT.sameName        ; offline: the same disk, if the files agree
VCHECKREMOUNT.notSame:
        MOVE.L    qLink(A4),D0
        BRA.S     VCHECKREMOUNT.nextVCB
        ; Each open file of the offline volume must be on this disk, with the same length. If not,
        ; the contents of the disk changed while it was away, and the open files are not safe.
VCHECKREMOUNT.sameName:
        BSR.W     Gt1stFCB                      ; A1 and D1 = the first FCB
VCHECKREMOUNT.nextFile:
        CMPA.L    fcbVPtr(A1,D1.W),A4
        BNE.W     VCHECKREMOUNT.fileOK          ; a file of a different volume
        BSR.W     TFSVCBTst                     ; HFS or MFS?
        BEQ.S     VCHECKREMOUNT.hfs
        ; MFS: find the file in its directory block.
        MOVE.W    fcbFlPos(A1,D1.W),D3          ; the directory block of the file
        BSR.W     MFSDirRead                    ; A5 = the block in the cache
        BNE.S     VCHECKREMOUNT.notSame         ; an error of GetBlock
        MOVEQ     #0,D0
        MOVE.L    fcbFlNm(A1,D1.W),D3           ; file number. 0 = the FCB is free
VCHECKREMOUNT.mfsEntry:
        CMP.L     flFlNum(A5,D0.W),D3
        BEQ.S     VCHECKREMOUNT.mfsFile
        BSR.W     GtNxEntry                     ; D0 = the next entry in the block
        BCS.S     VCHECKREMOUNT.mfsEntry
        BRA.S     VCHECKREMOUNT.notSame         ; the file is not there
VCHECKREMOUNT.mfsFile:
        LEA       flStBlk(A5,D0.W),A3           ; the data fork
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        BEQ.S     VCHECKREMOUNT.mfsFork
        LEA       flRStBlk(A5,D0.W),A3          ; the resource fork
VCHECKREMOUNT.mfsFork:
        MOVE.W    (A3)+,D0
        CMP.W     fcbSBlk(A1,D1.W),D0
        BNE.S     VCHECKREMOUNT.notSame         ; the file starts at a different block
        MOVE.L    (A3)+,D0                      ; the length from the directory
        BRA.S     VCHECKREMOUNT.length
        ; HFS: find the file in the catalog of the new disk.
        ; A fault: the code compares only the name, the directory and the length. It does not
        ; compare the file number or the extents, and the VCB test above does not compare
        ; vcbLsMod.
        ; A second Macintosh can replace the file with one of the same name and length. The open FCB
        ; then has the extents of the first file. These blocks can be part of a different file. The
        ; patch of Apple for System 7 also compares the date of the last change
        ; (FileMgrPatches.a:1997-1999).
VCHECKREMOUNT.hfs:
        MOVE.L    fcbFlNm(A1,D1.W),D0
        CMPI.L    #fsUsrCNID,D0
        BCS.S     VCHECKREMOUNT.fileOK          ; a B*-tree or a free FCB: do not compare
        MOVEM.L   D2/A0-A1,-(A6)
        MOVE.L    fcbDirID(A1,D1.W),D0
        LEA       fcbCName(A1,D1.W),A0
        MOVEQ     #0,D2                         ; no hint
        JSR       CMGETCN(PC)                   ; A1 = the record of the file
        MOVEA.L   A1,A3
        MOVEM.L   (A6)+,D2/A0-A1
        BNE.S     VCHECKREMOUNT.notSame         ; not there, or a different error. MOVEM kept the condition codes
        CMPI.B    #cdrFilRec,(A3)
        BNE.S     VCHECKREMOUNT.notSame         ; it is a directory on this disk
        MOVE.L    filLgLen(A3),D0               ; the data fork
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        BEQ.S     VCHECKREMOUNT.length
        MOVE.L    filRLgLen(A3),D0              ; the resource fork
VCHECKREMOUNT.length:
        CMP.L     fcbEOF(A1,D1.W),D0
        BNE.W     VCHECKREMOUNT.notSame         ; a different length
VCHECKREMOUNT.fileOK:
        BSR.W     GtNxtFCB                      ; the next FCB
        BCS.W     VCHECKREMOUNT.nextFile
        ; It is a remount. Copy the new data into the previous VCB, but keep its volume reference
        ; number.
        CLR.B     NewMount
        MOVE.W    vcbVRefNum(A4),D1
        LEA       vcbDInfoSt(A2),A0
        LEA       vcbDInfoSt(A4),A1
        MOVEQ     #MFSVCBLen-vcbDInfoSt,D0      ; MFS: the VCB is shorter
        BSR.W     TFSVCBTst
        BNE.S     VCHECKREMOUNT.copyVCB
        MOVE.W    #vcbLength-vcbDInfoSt,D0
VCHECKREMOUNT.copyVCB:
        _BlockMove
        MOVE.W    D1,vcbVRefNum(A4)
        BSR.W     TFSVCBTst
        BNE.S     VCHECKREMOUNT.dump            ; MFS: no B*-trees
        MOVEA.L   FCBSPtr,A1                    ; the 2 B*-trees get the previous VCB
        MOVE.W    vcbXTRef(A2),D0
        MOVE.L    A4,fcbVPtr(A1,D0.W)
        MOVE.W    vcbCTRef(A2),D0
        MOVE.L    A4,fcbVPtr(A1,D0.W)
VCHECKREMOUNT.dump:
        BSR.W     DumpCaches                    ; write and discard the cache blocks of the new VCB
        ; Discard the new VCB.
        MOVEA.L   A2,A0
        MOVEA.L   A4,A2                         ; A2 = the previous VCB
        LEA       VCBQHdr,A1
        JSR       DEQUEUE(PC)
        _DisposPtr
        MOVEA.L   FSQHead,A0
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)  ; the user gets the previous number
VCHECKREMOUNT.MtVolOK:
        MOVEQ     #0,D0                         ; no error
MtVolDone:
        ; Write the MDB with the bit vcbAtVOK at 0. If the computer stops before the unmount, the
        ; next mount finds this.
        TST.W     D0
        BNE.S     VCHECKREMOUNT.return          ; an error: do not write
        BSR.W     TFSVCBTst
        BNE.S     VCHECKREMOUNT.return          ; MFS does not have this
        BTST      #vcbWrProt,vcbAtrb+1(A2)
        BNE.S     VCHECKREMOUNT.return          ; the disk is locked
        BSR.W     MarkVCBDirty
        BSR.W     FlushMDB
VCHECKREMOUNT.return:
        BRA.W     CmdDone                       ; the common end of all calls
MtChkErr:
        ; Errors. Each step releases more.
        MOVE.W    D0,HFSDSErr                   ; keep the initial error for a debugger
        MOVEQ     #badMDBErr,D0
MtVolErr:
        BSR.W     DsposFCBs
MtVolEr1:
        BSR.W     DsposVBlks
MtVolEr2:
        TST.B     NewMount
        BEQ.S     VCHECKREMOUNT.keepVCB         ; a remount: keep the VCB
        BSR.W     DsposVCB
        ; A number above 0 starts the mount again. GetBlock can give such a number, for
        ; example chNoBuf (1): all cache buffers are in use. The other errors here are negative.
VCHECKREMOUNT.testError:
        TST.W     D0
        BLE.W     CmdDone
        MOVEA.L   FSQHead,A0
        BRA.W     mv_Start
        ; Remount: set the VCB back to offline. This is dead code in this ROM. NewMount becomes 0
        ; only at $009EE4, and there is no error after that.
VCHECKREMOUNT.keepVCB:
        ADDA.W    #vcbDrvNum,A2
        MOVE.W    (A2),D3
        CLR.W     (A2)+                         ; offline
        MOVE.W    D3,(A2)+                      ; vcbDRefNum = the drive
        ADDQ.W    #4,A2                         ; skip vcbFSID and vcbVRefNum
        CLR.L     (A2)+                         ; vcbMAdr
        CLR.L     (A2)+                         ; vcbBufAdr
        BRA.S     VCHECKREMOUNT.testError
MtCheck:
        MOVE.L    JMtCheck,-(SP)                ; the address of VMTCHECK (trap $A0AF), or of a patch
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VMTCHECK                                                                                  $009F9A
;
; The slow test of a volume that had no correct unmount. It compares the name of the root directory
; with the volume name, and the bitmap with the blocks of all files. It counts the files and
; directories, and corrects the VCB. Then the mount continues in VCHECKREMOUNT.
;
; In:    A2.L  the new VCB. Its 2 B*-trees are open
;        A6.L  the stack of the File Manager
; Out:   vcbAtrb+1  bit 0 = the next file ID was wrong, bit 1 = a count was wrong, bit 2 = the
;                   bitmap was wrong
; Uses:  not applicable: the code does not return
;---------------------------------------------------------------------------------------------------
VMTCHECK:
        ; The slow test. Step 1: the name of the root directory must be the same as the volume name
        ; in the MDB.
        MOVEQ     #fsRtDirID,D0
        MOVEQ     #0,D2                         ; no hint
        MOVEA.L   D2,A0                         ; no name: use only the ID
        JSR       CMGETCN(PC)                   ; A0 = the key of the root directory
        BNE.S     MtChkErr
        MOVEQ     #0,D0
        LEA       ckrCName(A0),A1
        MOVE.B    (A1)+,D0                      ; its length
        SWAP      D0
        LEA       vcbVN(A2),A0
        MOVE.B    (A0)+,D0                      ; the length of the volume name
        SWAP      D0
        _CmpString +$600                        ; _CmpString ,MARKS,CASE: capital and small letters differ, accents do not count
        BEQ.S     VMTCHECK.BMScan               ; the same
        SUBQ.L    #1,A1                         ; back to the length bytes
        SUBQ.L    #1,A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        BEQ.S     VMTCHECK.nameVol              ; no volume name: use the name of the directory
        CMPI.W    #vcbMaxNam,D0
        BLE.S     VMTCHECK.nameRoot
        MOVE.B    #vcbMaxNam,(A0)               ; too long: cut it
        ; The volume name is good: give it to the root directory.
VMTCHECK.nameRoot:
        MOVEQ     #fsRtDirID,D0
        MOVEA.L   A0,A1                         ; the new name
        SUBA.L    A0,A0                         ; no name: use only the ID
        MOVEQ     #0,D2
        JSR       CMRENAMECN(PC)
        BNE.W     MtChkErr
        BRA.S     VMTCHECK.BMScan
        ; The volume has no name: take the name of the root directory.
VMTCHECK.nameVol:
        MOVEQ     #0,D0
        MOVE.B    (A1),D0
        BEQ.W     MtChkErr                      ; no name also: damaged
        CMPI.W    #vcbMaxNam,D0
        BLE.S     VMTCHECK.copyName
        MOVEQ     #vcbMaxNam,D0                 ; too long: cut it
VMTCHECK.copyName:
        MOVE.B    D0,(A0)+                      ; the length
        SUBQ.W    #1,D0
        ADDQ.L    #1,A1
VMTCHECK.copyByte:
        MOVE.B    (A1)+,(A0)+
        DBF       D0,VMTCHECK.copyByte
        ; Step 2: the bitmap must show the blocks of the 2 B*-trees as in use.
VMTCHECK.BMScan:
        MOVEA.L   FCBSPtr,A1
        MOVE.W    vcbXTRef(A2),D1
        LEA       fcbExtRec(A1,D1.W),A0
        BSR.W     BMChk
        MOVE.W    vcbCTRef(A2),D1
        LEA       fcbExtRec(A1,D1.W),A0
        BSR.W     BMChk
        ; Step 3: read all records of the catalog from the root directory on. Count the files and
        ;         directories, find the largest file ID, and compare the blocks of each file with
        ;         the bitmap.
        MOVEQ     #fsRtDirID,D0
        SUBA.L    A0,A0
        JSR       CMGETCN(PC)                   ; sets the position of the tree at the root directory
        BNE.W     MtChkErr
        ; D2 = the largest possible number of records: catalog size / size of a directory record. If
        ; there are more, the tree has a loop. DivUp gives only 16 bits. Thus the number is too
        ; small for a catalog of $460000 bytes or more: it is the low word of the size, plus 1. If
        ; the catalog has more records than that, the mount stops with badMDBErr. The SCSI drivers
        ; 7.2.2 and 7.3.5 of Apple correct this at the start from a hard disk. Their routine in
        ; JCMSetUp looks for the return address of the CMGETCN call and continues after this DivUp.
        MOVEA.L   FCBSPtr,A1
        MOVE.W    vcbCTRef(A2),D1
        MOVE.L    fcbPLen(A1,D1.W),D0
        MOVEQ     #$46,D1                       ; 70 bytes
        BSR.W     DivUp
        MOVE.L    D0,D2
        MOVEQ     #fsUsrCNID-1,D4               ; D4 = the largest ID
        MOVEQ     #0,D3                         ; D3 = -1 after a repair. No code reads it
        MOVEQ     #0,D5                         ; D5 = number of files
        MOVEQ     #0,D6                         ; D6 = number of directories
        MOVEQ     #0,D7                         ; D7 = directories (high word) and files (low word) in the root
VMTCHECK.CTScan:
        SUBQ.L    #1,D2
        BLT.W     MtChkErr                      ; a loop in the tree
        MOVE.W    vcbCTRef(A2),D0
        MOVEQ     #1,D1                         ; 1 = the next record
        MOVE.L    D2,-(A6)
        JSR       BTGetRecord(PC)               ; A0 = the key, A1 = the record
        MOVE.L    (A6)+,D2
        TST.W     D0
        BNE.S     VMTCHECK.endOfTree            ; the end, or an error
        CMPI.B    #cdrDirRec,(A1)
        BNE.S     VMTCHECK.file
        ADDQ.L    #1,D6
        CMPI.L    #fsRtDirID,ckrParID(A0)
        BNE.S     VMTCHECK.dirID                ; not in the root
        SWAP      D7
        ADDQ.W    #1,D7
        SWAP      D7
VMTCHECK.dirID:
        CMP.L     dirDirID(A1),D4
        BCC.S     VMTCHECK.CTScan
        MOVE.L    dirDirID(A1),D4               ; a new largest ID
        BRA.S     VMTCHECK.CTScan
VMTCHECK.file:
        CMPI.B    #cdrFilRec,(A1)
        BNE.S     VMTCHECK.CTScan               ; a thread record: ignore it
        ADDQ.L    #1,D5
        CMPI.L    #fsRtDirID,ckrParID(A0)
        BNE.S     VMTCHECK.fileID               ; not in the root
        ADDQ.W    #1,D7
VMTCHECK.fileID:
        CMP.L     filFlNum(A1),D4
        BCC.S     VMTCHECK.extents
        MOVE.L    filFlNum(A1),D4               ; a new largest ID
VMTCHECK.extents:
        LEA       filExtRec(A1),A0
        BSR.W     BMChk
        LEA       filRExtRec(A1),A0
        BSR.W     BMChk
        BRA.S     VMTCHECK.CTScan
        ; Step 4: correct the VCB where the counts are different. Bits 0 to 2 of vcbAtrb show which
        ;         data was incorrect.
VMTCHECK.endOfTree:
        CMPI.W    #$20,D0                       ; 32 = no more records
        BNE.W     MtChkErr                      ; a different error: damaged
        CMP.L     vcbNxtCNID(A2),D4
        BCS.S     VMTCHECK.files                ; the next ID is above all others: correct
        ADDQ.L    #1,D4
        MOVE.L    D4,vcbNxtCNID(A2)
        BSET      #0,vcbAtrb+1(A2)              ; repair: the next ID
        MOVEQ     #-1,D3
VMTCHECK.files:
        CMP.L     vcbFilCnt(A2),D5
        BEQ.S     VMTCHECK.dirs
        MOVE.L    D5,vcbFilCnt(A2)
        BSET      #1,vcbAtrb+1(A2)              ; repair: a count
        MOVEQ     #-1,D3
VMTCHECK.dirs:
        CMP.L     vcbDirCnt(A2),D6
        BEQ.S     VMTCHECK.rootFiles
        MOVE.L    D6,vcbDirCnt(A2)
        BSET      #1,vcbAtrb+1(A2)
        MOVEQ     #-1,D3
VMTCHECK.rootFiles:
        CMP.W     vcbNmFls(A2),D7
        BEQ.S     VMTCHECK.rootDirs
        MOVE.W    D7,vcbNmFls(A2)
        BSET      #1,vcbAtrb+1(A2)
        MOVEQ     #-1,D3
VMTCHECK.rootDirs:
        SWAP      D7                            ; the directories in the root
        CMP.W     vcbNmRtDirs(A2),D7
        BEQ.S     VMTCHECK.XTScan
        MOVE.W    D7,vcbNmRtDirs(A2)
        BSET      #1,vcbAtrb+1(A2)
        MOVEQ     #-1,D3
        ; Step 5: compare the bitmap with all records of the extents tree. D5 = the largest possible
        ;         number of records, as in step 3. The DivUp fault is here also, for an extents tree
        ;         of $C0000 bytes or more (12 bytes for each record). The same SCSI drivers correct
        ;         it through JBTSearch.
VMTCHECK.XTScan:
        MOVEA.L   FCBSPtr,A1
        MOVE.W    vcbXTRef(A2),D1
        MOVE.L    fcbPLen(A1,D1.W),D0
        MOVEQ     #$C,D1                        ; 12 bytes of data in a record
        BSR.W     DivUp
        MOVE.L    D0,D5
        MOVE.W    vcbXTRef(A2),D0
        ; Start before the first record: look for file ID 0, which does not occur.
        SUBQ.W    #8,A6                         ; space for a key on the A6 stack
        MOVEA.L   A6,A0
        MOVE.W    #$700,(A0)                    ; 7 bytes, data fork
        CLR.L     xkrFNum(A0)
        CLR.W     xkrFABN(A0)
        MOVEQ     #0,D2                         ; no hint
        JSR       BTSearch(PC)
        ADDQ.W    #8,A6
        MOVEQ     #0,D1                         ; 0 = the record at the position, which is the first one
VMTCHECK.nextExt:
        SUBQ.L    #1,D5
        BLT.W     MtChkErr                      ; a loop in the tree
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTGetRecord(PC)               ; A1 = the record
        BNE.S     VMTCHECK.endOfExt
        MOVEA.L   A1,A0
        BSR.S     BMChk
        MOVEQ     #1,D1                         ; 1 = the next record
        BRA.S     VMTCHECK.nextExt
VMTCHECK.endOfExt:
        CMPI.W    #$20,D0                       ; 32 = no more records
        BNE.W     MtChkErr                      ; a different error: damaged
        JSR       UPDATEFREE(PC)                ; count the free blocks again from the bitmap
        BRA.W     CheckRemount

;---------------------------------------------------------------------------------------------------
; BMChk                                                                                     $00A170
;
; Compares the blocks of an extent record with the volume bitmap, and repairs the bitmap. The call
; goes through a vector in low memory, thus a patch can replace VBMCHK.
;
; Name:  Apple, TFSVOL.a:904
; In:    A0.L  extent record
;        A2.L  VCB
; Out:   as VBMCHK
; Uses:  D0, D3, A0
; Apple: OS/HFS/TFSVOL.a:904-906
;---------------------------------------------------------------------------------------------------
BMChk:
        MOVE.L    JBMChk,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VBMCHK                                                                                    $00A176
;
; Examines the blocks of an extent record in the volume bitmap. BLKCHK marks them as in use if they
; are not. The routine does nothing if it is not possible to write to the volume.
;
; In:    A0.L  extent record
;        A2.L  VCB
;        A6.L  the file system stack
; Out:   D3.L  -1 if BLKCHK found an incorrect bitmap or a disk error. If not, D3 does not change.
;        vcbAtrb  bit 2 of the low byte = 1 in the same case
; Uses:  D0, D3, A0
; Apple: OS/HFS/TFSVOL.a:907-917
;---------------------------------------------------------------------------------------------------
VBMCHK:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        BSR.W     CVFlgs                        ; is it possible to write?
        BNE.S     VBMCHK.done                   ; no: a repair has no effect
        JSR       BLKCHK(PC)
        BEQ.S     VBMCHK.done                   ; the bitmap was correct
        MOVEQ     #-1,D3
        BSET      #2,vcbAtrb+1(A2)              ; repair: the bitmap
VBMCHK.done:
        MOVE.L    (A6)+,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; DsposFCBs                                                                                 $00A190
;
; Releases the FCBs of the extents tree and the catalog tree of a volume. An FCB is free when its
; file number is 0.
;
; In:    A2.L  VCB
; Uses:  none
; Apple: OS/HFS/TFSVOL.a:954-966
;---------------------------------------------------------------------------------------------------
DsposFCBs:
        MOVEM.L   D0-D1/A1,-(SP)
        MOVEA.L   FCBSPtr,A1
        MOVE.W    vcbXTRef(A2),D1
        BEQ.S     DsposFCBs.catalog             ; no FCB
        CLR.L     fcbFlNm(A1,D1.W)
DsposFCBs.catalog:
        MOVE.W    vcbCTRef(A2),D1
        BEQ.S     DsposFCBs.done                ; no FCB
        CLR.L     fcbFlNm(A1,D1.W)
DsposFCBs.done:
        MOVEM.L   (SP)+,D0-D1/A1
        RTS

;---------------------------------------------------------------------------------------------------
; DsposVCB                                                                                  $00A1B2
;
; Removes a VCB from the system: its working directories, its place in the queue and its memory.
;
; In:    A2.L  VCB
; Uses:  A0, A1, D1
; Apple: OS/HFS/TFSVOL.a:968-992
;---------------------------------------------------------------------------------------------------
DsposVCB:
        MOVE.L    D0,-(SP)                      ; keep the error code
        BSR.W     Gt1stWDVMatch                 ; A1 and D1 = the first WDCB of this volume
DsposVCB.nextWD:
        BNE.S     DsposVCB.dequeue              ; no more
        CLR.L     WDVCBPtr(A1,D1.W)             ; the WDCB is free
        CLR.L     WDDirID(A1,D1.W)
        BSR.W     GtNxtWDVMatch                 ; the next WDCB of this volume
        BRA.S     DsposVCB.nextWD
DsposVCB.dequeue:
        MOVEA.L   A2,A0
        LEA       VCBQHdr,A1
        JSR       DEQUEUE(PC)
        CMPA.L    DefVCBPtr,A2
        BNE.S     DsposVCB.free
        ; It was the default volume. There is no default volume until a program sets one or mounts
        ; the first volume.
        CLR.L     DefVCBPtr
        CLR.W     DefVRefNum
DsposVCB.free:
        _DisposPtr                              ; release the memory of the VCB
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DsposVBlks                                                                                $00A1E6
;
; Discards all blocks of a volume in the 3 caches: bitmap, volume and B*-trees. It does not write
; them.
;
; In:    A2.L  VCB
; Uses:  none
; Apple: OS/HFS/TFSVOL.a:997-1005
;---------------------------------------------------------------------------------------------------
DsposVBlks:
        MOVE.L    A1,-(SP)
        MOVEA.L   SysBMCPtr,A1
        JSR       TrashVBlks(PC)
        MOVEA.L   SysVolCPtr,A1
        JSR       TrashVBlks(PC)
        MOVEA.L   SysCtlCPtr,A1
        JSR       TrashVBlks(PC)
        MOVEA.L   (SP)+,A1
        RTS

;---------------------------------------------------------------------------------------------------
; FindFCB                                                                                   $00A204
;
; Finds a free FCB and reserves it. The routine does not use the first FCB. In the source of Apple,
; it stays free for the System file.
;
; Out:   D0.W  0 or tmfoErr. The condition codes agree with it
;        D1.W  offset of the FCB in the table. This is also the file reference number
;        A1.L  table of FCBs
; Uses:  D0, D1, A1
; Apple: OS/HFS/TFSVOL.a:1023-1038
;---------------------------------------------------------------------------------------------------
FindFCB:
        BSR.W     Gt1stFCB                      ; A1 and D1 = the first FCB
        BRA.S     FindFCB.next                  ; skip it
FindFCB.check:
        TST.L     fcbFlNm(A1,D1.W)
        BNE.S     FindFCB.next                  ; in use
        MOVEQ     #-1,D0
        MOVE.L    D0,fcbFlNm(A1,D1.W)           ; -1 = reserved
        MOVEQ     #0,D0
        BRA.S     FindFCB.done
FindFCB.next:
        BSR.W     GtNxtFCB
        BCS.S     FindFCB.check                 ; not at the end of the table
        MOVEQ     #tmfoErr,D0                   ; too many files open
FindFCB.done:
        RTS

;---------------------------------------------------------------------------------------------------
; AccessBT                                                                                  $00A224
;
; Opens a B*-tree: sets the fields of its FCB and calls BTOpen.
;
; In:    D0.W  file reference number
;        D1.L  file ID
;        D2.L  clump size
;        A1.L  cache
;        A2.L  VCB
;        A3.L  routine that compares 2 keys
;        A6.L  the file system stack
; Out:   D0.W  result of BTOpen. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1061-1076
;---------------------------------------------------------------------------------------------------
AccessBT:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D3/A0,-(A6)
        MOVEA.L   FCBSPtr,A0
        LEA       0(A0,D0.W),A0
        CLR.W     fcbFlags(A0)
        CLR.W     fcbSBlk(A0)                   ; only MFS uses it
        CLR.L     fcbCrPs(A0)
        MOVE.L    D1,fcbFlNm(A0)
        MOVE.L    A2,fcbVPtr(A0)
        MOVE.L    D2,fcbClmpSize(A0)
        MOVEA.L   A3,A0
        JSR       BTOpen(PC)
        MOVEM.L   (A6)+,D3/A0
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FindDrive                                                                                 $00A258
;
; Finds a drive and its driver in the drive queue, through the vector JFindDrive. A patch can thus
; replace VFINDDRIVE.
;
; In:    D2.W  drive number
; Out:   D0.W  0, nsDrvErr, or extFSErr if the drive belongs to an external file system. The
;              condition codes agree with it
;        D1.W  reference number of the driver, if the drive is there
;        A3.L  element in the drive queue, if the drive is there
; Uses:  D0, D1, A3
; Name:  Apple, FileMgrPatches.a:297 (romFindDrive)
;---------------------------------------------------------------------------------------------------
FindDrive:
        MOVE.L    JFindDrive,-(SP)              ; the address of VFINDDRIVE (trap $A0B2), or of a patch
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VFINDDRIVE                                                                                $00A25E
;
; Finds a drive and its driver in the drive queue.
;
; In:    D2.W  drive number
; Out:   D0.W  0, nsDrvErr, or extFSErr if the drive belongs to an external file system. The
;              condition codes agree with it
;        D1.W  reference number of the driver, if the drive is there
;        A3.L  element in the drive queue, if the drive is there
; Uses:  D0, D1, A3
; Apple: OS/HFS/TFSVOL.a:1102-1120
;---------------------------------------------------------------------------------------------------
VFINDDRIVE:
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        LEA       DrvQHdr,A0
        MOVEQ     #dQDrive,D1                   ; compare this field
        BSR.W     QWordSearch
        BNE.S     VFINDDRIVE.none               ; no such drive
        MOVEA.L   A0,A3
        MOVE.W    dQRefNum(A0),D1
        MOVE.W    dQFSID(A0),D0                 ; 0 = this file system
        BEQ.S     VFINDDRIVE.done
        MOVEQ     #extFSErr,D0
VFINDDRIVE.done:
        MOVEA.L   (SP)+,A0                      ; this does not change the condition codes
        RTS
VFINDDRIVE.none:
        MOVEQ     #nsDrvErr,D0
        BRA.S     VFINDDRIVE.done

;---------------------------------------------------------------------------------------------------
; OFFLINE                                                                                   $00A284
;
; The OffLine trap. It does the same as Eject, but the disk stays in the drive. The VCB stays in
; memory, and the volume comes back when its disk is necessary.
;
; OffLine and Eject set NoEject before FSQueueSync. A second OffLine or Eject can start while the
; first waits in the queue or is not complete. Then it changes NoEject for the first call: an Eject
; becomes an OffLine, or an OffLine becomes an Eject. Eject1 reads NoEject until it sends the eject
; call. The caller of a call waits for its result, thus only code at interrupt level, for example a
; completion routine, can start the second call. The patch of Apple sets NoEject after
; FSQueueSync.
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume
; Out:   D0.W  result code
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1140-1145, and the patch OS/HFS/FileMgrPatches.a:2077-2087
;---------------------------------------------------------------------------------------------------
OFFLINE:
        ST        NoEject                       ; $FF = do not eject
        BRA.W     Eject1

;---------------------------------------------------------------------------------------------------
; DumpCaches                                                                                $00A28C
;
; Writes and discards the cache blocks of a VCB that MountVol releases after a remount. The blocks
; have the address of that VCB. The routine does not close files.
;
; Name:  Apple, TFSVOL.a:1194
; In:    A2.L  VCB
;        A6.L  the file system stack
; Out:   D0.W  0. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1194-1197
;---------------------------------------------------------------------------------------------------
DumpCaches:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D1-D2/A1,-(A6)
        CLR.B     FlushOnly                     ; discard the blocks also
        BRA.S     flVCaches

;---------------------------------------------------------------------------------------------------
; FlushBuffers                                                                              $00A298
;
; Writes the MDB and the 3 caches of a volume to the disk. The nodes of the B*-trees are in a cache.
; If FlushOnly is 0, it also marks an unlocked volume as correct, frees the FCBs of the B*-trees and
; discards the cache blocks. FClose writes or closes each B*-tree. An MFS volume has
; only the last step: it writes the caches, and discards the cache blocks if FlushOnly is 0.
;
; Name:  Apple, TFSVOL.a:1207
; In:    A2.L  VCB
;        A6.L  the file system stack
;        FlushOnly.B  0 = the volume goes offline or away, not 0 = only write
; Out:   D0.W  result code. The condition codes agree with it
; Uses:  D0, A3. A3 changes only if FlushMDB writes the MDB
; Apple: OS/HFS/TFSVOL.a:1207-1264
;---------------------------------------------------------------------------------------------------
FlushBuffers:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D1-D2/A1,-(A6)
        BSR.W     TFSVCBTst
        BNE.S     flVCaches                     ; MFS
        TST.B     FlushOnly
        BNE.S     FlushBuffers.flushMDB         ; only write
        BSR.W     CVFlgs                        ; is it possible to write?
        BNE.S     FlushBuffers.flushMDB         ; no
        BSET      #vcbAtVOK,vcbAtrb(A2)         ; the volume is in good condition on the disk
        BSR.W     MarkVCBDirty                  ; make sure that the MDB goes to the disk
        ; Write the MDB first, because FlushMDB uses the FCBs of the B*-trees.
FlushBuffers.flushMDB:
        JSR       FlushMDB(PC)
        MOVEA.L   FCBSPtr,A1
        MOVE.W    vcbCTRef(A2),D1
        BSR.W     FClose                        ; writes the catalog tree. If FlushOnly is 0, also closes it and frees its FCB
        BNE.S     FlushBuffers.flBufExit
        TST.B     FlushOnly
        BNE.S     FlushBuffers.extents
        CLR.W     vcbCTRef(A2)                  ; no catalog tree
FlushBuffers.extents:
        MOVE.W    vcbXTRef(A2),D1
        BSR.W     FClose                        ; the same for the extents tree
        BNE.S     FlushBuffers.flBufExit
        TST.B     FlushOnly
        BNE.S     flVCaches
        ; A bug: this is the field of the extents tree, thus it must be vcbXTRef. The code clears
        ; vcbCTRef again, and vcbXTRef keeps the number of a free FCB. The source of 1994 has
        ; the same error.
        CLR.W     vcbCTRef(A2)
flVCaches:
        ; Write the 3 caches. The volume cache, which has the MDB, is the last one.
        MOVEQ     #0,D1                         ; no flags
        ST        CacheFlag                     ; write to the disk immediately
        MOVEA.L   SysBMCPtr,A1
        MOVE.W    vcbVRefNum(A2),D0
        JSR       FlushCache(PC)
        MOVEA.L   SysCtlCPtr,A1
        MOVE.W    vcbVRefNum(A2),D0
        JSR       FlushCache(PC)
        MOVEA.L   SysVolCPtr,A1
        MOVE.W    vcbVRefNum(A2),D0
        JSR       FlushCache(PC)
        TST.B     FlushOnly
        BNE.S     FlushBuffers.flBufOK          ; only write
        BSR.W     DsposVBlks                    ; discard the blocks
FlushBuffers.flBufOK:
        MOVEQ     #0,D0                         ; no error, also if a cache routine gave one
FlushBuffers.flBufExit:
        MOVEM.L   (A6)+,D1-D2/A1
        MOVE.L    (A6)+,-(SP)                   ; the return address
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; EJECT                                                                                     $00A32A
;
; The Eject trap. It writes all changed data of the volume to the disk, marks the VCB as offline and
; ejects the disk. The code continues in Eject1.
;
; Some SCSI drivers replace this trap: the drivers 130 and 131 of FWB Hard Disk ToolKit (1.0 to
; 1.3.2), and SCSI Director 2.1.7.
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume or the drive
; Out:   D0.W  result code
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1266-1376. In this ROM an HFS volume frees the FCBs of its B*-trees here
;---------------------------------------------------------------------------------------------------
EJECT:
        CLR.B     NoEject                       ; 0 = eject the disk
Eject1:
        BSR.W     FSQueueSync                   ; wait for the calls before this one
        BSR.W     DtrmV3                        ; A2 = the VCB
        BNE.S     EJECT.noVolume                ; no volume: possibly there is a drive with this number
        BSR.W     CkExtFS                       ; is it for an external file system?
        BNE.S     EJECT.ejectDone               ; yes: D0 = extFSErr, that system continues
        BRA.S     EJECT.ejectMnted
        ; A disk without a volume, for example after a format error: Eject can eject it, OffLine has
        ; no work.
EJECT.noVolume:
        MOVE.W    ioDrvNum(A0),D2
EJECT.ejectDrvNum:
        BSR.W     FindDrive                     ; D1 = reference number of the driver
        BNE.S     EJECT.ejectDone               ; no such drive, or an external file system
        TST.B     NoEject
        BEQ.W     EJECT.ejectIt
EJECT.ejectDone:
        BRA.W     CmdDone                       ; the end of all calls
        ; There is a volume. Is it in a drive?
EJECT.ejectMnted:
        LEA       vcbDrvNum(A2),A1              ; A1 = the address of this field
        MOVE.W    (A1),D2
        BNE.S     EJECT.online                  ; yes
        MOVE.W    vcbDRefNum-vcbDrvNum(A1),D2
        BPL.S     EJECT.ejectDone               ; positive: the disk is out
        TST.B     NoEject
        BNE.S     EJECT.ejectDone               ; OffLine: it is offline
        ; Eject of an offline volume with its disk in the drive: the data is on the disk already.
        ; Eject the disk only.
        NEG.W     D2                            ; D2 = the positive drive number
        NEG.W     vcbDRefNum-vcbDrvNum(A1)      ; positive: the disk is out
        BRA.S     EJECT.ejectDrvNum
        ; The volume is online. Find out if its drive can eject.
EJECT.online:
        BSR.W     FindDrive                     ; A3 = the element in the drive queue
        BNE.S     EJECT.ejectDone               ; no such drive, or an external file system
        TST.B     NoEject
        BNE.S     EJECT.flush                   ; OffLine: do not eject
        CMPI.B    #8,dqDIP(A3)                  ; signed: 8 to 127 = the disk cannot come out
        BLT.S     EJECT.flush                   ; the disk can come out
        ST        NoEject                       ; change the Eject to an OffLine
        CMPI.B    #$40,dqDIP(A3)                ; signed: 64 to 127 = the driver wants the eject call also
        BLT.S     EJECT.flush                   ; less
        MOVE.B    #1,NoEject                    ; offline, with an eject call to the driver
        ; Write all data of the volume. The code ignores the errors of these calls.
EJECT.flush:
        ST        FlushOnly                     ; write the open files, do not close them
        BSR.W     FlushVFiles
        BSR.W     TFSVCBTst
        BNE.S     EJECT.mfs                     ; MFS
        CLR.B     FlushOnly                     ; HFS: mark the volume as correct, and free the FCBs of the B*-trees
        BSR.W     FlushBuffers
        BRA.S     EJECT.ejectMark
EJECT.mfs:
        BSR.W     MFSFlush                      ; MFS: write the map and the MDB
        BSR.W     MDspsMap                      ; release the memory of the map
        BSR.W     DsposVBlks
        ; Mark the VCB as offline. A1 still points to vcbDrvNum.
EJECT.ejectMark:
        CLR.W     (A1)+                         ; vcbDrvNum = 0: offline
        TST.B     NoEject
        BEQ.S     EJECT.setRef                  ; the disk comes out: positive
        NEG.W     D2                            ; the disk stays in the drive: negative
EJECT.setRef:
        MOVE.W    D2,(A1)+                      ; vcbDRefNum = the drive
        TST.B     NoEject
        BEQ.S     EJECT.ejectIt                 ; Eject
        ; Move the VCB to the end of the queue. MountVol sets the first online volume offline when
        ; it needs memory, thus each volume gets its turn.
        MOVEA.L   A2,A0
        LEA       VCBQHdr,A1
        JSR       DEQUEUE(PC)
        JSR       ENQUEUE(PC)
        TST.B     NoEject
        BMI.W     EJECT.ejectDone               ; $FF: OffLine is complete
        ; Send the eject call to the driver, and return. The driver calls the end routine when the
        ; disk is out. If NoEject is 1, D2 is negative here, thus the driver gets a negative drive
        ; number. The source of 1994 does the same.
EJECT.ejectIt:
        LEA       Params,A0
        LEA       ioDrvNum(A0),A1
        MOVE.W    D2,(A1)+
        MOVE.W    D1,(A1)+                      ; ioRefNum: the driver
        MOVE.W    #ejectCode,(A1)               ; csCode
        LEA       CmdDone(PC),A1                ; the end of all calls
        MOVE.L    A1,ioCompletion(A0)
        _Control  +$400
        RTS

;---------------------------------------------------------------------------------------------------
; UnMountVol                                                                                $00A400
;
; The UnmountVol trap. It writes all data of a volume, closes its files and releases its VCB. The
; code continues in FLUSHVOL.
;
; If a file on the volume is open, the result is fBsyErr, and the volume stays. The Shutdown Manager
; uses the trap with the HFS bit. Then the routine closes all files without this test. Inside
; Macintosh tells that the call closes all open files. The ROMs of the SE and the Mac II do this.
;
; Two types of open files have no effect: the 2 B*-trees of the file system, and a file with the
; number 'GRT ' on an HFS volume. This number is for AppleShare (TFSVOL.a:39).
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume
; Out:   D0.W  result code
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1414-1463, with a different order of the tests
; Doc:   SpInside Macintosh, The File Manager, PBUnmountVol
;---------------------------------------------------------------------------------------------------
UnMountVol:
        BSR.W     FSQueueSync                   ; wait for the calls before this one
        CLR.B     FlushOnly                     ; 0 = close also
        BSR.W     DtrmV3                        ; A2 = the VCB
        BNE.W     FlVolExit                     ; no such volume
        MOVEQ     #0,D0
        BTST      #HFSBit,ioTrap(A0)            ; the call of the Shutdown Manager: no test for open files
        BNE.W     FlUnMnt
        ; Look for an open file on this volume.
        MOVEM.L   D1-D2/A1,-(SP)
        MOVEA.L   FCBSPtr,A1
        MOVEQ     #2,D1                         ; the first FCB comes after the length word
UnMountVol.nextFCB:
        MOVE.L    fcbFlNm(A1,D1.W),D2
        BEQ.S     UnMountVol.skip               ; this FCB is free
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BNE.S     UnMountVol.skip               ; a file of a different volume
        CMPI.W    #SigWord,vcbSigWord(A2)       ; an MFS volume?
        BEQ.S     UnMountVol.busy               ; yes: each open file counts
        CMPI.L    #fsUsrCNID,D2
        BCS.S     UnMountVol.skip               ; a file of the file system: ignore it
        CMPI.W    #'BD',vcbSigWord(A2)          ; an HFS volume?
        BNE.S     UnMountVol.busy               ; no: a volume of an external file system
        CMPI.L    #$47525420,D2                 ; 'GRT '
        BEQ.S     UnMountVol.skip               ; the file of AppleShare: ignore it
UnMountVol.busy:
        MOVEQ     #fBsyErr,D0
        BRA.S     UnMountVol.tested
UnMountVol.skip:
        ADD.W     FSFCBLen,D1
        CMP.W     (A1),D1                       ; the length of the table
        BCS.S     UnMountVol.nextFCB
UnMountVol.tested:
        MOVEM.L   (SP)+,D1-D2/A1
        TST.W     D0                            ; 0, or fBsyErr
        BNE.S     FlVolExit                     ; a file is open
        BRA.S     FlUnMnt

;---------------------------------------------------------------------------------------------------
; FlushVFiles                                                                               $00A468
;
; Writes all open files of a volume, and closes them if FlushOnly is 0. The 2 B*-trees of an HFS
; volume come later, because the files need them.
;
; Name:  Apple, TFSVOL.a:1503
; In:    A2.L  VCB
;        A6.L  the file system stack
;        FlushOnly.B  0 = also close
; Out:   D0.W  result code. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1503-1531
;---------------------------------------------------------------------------------------------------
FlushVFiles:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D1-A5,-(A6)
        BSR.W     Gt1stFCB                      ; A1 and D1 = the first FCB
FlushVFiles.ckNxtFCB:
        TST.L     fcbFlNm(A1,D1.W)
        BEQ.S     FlushVFiles.ckNxtF1           ; a free FCB
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BNE.S     FlushVFiles.ckNxtF1           ; a different volume
        BSR.W     TFSVCBTst
        BNE.S     FlushVFiles.flush             ; MFS has no B*-trees
        CMPI.L    #fsUsrCNID,fcbFlNm(A1,D1.W)
        BCS.S     FlushVFiles.ckNxtF1           ; a B*-tree: not here
FlushVFiles.flush:
        BSR.W     FClose                        ; write the file, or close it
        BNE.S     FlushVFiles.fvFilesExit       ; an error: stop
FlushVFiles.ckNxtF1:
        BSR.W     GtNxtFCB
        BCS.S     FlushVFiles.ckNxtFCB          ; more FCBs
        MOVEQ     #0,D0
FlushVFiles.fvFilesExit:
        MOVEM.L   (A6)+,D1-A5
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FLUSHVOL                                                                                  $00A4A6
;
; The FlushVol trap: writes all changed data of a volume to the disk. UnmountVol uses the same code
; with FlushOnly = 0, and then the VCB goes away also.
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume
; Out:   D0.W  result code
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1533-1600. There it also closes the B*-trees of an offline volume
;---------------------------------------------------------------------------------------------------
FLUSHVOL:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        ST        FlushOnly                     ; only write
FlushOrUnMount:
        BSR.S     DtrmV3                        ; A2 = the VCB
        BNE.S     FlVolExit                     ; no such volume
FlUnMnt:
        BSR.S     CkExtFS                       ; is it for an external file system?
        BNE.S     FlVolExit                     ; yes: D0 = extFSErr
        BSR.S     FlushVFiles                   ; the files first
        BNE.S     FlVolExit                     ; an error
        BSR.W     TFSVCBTst
        BEQ.S     FLUSHVOL.hfs                  ; HFS
        BSR.W     MFSFlush                      ; MFS: separate code writes the data, and releases the VCB for an unmount
        BRA.S     FlVolExit
FLUSHVOL.hfs:
        TST.W     vcbDrvNum(A2)
        BEQ.S     FLUSHVOL.FlVolDone            ; offline: _OffLine or _Eject wrote the data
        BSR.W     FlushBuffers                  ; the MDB, the B*-trees and the caches
        BNE.S     FlVolExit
FLUSHVOL.FlVolDone:
        TST.B     FlushOnly
        BNE.S     FLUSHVOL.FlVolOK              ; only write
        BSR.W     DsposVCB                      ; unmount: release the VCB and its WDCBs
FLUSHVOL.FlVolOK:
        MOVEQ     #0,D0                         ; no error
FlVolExit:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; CkExtFS                                                                                   $00A4E2
;
; Examines if a volume is for an external file system. The call goes through a vector in low memory,
; thus a patch can replace VCKEXTFS.
;
; Name:  Apple, TFSVOL.a:1615
; In:    A2.L  VCB
; Out:   as VCKEXTFS
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1615-1617
;---------------------------------------------------------------------------------------------------
CkExtFS:
        MOVE.L    JCkExtFS,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VCKEXTFS                                                                                  $00A4E8
;
; Examines if a volume is for this file system or for an external one, for example a file server.
;
; In:    A2.L  VCB
; Out:   D0.W  0 = this file system, extFSErr = external. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1618-1623
;---------------------------------------------------------------------------------------------------
VCKEXTFS:
        MOVE.W    vcbFSID(A2),D0
        BEQ.S     VCKEXTFS.done                 ; 0: this file system
        MOVEQ     #extFSErr,D0                  ; the end of the call gives it to the external system
VCKEXTFS.done:
        RTS

;---------------------------------------------------------------------------------------------------
; DtrmV3                                                                                    $00A4F2
;
; Finds the volume of a call from the name or the reference number. The call goes through a vector
; in low memory, thus a patch can replace VDTRMV3. The vector is the entry $A0EF of the OS trap
; table, and InitDispatcher fills it. A patch of Apple for this ROM replaces it
; (FileMgrPatches.a:1893).
;
; Name:  Apple, TFSVOL.a:1688
; In:    as VDTRMV3
; Out:   as VDTRMV3
; Uses:  D0, D2, D3, A2-A4, and what PMSPHook changes, but not D4 and A1
; Apple: OS/HFS/TFSVOL.a:1688-1690
;---------------------------------------------------------------------------------------------------
DtrmV3:
        MOVE.L    JDTrmV3,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VDTRMV3                                                                                   $00A4F8
;
; Finds the volume of a call. If there is a name, the routine looks for a volume name at its start.
; If there is no name, the routine uses only ioVRefNum.
;
; In:    A0.L  parameter block: ioNamePtr, ioVRefNum
; Out:   D0.W  0 or an error code. The condition codes agree with it
;        D2.W  length of the name after the volume part. For an empty name, the low word of its
;              address (see DtrmV1)
;        D3.W  length of the volume name, 0 = no volume name
;        A2.L  VCB, also in ReqstVol
;        A3.L  WDCB, or 0
;        A4.L  first character after the volume part
; Uses:  D0, D2, D3, A2-A4, and what PMSPHook changes, but not D4 and A1
; Apple: OS/HFS/TFSVOL.a:1691-1699
;---------------------------------------------------------------------------------------------------
VDTRMV3:
        MOVE.L    ioNamePtr(A0),D2
        MOVEA.L   D2,A4
        BEQ.S     DtrmV1                        ; no name: D2 and A4 are 0
        TST.B     (A4)                          ; the length of the name
        BNE.W     DtrmVol                       ; not empty: look at the name

;---------------------------------------------------------------------------------------------------
; DtrmV1                                                                                    $00A506
;
; Finds the volume of a call from the reference number only. The call goes through a vector in low
; memory, thus a patch can replace VDTRMV1. VDTRMV3 continues here if there is no name.
;
; Name:  Apple, TFSVOL.a:1701
; In:    as VDTRMV1
; Out:   as VDTRMV1
; Uses:  D0, D3, A2, A3, and what PMSPHook changes, but not D2, D4, A1 and A4
; Apple: OS/HFS/TFSVOL.a:1701-1703
;---------------------------------------------------------------------------------------------------
DtrmV1:
        ; A bug in VDTRMV3, which continues here: for an empty name, D2 must be 0 here, but it has
        ; the address of the name. The source of 1994 sets D2 to 0 as a correction.
        MOVE.L    JDtrmV1,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VDTRMV1                                                                                   $00A50C
;
; Finds the volume and the directory that ioVRefNum selects. This number can be a drive, a volume, a
; working directory, or 0 for the default. The routine also makes the "Poor Man's Search Path"
; (PMSP): a list of directories for old programs, which do not know directories. The list has the
; given directory, the startup directory and the System folder. When a call gives fnfErr, the end of
; all calls at $00964C selects the next directory of the list and starts the call again. Then this
; routine gets that directory from the list, not from ioVRefNum.
;
; In:    A0.L  parameter block: ioVRefNum, ioTrap, ioDirID
; Out:   D0.W  0 or nsvErr. The condition codes agree with it
;        D3.L  0 = no volume name
;        A2.L  VCB
;        A3.L  WDCB 2 if the search path is in use. If not, the WDCB of the call, or 0
;        ReqstVol  VCB
; Uses:  D0, D3, A2, A3, and what PMSPHook changes, but not D2, D4, A1 and A4
; Apple: OS/HFS/TFSVOL.a:1704-1847
;---------------------------------------------------------------------------------------------------
VDTRMV1:
        MOVEQ     #0,D3                         ; no volume name
        SUBA.L    A3,A3                         ; no WDCB
        MOVE.W    ioVRefNum(A0),D0
        BEQ.S     VDTRMV1.dtrmDeflt             ; 0: the default
        BMI.S     VDTRMV1.dtrmVRef              ; negative: a volume or a working directory
        BSR.W     GetVCBDrv                     ; positive: a drive
        BRA.S     VDTRMV1.dtrmGotCk
VDTRMV1.dtrmVRef:
        CMPI.W    #WDRfnMax,D0                  ; $8001 to $F000 are working directories
        BLE.S     VDTRMV1.workDir               ; a working directory
        BSR.W     GetVCBRfn                     ; a volume
        BRA.S     VDTRMV1.dtrmGotCk
VDTRMV1.workDir:
        BSR.W     GetWDCBRfn                    ; A3 = the WDCB
VDTRMV1.dtrmGotCk:
        BEQ.S     VDTRMV1.dtrmGotVol            ; was a volume found?
VDTRMV1.dtrmErrRTS:
        MOVEQ     #nsvErr,D0                    ; for all errors
        RTS
VDTRMV1.dtrmDeflt:
        MOVE.L    DefVCBPtr,D0
        BEQ.S     VDTRMV1.dtrmErrRTS            ; no default volume
        MOVEA.L   D0,A2
        MOVEA.L   WDCBsPtr,A3
        ADDQ.L    #2,A3                         ; the first WDCB has the default directory
VDTRMV1.dtrmGotVol:
        MOVEQ     #0,D0
        MOVE.L    A2,ReqstVol                   ; the Disk Switch and external file systems use this
        ; Is a search path permitted? If not, make an empty list.
        BTST      #noPMSP,HFSFlags
        BNE.S     VDTRMV1.noPath                ; a program has set it off with SetPMSP
        BTST      #skipPMSP,HFSFlags
        BEQ.S     VDTRMV1.dtrmPath              ; permitted
VDTRMV1.noPath:
        MOVE.L    A4,-(SP)
        MOVEA.L   PMSPPtr,A4
        ADDQ.L    #2,A4                         ; after the word with the size
        MOVEQ     #$17,D0                       ; 24 words: 8 entries of 6 bytes
VDTRMV1.clear:
        CLR.W     (A4)+
        DBF       D0,VDTRMV1.clear
        MOVEA.L   (SP)+,A4
VDTRMV1.dtrmExOK:
        MOVEQ     #0,D0
        RTS
        ; A call with a directory ID is from a new program. It must not find a file in a different
        ; directory.
VDTRMV1.dtrmPath:
        BTST      #HFSBit,ioTrap(A0)
        BEQ.S     VDTRMV1.usePath               ; an old call: use the path
        TST.L     ioDirID(A0)
        BNE.S     VDTRMV1.dtrmExOK              ; a directory ID: do not use the path
VDTRMV1.usePath:
        MOVEM.L   D2/D4/A1/A4,-(SP)
        MOVEA.L   PMSPPtr,A4
        MOVE.W    PMSPIndx(A4),D4               ; the entry for this try, 0 = there is no list
        BGT.S     VDTRMV1.dtrmPthUse            ; a new try: use this entry
        ; The first try: make the list. Entry 1 is the given directory, or the root.
        MOVEQ     #2,D4                         ; D4 = the offset of entry 1
        MOVE.W    vcbVRefNum(A2),D2
        MOVE.L    A3,D0                         ; is there a WDCB?
        BEQ.S     VDTRMV1.root                  ; no
        MOVE.L    WDDirID(A3),D0
        BRA.S     VDTRMV1.entry1
VDTRMV1.root:
        MOVEQ     #fsRtDirID,D0
VDTRMV1.entry1:
        BSR.S     AddSPEntry
        BSR.W     TFSVCBTst
        BNE.S     VDTRMV1.dtrmPthEnd            ; MFS has no directories
        ; Entry 2 is the startup directory, if BootDrive is a working directory on the same volume.
        MOVE.W    BootDrive,D0
        BGE.S     VDTRMV1.dtrmPth3              ; a drive number: ignore it
        CMPI.W    #WDRfnMax,D0
        BGT.S     VDTRMV1.dtrmPth3              ; a volume: ignore it
        BSR.W     GetWDCBRfn                    ; this changes A2 and A3
        BNE.S     VDTRMV1.dtrmPth3              ; not correct: ignore it
        CMP.W     vcbVRefNum(A2),D2
        BNE.S     VDTRMV1.dtrmPth3              ; a different volume
        MOVE.L    WDDirID(A3),D0
        BSR.S     AddSPEntry
        ; Entry 3 is the System folder of the volume. The Finder information of the volume starts
        ; with its directory ID.
VDTRMV1.dtrmPth3:
        MOVEA.L   ReqstVol,A2                   ; A2 = the volume of the call again
        MOVE.L    vcbFndrInfo(A2),D0
        BEQ.S     VDTRMV1.dtrmPthEnd            ; no System folder
        BSR.S     AddSPEntry
VDTRMV1.dtrmPthEnd:
        CLR.W     SPVRefNum(A4,D4.W)            ; 0 = the end of the list
        MOVEQ     #2,D4                         ; start with entry 1
        MOVE.W    D4,PMSPIndx(A4)
        MOVE.L    PMSPHook(A4),D0               ; a program can change the list
        BEQ.S     VDTRMV1.dtrmPthUse            ; no such program
        MOVEA.L   D0,A1
        JSR       (A1)                          ; A4 = the list, D4 = the entry, A2 = the VCB, A0 = the call
        ; Put the entry into the second WDCB of the table, which has no other use. The caller uses
        ; it as if the call gave this directory.
VDTRMV1.dtrmPthUse:
        MOVE.W    SPVRefNum(A4,D4.W),D0
        BSR.W     GetVCBRfn
        BNE.S     VDTRMV1.pathDone              ; the list is empty: D0 = nsvErr
        MOVEA.L   WDCBsPtr,A3
        ADDA.W    #WDCBLen+2,A3                 ; A3 = WDCB number 2
        MOVE.L    A2,WDVCBPtr(A3)
        MOVE.L    SPDirID(A4,D4.W),WDDirID(A3)
        CLR.L     WDCatHint(A3)                 ; no hint
        CLR.L     WDProcID(A3)
        MOVEQ     #0,D0
VDTRMV1.pathDone:
        MOVEM.L   (SP)+,D2/D4/A1/A4             ; this does not change the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; AddSPEntry                                                                                $00A60C
;
; Adds a directory to the search path, if it is not in the list already.
;
; In:    D0.L  directory ID, 0 = no directory
;        D2.W  volume reference number
;        D4.L  offset of the next free entry
;        A4.L  the search path (PMSP)
; Out:   D4.L  moved to the next entry, if the routine adds one
; Uses:  D0, D4
; Apple: OS/HFS/TFSVOL.a:1864-1891
;---------------------------------------------------------------------------------------------------
AddSPEntry:
        MOVE.L    D4,-(SP)
        MOVEQ     #2,D4                         ; the first entry
AddSPEntry.check:
        CMP.L     (SP),D4                       ; is this the free entry?
        BCC.S     AddSPEntry.found              ; yes: the directory is new
        CMP.W     SPVRefNum(A4,D4.W),D2
        BNE.S     AddSPEntry.next
        CMP.L     SPDirID(A4,D4.W),D0
        BEQ.S     AddSPEntry.discard            ; the same directory: it is there
AddSPEntry.next:
        ADDQ.W    #SPEntLen,D4
        CMP.W     (A4),D4                       ; the list starts with its size
        BCS.S     AddSPEntry.check
AddSPEntry.discard:
        MOVEQ     #0,D0                         ; 0 = do not add. This is also the result for a full list
AddSPEntry.found:
        MOVE.L    (SP)+,D4                      ; D4 = the free entry again
        TST.L     D0
        BEQ.S     AddSPEntry.done               ; no directory to add
        MOVE.W    D2,SPVRefNum(A4,D4.W)
        MOVE.L    D0,SPDirID(A4,D4.W)
        ADDQ.W    #SPEntLen,D4
AddSPEntry.done:
        RTS
DtrmVol:
        MOVE.L    ioNamePtr(A0),D2              ; VDTRMV3 comes here if the name is not empty

;---------------------------------------------------------------------------------------------------
; DtrmV2                                                                                    $00A63E
;
; Finds the volume of a path name, through the vector JDtrmV2. A patch can thus replace VDTRMV2.
; VDTRMV3 continues here if the name is not empty.
;
; In:    A0.L  parameter block: ioVRefNum
;        D2.L  path name
; Out:   D0.W  0, nsvErr or bdNamErr. The condition codes agree with it
;        D2.W  length of the name after the volume part and its colon
;        D3.W  length of the volume name, 0 = no volume name
;        A2.L  VCB, also in ReqstVol
;        A3.L  WDCB, or 0
;        A4.L  first character after the volume part and its colon
; Uses:  D0, D2, D3, A2-A4, and what PMSPHook changes, but not D4-D6, A0 and A1
; Name:  Apple, FileMgrPatches.a:364
;---------------------------------------------------------------------------------------------------
DtrmV2:
        MOVE.L    JDtrmV2,-(SP)                 ; the address of VDTRMV2 (trap $A0B1), or of a patch
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VDTRMV2                                                                                   $00A644
;
; Finds the volume of a path name. If the name has a volume part, "Volume:directory:file", the
; routine looks for that volume. If not, "file" or ":directory:file", it uses ioVRefNum.
;
; In:    A0.L  parameter block: ioVRefNum
;        D2.L  path name
; Out:   D0.W  0, nsvErr or bdNamErr. The condition codes agree with it
;        D2.W  length of the name after the volume part and its colon
;        D3.W  length of the volume name, 0 = no volume name
;        A2.L  VCB, also in ReqstVol
;        A3.L  WDCB, or 0
;        A4.L  first character after the volume part and its colon
; Uses:  D0, D2, D3, A2-A4, and what PMSPHook changes, but not D4-D6, A0 and A1
; Apple: OS/HFS/TFSVOL.a:1898-1953
;---------------------------------------------------------------------------------------------------
VDTRMV2:
        MOVEM.L   D4-D6/A0-A1,-(SP)
        TST.L     D2
        BEQ.S     VDTRMV2.NoNameErr             ; no name
        MOVEA.L   D2,A4
        MOVEQ     #0,D2
        MOVEA.L   D2,A3                         ; no WDCB
        MOVE.B    (A4)+,D2                      ; D2 = the length
        BEQ.S     VDTRMV2.NoNameErr             ; an empty name
        ; Look for the first colon.
        MOVEQ     #0,D3
VDTRMV2.scan:
        MOVE.B    0(A4,D3.W),D4
        CMPI.B    #$3A,D4                       ; a colon?
        BEQ.S     VDTRMV2.colon
        ADDQ.W    #1,D3
        CMP.W     D3,D2
        BNE.S     VDTRMV2.scan
        BRA.S     VDTRMV2.byNumber              ; no colon: the full name is a file name
        ; A colon is there, and D3 characters are before it. Move A4 and D2 behind it.
VDTRMV2.colon:
        SUB.L     D3,D2
        SUBQ.W    #1,D2
        MOVEA.L   A4,A1                         ; A1 = the possible volume name
        ADDA.L    D3,A4
        ADDQ.L    #1,A4
        TST.W     D3
        BGT.S     VDTRMV2.VolSpcfd              ; not empty: it is a volume name
VDTRMV2.byNumber:
        BSR.W     DtrmV1                        ; no volume name: use ioVRefNum. D3 becomes 0
VDTRMV2.DtrmDone:
        MOVEM.L   (SP)+,D4-D6/A0-A1
        TST.W     D0
        RTS
VDTRMV2.NoNameErr:
        MOVEQ     #bdNamErr,D0
        BRA.S     VDTRMV2.DtrmDone
        ; Compare the name with the names of all volumes.
VDTRMV2.VolSpcfd:
        MOVE.L    VCBQHdr+qHead,D0
VDTRMV2.CkVol:
        BEQ.S     VDTRMV2.notFound              ; no volume with this name
        MOVEA.L   D0,A2
        LEA       vcbVN(A2),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0                            ; the 2 lengths go into one register: the VCB
        MOVE.W    D3,D0                         ; and the path name
        _CmpString                              ; small and capital letters are equal
        BNE.S     VDTRMV2.next
        MOVE.L    A2,ReqstVol
        BRA.S     VDTRMV2.DtrmDone
VDTRMV2.next:
        MOVE.L    qLink(A2),D0
        BNE.S     VDTRMV2.CkVol
VDTRMV2.notFound:
        MOVEQ     #nsvErr,D0
        BRA.S     VDTRMV2.DtrmDone
SetPMSP:
        ; The SetPMSP call. It sets the search path for old programs on or off, and can install a
        ; routine that changes each new search path. In: A0 = the parameter block, with ioPMSPHook
        ; and ioPMSPFlg.
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        MOVE.L    ioPMSPHook(A0),D0
        BMI.S     VDTRMV2.setFlag               ; negative: keep the previous routine
        MOVEA.L   PMSPPtr,A1
        MOVE.L    D0,PMSPHook(A1)               ; 0 = no routine
VDTRMV2.setFlag:
        MOVE.W    ioPMSPFlg(A0),D0
        BCLR      #noPMSP,HFSFlags              ; on
        ; The test is on bit 0 of the word, thus on the second byte. A Pascal Boolean of 1 byte at
        ; this offset is the first byte, and the routine does not read that byte. We know no
        ; interface file for Pascal or C that has this call.
        BTST      #0,D0
        BNE.S     VDTRMV2.SetPMSPOK             ; TRUE: on
        BSET      #noPMSP,HFSFlags              ; FALSE: off
VDTRMV2.SetPMSPOK:
        MOVEQ     #0,D0                         ; no error
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GETVOLINFO                                                                                $00A6DC
;
; The GetVolInfo trap, and HGetVInfo if the HFS bit is set in the trap word. It copies data about a
; volume from the VCB to the parameter block. It also adjusts some numbers, because programs from
; before HFS expect other numbers.
;
; In:    A0.L  parameter block: ioVolIndex: above 0 = volume number in the queue, 0 = use ioVRefNum,
;              below 0 = use the volume name, or ioVRefNum if ioNamePtr has none
; Out:   D0.W  result code
;        ioVRefNum and the fields from ioVCrDate. HGetVInfo also gives the fields
;        from ioVSigWord. For MFS, it does not write ioVBkup, ioVSeqNum, ioVWrCnt and ioVFndrInfo
;        ioNamePtr  the name goes to this address
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2038-2204
;---------------------------------------------------------------------------------------------------
GETVOLINFO:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        MOVE.W    ioVolIndex(A0),D2
        BGT.S     GETVOLINFO.byIndex            ; by its position in the queue
        BEQ.S     GETVOLINFO.byNumber           ; by ioVRefNum
        BSR.W     DtrmV3                        ; by its name
        BRA.S     GETVOLINFO.found
GETVOLINFO.byNumber:
        BSR.W     DtrmV1
GETVOLINFO.found:
        BNE.W     GETVOLINFO.TGVIDone           ; no such volume
        BRA.S     GETVOLINFO.RetVolInfo
        ; Count through the queue to the given volume.
GETVOLINFO.byIndex:
        MOVEQ     #0,D3                         ; no volume name
        CLR.W     ioVRefNum(A0)                 ; the caller gets the number of the volume here
        MOVE.L    VCBQHdr+qHead,D1
GETVOLINFO.nextVCB:
        BEQ.W     NSVErrXit                     ; the end of the queue: nsvErr
        SUBQ.W    #1,D2                         ; D2 = 0: this is the volume
        MOVEA.L   D1,A2
        BEQ.S     GETVOLINFO.RetVolInfo
        MOVE.L    qLink(A2),D1
        BRA.S     GETVOLINFO.nextVCB
        ; Copy 34 bytes from vcbCrDate to vcbFreeBks. They have the same sequence in the parameter
        ; block.
GETVOLINFO.RetVolInfo:
        MOVEQ     #$20,D0                       ; from the last word to the first
GETVOLINFO.copyWord:
        MOVE.W    vcbCrDate(A2,D0.W),ioVCrDate(A0,D0.W)
        SUBQ.W    #2,D0
        BPL.S     GETVOLINFO.copyWord
        ; Bit 6 of the attributes tells if files are open on the volume. Look at all FCBs, but
        ; ignore the B*-trees.
        BSET      #6,ioVAtrb+1(A0)              ; files are open, until we know better
        BSR.W     Gt1stFCB
GETVOLINFO.nextFCB:
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BNE.S     GETVOLINFO.otherFCB           ; a file of a different volume
        BSR.W     TFSVCBTst
        BNE.S     GETVOLINFO.filesOpen          ; MFS: each file counts
        MOVE.L    fcbFlNm(A1,D1.W),D0
        CMPI.L    #fsUsrCNID,D0
        BCC.S     GETVOLINFO.filesOpen          ; a file of the user is open
GETVOLINFO.otherFCB:
        BSR.W     GtNxtFCB
        BCS.S     GETVOLINFO.nextFCB
        BCLR      #6,ioVAtrb+1(A0)              ; no file is open
        ; Bit 5 tells if this is the default volume.
GETVOLINFO.filesOpen:
        BCLR      #5,ioVAtrb+1(A0)
        CMPA.L    DefVCBPtr,A2
        BNE.S     GETVOLINFO.files
        BSET      #5,ioVAtrb+1(A0)
        ; If the caller gives a working directory, ioVNmFls gets the number of items in that
        ; directory, not in the root. To a program that does not know HFS, the directory looks the
        ; same as a disk.
GETVOLINFO.files:
        SUBA.L    A3,A3                         ; no WDCB
        TST.W     ioVolIndex(A0)
        BGT.S     GETVOLINFO.retVRef            ; by index: the root
        TST.W     D3
        BNE.S     GETVOLINFO.retVRef            ; by name: the root
        MOVE.W    ioVRefNum(A0),D1
        BGT.S     GETVOLINFO.retVRef            ; a drive: the root
        BLT.S     GETVOLINFO.negative           ; a volume or a working directory
        MOVEQ     #2,D1                         ; 0: the default directory, which is the first WDCB
        BRA.S     GETVOLINFO.workDir
GETVOLINFO.negative:
        CMPI.W    #WDRfnMax,D1
        BGT.S     GETVOLINFO.retVRef            ; a volume: the root
        SUBI.W    #WDRfnMin,D1                  ; D1 = the offset of the WDCB
GETVOLINFO.workDir:
        MOVEA.L   WDCBsPtr,A3
        ADDA.W    D1,A3                         ; A3 = the WDCB, for an external file system
        BSR.W     ExtOffLinCk                   ; external or offline?
        BNE.S     GETVOLINFO.retVRef            ; yes: do not read the catalog
        MOVEM.L   A0-A1,-(A6)
        MOVEA.L   WDCBsPtr,A1
        MOVE.L    WDDirID(A1,D1.W),D0
        CMPI.L    #fsRtDirID,D0
        BEQ.S     GETVOLINFO.keepCount          ; the root: the number is correct already
        MOVE.L    WDCatHint(A1,D1.W),D2
        SUBA.L    A0,A0                         ; no name: use only the ID
        JSR       CMGETCN(PC)                   ; A1 = its record in the catalog
        BNE.S     GETVOLINFO.keepCount          ; an error: keep the number for the root
        MOVE.W    dirVal(A1),D0                 ; number of items in the directory
        MOVEM.L   (A6)+,A0-A1
        MOVE.W    D0,ioVNmFls(A0)
        BRA.S     GETVOLINFO.retVRef
GETVOLINFO.keepCount:
        MOVEM.L   (A6)+,A0-A1
        ; Give the volume reference number to the caller. But if the caller gave a volume or a
        ; working directory, do not change the number.
GETVOLINFO.retVRef:
        TST.W     D3
        BNE.S     GETVOLINFO.setRef             ; a name: ioVRefNum was not used
        TST.W     ioVRefNum(A0)
        BLT.S     GETVOLINFO.name               ; negative: do not change it
GETVOLINFO.setRef:
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
GETVOLINFO.name:
        BSR.W     XferVName                     ; give the name of the volume
        ; Subtract the blocks of the 2 B*-trees from the volume size. Then size minus free space is
        ; the space that files use.
GETVOLINFO.retAlBks:
        BSR.W     TFSVCBTst
        BNE.S     GETVOLINFO.oldOrNew           ; MFS has no B*-trees
        MOVE.W    vcbXTAlBks(A2),D0
        SUB.W     D0,ioVNmAlBlks(A0)
        MOVE.W    vcbCTAlBks(A2),D0
        SUB.W     D0,ioVNmAlBlks(A0)
GETVOLINFO.oldOrNew:
        BTST      #HFSBit,ioTrap(A0)
        BNE.S     GETVOLINFO.hfsCall            ; HGetVInfo
        ; GetVolInfo gives 31744 blocks at most, the limit AlBlkLim.
        MOVE.W    #AlBlkLim,D0
        CMP.W     ioVNmAlBlks(A0),D0
        BHI.S     GETVOLINFO.oldDone            ; below the limit
        MOVE.W    D0,ioVNmAlBlks(A0)
        CMP.W     ioVFrBlk(A0),D0
        BHI.S     GETVOLINFO.oldDone
        MOVE.W    D0,ioVFrBlk(A0)
GETVOLINFO.oldDone:
        BRA.S     GETVOLINFO.GVIDone
        ; HGetVInfo: more fields. The caller always gets the volume reference number.
GETVOLINFO.hfsCall:
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        MOVE.W    vcbSigWord(A2),ioVSigWord(A0)
        MOVE.W    vcbDrvNum(A2),ioVDrvInfo(A0)
        MOVE.W    vcbDRefNum(A2),ioVDRefNum(A0)
        MOVE.W    vcbFSID(A2),ioVFSID(A0)
        ; For an MFS volume: all files are in the root, and there is 1 directory.
        CLR.L     ioVFilCnt(A0)
        MOVE.W    vcbNmFls(A2),ioVFilCnt+2(A0)
        CLR.L     ioVDirCnt(A0)
        MOVE.W    #1,ioVDirCnt+2(A0)
        BSR.W     TFSVCBTst
        BNE.S     GETVOLINFO.TGVIOK             ; MFS: complete
        MOVE.L    vcbVolBkUp(A2),ioVBkup(A0)
        MOVE.W    vcbVSeqNum(A2),ioVSeqNum(A0)
        MOVE.L    vcbWrCnt(A2),ioVWrCnt(A0)
        MOVE.L    vcbFilCnt(A2),ioVFilCnt(A0)   ; replaces the number for MFS
        MOVE.L    vcbDirCnt(A2),ioVDirCnt(A0)
        MOVE.L    A0,-(SP)
        LEA       ioVFndrInfo(A0),A1
        LEA       vcbFndrInfo(A2),A0
        MOVEQ     #$20,D0                       ; 32 bytes
        _BlockMove
        MOVEA.L   (SP)+,A0
        ; If the volume has an external file system, extFSErr sends the call to that system.
        ; ReqstVol tells it which volume.
GETVOLINFO.GVIDone:
        MOVE.L    A2,ReqstVol
        BSR.W     TFSVCBTst
        BNE.S     GETVOLINFO.TGVIOK             ; MFS: no test for an external system
        BSR.W     CkExtFS
        BNE.S     GETVOLINFO.TGVIDone
GETVOLINFO.TGVIOK:
        MOVEQ     #0,D0                         ; no error
GETVOLINFO.TGVIDone:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SetVolInfo                                                                                $00A884
;
; The SetVolInfo trap. It changes the creation date, the software lock and the name in the VCB. For
; HFS, it also changes the clump size, the backup date, the sequence number and the Finder
; information. The data goes to the disk at the next flush.
;
; In:    A0.L  parameter block: ioVRefNum selects the volume. The description names the new values
;        ioNamePtr  new name, or 0
; Out:   D0.W  result code
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2220-2260
;---------------------------------------------------------------------------------------------------
SetVolInfo:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.W     DtrmV1                        ; A2 = the VCB. The name does not select the volume
        BNE.S     SetVolInfo.SVIDone            ; no such volume
        BSR.W     CVFlgs
        BNE.S     SetVolInfo.SVIDone            ; not possible to write
        BSR.W     ExtOffLinCk                   ; external or offline?
        BNE.S     SetVolInfo.SVIDone            ; yes
SetVolInfo.SetUserFields:
        MOVE.L    ioVCrDate(A0),vcbCrDate(A2)
        ; This date has no effect. MarkVCB below replaces it with the current time.
        MOVE.L    ioVLsMod(A0),vcbLsMod(A2)
        MOVE.W    ioVAtrb(A0),D0
        ANDI.W    #$8000,D0                     ; the caller can only set bit 15, the software lock. CVFlgs gives an error for a locked volume
        MOVE.W    vcbAtrb(A2),D1
        ANDI.W    #$7FFF,D1
        OR.W      D0,D1
        MOVE.W    D1,vcbAtrb(A2)
        BSR.W     TFSVCBTst
        BNE.S     SetVolInfo.name               ; MFS does not have these fields
        MOVE.L    ioVClpSiz(A0),vcbClpSiz(A2)
        MOVE.L    ioVBkup(A0),vcbVolBkUp(A2)
        MOVE.W    ioVSeqNum(A0),vcbVSeqNum(A2)
        MOVE.L    A0,-(SP)
        LEA       ioVFndrInfo(A0),A0
        LEA       vcbFndrInfo(A2),A1
        MOVEQ     #$20,D0                       ; 32 bytes
        _BlockMove
        MOVEA.L   (SP)+,A0
        ; Error in the ROM: only the VCB gets the new name. The root directory in the catalog keeps
        ; its name. _Rename changes the two names. An empty name also goes into the VCB. A patch of
        ; Apple corrects this (FileMgrPatches.a:1113-1208).
SetVolInfo.name:
        MOVE.L    ioVNPtr(A0),D0
        BEQ.S     SetVolInfo.mark               ; keep the name
        MOVEA.L   D0,A1
        BSR.S     SetVolName
SetVolInfo.mark:
        BSR.W     MarkVCB                       ; mark the VCB, and set the current time
        MOVEQ     #0,D0
SetVolInfo.SVIDone:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SetVolName                                                                                $00A8F8
;
; Puts a new name into a VCB. The name stops at a colon, or after 27 characters. A name of more than
; 127 characters becomes empty, because the compare of its length has a sign.
;
; In:    A1.L  new name, a Pascal string
;        A2.L  VCB
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:2262-2281
;---------------------------------------------------------------------------------------------------
SetVolName:
        MOVEM.L   A1-A2,-(SP)
        LEA       vcbVN(A2),A2
        MOVEQ     #1,D0                         ; D0 = the position in the 2 strings. The length byte is at 0
SetVolName.copy:
        CMP.B     (A1),D0
        BGT.S     SetVolName.end                ; the end of the new name
        CMPI.B    #$3A,0(A1,D0.W)               ; a colon?
        BEQ.S     SetVolName.end
        CMPI.B    #vcbMaxNam,D0
        BGT.S     SetVolName.end                ; the limit of 27
        MOVE.B    0(A1,D0.W),0(A2,D0.W)
        ADDQ.W    #1,D0
        BRA.S     SetVolName.copy
SetVolName.end:
        SUBQ.W    #1,D0                         ; D0 = the number of characters
        MOVE.B    D0,(A2)                       ; the length
        MOVEM.L   (SP)+,A1-A2                   ; A2 = the VCB again
        BSR.W     MarkVCB
        RTS

;---------------------------------------------------------------------------------------------------
; CVFlgs                                                                                    $00A92C
;
; Examines the 2 locks of a volume.
;
; In:    A2.L  VCB
; Out:   D0.W  0, vLckdErr (locked by software) or wPrErr (the disk is locked). The condition codes
;              agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:2296-2303
;---------------------------------------------------------------------------------------------------
CVFlgs:
        MOVEQ     #vLckdErr,D0
        TST.W     vcbAtrb(A2)                   ; bit 15: the software lock
        BMI.S     CVFlgs.CVExit
        MOVEQ     #wPrErr,D0
        TST.B     vcbAtrb+1(A2)                 ; bit 7: the lock of the disk
        BMI.S     CVFlgs.CVExit
        MOVEQ     #0,D0
CVFlgs.CVExit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetVol                                                                                    $00A940
;
; The GetVol trap: gives the name and the number of the default volume. The number is DefVRefNum.
; After SetVol it can be a working directory. After HSetVol it is the volume.
;
; In:    A0.L  parameter block
;        D1.W  trap word
; Out:   D0.W  0 or nsvErr
;        ioVRefNum  the number
;        ioNamePtr  the name goes to this address
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2328-2343
;---------------------------------------------------------------------------------------------------
GetVol:
        BTST      #HFSBit,D1
        BNE.W     GetDir                        ; HGetVol
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        MOVE.L    DefVCBPtr,D0
        BEQ.S     NSVErrXit                     ; no default volume
        MOVEA.L   D0,A2
        MOVE.W    DefVRefNum,ioVRefNum(A0)
        BSR.S     XferVName                     ; give the name
GetVol.GetVolDone:
        BRA.W     CmdDone                       ; the end of all calls
NSVErrXit:
        MOVEQ     #nsvErr,D0                    ; GETVOLINFO and GetMFSVolInfo use this exit also
        BRA.S     GetVol.GetVolDone

;---------------------------------------------------------------------------------------------------
; XferVName                                                                                 $00A964
;
; Gives the name of a volume to the caller. If the program gives 0 in ioNamePtr, the routine does
; not write. The SE also does not write to an address above its RAM. This ROM has no such test, thus
; an incorrect address gets the name.
;
; Name:  Apple, TFSVOL.a:2349
; In:    A0.L  parameter block: ioNamePtr = address for the name
;        A2.L  VCB
; Out:   D0.L  0. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:2349-2367
;---------------------------------------------------------------------------------------------------
XferVName:
        MOVEM.L   A1-A2,-(SP)
        LEA       vcbVN(A2),A2
        MOVE.L    ioNamePtr(A0),D0
        BEQ.S     XferVName.done                ; the caller does not want the name
        _StripAddress                           ; remove the flags in the high byte of the address
        MOVEA.L   D0,A1
        MOVEQ     #0,D0
        MOVE.B    (A2),D0                       ; length, and 1 more for the length byte
XferVName.copy:
        MOVE.B    (A2)+,(A1)+
        DBF       D0,XferVName.copy
XferVName.done:
        MOVEM.L   (SP)+,A1-A2
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SETVOL                                                                                    $00A988
;
; The SetVol trap. It sets the default volume and the default directory. If the parameter block
; selects nothing, the default stays the same.
;
; In:    A0.L  parameter block: ioNamePtr or ioVRefNum
;        D1.W  trap word
; Out:   D0.W  result code
;        DefVRefNum, DefVCBPtr and the first WDCB
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2394-2418
;---------------------------------------------------------------------------------------------------
SETVOL:
        BTST      #HFSBit,D1
        BNE.S     SETDIR                        ; HSetVol
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.W     DtrmV3                        ; A2 = the VCB, A3 = the WDCB
        BNE.S     SETVOL.done                   ; no such volume
        ; DefVRefNum is the number that GetVol gives back. Keep a working directory number as the
        ; caller gave it.
        MOVE.W    vcbVRefNum(A2),D0
        TST.W     D3
        BNE.S     SETVOL.setRef                 ; a name: use the number of the volume
        TST.W     ioVRefNum(A0)
        BGT.S     SETVOL.setRef                 ; a drive: use the number of the volume
        MOVE.W    ioVRefNum(A0),D0
        BEQ.S     SETVOL.directory              ; 0: do not change the number
SETVOL.setRef:
        MOVE.W    D0,DefVRefNum
SETVOL.directory:
        MOVEQ     #fsRtDirID,D6                 ; D6 = the directory: the root
        MOVE.L    A3,D7                         ; D7 = the catalog hint: 0 if there is no WDCB
        BEQ.S     SETVOL.setDefault
        MOVE.L    WDDirID(A3),D6
        MOVE.L    WDCatHint(A3),D7
SETVOL.setDefault:
        BSR.W     SetDefWDCB                    ; set DefVCBPtr and the first WDCB
        MOVEQ     #0,D0
SETVOL.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SETDIR                                                                                    $00A9C8
;
; HSetVol: sets the default volume and the default directory from a path name or a directory ID.
;          GetVol gives the volume after this call, not the directory.
;
; In:    A0.L  parameter block: ioNamePtr, ioVRefNum, ioWDDirID
; Out:   D0.W  result code
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2436-2467
;---------------------------------------------------------------------------------------------------
SETDIR:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.W     FndFilName                    ; find the directory: A5 = its catalog record, A2 = the VCB
        BEQ.S     SETDIR.found
        ; An MFS volume has no directories, thus its name only gives bdNamErr with no characters
        ; after the colon. That is permitted here. A fault: on an HFS volume, a name of more than 31
        ; characters directly after `::` also gives bdNamErr with D2 = 0. The root then becomes the
        ; default directory, and the caller gets no error. The same occurs after a directory
        ; if the low byte of its node number is 0.
        CMPI.W    #bdNamErr,D0
        BNE.S     SETDIR.SetDirExit             ; a different error
        TST.B     D2                            ; the length of the name after the volume part
        BNE.S     SETDIR.SetDirExit             ; the name is not correct
        MOVEQ     #fsRtDirID,D6                 ; the root
        BRA.S     SETDIR.SetDefDir
SETDIR.found:
        MOVEQ     #dirNFErr,D0
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     SETDIR.SetDirExit             ; a file, not a directory
        MOVE.L    dirDirID(A5),D6
SETDIR.SetDefDir:
        MOVE.W    vcbVRefNum(A2),DefVRefNum
        MOVEQ     #0,D7                         ; no hint
        BSR.S     SetDefWDCB
        MOVEQ     #0,D0
SETDIR.SetDirExit:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GetDir                                                                                    $00A9FC
;
; HGetVol: gives the default volume and the default directory. They are in the first WDCB.
;
; In:    A0.L  parameter block
; Out:   D0.W  0 or nsvErr
;        ioVRefNum  DefVRefNum, the same number as from GetVol
;        ioWDVRefNum, ioWDDirID  the volume and the directory
;        ioNamePtr  the name of the volume goes to this address
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2483-2495
;---------------------------------------------------------------------------------------------------
GetDir:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.W     Gt1stWDCB                     ; A1 and D1 = the first WDCB
        MOVEQ     #nsvErr,D0
        TST.L     WDVCBPtr(A1,D1.W)
        BEQ.S     GetDir.done                   ; no default
        BSR.W     RetDefInfo                    ; A2 = the VCB
        BSR.W     XferVName                     ; give the name
        ; RetDefInfo wrote the number of the first WDCB into ioVRefNum. Replace it with the number
        ; in DefVRefNum.
        MOVE.W    DefVRefNum,ioVRefNum(A0)
        MOVEQ     #0,D0
GetDir.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; OPENWD                                                                                    $00AA20
;
; Opens a working directory: gives a reference number that stands for a volume and a directory. Old
; programs can use the number as a volume. The root gets no working directory, because the volume
; reference number is sufficient.
;
; In:    A0.L  parameter block: ioNamePtr, ioVRefNum, ioWDDirID, ioWDProcID
; Out:   D0.W  result code
;        ioVRefNum  working directory reference number, or the volume reference number
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2515-2540
;---------------------------------------------------------------------------------------------------
OPENWD:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.W     FndFilName                    ; find the directory: A5 = its catalog record, A2 = the VCB
        BEQ.S     OPENWD.found
        CMPI.W    #bdNamErr,D0
        BNE.S     OPENWD.opnWDExit              ; a different error
        TST.B     D2                            ; the length of the name after the volume part
        BNE.S     OPENWD.opnWDExit              ; the name is not correct
        BRA.S     OPENWD.root                   ; the name of an MFS volume, or the fault of SETDIR: the root
OPENWD.found:
        MOVEQ     #dirNFErr,D0
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     OPENWD.opnWDExit              ; a file, not a directory
        MOVE.L    dirDirID(A5),D6
        CMPI.L    #fsRtDirID,D6
        BEQ.S     OPENWD.root
        MOVEQ     #0,D7                         ; no hint
        BSR.S     PickWDCB
        BRA.S     OPENWD.opnWDExit
OPENWD.root:
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        MOVEQ     #0,D0
OPENWD.opnWDExit:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SetDefWDCB                                                                                $00AA5C
;
; Sets the default volume and the default directory. The first WDCB is for the default. The routine
; selects it and continues in FillWDCB.
;
; Name:  Apple, TFSVOL.a:2542
; In:    A0.L  parameter block
;        A2.L  VCB
;        D6.L  directory ID
;        D7.L  catalog hint
; Out:   D1.W  reference number of the first WDCB
; Uses:  D0, D1, A1
; Apple: OS/HFS/TFSVOL.a:2542-2543
;---------------------------------------------------------------------------------------------------
SetDefWDCB:
        MOVE.L    A2,DefVCBPtr
        MOVEQ     #2,D1                         ; the offset of the first WDCB

;---------------------------------------------------------------------------------------------------
; FillWDCB                                                                                  $00AA62
;
; Sets all fields of a WDCB.
;
; In:    A0.L  parameter block: ioWDProcID
;        A2.L  VCB
;        D1.W  offset of the WDCB in the table
;        D6.L  directory ID
;        D7.L  catalog hint
; Out:   D1.W  working directory reference number
; Uses:  D0, D1, A1
; Apple: OS/HFS/TFSVOL.a:2545-2552
;---------------------------------------------------------------------------------------------------
FillWDCB:
        MOVEA.L   WDCBsPtr,A1
        MOVE.L    A2,WDVCBPtr(A1,D1.W)
        MOVE.L    D6,WDDirID(A1,D1.W)
        MOVE.L    D7,WDCatHint(A1,D1.W)
        MOVE.L    ioWDProcID(A0),D0             ; a number from the caller
        MOVE.L    D0,WDProcID(A1,D1.W)
        ADDI.W    #WDRfnMin,D1                  ; offset to reference number
        RTS

;---------------------------------------------------------------------------------------------------
; PickWDCB                                                                                  $00AA80
;
; Gives a working directory for a volume, a directory and a process. If the same one is open
; already, the caller gets its number again. If not, the routine fills a free WDCB.
;
; Name:  Apple, TFSVOL.a:2558
; In:    A0.L  parameter block: ioWDProcID
;        A2.L  VCB
;        D6.L  directory ID
;        D7.L  catalog hint
; Out:   D0.W  0 or tmwdoErr. The condition codes agree with it
;        D1.W  working directory reference number, also in ioVRefNum
; Uses:  D0-D3, A1
; Apple: OS/HFS/TFSVOL.a:2558-2642. That source compares a process number of MultiFinder
;---------------------------------------------------------------------------------------------------
PickWDCB:
        MOVE.L    ioWDProcID(A0),D3
        MOVEQ     #0,D2                         ; D2 = the offset of the first free WDCB: none
        ; Do not use the first 2 WDCBs. Number 1 is the default directory, number 2 is for the
        ; search path.
        BSR.W     Gt1stWDCB                     ; the first
        BSR.W     GtNxtWDCB                     ; number 2
PickWDCB.next:
        BSR.W     GtNxtWDCB
        BCC.S     PickWDCB.newOne               ; the end of the table
        TST.L     WDVCBPtr(A1,D1.W)
        BNE.S     PickWDCB.compare              ; in use
        TST.W     D2                            ; is this the first free one?
        BNE.S     PickWDCB.next                 ; no
        MOVE.W    D1,D2
        BRA.S     PickWDCB.next
PickWDCB.compare:
        CMPA.L    WDVCBPtr(A1,D1.W),A2
        BNE.S     PickWDCB.next
        CMP.L     WDDirID(A1,D1.W),D6
        BNE.S     PickWDCB.next
        CMP.L     WDProcID(A1,D1.W),D3
        BNE.S     PickWDCB.next
        ADDI.W    #WDRfnMin,D1                  ; the same: use it again
        BRA.S     PickWDCB.return
PickWDCB.newOne:
        MOVE.W    D2,D1
        BEQ.S     PickWDCB.pickNoMore           ; no free WDCB
        BSR.S     FillWDCB
PickWDCB.return:
        MOVE.W    D1,ioVRefNum(A0)
        MOVEQ     #0,D0
        RTS
PickWDCB.pickNoMore:
        MOVEQ     #tmwdoErr,D0                  ; too many working directories open
        RTS

;---------------------------------------------------------------------------------------------------
; CLOSEWD                                                                                   $00AACC
;
; Closes a working directory. A volume reference number gives no error, because OpenWD gives such a
; number for the root.
;
; In:    A0.L  parameter block: ioVRefNum
; Out:   D0.W  0, rfNumErr, or extFSErr
;        D1.L  address of the WDCB, if it is for an external file system
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2662-2687
;---------------------------------------------------------------------------------------------------
CLOSEWD:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        MOVEQ     #0,D1
        MOVE.W    ioVRefNum(A0),D1
        BSR.W     CkWDRefNum                    ; A1 = the table of WDCBs
        BEQ.S     CLOSEWD.close                 ; the number is correct
        CMPI.W    #WDRfnMax,D1
        BHI.S     CLOSEWD.clsWDOK               ; a volume: no error and no work
        BRA.S     CLOSEWD.clsWDExit             ; D0 = rfNumErr
CLOSEWD.close:
        SUBI.W    #WDRfnMin,D1                  ; D1 = the offset of the WDCB
        MOVEA.L   WDVCBPtr(A1,D1.W),A2
        TST.W     vcbFSID(A2)
        BEQ.S     CLOSEWD.release               ; this file system
        ; The external file system closes it. It gets the VCB in ReqstVol and the WDCB in D1.
        MOVE.L    A2,ReqstVol
        ADD.L     A1,D1
        MOVEQ     #extFSErr,D0
        BRA.S     CLOSEWD.clsWDExit
CLOSEWD.release:
        CLR.L     WDVCBPtr(A1,D1.W)             ; 0 = free
CLOSEWD.clsWDOK:
        MOVEQ     #0,D0
CLOSEWD.clsWDExit:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GETWDINFO                                                                                 $00AB06
;
; Gives the volume, the directory and the process of a working directory. GetWDCBInfo does the work.
;
; In:    A0.L  parameter block: ioWDIndex, ioVRefNum, ioWDProcID
; Out:   D0.W  result code
;        D1.L  address of the WDCB, for an external file system. If ioVRefNum is a volume,
;              the address of the table
;        as GetWDCBInfo
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2709-2720
;---------------------------------------------------------------------------------------------------
GETWDINFO:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.S     GetWDCBInfo
        BNE.S     GETWDINFO.GtWDIExit           ; not found
        EXT.L     D1
        ADD.L     A1,D1                         ; D1 = the address of the WDCB
        MOVE.L    A2,ReqstVol
        BSR.W     CkExtFS                       ; is it for an external file system?
        BNE.S     GETWDINFO.GtWDIExit           ; yes: D0 = extFSErr
        MOVEQ     #0,D0
GETWDINFO.GtWDIExit:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GetWDCBInfo                                                                               $00AB22
;
; Finds a working directory by its number or by its position, and copies its data to the parameter
; block. The positions count only the open ones. The caller can select by process and by volume.
;
; Name:  Apple, TFSVOL.a:2725
; In:    A0.L  parameter block:
;              ioWDIndex  above 0 = position, if not = use ioVRefNum
;              ioVRefNum  reference number, or the volume to select, 0 = all volumes
;              ioNamePtr  by position, ioVRefNum not 0: a volume name here selects the volume
;              ioWDProcID  the process to select, 0 = all processes
; Out:   D0.W  0 or nsvErr. The condition codes agree with it
;        D1.W  offset of the WDCB in the table, 0 = a volume and no WDCB
;        A1.L  the table of WDCBs
;        A2.L  VCB
;        ioVRefNum, ioWDProcID, ioWDVRefNum, ioWDDirID, and the name of the volume at ioNamePtr
; Uses:  D0-D4, A1-A4, and what PMSPHook changes
; Apple: OS/HFS/TFSVOL.a:2725-2797
;---------------------------------------------------------------------------------------------------
GetWDCBInfo:
        TST.W     ioWDIndex(A0)
        BGT.S     GetWDCBInfo.IndxWDInfo        ; by position
        MOVEQ     #0,D1                         ; the high word must be 0 for CkWDRefNum
        MOVE.W    ioVRefNum(A0),D1
        BSR.W     CkWDRefNum
        BEQ.S     GetWDCBInfo.getWD_1           ; a correct working directory
        ; Not a working directory. A volume is also good: give its root.
        BSR.W     DtrmV1
        BNE.S     GetWDCBInfo.GetWDIExit        ; not a volume also
        CLR.L     ioWDProcID(A0)
        MOVEQ     #fsRtDirID,D0
        MOVE.L    D0,ioWDDirID(A0)
        MOVE.W    vcbVRefNum(A2),ioWDVRefNum(A0)
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        MOVEQ     #0,D1                         ; no WDCB
        BRA.S     GetWDCBInfo.XferVN
GetWDCBInfo.getWD_1:
        MOVEQ     #nsvErr,D0                    ; select by the reference number
        SUBI.W    #WDRfnMin,D1                  ; D1 = the offset of the WDCB
        TST.L     WDVCBPtr(A1,D1.W)
        BEQ.S     GetWDCBInfo.GetWDIExit        ; does not branch: a free WDCB is an error of CkWDRefNum
        BRA.S     GetWDCBInfo.XferWDInfo
        ; By position. D2 = the VCB to select, or 0. D3 = the process to select, or 0.
GetWDCBInfo.IndxWDInfo:
        MOVEQ     #-$23,D0                      ; not necessary: $00AB7C does it again
        MOVEQ     #0,D2
        TST.W     ioVRefNum(A0)
        BEQ.S     GetWDCBInfo.count             ; all volumes
        BSR.W     DtrmV3                        ; A2 = the VCB
        BNE.S     GetWDCBInfo.GetWDIExit        ; no such volume
        MOVE.L    A2,D2
GetWDCBInfo.count:
        MOVE.W    ioWDIndex(A0),D4
        MOVE.L    ioWDProcID(A0),D3
        MOVEQ     #nsvErr,D0
        ; Do not use the first 2 WDCBs. Programs do not know them.
        BSR.W     Gt1stWDCB
        BSR.W     GtNxtWDCB
GetWDCBInfo.getWDLoop:
        BSR.W     GtNxtWDCB
        BCC.S     GetWDCBInfo.GetWDIExit        ; the end of the table: not found
        TST.L     WDVCBPtr(A1,D1.W)
        BEQ.S     GetWDCBInfo.getWDLoop         ; free: does not count
        TST.L     D3                            ; compare the process?
        BEQ.S     GetWDCBInfo.volume
        CMP.L     WDProcID(A1,D1.W),D3
        BNE.S     GetWDCBInfo.getWDLoop         ; a different process
GetWDCBInfo.volume:
        TST.L     D2                            ; compare the volume?
        BEQ.S     GetWDCBInfo.countDown
        CMP.L     WDVCBPtr(A1,D1.W),D2
        BNE.S     GetWDCBInfo.getWDLoop         ; a different volume
GetWDCBInfo.countDown:
        SUBQ.W    #1,D4
        BGT.S     GetWDCBInfo.getWDLoop         ; not at the position
GetWDCBInfo.XferWDInfo:
        BSR.S     RetWDInfo                     ; copy the data, A2 = the VCB
GetWDCBInfo.XferVN:
        BSR.W     XferVName                     ; D0 = 0: no error
GetWDCBInfo.GetWDIExit:
        TST.W     D0
        RTS
ReadWDCB:
        ; The ReadWDCB call: like GetWDInfo, but it does not wait in the queue, and it does not test
        ; for an external file system. It is for the use of such a file system (TFSVOL.a:85).
        ; CmdDone
        ; calls that system while the File Manager is busy, and a call in the queue does not start
        ; then. The routine puts A6 at the start of the File Manager stack. This is safe there,
        ; because the busy call does not use its stack after CmdDone. It is not safe in an
        ; interrupt routine.
        MOVEM.L   D3-D7/A1-A6,-(SP)             ; FSAsync saves these registers usually, but not A1
        MOVEA.L   HFSStkTop,A6
        BSR.W     GetWDCBInfo
        MOVEM.L   (SP)+,D3-D7/A1-A6
        MOVE.W    D0,ioResult(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; RetWDInfo                                                                                 $00ABCA
;
; Gives the data of one WD (working directory) to the caller of GetWDInfo. It copies the process ID
; of the owner. Then it continues into RetDefInfo, which copies the other fields.
;
; In:    A0  the parameter block
;        A1  the array of WD control blocks (WDCBs)
;        D1.W  offset of the WDCB in the array
; Out:   ioWDProcID, ioWDVRefNum, ioWDDirID and ioVRefNum of the parameter block
;        A2  the VCB of the volume
; Uses:  D0, A2
; Name:  Apple, TFSVOL.a:2812
; Apple: OS/HFS/TFSVOL.a:2812-2813
;---------------------------------------------------------------------------------------------------
RetWDInfo:
        MOVE.L    WDProcID(A1,D1.W),ioWDProcID(A0) ; for GetWDInfo and ReadWDCB, not for GetDir

;---------------------------------------------------------------------------------------------------
; RetDefInfo                                                                                $00ABD0
;
; Gives the volume, the directory ID and the reference number of one WD (working directory) to the
; caller. GetDir enters here, because it does not return a process ID.
;
; In:    A0  the parameter block
;        A1  the array of WD control blocks (WDCBs)
;        D1.W  offset of the WDCB in the array
; Out:   ioWDVRefNum, ioWDDirID and ioVRefNum of the parameter block
;        A2  the VCB of the volume
; Uses:  D0, A2
; Apple: OS/HFS/TFSVOL.a:2814-2822
;---------------------------------------------------------------------------------------------------
RetDefInfo:
        MOVEA.L   WDVCBPtr(A1,D1.W),A2
        MOVE.W    vcbVRefNum(A2),ioWDVRefNum(A0) ; the volume, not the WD
        MOVE.L    WDDirID(A1,D1.W),ioWDDirID(A0)
        MOVE.W    D1,D0                         ; D1 stays the offset for the caller
        ADDI.W    #WDRfnMin,D0                  ; offset to reference number
        MOVE.W    D0,ioVRefNum(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; CkWDRefNum                                                                                $00ABEC
;
; Tells the caller if a number is the reference number of an open WD (working directory). Such a
; number is the offset of a control block (WDCB) in the array, plus WDRfnMin (-32767). Thus the
; routine changes it back to an offset. The offset must be in the array, must be the start of a
; block, and the block must be in use.
;
; In:    D1.L  the reference number. The high word must be 0, because DIVU uses all 32 bits.
; Out:   D0.W  0, or rfNumErr. The condition codes agree with it.
;        A1  the array of WDCBs, also after an error
; Uses:  D0, A1
; Apple: OS/HFS/TFSVOL.a:2843-2866
;---------------------------------------------------------------------------------------------------
CkWDRefNum:
        MOVE.L    D1,-(SP)
        MOVEQ     #rfNumErr,D0                  ; the result for all incorrect numbers
        SUBI.W    #WDRfnMin,D1                  ; reference number to offset
        MOVEA.L   WDCBsPtr,A1
        CMP.W     (A1),D1                       ; the first word is the size of the array
        ; The compare has no sign. Thus each number outside the array goes to the error here, also a
        ; volume number, -1 for example.
        BCC.S     CkWDRefNum.WDRfnCkExit        ; after the end: error
        SUBQ.W    #2,D1                         ; the size word is not part of a block
        DIVU.W    #WDCBLen,D1
        SWAP      D1                            ; the remainder
        TST.W     D1
        BNE.S     CkWDRefNum.WDRfnCkExit        ; not the start of a block: error
        MOVE.L    (SP),D1
        SUBI.W    #WDRfnMin,D1
        TST.L     WDVCBPtr(A1,D1.W)             ; a closed WD has no VCB
        BEQ.S     CkWDRefNum.WDRfnCkExit        ; closed: error
        MOVEQ     #0,D0
CkWDRefNum.WDRfnCkExit:
        MOVE.L    (SP)+,D1
        TST.W     D0
        RTS
SetUpWDCB:
        ; This code is SetUpWDCB, selector 13 of _HFSDispatch. The trap table enters it, not
        ; CkWDRefNum. The caller is an external file system.
        ; In: A0 = a parameter block with ioVRefNum, ioWDDirID and ioWDProcID. Out: ioVRefNum = the
        ; new WD, ioResult and D0.W = the error.
        ; The call does not go through the file queue. Thus this code must save the registers and
        ; set A6, the stack of the file system.
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   HFSStkTop,A6
        BSR.W     DtrmV1                        ; find the volume: A2 = its VCB
        BNE.S     CkWDRefNum.SetWDExit          ; no such volume: error
        MOVE.L    ioWDDirID(A0),D6
        MOVEQ     #0,D7                         ; the position in the catalog is not known
        BSR.W     PickWDCB                      ; find an equal WDCB, or fill a free one
        BNE.S     CkWDRefNum.SetWDExit          ; no free WDCB: error
        MOVE.W    D1,ioVRefNum(A0)              ; PickWDCB wrote this field also
CkWDRefNum.SetWDOK:
        MOVEQ     #0,D0
CkWDRefNum.SetWDExit:
        MOVEM.L   (SP)+,D3-D7/A1-A6
        MOVE.W    D0,ioResult(A0)               ; the end of a queued call does this, but this call has no queue
        RTS
SetupDef:
        ; This code is SetupDef, selector 14 of _HFSDispatch. It makes a directory the default
        ; directory, again for an external file system.
        ; In: A0 = a parameter block with ioVRefNum, ioWDDirID and ioWDProcID. Out: ioResult and
        ; D0.W = the error.
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   HFSStkTop,A6
        BSR.W     DtrmV1                        ; find the volume: A2 = its VCB
        BNE.S     CkWDRefNum.SetWDExit          ; no such volume: error
        MOVE.W    vcbVRefNum(A2),DefVRefNum     ; the new default volume
        MOVE.L    ioWDDirID(A0),D6
        MOVEQ     #0,D7                         ; the position in the catalog is not known
        BSR.W     SetDefWDCB                    ; fill the first WDCB, the default directory
        BRA.S     CkWDRefNum.SetWDOK
MV_GetMFSMap:
        ; _MountVol comes here when the disk is an MFS disk. The code reads the block map of the
        ; volume into memory and does a check of the directory.
        ; In: A2 = the new VCB, with the data of the master directory block. A5 = the cache buffer
        ; with that block.
        ; An MFS volume has no B*-trees. It uses only the first part of the VCB, and the other part
        ; goes back to the Memory Manager.
        MOVEQ     #MFSVCBLen,D0
        MOVEA.L   A2,A0
        _SetPtrSize
        MOVEQ     #3,D2                         ; 12 bits for a block, divided by 4
        MULU.W    vcbNmAlBlks(A2),D2
        ADDQ.L    #1,D2                         ; add 1 for an odd number of blocks
        LSR.L     #1,D2                         ; (blocks * 3 + 1) / 2 bytes
        MOVE.W    D2,vcbMLen(A2)
        MOVEQ     #MpTblStr,D7                  ; the map starts after the volume data
        MOVE.L    D2,D0
        _NewPtrSys
        BNE.W     MtVolEr1                      ; no memory: stop the mount
        MOVE.L    A0,vcbMAdr(A2)
        MOVEQ     #2,D3                         ; the master directory block is block 2 of the volume
        ; Copy the map. It can continue in the blocks that follow.
CkWDRefNum.moveMapIn:
        MOVE.W    0(A5,D7.W),(A0)+
        ADDQ.W    #2,D7                         ; next word of the disk block
        SUBQ.W    #2,D2                         ; number of bytes that remain
        BLE.S     CkWDRefNum.mpTblIn            ; all of the map is here
        CMPI.W    #$200,D7                      ; end of the disk block?
        BCS.S     CkWDRefNum.moveMapIn
        ADDQ.W    #1,D3                         ; next disk block
        BSR.W     MFSVolRead                    ; A5 = its buffer
        BNE.S     MFSMtErr                      ; an error of GetBlock
        MOVEQ     #0,D7                         ; start of the new block
        BRA.S     CkWDRefNum.moveMapIn
        ; The map and the VCB go to the disk together. If the number of free blocks is different,
        ; the disk has damage.
CkWDRefNum.mpTblIn:
        BSR.S     CkMFSMap
        BEQ.S     CkMFSVol                      ; the map is good: do a check of the directory
MFSMDBErr:
        MOVEQ     #badMDBErr,D0                 ; the disk has damage
MFSMtErr:
        BSR.S     MDspsMap                      ; D0 = the error
        BRA.W     MtVolEr1                      ; release the VCB as HFS does

;---------------------------------------------------------------------------------------------------
; MDspsMap                                                                                  $00ACB2
;
; Releases the memory of the block map of an MFS volume. The name in the source of Apple is
; MDspsMap.
;
; In:    A2  the VCB
; Out:   none
; Uses:  none
; Name:  Apple, MFSVOL.a:150
; Apple: OS/HFS/MFSVOL.a:150-155
;---------------------------------------------------------------------------------------------------
MDspsMap:
        MOVEM.L   D0/A0,-(SP)                   ; D0 can hold an error code of the caller
        MOVEA.L   vcbMAdr(A2),A0
        _DisposPtr
        CLR.L     vcbMAdr(A2)
        MOVEM.L   (SP)+,D0/A0
        RTS

;---------------------------------------------------------------------------------------------------
; CkMFSMap                                                                                  $00ACC6
;
; Counts the free blocks in the block map of an MFS volume and compares the number with the VCB. If
; they are different, the map or the VCB has damage.
;
; In:    A2  the VCB
; Out:   Z set  the numbers are equal
; Uses:  D1, D3, D5
; Apple: OS/HFS/MFSVOL.a:160-240
;---------------------------------------------------------------------------------------------------
CkMFSMap:
        MOVEQ     #2,D3                         ; MFS gives the number 2 to the first block
        MOVEQ     #0,D1                         ; number of free blocks
CkMFSMap.nextBlock:
        BSR.W     GtNxBlk                       ; D5 = the map entry of block D3
        BNE.S     CkMFSMap.used                 ; 0 is a free block
        ADDQ.W    #1,D1
CkMFSMap.used:
        CMP.W     vcbNmAlBlks(A2),D3
        ; The numbers start at 2, thus the last block has the number vcbNmAlBlks+1. The compare
        ; after the work includes that block.
        BHI.S     CkMFSMap.done
        ADDQ.W    #1,D3
        BRA.S     CkMFSMap.nextBlock
CkMFSMap.done:
        CMP.W     vcbFreeBks(A2),D1
        RTS
CkMFSVol:
        ; The last part of the mount of an MFS disk. It looks at each file in the directory,
        ; corrects the lengths of the files, and finds the number of files and the highest file
        ; number.
        MOVEQ     #0,D1                         ; number of files
        MOVEQ     #0,D2                         ; highest file number
        MOVEQ     #0,D7                         ; the problems that it finds, one bit for each
        BSR.W     MFSRd1stDB                    ; A5 = first block of the directory
        BNE.S     MFSMtErr                      ; an error of GetBlock
        ; Release an empty directory block from the cache. Then it does not replace a block with
        ; data.
CkMFSMap.conChkLoop:
        TST.B     (A5)                          ; is the first entry in use?
        BNE.S     CkMFSMap.scan
        MOVEA.L   A5,A0
        EXG       D1,D6                         ; D1 is also the argument: keep the number in D6
        MOVEQ     #kRBtrash,D1
        JSR       RelBlock(PC)
        EXG       D1,D6
CkMFSMap.scan:
        MOVEQ     #0,D0
CkMFSMap.nextFile:
        TST.B     flFlags(A5,D0.W)
        BEQ.S     CkMFSMap.blockDone            ; no more files in this block
        ADDQ.W    #1,D1
        CMP.L     flFlNum(A5,D0.W),D2
        BHI.S     CkMFSMap.dataFork
        MOVE.L    flFlNum(A5,D0.W),D2           ; a new highest number
CkMFSMap.dataFork:
        LEA       flStBlk(A5,D0.W),A3
        BSR.S     CkFilLen                      ; compare the lengths with the block map
        BNE.S     MFSMDBErr                     ; a loop in the chain, or an incorrect length on a locked disk
        LEA       flRStBlk(A5,D0.W),A3
        BSR.S     CkFilLen
        BNE.S     MFSMDBErr                     ; the same for the resource fork
        BSR.W     GtNxEntry                     ; D0 = offset of the next entry
        BCS.S     CkMFSMap.nextFile
CkMFSMap.blockDone:
        BSR.W     MFSRdNxtDB
        BEQ.S     CkMFSMap.conChkLoop           ; one more directory block
        CMPI.W    #dirFulErr,D0                 ; the usual end of the directory
        BNE.W     MFSMtErr                      ; an error of GetBlock
        ; Correct the VCB if the directory shows other numbers.
        CMP.L     vcbNxtFNum(A2),D2
        BCS.S     CkMFSMap.fileCount            ; the next file number is free
        ADDQ.L    #1,D2
        MOVE.L    D2,vcbNxtFNum(A2)             ; one more than the highest in use
        ADDQ.B    #1,D7                         ; bit 0: the next file number was incorrect
CkMFSMap.fileCount:
        CMP.W     vcbNmFls(A2),D1
        BEQ.S     CkMFSMap.flags
        MOVE.W    D1,vcbNmFls(A2)
        ADDQ.B    #2,D7                         ; bit 1: the number of files was incorrect
CkMFSMap.flags:
        TST.B     D7
        BEQ.S     CkMFSMap.mounted              ; no problems
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     CkMFSMap.mounted              ; no: keep the corrections in memory only
        BSR.W     MarkVCB                       ; the VCB must go to the disk
CkMFSMap.mounted:
        OR.B      D7,vcbAtrb+1(A2)              ; keep the problem bits in the attributes
        BRA.W     CheckRemount                  ; continue the mount: is this a known volume?

;---------------------------------------------------------------------------------------------------
; CkFilLen                                                                                  $00AD66
;
; Corrects the lengths of one fork of an MFS file. It follows the chain of the fork in the block map
; and counts the blocks. If the physical length in the directory is different, the routine writes
; the correct one. Only then does it also decrease a logical length above that.
;
; In:    A2  the VCB
;        A3  the fork in the directory entry: first block (word), logical length (long), physical
;            length (long)
;        A5  the cache buffer with the directory block
;        D7  problem bits of the mount
; Out:   Z clear  the chain is too long (a loop), or the length is incorrect and the disk has a lock
;        D7  bit 2 set if it changed the entry and the volume has no lock
; Uses:  D7, A3
; Apple: OS/HFS/MFSVOL.a:245-286
;---------------------------------------------------------------------------------------------------
CkFilLen:
        MOVEM.L   D0-D6,-(SP)
        MOVE.W    vcbNmAlBlks(A2),D1            ; a longer chain is a loop
        MOVEQ     #0,D6                         ; length from the map
        MOVE.L    vcbAlBlkSiz(A2),D2
        MOVE.W    (A3),D3
        BEQ.S     CkFilLen.compare              ; no blocks: length 0
CkFilLen.follow:
        BSR.W     GtNxBlk                       ; D5 = the map entry of block D3
        SUBQ.W    #1,D1
        BCS.S     CkFilLen.exit                 ; a loop in the chain: error
        MOVE.W    D5,D3
        BEQ.S     CkFilLen.compare              ; the chain goes into a free block: do not count it
        ADD.L     D2,D6
        CMPI.W    #1,D3                         ; 1 marks the last block
        BNE.S     CkFilLen.follow
CkFilLen.compare:
        MOVE.W    (A3)+,D3                      ; first block
        MOVE.L    (A3)+,D4                      ; logical length
        MOVE.L    (A3)+,D5                      ; physical length
        CMP.L     D5,D6
        BEQ.S     CkFilLen.good                 ; the lengths agree
        ; The length in the directory is incorrect. A3 is after the 3 fields, and the code writes
        ; them from the last to the first.
        MOVE.L    D6,-(A3)
        BNE.S     CkFilLen.logical
        CLR.W     D3                            ; no blocks: no first block
CkFilLen.logical:
        CMP.L     D6,D4
        BLS.S     CkFilLen.write                ; the logical length fits
        MOVE.L    D6,D4
CkFilLen.write:
        MOVE.L    D4,-(A3)
        MOVE.W    D3,-(A3)
        ; The code changes the cache buffer before it looks at the lock. If the disk has a lock, the
        ; code does not mark the buffer, and the mount stops with badMDBErr.
        BSR.W     CVFlgs
        BNE.S     CkFilLen.exit                 ; locked volume: Z is clear
        JSR       MarkA5Block(PC)               ; the cache must write this block
        BSET      #2,D7                         ; bit 2: a file length was incorrect
CkFilLen.good:
        MOVEQ     #0,D1                         ; this sets Z, and D1 comes back at the exit
CkFilLen.exit:
        MOVEM.L   (SP)+,D0-D6                   ; MOVEM keeps the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; MFSFlush                                                                                  $00ADBC
;
; Writes the changed data of an MFS volume to the disk: the volume data, the block map, and the
; cache buffers. If FlushOnly is 0, the caller removes the volume. Then the routine also releases
; the block map and the VCB.
;
; In:    A2  the VCB
;        A6  the stack of the file system
;        FlushOnly  not 0: the volume stays mounted
; Out:   D0.W  the error. The condition codes agree with it.
; Uses:  D0
; Name:  Apple, MFSVOL.a:321
; Apple: OS/HFS/MFSVOL.a:321-409
;---------------------------------------------------------------------------------------------------
MFSFlush:
        ; The return address goes to the A6 stack. An asynchronous disk call can return to the
        ; program, and then the program uses the A7 stack.
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        TST.W     vcbDrvNum(A2)
        BEQ.S     MFSFlush.MFSFlDone            ; the volume has no drive: do not write
        TST.B     vcbFlags(A2)                  ; bit 7: the VCB has changes
        BPL.S     MFSFlush.MFSFlCaches          ; no changes: write only the cache
        BSR.W     CkMFSMap
        BNE.S     MFSFlush.MFSFlCaches          ; an incorrect map must not go to the disk. The code clears the flag also then, at .MFSFlDone
        ; Make the first block: the volume data from the VCB, then the map.
        MOVEQ     #2,D3                         ; the master directory block
        BSR.W     MFSMapRead                    ; A5 = a buffer. No read, because the code fills all of it
        BNE.S     MFSFlush.MFSFlExit
        JSR       MarkA5Block(PC)
        MOVEQ     #vcbDILen/2-1,D0              ; words of volume data
        MOVEA.L   A5,A1
        LEA       vcbDInfoSt(A2),A0
        MOVE.L    Time,vcbLsMod(A2)
MFSFlush.copyInfo:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,MFSFlush.copyInfo
        MOVEA.L   vcbMAdr(A2),A0
        MOVE.W    vcbMLen(A2),D2
        MOVEQ     #MpTblStr,D7                  ; the map starts after the volume data
MFSFlush.mvMpOut:
        MOVE.W    (A0)+,0(A5,D7.W)
        ADDQ.W    #2,D7
        SUBQ.W    #2,D2                         ; number of bytes that remain
        BLE.S     MFSFlush.mpTblOut             ; all of the map is out
        CMPI.W    #$200,D7                      ; end of the disk block?
        BCS.S     MFSFlush.mvMpOut
        ADDQ.W    #1,D3                         ; next disk block
        BSR.W     MFSMapRead                    ; A5 = its buffer
        BNE.S     MFSFlush.MFSFlExit
        JSR       MarkA5Block(PC)
        MOVEQ     #0,D7
        BRA.S     MFSFlush.mvMpOut
MFSFlush.mpTblOut:
        CMPI.W    #$200,D7                      ; clear the end of the last block
        BCC.S     MFSFlush.MFSFlCaches
        CLR.W     0(A5,D7.W)
        ADDQ.W    #2,D7
        BRA.S     MFSFlush.mpTblOut
MFSFlush.MFSFlCaches:
        BSR.W     FlushBuffers                  ; write the cache buffers of this volume
        BNE.S     MFSFlush.MFSFlExit            ; does not branch: for MFS, FlushBuffers always gives 0
MFSFlush.MFSFlDone:
        CLR.B     vcbFlags(A2)                  ; no more changes
        TST.B     FlushOnly
        BNE.S     MFSFlush.MFSFlOK              ; the volume stays mounted
        TST.W     vcbDrvNum(A2)
        BEQ.S     MFSFlush.dropVCB              ; off-line: the map is already released
        BSR.W     MDspsMap                      ; release the map
MFSFlush.dropVCB:
        BSR.W     DsposVCB                      ; remove the VCB from the queue
MFSFlush.MFSFlOK:
        MOVEQ     #0,D0
MFSFlush.MFSFlExit:
        MOVEM.L   (A6)+,D1-A5
        MOVE.L    (A6)+,-(SP)                   ; back to the A7 stack
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMFSVolInfo                                                                             $00AE56
;
; The _GetVolInfo of an MFS volume. This code has no use: no branch and no trap table of this ROM
; goes to it. _GetVolInfo goes to GETVOLINFO, which does the work for HFS and MFS volumes.
;
; In:    A0  the parameter block
;        ioVolIndex  > 0: the number of the volume in the queue. 0: ioVRefNum gives the volume. < 0:
;                    the name gives it, or ioVRefNum if the name has no colon.
; Out:   the fields from ioVCrDate to ioVFrBlk, the name, and D0.W = the error
; Apple: OS/HFS/MFSVOL.a:444-486
;---------------------------------------------------------------------------------------------------
GetMFSVolInfo:
        BSR.W     FSQueue                       ; wait in the file queue
        MOVE.W    ioVolIndex(A0),D2
        BGT.S     GetMFSVolInfo.byIndex
        BEQ.S     GetMFSVolInfo.byNumber
        BSR.W     DtrmV3                        ; < 0: find the volume by its name
        BRA.S     GetMFSVolInfo.found
GetMFSVolInfo.byNumber:
        BSR.W     DtrmV1                        ; 0: find the volume by its number
GetMFSVolInfo.found:
        BNE.S     GetMFSVolInfo.GMVIDone        ; no such volume: error
        BRA.S     GetMFSVolInfo.RetMFSVolInfo
GetMFSVolInfo.byIndex:
        MOVE.L    VCBQHdr+2,D1                  ; first VCB of the queue
GetMFSVolInfo.nextVCB:
        BEQ.W     NSVErrXit                     ; end of the queue: nsvErr
        SUBQ.W    #1,D2                         ; is it this one?
        MOVEA.L   D1,A2                         ; MOVEA keeps the condition codes
        BEQ.S     GetMFSVolInfo.RetMFSVolInfo
        MOVE.L    (A2),D1
        BRA.S     GetMFSVolInfo.nextVCB
        ; Bit 6 of the attributes tells the caller that a file on the volume is open.
GetMFSVolInfo.RetMFSVolInfo:
        BSET      #6,vcbAtrb+1(A2)
        BSR.S     Gt1stFCB                      ; BSR.S Gt1stFCB: first FCB
GetMFSVolInfo.nextFCB:
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BEQ.S     GetMFSVolInfo.copy            ; open file on this volume
        BSR.S     GtNxtFCB                      ; BSR.S GtNxtFCB: next FCB
        BCS.S     GetMFSVolInfo.nextFCB
        BCLR      #6,vcbAtrb+1(A2)              ; no open file
GetMFSVolInfo.copy:
        MOVEQ     #$20,D0                       ; offset of the last word to copy
GetMFSVolInfo.copyWord:
        MOVE.W    vcbCrDate(A2,D0.W),ioVCrDate(A0,D0.W)
        SUBQ.W    #2,D0
        BPL.S     GetMFSVolInfo.copyWord
        BSR.W     XferVName                     ; copy the volume name; D0 = 0
GetMFSVolInfo.GMVIDone:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; Gt1stFCB                                                                                  $00AEAE
;
; Starts a walk through the file control blocks (FCBs). The word before the first FCB is the size of
; the array.
;
; In:    none
; Out:   A1  the array of FCBs
;        D1.W  offset of the first FCB
; Uses:  D1, A1
; Name:  Apple, TFSDIR1.a:200
; Apple: OS/HFS/TFSDIR1.a:200-202
;---------------------------------------------------------------------------------------------------
Gt1stFCB:
        MOVEA.L   FCBSPtr,A1
        MOVEQ     #2,D1                         ; after the size word
        RTS

;---------------------------------------------------------------------------------------------------
; GtNxtFCB                                                                                  $00AEB6
;
; Goes to the next file control block (FCB) of the array.
;
; In:    A1.L  the array of FCBs
;        D1.W  offset of an FCB in the array
; Out:   D1.W  offset of the next FCB
;        CCR   C = 1: there is such an FCB. C = 0: the end of the array
; Uses:  D1
; Name:  Apple, FileMgrPatches.a:317
;---------------------------------------------------------------------------------------------------
GtNxtFCB:
        ADD.W     FSFCBLen,D1                   ; the size of an FCB. In the SE it is the constant fcbEntLen
        CMP.W     (A1),D1                       ; the first word is the size of the array
        RTS

;---------------------------------------------------------------------------------------------------
; Gt1stMatch                                                                                $00AEBE
;
; Finds the first open fork of a file. A file is the same file if its number and its volume are the
; same. The data fork and the resource fork have the same file number, thus the caller must look at
; the fork bit.
;
; In:    D2.L  the file number (for an MFS file or an HFS file)
;        A2  the VCB
; Out:   Z set  found
;        A1  the array of FCBs
;        D1.W  offset of the FCB
; Uses:  D1, A1
; Name:  Apple, TFSDIR1.a:208
; Apple: OS/HFS/TFSDIR1.a:208-216
;---------------------------------------------------------------------------------------------------
Gt1stMatch:
        BSR.S     Gt1stFCB
GNMLoop:
        CMP.L     fcbFlNm(A1,D1.W),D2
        BNE.S     GtNxtMatch                    ; a different file
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BEQ.S     GNMRTS                        ; found: Z is set

;---------------------------------------------------------------------------------------------------
; GtNxtMatch                                                                                $00AECC
;
; Finds the next open fork of the same file. It uses the loop of Gt1stMatch.
;
; In:    D2.L  the file number
;        A1  the array of FCBs
;        A2  the VCB
;        D1.W  offset of the current FCB
; Out:   Z set  found
;        D1.W  offset of the FCB
; Uses:  D1
; Name:  Apple, TFSDIR1.a:213
; Apple: OS/HFS/TFSDIR1.a:213-216
;---------------------------------------------------------------------------------------------------
GtNxtMatch:
        BSR.S     GtNxtFCB
        BCS.S     GNMLoop                       ; one more FCB
        MOVE.W    #0,CCR                        ; the end: clear Z
GNMRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; OpenRF                                                                                    $00AED6
;
; The trap _OpenRF. It opens the resource fork of a file. Only one flag is different from _Open.
;
; In:    A0  the parameter block, as for _Open
;        D1.W  the trap word
; Out:   D0.W  the error
;        ioRefNum  the reference number
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR1.a:253-256
;---------------------------------------------------------------------------------------------------
OpenRF:
        BSR.W     FSQueue                       ; wait in the file queue
        CLR.B     RegRsrc                       ; 0 = the resource fork
        BRA.S     FOpen1

;---------------------------------------------------------------------------------------------------
; FILEOPEN                                                                                  $00AEE0
;
; Opens the data fork of a file. The _Open trap comes here when the name is not the name of a
; driver. The routine jumps through the vector JFileOpen, thus a patch can replace it.
;
; In:    A0  the parameter block
;        D1.W  the trap word
; Out:   D0.W  the error
;        ioRefNum  the reference number
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR1.a:334-336
;---------------------------------------------------------------------------------------------------
FILEOPEN:
        MOVE.L    JFileOpen,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VFILEOPEN                                                                                 $00AEE6
;
; Opens one fork of a file. It finds a free FCB and the directory entry of the file. Then it copies
; the data of the fork from the entry to the FCB. After that, a read or a write does not use the
; directory. The reference number that the program gets is the offset of the FCB in the array.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioPermssn, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error: tmfoErr, fnfErr, permErr, opWrErr, or an error of FndFilName
;        ioRefNum  the reference number, or 0 after an error. After opWrErr it is the number of the
;                  FCB that has the file open.
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR1.a:337-548
;---------------------------------------------------------------------------------------------------
VFILEOPEN:
        BSR.W     FSQueue                       ; wait in the file queue
        ST        RegRsrc                       ; the data fork
FOpen1:
        ; Find a free FCB. _OpenRF enters here.
        BSR.S     Gt1stFCB
VFILEOPEN.findFCB:
        TST.L     fcbFlNm(A1,D1.W)              ; a free FCB has the file number 0
        BEQ.S     VFILEOPEN.ChkVol              ; found
        BSR.S     GtNxtFCB
        BCS.S     VFILEOPEN.findFCB
        MOVEQ     #tmfoErr,D0                   ; all FCBs are in use
VFILEOPEN.OpnErrExit:
        CLR.W     ioRefNum(A0)                  ; no reference number
VFILEOPEN.OpnExit:
        BRA.W     CmdDone                       ; end of the file call
        ; Find the file. D1 becomes the address of the FCB, and FndFilName keeps it.
VFILEOPEN.ChkVol:
        MOVE.W    D1,ioRefNum(A0)               ; the offset is the reference number
        ADD.L     A1,D1
        BSR.W     FndFilName                    ; A2 = VCB, A5 = the catalog record, A4 and D2 = the name, D6 = the directory
        BNE.S     VFILEOPEN.OpnErrExit          ; an error, for example no such file or no such volume
        ; Clear the FCB. The source of Apple gives the reason: an external file system can use an
        ; FCB and not clear it.
        MOVE.L    A0,-(SP)
        MOVEA.L   D1,A0
        MOVEQ     #0,D0
        MOVE.W    FSFCBLen,D0                   ; the size of an FCB in bytes
        LSR.W     #1,D0                         ; in words
        SUBQ.W    #1,D0                         ; for the DBF
VFILEOPEN.clear:
        CLR.W     (A0)+
        DBF       D0,VFILEOPEN.clear
        MOVEA.L   (SP)+,A0
        BSR.W     TFSVCBTst
        BNE.W     MFSOpen                       ; an MFS volume has other directory entries
        ; This is an HFS volume, and A5 is the record in the catalog. Copy the items that the close
        ; and the extension of the file use.
        MOVEQ     #fnfErr,D0
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     VFILEOPEN.OpnErrExit          ; it is a directory: we cannot open it
        MOVEA.L   D1,A3
        MOVE.L    D7,fcbCatPos(A3)              ; position in the catalog. No code in this ROM reads it
        MOVE.L    filUsrWds(A5),D0              ; the file type, 'TEXT' for example
        MOVE.L    D0,fcbFType(A3)
        MOVE.L    D6,fcbDirID(A3)
        ; The file can have its own clump size, the number of bytes that the file system adds to it
        ; at one time. If not, it gets the size of the volume.
        MOVEQ     #0,D0
        MOVE.W    filClpSize(A5),D0             ; in allocation blocks
        BEQ.S     VFILEOPEN.volumeClump         ; 0: use the size of the volume
        MULU.W    vcbAlBlkSiz+2(A2),D0          ; the low word of the block size
        BSET      #fcbOwnClp,fcbMdRByt(A3)      ; no effect: SetupFCB replaces this byte
        BRA.S     VFILEOPEN.setClump
VFILEOPEN.volumeClump:
        MOVE.L    vcbClpSiz(A2),D0
        BCLR      #fcbOwnClp,fcbMdRByt(A3)
VFILEOPEN.setClump:
        MOVE.L    D0,fcbClmpSize(A3)
        ; Copy the first extents of the fork. They tell where the fork is on the disk.
        MOVEM.L   A0-A1,-(SP)
        MOVEQ     #lenxdr,D0
        LEA       filExtRec(A5),A0              ; the data fork
        TST.B     RegRsrc
        BNE.S     VFILEOPEN.copyExtents
        LEA       filRExtRec(A5),A0             ; the resource fork
VFILEOPEN.copyExtents:
        LEA       fcbExtRec(A3),A1
        _BlockMove
        ; First use the name from the program.
        MOVEQ     #0,D0
        MOVE.W    D2,D0                         ; length of the name
        MOVEA.L   A4,A0
        LEA       fcbCName(A3),A1
        MOVE.B    D0,(A1)+                      ; the length byte
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        ; Then get the catalog record again, and copy the name from its key. Small and capital
        ; letters in the FCB are thus as on the disk. In the SE, the FCB keeps the name from the
        ; program.
        MOVE.L    A0,-(A6)
        MOVE.L    D6,D0                         ; the directory
        MOVE.L    D7,D2                         ; the node to look in first
        LEA       fcbCName(A3),A0
        JSR       CMGETCN(PC)
        BEQ.W     VFILEOPEN.getCatRecord        ; found: A0 = the key, A1 = the record
        MOVEA.L   (A6)+,A0                      ; the parameter block. MOVEA does not change the flags
        BMI.W     VFILEOPEN.OpnErrExit          ; an error of the disk
        MOVEQ     #fnfErr,D0                    ; the positive result cmNotFound
        BRA.W     VFILEOPEN.OpnErrExit
VFILEOPEN.getCatRecord:
        MOVEA.L   A1,A5                         ; the cache can have the record at a different address now
        LEA       ckrCName(A0),A0
        LEA       fcbCName(A3),A1
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0                         ; with the length byte
        _BlockMove
        MOVEA.L   (A6)+,A0                      ; the parameter block again
        ; Put the fields of the FCB in registers. After that, HFS and MFS files use the same code.
        CLR.W     D7                            ; HFS has no directory block number
        MOVE.W    filFlags(A5),D3               ; flags in the high byte, type in the low byte
        ANDI.W    #$100,D3                      ; keep only the lock bit
        BEQ.S     VFILEOPEN.unlocked            ; the file has no lock
        BSET      #fcbFlgPBit,D3                ; keep the lock here, because PermssnChk changes bit 8
VFILEOPEN.unlocked:
        LEA       filFlNum(A5),A5
        MOVE.L    (A5)+,D2                      ; file number
        MOVE.W    (A5)+,D4                      ; first block, data fork
        MOVE.L    (A5)+,D5                      ; logical length
        MOVE.L    (A5)+,D6                      ; physical length
        TST.B     RegRsrc
        BNE.S     VFILEOPEN.check               ; the data fork
        BSET      #fcbFlgRBit,D3                ; this FCB is for a resource fork
        MOVE.W    (A5)+,D4                      ; first block, resource fork
        MOVE.L    (A5)+,D5
        MOVE.L    (A5)+,D6
VFILEOPEN.check:
        BSR.S     PermssnChk                    ; can we open it with this permission?
        BEQ.S     SetupFCB                      ; yes
        MOVEQ     #0,D1
        MOVE.W    FSFCBLen,D1                   ; as above: the FCB is free again
        LSR.W     #1,D1
        SUBQ.W    #1,D1
VFILEOPEN.clearAgain:
        CLR.W     (A3)+
        DBF       D1,VFILEOPEN.clearAgain
        BRA.W     VFILEOPEN.OpnExit
SetupFCB:
        MOVE.L    D2,(A3)+                      ; fcbFlNm
        MOVE.W    D3,(A3)+                      ; fcbMdRByt and fcbTypByt
        MOVE.W    D4,(A3)+                      ; fcbSBlk
        MOVE.L    D5,(A3)+                      ; fcbEOF
        MOVE.L    D6,(A3)+                      ; fcbPLen
        CLR.L     (A3)+                         ; fcbCrPs: the position is the start of the file
        MOVE.L    A2,(A3)+                      ; fcbVPtr
        SUBA.L    A4,A4
        MOVE.L    A4,D0                         ; does the program give a buffer? No code reads the result
        NOP                                     ; the assembler makes a NOP of a branch to the next line
        MOVE.L    A4,(A3)+                      ; fcbBfAdr
        MOVE.W    D7,(A3)+                      ; fcbFlPos
        ADDQ.L    #4,A3                         ; fcbClmpSize has its value
        CLR.L     (A3)+                         ; fcbBTCBPtr
        ; Offset 5 of the VCB is the low byte of qType, not vcbFlags. The comment by Apple says that
        ; the bit shows that a file was open here, and asks where it has a use (TFSDIR1.a:527). No
        ; use is known.
        BSET      #7,qType+1(A2)
        ; Look for a different FCB with the same fork.
        MOVE.W    ioRefNum(A0),D4               ; the new FCB
        BSR.W     Gt1stMatch                    ; A1 and D1 = the first FCB of the same file
VFILEOPEN.nextFCB:
        CMP.W     D1,D4
        BEQ.S     VFILEOPEN.other               ; this is the new FCB
        MOVE.B    fcbMdRByt(A1,D1.W),D5
        MOVE.B    D5,D6
        ; A bug, also in the source of 1994. The fork bit of the new FCB is bit 9 of D3, but D3.B
        ; has bits 0 to 7: for HFS it is 0, for MFS it is the file type. The test below sees only
        ; the fork bit of the other FCB. A new FCB for a resource fork does not get the length of
        ; another FCB of that fork.
        EOR.B     D3,D6                         ; D6 = fcbMdRByt of the other FCB, changed by D3.B
        LSR.B     #2,D6                         ; bit 1, the fork bit, goes into C
        BCC.S     VFILEOPEN.sameFork            ; for HFS: the other FCB is a data fork
VFILEOPEN.other:
        BSR.W     GtNxtMatch
        BEQ.S     VFILEOPEN.nextFCB
        BRA.S     VFILEOPEN.done                ; no other FCB
        ; AdjEOF copies the length to all FCBs of the fork, thus one call is sufficient. It also
        ; sets the flag for a changed file. The code puts the initial flags back.
VFILEOPEN.sameFork:
        JSR       AdjEOF(PC)
        MOVE.B    D5,fcbMdRByt(A1,D1.W)
VFILEOPEN.done:
        MOVEQ     #0,D0
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; PermssnChk                                                                                $00B05C
;
; Looks if a program can open a file with the permission that it wants. The routine jumps through
; the vector JPermssnChk, thus a patch can replace it.
;
; In:    as for VPERMSSNCHK
; Out:   as for VPERMSSNCHK
; Uses:  D0, D1, D3, A1
; Apple: OS/HFS/TFSDIR1.a:573-575
;---------------------------------------------------------------------------------------------------
PermssnChk:
        MOVE.L    JPermssnChk,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VPERMSSNCHK                                                                               $00B062
;
; Looks if a program can open a fork with the permission in ioPermssn. Many programs can read a
; fork, but only one can write to it, unless all writers ask for shared access. The lock bit of the
; directory entry and the write bit of the FCB are the same bit (8), and the routine uses this.
;
; In:    A0  the parameter block. ioPermssn: 0 = what is possible, 1 = read, 2 = write, 3 = read and
;            write, 4 = shared
;        A2  the VCB
;        D2.L  file number
;        D3.W  flags for the FCB. Bit 8 is set if the file has a lock.
; Out:   D0.W  0, permErr (the file has a lock) or opWrErr. The condition codes agree with it.
;        D3.W  flags for the FCB. Bit 8 is now the permission to write, bit 12 is shared access.
;        ioRefNum  changed after an error: 0 for permErr, the FCB that prevents the open for opWrErr
; Uses:  D0, D1, D3, A1
; Apple: OS/HFS/TFSDIR1.a:576-626
;---------------------------------------------------------------------------------------------------
VPERMSSNCHK:
        CMPI.B    #fsRdPerm,ioPermssn(A0)
        BEQ.S     VPERMSSNCHK.okToRead          ; read only is always possible
        ; One instruction does 2 operations: it looks at the lock bit, and it gives the permission
        ; to write.
        BSET      #fcbFlgWBit,D3
        BEQ.S     VPERMSSNCHK.noLock            ; the file has no lock
        TST.B     ioPermssn(A0)
        BEQ.S     VPERMSSNCHK.okToRead          ; 0 = what is possible: read only
        CLR.W     ioRefNum(A0)
        MOVEQ     #permErr,D0                   ; the program wants to write, but the file has a lock
        BRA.S     VPERMSSNCHK.pcheckRTS
VPERMSSNCHK.noLock:
        BTST      #2,ioPermssn(A0)              ; permission 4: shared access
        BEQ.S     VPERMSSNCHK.checkOthers
        BSET      #fcbFlgSBit,D3
VPERMSSNCHK.checkOthers:
        BRA.S     VPERMSSNCHK.FCBScan
VPERMSSNCHK.okToRead:
        BCLR      #fcbFlgWBit,D3
        MOVEQ     #0,D0
VPERMSSNCHK.pcheckRTS:
        RTS
        ; The program wants to write. Look at each FCB of this file. If permission 0 finds a fork
        ; that is open for write, it does not change to read only. It gets opWrErr.
VPERMSSNCHK.FCBScan:
        BSR.W     Gt1stMatch
VPERMSSNCHK.nextFCB:
        BNE.S     VPERMSSNCHK.FCBScnOK          ; no more FCBs: good
        MOVE.W    fcbFlags(A1,D1.W),D0
        EOR.W     D3,D0
        ANDI.W    #WrRsMask,D0                  ; compare the fork bit and the write bit
        BNE.S     VPERMSSNCHK.noConflict        ; a different fork, or it is open for read only
        BTST      #fcbFlgSBit,D3
        BEQ.S     VPERMSSNCHK.conflict          ; we do not share: error
        BTST      #fcbShrWrt,fcbMdRByt(A1,D1.W)
        BEQ.S     VPERMSSNCHK.conflict          ; the other program does not share: error
VPERMSSNCHK.noConflict:
        BSR.W     GtNxtMatch
        BRA.S     VPERMSSNCHK.nextFCB
VPERMSSNCHK.conflict:
        MOVE.W    D1,ioRefNum(A0)               ; give the FCB that prevents the open
        MOVEQ     #opWrErr,D0
        BRA.S     VPERMSSNCHK.FCBScnExit
VPERMSSNCHK.FCBScnOK:
        MOVEQ     #0,D0
VPERMSSNCHK.FCBScnExit:
        RTS

;---------------------------------------------------------------------------------------------------
; CreateDir                                                                                 $00B0C6
;
; Selector 6 of _HFSDispatch, _DirCreate. It makes a new directory. Only one flag is different from
; _Create.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID
;        D1.W  the trap word
; Out:   D0.W  the error
;        ioDirID  the ID of the new directory
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR1.a:651-654
;---------------------------------------------------------------------------------------------------
CreateDir:
        BSR.W     FSQueue                       ; wait in the file queue
        BSET      #dirCN,HFSFlags
        BRA.S     CreateCN

;---------------------------------------------------------------------------------------------------
; FILECREATE                                                                                $00B0D2
;
; The trap _Create. It makes a new, empty file. The name must not be in the directory, thus
; FndFilName must give fnfErr. For an HFS volume the catalog manager adds the record.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (the version byte)
;        D1.W  the trap word
; Out:   D0.W  the error: dupFNErr, dirNFErr, wrgVolTypErr, bdNamErr, vLckdErr, wPrErr, or an error
;              of FndFilName, MFSCreate or CMCreateCN
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR1.a:656-711
;---------------------------------------------------------------------------------------------------
FILECREATE:
        BSR.W     FSQueue                       ; wait in the file queue
        BCLR      #dirCN,HFSFlags               ; a file, not a directory
CreateCN:
        ; _DirCreate enters here.
        BSR.W     FndFilName
        BNE.S     FILECREATE.notFound           ; an error: only fnfErr is good
        MOVEQ     #dupFNErr,D0                  ; the directory has this name
        BRA.S     FILECREATE.CrExit
FILECREATE.notFound:
        CMPI.W    #fnfErr,D0
        BNE.S     FILECREATE.CrExit             ; a different error
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     FILECREATE.CrExit             ; it has a lock
        BSR.W     TFSVCBTst
        BEQ.S     FILECREATE.hfs                ; HFS volume
        BTST      #dirCN,HFSFlags
        BEQ.W     MFSCreate                     ; a file on an MFS volume
        MOVEQ     #wrgVolTypErr,D0              ; MFS has no directories
        BRA.S     FILECREATE.CrExit
        ; This is an HFS volume. D1 = the version byte in the high word, and the record type in the
        ; low word.
FILECREATE.hfs:
        MOVE.B    ioFileType(A0),D1
        SWAP      D1
        MOVE.B    #cmFilCN,D1
        BTST      #dirCN,HFSFlags
        BEQ.S     FILECREATE.CrFile
        MOVE.B    #cmDirCN,D1
FILECREATE.CrFile:
        MOVE.L    A0,-(A6)                      ; the A6 stack, because the disk calls can be asynchronous
        BSR.S     PushCName                     ; A0 = the name with a length byte
        MOVE.W    D2,-(A6)
        MOVE.L    D6,D0                         ; the directory that gets the new record
        JSR       CMCreateCN(PC)                ; add the record to the catalog
        MOVE.W    (A6)+,D2
        BSR.S     PopCName                      ; D2 = the length, as before
        MOVEA.L   (A6)+,A0
        TST.W     D0
        BEQ.S     FILECREATE.made               ; no error
        CMPI.W    #cmnotfound,D0
        BNE.S     FILECREATE.CrExit
        MOVEQ     #dirNFErr,D0                  ; there is no such directory
        BRA.S     FILECREATE.CrExit
FILECREATE.made:
        BTST      #dirCN,HFSFlags
        BEQ.S     FILECREATE.noError
        MOVE.L    D1,ioDirID(A0)                ; give the ID of the new directory
FILECREATE.noError:
        MOVEQ     #0,D0
FILECREATE.CrExit:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; PushCName                                                                                 $00B14E
;
; Makes a Pascal string on the A6 stack from a name in the path name of the caller. The catalog
; manager must have the name as a string with a length byte. PopCName removes it.
;
; In:    A4  the characters
;        D2.W  number of characters
;        A6  the stack of the file system
; Out:   A0  the string, or 0 if there are no characters
;        D2.W  number of characters, made even, for PopCName.
;        A6  the new top of the stack: a word with the length. No change if there are no characters
; Uses:  D2, A0, A6
; Apple: OS/HFS/TFSDIR1.a:734-760
;---------------------------------------------------------------------------------------------------
PushCName:
        MOVEM.L   D0/A1,-(SP)
        SUBA.L    A0,A0                         ; result for an empty name
        TST.W     D2
        BEQ.S     PushCName.exit
        MOVEA.W   D2,A0                         ; keep the length in A0
        ADDQ.W    #1,D2                         ; make the length even for the stack
        BCLR      #0,D2
        SUBA.W    D2,A6                         ; space for the characters
        MOVE.W    D2,-(SP)
        MOVE.W    A0,D2
        MOVEA.L   A4,A0
        MOVEA.L   A6,A1
        MOVEQ     #0,D0
        MOVE.W    D2,D0
        _BlockMove
        ; The length is a word, thus the stack stays even. The low byte of that word is directly
        ; before the characters. Thus the string starts at the low byte.
        MOVE.W    D2,-(A6)
        MOVE.W    (SP)+,D2                      ; the even length
        MOVEA.L   A6,A0
        ADDQ.L    #1,A0                         ; from the word to its low byte
PushCName.exit:
        MOVEM.L   (SP)+,D0/A1
        RTS

;---------------------------------------------------------------------------------------------------
; PopCName                                                                                  $00B17E
;
; Removes the name that PushCName put on the A6 stack.
;
; In:    D2.W  the even length from PushCName
;        A6  the stack of the file system: the length word, then the characters
; Out:   D2.W  number of characters
;        A6  after the name
; Uses:  D2, A6
; Name:  Apple, TFSDIR1.a:781
; Apple: OS/HFS/TFSDIR1.a:781-786
;---------------------------------------------------------------------------------------------------
PopCName:
        TST.W     D2
        BEQ.S     PopCName.exit                 ; there was no name
        MOVE.W    (A6)+,-(SP)
        ADDA.W    D2,A6                         ; the characters
        MOVE.W    (SP)+,D2
PopCName.exit:
        RTS
MFSOpen:
        ; The _Open of a file on an MFS volume. A5 is the entry in the MFS directory. The code puts
        ; the fields in the registers that SetupFCB wants.
        MOVEA.L   D1,A3
        MOVE.W    CurDB,D7                      ; the block with the directory entry, for the close
        MOVE.W    flFlags(A5),D3                ; flags in the high byte, type in the low byte
        ANDI.W    #$1FF,D3                      ; keep the lock bit and the type
        BTST      #8,D3
        BEQ.S     PopCName.mfsUnlocked          ; the file has no lock
        BSET      #fcbFlgPBit,D3                ; keep the lock here, because PermssnChk changes bit 8
PopCName.mfsUnlocked:
        MOVE.L    vcbClpSiz(A2),fcbClmpSize(A3) ; MFS files have no clump size
        LEA       flFlNum(A5),A5
        MOVE.L    (A5)+,D2                      ; file number
        MOVE.W    (A5)+,D4                      ; first block, data fork
        MOVE.L    (A5)+,D5                      ; logical length
        MOVE.L    (A5)+,D6                      ; physical length
        TST.B     RegRsrc
        BNE.S     PopCName.mfsCheck             ; the data fork
        BSET      #fcbFlgRBit,D3                ; this FCB is for a resource fork
        MOVE.W    (A5)+,D4                      ; first block, resource fork
        MOVE.L    (A5)+,D5
        MOVE.L    (A5)+,D6
PopCName.mfsCheck:
        BSR.W     PermssnChk                    ; can we open it with this permission?
        ; After an error, the FCB stays free, because its file number is 0. But the clump size stays
        ; in it.
        BNE.S     PopCName.MFSOpnExit           ; no
        BRA.W     SetupFCB
        CLR.W     ioRefNum(A0)                  ; no code goes here
PopCName.MFSOpnExit:
        BRA.W     CmdDone
MFSCreate:
        ; The _Create of a file on an MFS volume. A2 = the VCB, A4 = the name, D2.W = its length.
        TST.W     D2
        BEQ.S     PopCName.MFSCrBdNm            ; an empty name is not correct
        ; A colon divides the names of a path, thus a name on the disk must not have one.
        MOVE.W    D2,D0
PopCName.nextChar:
        SUBQ.W    #1,D0
        BLT.S     PopCName.MFSCrSt              ; no colon: good
        CMPI.B    #':',0(A4,D0.W)
        BNE.S     PopCName.nextChar
PopCName.MFSCrBdNm:
        MOVEQ     #bdNamErr,D0
PopCName.MFSCrExit:
        BRA.W     CmdDone                       ; end of the file call
PopCName.MFSCrSt:
        BSR.S     FndFilSpc                     ; A5 = space for the entry, D5 = its length
        BNE.S     PopCName.MFSCrExit            ; the directory is full, or a disk error
        MOVE.W    D5,D0
        MOVEA.L   A5,A1
PopCName.clearEntry:
        CLR.W     (A1)+                         ; the length is even
        SUBQ.W    #2,D0
        BHI.S     PopCName.clearEntry
        BSET      #7,flFlags(A5)                ; the entry is in use
        MOVE.B    ioFileType(A0),flTyp(A5)
        MOVE.L    vcbNxtFNum(A2),flFlNum(A5)    ; a number that the volume did not use before
        ADDQ.L    #1,vcbNxtFNum(A2)
        LEA       flCrDat(A5),A5
        MOVE.L    Time,(A5)
        MOVE.L    (A5)+,(A5)+                   ; copy the date to the next field, the date of change
        MOVE.B    D2,(A5)+                      ; the name, with its length byte
        BEQ.S     PopCName.counted              ; not possible: the code looked for this at the start
PopCName.copyName:
        MOVE.B    (A4)+,(A5)+
        SUBQ.B    #1,D2
        BHI.S     PopCName.copyName
PopCName.counted:
        BSR.W     MarkVCB                       ; the VCB must go to the disk
        ADDQ.W    #1,vcbNmFls(A2)
        BSR.S     MFSCtlFlush
        MOVEQ     #0,D0
        BRA.S     PopCName.MFSCrExit

;---------------------------------------------------------------------------------------------------
; MFSCtlFlush                                                                               $00B230
;
; Writes the changed directory blocks of an MFS volume to the disk, but only if the cache is almost
; full of them. FlushCache makes that decision. If CacheFlag is not 0, it always writes. If not, it
; writes when not more than a quarter of the buffers are empty, or not in use and without changes.
;
; In:    A2  the VCB
; Out:   D0.W  0, because FlushCache gives no error of the disk
; Uses:  D0, D1, A1
; Name:  Apple, MFSDIR1.a:174
; Apple: OS/HFS/MFSDIR1.a:174-178
;---------------------------------------------------------------------------------------------------
MFSCtlFlush:
        MOVE.W    vcbVRefNum(A2),D0             ; all blocks of this volume
        MOVEA.L   SysCtlCPtr,A1                 ; the cache for directories
        MOVEQ     #0,D1                         ; write the blocks and keep them in the cache
        JMP       FlushCache(PC)

;---------------------------------------------------------------------------------------------------
; FndFilSpc                                                                                 $00B23E
;
; Finds space for a new entry in the directory of an MFS volume. The entries are together at the
; start of each block, and an entry does not continue in the next block. The routine starts at the
; first block and uses the first one that has sufficient space.
;
; In:    A2  the VCB
;        D2.W  length of the name
; Out:   D0.W  0, dirFulErr or a disk error. The condition codes agree with it.
;        A5  the space for the entry. Its cache buffer has the mark for a change.
;        D5.W  length of the entry, even
; Uses:  D0, D3-D6, A3, A5
; Apple: OS/HFS/MFSDIR1.a:211-242
;---------------------------------------------------------------------------------------------------
FndFilSpc:
        MOVEA.L   (SP)+,A3                      ; A7 changes during an asynchronous read
        MOVEQ     #flNTLen+2,D5                 ; for the length byte, and 1 to make it even
        ADD.W     D2,D5
        BCLR      #0,D5
        BSR.W     MFSRd1stDB                    ; first block of the directory
        BRA.S     FndFilSpc.scnNxB1
FndFilSpc.scnNxB:
        BSR.W     MFSRdNxtDB                    ; the next block of the directory
FndFilSpc.scnNxB1:
        BNE.S     FndFilSpc.fndFSExit           ; no more blocks, or a disk error
        MOVEQ     #0,D0
FndFilSpc.nextEntry:
        TST.B     flFlags(A5,D0.W)
        BEQ.S     FndFilSpc.blkOpnng            ; no more entries in this block
        BSR.S     GtNxEntry
        BCS.S     FndFilSpc.nextEntry           ; one more entry is possible in this block
FndFilSpc.blkOpnng:
        MOVE.W    D0,D4                         ; D0 = the end of the last entry
        ADD.W     D5,D4
        CMPI.W    #bufSiz,D4
        ; The entry must end before the end of the block. If it ends at the last byte, the code also
        ; goes to the next block.
        BCC.S     FndFilSpc.scnNxB
        JSR       MarkA5Block(PC)               ; the caller will change the buffer
        LEA       0(A5,D0.W),A5
        CLR.L     vcbDirIndex(A2)               ; GetFileInfo by index must start again
        MOVEQ     #0,D0
FndFilSpc.fndFSExit:
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; GtNxEntry                                                                                 $00B27A
;
; Goes to the next entry in a block of an MFS directory. An entry is 51 bytes plus the name, made
; even.
;
; In:    A5  the block
;        D0.W  offset of the current entry
; Out:   D0.W  offset of the next entry
;        C set  the block has space for one more entry there
; Uses:  D0, D6
; Apple: OS/HFS/MFSDIR1.a:247-253
;---------------------------------------------------------------------------------------------------
GtNxEntry:
        MOVEQ     #0,D6
        MOVE.B    flNam(A5,D0.W),D6             ; length of the name
        ADD.W     D6,D0
        ADDI.W    #flNTLen+2,D0
        BCLR      #0,D0
        CMPI.W    #bufSiz-flNTLen-2,D0          ; the shortest entry must fit
        RTS

;---------------------------------------------------------------------------------------------------
; Gt1stWDCB                                                                                 $00B290
;
; Starts a walk through the WD control blocks (WDCBs). The word before the first WDCB is the size of
; the array. The first WDCB is the default directory.
;
; In:    none
; Out:   A1  the array of WDCBs
;        D1.W  offset of the first WDCB
; Uses:  D1, A1
; Name:  Apple, TFSDIR2.a:92
; Apple: OS/HFS/TFSDIR2.a:92-94
;---------------------------------------------------------------------------------------------------
Gt1stWDCB:
        MOVEA.L   WDCBsPtr,A1
        MOVEQ     #2,D1                         ; after the size word
        RTS

;---------------------------------------------------------------------------------------------------
; GtNxtWDCB                                                                                 $00B298
;
; Goes to the next WDCB.
;
; In:    A1  the array of WDCBs
;        D1.W  offset of the current WDCB
; Out:   D1.W  offset of the next WDCB
;        C set  the offset is in the array. C clear is the end.
; Uses:  D1
; Name:  Apple, TFSDIR2.a:96
; Apple: OS/HFS/TFSDIR2.a:96-98
;---------------------------------------------------------------------------------------------------
GtNxtWDCB:
        ADDI.W    #WDCBLen,D1
        CMP.W     (A1),D1                       ; the first word is the size of the array
        RTS

;---------------------------------------------------------------------------------------------------
; Gt1stWDVMatch                                                                             $00B2A0
;
; Finds the first WDCB of a volume.
;
; In:    A2  the VCB
; Out:   Z set  found
;        A1  the array of WDCBs
;        D1.W  offset of the WDCB
; Uses:  D1, A1
; Name:  Apple, TFSDIR2.a:100
; Apple: OS/HFS/TFSDIR2.a:100-111
;---------------------------------------------------------------------------------------------------
Gt1stWDVMatch:
        BSR.S     Gt1stWDCB
gt1stLoop:
        CMPA.L    WDVCBPtr(A1,D1.W),A2
        BEQ.S     gtNxtRTS                      ; found: Z is set

;---------------------------------------------------------------------------------------------------
; GtNxtWDVMatch                                                                             $00B2A8
;
; Finds the next WDCB of a volume. It uses the loop of Gt1stWDVMatch.
;
; In:    A1  the array of WDCBs
;        A2  the VCB
;        D1.W  offset of the current WDCB
; Out:   Z set  found
;        D1.W  offset of the WDCB
; Uses:  D1
; Name:  Apple, TFSDIR2.a:106
; Apple: OS/HFS/TFSDIR2.a:106-111
;---------------------------------------------------------------------------------------------------
GtNxtWDVMatch:
        BSR.S     GtNxtWDCB
        BCS.S     gt1stLoop                     ; one more WDCB
        MOVE.W    #0,CCR                        ; the end: clear Z
gtNxtRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; CkDirBusy                                                                                 $00B2B2
;
; Looks if a directory is open as a WD (working directory), or is the default directory. _Delete
; must not remove such a directory.
;
; A bug: the routine also examines the second WDCB, which is not a WD. VDTRMV1 puts a directory of
; the search path into it, and it stays there after the call. Thus _Delete can give fBsyErr for an
; empty directory that is not open. This occurs for a call with an ioDirID or a volume name. If
; the PMSP is on, a different call first puts its directory into that WDCB.
;
; In:    A0  the parameter block
;        A2  the VCB
;        A5  the catalog record of the directory
; Out:   D0.W  0, or fBsyErr. The condition codes agree with it.
;        ioRefNum  only after the error: offset of the WDCB
; Uses:  D0, D1
; Apple: OS/HFS/TFSDIR2.a:132-151
;---------------------------------------------------------------------------------------------------
CkDirBusy:
        MOVEM.L   D2/A1,-(SP)
        MOVE.L    dirDirID(A5),D2
        BSR.S     Gt1stWDVMatch
CkDirBusy.next:
        BNE.S     CkDirBusy.notBusy             ; no more WDCBs of this volume
        CMP.L     WDDirID(A1,D1.W),D2
        BEQ.S     CkDirBusy.busy                ; this directory is open
        BSR.S     GtNxtWDVMatch
        BRA.S     CkDirBusy.next
CkDirBusy.notBusy:
        MOVEQ     #0,D0
CkDirBusy.exit:
        MOVEM.L   (SP)+,D2/A1                   ; MOVEM keeps the condition codes
        RTS
CkDirBusy.busy:
        MOVE.W    D1,ioRefNum(A0)
        MOVEQ     #fBsyErr,D0
        BRA.S     CkDirBusy.exit

;---------------------------------------------------------------------------------------------------
; CkFileBusy                                                                                $00B2D8
;
; Looks if a fork of a file is open. _Delete must not remove such a file.
;
; In:    A0  the parameter block
;        A2  the VCB
;        A5  the catalog record (HFS) or the directory entry (MFS) of the file
; Out:   D0.W  0, or fBsyErr
;        D1.W  offset of the FCB, if the file is open
;        D2.L  the file number
;        ioRefNum  only after the error: offset of the FCB
; Uses:  D0-D2
; Apple: OS/HFS/TFSDIR2.a:179-197
;---------------------------------------------------------------------------------------------------
CkFileBusy:
        MOVE.L    A1,-(SP)
        MOVE.L    filFlNum(A5),D2
        BSR.W     TFSVCBTst                     ; HFS or MFS?
        BEQ.S     CkFileBusy.scan
        MOVE.L    flFlNum(A5),D2                ; MFS has the number at a different offset
CkFileBusy.scan:
        BSR.W     Gt1stMatch                    ; find an FCB of this file
        BEQ.S     CkFileBusy.busy               ; found: the file is open
        MOVEQ     #0,D0
        ; The MOVEA does not change the condition codes. They agree with D0.
CkFileBusy.exit:
        MOVEA.L   (SP)+,A1
        RTS
CkFileBusy.busy:
        MOVE.W    D1,ioRefNum(A0)
        MOVEQ     #fBsyErr,D0
        BRA.S     CkFileBusy.exit

;---------------------------------------------------------------------------------------------------
; FILEDELETE                                                                                $00B2FC
;
; The trap _Delete. It removes a file or an empty directory. The file must not be open and must not
; have a lock. For a file, the routine first releases the disk blocks of the 2 forks, then it
; removes the record from the catalog.
;
; The root directory cannot go away: the result is paramErr. But if a WDCB has the root directory,
; CkDirBusy gives fBsyErr first. The first WDCB has the default directory. The second one has a
; directory that VDTRMV1 put there.
;
; A fault: if ioFileName ends with `::` (one step up), CMDELETECN gets the ID of the directory
; where the step started. If that directory is empty, the call removes it, and not the one above.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error: fLckdErr, fBsyErr (open, or the directory is not empty), or an error of
;              CkFilMod, FXM or CMDELETECN, or paramErr (the root directory)
;        ioRefNum  after fBsyErr for an open file: the FCB. For a directory that is a WD: the WDCB.
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR2.a:239-299
;---------------------------------------------------------------------------------------------------
FILEDELETE:
        BSR.W     FSQueue                       ; wait in the file queue
        BSR.W     CkFilMod                      ; find the file. After an error it does not return
        BSR.W     TFSVCBTst
        BNE.W     MFSDelete                     ; an MFS volume has other directory entries
        MOVEQ     #fLckdErr,D0
        BTST      #filWrtFlag,filFlags(A5)      ; in a directory record this word is dirFlags
        BNE.S     FILEDELETE.FDelExit
        BCLR      #dirCN,HFSFlags
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     FILEDELETE.notDir
        BSET      #dirCN,HFSFlags
        BSR.S     CkDirBusy                     ; is it open as a WD?
        BRA.S     FILEDELETE.checked
FILEDELETE.notDir:
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     FILEDELETE.DeleteIt           ; not a file and not a directory
        MOVE.L    D2,-(A6)                      ; CkFileBusy changes D2, the length of the name
        BSR.S     CkFileBusy
        MOVE.L    (A6)+,D2
        TST.W     D0
FILEDELETE.checked:
        BNE.S     FILEDELETE.FDelExit           ; it is open: error
FILEDELETE.DeleteIt:
        BSR.W     PushCName                     ; A0 = the name with a length byte
        MOVE.L    D2,-(A6)
        MOVE.L    D7,D2                         ; position in the catalog
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     FILEDELETE.noBlocks           ; a directory has no blocks
        MOVE.L    filFlNum(A5),D0
        JSR       TrashFBlocks(PC)              ; remove the blocks of the file from the cache
        MOVE.L    D6,D0                         ; the directory of the file
        JSR       FXM(PC)                       ; release the blocks on the disk
        BNE.S     FILEDELETE.FDelExit
FILEDELETE.noBlocks:
        MOVE.L    D6,D0                         ; the directory of the record
        JSR       CMDELETECN(PC)                ; remove the record from the catalog
        MOVE.L    (A6)+,D2
        BSR.W     PopCName
        ; A positive error is from the catalog manager. The end of the file call changes each
        ; positive error to fsDSIntErr. This code changes 2 of them to an error that the program
        ; knows. The SE has no test for the second one.
        CMPI.W    #cmnotempty,D0
        BNE.S     FILEDELETE.testRoot
        MOVEQ     #fBsyErr,D0                   ; the directory is not empty
        BRA.S     FILEDELETE.FDelExit           ; end of the file call
FILEDELETE.testRoot:
        CMPI.W    #cmRootCN,D0                  ; is it the root directory?
        BNE.S     FILEDELETE.FDelExit
        MOVEQ     #paramErr,D0
FILEDELETE.FDelExit:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; RENAME                                                                                    $00B37C
;
; The trap _Rename. It gives a new name to a file, a directory or a volume. The 2 names must be in
; the same directory. The name of the root directory is also the name of the volume, thus the
; routine keeps the 2 names equal, up to 27 characters.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioNewName, ioFileType (MFS). To
;            rename a volume, ioNewName is the new volume name with a colon after it.
;        D1.W  the trap word
; Out:   D0.W  the error: bdNamErr, dupFNErr, fLckdErr, dirFulErr or fsRnErr (MFS), or an error of
;              FndFilName, CVFlgs or CMRENAMECN
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR2.a:333-556
;---------------------------------------------------------------------------------------------------
RENAME:
        BSR.W     FSQueue                       ; wait in the file queue
        ; Find the volume of the new name. A volume name in it is not necessary.
        MOVE.L    ioNewName(A0),D2
        BSR.W     DtrmV2                        ; D2, A4 = the name after the colon, D3 = length of the volume name
        BNE.W     RENAME.RNmVol                 ; no such volume (it can be the new name of a volume), or no new name
        TST.W     D2
        BEQ.W     RENAME.RNmVol1                ; only a volume name
        MOVEA.L   A2,A1                         ; volume of the new name
        MOVE.W    D3,D7                         ; not 0: the new name has a volume name in it
        MOVEM.L   D2/A4,FSTemp8                 ; keep the new name
        BSR.W     DtrmV3                        ; volume of the old name
        BNE.S     RENAME.RNmExit                ; no such volume
        CMPA.L    A1,A2
        BEQ.S     RENAME.NmOK                   ; the same volume
        TST.W     D7
        BEQ.S     RENAME.NmOK                   ; the new name has no volume name: use the volume of the old name
RENAME.BadNewNam:
        MOVEQ     #bdNamErr,D0                  ; a file cannot go to a different volume or directory
RENAME.RNmExit:
        CMPI.W    #btexists,D0                  ; a code of the B*-tree. CMRENAMECN gives cmexists ($31), not btexists ($21)
        BNE.S     RENAME.exit
        MOVEQ     #dupFNErr,D0
RENAME.exit:
        BRA.W     CmdDone                       ; end of the file call
RENAME.NmOK:
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     RENAME.RNmExit                ; it has a lock
        BSR.W     TFSVCBTst
        BNE.W     MFSRename                     ; MFS volume
        ; HFS volume. Find the file with the old name.
        BSR.W     FndFilName                    ; A5 = the record, D6 = its directory, D7 = position in the catalog
        BNE.S     RENAME.RNmExit                ; an error, for example no such file
        MOVEQ     #fLckdErr,D0
        BTST      #filWrtFlag,filFlags(A5)
        BNE.S     RENAME.RNmExit
        MOVE.L    D6,D4                         ; the initial directory
        MOVE.L    D7,D5                         ; position in the catalog
        ; Find a file with the new name. The code puts the new name in ioFileName for this call, and
        ; then puts the old name back.
        MOVEM.L   D2/D4-D5/A4,-(A6)             ; keep the old name
        MOVE.L    ioFileName(A0),-(A6)
        MOVE.L    ioNewName(A0),D2
        MOVE.L    D2,ioFileName(A0)
        BSR.W     FndFilName
        MOVEM.L   D2/A4,FSTemp8                 ; the new name without the directories
        MOVE.L    (A6)+,ioFileName(A0)
        MOVEM.L   (A6)+,D2/D4-D5/A4
        TST.W     D0
        BNE.S     RENAME.notFound               ; not found, or an error
        ; There is a file with the new name. This is good only if it is the same file. Then the
        ; caller changes only small letters to capital letters, or the opposite. _CmpString ignores
        ; that difference.
        MOVE.L    A0,-(SP)
        MOVEM.L   D2/A4,-(A6)
        MOVE.W    D2,D0                         ; D0 = the 2 lengths, the old one in the high word
        MOVEA.L   A4,A0
        SWAP      D0
        MOVEM.L   FSTemp8,D2/A4
        MOVE.W    D2,D0
        MOVEA.L   A4,A1
        _CmpString
        MOVEM.L   (A6)+,D2/A4
        MOVEA.L   (SP)+,A0
        BNE.S     RENAME.exists                 ; a different name: the new name is in use
        CMP.L     D4,D6                         ; the same directory?
        BEQ.S     RENAME.rename                 ; yes: it is the same file
RENAME.exists:
        MOVEQ     #dupFNErr,D0
RENAME.notFound:
        CMPI.W    #fnfErr,D0
        BNE.S     RENAME.RNmExit                ; a different error
        CMP.L     D4,D6                         ; the 2 directories
        BNE.W     RENAME.BadNewNam              ; not the same: _Rename does not move a file
        ; Put the 2 names on the A6 stack and change the record in the catalog.
RENAME.rename:
        BSR.W     PushCName                     ; A0 = the old name
        MOVE.L    D2,-(SP)                      ; its even length
        MOVEA.L   A0,A1
        MOVEM.L   FSTemp8,D2/A4
        BSR.W     PushCName                     ; A0 = the new name
        MOVE.L    (SP)+,-(A6)                   ; even length of the old name
        MOVE.L    D2,-(A6)                      ; even length of the new name
        EXG       A0,A1                         ; A0 = the old name, A1 = the new name
        MOVE.L    D4,D0                         ; the directory
        MOVE.L    D5,D2
        JSR       CMRENAMECN(PC)                ; change the name in the catalog
        MOVE.L    D2,D7                         ; new position in the catalog
        TST.W     D0
        BNE.S     RENAME.cleanUp
        ; Is it the root directory? A caller can give it in 2 ways: as the only item in directory 1,
        ; or as directory 2 with an empty name.
        CMPI.L    #fsRtParID,D4
        BEQ.S     RENAME.volumeName
        CMPI.L    #fsRtDirID,D4
        BNE.S     RENAME.cleanUp                ; not the root
        TST.L     4(A6)                         ; length of the old name
        BGT.S     RENAME.cleanUp                ; a file in the root directory
        ; Error in the ROM: no code compares the length with 27, the limit for a volume name. A new
        ; name of 28 to 31 characters is then complete in the catalog, but the VCB gets only 27. The
        ; caller gets no error. The Apple source of 1994 gives bdNamErr (TFSDIR2.a:434-445).
RENAME.volumeName:
        BSR.W     SetVolName                    ; A1 = the new name
        MOVEQ     #0,D0
        MOVEQ     #fsRtParID,D6                 ; tells the code below that it is the root
RENAME.cleanUp:
        MOVE.L    (A6)+,D2
        MOVE.L    (A6)+,-(SP)
        BSR.W     PopCName                      ; remove the new name
        MOVE.L    (SP)+,D2
        BSR.W     PopCName                      ; remove the old name
        TST.W     D0
        BNE.W     RENAME.RNmExit
        CMPI.L    #fsRtParID,D6
        BEQ.W     RENAME.RNmExit                ; the root has no FCB
        ; The file can be open. Each FCB has the name and the position in the catalog, thus change
        ; them too. A fault: if the caller gives a directory only by its ID, D6 is its own ID, and
        ; not that of its parent. CMGETCN then does not find the new name. The caller gets
        ; fsDSIntErr, but the catalog has the new name. It is the same if ioFileName ends with `::`
        ; (one step up). D4 and D6 are then the ID of the directory where the step started. That one
        ; gets the new name, and not the one above.
        MOVEM.L   FSTemp8,D2/A4
        BSR.W     PushCName
        MOVE.L    D2,-(A6)
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        JSR       CMGETCN(PC)                   ; A1 = the new record
        MOVE.L    (A6)+,D2
        BSR.W     PopCName
        TST.W     D0
        BNE.W     RENAME.RNmExit
        MOVE.B    D2,D3                         ; length of the new name
        MOVEA.L   A1,A5
        MOVEA.L   A4,A0                         ; the characters
        ; Error in the ROM: the code does not look at the type of the record. For a directory,
        ; offset $14 is not a file number, but the end of dirBkDat and the first word of dirUsrInfo.
        ; If an open file has that number, its FCB gets the name of the directory. The Apple source
        ; of 1994 looks at the type (TFSDIR2.a:485).
        MOVE.L    filFlNum(A5),D2
        BSR.W     Gt1stMatch
        BNE.W     RENAME.RNmExit                ; the file is not open
RENAME.nextFCB:
        MOVE.L    D7,fcbCatPos(A1,D1.W)
        LEA       fcbCName(A1,D1.W),A1
        MOVE.B    D3,(A1)+                      ; the length byte
        MOVEQ     #0,D0
        MOVE.B    D3,D0
        _BlockMove
        MOVEA.L   FCBSPtr,A1
        BSR.W     GtNxtMatch
        BEQ.S     RENAME.nextFCB
RENAME.RNmExOK:
        MOVEQ     #0,D0
RENAME.RNmEx1:
        BRA.W     RENAME.RNmExit
        ; The new name has an unknown volume name. This is correct only if the caller renames a
        ; volume.
RENAME.RNmVol:
        CMPI.W    #nsvErr,D0
        BNE.S     RENAME.RNmEx1
        TST.W     D2
        BNE.W     RENAME.BadNewNam              ; there is a file name after the colon, or no colon
RENAME.RNmVol1:
        TST.W     D3                            ; length of the volume name
        BEQ.S     RENAME.RNmEx1                 ; the name is only a colon: no change. D0 is 0, or nsvErr for an incorrect ioVRefNum
        BSR.W     DtrmV3                        ; the volume that gets the name
        BNE.S     RENAME.RNmEx1
        BSR.W     CVFlgs                        ; can we write on it?
        BNE.S     RENAME.RNmEx1
        CMPI.W    #TSigWord,vcbSigWord(A2)      ; the same test as TFSVCBTst
        BEQ.S     RENAME.hfsVolume
        TST.W     vcbDrvNum(A2)
        ; An MFS volume that is off-line does not get the name, but D0 is 0. Thus the caller gets no
        ; error.
        BEQ.S     RENAME.RNmEx1
        BRA.S     RENAME.setName
RENAME.hfsVolume:
        BSR.W     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.S     RENAME.RNmEx1
        ; A name of more than 27 characters gives no error here. The VCB gets the first 27, and the
        ; catalog gets the name from the VCB. The Apple source of 1994 gives bdNamErr
        ; (TFSDIR2.a:515-516).
RENAME.setName:
        MOVEA.L   ioNewName(A0),A1
        BSR.W     SetVolName                    ; change the VCB. SetVolName stops at the colon. A fault: the VCB keeps the new name also after an error of CMRENAMECN
        BSR.W     TFSVCBTst
        BNE.S     RENAME.RNmExOK                ; MFS keeps the name only in the volume data
        MOVEQ     #0,D2                         ; position in the catalog is not known
        MOVEQ     #fsRtDirID,D0
        MOVEA.L   D2,A0                         ; no name: the directory itself
        LEA       vcbVN(A2),A1                  ; the new name
        JSR       CMRENAMECN(PC)                ; rename the root directory also
        BRA.W     RENAME.RNmExit

;---------------------------------------------------------------------------------------------------
; TFMOVE                                                                                    $00B538
;
; Selector 5 of _HFSDispatch, _CatMove. It moves a file or a directory to a different directory on
; the same volume. Only the catalog changes, not the data on the disk. The new directory comes from
; ioNewName, ioNewDirID, or the 2 together.
;
; A fault: if ioFileName ends with `::` (one step up), the routine does not move the directory
; above. It moves the directory where the step started.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioNewName, ioNewDirID
;        D1.W  the trap word
; Out:   D0.W  the error: bdNamErr (a different volume, or the target is not a directory), paramErr
;              (an MFS volume), dupFNErr, badMovErr, or an error of FndFilName, CVFlgs or CMMOVECN
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR2.a:577-682
;---------------------------------------------------------------------------------------------------
TFMOVE:
        BSR.W     FSQueue                       ; wait in the file queue
        ; Find the volume of the new directory. The code puts the new name in ioFileName for this
        ; call. It does not look at the error.
        MOVE.L    ioFileName(A0),-(A6)
        MOVE.L    ioNewName(A0),ioFileName(A0)
        BSR.W     DtrmV3
        MOVE.L    (A6)+,ioFileName(A0)
        MOVEA.L   A2,A1                         ; volume of the new directory
        MOVE.W    D3,D7                         ; not 0: the new name has a volume name in it
        BSR.W     DtrmV3                        ; volume of the file
        BNE.S     TFMOVE.MvExit                 ; no such volume
        CMPA.L    A1,A2
        BEQ.S     TFMOVE.MvNmOK                 ; the same volume
        TST.W     D7
        BEQ.S     TFMOVE.MvNmOK                 ; the new name has no volume name: use the volume of the file
TFMOVE.BadMvName:
        MOVEQ     #bdNamErr,D0
TFMOVE.MvExit:
        BRA.W     CmdDone                       ; end of the file call
TFMOVE.MvNmOK:
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     TFMOVE.MvExit
        BSR.W     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.S     TFMOVE.MvExit
        MOVEQ     #paramErr,D0
        BSR.W     TFSVCBTst
        BNE.S     TFMOVE.MvExit                 ; MFS has no directories
        ; Find the file.
        BSR.W     FndFilName                    ; A5 = the record, D6 = its directory, D7 = position in the catalog
        BNE.S     TFMOVE.MvExit                 ; an error, for example no such file
        MOVEQ     #0,D3                         ; 0 = a directory
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     TFMOVE.source
        MOVE.L    filFlNum(A5),D3
TFMOVE.source:
        MOVE.L    D6,D4                         ; the initial directory
        MOVE.L    D7,D5
        MOVEM.L   D2/A4,FSTemp8                 ; the name of the file
        ; Find the new directory, with ioNewName and ioNewDirID in the usual fields.
        MOVE.L    ioFileName(A0),-(A6)
        MOVE.L    ioDirID(A0),-(A6)
        MOVE.L    ioNewName(A0),ioFileName(A0)
        MOVE.L    ioNewDirID(A0),ioDirID(A0)
        MOVEM.L   D3-D5,-(A6)
        BSR.W     FndFilName
        MOVEM.L   (A6)+,D3-D5
        MOVE.L    (A6)+,ioDirID(A0)
        MOVE.L    (A6)+,ioFileName(A0)
        TST.W     D0
        BEQ.S     TFMOVE.found                  ; found
        ; FndFilName gives bdNamErr here only for a name of more than 31 characters. An empty name
        ; gives the record of the directory. A fault: if that name is directly after an empty one
        ; (`::`), D2 is 0. The item then goes to the directory above, and the caller gets no error.
        CMPI.W    #bdNamErr,D0
        BNE.S     TFMOVE.MvExit
        TST.W     D2                            ; length of the name
        BNE.S     TFMOVE.BadMvName              ; the name is incorrect
        BRA.S     TFMOVE.move
TFMOVE.found:
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     TFMOVE.BadMvName              ; the target is a file
        MOVE.L    dirDirID(A5),D6               ; the new directory
        MOVEQ     #0,D7                         ; position in the catalog is not known
TFMOVE.move:
        MOVEM.L   FSTemp8,D2/A4
        CMP.L     D4,D6
        BEQ.S     TFMOVE.MvExOK                 ; the item is in that directory, or a directory goes to itself, by its ID: no move
        ; Move the record to the new directory in the catalog.
        BSR.W     PushCName                     ; A0 = the name of the file
        MOVE.L    D2,-(A6)
        MOVE.L    D3,-(A6)
        MOVE.L    D4,D0                         ; from
        MOVE.L    D5,D2
        MOVE.L    D6,D1                         ; to
        MOVE.L    D7,D3
        SUBA.L    A1,A1                         ; the directory ID is sufficient, no name
        JSR       CMMOVECN(PC)                  ; D2 = new position in the catalog
        MOVE.L    D2,D7
        MOVE.L    (A6)+,D3
        MOVE.L    (A6)+,D2
        BSR.W     PopCName
        TST.W     D0
        BEQ.S     TFMOVE.moved
        CMPI.W    #cmexists,D0
        BNE.S     TFMOVE.failed
        MOVEQ     #dupFNErr,D0                  ; the new directory has an item with this name
TFMOVE.failed:
        BRA.W     TFMOVE.MvExit
TFMOVE.moved:
        MOVE.L    D3,D2                         ; the file number
        BEQ.S     TFMOVE.MvExOK                 ; a directory has no FCB
        BSR.W     Gt1stMatch
        BNE.S     TFMOVE.MvExOK                 ; the file is not open
TFMOVE.nextFCB:
        MOVE.L    D7,fcbCatPos(A1,D1.W)
        MOVE.L    D6,fcbDirID(A1,D1.W)          ; the new directory
        BSR.W     GtNxtMatch
        BEQ.S     TFMOVE.nextFCB
TFMOVE.MvExOK:
        MOVEQ     #0,D0
        BRA.W     TFMOVE.MvExit
MFSDelete:
        ; The _Delete of a file on an MFS volume. A1 = the cache buffer, A2 = the VCB, A5 = the
        ; directory entry.
        MOVEQ     #fLckdErr,D0
        BTST      #0,flFlags(A5)
        BNE.S     TFMOVE.MFDelExit
        BSR.W     CkFileBusy
        BNE.S     TFMOVE.MFDelExit              ; the file is open: error
        SUBQ.W    #1,vcbNmFls(A2)
        BSR.W     MarkVCB
        MOVE.W    flStBlk(A5),D3
        BSR.W     DAlBlks                       ; release the blocks of the data fork
        MOVE.W    flRStBlk(A5),D3
        BSR.W     DAlBlks                       ; release the blocks of the resource fork
        MOVE.L    flFlNum(A5),D0                ; before the entry goes
        BSR.S     RemovEntry
        JSR       TrashFBlocks(PC)              ; remove the blocks of the file from the cache
        BSR.W     MFSCtlFlush                   ; write the directory if the cache is almost full
        MOVEQ     #0,D0
TFMOVE.MFDelExit:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; GtEntryLen                                                                                $00B66C
;
; Gives the length of an entry in an MFS directory.
;
; In:    A5  the entry
; Out:   D0.L  its length, with the name, even
; Uses:  D0
; Name:  Apple, MFSDIR2.a:115
; Apple: OS/HFS/MFSDIR2.a:115-119
;---------------------------------------------------------------------------------------------------
GtEntryLen:
        MOVEQ     #0,D0
        MOVE.B    flNam(A5),D0                  ; length of the name
        ADDI.W    #flNTLen+2,D0                 ; for the length byte, and 1 to make it even
        BCLR      #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; RemovEntry                                                                                $00B67C
;
; Removes an entry from an MFS directory block. The entries after it move down, and the routine
; clears the end of the block. Thus there is no space between entries.
;
; In:    A1  the cache buffer with the block
;        A2  the VCB
;        A5  the entry
; Out:   none
; Uses:  none
; Apple: OS/HFS/MFSDIR2.a:124-146
;---------------------------------------------------------------------------------------------------
RemovEntry:
        MOVEM.L   D0/A0-A1/A5,-(SP)
        MOVEA.L   A1,A0
        JSR       MarkBlock(PC)                 ; the cache must write this block
        CLR.L     vcbDirIndex(A2)               ; GetFileInfo by index must start again
        MOVEA.L   A5,A0                         ; to
        BSR.S     GtEntryLen
        ADDA.L    D0,A5                         ; from: the next entry
        ADDA.W    #bufSiz,A1                    ; the end of the block
RemovEntry.moveDown:
        CMPA.L    A1,A5
        BCC.S     RemovEntry.clear
        MOVE.W    (A5)+,(A0)+
        BRA.S     RemovEntry.moveDown
RemovEntry.clear:
        CLR.W     (A0)+                         ; a 0 is the end of the entries
        CMPA.L    A1,A0
        BCS.S     RemovEntry.clear
        MOVEM.L   (SP)+,D0/A0-A1/A5
        RTS
MFSRename:
        ; The _Rename of a file on an MFS volume. The length of an entry changes with its name. Thus
        ; the code removes the entry and then looks for space for the new one.
        ; A2 = the VCB, A4 and D2 = the old name, FSTemp8 = the new name.
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        MOVEA.L   A4,A0
        MOVEM.L   FSTemp8,D2/A4
        SWAP      D0                            ; D0 = the 2 lengths, the old one in the high word
        MOVE.W    D2,D0
        MOVEA.L   A4,A1
        _CmpString                              ; capital letters and small letters are equal
        MOVEA.L   (SP)+,A0
        BEQ.S     RemovEntry.findOld            ; the same name: do not look for a file with the new name
        BSR.W     FndFN2                        ; look for the new name, in D2 and A4
        BNE.S     RemovEntry.lookedUp
        MOVEQ     #dupFNErr,D0
RemovEntry.lookedUp:
        CMPI.W    #fnfErr,D0
        BNE.S     RemovEntry.MRNmExit           ; the name is in use, or a different error
RemovEntry.findOld:
        BSR.W     FndFilName                    ; A5 = the entry, A1 = its cache buffer
        BNE.S     RemovEntry.MRNmExit
        MOVEQ     #fLckdErr,D0
        BTST      #0,flFlags(A5)
        BNE.S     RemovEntry.MRNmExit
        ; Copy the entry to the A6 stack, from its end to its start. A4 keeps the top of the stack
        ; before the copy.
        MOVEA.L   A6,A4
        MOVEA.L   A5,A3
        BSR.S     GtEntryLen
RemovEntry.push:
        MOVE.W    -2(A3,D0.W),-(A6)
        SUBQ.W    #2,D0
        BGT.S     RemovEntry.push
        ; Remove the old entry, and find space for the new one. It can be in a different block.
        BSR.S     RemovEntry
        MOVE.L    FSTemp8,D2                    ; length of the new name
        BSR.W     FndFilSpc
        BNE.S     RemovEntry.noSpace            ; the directory is full, or a disk error
        MOVEA.L   A5,A3                         ; for AdjFlPos
        MOVEQ     #flNTLen/2-1,D0               ; all fields, but not the name
RemovEntry.copyFields:
        MOVE.W    (A6)+,(A5)+
        DBF       D0,RemovEntry.copyFields
        MOVEA.L   A4,A6                         ; remove the old entry from the stack
        MOVEM.L   FSTemp8,D2/A4
        MOVE.B    D2,(A5)+                      ; the length byte
RemovEntry.copyName:
        MOVE.B    (A4)+,(A5)+
        SUBQ.W    #1,D2
        BGT.S     RemovEntry.copyName
        BSR.S     AdjFlPos                      ; an open file must know its new block
        BSR.W     MarkVCBTime                   ; the date only: this does not mark the VCB as changed
        BSR.W     MFSCtlFlush                   ; write the directory if the cache is almost full
        MOVEQ     #0,D0
RemovEntry.MRNmExit:
        BRA.W     CmdDone                       ; end of the file call
        ; There is no space for the longer name. Put the old entry back. It can go to a different
        ; position, and then the sequence of the files changes. The caller gets dirFulErr, also if
        ; the cause was a disk error.
RemovEntry.noSpace:
        MOVE.B    flNam(A6),D2                  ; length of the old name
        BSR.W     FndFilSpc
        BEQ.S     RemovEntry.putBack
        MOVEA.L   A4,A6
        MOVEQ     #fsRnErr,D0                   ; the file is no longer in the directory
        BRA.S     RemovEntry.MRNmExit
RemovEntry.putBack:
        MOVEA.L   A5,A3
RemovEntry.copyOld:
        MOVE.W    (A6)+,(A5)+
        CMPA.L    A6,A4
        BNE.S     RemovEntry.copyOld
        BSR.S     AdjFlPos
        MOVEQ     #dirFulErr,D0
        BRA.S     RemovEntry.MRNmExit

;---------------------------------------------------------------------------------------------------
; AdjFlPos                                                                                  $00B73E
;
; Tells each FCB of an MFS file which block has the directory entry. The close of
; the file uses this number to find the entry.
;
; In:    A2  the VCB
;        A3  the directory entry
;        CurDB  the number of its block
; Out:   none
; Uses:  D0-D2, A1
; Apple: OS/HFS/MFSDIR2.a:275-283
;---------------------------------------------------------------------------------------------------
AdjFlPos:
        MOVE.L    flFlNum(A3),D2
        MOVE.W    CurDB,D0
        BSR.W     Gt1stMatch
        BNE.S     AdjFlPos.exit                 ; the file is not open
AdjFlPos.nextFCB:
        MOVE.W    D0,fcbFlPos(A1,D1.W)
        BSR.W     GtNxtMatch
        BEQ.S     AdjFlPos.nextFCB
AdjFlPos.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SETFILTYPE                                                                                $00B758
;
; The trap _SetFilType. It changes the type (version byte) of a file on an MFS volume. On MFS, files
; with the same name and different types are different files. Thus the routine first makes sure that
; no file has the name with the new type. The record of an HFS file also has such a byte, but it is
; not a part of the key. An HFS volume always gives an error.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioFileType (the present type), ioNewType
;        D1.W  the trap word
; Out:   D0.W  the error: dupFNErr, paramErr (an HFS volume), or an error of CkFilMod
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:108-134
;---------------------------------------------------------------------------------------------------
SETFILTYPE:
        BSR.W     FSQueue                       ; wait in the file queue
        MOVE.B    ioFileType(A0),D1
        MOVE.B    ioNewType(A0),ioFileType(A0)  ; FndFilName must look for the new type
        BSR.W     FndFilName                    ; it keeps D1
        MOVE.B    D1,ioFileType(A0)             ; the present type again
        TST.W     D0
        BNE.S     SETFILTYPE.looked             ; no such file (good), or an error
        BSR.W     TFSVCBTst
        BEQ.S     SETFILTYPE.hfs                ; HFS volume
        MOVEQ     #dupFNErr,D0
SETFILTYPE.looked:
        CMPI.W    #fnfErr,D0
        BNE.S     SRFLXit3
        BSR.W     CkFilMod                      ; A5 = the entry. After an error it does not return
        BSR.W     TFSVCBTst
        BNE.W     SetMFlType                    ; MFS volume
SETFILTYPE.hfs:
        MOVEQ     #paramErr,D0
        BRA.S     SRFLXit3

;---------------------------------------------------------------------------------------------------
; SetFilLock                                                                                $00B790
;
; The trap _SetFilLock. It sets the lock bit of a file. An FCB that is open for write keeps its
; permission.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error, as for RSTFILLOCK
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:160-163
;---------------------------------------------------------------------------------------------------
SetFilLock:
        BSR.W     FSQueue                       ; wait in the file queue
        ST        FLckUnlck                     ; not 0 = lock
        BRA.S     SRFLck

;---------------------------------------------------------------------------------------------------
; RSTFILLOCK                                                                                $00B79A
;
; The trap _RstFilLock. It clears the lock bit of a file. _SetFilLock uses the same code. If the bit
; already has the correct value, the routine does not write to the disk.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error: fnfErr (also for a directory), or an error of CkFilMod or CMUpdateCN
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:165-194
;---------------------------------------------------------------------------------------------------
RSTFILLOCK:
        BSR.W     FSQueue                       ; wait in the file queue
        CLR.B     FLckUnlck                     ; 0 = remove the lock
SRFLck:
        ; _SetFilLock enters here.
        BSR.W     CkFilMod                      ; A5 = the record. After an error it does not return
        BSR.W     TFSVCBTst
        BNE.W     ChgMFlLock                    ; MFS volume
        MOVEQ     #fnfErr,D0
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     SRFLXit3                      ; a directory has no lock
        TST.B     FLckUnlck
        BEQ.S     RSTFILLOCK.unlock
        BSET      #filWrtFlag,filFlags(A5)
        BNE.S     RSTFILLOCK.SRFLXit2           ; it had a lock before
        BRA.S     SRFLXit1
RSTFILLOCK.unlock:
        BCLR      #filWrtFlag,filFlags(A5)
        BEQ.S     RSTFILLOCK.SRFLXit2           ; it had no lock before
SRFLXit1:
        ; SetFileInfo and SetCatInfo also end here: write the changed record in the catalog.
        ; A fault: with position 0, CMUpdateCN marks node 0 and not the node with the change. The
        ; change can then go away. If node 0 is not in the cache, the call gives an error.
        MOVE.L    D7,D2                         ; position in the catalog, but 0 if the last name is a request for a parent
        JSR       CMUpdateCN(PC)
        BRA.S     SRFLXit3
RSTFILLOCK.SRFLXit2:
        MOVEQ     #0,D0                         ; no change
SRFLXit3:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; SETFILEINFO                                                                               $00B7DC
;
; The trap _SetFileInfo. It changes the Finder data and the 2 dates of a file. A lock on the file
; does not prevent this.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFlUsrWds, ioFlCrDat, ioFlMdDat,
;            ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error: fnfErr (also for a directory), or an error of CkFilMod or CMUpdateCN
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:223-239
;---------------------------------------------------------------------------------------------------
SETFILEINFO:
        BSR.W     FSQueue                       ; wait in the file queue
        BSR.W     CkFilMod                      ; A5 = the record. After an error it does not return
        BSR.W     TFSVCBTst
        BNE.W     SetMFlInfo                    ; MFS volume
        MOVEQ     #fnfErr,D0
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     SRFLXit3                      ; a directory
        MOVEM.L   ioFlUsrWds(A0),D1-D4          ; 16 bytes for the Finder
        MOVEM.L   D1-D4,filUsrWds(A5)
        MOVEM.L   ioFlCrDat(A0),D1-D2           ; date of creation, date of change
        MOVEM.L   D1-D2,filCrDat(A5)
        BRA.S     SRFLXit1

;---------------------------------------------------------------------------------------------------
; SetCatInfo                                                                                $00B80E
;
; Selector 10 of _HFSDispatch, _SetCatInfo. It changes the Finder data and the 3 dates of a file or
; a directory. For an MFS volume it is the same as _SetFileInfo.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFlUsrWds, ioFlxFndrInfo,
;            ioFlCrDat, ioFlMdDat, ioFlBkDat, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error of CkFilMod or of the catalog manager
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:264-302
;---------------------------------------------------------------------------------------------------
SetCatInfo:
        BSR.W     FSQueue                       ; wait in the file queue
        BSR.S     CkFilMod                      ; A5 = the record. After an error it does not return
        BSR.W     TFSVCBTst
        BNE.W     SetMFlInfo                    ; MFS volume
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     SetCatInfo.notFile
        MOVEM.L   ioFlUsrWds(A0),D0-D3          ; 16 bytes for the Finder
        MOVEM.L   D0-D3,filUsrWds(A5)
        MOVEM.L   ioFlxFndrInfo(A0),D0-D3       ; 16 more bytes for the Finder
        MOVEM.L   D0-D3,filFndrInfo(A5)
        MOVEM.L   ioFlCrDat(A0),D0-D1           ; date of creation, date of change
        MOVEM.L   D0-D1,filCrDat(A5)
        MOVE.L    ioFlBkDat(A0),filBkDat(A5)
        BRA.S     SetCatInfo.ok
SetCatInfo.notFile:
        MOVEQ     #bdNamErr,D0
        CMPI.B    #cdrDirRec,(A5)
        ; The caller does not see this error: the code at the exit writes the record, and that puts
        ; a new value in D0.
        BNE.S     SetCatInfo.SetCatIExit
        MOVEM.L   ioDrUsrWds(A0),D1-D4          ; 16 bytes for the Finder
        MOVEM.L   D1-D4,dirUsrInfo(A5)
        MOVEM.L   ioDrFndrInfo(A0),D0-D3        ; 16 more bytes for the Finder
        MOVEM.L   D0-D3,dirFndrInfo(A5)
        MOVEM.L   ioDrCrDat(A0),D0-D2           ; date of creation, date of change, date of backup
        MOVEM.L   D0-D2,dirCrDat(A5)
SetCatInfo.ok:
        MOVEQ     #0,D0
SetCatInfo.SetCatIExit:
        BRA.W     SRFLXit1                      ; write the change in the catalog

;---------------------------------------------------------------------------------------------------
; CkFilMod                                                                                  $00B880
;
; Finds a file and makes sure that the volume permits a change. After an error it does not return to
; its caller, but ends the file call with that error. This makes each caller shorter.
;
; In:    as for VFNDFILNAME
;        A6  the stack of the file system
; Out:   as for VFNDFILNAME, but only if there is no error
; Uses:  D0, D2-D4, D6, D7, A1-A5, and what PMSPHook changes
; Name:  Apple, TFSDIR3.a:307
; Apple: OS/HFS/TFSDIR3.a:307-317
;---------------------------------------------------------------------------------------------------
CkFilMod:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during an asynchronous read
        BSR.S     FndFilName
        BNE.S     CkFilMod.error                ; no such file, or a different error
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     CkFilMod.error                ; it has a lock
        MOVE.L    (A6)+,-(SP)
        RTS
CkFilMod.error:
        ADDQ.W    #4,A6                         ; remove the return address
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; FndFilName                                                                                $00B896
;
; Finds a file or a directory from its name. The routine jumps through the vector JFndFilName, thus
; a patch can replace it. The vector is the entry $A0E3 of the OS trap table, and InitDispatcher
; fills it.
;
; In:    as for VFNDFILNAME
; Out:   as for VFNDFILNAME
; Uses:  D0, D2-D4, D6, D7, A1-A5, and what PMSPHook changes
; Name:  Apple, TFSDIR3.a:370
; Apple: OS/HFS/TFSDIR3.a:370-372
;---------------------------------------------------------------------------------------------------
FndFilName:
        MOVE.L    JFndFilName,-(SP)
        RTS                                     ; jump to the vector

;---------------------------------------------------------------------------------------------------
; VFNDFILNAME                                                                               $00B89C
;
; Finds the volume and the first directory for a name. Then it continues into FndFN2, which looks
; for the name. If the name starts with a volume name, the first directory is the root directory. If
; not, it is ioDirID, when the trap has the HFS bit and ioDirID is not 0. If that is not the case,
; it is the directory of the WD, or the root directory.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS), ioTrap
;        A6  the stack of the file system
; Out:   D0.W  0 or an error. The condition codes agree with it.
;        D2.L  length of the last name in the path
;        A1  MFS: the cache buffer with the directory block
;        A2  the VCB
;        A4  the first character of the last name
;        A5  HFS: the catalog record. MFS: the directory entry.
;        D6.L  HFS: the directory in which the routine looks for the last name
;        D7.L  HFS: the position in the catalog, or 0 if the last name is a request for a parent
; Uses:  D0, D2-D4, D6, D7, A1-A5, and what PMSPHook changes
; Apple: OS/HFS/TFSDIR3.a:373-402
;---------------------------------------------------------------------------------------------------
VFNDFILNAME:
        BSR.W     DtrmV3                        ; A2 = VCB, A3 = WDCB or 0, A4 and D2 = the name after the volume name
        ; Error in the ROM: if ioFileName is a string of length 0, VDTRMV3 gives its address in D2,
        ; not the length 0. If the low word of the address is positive, FndFN2 uses it as the length
        ; and reads the bytes after the name. The call then gives dirNFErr, bdNamErr or fnfErr for a
        ; correct directory. The Apple source of 1994 corrects this (TFSVOL.a:1699).
        BEQ.S     VFNDFILNAME.FndWDChk
FndFNRTS:
        RTS
VFNDFILNAME.FndWDChk:
        MOVEQ     #fsRtDirID,D6                 ; the root directory, if there is nothing better
        MOVE.L    A3,D7                         ; no WD: no position in the catalog
        BEQ.S     VFNDFILNAME.haveDir
        MOVE.L    WDDirID(A3),D6
        MOVE.L    WDCatHint(A3),D7
        ; Did the caller give a volume name? There is no flag for this. The code calculates it: A4
        ; moved more than 2 bytes from the start of the string, that is the length byte and one
        ; colon.
VFNDFILNAME.haveDir:
        MOVE.L    A4,D0
        BEQ.S     VFNDFILNAME.tryDirID          ; there is no name
        SUB.L     ioFileName(A0),D0
        SUBQ.L    #2,D0
        BGT.S     FndFN2                        ; there is a volume name: ignore ioDirID
VFNDFILNAME.tryDirID:
        BTST      #HFSBit,ioTrap(A0)
        BEQ.S     FndFN2                        ; the parameter block has no ioDirID
        MOVE.L    ioDirID(A0),D0
        BEQ.S     FndFN2                        ; 0: use the WD
        MOVE.L    D0,D6
        MOVEQ     #0,D7                         ; position in the catalog is not known

;---------------------------------------------------------------------------------------------------
; FndFN2                                                                                    $00B8D0
;
; Follows a path name through the catalog to its last item. It reads one name at a time, up to a
; colon, and gets its record. The directory ID in that record is the directory for the next name. An
; empty name between 2 colons goes up to the parent directory. For an MFS volume, FndMFSFile looks
; for the name in the one directory.
;
; In:    A0  the parameter block
;        A2  the VCB
;        A4  the path, after the volume name
;        D2.L  its length
;        D6.L  HFS: the first directory
;        D7.L  HFS: its position in the catalog, or 0
;        A6  the stack of the file system
; Out:   as for VFNDFILNAME. Errors: dirNFErr (a directory in the path, or the parent of the root),
;        fnfErr (the last name), bdNamErr (HFS: a name has more than 31 characters, MFS: no name),
;        or an error of ExtOffLinCk, the catalog or the disk
; Uses:  D0, D2-D4, D6, D7, A1, A3-A5
; Name:  Apple, TFSDIR3.a:410
; Apple: OS/HFS/TFSDIR3.a:410-539
;---------------------------------------------------------------------------------------------------
FndFN2:
        BSR.W     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.S     FndFNRTS
        BSR.W     TFSVCBTst
        BNE.W     FndMFSFile                    ; MFS volume
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during an asynchronous read
        MOVEM.L   D1/A0-A1,-(A6)
        MOVE.L    D2,D1                         ; no use: FndFN2.nextName clears D1
        MOVE.L    D2,D4                         ; D4 = length of the path that remains
        ; Find the end of the next name. D0 is the error if the catalog does not have that name.
FndFN2.nextName:
        MOVEQ     #dirNFErr,D0                  ; a directory, if more names follow
        MOVEQ     #0,D1                         ; length of this name
FndFN2.nextChar:
        MOVEQ     #0,D3                         ; D3 = 0: the name is not empty
        CMP.W     D4,D1
        BGE.S     FndFN2.lastName               ; the end of the path: this is the last name
        CMPI.B    #':',0(A4,D1.W)
        BEQ.S     FndFN2.colon
        CMPI.W    #cmMaxCName,D1
        BLT.S     FndFN2.addChar
        MOVEQ     #bdNamErr,D0                  ; too long
        BRA.W     FndFN2.FNDFNErr
FndFN2.addChar:
        ADDQ.W    #1,D1
        BRA.S     FndFN2.nextChar
        ; The name ends with a colon. An empty name is a request for the parent directory. The low
        ; byte of D3 is the flag for this. It goes to the high word, because the code uses the low
        ; word for a length.
FndFN2.colon:
        BSET      #skipPMSP,HFSFlags            ; a path: do not try the search path after fnfErr
        TST.W     D1
        SEQ       D3                            ; $FF = an empty name
        SWAP      D3
        MOVE.W    D4,D3
        SUB.W     D1,D3                         ; length after this name and its colon
        SUBQ.W    #1,D3
        BGT.S     FndFN2.getRecord              ; more names follow
        ; Thus one name in an unknown directory gives fnfErr, not dirNFErr. _Create and _DirCreate
        ; look for the directory again, and give dirNFErr ($00B138). The patch of Apple for this is
        ; not in use (FileMgrPatches.a:1390-1413, 1460-1476).
FndFN2.lastName:
        MOVEQ     #fnfErr,D0                    ; this error is also the mark for the last name
FndFN2.getRecord:
        SWAP      D3                            ; the flag for the parent
        ; Put the name on the A6 stack as a string with a length byte, as PushCName does.
        MOVEM.L   D6-D7,-(A6)                   ; the directory of this name
        MOVEM.L   D0/A1,-(SP)
        MOVEA.L   D1,A0                         ; keep the length in A0
        ADDQ.W    #1,D1                         ; make it even
        LSR.W     #1,D1
        LSL.W     #1,D1
        SUBA.L    D1,A6
        MOVE.L    D1,-(SP)                      ; the even length
        MOVE.L    A0,D1
        MOVEA.L   A4,A0
        MOVEA.L   A6,A1
        MOVE.L    D1,D0
        _BlockMove
        MOVE.W    D1,-(A6)                      ; a word, for an even stack
        MOVE.L    (SP)+,D1
        MOVEA.L   A6,A0
        ADDQ.L    #1,A0                         ; the low byte of the word is the length byte
        MOVEM.L   (SP)+,D0/A1
        ; Get the record of the name. An empty name gives the record of the directory itself.
        EXG       D6,D0                         ; D0 = the directory, D6 = the error for "not found"
        MOVE.L    D7,D2
        JSR       CMGETCN(PC)                   ; A1 = the record, A0 = its key, D2 = its position
        MOVE.W    (A6)+,-(SP)                   ; remove the name, without PopCName
        ADDA.L    D1,A6
        MOVEQ     #0,D1
        MOVE.W    (SP)+,D1
        TST.W     D0
        BNE.S     FndFN2.missing                ; not found, or an error
        TST.B     D3                            ; is it a request for the parent?
        BEQ.S     FndFN2.haveRecord
        ; Go up. The key of the record has the ID of the parent, so get the record of that
        ; directory. The root directory has no usable parent.
        MOVEQ     #dirNFErr,D0
        CMPI.L    #fsRtParID,ckrParID(A0)
        BEQ.S     FndFN2.missing
        MOVE.L    ckrParID(A0),D0
        MOVEQ     #0,D2                         ; position is not known
        SUBA.L    A0,A0                         ; no name: the directory itself
        JSR       CMGETCN(PC)
        BNE.S     FndFN2.missing
        MOVE.L    ckrParID(A0),D0
        MOVEQ     #0,D2                         ; position is not known
FndFN2.haveRecord:
        CMPI.W    #fnfErr,D6
        BEQ.S     FndFN2.found                  ; this was the last name
        ; Use the directory ID of this record for the next name. The code does not make sure that
        ; the record is a directory. In the record of a file, this offset is in the Finder data.
        ; Then the next search is for an incorrect directory ID.
        MOVEM.L   (A6)+,D6-D7                   ; remove the previous directory
        MOVE.L    dirDirID(A1),D6
        MOVE.L    D2,D7
        ADDQ.W    #1,D1                         ; the colon also
        ADDA.L    D1,A4
        SUB.W     D1,D4
        BRA.W     FndFN2.nextName
FndFN2.found:
        MOVEQ     #0,D0
        MOVEA.L   A1,A5
        MOVE.L    D2,4(A6)                      ; D7 at the exit = position of the record, or 0 for a parent
        BRA.S     FndFN2.exit
FndFN2.missing:
        CMPI.W    #cmnotfound,D0
        BNE.S     FndFN2.exit                   ; a disk error, for example
        MOVE.L    D6,D0                         ; dirNFErr or fnfErr
FndFN2.exit:
        MOVEM.L   (A6)+,D6-D7                   ; the directory of the last name
        MOVE.L    D1,D2                         ; length of the last name
FndFN2.FNDFNErr:
        MOVEM.L   (A6)+,D1/A0-A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; ExtOffLinCk                                                                               $00B9C0
;
; Makes sure that this file system can use a volume: it is not for an external file system, and it
; is on-line.
;
; In:    A2  the VCB
; Out:   D0.W  0, extFSErr or volOffLinErr. The condition codes agree with it.
;        ReqstVol  the VCB, also if there is no error
; Uses:  D0
; Apple: OS/HFS/TFSDIR3.a:543-550
;---------------------------------------------------------------------------------------------------
ExtOffLinCk:
        BSR.W     CkExtFS                       ; extFSErr if the volume has an external file system
        BNE.S     ExtOffLinCk.done
        TST.W     vcbDrvNum(A2)
        BNE.S     ExtOffLinCk.done              ; on-line
        MOVEQ     #volOffLinErr,D0
ExtOffLinCk.done:
        MOVE.L    A2,ReqstVol
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetCatInfo                                                                                $00B9D6
;
; Selector 9 of _HFSDispatch, _GetCatInfo. It gives all data of a file or a directory. The code is
; in GETFILEINFO. The bit hfsReq tells that code which of the 2 calls it is.
;
; In:    A0  the parameter block. ioFDirIndex: > 0 = the item with this number in the directory, 0 =
;            the item with the name, < 0 = the directory itself
;        D1.W  the trap word
; Out:   as for GETFILEINFO
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:587-592
;---------------------------------------------------------------------------------------------------
GetCatInfo:
        BSR.W     FSQueue                       ; wait in the file queue
        BSET      #hfsReq,HFSFlags
        TST.W     ioFDirIndex(A0)
        BMI.S     GetDirInfo                    ; < 0: the directory itself
        BRA.S     FndCatEntry

;---------------------------------------------------------------------------------------------------
; GETFILEINFO                                                                               $00B9E8
;
; The trap _GetFileInfo. It gives the data of a file to the caller, from a name or from an index. If
; the file is open, the lengths come from the FCB, because the directory can have incorrect lengths.
; An index counts only files, not directories. The VCB keeps the position of the last file that the
; routine found. Thus a loop through all files does not start again each time.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFDirIndex (> 0 = the file with
;            this number, if not, use the name), ioFileType (MFS, by name)
;        D1.W  the trap word
; Out:   D0.W  the error: fnfErr, dirNFErr, or an error of FndFilName
;        ioFlAttrib  bit 0 = lock, bit 2 = resource fork is open, bit 3 = data fork is open, bit 4 =
;                    directory, bit 7 = one of the 2 forks is open
;        ioRefNum  for a file: the FCB of the first open fork, or 0
;        the other fields from ioFlUsrWds
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR3.a:594-876
;---------------------------------------------------------------------------------------------------
GETFILEINFO:
        BSR.W     FSQueue                       ; wait in the file queue
        BCLR      #hfsReq,HFSFlags
FndCatEntry:
        ; _GetCatInfo enters here.
        MOVE.W    ioFDirIndex(A0),D1
        BGT.S     GETFILEINFO.GFIByIndx         ; > 0: by index
        ; By name. An MFS volume gives bdNamErr if ioFileName is 0, or if no name follows the volume
        ; name. Then _GetCatInfo gives a false record of the root directory. _GetFileInfo gives only
        ; files, thus it gives the error. In the SE, it also gets the false record.
        BSR.W     FndFilName
        BEQ.S     GETFILEINFO.byName
        CMPI.W    #bdNamErr,D0
        BNE.W     GETFILEINFO.GFIExit
        TST.B     D2                            ; length of the name
        BNE.W     GETFILEINFO.GFIExit           ; the name is incorrect
        BTST      #hfsReq,HFSFlags              ; is this _GetCatInfo?
        BNE.S     GETFILEINFO.fakeRoot          ; yes, and there is no name: the root directory
        BRA.W     GETFILEINFO.GFIExit           ; no: bdNamErr
GETFILEINFO.byName:
        BSR.W     TFSVCBTst
        BNE.W     GETFILEINFO.XferMFInfo        ; MFS volume
        MOVE.L    D6,D1                         ; the parent directory. If the last name is empty, it is not the parent
        BRA.W     GETFILEINFO.XferFInfo
GetDirInfo:
        ; By index, or the directory itself. First find the volume and the directory.
        MOVEQ     #0,D1                         ; index 0 = the directory itself
GETFILEINFO.GFIByIndx:
        BSET      #skipPMSP,HFSFlags            ; do not try the search path after fnfErr
        BSR.W     DtrmV1                        ; A2 = VCB, A3 = WDCB or 0
        BNE.W     GETFILEINFO.GFIExit           ; no such volume
        BSR.S     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.W     GETFILEINFO.GFIExit
        MOVEQ     #fsRtDirID,D6
        MOVE.L    A3,D7                         ; no WD: no position in the catalog
        BEQ.S     GETFILEINFO.haveDir
        MOVE.L    WDDirID(A3),D6
        MOVE.L    WDCatHint(A3),D7
GETFILEINFO.haveDir:
        BTST      #HFSBit,ioTrap(A0)
        BEQ.S     GETFILEINFO.checkVolume       ; the parameter block has no ioDirID
        TST.L     ioDirID(A0)
        BEQ.S     GETFILEINFO.checkVolume
        MOVE.L    ioDirID(A0),D6
        MOVEQ     #0,D7                         ; position in the catalog is not known
GETFILEINFO.checkVolume:
        BSR.W     TFSVCBTst
        BEQ.S     GETFILEINFO.retDirInfo        ; HFS volume
        MOVEQ     #dirNFErr,D0                  ; MFS has only the root directory
        CMPI.L    #fsRtDirID,D6
        BNE.W     GETFILEINFO.GFIExit
        TST.W     D1
        BGT.W     GETFILEINFO.GtMFlIBI          ; MFS file by index
        ; Make a false record for the root directory of an MFS volume. Its fields come from the VCB.
        ; An empty name on an HFS volume can also come here, because of the error at VFNDFILNAME.
        ; FndFN2 then gives bdNamErr, and the low byte of the address of the name is 0. A name of
        ; more than 31 characters directly after an empty name (`::`) also comes here. D2 is then 0,
        ; and _GetCatInfo gives this record and no error. The test uses only the low byte of D2.
        ; Thus the same occurs after a directory with its record in node 256 or 512, for example.
        ; _GetFileInfo does not come here, because the test of hfsReq gives it bdNamErr. Its block
        ; without the HFS bit has 80 bytes, and this record ends at $6C.
GETFILEINFO.fakeRoot:
        LEA       ioFlAttrib(A0),A1
        MOVEQ     #$26,D0                       ; clear all fields up to ioHFQElSiz
GETFILEINFO.clear:
        CLR.W     (A1)+
        DBF       D0,GETFILEINFO.clear
        BSET      #ioDirFlg,ioFlAttrib(A0)
        MOVE.L    #fsRtDirID,ioDrDirID(A0)
        MOVE.L    #fsRtParID,ioDrParID(A0)
        MOVE.W    vcbNmFls(A2),ioDrNmFls(A0)
        MOVE.L    vcbCrDate(A2),ioDrCrDat(A0)
        MOVE.L    vcbLsMod(A2),ioDrMdDat(A0)
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETFILEINFO.GFIOK             ; the caller does not want the name
        TST.W     ioFDirIndex(A0)
        BEQ.S     GETFILEINFO.GFIOK             ; the caller gave the name
        MOVEA.L   D0,A1
        LEA       vcbVN(A2),A0                  ; the volume name is the name of the root
        MOVEQ     #1,D0                         ; for the length byte
        ADD.B     (A0),D0
        _BlockMove
GETFILEINFO.GFIOK:
        MOVEQ     #0,D0
        BRA.S     GETFILEINFO.GFIExit
GETFILEINFO.retDirInfo:
        MOVEQ     #fsRtParID,D0                 ; directory 1 has no record
        CMP.L     D0,D6
        BEQ.S     GETFILEINFO.GFINFErr
        TST.W     D1
        BNE.S     GETFILEINFO.indexed
        ; The directory itself.
        MOVEM.L   A0-A1,-(A6)
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        SUBA.L    A0,A0                         ; no name: the directory itself
        JSR       CMGETCN(PC)                   ; A1 = the record, A0 = its key, D2 = its position
        BNE.S     GETFILEINFO.LookupErr
        MOVE.L    D2,D7
        BRA.S     GETFILEINFO.GotIndFile
        ; By index. _GetCatInfo counts all items. Thus the index is also the position in the
        ; directory.
GETFILEINFO.indexed:
        BTST      #hfsReq,HFSFlags
        BNE.S     GETFILEINFO.GetCatOff         ; _GetCatInfo
        ; _GetFileInfo counts only files. Thus the code must read each item. It continues from the
        ; last file that it found, if the directory is the same and the last index was not higher
        ; than this one.
        MOVE.W    D1,D5                         ; the index
        MOVE.W    vcbOffsM(A2),D1               ; position of the last item
        CMP.L     vcbDirIDM(A2),D6
        BNE.S     GETFILEINFO.fromStart         ; a different directory
        CMP.W     vcbDirIndex(A2),D5
        BCS.S     GETFILEINFO.fromStart         ; the index is lower: start again
        MOVE.W    vcbDirIndex(A2),D0
        MOVE.W    D5,vcbDirIndex(A2)
        SUB.W     D0,D5                         ; number of files to skip from the last one
        BRA.S     GETFILEINFO.scan
GETFILEINFO.fromStart:
        MOVEQ     #1,D1
        MOVE.W    D5,vcbDirIndex(A2)
        SUBQ.W    #1,D5                         ; number of files to skip
GETFILEINFO.scan:
        MOVEM.L   A0-A1,-(A6)
GETFILEINFO.nextItem:
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        SUBA.L    A0,A0
        JSR       CMGETOFF(PC)                  ; A1 = the item with number D1
        BNE.S     GETFILEINFO.LookupErr         ; no more items, or an error
        MOVE.L    D2,D7
        ADDQ.W    #1,D1
        CMPI.B    #cdrFilRec,(A1)
        BNE.S     GETFILEINFO.nextItem          ; a directory: do not count it
        DBF       D5,GETFILEINFO.nextItem       ; skip this file
        BRA.S     GETFILEINFO.GotIndFile
GETFILEINFO.LookupErr:
        MOVEM.L   (A6)+,A0-A1
        CMPI.W    #cmnotfound,D0
        BNE.S     GETFILEINFO.GFIExit
GETFILEINFO.GFINFErr:
        MOVEQ     #fnfErr,D0
GETFILEINFO.GFIExit:
        BRA.W     CmdDone                       ; end of the file call
        ; _GetCatInfo by index. CMGETOFF keeps its position in the same VCB fields as the code
        ; above, but this index counts directories too. The value -1 is higher than each index, thus
        ; the next _GetFileInfo starts again.
GETFILEINFO.GetCatOff:
        MOVEM.L   A0-A1,-(A6)
        MOVE.W    #-1,vcbDirIndex(A2)
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        SUBA.L    A0,A0
        JSR       CMGETOFF(PC)
        BNE.S     GETFILEINFO.LookupErr
        ; Copy the name to the caller.
GETFILEINFO.GotIndFile:
        LEA       ckrCName(A0),A3
        MOVE.L    ckrParID(A0),D1
        MOVEA.L   A1,A5                         ; the record
        MOVEM.L   (A6)+,A0-A1
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETFILEINFO.XferFInfo         ; the caller does not want the name
        MOVEA.L   D0,A4
        MOVE.B    (A3),D0                       ; length of the name
GETFILEINFO.copyName:
        MOVE.B    (A3)+,(A4)+
        SUBQ.B    #1,D0
        ; BCC, not BPL: thus the loop is also correct for a length of more than 127. It copies the
        ; length byte and all characters.
        BCC.S     GETFILEINFO.copyName
        ; Copy the data of a file. The fields in the catalog record and in the parameter block have
        ; the same sequence. Thus one loop copies all of them.
GETFILEINFO.XferFInfo:
        BTST      #hfsReq,HFSFlags
        BNE.S     GETFILEINFO.XferCInfo         ; _GetCatInfo
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     GETFILEINFO.GFINFErr          ; _GetFileInfo does not give directories
        LEA       ioFlAttrib(A0),A4
        MOVEQ     #$18,D0                       ; up to ioFlMdDat
        LEA       filFlags(A5),A3
GETFILEINFO.copyFile:
        MOVE.W    (A3)+,(A4)+
        DBF       D0,GETFILEINFO.copyFile
        BCLR      #ioDirFlg,ioFlAttrib(A0)
        ; Is the file open? Look at each FCB of the file. The code for MFS volumes also comes here.
GETFILEINFO.CkFilStatus:
        ANDI.B    #$73,ioFlAttrib(A0)           ; clear bits 2, 3 and 7
        CLR.W     ioRefNum(A0)
        MOVE.L    filFlNum(A5),D2
        BSR.W     TFSVCBTst
        BEQ.S     GETFILEINFO.findFCB
        MOVE.L    flFlNum(A5),D2                ; MFS has the number at a different offset
GETFILEINFO.findFCB:
        BSR.W     Gt1stMatch
        BNE.S     GETFILEINFO.noError           ; the file is not open
GETFILEINFO.nextFCB:
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        BEQ.S     GETFILEINFO.dataFork
        BSET      #2,ioFlAttrib(A0)             ; resource fork is open
        BRA.S     GETFILEINFO.isOpen
GETFILEINFO.dataFork:
        BSET      #3,ioFlAttrib(A0)             ; data fork is open
GETFILEINFO.isOpen:
        BSET      #7,ioFlAttrib(A0)             ; a fork is open
        BNE.S     GETFILEINFO.lengths           ; not the first one: keep ioRefNum
        MOVE.W    D1,ioRefNum(A0)
GETFILEINFO.lengths:
        LEA       ioFlStBlk(A0),A3
        BSR.W     UpDatFlNtry                   ; copy first block and lengths from the FCB
        BSR.W     GtNxtMatch
        BEQ.S     GETFILEINFO.nextFCB
GETFILEINFO.noError:
        MOVEQ     #0,D0
        BRA.W     GETFILEINFO.GFIExit
        ; Copy all data for _GetCatInfo.
GETFILEINFO.XferCInfo:
        LEA       ioFlAttrib(A0),A4
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     GETFILEINFO.directory
        MOVEQ     #$22,D0                       ; up to the end of ioFlxFndrInfo
        LEA       filFlags(A5),A3
GETFILEINFO.copyAll:
        MOVE.W    (A3)+,(A4)+
        DBF       D0,GETFILEINFO.copyAll
        MOVEQ     #0,D0
        MOVE.W    filClpSize(A5),D0             ; from allocation blocks to bytes
        MULU.W    vcbAlBlkSiz+2(A2),D0          ; the low word of the block size
        MOVE.L    D0,ioFlClpSiz(A0)
        MOVE.L    D1,ioFlParID(A0)
        BCLR      #ioDirFlg,ioFlAttrib(A0)
        BRA.W     GETFILEINFO.CkFilStatus
        ; A directory has a different sequence of fields, thus the code copies them one by one.
GETFILEINFO.directory:
        CMPI.B    #cdrDirRec,(A5)
        BNE.W     GETFILEINFO.GFINFErr
        MOVE.W    dirFlags(A5),ioFlAttrib(A0)
        MOVE.W    dirVal(A5),ioDrNmFls(A0)      ; number of items in it
        MOVE.L    dirDirID(A5),ioDrDirID(A0)
        MOVE.L    D1,ioDrParID(A0)
        MOVEM.L   dirCrDat(A5),D0-D2            ; 3 dates: creation, change, backup
        MOVEM.L   D0-D2,ioDrCrDat(A0)
        MOVEM.L   dirUsrInfo(A5),D0-D3
        MOVEM.L   D0-D3,ioDrUsrWds(A0)
        MOVEM.L   dirFndrInfo(A5),D0-D3
        MOVEM.L   D0-D3,ioDrFndrInfo(A0)
        BCLR      #7,ioFlAttrib(A0)             ; a directory is not open
        BSET      #ioDirFlg,ioFlAttrib(A0)
        MOVEQ     #0,D0
        BRA.W     GETFILEINFO.GFIExit
SetMFlType:
        ; The end of _SetFilType for an MFS volume (Apple: OS/HFS/MFSDIR3.a:69-70). A1 = the cache
        ; buffer, A5 = the directory entry. The code up to the end of this routine is from that file.
        MOVE.B    ioNewType(A0),flTyp(A5)
        BRA.S     GETFILEINFO.SRMFXit1
ChgMFlLock:
        ; The end of _SetFilLock and _RstFilLock for an MFS volume.
        TST.B     FLckUnlck
        BEQ.S     GETFILEINFO.mfsUnlock
        BSET      #0,flFlags(A5)
        BNE.S     GETFILEINFO.SRMFXit2          ; it had a lock before
        BRA.S     GETFILEINFO.SRMFXit1
GETFILEINFO.mfsUnlock:
        BCLR      #0,flFlags(A5)
        BEQ.S     GETFILEINFO.SRMFXit2          ; it had no lock before
GETFILEINFO.SRMFXit1:
        MOVEA.L   A1,A0
        JSR       MarkBlock(PC)                 ; the cache must write this block
        BSR.W     MFSCtlFlush                   ; write the directory if the cache is almost full
GETFILEINFO.SRMFXit2:
        MOVEQ     #0,D0
        BRA.W     CmdDone
SetMFlInfo:
        ; The end of _SetFileInfo and _SetCatInfo for an MFS volume.
        MOVEM.L   ioFlUsrWds(A0),D1-D4          ; 16 bytes for the Finder
        MOVEM.L   D1-D4,flUsrWds(A5)
        MOVEM.L   ioFlCrDat(A0),D1-D2           ; date of creation, date of change
        MOVEM.L   D1-D2,flCrDat(A5)
        BRA.S     GETFILEINFO.SRMFXit1
FndMFSFile:
        ; The end of FndFN2 for an MFS volume: look for a name in the directory. The type byte must
        ; be equal also. The code reads the blocks from the first one, and stops after vcbNmFls
        ; files.
        ; In: A0 = the parameter block, A2 = the VCB, A4 and D2 = the name. Out: D0.W = fnfErr,
        ; bdNamErr, a disk error or 0, A1 = the cache buffer, A5 = the entry.
        MOVEA.L   (SP)+,A3                      ; the A7 stack changes during an asynchronous read
        TST.B     D2
        BNE.S     GETFILEINFO.mfsName
        MOVEQ     #bdNamErr,D0                  ; no name
        BRA.S     GETFILEINFO.mfFNExit
GETFILEINFO.mfsName:
        MOVE.W    vcbNmFls(A2),D7
        BEQ.S     GETFILEINFO.mfNFound          ; the volume has no files
        BSR.W     MFSRd1stDB                    ; A5 = first block of the directory
GETFILEINFO.mfFNLoop:
        BEQ.S     GETFILEINFO.scn4MNam
        CMPI.W    #dirFulErr,D0                 ; the end of the directory
        BNE.S     GETFILEINFO.mfFNExit          ; an error of GetBlock
GETFILEINFO.mfNFound:
        MOVEQ     #fnfErr,D0
        BRA.S     GETFILEINFO.mfFNExit
GETFILEINFO.scn4MNam:
        MOVEQ     #0,D0
        MOVEA.L   A4,A1                         ; the name
GETFILEINFO.nextEntry:
        MOVE.W    D0,D4                         ; offset of the entry
        TST.B     flFlags(A5,D4.W)
        BEQ.S     GETFILEINFO.nextBlock         ; no more files in this block
        MOVE.B    flTyp(A5,D4.W),D6
        CMP.B     ioFileType(A0),D6
        BNE.S     GETFILEINFO.notThis           ; a different type
        MOVE.L    A0,-(SP)
        LEA       flNam(A5,D4.W),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0                            ; D0 = the 2 lengths, the one of the entry in the high word
        MOVE.W    D2,D0
        _CmpString                              ; capital letters and small letters are equal
        MOVEA.L   (SP)+,A0
        BEQ.S     GETFILEINFO.mfsFound          ; found: D0 is 0
GETFILEINFO.notThis:
        SUBQ.W    #1,D7                         ; number of files that remain
        BEQ.S     GETFILEINFO.mfNFound
        MOVE.W    D4,D0
        BSR.W     GtNxEntry                     ; D0 = offset of the next entry
        BCS.S     GETFILEINFO.nextEntry
GETFILEINFO.nextBlock:
        BSR.W     MFSRdNxtDB
        BRA.S     GETFILEINFO.mfFNLoop
GETFILEINFO.mfsFound:
        MOVEA.L   A5,A1                         ; the cache buffer
        LEA       0(A5,D4.W),A5
GETFILEINFO.mfFNExit:
        JMP       (A3)
        ; _GetFileInfo or _GetCatInfo by index on an MFS volume. The VCB keeps the last block and
        ; the index of its first file. Thus a loop through all files does not start again each time.
GETFILEINFO.GtMFlIBI:
        CMP.W     vcbNmFls(A2),D1
        BHI.S     GETFILEINFO.GMFINFErr         ; the volume does not have so many files
        MOVE.W    vcbBlLn(A2),D5
        MOVE.W    vcbDirSt(A2),D3
        ADD.W     D3,D5                         ; D5 = the block after the directory
        MOVE.W    vcbDirIndex(A2),D7            ; index of the first file in the block
        BEQ.S     GETFILEINFO.mfsFromStart      ; 0: no position, or a file came or went. Start again
        CMP.W     D7,D1
        BCS.S     GETFILEINFO.mfsFromStart      ; the index is lower: start again
        MOVE.W    vcbDirBlk(A2),D3
        BRA.S     GETFILEINFO.mfsBlock
GETFILEINFO.mfsFromStart:
        MOVEQ     #1,D7
GETFILEINFO.mfsBlock:
        CMP.W     D5,D3
        BCC.S     GETFILEINFO.GMFINFErr         ; the end of the directory
        MOVE.W    D3,vcbDirBlk(A2)
        MOVE.W    D7,vcbDirIndex(A2)
        BSR.W     MFSDirRead                    ; A5 = the block
        ; A disk error also goes to fnfErr. The caller does not see the true error.
        BNE.S     GETFILEINFO.GMFINFErr
        MOVEQ     #0,D0
GETFILEINFO.mfsEntry:
        MOVEQ     #0,D6
        TST.B     flFlags(A5,D0.W)
        BEQ.S     GETFILEINFO.mfsNext           ; no more files in this block
        CMP.W     D7,D1
        BEQ.S     GETFILEINFO.GotMIndFile       ; this is the file
        ADDQ.W    #1,D7
        BSR.W     GtNxEntry
        BCS.S     GETFILEINFO.mfsEntry
GETFILEINFO.mfsNext:
        ADDQ.W    #1,D3
        BRA.S     GETFILEINFO.mfsBlock
GETFILEINFO.GMFINFErr:
        MOVEQ     #fnfErr,D0
        BRA.W     CmdDone
GETFILEINFO.GotMIndFile:
        LEA       0(A5,D0.W),A5
        LEA       flNam(A5),A3
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETFILEINFO.XferMFInfo        ; the caller does not want the name
        MOVEA.L   D0,A4
        MOVE.B    (A3),D0                       ; length of the name
GETFILEINFO.mfsCopyName:
        MOVE.B    (A3)+,(A4)+
        SUBQ.B    #1,D0
        BCC.S     GETFILEINFO.mfsCopyName
        ; The fields of the MFS entry also have the same sequence as the parameter block.
GETFILEINFO.XferMFInfo:
        LEA       ioFlAttrib(A0),A4
        MOVEQ     #$18,D0                       ; up to ioFlMdDat
        LEA       (A5),A3
GETFILEINFO.mfsCopy:
        MOVE.W    (A3)+,(A4)+
        DBF       D0,GETFILEINFO.mfsCopy
        BCLR      #ioDirFlg,ioFlAttrib(A0)
        BTST      #hfsReq,HFSFlags
        BEQ.S     GETFILEINFO.mfsOpenForks
        ; _GetCatInfo: MFS does not have the other fields, thus give them usual values. The code
        ; does not write ioFlClpSiz.
        MOVE.L    #fsRtDirID,ioFlParID(A0)
        CLR.L     ioFlBkDat(A0)
        MOVE.L    A0,-(SP)
        LEA       ioFlxFndrInfo(A0),A0
        MOVEQ     #3,D0
GETFILEINFO.mfsClear:
        CLR.L     (A0)+
        DBF       D0,GETFILEINFO.mfsClear
        MOVEA.L   (SP)+,A0
GETFILEINFO.mfsOpenForks:
        BRA.W     GETFILEINFO.CkFilStatus

;---------------------------------------------------------------------------------------------------
; TFSBitTst                                                                                 $00BDC6
;
; Looks if the caller used the HFS form of a trap. That form has a longer parameter block.
;
; In:    A0  the parameter block
; Out:   Z clear  the HFS form
; Uses:  none
; Name:  Apple, TFSRFN1.a:96
; Apple: OS/HFS/TFSRFN1.a:96-97
;---------------------------------------------------------------------------------------------------
TFSBitTst:
        BTST      #HFSBit,ioTrap(A0)            ; BTST uses bit 9 as bit 1 of the high byte
        RTS

;---------------------------------------------------------------------------------------------------
; TFSVolTst                                                                                 $00BDCE
;
; Gets the VCB of an open file. Then it continues into TFSVCBTst, which tells if the volume is an
; HFS volume.
;
; In:    A1  the array of FCBs
;        D1.W  offset of the FCB
; Out:   A2  the VCB
;        Z set  an HFS volume
; Uses:  A2
; Name:  Apple, TFSRFN1.a:98
; Apple: OS/HFS/TFSRFN1.a:98-100
;---------------------------------------------------------------------------------------------------
TFSVolTst:
        MOVEA.L   fcbVPtr(A1,D1.W),A2

;---------------------------------------------------------------------------------------------------
; TFSVCBTst                                                                                 $00BDD2
;
; Tells an HFS volume from an MFS volume. Apple's source calls HFS "TFS", and an HFS volume has the
; signature 'BD'. Almost all of the file system code makes this test before it uses a field that
; only one of the formats has.
;
; In:    A2.L  the volume control block (VCB)
; Out:   Z     set = HFS, clear = MFS
; Uses:  none
; Apple: OS/HFS/Cache/DiskCache.a:1398-1400
;---------------------------------------------------------------------------------------------------
TFSVCBTst:
        CMPI.W    #TSigWord,vcbSigWord(A2)      ; 'BD'
        RTS

;---------------------------------------------------------------------------------------------------
; Seek                                                                                      $00BDDA
;
; Starts each read and write: gets the byte count and moves the mark of the file. The mark does not
; go after the end of the file. If the caller wants such a position, the routine puts the mark at
; the end and gives the remainder in D2. Read makes an error of the remainder, and Write makes the
; file longer.
;
; In:    A0.L  the parameter block: ioReqCount, ioPosMode, ioPosOffset
;        A1.L  the FCB table
;        D1.W  the refnum: the offset of the file control block (FCB) in the table
; Out:   D0.L  0, paramErr (the count is negative) or posErr (the position is before the start of
;              the file)
;        D2.L  the position that the caller wants, minus the end of the file. Only good when D0 is 0
;        D4.L  the logical end of the file
;        D5.L  the new mark
;        D7.L  ioReqCount
; Uses:  D0, D2, D4, D5, D7
; Apple: OS/HFS/TFSRFN1.a:151-193
;---------------------------------------------------------------------------------------------------
Seek:
        CLR.L     ioActCount(A0)                ; no bytes moved
        MOVEQ     #paramErr,D0
        MOVE.L    ioReqCount(A0),D7
        BMI.S     Seek.SkExitRTS                ; a negative count: error
        MOVE.L    ioPosOffset(A0),D2
        MOVE.L    fcbCrPs(A1,D1.W),D5           ; the previous mark
        MOVE.L    fcbEOF(A1,D1.W),D4
        ; One ROXR makes the tests of both bits. It puts bit 1 of the mode in the carry and bit 0 in
        ; the sign bit.
        MOVE.B    ioPosMode+1(A0),D0            ; bits 0 and 1 are the mode
        ROXR.B    #2,D0
        BCC.S     Seek.PM01                     ; fsAtMark or fsFromStart
        BMI.S     Seek.PM3                      ; fsFromMark
        MOVE.L    D4,D5                         ; fsFromLEOF: start at the end
Seek.PM3:
        ADD.L     D2,D5                         ; add the offset
        BRA.S     Seek.SkExit
Seek.PM01:
        BPL.S     Seek.SkExit                   ; fsAtMark: keep the mark
        MOVE.L    D2,D5                         ; fsFromStart: the offset is the position
        ; For a mode with an offset, the sign flag tells here if the new position is negative.
Seek.SkExit:
        BPL.S     Seek.positive
        MOVEQ     #posErr,D0                    ; before the start: Seek does not store the mark
        BRA.S     Seek.SkExitRTS
Seek.positive:
        MOVE.L    D5,D2
        SUB.L     D4,D2
        BLE.S     Seek.set                      ; not after the end
        MOVE.L    D4,D5                         ; after the end: stop at the end
Seek.set:
        MOVE.L    D5,fcbCrPs(A1,D1.W)
        MOVEQ     #0,D0                         ; no error
Seek.SkExitRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; GetFPos                                                                                   $00BE1C
;
; The _GetFPos trap: gives the mark of an open file. It is a read of no bytes that does not move the
; mark. FileRead gives the mark back in ioPosOffset, but not after an error of RfNCall. After a
; _SetEOF through a second path, the mark can be after the end of the file. Then _GetFPos moves the
; mark to the end and gives eofErr.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioPosOffset  the mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:213-215
;---------------------------------------------------------------------------------------------------
GetFPos:
        CLR.B     ioPosMode+1(A0)               ; fsAtMark

;---------------------------------------------------------------------------------------------------
; SetFPos                                                                                   $00BE20
;
; The _SetFPos trap: moves the mark of an open file. It is a read of no bytes, because Seek does all
; the work. If the position is after the end of the file, the mark goes to the end and the result is
; eofErr.
;
; In:    A0.L  the parameter block: ioRefNum, ioPosMode, ioPosOffset
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioPosOffset  the new mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:236-238
;---------------------------------------------------------------------------------------------------
SetFPos:
        CLR.L     ioReqCount(A0)                ; no bytes
FileRead:
        ; _Read of a file comes here too. The routine continues in VFILEREAD, through a vector that
        ; a patch can change.
        MOVE.L    JFileRead,-(SP)
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VFILEREAD                                                                                 $00BE2A
;
; The _Read call for a file. It reads the parts of a block at the start and the end through the
; cache. It reads the full blocks between them directly into the buffer of the caller. Bits 6 and 7
; of ioPosMode change the work. Bit 7 stops the read after a given character (newline mode). Bit 6
; compares the disk with the buffer and does not copy (read-verify).
;
; In:    A0.L  the parameter block: ioRefNum, ioBuffer, ioReqCount, ioPosMode, ioPosOffset
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult. eofErr = the file is too short, ioErr = a
;              difference
;        ioActCount   the number of bytes read
;        ioPosOffset  the new mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:269-386
;---------------------------------------------------------------------------------------------------
VFILEREAD:
        ; Wait for a turn in the file system queue. Then find the FCB and move the mark.
        BSR.W     FSQueue
        BSR.W     RfNCall                       ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.W     VFILEREAD.FRdExit1            ; not open, or the volume is not available
        BSR.S     Seek                          ; D5 = the mark, D7 = the count
        BNE.S     VFILEREAD.FRdExit0
        ; Read only to the end of the file. The check at the end finds the difference and gives
        ; eofErr.
        NEG.L     D2                            ; bytes from the mark to the end
        BMI.S     VFILEREAD.FRdEOFXit           ; the caller wants a position after the end
        CMP.L     D2,D7
        BLE.S     VFILEREAD.count
        MOVE.L    D2,D7                         ; not as many bytes as the caller wants
VFILEREAD.count:
        TST.L     D7
        BEQ.S     VFILEREAD.FRdOK               ; no bytes to move: go to the check at .FRdExit
        ; The shift puts bit 7 of the mode in the carry. That bit selects newline mode.
        MOVE.W    ioPosMode(A0),D2
        LSR.W     #8,D2
        BCS.S     VFILEREAD.FRNewLine
        ; Read-verify must compare with the disk and not with the cache. First write all changed
        ; blocks of the file.
        BTST      #6,ioPosMode+1(A0)            ; read-verify?
        BEQ.S     VFILEREAD.start
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    D1,D0                         ; the refnum
        MOVEQ     #0,D1                         ; write the blocks, but keep them in the cache
        MOVEA.L   vcbBufAdr(A2),A1              ; the cache of the volume
        ST        CacheFlag                     ; no effect here: only the control cache looks at it
        JSR       FlushCache(PC)
        MOVEM.L   (A6)+,D1/A1
        ; If the mark is not at the start of a block, read the part of that block that the caller
        ; wants.
VFILEREAD.start:
        MOVE.W    D5,D2
        ANDI.W    #$1FF,D2
        BEQ.S     VFILEREAD.RdMain              ; at the start of a block
VFILEREAD.RdPart:
        BSR.W     RdFileBlk                     ; A5 = the block in the cache
        BNE.S     VFILEREAD.FRdExit
        BTST      #6,ioPosMode+1(A0)
        SNE       D0                            ; -1 = compare, 0 = copy to the caller
        BSR.W     DoPart
        BNE.S     VFILEREAD.FRdExit             ; the compare found a difference
        ; Read as many full blocks as possible directly into the buffer of the caller. CacheRdIP
        ; reads only blocks that are adjacent on the disk. Thus the loop can do this more than one
        ; time.
VFILEREAD.RdMain:
        MOVE.L    D7,D4
        BEQ.S     VFILEREAD.FRdOK               ; the caller has all bytes
        ANDI.W    #$FE00,D4                     ; only full blocks
        TST.L     D4
        BEQ.S     VFILEREAD.RdPart              ; less than one block to move
        JSR       CacheRdIP(PC)                 ; D6 = the number of bytes read
        BNE.S     VFILEREAD.FRdExit
        BSR.W     UpdteCntPos
        BRA.S     VFILEREAD.RdMain
        ; The end. If no other error occurred, a count that is too small is eofErr.
VFILEREAD.FRdOK:
        MOVEQ     #0,D0
VFILEREAD.FRdExit:
        TST.W     D0
        BNE.S     VFILEREAD.FRdExit0
        MOVE.L    ioActCount(A0),D2
        CMP.L     ioReqCount(A0),D2
        BEQ.S     VFILEREAD.FRdExit0            ; the caller got all bytes
VFILEREAD.FRdEOFXit:
        MOVEQ     #eofErr,D0
        ; A bug: after an error of Seek, the next two lines still store D5. For posErr, D5 is the
        ; negative position, and it becomes the mark of the file. For paramErr, D5 has no
        ; value from this call. The source of 1994 has the same code.
VFILEREAD.FRdExit0:
        MOVE.L    D5,fcbCrPs(A1,D1.W)
        MOVE.L    D5,ioPosOffset(A0)            ; the caller always gets the mark
VFILEREAD.FRdExit1:
        BRA.W     CmdDone                       ; end of the call: give the result code
        ; Newline mode: copy byte by byte through the cache until the character comes. This mode
        ; does not compare, also if bit 6 is set. A fault: with bit 6, RdFileBlk reads the block
        ; from the disk, although no code wrote the changed blocks first. A change that is only in
        ; the cache goes away.
VFILEREAD.FRNewLine:
        BSR.S     RdFileBlk                     ; A5 = the block, D6 = 512
        BNE.S     VFILEREAD.FRdExit
        MOVE.L    D5,D2
        ANDI.W    #$1FF,D2                      ; the offset in the block
        MOVEA.L   ioBuffer(A0),A3
        MOVE.L    ioActCount(A0),D4             ; the offset in the buffer
VFILEREAD.nextByte:
        MOVE.B    0(A5,D2.W),D0
        MOVE.B    D0,0(A3,D4.L)
        ADDQ.L    #1,ioActCount(A0)
        ADDQ.L    #1,D4
        ADDQ.W    #1,D2
        ADDQ.L    #1,D5
        CMP.B     ioPosMode(A0),D0              ; the newline character is the high byte
        BNE.S     VFILEREAD.notNewline
        MOVEQ     #0,D0                         ; found: no error, also if the count is small
        BRA.S     VFILEREAD.FRdExit0
VFILEREAD.notNewline:
        SUBQ.L    #1,D7
        BEQ.S     VFILEREAD.FRdOK               ; the count is complete
        CMP.W     D6,D2                         ; the end of the block?
        BCS.S     VFILEREAD.nextByte
        BRA.S     VFILEREAD.FRNewLine           ; yes: get the next block

;---------------------------------------------------------------------------------------------------
; PreRdFileBlk                                                                              $00BEFA
;
; Gets the block at the mark for a write that does not fill it. If the block is after the previous
; end of the file, its contents have no value, and the routine does not read it from the disk. The
; instructions after the BSR are a subroutine for ReadBlock.
;
; In:    D1.W  the refnum
;        D3.L  the previous end of the file, rounded up to a full block
;        D5.L  the mark
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Name:  Apple, TFSRFN1.a:413
; Apple: OS/HFS/TFSRFN1.a:413-418
;---------------------------------------------------------------------------------------------------
PreRdFileBlk:
        BSR.S     ReadBlock
        CMP.L     D3,D5
        BCS.S     RdFileB1                      ; the block has data of the file: read it
        MOVEQ     #kGBnoRead,D1
        BRA.S     RdFileB1

;---------------------------------------------------------------------------------------------------
; RdFileBlk                                                                                 $00BF04
;
; Gets the block at the mark for a read. For a read-verify, the block comes from the disk, also if
; the cache has it. The instructions after the BSR are a subroutine for ReadBlock.
;
; In:    D1.W  the refnum
;        D5.L  the mark
;        A0.L  the parameter block: ioPosMode
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Apple: OS/HFS/TFSRFN1.a:420-431
;---------------------------------------------------------------------------------------------------
RdFileBlk:
        BSR.S     ReadBlock
        BTST      #6,ioPosMode+1(A0)            ; read-verify?
        BEQ.S     RdFileB1
        MOVEQ     #kGBRead,D1                   ; read the block again
RdFileB1:
        MOVEA.L   vcbBufAdr(A2),A1              ; the cache of the volume
        MOVE.L    D5,D2
        LSR.L     #8,D2                         ; 512 bytes: the number of the block in the file
        LSR.L     #1,D2
        RTS                                     ; to ReadBlock

;---------------------------------------------------------------------------------------------------
; ReadBlock                                                                                 $00BF1C
;
; Gets one block from a cache and releases it at once. The caller writes BSR ReadBlock and puts the
; code that sets the arguments of GetBlock directly after it. ReadBlock calls that code, and then
; returns to the caller of the caller. The buffer stays good only until the next call to the cache.
; The return address goes to the file system stack, because the stack of the caller must be empty
; while the disk works.
;
; In:    (SP).L   the address of the code that sets D0.W = refnum, D1.B = options, D2.L = block
;                 number, A1 = cache
;        4(SP).L  the return address
;        D1.W  the refnum of a file, for a caller that does not set D0
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Apple: OS/HFS/TFSRFN1.a:435-452
;---------------------------------------------------------------------------------------------------
ReadBlock:
        MOVEM.L   D1-D2/A0-A1,-(A6)
        MOVEA.L   (SP)+,A1                      ; the code after the BSR
        MOVE.L    (SP)+,-(A6)                   ; the return address
        MOVE.W    D1,D0
        MOVEQ     #0,D1                         ; no options
        MOVEQ     #2,D6                         ; D6 = 512
        LSL.L     #8,D6
        JSR       (A1)                          ; set the arguments
        ADDQ.B    #kGBrelease,D1                ; do not keep the buffer locked
        JSR       GetBlock(PC)
        MOVEA.L   A0,A5
        MOVE.L    (A6)+,-(SP)                   ; the return address comes back
        MOVEM.L   (A6)+,D1-D2/A0-A1
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FILEWRITE                                                                                 $00BF40
;
; The _Write call for a file. It only jumps through the vector JFileWrite, and a patch can thus
; replace VFILEWRITE.
;
; In:    as VFILEWRITE
; Out:   as VFILEWRITE
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
;---------------------------------------------------------------------------------------------------
FILEWRITE:
        MOVE.L    JFileWrite,-(SP)
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VFILEWRITE                                                                                $00BF46
;
; The _Write call for a file. If the data go after the end of the file, the routine first makes the
; file longer. Then it writes full blocks directly from the buffer of the caller and parts of blocks
; through the cache. A write can start after the previous end. The routine does not clear the bytes
; between: they keep old data from the disk or the cache.
;
; In:    A0.L  the parameter block: ioRefNum, ioBuffer, ioReqCount, ioPosMode, ioPosOffset
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioActCount   the number of bytes written
;        ioPosOffset  the new mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:477-564
;---------------------------------------------------------------------------------------------------
VFILEWRITE:
        ; Wait for a turn in the file system queue. Then make sure that the caller can write to the
        ; file.
        BSR.W     FSQueue
        BSR.W     TstMod                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     VFILEWRITE.FWrExit1
        BSR.W     Seek                          ; D4 = the end, D5 = the mark, D7 = the count
        BNE.S     VFILEWRITE.failed             ; to a BNE that also branches
        TST.L     D2
        BMI.S     VFILEWRITE.inFile             ; not after the end
        ADD.L     D2,D5                         ; after the end: use the position that the caller wants
        ; D3 = the previous end of the file, rounded up to a full block. Blocks after it have no
        ; data to keep.
VFILEWRITE.inFile:
        MOVE.L    #$1FF,D3
        ADD.L     D4,D3
        ANDI.W    #$FE00,D3
        ; If the write ends after the end of the file, set a new end. If it ends after the allocated
        ; space, get more space.
        MOVE.L    D5,D4
        ADD.L     D7,D4
        CMP.L     fcbEOF(A1,D1.W),D4
        BLS.S     VFILEWRITE.SameLen            ; the end of the file does not change
        SUB.L     fcbPLen(A1,D1.W),D4
        BLS.S     VFILEWRITE.newEnd             ; the allocated space is sufficient
        BSR.W     Alloc                         ; get all D4 bytes, or give an error
VFILEWRITE.failed:
        BNE.S     VFILEWRITE.FWrExit0           ; the mark stays where Seek put it
VFILEWRITE.newEnd:
        MOVE.L    D5,D4
        ADD.L     D7,D4
        MOVE.L    D4,fcbEOF(A1,D1.W)
        ; If the mark is not at the start of a block, write the first part through the cache.
VFILEWRITE.SameLen:
        MOVE.W    D5,D0
        ANDI.W    #$1FF,D0
        BEQ.S     VFILEWRITE.WrMain             ; at the start of a block
VFILEWRITE.WrPart:
        BSR.W     PreRdFileBlk                  ; A5 = the block in the cache
        BNE.S     VFILEWRITE.FWrExit
        MOVEQ     #1,D0                         ; 1 = copy from the caller to the block
        BSR.S     DoPart
        JSR       MarkA5Block(PC)               ; the cache writes the block to the disk after this
        ; Write as many full blocks as possible directly from the buffer of the caller. CacheWrIP
        ; writes only blocks that are adjacent on the disk. Thus the loop can do this more than one
        ; time.
VFILEWRITE.WrMain:
        MOVE.L    D7,D4
        BEQ.S     VFILEWRITE.FWrOK              ; no more bytes to write
        ANDI.W    #$FE00,D4                     ; only full blocks
        TST.L     D4
        BEQ.S     VFILEWRITE.WrPart             ; less than one block to move
        JSR       CacheWrIP(PC)                 ; D6 = the number of bytes written
        BNE.S     VFILEWRITE.FWrExit
        BSR.S     UpdteCntPos
        BRA.S     VFILEWRITE.WrMain
VFILEWRITE.FWrOK:
        MOVEQ     #0,D0
        ; Other FCBs can be open for the same file. Give them the new size, also after an error.
VFILEWRITE.FWrExit:
        BSR.W     AdjEOF
        MOVE.L    D5,fcbCrPs(A1,D1.W)
VFILEWRITE.FWrExit0:
        MOVE.L    fcbCrPs(A1,D1.W),ioPosOffset(A0) ; the caller always gets the mark
VFILEWRITE.FWrExit1:
        BRA.W     CmdDone                       ; end of the call: give the result code

;---------------------------------------------------------------------------------------------------
; UpdteCntPos                                                                               $00BFC6
;
; Counts the bytes that a read or a write moved.
;
; In:    D6.L  the number of bytes moved
;        A0.L  the parameter block
; Out:   D7.L  less D6: the bytes still to move
;        D5.L  plus D6: the mark
;        ioActCount  plus D6
; Uses:  D5, D7
; Apple: OS/HFS/TFSRFN1.a:566-570
;---------------------------------------------------------------------------------------------------
UpdteCntPos:
        SUB.L     D6,D7
        ADD.L     D6,ioActCount(A0)
        ADD.L     D6,D5
        RTS

;---------------------------------------------------------------------------------------------------
; DoPart                                                                                    $00BFD0
;
; Copies or compares a part of one block, from the mark to the end of the block or to the end of the
; request. It does this for read, for write and for read-verify. The sign of D0 selects one of them.
;
; In:    D0.B  above 0 = write, 0 = read, below 0 = compare
;        D5.L  the mark
;        D6.L  512
;        D7.L  the bytes of the request not moved before this part
;        A0.L  the parameter block: ioBuffer, ioActCount
;        A5.L  the block in the cache
; Out:   D0.L, Z  0, or ioErr if the compare found a difference
;        D5, D7, ioActCount  changed for the bytes of this part, also if the compare finds a
;                            difference
; Uses:  D0, D2, D5-D7, A3
; Apple: OS/HFS/TFSRFN1.a:574-608
;---------------------------------------------------------------------------------------------------
DoPart:
        MOVE.L    D5,D2
        ANDI.W    #$1FF,D2                      ; the offset of the mark in the block
        SUB.W     D2,D6                         ; the bytes from the mark to the end of the block
        CMP.L     D6,D7
        BCC.S     DoPart.sized
        MOVE.L    D7,D6                         ; the request ends before the block
DoPart.sized:
        MOVEA.L   ioBuffer(A0),A3
        ADDA.L    ioActCount(A0),A3             ; where the last part stopped
        BSR.S     UpdteCntPos                   ; this does not change D0
        MOVEM.L   D1/A0-A2,-(SP)
        MOVEA.L   A3,A0                         ; for a write: from the caller
        MOVEA.L   A5,A1                         ; to the block
        ADDA.W    D2,A1
        TST.B     D0
        BGT.S     DoPart.copy                   ; write
        BMI.S     DoPart.compare                ; compare
        EXG       A0,A1                         ; read: the other direction
DoPart.copy:
        MOVE.L    D6,D0
        MOVEA.L   JBlockMove,A2                 ; directly, not through the trap
        JSR       (A2)
DoPart.ok:
        MOVEQ     #0,D0
DoPart.exit:
        MOVEM.L   (SP)+,D1/A0-A2
        RTS
DoPart.compare:
        MOVEQ     #ioErr,D0                     ; the result if the loop finds a difference
        SUBQ.W    #1,D6
DoPart.nextByte:
        CMPM.B    (A0)+,(A1)+
        DBNE      D6,DoPart.nextByte
        BNE.S     DoPart.exit                   ; a difference
        BRA.S     DoPart.ok

;---------------------------------------------------------------------------------------------------
; MFSRd1stDB                                                                                $00C018
;
; Reads the first block of the directory of an MFS volume and prepares a loop through all of its
; blocks. MFSRdNxtDB gets the others. MFS has one flat directory in adjacent blocks. Thus a counter
; is sufficient to find the next one.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        D3.W  the number of the block
;        A5.L  the block in the cache
;        MaxDB  the number of the block after the directory
; Uses:  D0, D3, D6, A5
; Name:  Apple, MFSRFN1.a:70
; Apple: OS/HFS/MFSRFN1.a:70-79
;---------------------------------------------------------------------------------------------------
MFSRd1stDB:
        MOVE.W    vcbBlLn(A2),D0                ; the number of directory blocks
        MOVE.W    vcbDirSt(A2),D3               ; the first of them
        ADD.W     D3,D0
        MOVE.W    D0,MaxDB
        BRA.S     MFSDirRead

;---------------------------------------------------------------------------------------------------
; MFSRdNxtDB                                                                                $00C028
;
; Reads the next block of the directory of an MFS volume. The end of the directory gives dirFulErr.
; That is the correct error for a caller that looks for free space. A caller that looks for a name
; must change it.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
;        CurDB, MaxDB  the block of the last read and the end, from MFSRd1stDB
; Out:   D0.W, Z  the result code, or dirFulErr after the last block
;        D3.W  the number of the block
;        A5.L  the block in the cache
; Uses:  D0, D3, D6, A5
; Name:  Apple, MFSRFN1.a:85
; Apple: OS/HFS/MFSRFN1.a:85-91
;---------------------------------------------------------------------------------------------------
MFSRdNxtDB:
        MOVE.W    CurDB,D3
        ADDQ.W    #1,D3
        CMP.W     MaxDB,D3
        BCS.S     MFSDirRead                    ; a block of the directory: read it
        MOVEQ     #dirFulErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MFSDirRead                                                                                $00C038
;
; Gets a directory block of an MFS volume from the control cache, and records it as the current
; directory block. The instructions after the BSR are a subroutine for ReadBlock.
;
; In:    D3.W  the number of the block on the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Name:  Apple, MFSRFN1.a:96
; Apple: OS/HFS/MFSRFN1.a:96-100
;---------------------------------------------------------------------------------------------------
MFSDirRead:
        MOVE.W    D3,CurDB
        BSR.W     ReadBlock
        MOVEA.L   SysCtlCPtr,A1
        BRA.S     MFSMapR2

;---------------------------------------------------------------------------------------------------
; MFSVolRead                                                                                $00C046
;
; Gets a block of the master directory or of the block map of an MFS volume, from the volume cache.
; The BRA after the BSR is the start of a subroutine for ReadBlock.
;
; In:    D3.W  the number of the block on the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Name:  Apple, MFSRFN1.a:105
; Apple: OS/HFS/MFSRFN1.a:105-107
;---------------------------------------------------------------------------------------------------
MFSVolRead:
        BSR.W     ReadBlock
        BRA.S     MFSMapR1

;---------------------------------------------------------------------------------------------------
; MFSMapRead                                                                                $00C04C
;
; Gets a cache buffer for a block of the master directory or the block map of an MFS volume, but
; does not read the block. The caller writes a full new block into the buffer. The instructions
; after the BSR are a subroutine for ReadBlock, and the routines before this one share its end.
;
; In:    D3.W  the number of the block on the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the buffer in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Apple: OS/HFS/MFSRFN1.a:112-122
;---------------------------------------------------------------------------------------------------
MFSMapRead:
        BSR.W     ReadBlock
        MOVEQ     #kGBnoRead,D1
MFSMapR1:
        MOVEA.L   SysVolCPtr,A1
MFSMapR2:
        MOVEQ     #0,D2
        MOVE.W    D3,D2
        MOVE.W    vcbVRefNum(A2),D0             ; below 0: a block of the volume, not of a file
        RTS                                     ; to ReadBlock

;---------------------------------------------------------------------------------------------------
; FlushFile                                                                                 $00C060
;
; The _FlushFile trap: writes all changed data of an open file to the disk. It also puts the size
; and the date into the directory, but the cache can keep the directory blocks in memory
; (VFLUSHCACHE). It is a close that stops before the routine makes the FCB free.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:129-131
;---------------------------------------------------------------------------------------------------
FlushFile:
        BSR.W     FSQueue
        ST        FlushOnly                     ; FClose must not close
        BRA.S     FlCls1

;---------------------------------------------------------------------------------------------------
; FILECLOSE                                                                                 $00C06A
;
; The _Close call for a file. It only jumps through the vector JFileClose, and a patch can thus
; replace VFILECLOSE.
;
; In:    as VFILECLOSE
; Out:   as VFILECLOSE
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
;---------------------------------------------------------------------------------------------------
FILECLOSE:
        MOVE.L    JFileClose,-(SP)
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VFILECLOSE                                                                                $00C070
;
; The _Close call for a file. All the work is in FClose.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:229-239
;---------------------------------------------------------------------------------------------------
VFILECLOSE:
        BSR.W     FSQueue
        CLR.B     FlushOnly
FlCls1:
        BSR.W     RfNCall                       ; (A1,D1.W) = the FCB, A2 = the VCB
        BEQ.S     VFILECLOSE.close
        ; A file on an offline volume can close. Its data went to the disk when the volume went
        ; offline.
        CMPI.W    #volOffLinErr,D0
        BNE.S     VFILECLOSE.ClsExit
VFILECLOSE.close:
        BSR.S     FClose
VFILECLOSE.ClsExit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; FClose                                                                                    $00C08A
;
; Closes or flushes an open file, through the vector JFClose. A patch can thus replace VFCLOSE.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum: the offset of the FCB in the table
;        A2.L  the VCB
;        A6.L  the file system stack
;        FlushOnly  not 0 = flush, but do not close
; Out:   D0.W, Z  the result code
; Uses:  D0, and D6 for an MFS file
; Name:  Apple, TFSRFN2.a:292
;---------------------------------------------------------------------------------------------------
FClose:
        MOVE.L    JFClose,-(SP)                 ; the address of VFCLOSE (trap $A0B3), or of a patch
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VFCLOSE                                                                                   $00C090
;
; Closes a file, or only flushes it. If the file changed, the routine gives back the blocks after
; the physical end (HFS only). It also writes the size, the extents and the date into the directory.
; Then it writes the changed blocks in the cache. At the end it clears the FCB, also after most
; errors. On HFS, a changed resource fork of 128 bytes or more gets a copy of its catalog record in
; its first block. This copy helps a program that repairs a damaged disk (Technical Note 74). Thus
; do not put other data at the start of that fork.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum: the offset of the FCB in the table
;        A2.L  the VCB
;        A6.L  the file system stack
;        FlushOnly  not 0 = flush, but do not close
; Out:   D0.W, Z  the result code. The routine ignores an error of FlushCache
; Uses:  D0, and D6 for an MFS file
; Name:  ours, from Apple's map. FClose is the entry before it
; Apple: OS/HFS/TFSRFN2.a:296-530
;---------------------------------------------------------------------------------------------------
VFCLOSE:
        MOVE.L    (SP)+,-(A6)                   ; the stack must be empty while the disk works
        MOVEM.L   D1-D3/A0-A5,-(A6)
        BSR.W     TFSVCBTst
        BNE.W     VFCLOSE.MFSClose
        ; A file with a B-tree control block (BTCB) is a B-tree. First write the tree, or close it.
        ; This is only for the extents tree and the catalog (numbers 3 and 4). In the Mac II the
        ; condition of the branch is incorrect.
        TST.L     fcbBTCBPtr(A1,D1.W)
        BEQ.S     VFCLOSE.FClose3               ; not a B-tree
        CMPI.L    #fsUsrCNID,fcbFlNm(A1,D1.W)
        BCC.S     VFCLOSE.FClose3               ; a B-tree of the user: treat it as a usual file
        MOVE.W    D1,D0
        TST.B     FlushOnly
        BNE.S     VFCLOSE.flushTree
        JSR       BTClose(PC)                   ; this also writes the tree
        BRA.S     VFCLOSE.treeDone
VFCLOSE.flushTree:
        JSR       BTFlush(PC)
VFCLOSE.treeDone:
        BNE.W     VFCLOSE.fClsDn                ; an error: the file stays open
        ; No work on the directory or the cache for an offline volume, and none for the files with
        ; numbers below 16. These are parts of the volume itself, and the catalog has no record for
        ; them.
VFCLOSE.FClose3:
        MOVEQ     #0,D0
        TST.W     vcbDrvNum(A2)                 ; 0 = offline
        BEQ.W     VFCLOSE.FlDone
        CMPI.L    #fsUsrCNID,fcbFlNm(A1,D1.W)
        BCS.W     VFCLOSE.FlDone
        BCLR      #fcbModBit,fcbMdRByt(A1,D1.W)
        BEQ.W     VFCLOSE.FlFilBuf              ; the file did not change
        ; Give back the blocks after the physical end. The SE has code here to increase this end,
        ; but that code has no effect. This ROM and the source of 1994 do not have that code. The
        ; source of 1994 keeps the blocks if a second path to the same fork is open.
        ; A fault: this ROM does not look for a second path. The second FCB does not change, but the
        ;          last blocks of its extents are free. A different file can get these blocks. A
        ;          write through the second path then goes into that file, if it is after the
        ;          physical end. This needs shared access
        ;          for the 2 paths. The source of 1994 corrects this (FileMgrPatches.a:3961-4044).
        BSR.W     TstMod1                       ; is it possible to write to the file?
        BNE.S     VFCLOSE.updFlCat              ; no: only write the catalog record
        MOVE.L    fcbPLen(A1,D1.W),D3           ; D3 = the physical end
        MOVEQ     #0,D2                         ; 0 = free all blocks after D3
        JSR       TRUNCATEFILE(PC)
        BNE.W     VFCLOSE.FlFilBErr
        BCLR      #fcbModBit,fcbMdRByt(A1,D1.W) ; TRUNCATEFILE set it again
        ; Find the record of the file in the catalog.
VFCLOSE.updFlCat:
        MOVE.L    A1,-(A6)
        MOVE.L    fcbDirID(A1,D1.W),D0
        LEA       fcbCName(A1,D1.W),A0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       CMGETCN(PC)                   ; A0 = the key, A1 = the record, D2 = the hint
        MOVEA.L   A1,A5
        MOVEA.L   (A6)+,A1
        BNE.W     VFCLOSE.FlFilBErr             ; the MOVEAs do not change the flags
        ; Copy the first three extents to the fields of the correct fork.
        MOVEM.L   A0-A1,-(SP)
        LEA       fcbExtRec(A1,D1.W),A0
        LEA       filExtRec(A5),A3
        BTST      #fcbFlgRBit,fcbFlags(A1,D1.W) ; the resource fork?
        BEQ.S     VFCLOSE.extents
        LEA       filRExtRec(A5),A3
VFCLOSE.extents:
        MOVEA.L   A3,A1
        MOVEQ     #lenxdr,D0
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        ; Copy the start block and the sizes, set the date, and write the record.
        LEA       filStBlk(A5),A3
        BSR.W     UpDatFlNtry
        MOVE.L    Time,filMdDat(A5)             ; the date of this change
        JSR       CMUpdateCN(PC)
        BNE.S     VFCLOSE.FlFilBErr
        ; A resource fork of 128 bytes or more has a system area at offset 16. Put a copy of the
        ; catalog record there, from offset 48: name, Finder data, date of creation and the size of
        ; each fork.
        BTST      #fcbFlgRBit,fcbFlags(A1,D1.W)
        BEQ.S     VFCLOSE.FlFilBuf
        CMPI.L    #$80,fcbEOF(A1,D1.W)          ; is there space for the copy?
        BCS.S     VFCLOSE.FlFilBuf
        MOVEM.L   D1/A1,-(A6)
        MOVEA.L   A0,A3                         ; the key
        MOVEA.L   vcbBufAdr(A2),A1
        MOVE.W    D1,D0                         ; the refnum
        MOVEQ     #0,D1
        MOVEQ     #0,D2                         ; block 0 of the file
        JSR       GetBlock(PC)
        BNE.S     VFCLOSE.noCopy                ; the routine ignores this error
        MOVE.L    A0,-(SP)
        LEA       rhdCopy(A0),A1
        LEA       ckrCName(A3),A0
        MOVEQ     #$20,D0                       ; the name: a string of 31 characters
        _BlockMove
        MOVEQ     #$20,D0                       ; _BlockMove changed D0
        ADDA.L    D0,A1
        LEA       filFlags(A5),A0
        MOVEQ     #$12,D0                       ; the flags and the first Finder data
        _BlockMove
        MOVEQ     #$12,D0
        ADDA.L    D0,A1
        LEA       filFndrInfo(A5),A0
        MOVEQ     #$10,D0                       ; more Finder data
        _BlockMove
        MOVEQ     #$10,D0
        ADDA.L    D0,A1
        MOVE.L    filCrDat(A5),(A1)+
        MOVE.L    filLgLen(A5),(A1)+
        MOVE.L    filRLgLen(A5),(A1)+
        MOVEA.L   (SP)+,A0
        MOVEA.L   vcbBufAdr(A2),A1
        MOVEQ     #kRBdirty,D1                  ; the cache must write the block
        JSR       RelBlock(PC)
VFCLOSE.noCopy:
        MOVEM.L   (A6)+,D1/A1
VFCLOSE.FlFilBuf:
        MOVEQ     #0,D0                         ; no error until now
        ; Write the changed blocks of the file. If the file closes, the cache must also release the
        ; blocks, because another file can get this refnum.
VFCLOSE.FlFilBErr:
        MOVEM.L   D0-D1/A1,-(A6)
        MOVE.W    D1,D0                         ; the refnum
        MOVEQ     #0,D1                         ; keep the blocks
        TST.B     FlushOnly
        BNE.S     VFCLOSE.trashSet
        MOVEQ     #kFCtrash,D1
VFCLOSE.trashSet:
        MOVEA.L   vcbBufAdr(A2),A1
        JSR       FlushCache(PC)
        BSR.W     TFSVCBTst
        BEQ.S     VFCLOSE.restore
        BSR.W     MFSCtlFlush                   ; MFS: the directory blocks also, if only a small number of buffers is free or CacheFlag is not 0
VFCLOSE.restore:
        MOVEM.L   (A6)+,D0-D1/A1
        ; Clear the FCB. A file number of 0 makes it free.
VFCLOSE.FlDone:
        TST.B     FlushOnly
        BNE.S     VFCLOSE.fClsDn
        LEA       0(A1,D1.W),A3
        MOVEQ     #0,D2
        MOVE.W    FSFCBLen,D2                   ; the size of an FCB in bytes
        LSR.W     #1,D2                         ; in words
        SUBQ.W    #1,D2                         ; for the DBF
VFCLOSE.clear:
        CLR.W     (A3)+
        DBF       D2,VFCLOSE.clear
VFCLOSE.fClsDn:
        MOVEM.L   (A6)+,D1-D3/A0-A5
        MOVE.L    (A6)+,-(SP)                   ; the return address comes back
        TST.W     D0
        RTS
        ; For MFS, find the file in the directory block that Open recorded in the FCB, and write the
        ; new sizes there.
VFCLOSE.MFSClose:
        BCLR      #fcbModBit,fcbMdRByt(A1,D1.W)
        BEQ.S     VFCLOSE.FlFilBuf              ; the file did not change
        MOVE.W    fcbFlPos(A1,D1.W),D3          ; the block of the directory entry
        BSR.W     MFSDirRead
        BNE.S     VFCLOSE.FlFilBErr
        MOVEQ     #0,D0                         ; the first entry of the block
        MOVE.L    fcbFlNm(A1,D1.W),D3
VFCLOSE.entry:
        CMP.L     flFlNum(A5,D0.W),D3
        BEQ.S     VFCLOSE.found
        BSR.W     GtNxEntry                     ; D0 = the next entry
        BCS.S     VFCLOSE.entry
        MOVEQ     #fnfErr,D0                    ; no entry for this file
        BRA.S     VFCLOSE.FlFilBErr
VFCLOSE.found:
        LEA       flStBlk(A5,D0.W),A3
        BSR.S     UpDatFlNtry
        MOVE.L    Time,flMdDat(A5,D0.W)         ; the date of this change
        JSR       MarkA5Block(PC)               ; the cache must write the block
        BRA.W     VFCLOSE.FlFilBuf

;---------------------------------------------------------------------------------------------------
; UpDatFlNtry                                                                               $00C242
;
; Copies the start block, the logical size and the physical size from an FCB to the fields of its
; fork. In the catalog record, in the MFS directory entry and in the block of _GetFileInfo, the
; resource fork fields are 10 bytes after those of the data fork. Thus one routine is sufficient for
; the three.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum
;        A3.L  the field for the start block of the data fork
; Out:   none
; Uses:  D3, A3
; Apple: OS/HFS/TFSRFN2.a:535-547
;---------------------------------------------------------------------------------------------------
UpDatFlNtry:
        MOVE.L    A4,-(SP)
        LEA       fcbFlags(A1,D1.W),A4
        MOVE.W    (A4)+,D3
        LSL.W     #7,D3                         ; fcbFlgRBit to the carry
        BCC.S     UpDatFlNtry.copy              ; the data fork
        ADDA.W    #$A,A3                        ; to the fields of the resource fork
UpDatFlNtry.copy:
        MOVE.W    (A4)+,(A3)+                   ; fcbSBlk
        MOVE.L    (A4)+,(A3)+                   ; fcbEOF
        MOVE.L    (A4)+,(A3)+                   ; fcbPLen
        MOVEA.L   (SP)+,A4
        RTS

;---------------------------------------------------------------------------------------------------
; GetEOF                                                                                    $00C25C
;
; The _GetEOF trap: gives the logical size of an open file.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioLEOF  the logical size, if there is no error
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:567-574
;---------------------------------------------------------------------------------------------------
GetEOF:
        BSR.W     FSQueue
        BSR.S     RfNCall                       ; (A1,D1.W) = the FCB
        BNE.S     GetEOF.exit
        MOVE.L    fcbEOF(A1,D1.W),ioLEOF(A0)
GetEOF.exit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; RfNCall                                                                                   $00C26E
;
; Finds the FCB for a refnum, through a vector in low memory. The vector is an entry of the OS trap
; table. Thus the System can replace the routine. In the ROM, it is VRFNCALL.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   as VRFNCALL
; Uses:  D0-D2, A1, A2
; Name:  Apple, TFSRFN2.a:604
; Apple: OS/HFS/TFSRFN2.a:604-606
;---------------------------------------------------------------------------------------------------
RfNCall:
        MOVE.L    JRfNCall,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VRFNCALL                                                                                  $00C274
;
; Finds the FCB for the refnum in a parameter block, and makes sure that its volume is available.
; Almost each call on an open file starts here. A refnum is the offset of the FCB in the FCB table.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   D0.W, Z  0, rfNumErr, fnOpnErr, volOffLinErr, or extFSErr (the volume is of an external
;                 file system)
;        D1.L  the refnum
;        D2.L  the file number, only if the refnum is good
;        A1.L  the FCB table: (A1,D1.W) is the FCB
;        A2.L  the VCB, only if the refnum is good
;        ReqstVol  the VCB, also for an external file system
; Uses:  D0-D2, A1, A2
; Apple: OS/HFS/TFSRFN2.a:607-623
;---------------------------------------------------------------------------------------------------
VRFNCALL:
        MOVEA.L   FCBSPtr,A1
        MOVEQ     #0,D1
        MOVE.W    ioRefNum(A0),D1
        BSR.S     CkFileRfn
        BNE.S     VRFNCALL.exit                 ; D0 = the error
        MOVE.L    fcbFlNm(A1,D1.W),D2
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVE.L    A2,ReqstVol
        BSR.W     ExtOffLinCk
VRFNCALL.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CkFileRfn                                                                                 $00C296
;
; Examines a refnum before the code uses it as an offset. The FCB table starts with a word that has
; its length. Each FCB has the size in FSFCBLen, 94 bytes. Thus a good refnum is 2 more than a
; multiple of this size.
;
; In:    D1.W  the refnum
;        A1.L  the FCB table
; Out:   D0.L, Z  0, rfNumErr (not a refnum) or fnOpnErr (the FCB is free)
; Uses:  D0, D2
; Name:  Apple, TFSRFN2.a:627
; Apple: OS/HFS/TFSRFN2.a:627-644
;---------------------------------------------------------------------------------------------------
CkFileRfn:
        MOVEQ     #rfNumErr,D0
        MOVEQ     #0,D2
        MOVE.W    D1,D2
        DIVU.W    FSFCBLen,D2                   ; the size of an FCB
        SWAP      D2                            ; the remainder
        SUBQ.W    #2,D2
        BNE.S     CkFileRfn.exit
        CMP.W     (A1),D1                       ; after the end of the table?
        BCC.S     CkFileRfn.exit
        MOVEQ     #fnOpnErr,D0
        TST.L     fcbFlNm(A1,D1.W)              ; 0 = a free FCB
        BEQ.S     CkFileRfn.exit
        MOVEQ     #0,D0                         ; good
CkFileRfn.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TstMod                                                                                    $00C2B8
;
; Makes sure that the caller can write to an open file, through a vector in the OS trap table. In
; the ROM, the vector has the address of VTSTMOD.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   as VTSTMOD
; Uses:  D0-D2, A1, A2
; Name:  Apple, TFSRFN2.a:664
; Apple: OS/HFS/TFSRFN2.a:664-666
;---------------------------------------------------------------------------------------------------
TstMod:
        MOVE.L    JTstMod,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VTSTMOD                                                                                   $00C2BE
;
; Finds the FCB for a refnum and makes sure that the caller can write to the file. If the FCB is
; good, the routine continues in TstMod1.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   D0.W, Z  0, an error of VRFNCALL, or an error of TstMod1
;        D1, D2, A1, A2  as VRFNCALL
; Uses:  D0-D2, A1, A2
; Apple: OS/HFS/TFSRFN2.a:667-670
;---------------------------------------------------------------------------------------------------
VTSTMOD:
        BSR.S     RfNCall
        BNE.S     TMExit                        ; not a good refnum, or the volume is not available

;---------------------------------------------------------------------------------------------------
; TstMod1                                                                                   $00C2C2
;
; Makes sure that it is possible to write to an open file. The file must be open for write, and the
; volume must not have a lock. FClose uses this entry, because it has no parameter block.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum
;        A2.L  the VCB
; Out:   D0.W, Z  0, wrPermErr, or the lock error of CVFlgs (wPrErr or vLckdErr)
; Uses:  D0
; Name:  Apple, TFSRFN2.a:672
; Apple: OS/HFS/TFSRFN2.a:672-679
;---------------------------------------------------------------------------------------------------
TstMod1:
        MOVEQ     #wrPermErr,D0
        BTST      #fcbWrtBit,fcbMdRByt(A1,D1.W) ; open for write?
        BEQ.S     TMExit
        BSR.W     CVFlgs                        ; is there a lock on the volume?
TMExit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetFCBInfo                                                                                $00C2D4
;
; The _GetFCBInfo call: gives data about an open file. The caller selects the file with a refnum, or
; with an index to list all open files. If the file is on a volume of an external file system, the
; result is extFSErr. That system then gets the call.
;
; In:    A0.L  the parameter block: ioRefNum, ioVRefNum, ioFCBIndx, ioFileName (0 = no name wanted)
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioRefNum, ioFCBFlNm to ioFCBParID  the data of the FCB, and the name of the file at
;                                           ioFileName. For a file on an MFS volume, the name is
;                                           empty and ioFCBParID is 0
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:706-737
;---------------------------------------------------------------------------------------------------
GetFCBInfo:
        BSR.W     FSQueue
        BSR.S     FndFCB                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     GetFCBInfo.exit               ; no such open file, or no such volume
        MOVE.W    D1,ioRefNum(A0)               ; for a caller that gave an index
        LEA       0(A1,D1.W),A3
        MOVE.L    A0,-(SP)
        LEA       ioFCBFlNm(A0),A1
        MOVEA.L   A3,A0
        ; The first 20 bytes of an FCB have the same order as the fields of the parameter block.
        ; They are file number, flags, start block, logical size, physical size, mark.
        MOVEQ     #ioFIStILen,D0
        _BlockMove
        MOVEA.L   (SP)+,A0
        MOVE.W    vcbVRefNum(A2),ioFCBVRefNum(A0)
        MOVE.L    fcbClmpSize(A3),ioFCBClpSiz(A0)
        MOVE.L    fcbDirID(A3),ioFCBParID(A0)
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GetFCBInfo.noName             ; the caller wants no name
        MOVEA.L   D0,A1
        MOVE.L    A0,-(SP)
        LEA       fcbCName(A3),A0
        MOVEQ     #1,D0                         ; the length byte and the characters
        ADD.B     (A0),D0
        _BlockMove
        MOVEA.L   (SP)+,A0
GetFCBInfo.noName:
        MOVE.L    A2,ReqstVol                   ; an external file system finds its volume here
        MOVE.L    A3,D1                         ; and the address of the FCB in D1
        BSR.W     CkExtFS                       ; 0 or extFSErr
GetFCBInfo.exit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; FndFCB                                                                                    $00C328
;
; Finds the open file that _GetFCBInfo wants. An index counts only the files of one volume if the
; caller gives a volume. It does not count the extents tree and the catalog of HFS volumes. An odd
; refnum stops the system with an address error. The routine reads the VCB address from the FCB,
; also if CkFileRfn gives an error for the refnum.
;
; In:    A0.L  the parameter block: ioRefNum, ioVRefNum, ioFCBIndx (0 = use the refnum)
; Out:   D0.W, Z  0, rfNumErr, fnOpnErr (also: the index is too large), or nsvErr (no such volume)
;        D1.W  the refnum
;        A1.L  the FCB table
;        A2.L  the VCB, if there is no error
; Uses:  D0-D3, A1-A3, and what PMSPHook changes
; Apple: OS/HFS/TFSRFN2.a:739-781
;---------------------------------------------------------------------------------------------------
FndFCB:
        MOVEA.L   FCBSPtr,A1
        MOVE.W    ioRefNum(A0),D1
        MOVE.W    ioFCBIndx(A0),D0
        BEQ.S     FndFCB.found                  ; no index: use the refnum
        MOVEQ     #0,D2
        MOVE.W    ioVRefNum(A0),D2              ; 0 = files of all volumes
        BEQ.S     FndFCB.allVolumes
        MOVE.W    D2,D0
        BSR.W     DtrmV1                        ; A2 = the VCB for a volume, drive or working directory
        BNE.S     FndFCB.exit                   ; no such volume
        MOVE.L    A2,D2                         ; count only files on this volume
        MOVE.W    ioFCBIndx(A0),D0              ; the call changed D0
        ; Count the FCBs that are in use until the index is 0.
FndFCB.allVolumes:
        BSR.W     Gt1stFCB                      ; the first FCB
FndFCB.nextFCB:
        MOVE.L    fcbFlNm(A1,D1.W),D3
        BEQ.S     FndFCB.skip                   ; a free FCB
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        BSR.W     TFSVCBTst
        BNE.S     FndFCB.userFile               ; MFS: all file numbers are correct
        CMPI.L    #fsUsrCNID,D3                 ; HFS: below 16 are the control files of the volume
        BCS.S     FndFCB.skip
FndFCB.userFile:
        TST.L     D2
        BEQ.S     FndFCB.match                  ; all volumes
        CMP.L     fcbVPtr(A1,D1.W),D2
        BNE.S     FndFCB.skip
FndFCB.match:
        SUBQ.W    #1,D0
        BEQ.S     FndFCB.found
FndFCB.skip:
        BSR.W     GtNxtFCB                      ; the next FCB, carry = there is one
        BCS.S     FndFCB.nextFCB
        MOVEQ     #fnOpnErr,D0
        BRA.S     FndFCB.exit
FndFCB.found:
        BSR.W     CkFileRfn
        ; This instruction also operates with a bad refnum. An odd one gives an address error.
        MOVEA.L   fcbVPtr(A1,D1.W),A2
FndFCB.exit:
        TST.W     D0
        RTS
LockRng:
        ; The _LockRng and _UnlockRng calls (Apple: OS/HFS/TFSRFN2.a:804-823). On a local volume
        ; they lock no bytes: they only make sure that the file is open and give no error. For a
        ; volume of an external file system the result is extFSErr, and that system gets the call.
        ; In:   A0.L  the parameter block: ioRefNum. D1.W  the trap word
        ; Out:  D0.W  the result code, also in ioResult
        BSR.W     FSQueue
        BSR.W     RfNCall
        BNE.S     FndFCB.lockExit
        MOVEQ     #0,D0
FndFCB.lockExit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; toAlloc                                                                                   $00C39C
;
; Gives a file more space, for _Allocate and _AllocContig. The calls have the same code, and bit 9
; of the trap word shows the difference. An MFS volume ignores the bit.
;
; In:    D4.L  the number of bytes to add
;        A0.L  the parameter block: ioTrap
;        A1.L, D1.W  the FCB
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        D6.L  the number of bytes added
; Uses:  D0, D6
; Apple: OS/HFS/TFSRFN2.a:909-917
;---------------------------------------------------------------------------------------------------
toAlloc:
        MOVEQ     #0,D0                         ; no options: one piece first, then smaller pieces
        BSR.W     TFSVCBTst
        BNE.W     AllocSt                       ; MFS
        BSR.W     TFSBitTst                     ; bit 9 of the trap word
        BEQ.S     toAlloc.extend
        MOVEQ     #kEFContig,D0
toAlloc.extend:
        BRA.W     AllocTFS

;---------------------------------------------------------------------------------------------------
; FILEALLOC                                                                                 $00C3B2
;
; The _Allocate and _AllocContig calls: give an open file more space on the disk, but do not change
; its logical size. If the disk does not have all the space, the result is dskFulErr. _Allocate then
; keeps the space that it got. On an HFS volume it does not say how much: after an error from
; toAlloc, the routine does not write ioActCount and does not call AdjEOF.
;
; In:    A0.L  the parameter block: ioRefNum, ioReqCount
;        D1.W  the trap word: bit 9 set = the space must be in one piece
; Out:   D0.W  the result code, also in ioResult
;        ioActCount  the number of bytes added, a multiple of the allocation block size
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:919-944
;---------------------------------------------------------------------------------------------------
FILEALLOC:
        BSR.W     FSQueue
        BSR.W     TstMod                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     FILEALLOC.FAlExit             ; an error, for example the caller cannot write to the file
        MOVEQ     #0,D6                         ; no bytes added
        MOVE.L    ioReqCount(A0),D4
        BEQ.S     FILEALLOC.report
        ; With no free blocks, do not call toAlloc at all, for HFS or MFS. In Apple's source, this
        ; test is a repair for an error in the code for MFS.
        TST.W     vcbFreeBks(A2)
        BEQ.S     FILEALLOC.report              ; the disk is full
        BSR.S     toAlloc
        BNE.S     FILEALLOC.FAlExit
FILEALLOC.report:
        MOVE.L    D6,ioActCount(A0)
        BSR.S     AdjEOF                        ; give the size to the other FCBs of the file
        MOVEQ     #dskFulErr,D0
        CMP.L     ioReqCount(A0),D6             ; did the caller get all the bytes?
        BCS.S     FILEALLOC.FAlExit
        MOVEQ     #0,D0
FILEALLOC.FAlExit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; SETEOF                                                                                    $00C3E2
;
; The _SetEOF call: sets the logical size of an open file. A larger size gets more blocks, and a
; smaller size gives blocks back. Bit 9 of the trap word makes it the physical size. Then the
; logical size only changes if it is larger than the new size.
;
; In:    A0.L  the parameter block: ioRefNum, ioLEOF
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult. After dskFulErr the logical size is not changed
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:985-1057
;---------------------------------------------------------------------------------------------------
SETEOF:
        BSR.W     FSQueue
        BSR.W     TstMod                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     SETEOF.SEOFXit                ; an error, for example the caller cannot write to the file
        MOVE.L    ioLEOF(A0),D7
        MOVE.L    D7,D4
        SUB.L     fcbPLen(A1,D1.W),D4
        BHI.S     SETEOF.lngthnFil              ; more space is necessary
        BCS.S     SETEOF.shrtnFil               ; less space is sufficient
SEOFOK:
        ; The space is correct. Set the logical size, and move the mark back if it is after the new
        ; end.
        BSR.W     TFSBitTst                     ; bit 9 of the trap word
        BEQ.S     SETEOF.setEOF                 ; a logical size
        CMP.L     fcbEOF(A1,D1.W),D7
        BCC.S     SETEOF.done                   ; the logical size is in the new space
SETEOF.setEOF:
        MOVE.L    D7,fcbEOF(A1,D1.W)
        CMP.L     fcbCrPs(A1,D1.W),D7
        BCC.S     SETEOF.done
        MOVE.L    D7,fcbCrPs(A1,D1.W)           ; the mark was after the new end
SETEOF.done:
        BSR.S     AdjEOF                        ; give the size to the other FCBs of the file
        MOVEQ     #0,D0
SETEOF.SEOFXit:
        BRA.W     CmdDone
        ; Less space. For HFS, TRUNCATEFILE frees the blocks.
SETEOF.shrtnFil:
        BSR.W     TFSVolTst                     ; A2 = the VCB. HFS or MFS?
        BNE.S     MFSShrtnF                     ; MFS
        MOVE.L    D7,D4
        MOVE.L    D4,D3                         ; the new size
        ; This option frees full extents only. FClose frees the last blocks. A program that makes a
        ; file short and then long again does not make the disk do the work two times.
        MOVEQ     #kTFTrunExt,D2
        JSR       TRUNCATEFILE(PC)
        BNE.S     SETEOF.SEOFXit
ShrtnTrash:
        ; The cache can have changed blocks from the part that is free after this. Remove them,
        ; because another file can get these disk blocks. If the cache wrote them after that, the
        ; data of that file would be gone.
        MOVEM.L   D0-D2,-(A6)
        MOVE.W    D1,D0                         ; the refnum
        MOVE.L    fcbPLen(A1,D1.W),D1           ; from the new end
        MOVEQ     #-1,D2                        ; to the end of the file
        JSR       TrashBlocks(PC)
        MOVEM.L   (A6)+,D0-D2
        BRA.S     SEOFOK
SETEOF.lngthnFil:
        JSR       Alloc(PC)                     ; get D4 bytes, or give an error
        BNE.S     SETEOF.SEOFXit
        BRA.S     SEOFOK

;---------------------------------------------------------------------------------------------------
; AdjEOF                                                                                    $00C44C
;
; Gives the size of one FCB to all other FCBs of the same file, through a vector in the OS trap
; table. In the ROM, the vector has the address of VADJEOF.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum of the FCB with the new size
; Out:   none
; Uses:  none
; Name:  Apple, TFSRFN2.a:1081
; Apple: OS/HFS/TFSRFN2.a:1081-1083
;---------------------------------------------------------------------------------------------------
AdjEOF:
        MOVE.L    JAdjEOF,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VADJEOF                                                                                   $00C452
;
; Gives the size, the start block and the extents of one FCB to all FCBs that are open for the same
; fork of the same file. Each open has a different FCB, and a change through one of them must go to
; the others. It also marks the FCB as changed. Thus FClose writes the directory.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum of the FCB with the new size
; Out:   none
; Uses:  none
; Apple: OS/HFS/TFSRFN2.a:1084-1118
;---------------------------------------------------------------------------------------------------
VADJEOF:
        MOVEM.L   D0-D6/A0-A5,-(SP)
        ADDA.W    D1,A1
        MOVE.L    (A1)+,D2                      ; fcbFlNm
        BSET      #fcbModBit,(A1)               ; fcbMdRByt
        MOVE.W    (A1),D0                       ; fcbFlags
        ; One MOVEM gets fcbSBlk to D3, fcbEOF to D4, fcbPLen to D5, the mark to D6 and fcbVPtr to
        ; A2. The flags and the start block come as one long in D3.
        MOVEM.L   (A1)+,D3-D6/A2
        MOVE.W    D0,D6                         ; the mark is not necessary: keep the flags there
        LEA       fcbExtRec-fcbBfAdr(A1),A1     ; from fcbBfAdr to fcbExtRec
        MOVEM.L   (A1)+,A3-A5                   ; the three extents
        BSR.W     Gt1stMatch                    ; the first FCB with this file number and VCB
        BNE.S     VADJEOF.exit                  ; none
VADJEOF.nextFCB:
        LEA       fcbFlags(A1,D1.W),A0
        MOVE.W    (A0)+,D0
        EOR.W     D6,D0                         ; which flags are different?
        LSL.W     #7,D0                         ; fcbFlgRBit to the carry
        BCS.S     VADJEOF.otherFork             ; the other fork
        MOVE.W    D3,(A0)+                      ; fcbSBlk
        MOVE.L    D4,(A0)+                      ; fcbEOF
        MOVE.L    D5,(A0)+                      ; fcbPLen
        ; MOVEM to memory has no (A0)+ form. Thus A0 goes to the end of the extents, and the MOVEM
        ; goes down from there.
        LEA       fcbExtRec+lenxdr-fcbCrPs(A0),A0
        MOVEM.L   A3-A5,-(A0)
VADJEOF.otherFork:
        BSR.W     GtNxtMatch
        BEQ.S     VADJEOF.nextFCB
VADJEOF.exit:
        MOVEM.L   (SP)+,D0-D6/A0-A5
        RTS
MFSShrtnF:
        ; The part of SETEOF that makes an MFS file shorter (Apple: OS/HFS/MFSRFN2.a:31-57). It
        ; follows the chain of blocks in the block map to the new last block, marks that block as
        ; the end, and frees the others.
        ; In:   D7.L = the new size, logical or physical. A1, D1.W = the FCB. A2 = the VCB
        MOVEQ     #0,D6                         ; the new physical size
        MOVE.W    fcbSBlk(A1,D1.W),D3
        MOVE.L    vcbAlBlkSiz(A2),D2
        MOVE.L    D7,D4
        BNE.S     VADJEOF.count                 ; the file keeps some blocks
        CLR.W     fcbSBlk(A1,D1.W)              ; size 0: free the full chain
        BRA.S     VADJEOF.free
VADJEOF.nextBlock:
        MOVE.W    D5,D3
VADJEOF.count:
        ADD.L     D2,D6                         ; one more block for the file
        BSR.W     GtNxBlk                       ; D5 = the block after D3
        SUB.L     D2,D4
        BHI.S     VADJEOF.nextBlock             ; the new end is not in this block
        CMP.L     fcbPLen(A1,D1.W),D6           ; does the file have more blocks than that?
        BCC.W     SEOFOK                        ; no: keep the space
        MOVE.W    D5,-(SP)                      ; the first block to free
        MOVEQ     #1,D5                         ; 1 = the last block of a file
        BSR.W     SubMrk
        MOVE.W    (SP)+,D3
VADJEOF.free:
        BSR.W     DAlBlks
        MOVE.L    D6,fcbPLen(A1,D1.W)
        MOVE.L    D6,D4                         ; not necessary: no code after this uses D4
        BRA.W     ShrtnTrash

;---------------------------------------------------------------------------------------------------
; Alloc                                                                                     $00C4DA
;
; Gives a file more space: all of the bytes, or none and dskFulErr. FILEWRITE and SETEOF use it. An
; MFS file goes to MFSAlloc. An HFS file can keep a part of the space if the extents tree
; gets an error or more blocks during the call.
;
; In:    D4.L  the number of bytes to add
;        A1.L, D1.W  the FCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        D6.L  the number of bytes added
;        A2.L  the VCB
; Uses:  D0, D6, A2
; Name:  Apple, TFSRFN3.a:82
; Apple: OS/HFS/TFSRFN3.a:82-94
;---------------------------------------------------------------------------------------------------
Alloc:
        BSR.W     TFSVolTst                     ; A2 = the VCB. HFS or MFS?
        BNE.W     MFSAlloc
        MOVEQ     #kEFAll,D0
AllocTFS:
        ; toAlloc enters here with its own options in D0. D3 of the caller and the return address go
        ; to the file system stack, because the stack must be empty while the disk works.
        MOVE.L    (SP)+,-(A6)
        MOVE.L    D3,-(A6)
        MOVE.W    D0,D3                         ; the options
        JSR       EXTENDFILE(PC)
        MOVE.L    (A6)+,D3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; Lg2Phys                                                                                   $00C4F6
;
; Finds the disk blocks for a position in a file, through a vector in the OS trap table. In the ROM,
; the vector has the address of VLG2PHYS.
;
; In:    as VLG2PHYS
; Out:   as VLG2PHYS
; Uses:  D0, D3, D6, A2
; Apple: OS/HFS/MFSRFN3.a:58-64
;---------------------------------------------------------------------------------------------------
Lg2Phys:
        MOVE.L    JLg2Phys,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VLG2PHYS                                                                                  $00C4FC
;
; Finds where a part of a file is on the disk, and how many bytes after that are adjacent. The cache
; then moves them in one disk operation. For HFS this is MapFBlock. For MFS the routine here follows
; the chain in the block map. The MFS code calculates disk block numbers as words. Thus a volume can
; have at most 65535 blocks of 512 bytes.
;
; In:    A1.L, D1.W  the FCB
;        D4.L  the number of bytes wanted, a multiple of 512 and not 0
;        D5.L  the position in the file, a multiple of 512
; Out:   D0.W  MFS: 0, or fxRangeErr if the blocks are not in the file area. HFS: as VMAPFBLOCK
;        D3.L  the first disk block
;        D6.L  the number of adjacent bytes, at most D4
;        A2.L  the VCB
; Uses:  D0, D3, D6, A2
; Apple: OS/HFS/MFSRFN3.a:65-156
;---------------------------------------------------------------------------------------------------
VLG2PHYS:
        BSR.W     TFSVolTst                     ; A2 = the VCB
        BNE.S     VLG2PHYS.mfs                  ; MFS
        JMP       MapFBlock(PC)
        ; MFS. Change the numbers of bytes to numbers of 512-byte blocks.
VLG2PHYS.mfs:
        MOVEM.L   D1-D2/D4-D5/D7,-(SP)
        MOVE.L    vcbAlBlkSiz(A2),D7
        MOVE.W    fcbSBlk(A1,D1.W),D3
        ADD.L     D5,D4
        SUBQ.L    #1,D4                         ; the last byte that the caller wants
        MOVEQ     #9,D1
        MOVEQ     #0,D6
        LSR.L     D1,D4                         ; D4 = the block of the last byte
        LSR.L     D1,D7                         ; D7 = blocks in an allocation block
        MOVE.L    D5,D2
        LSR.L     D1,D2                         ; D2 = the block of the first byte
        BRA.S     VLG2PHYS.test
        ; Follow the chain to the allocation block of the first byte.
VLG2PHYS.nextLink:
        BSR.S     GtNxBlk
        MOVE.W    D5,D3
        SUB.W     D7,D4
        SUB.W     D7,D2
VLG2PHYS.test:
        CMP.W     D7,D2
        BCC.S     VLG2PHYS.nextLink
        ; The disk block = (allocation block - 2) * D7 + D2 + the start of the file area. The first
        ; allocation block is number 2.
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    D7,D0
        ADD.W     D2,D0
        ADD.W     vcbAlBlSt(A2),D0
        MOVE.L    D0,-(SP)
        ; Add allocation blocks while the next link is the next block on the disk.
VLG2PHYS.L2PPrt2:
        MOVE.W    D7,D0
        SUB.W     D2,D0                         ; the blocks from D2 to the end of this allocation block
        ADD.W     D0,D6
        ; The test is accurate only if D2 is 0 at the start. If not, D4 stays too large by D2, and
        ; the loop can add 1 allocation block too many. The limit to D4 at the end corrects D6. The
        ; source of 1994 has the same code.
        SUB.W     D0,D4
        BMI.S     VLG2PHYS.range                ; the last byte is in this one
        BSR.S     GtNxBlk
        MOVEQ     #0,D2                         ; use the next one from its start
        ADDQ.W    #1,D3
        CMP.W     D3,D5
        BEQ.S     VLG2PHYS.L2PPrt2              ; adjacent
        ; Make sure that all blocks are in the file area. Apple's source gives the reason: an
        ; incorrect block number can destroy a disk.
VLG2PHYS.range:
        MOVE.L    (SP)+,D3
        MOVE.W    D3,D0
        ADD.W     D6,D0
        MOVE.W    vcbAlBlSt(A2),D4
        MULU.W    vcbNmAlBlks(A2),D7
        ADD.W     D4,D7                         ; the block after the file area
        CMP.W     D7,D0
        BHI.S     VLG2PHYS.bad
        CMP.W     D4,D3
        BCS.S     VLG2PHYS.bad                  ; before the file area: the directory is there
        ASL.L     D1,D6                         ; blocks to bytes
        MOVEM.L   (SP)+,D1-D2/D4-D5/D7
        CMP.L     D4,D6
        BLS.S     VLG2PHYS.ok
        MOVE.L    D4,D6                         ; not more than the caller wants
VLG2PHYS.ok:
        MOVEQ     #0,D0
        RTS
VLG2PHYS.bad:
        MOVEM.L   (SP)+,D1-D2/D4-D5/D7
        MOVE.W    #fxRangeErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GtNxBlk                                                                                   $00C584
;
; Gets the link of an allocation block from the block map of an MFS volume. The link is the next
; block of the same file, 1 for the last block of a file, or 0 for a free block. Each link has 12
; bits. Thus 3 bytes have 2 links.
;
; In:    D3.W  the allocation block, 2 or more
;        A2.L  the VCB
; Out:   D5.W, Z  the link. The high word of D5 has no meaning
; Uses:  D5
; Apple: OS/HFS/MFSRFN3.a:179-196
;---------------------------------------------------------------------------------------------------
GtNxBlk:
        MOVEM.L   D0/A2,-(SP)
        MOVEA.L   vcbMAdr(A2),A2                ; the block map in memory
        MOVE.W    D3,D0
        SUBQ.W    #2,D0                         ; the map starts with block 2
        MULU.W    #btsPrBlk,D0                  ; the position of the link in bits
        ; The rotate divides by 16. The word number stays in the low word, and the remainder goes to
        ; the top 4 bits.
        ROR.L     #4,D0
        ASL.W     #1,D0                         ; the byte offset of the word
        MOVE.L    0(A2,D0.W),D5                 ; the link is in this long
        CLR.W     D0
        ROL.L     #4,D0                         ; the remainder: 0, 4, 8 or 12
        ADDI.W    #$C,D0                        ; turn left: the link comes to the low 12 bits
        ROL.L     D0,D5
        ANDI.W    #$FFF,D5
        MOVEM.L   (SP)+,D0/A2
        RTS
MFSAlloc:
        ; MFSAlloc (Apple: OS/HFS/MFSRFN3.a:226-305) adds allocation blocks to an MFS file. It gives
        ; all the bytes or none.
        ; AllocSt, the entry of FILEALLOC, gives as much as the disk has.
        ; In:   D4.L = the number of bytes to add. A1, D1.W = the FCB. A2 = the VCB
        ; Out:  D0.L, Z = 0 or dskFulErr. D6.L = the number of bytes added. After dskFulErr, D6 is
        ; the free space, and the file does not change
        MOVE.L    D4,D0                         ; all bytes are necessary
AllocSt:
        MOVEM.L   D1-D5/D7-A3,-(SP)             ; D0 = the smallest number of bytes that is good
        MOVE.L    vcbAlBlkSiz(A2),D7
        MOVE.L    D7,D6
        MULU.W    vcbFreeBks(A2),D6             ; D6 = the free bytes on the volume
        CMP.L     D6,D4
        BLS.S     GtNxBlk.enough
        MOVE.L    D6,D4                         ; only as much as the disk has
GtNxBlk.enough:
        CMP.L     D0,D4
        BCC.S     GtNxBlk.FigEndBlk
        MOVEQ     #dskFulErr,D0
GtNxBlk.AllocXit:
        MOVEM.L   (SP)+,D1-D5/D7-A3
        RTS
        ; Find the last block of the file. A file with no blocks gets its first one.
GtNxBlk.FigEndBlk:
        MOVE.L    fcbPLen(A1,D1.W),D2
        MOVEQ     #0,D6                         ; bytes added
        MOVE.W    fcbSBlk(A1,D1.W),D3
        BNE.S     GtNxBlk.follow
        BSR.S     GetFreeBk                     ; D5 = a free block
        MOVE.W    D5,fcbSBlk(A1,D1.W)
        MOVE.W    D5,D3
        MOVEQ     #1,D5                         ; 1 = the last block of a file
        BSR.W     SubMrk
        BRA.S     GtNxBlk.AlCkDone
GtNxBlk.nextLink:
        MOVE.W    D5,D3
GtNxBlk.follow:
        BSR.S     GtNxBlk
        CMPI.W    #1,D5                         ; the last block?
        BNE.S     GtNxBlk.nextLink
        ; Add one block. The block directly after the last one is best. If it is not free, look for
        ; a large free area.
GtNxBlk.AlNxtBlk:
        CMP.W     vcbNmAlBlks(A2),D3
        BHI.S     GtNxBlk.AlNtAtEnd             ; the last block of the volume
        ADDQ.W    #1,D3
        BSR.S     GtNxBlk                       ; D5 = the link of the block after it
        SUBQ.W    #1,D3
        TST.W     D5
        BNE.S     GtNxBlk.AlNtAtEnd             ; not free
        MOVE.W    D3,D5
        ADDQ.W    #1,D5
GtNxBlk.AlLinkIn:
        BSR.W     SubMrk                        ; the last block points to the new one
        MOVE.W    D5,D3
        MOVEQ     #1,D5                         ; and the new one is the last
        BSR.S     SubMrk
GtNxBlk.AlCkDone:
        ADD.L     D7,D6                         ; the file has one block more
        ADD.L     D7,D2
        SUBQ.W    #1,vcbFreeBks(A2)
        CMP.L     D6,D4
        BHI.S     GtNxBlk.AlNxtBlk              ; not sufficient
        MOVE.L    D2,fcbPLen(A1,D1.W)
        BSR.W     MarkVCB                       ; the volume must go to the disk
        MOVEQ     #0,D0
        BRA.S     GtNxBlk.AllocXit
GtNxBlk.AlNtAtEnd:
        BSR.S     GetFreeBk                     ; find a free block
        BRA.S     GtNxBlk.AlLinkIn

;---------------------------------------------------------------------------------------------------
; GetFreeBk                                                                                 $00C632
;
; Looks for a free area in the block map of an MFS volume, and gives its first block. It selects the
; first area that is sufficient for the bytes that are still necessary, but not less than one clump.
; If no area is sufficient, it selects the largest.
;
; In:    D4.L  the number of bytes to add to the file
;        D6.L  the number of bytes added before this call
;        D7.L  the size of an allocation block in bytes
;        A2.L  the VCB
; Out:   D5.L  the first block of the area, or 0 if no block is free
; Uses:  D5
; Apple: OS/HFS/MFSRFN3.a:310-367
;---------------------------------------------------------------------------------------------------
GetFreeBk:
        MOVEM.L   D0-D4/D6/A1/A3,-(SP)
        SUB.L     D6,D4
        CMP.L     vcbClpSiz(A2),D4
        BCC.S     GetFreeBk.sized
        MOVE.L    vcbClpSiz(A2),D4
GetFreeBk.sized:
        MOVEA.L   vcbMAdr(A2),A1
        MOVEA.W   vcbNmAlBlks(A2),A3
        ADDQ.W    #1,A3                         ; the last block: the numbers start at 2
        MOVEQ     #0,D5                         ; bit 0: link A or link B
        MOVEQ     #2,D0                         ; the block
        MOVEQ     #2,D2                         ; the start of this area
        MOVEQ     #0,D3                         ; the size of this area in bytes
        MOVEQ     #0,D6                         ; the size of the largest area
        CLR.W     -(SP)                         ; the start of the largest area
        ; The 3 bytes of 2 links are AA AB BB. For link A, A1 stays at the middle byte. Link B uses
        ; it again.
GetFreeBk.Scan4Free:
        MOVE.B    (A1)+,D1
        LSL.W     #8,D1
        BCHG      #0,D5
        BNE.S     GetFreeBk.linkB               ; link B
        MOVE.B    (A1),D1
        LSR.W     #4,D1
        BRA.S     GetFreeBk.test                ; the shift sets Z for the test
GetFreeBk.linkB:
        MOVE.B    (A1)+,D1
        ANDI.W    #$FFF,D1                      ; remove the 4 bits of link A
GetFreeBk.test:
        BNE.S     GetFreeBk.NotFree             ; not 0: the block is in use
        ADD.L     D7,D3
        CMP.L     D6,D3
        BLS.S     GetFreeBk.free
        MOVE.L    D3,D6                         ; the largest area found
        MOVE.W    D2,(SP)
        CMP.L     D4,D3
        BCC.S     GetFreeBk.GtFreeXit           ; sufficient: stop
GetFreeBk.free:
        ADDQ.W    #1,D0
        BRA.S     GetFreeBk.NF1
GetFreeBk.NotFree:
        ADDQ.W    #1,D0
        MOVE.W    D0,D2                         ; a new area can start after this block
        MOVEQ     #0,D3
GetFreeBk.NF1:
        CMP.W     A3,D0                         ; are there more blocks?
        BLS.S     GetFreeBk.Scan4Free
GetFreeBk.GtFreeXit:
        MOVE.W    (SP)+,D5
        MOVEM.L   (SP)+,D0-D4/D6/A1/A3
        RTS

;---------------------------------------------------------------------------------------------------
; SubMrk                                                                                    $00C694
;
; Writes the link of an allocation block in the block map of an MFS volume. It changes only the map
; in memory. The caller must mark the volume as changed.
;
; In:    D3.W  the allocation block, 2 or more
;        D5.W  the new link: the next block, 1 = the last block of the file, 0 = free
;        A2.L  the VCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/MFSRFN3.a:388-412
;---------------------------------------------------------------------------------------------------
SubMrk:
        MOVEM.L   D0/D6/A2,-(SP)
        MOVEA.L   vcbMAdr(A2),A2                ; the block map in memory
        MOVE.W    D3,D0
        SUBQ.W    #2,D0                         ; the map starts with block 2
        MULU.W    #btsPrBlk,D0                  ; the position of the link in bits
        ; As in GtNxBlk: the word number goes to the low word, and the remainder to the top 4 bits.
        ROR.L     #4,D0
        ASL.W     #1,D0                         ; the byte offset of the word
        MOVE.L    0(A2,D0.W),D6                 ; the link is in this long
        ; SWAP keeps the offset for the write. The remainder comes down to bits 0-3.
        SWAP      D0
        LSR.W     #8,D0
        LSR.W     #4,D0
        ADDI.W    #$C,D0
        ROL.L     D0,D6                         ; turn left: the link comes to the low 12 bits
        ANDI.W    #$F000,D6
        OR.W      D5,D6
        ROR.L     D0,D6                         ; turn back
        SWAP      D0
        MOVE.L    D6,0(A2,D0.W)
        MOVEM.L   (SP)+,D0/D6/A2
        RTS

;---------------------------------------------------------------------------------------------------
; DAlBlks                                                                                   $00C6CC
;
; Frees a chain of allocation blocks of an MFS volume: the end of a file that becomes shorter, or a
; file that the caller deletes. It changes only the block map in memory. The data on the disk stay
; until a new file uses the blocks.
;
; In:    D3.W  the first block of the chain, or 0 for no blocks
;        A2.L  the VCB
; Out:   vcbFreeBks  plus the number of blocks
; Uses:  D3, D5
; Apple: OS/HFS/MFSRFN3.a:439-456
;---------------------------------------------------------------------------------------------------
DAlBlks:
        TST.W     D3
        BEQ.S     DAlBlks.DAlDone               ; a file with no blocks
DAlBlks.next:
        BSR.W     GtNxBlk                       ; D5 = the block after this one
        MOVE.W    D5,-(SP)
        CLR.W     D5                            ; 0 = free
        BSR.S     SubMrk
        ADDQ.W    #1,vcbFreeBks(A2)
        MOVE.W    (SP)+,D3
        CMPI.W    #1,D3                         ; was it the last block of the file?
        BNE.S     DAlBlks.next
        BSR.W     MarkVCB                       ; the volume must go to the disk
DAlBlks.DAlDone:
        RTS
