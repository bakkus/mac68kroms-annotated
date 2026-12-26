; 004838-TFSVOL.s
; File system: volumes and working directories (OS/HFS/TFSVOL.a, MFSVOL.a)
; $004838-$005A8C
;
; This module mounts, flushes and ejects volumes. It also finds the volume of each call from a name
; or a number. It has the calls for the default volume and for working directories. Read the start
; of 0044AE-TFS.s first: it tells about the full file system and the records VCB, FCB and WDCB.
;
; MOUNT. MountVolOnce does these steps for the disk in a drive:
;
;     1.  Make a new VCB in the system heap. Its number is the first free one from -1 down.
;     2.  Read the MDB, which is block 2 of the disk, and copy it to the VCB.
;     3.  HFS: make an FCB for each of the 2 B*-trees and open them (AccessBT).
;         MFS: read the block map into the system heap, and do a check of all files.
;     4.  HFS: if the bit vcbAtVOK is 0, examine the full catalog, and correct the bitmap and the
;         counts.
;     5.  Look for an offline volume that is the same disk.
;     6.  HFS: write the MDB with the bit vcbAtVOK at 0, if the disk is not locked.
;
; For HFS, _Eject, _OffLine and _UnmountVol set vcbAtVOK to 1 on the disk, if the volume has no
; lock. If the computer stops before that, the bit is 0, and the next mount does step 4. In step 5,
; the signature, the name, the date when the volume was made, and the open files must agree. Then
; the VCB of the offline volume gets the new data and stays, because FCBs and WDCBs point to it. The
; routine releases the new VCB. If there is no memory for it or no FCB, MOUNTVOL sets a different
; volume offline and tries again.
;
; ONLINE, OFFLINE, EJECTED. These fields of the VCB tell where the disk is:
;
;                               vcbDrvNum ($48)     vcbDRefNum ($4A)
;     online                    the drive           the driver
;     offline, disk in drive    0                   the drive, as a negative number
;     ejected                   0                   the drive, as a positive number
;
; Eject1 does the work of _Eject and _OffLine. It writes all data and makes the buffers in the
; caches empty. It releases the FCBs of the 2 trees, or the MFS block map. The VCB, the WDCBs and
; the FCBs of open files stay. A call that must have the disk then gets volOffLinErr, and DSHook in
; 0044AE-TFS.s mounts the disk again. But _UnmountVol closes the files and releases the VCB also.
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
; WHERE TO START. Read MountVolOnce, then Eject1 and FLUSHVOL with FlushBuffers, and then VDTRMV3.
;
; FAULTS. MOUNTVOL, MountVolOnce, DsposFCBs, OFFLINE, FlushBuffers, Eject1, UnMountVol, VDTRMV3,
; SetVolInfo and CkFilLen have faults.

;---------------------------------------------------------------------------------------------------
; MakeStkPB                                                                                 $004838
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
; MOUNTVOL                                                                                  $00484A
;
; The MountVol trap. If there is no memory for the VCB or the MFS map, or no free FCB, it sets a
; different volume offline and tries again. It stops when all volumes of this system are offline.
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
; MountVolOnce                                                                              $00489A
;
; Tries to mount the volume in a drive. It makes a VCB, reads the master directory block (MDB) and
; opens the extents tree and the catalog tree. The source by Apple calls an HFS volume "TFS"
; (Turbo). If the last unmount was not correct, the routine examines the full catalog and corrects
; the counts in the VCB. This is slow. At the end it looks for the same volume in the list of
; offline volumes. If it finds it, the previous VCB gets the new data and stays in use, because open
; files point to it.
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
        ; complete. The code from here runs as the call at the start of the queue, started by FSAsync
        ; or by the CmdDone of an earlier call. It does not return, but ends at $0043A0.
        BSR.W     FSQueueSync                   ; wait for the calls before this one
        ST        NewMount                      ; a new volume, until we know better
MountVolOnce.start:
        MOVEQ     #paramErr,D0
        MOVE.W    ioDrvNum(A0),D2
        BLE.S     MountVolOnce.error            ; not a drive number
        MOVE.W    D2,D0
        BSR.W     GetVCBDrv                     ; is there a volume for this drive?
        BNE.S     MountVolOnce.newVCB           ; no
        TST.W     vcbDrvNum(A2)
        BEQ.S     MountVolOnce.newVCB           ; yes, but offline: possibly a remount
        MOVEQ     #volOnLinErr,D0               ; the volume is online
MountVolOnce.error:
        BRA.W     MountVolOnce.finish           ; D0 = the error
        ; Make a new VCB in the system heap. If the volume is not new, the code releases it at the
        ; end.
MountVolOnce.newVCB:
        BSR.W     FindDrive                     ; D1 = reference number of the disk driver
        BNE.S     MountVolOnce.error            ; no such drive, or an external file system
        MOVEA.L   A0,A2                         ; keep the parameter block
        MOVE.L    #vcbLength,D0
        _NewPtrSysClear
        BNE.S     MountVolOnce.error            ; no memory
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
        JSR       Enqueue(PC)                   ; put the VCB at the end of the queue
        EXG       A0,A2                         ; A2 = the VCB from here
        MOVE.W    D2,vcbDrvNum(A2)
        MOVE.W    D1,vcbDRefNum(A2)
        MOVEA.L   SysVolCPtr,A1                 ; all volumes use one cache
        MOVE.L    A1,vcbBufAdr(A2)
        ; Find a free volume reference number: start at -1 and count down.
        MOVEQ     #0,D0
MountVolOnce.nextRef:
        SUBQ.W    #1,D0
        MOVEM.L   D0/A2,-(SP)
        BSR.W     GetVCBRfn                     ; does a volume have this number?
        MOVEM.L   (SP)+,D0/A2
        BEQ.S     MountVolOnce.nextRef          ; yes: try the next number
        MOVE.W    D0,vcbVRefNum(A2)
        CMPA.L    DefVCBPtr,A2
        BNE.S     MountVolOnce.readMDB          ; not the default volume
        MOVE.W    D0,DefVRefNum
        ; Read the MDB, block 2 of the disk.
MountVolOnce.readMDB:
        MOVEQ     #0,D1                         ; no flags
        MOVEQ     #2,D2
        JSR       GetBlock(PC)                  ; A0 = the cache buffer
        BNE.W     MountVolOnce.freeVCB          ; disk error
        MOVEA.L   A0,A5                         ; A5 = the MDB in the buffer
        ; Release the buffer and make it empty. A buffer knows its volume only by the address of the
        ; VCB, and a later VCB can get the same address. The data stays in memory until the next
        ; block comes, and the code continues to read it there.
        MOVEQ     #kRBtrash,D1                  ; make the buffer empty and do not write it
        JSR       RelBlock(PC)
        CMPI.W    #$4244,(A5)                   ; "BD": HFS
        BEQ.S     MountVolOnce.known
        MOVEQ     #noMacDskErr,D0
        CMPI.W    #-$2D29,(A5)                  ; $D2D7: the first file system, MFS
        BNE.W     MountVolOnce.freeVCB          ; a disk of a different system
        ; The allocation block size must not be 0, and 512 must divide it fully.
MountVolOnce.known:
        MOVEQ     #badMDBErr,D0
        MOVE.L    drAlBlkSiz(A5),D1
        BEQ.W     MountFreeBlocks
        ANDI.W    #$1FF,D1
        BNE.W     MountFreeBlocks
        LEA       vcbDInfoSt(A2),A1
        MOVEQ     #vcbDILen,D0
        _BlockMove                              ; copy the part that MFS and HFS have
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
        BNE.W     MountVolOnce.freeFCBs         ; too many files open
        MOVE.W    D1,vcbXTRef(A2)
        MOVE.L    drXTFlSize(A5),fcbEOF(A1,D1.W)
        MOVE.L    drXTFlSize(A5),fcbPLen(A1,D1.W)
        MOVEQ     #$C,D0
        LEA       drXTExtRec(A5),A0
        LEA       fcbExtRec(A1,D1.W),A1
        _BlockMove
        BSR.W     FindFCB                       ; the catalog
        BNE.W     MountVolOnce.freeFCBs         ; too many files open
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
        BNE.W     MountVolOnce.damaged          ; damaged, no memory or a disk error: all give badMDBErr
        MOVE.W    vcbCTRef(A2),D0
        MOVEQ     #fsCTCNID,D1
        MOVE.L    vcbCTClpSiz(A2),D2
        MOVEA.L   vcbCtlBuf(A2),A1
        LEA       CMKeyCmp(PC),A3
        BSR.W     AccessBT
        BNE.W     MountVolOnce.damaged          ; damaged, no memory or a disk error: all give badMDBErr
        ; The bit vcbAtVOK in the MDB is 1 only after a correct unmount. If it is 0, the computer
        ; stopped with the volume in use: examine it.
        BCLR      #vcbAtVOK,vcbAtrb(A2)
        BEQ.W     MountVolOnce.examine          ; 0: do the slow test
CheckRemount:
        ; Is this an offline volume that comes back? Compare with all other VCBs. The code for MFS
        ; volumes also continues here.
        MOVE.L    VCBQHdr+qHead,D0
MountVolOnce.nextVCB:
        BEQ.W     MountVolOnce.ok               ; none: a new volume
        MOVEA.L   D0,A4                         ; A4 = a VCB, A2 = the new VCB
        CMPA.L    A4,A2
        BEQ.S     MountVolOnce.notSame          ; the new VCB itself
        MOVE.W    vcbSigWord(A4),D0
        CMP.W     vcbSigWord(A2),D0
        BNE.S     MountVolOnce.notSame          ; a different file system
        MOVE.L    vcbCrDate(A4),D0
        CMP.L     vcbCrDate(A2),D0
        BNE.S     MountVolOnce.notSame          ; a different creation date
        LEA       vcbVN(A4),A1
        LEA       vcbVN(A2),A3
        ; The compare includes the characters after the end of a short name.
        MOVEQ     #$D,D0                        ; 14 words: the length and 27 characters of the name
MountVolOnce.compare:
        CMPM.W    (A1)+,(A3)+
        DBNE      D0,MountVolOnce.compare
        BNE.S     MountVolOnce.notSame          ; a different name
        ; A1 is behind the name. The next field is vcbDrvNum: 0 = the volume is offline.
        TST.W     (A1)
        BEQ.S     MountVolOnce.sameName         ; offline: the same disk, if the files agree
MountVolOnce.notSame:
        MOVE.L    qLink(A4),D0
        BRA.S     MountVolOnce.nextVCB
        ; Each open file of the offline volume must be on this disk, with the same length. If not,
        ; the contents of the disk changed while it was away, and the open files are not safe.
MountVolOnce.sameName:
        BSR.W     Gt1stFCB                      ; A1 and D1 = the first FCB
MountVolOnce.nextFile:
        CMPA.L    fcbVPtr(A1,D1.W),A4
        BNE.W     MountVolOnce.fileOK           ; a file of a different volume
        BSR.W     TFSVCBTst                     ; HFS or MFS?
        BEQ.S     MountVolOnce.hfs
        ; MFS: find the file in its directory block.
        MOVE.W    fcbFlPos(A1,D1.W),D3          ; the directory block of the file
        BSR.W     MFSDirRead                    ; A5 = the block in the cache
        BNE.S     MountVolOnce.notSame          ; disk error
        MOVEQ     #0,D0
        MOVE.L    fcbFlNm(A1,D1.W),D3           ; file number. 0 = the FCB is free
MountVolOnce.mfsEntry:
        CMP.L     flFlNum(A5,D0.W),D3
        BEQ.S     MountVolOnce.mfsFile
        BSR.W     GtNxEntry                     ; D0 = the next entry in the block
        BCS.S     MountVolOnce.mfsEntry
        BRA.S     MountVolOnce.notSame          ; the file is not there
MountVolOnce.mfsFile:
        LEA       flStBlk(A5,D0.W),A3           ; the data fork
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        BEQ.S     MountVolOnce.mfsFork
        LEA       flRStBlk(A5,D0.W),A3          ; the resource fork
MountVolOnce.mfsFork:
        MOVE.W    (A3)+,D0
        CMP.W     fcbSBlk(A1,D1.W),D0
        BNE.S     MountVolOnce.notSame          ; the file starts at a different block
        MOVE.L    (A3)+,D0                      ; the length from the directory
        BRA.S     MountVolOnce.length
        ; HFS: find the file in the catalog of the new disk.
        ; A fault: the code compares only the name, the directory and the length. It does not
        ; compare the file number or the extents, and the VCB test above does not compare vcbLsMod.
        ; A second Macintosh can replace the file with one of the same name and length. The open FCB
        ; then has the extents of the first file. These blocks can be part of a different file. The
        ; patch of Apple for System 7 also compares the date of the last change
        ; (FileMgrPatches.a:1997-1999).
MountVolOnce.hfs:
        MOVE.L    fcbFlNm(A1,D1.W),D0
        CMPI.L    #fsUsrCNID,D0
        BCS.S     MountVolOnce.fileOK           ; a B*-tree or a free FCB: do not compare
        MOVEM.L   D2/A0-A1,-(A6)
        MOVE.L    fcbDirID(A1,D1.W),D0
        LEA       fcbCName(A1,D1.W),A0
        MOVEQ     #0,D2                         ; no hint
        JSR       CMGETCN(PC)                   ; A1 = the record of the file
        MOVEA.L   A1,A3
        MOVEM.L   (A6)+,D2/A0-A1
        BNE.S     MountVolOnce.notSame          ; not there. MOVEM kept the condition codes
        CMPI.B    #cdrFilRec,(A3)
        BNE.S     MountVolOnce.notSame          ; it is a directory on this disk
        MOVE.L    filLgLen(A3),D0               ; the data fork
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        BEQ.S     MountVolOnce.length
        MOVE.L    filRLgLen(A3),D0              ; the resource fork
MountVolOnce.length:
        CMP.L     fcbEOF(A1,D1.W),D0
        BNE.W     MountVolOnce.notSame          ; a different length
MountVolOnce.fileOK:
        BSR.W     GtNxtFCB                      ; the next FCB
        BCS.W     MountVolOnce.nextFile
        ; It is a remount. Copy the new data into the previous VCB, but keep its volume reference
        ; number.
        CLR.B     NewMount
        MOVE.W    vcbVRefNum(A4),D1
        LEA       vcbDInfoSt(A2),A0
        LEA       vcbDInfoSt(A4),A1
        MOVEQ     #MFSVCBLen-vcbDInfoSt,D0      ; MFS: the VCB is shorter
        BSR.W     TFSVCBTst
        BNE.S     MountVolOnce.copyVCB
        MOVE.W    #vcbLength-vcbDInfoSt,D0
MountVolOnce.copyVCB:
        _BlockMove
        MOVE.W    D1,vcbVRefNum(A4)
        BSR.W     TFSVCBTst
        BNE.S     MountVolOnce.dump             ; MFS: no B*-trees
        MOVEA.L   FCBSPtr,A1                    ; the 2 B*-trees get the previous VCB
        MOVE.W    vcbXTRef(A2),D0
        MOVE.L    A4,fcbVPtr(A1,D0.W)
        MOVE.W    vcbCTRef(A2),D0
        MOVE.L    A4,fcbVPtr(A1,D0.W)
MountVolOnce.dump:
        BSR.W     DumpCaches                    ; write and discard the cache blocks of the new VCB
        ; Discard the new VCB.
        MOVEA.L   A2,A0
        MOVEA.L   A4,A2                         ; A2 = the previous VCB
        LEA       VCBQHdr,A1
        JSR       Dequeue(PC)
        _DisposPtr
        MOVEA.L   FSQHead,A0
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)  ; the user gets the previous number
MountVolOnce.ok:
        MOVEQ     #0,D0                         ; no error
        ; Write the MDB with the bit vcbAtVOK at 0. If the computer stops before the unmount, the
        ; next mount finds this.
MountVolOnce.finish:
        TST.W     D0
        BNE.S     MountVolOnce.return           ; an error: do not write
        BSR.W     TFSVCBTst
        BNE.S     MountVolOnce.return           ; MFS does not have this
        BTST      #vcbWrProt,vcbAtrb+1(A2)
        BNE.S     MountVolOnce.return           ; the disk is locked
        BSR.W     MarkVCBDirty
        BSR.W     FlushMDB
MountVolOnce.return:
        BRA.W     CmdDone                       ; the common end of all calls
        ; Errors. Each step releases more.
MountVolOnce.damaged:
        MOVE.W    D0,HFSDSErr                   ; keep the initial error for a debugger
        MOVEQ     #badMDBErr,D0
MountVolOnce.freeFCBs:
        BSR.W     DsposFCBs
MountFreeBlocks:
        BSR.W     DsposVBlks
MountVolOnce.freeVCB:
        TST.B     NewMount
        BEQ.S     MountVolOnce.keepVCB          ; a remount: keep the VCB
        BSR.W     DsposVCB
        ; A number above 0 starts the mount again. The errors that come here are negative, thus this
        ; looks like dead code.
MountVolOnce.testError:
        TST.W     D0
        BLE.W     CmdDone
        MOVEA.L   FSQHead,A0
        BRA.W     MountVolOnce.start
        ; Remount: set the VCB back to offline. This is dead code in this ROM. NewMount becomes 0
        ;          only at $004B2E, and there is no error after that.
MountVolOnce.keepVCB:
        ADDA.W    #vcbDrvNum,A2
        MOVE.W    (A2),D3
        CLR.W     (A2)+                         ; offline
        MOVE.W    D3,(A2)+                      ; vcbDRefNum = the drive
        ADDQ.W    #4,A2                         ; skip vcbFSID and vcbVRefNum
        CLR.L     (A2)+                         ; vcbMAdr
        CLR.L     (A2)+                         ; vcbBufAdr
        BRA.S     MountVolOnce.testError
        ; The slow test. Step 1: the name of the root directory must be the same as the volume name
        ; in the MDB.
MountVolOnce.examine:
        MOVEQ     #fsRtDirID,D0
        MOVEQ     #0,D2                         ; no hint
        MOVEA.L   D2,A0                         ; no name: use only the ID
        JSR       CMGETCN(PC)                   ; A0 = the key of the root directory
        BNE.S     MountVolOnce.damaged
        MOVEQ     #0,D0
        LEA       ckrCName(A0),A1
        MOVE.B    (A1)+,D0                      ; its length
        SWAP      D0
        LEA       vcbVN(A2),A0
        MOVE.B    (A0)+,D0                      ; the length of the volume name
        SWAP      D0
        DC.W      $A63C                         ; _CmpString ,MARKS,CASE: capital and small letters differ, accents do not count
        BEQ.S     MountVolOnce.bitmap           ; the same
        SUBQ.L    #1,A1                         ; back to the length bytes
        SUBQ.L    #1,A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        BEQ.S     MountVolOnce.nameVol          ; no volume name: use the name of the directory
        CMPI.W    #vcbMaxNam,D0
        BLE.S     MountVolOnce.nameRoot
        MOVE.B    #vcbMaxNam,(A0)               ; too long: cut it
        ; The volume name is good: give it to the root directory.
MountVolOnce.nameRoot:
        MOVEQ     #fsRtDirID,D0
        MOVEA.L   A0,A1                         ; the new name
        SUBA.L    A0,A0                         ; no name: use only the ID
        MOVEQ     #0,D2
        JSR       CMRENAMECN(PC)
        BNE.S     MountVolOnce.damaged
        BRA.S     MountVolOnce.bitmap
        ; The volume has no name: take the name of the root directory.
MountVolOnce.nameVol:
        MOVEQ     #0,D0
        MOVE.B    (A1),D0
        BEQ.W     MountVolOnce.damaged          ; no name also: damaged
        CMPI.W    #vcbMaxNam,D0
        BLE.S     MountVolOnce.copyName
        MOVEQ     #vcbMaxNam,D0                 ; too long: cut it
MountVolOnce.copyName:
        MOVE.B    D0,(A0)+                      ; the length
        SUBQ.W    #1,D0
        ADDQ.L    #1,A1
MountVolOnce.copyByte:
        MOVE.B    (A1)+,(A0)+
        DBF       D0,MountVolOnce.copyByte
        ; Step 2: the bitmap must show the blocks of the 2 B*-trees as in use.
MountVolOnce.bitmap:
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
        BNE.W     MountVolOnce.damaged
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
MountVolOnce.nextRec:
        SUBQ.L    #1,D2
        BLT.W     MountVolOnce.damaged          ; a loop in the tree
        MOVE.W    vcbCTRef(A2),D0
        MOVEQ     #1,D1                         ; 1 = the next record
        MOVE.L    D2,-(A6)
        JSR       BTGetRecord(PC)               ; A0 = the key, A1 = the record
        MOVE.L    (A6)+,D2
        TST.W     D0
        BNE.S     MountVolOnce.endOfTree        ; the end, or an error
        CMPI.B    #cdrDirRec,(A1)
        BNE.S     MountVolOnce.file
        ADDQ.L    #1,D6
        CMPI.L    #fsRtDirID,ckrParID(A0)
        BNE.S     MountVolOnce.dirID            ; not in the root
        SWAP      D7
        ADDQ.W    #1,D7
        SWAP      D7
MountVolOnce.dirID:
        CMP.L     dirDirID(A1),D4
        BCC.S     MountVolOnce.nextRec
        MOVE.L    dirDirID(A1),D4               ; a new largest ID
        BRA.S     MountVolOnce.nextRec
MountVolOnce.file:
        CMPI.B    #cdrFilRec,(A1)
        BNE.S     MountVolOnce.nextRec          ; a thread record: ignore it
        ADDQ.L    #1,D5
        CMPI.L    #fsRtDirID,ckrParID(A0)
        BNE.S     MountVolOnce.fileID           ; not in the root
        ADDQ.W    #1,D7
MountVolOnce.fileID:
        CMP.L     filFlNum(A1),D4
        BCC.S     MountVolOnce.extents
        MOVE.L    filFlNum(A1),D4               ; a new largest ID
MountVolOnce.extents:
        LEA       filExtRec(A1),A0
        BSR.W     BMChk
        LEA       filRExtRec(A1),A0
        BSR.W     BMChk
        BRA.S     MountVolOnce.nextRec
        ; Step 4: correct the VCB where the counts are different. Bits 0 to 2 of vcbAtrb show which
        ;         data was incorrect.
MountVolOnce.endOfTree:
        CMPI.W    #$20,D0                       ; 32 = no more records
        BNE.W     MountVolOnce.damaged          ; a different error: damaged
        CMP.L     vcbNxtCNID(A2),D4
        BCS.S     MountVolOnce.files            ; the next ID is above all others: correct
        ADDQ.L    #1,D4
        MOVE.L    D4,vcbNxtCNID(A2)
        BSET      #0,vcbAtrb+1(A2)              ; repair: the next ID
        MOVEQ     #-1,D3
MountVolOnce.files:
        CMP.L     vcbFilCnt(A2),D5
        BEQ.S     MountVolOnce.dirs
        MOVE.L    D5,vcbFilCnt(A2)
        BSET      #1,vcbAtrb+1(A2)              ; repair: a count
        MOVEQ     #-1,D3
MountVolOnce.dirs:
        CMP.L     vcbDirCnt(A2),D6
        BEQ.S     MountVolOnce.rootFiles
        MOVE.L    D6,vcbDirCnt(A2)
        BSET      #1,vcbAtrb+1(A2)
        MOVEQ     #-1,D3
MountVolOnce.rootFiles:
        CMP.W     vcbNmFls(A2),D7
        BEQ.S     MountVolOnce.rootDirs
        MOVE.W    D7,vcbNmFls(A2)
        BSET      #1,vcbAtrb+1(A2)
        MOVEQ     #-1,D3
MountVolOnce.rootDirs:
        SWAP      D7                            ; the directories in the root
        CMP.W     vcbNmRtDirs(A2),D7
        BEQ.S     MountVolOnce.extentsTree
        MOVE.W    D7,vcbNmRtDirs(A2)
        BSET      #1,vcbAtrb+1(A2)
        MOVEQ     #-1,D3
        ; Step 5: compare the bitmap with all records of the extents tree. D5 = the largest possible
        ;         number of records, as in step 3. The DivUp fault is here also, for an extents tree of
        ;         $C0000 bytes or more (12 bytes for each record). The same SCSI drivers correct it
        ;         through JBTSearch.
MountVolOnce.extentsTree:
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
MountVolOnce.nextExt:
        SUBQ.L    #1,D5
        BLT.W     MountVolOnce.damaged          ; a loop in the tree
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTGetRecord(PC)               ; A1 = the record
        BNE.S     MountVolOnce.endOfExt
        MOVEA.L   A1,A0
        BSR.S     BMChk
        MOVEQ     #1,D1                         ; 1 = the next record
        BRA.S     MountVolOnce.nextExt
MountVolOnce.endOfExt:
        CMPI.W    #$20,D0                       ; 32 = no more records
        BNE.W     MountVolOnce.damaged          ; a different error: damaged
        JSR       UPDATEFREE(PC)                ; count the free blocks again from the bitmap
        BRA.W     CheckRemount

;---------------------------------------------------------------------------------------------------
; BMChk                                                                                     $004DB2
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
; VBMCHK                                                                                    $004DB8
;
; Examines the blocks of an extent record in the volume bitmap. BLKCHK marks them as in use if they
; are not. The routine does nothing if it is not possible to write to the volume.
;
; In:    A0.L  extent record
;        A2.L  VCB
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
; DsposFCBs                                                                                 $004DD2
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
; DsposVCB                                                                                  $004DF4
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
        JSR       Dequeue(PC)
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
; DsposVBlks                                                                                $004E28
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
; FindFCB                                                                                   $004E46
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
; AccessBT                                                                                  $004E66
;
; Opens a B*-tree: sets the fields of its FCB and calls BTOpen.
;
; In:    D0.W  file reference number
;        D1.L  file ID
;        D2.L  clump size
;        A1.L  cache
;        A2.L  VCB
;        A3.L  routine that compares 2 keys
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
; FindDrive                                                                                 $004E9A
;
; Finds a drive and its driver in the drive queue.
;
; In:    D2.W  drive number
; Out:   D0.W  0, nsDrvErr, or extFSErr if the drive belongs to an external file system. The
;        condition codes agree with it
;        D1.W  reference number of the driver, if the drive is there
;        A3.L  element in the drive queue, if the drive is there
; Uses:  D0, D1, A3
; Apple: OS/HFS/TFSVOL.a:1102-1120
;---------------------------------------------------------------------------------------------------
FindDrive:
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        LEA       DrvQHdr,A0
        MOVEQ     #dQDrive,D1                   ; compare this field
        BSR.W     QWordSearch
        BNE.S     FindDrive.none                ; no such drive
        MOVEA.L   A0,A3
        MOVE.W    dQRefNum(A0),D1
        MOVE.W    dQFSID(A0),D0                 ; 0 = this file system
        BEQ.S     FindDrive.done
        MOVEQ     #extFSErr,D0
FindDrive.done:
        MOVEA.L   (SP)+,A0                      ; this does not change the condition codes
        RTS
FindDrive.none:
        MOVEQ     #nsDrvErr,D0
        BRA.S     FindDrive.done

;---------------------------------------------------------------------------------------------------
; OFFLINE                                                                                   $004EC0
;
; The OffLine trap. It does the same as Eject, but the disk stays in the drive. The VCB stays in
; memory, and the volume comes back when its disk is necessary.
;
; OffLine and Eject set NoEject before FSQueueSync. A second OffLine or Eject can start while the
; first waits in the queue or is not complete. Then it changes NoEject for the first call: an Eject
; becomes an OffLine, or an OffLine becomes an Eject. Eject1 reads NoEject until it sends the eject
; call. The caller of a call waits for its result, thus only code at interrupt level, for example a
; completion routine, can start the second call. The patch of Apple for the SE sets NoEject after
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
; DumpCaches                                                                                $004EC8
;
; Writes and discards the cache blocks of a VCB that MountVol releases after a remount. The blocks
; have the address of that VCB. The routine does not close files.
;
; Name:  Apple, TFSVOL.a:1194
; In:    A2.L  VCB
; Out:   D0.W  0. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1194-1197
;---------------------------------------------------------------------------------------------------
DumpCaches:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D1-D2/A1,-(A6)
        CLR.B     FlushOnly                     ; discard the blocks also
        BRA.S     FlushVCaches

;---------------------------------------------------------------------------------------------------
; FlushBuffers                                                                              $004ED4
;
; Writes the MDB and the 3 caches of a volume to the disk. The nodes of the B*-trees are in a cache.
; If FlushOnly is 0, it also marks an unlocked volume as correct, frees the FCBs of the B*-trees and
; discards the cache blocks. FClose does not close or write a B*-tree in this ROM. An MFS volume has
; only the last step: it writes the caches, and discards the cache blocks if FlushOnly is 0.
;
; Name:  Apple, TFSVOL.a:1207
; In:    A2.L  VCB
;        FlushOnly.B  0 = the volume goes offline or away, not 0 = only write
; Out:   D0.W  result code. The condition codes agree with it
; Uses:  D0, A3. A3 changes only if FlushMDB writes the MDB
; Apple: OS/HFS/TFSVOL.a:1207-1264
;---------------------------------------------------------------------------------------------------
FlushBuffers:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D1-D2/A1,-(A6)
        BSR.W     TFSVCBTst
        BNE.S     FlushVCaches                  ; MFS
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
        BSR.W     FClose                        ; frees the FCB of the catalog if FlushOnly is 0, and gives 0
        BNE.S     FlushBuffers.done
        TST.B     FlushOnly
        BNE.S     FlushBuffers.extents
        CLR.W     vcbCTRef(A2)                  ; no catalog tree
FlushBuffers.extents:
        MOVE.W    vcbXTRef(A2),D1
        BSR.W     FClose                        ; the same for the extents tree
        BNE.S     FlushBuffers.done
        TST.B     FlushOnly
        BNE.S     FlushVCaches
        ; A bug: this is the field of the extents tree, thus it must be vcbXTRef. The code clears
        ;        vcbCTRef again, and vcbXTRef keeps the number of a free FCB. The source of 1994 has
        ;        the same error.
        CLR.W     vcbCTRef(A2)
FlushVCaches:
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
        BNE.S     FlushBuffers.ok               ; only write
        BSR.W     DsposVBlks                    ; discard the blocks
FlushBuffers.ok:
        MOVEQ     #0,D0                         ; no error, also if a cache routine gave one
FlushBuffers.done:
        MOVEM.L   (A6)+,D1-D2/A1
        MOVE.L    (A6)+,-(SP)                   ; the return address
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; EJECT                                                                                     $004F66
;
; The Eject trap. It writes all changed data of the volume to the disk, marks the VCB as offline and
; ejects the disk. The code continues in Eject1.
;
; Some SCSI drivers replace this trap: the drivers 130 and 131 of FWB Hard Disk ToolKit (1.0 to
; 1.3.2), and SCSI Director 2.17.
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume or the drive
; Out:   D0.W  result code
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1266-1269
;---------------------------------------------------------------------------------------------------
EJECT:
        CLR.B     NoEject                       ; 0 = eject the disk

;---------------------------------------------------------------------------------------------------
; Eject1                                                                                    $004F6A
;
; The common part of Eject and OffLine. The VCB stays in memory. Its field vcbDrvNum becomes 0, and
; vcbDRefNum gets the drive number: positive if the disk is out, negative if it is in the drive. A
; hard disk cannot eject. For such a drive Eject does the same as OffLine.
;
; Name:  Apple, TFSVOL.a:1271
; In:    A0.L  parameter block
;        NoEject.B  0 = Eject, $FF = OffLine
; Out:   D0.W  result code
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1267-1376. In this ROM an HFS volume frees the FCBs of its B*-trees here
;---------------------------------------------------------------------------------------------------
Eject1:
        BSR.W     FSQueueSync                   ; wait for the calls before this one
        BSR.W     DtrmV3                        ; A2 = the VCB
        BNE.S     Eject1.noVolume               ; no volume: possibly there is a drive with this number
        BSR.W     CkExtFS                       ; is it for an external file system?
        BNE.S     Eject1.done                   ; yes: D0 = extFSErr, that system continues
        BRA.S     Eject1.volume
        ; A disk without a volume, for example after a format error: Eject can eject it, OffLine has
        ; no work.
Eject1.noVolume:
        MOVE.W    ioDrvNum(A0),D2
Eject1.drive:
        BSR.W     FindDrive                     ; D1 = reference number of the driver
        BNE.S     Eject1.done                   ; no such drive, or an external file system
        TST.B     NoEject
        BEQ.W     Eject1.eject
Eject1.done:
        BRA.W     CmdDone                       ; the end of all calls
        ; There is a volume. Is it in a drive?
Eject1.volume:
        LEA       vcbDrvNum(A2),A1              ; A1 = the address of this field
        MOVE.W    (A1),D2
        BNE.S     Eject1.online                 ; yes
        MOVE.W    vcbDRefNum-vcbDrvNum(A1),D2
        BPL.S     Eject1.done                   ; positive: the disk is out
        TST.B     NoEject
        BNE.S     Eject1.done                   ; OffLine: it is offline
        ; Eject of an offline volume with its disk in the drive: the data is on the disk already.
        ; Eject the disk only.
        NEG.W     D2                            ; D2 = the positive drive number
        NEG.W     vcbDRefNum-vcbDrvNum(A1)      ; positive: the disk is out
        BRA.S     Eject1.drive
        ; The volume is online. Find out if its drive can eject.
Eject1.online:
        BSR.W     FindDrive                     ; A3 = the element in the drive queue
        BNE.S     Eject1.done                   ; no such drive, or an external file system
        TST.B     NoEject
        BNE.S     Eject1.flush                  ; OffLine: do not eject
        CMPI.B    #8,dqDIP(A3)                  ; signed: 8 to 127 = the disk cannot come out
        BLT.S     Eject1.flush                  ; the disk can come out
        ST        NoEject                       ; change the Eject to an OffLine
        CMPI.B    #$40,dqDIP(A3)                ; signed: 64 to 127 = the driver wants the eject call also
        BLT.S     Eject1.flush                  ; less
        MOVE.B    #1,NoEject                    ; offline, with an eject call to the driver
        ; Write all data of the volume. The code ignores the errors of these calls.
Eject1.flush:
        ST        FlushOnly                     ; write the open files, do not close them
        BSR.S     FlushVFiles
        BSR.W     TFSVCBTst
        BNE.S     Eject1.mfs                    ; MFS
        CLR.B     FlushOnly                     ; HFS: mark the volume as correct, and free the FCBs of the B*-trees
        BSR.W     FlushBuffers
        BRA.S     Eject1.mark
Eject1.mfs:
        BSR.W     MFSFlush                      ; MFS: write the map and the MDB
        BSR.W     DisposeMFSMap                 ; release the memory of the map
        BSR.W     DsposVBlks
        ; Mark the VCB as offline. A1 still points to vcbDrvNum.
Eject1.mark:
        CLR.W     (A1)+                         ; vcbDrvNum = 0: offline
        TST.B     NoEject
        BEQ.S     Eject1.setRef                 ; the disk comes out: positive
        NEG.W     D2                            ; the disk stays in the drive: negative
Eject1.setRef:
        MOVE.W    D2,(A1)+                      ; vcbDRefNum = the drive
        TST.B     NoEject
        BEQ.S     Eject1.eject                  ; Eject
        ; Move the VCB to the end of the queue. MountVol sets the first online volume offline when
        ; it needs memory, thus each volume gets its turn.
        MOVEA.L   A2,A0
        LEA       VCBQHdr,A1
        JSR       Dequeue(PC)
        JSR       Enqueue(PC)
        TST.B     NoEject
        BMI.W     Eject1.done                   ; $FF: OffLine is complete
        ; Send the eject call to the driver, and return. The driver calls the end routine when the
        ; disk is out. If NoEject is 1, D2 is negative here, thus the driver gets a negative drive
        ; number. The source of 1994 does the same.
Eject1.eject:
        LEA       Params,A0
        LEA       ioDrvNum(A0),A1
        MOVE.W    D2,(A1)+
        MOVE.W    D1,(A1)+                      ; ioRefNum: the driver
        MOVE.W    #ejectCode,(A1)               ; csCode
        LEA       CmdDone(PC),A1                ; the end of all calls
        MOVE.L    A1,ioCompletion(A0)
        DC.W      $A404
        RTS

;---------------------------------------------------------------------------------------------------
; UnMountVol                                                                                $00503A
;
; The UnmountVol trap. It writes all data of a volume, closes its files and releases its VCB. The
; code continues in FLUSHVOL.
;
; A problem: the routine closes files that a program has open, and gives no error. The number of
; such a file is then free, and the next file that opens can get it. If the program continues to
; write to this number, the data goes into a file that is not its own. Inside Macintosh also tells
; that the call closes all open files. But the patch of Apple for the SE gives fBsyErr if a file of
; the user is open. If the trap word has the HFS bit, the patch does not do this test
; (PatchSEROM.a:2439-2502). The source of 1994 has the same test.
;
; The disk driver of SCSI Director 2.17 replaces this trap. Its code also calls the routine that was
; there before.
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume
; Out:   D0.W  result code
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1414-1463, but much shorter
; Doc:   SpInside Macintosh, The File Manager, PBUnmountVol
;---------------------------------------------------------------------------------------------------
UnMountVol:
        BSR.W     FSQueueSync                   ; wait for the calls before this one
        CLR.B     FlushOnly                     ; 0 = close also
        BRA.S     FlushOrUnMount

;---------------------------------------------------------------------------------------------------
; FlushVFiles                                                                               $005044
;
; Writes all open files of a volume, and closes them if FlushOnly is 0. The 2 B*-trees of an HFS
; volume come later, because the files need them.
;
; Name:  Apple, TFSVOL.a:1503
; In:    A2.L  VCB
;        FlushOnly.B  0 = also close
; Out:   D0.W  result code. The condition codes agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:1503-1531
;---------------------------------------------------------------------------------------------------
FlushVFiles:
        MOVE.L    (SP)+,-(A6)                   ; the A7 stack changes during the disk access
        MOVEM.L   D1-A5,-(A6)
        BSR.W     Gt1stFCB                      ; A1 and D1 = the first FCB
FlushVFiles.check:
        TST.L     fcbFlNm(A1,D1.W)
        BEQ.S     FlushVFiles.next              ; a free FCB
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BNE.S     FlushVFiles.next              ; a different volume
        BSR.W     TFSVCBTst
        BNE.S     FlushVFiles.flush             ; MFS has no B*-trees
        CMPI.L    #fsUsrCNID,fcbFlNm(A1,D1.W)
        BCS.S     FlushVFiles.next              ; a B*-tree: not here
FlushVFiles.flush:
        BSR.W     FClose                        ; write the file, or close it
        BNE.S     FlushVFiles.done              ; an error: stop
FlushVFiles.next:
        BSR.W     GtNxtFCB
        BCS.S     FlushVFiles.check             ; more FCBs
        MOVEQ     #0,D0
FlushVFiles.done:
        MOVEM.L   (A6)+,D1-A5
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FLUSHVOL                                                                                  $005082
;
; The FlushVol trap: writes all changed data of a volume to the disk. UnmountVol uses the same code
; with FlushOnly = 0, and then the VCB goes away also.
;
; In:    A0.L  parameter block: ioVRefNum or ioNamePtr selects the volume
; Out:   D0.W  result code
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:1533-1600
;---------------------------------------------------------------------------------------------------
FLUSHVOL:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        ST        FlushOnly                     ; only write
FlushOrUnMount:
        BSR.S     DtrmV3                        ; A2 = the VCB
        BNE.S     FLUSHVOL.done                 ; no such volume
        BSR.S     CkExtFS                       ; is it for an external file system?
        BNE.S     FLUSHVOL.done                 ; yes: D0 = extFSErr
        BSR.S     FlushVFiles                   ; the files first
        BNE.S     FLUSHVOL.done                 ; an error
        BSR.W     TFSVCBTst
        BEQ.S     FLUSHVOL.hfs                  ; HFS
        BSR.W     MFSFlush                      ; MFS: separate code writes the data, and releases the VCB for an unmount
        BRA.S     FLUSHVOL.done
FLUSHVOL.hfs:
        TST.W     vcbDrvNum(A2)
        BEQ.S     FLUSHVOL.release              ; offline: _OffLine or _Eject wrote the data
        BSR.W     FlushBuffers                  ; the MDB, the B*-trees and the caches
        BNE.S     FLUSHVOL.done
FLUSHVOL.release:
        TST.B     FlushOnly
        BNE.S     FLUSHVOL.ok                   ; only write
        BSR.W     DsposVCB                      ; unmount: release the VCB and its WDCBs
FLUSHVOL.ok:
        MOVEQ     #0,D0                         ; no error
FLUSHVOL.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; CkExtFS                                                                                   $0050BE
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
; VCKEXTFS                                                                                  $0050C4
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
; DtrmV3                                                                                    $0050CE
;
; Finds the volume of a call from the name or the reference number. The call goes through a vector
; in low memory, thus a patch can replace VDTRMV3. The vector is the entry $A0EF of the OS trap table,
; and InitDispatcher fills it. Apple's patches for the SE replace it (PatchSEROM.a:5220-5223).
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
; VDTRMV3                                                                                   $0050D4
;
; Finds the volume of a call. If there is a name, the routine looks for a volume name at its start.
; If there is no name, the routine uses only ioVRefNum.
;
; In:    A0.L  parameter block: ioNamePtr, ioVRefNum
; Out:   D0.W  0 or an error code. The condition codes agree with it
;        D2.W  length of the name after the volume part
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
; DtrmV1                                                                                    $0050E2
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
; VDTRMV1                                                                                   $0050E8
;
; Finds the volume and the directory that ioVRefNum selects. This number can be a drive, a volume, a
; working directory, or 0 for the default. The routine also makes the "Poor Man's Search Path"
; (PMSP): a list of directories for old programs, which do not know directories. The list has the
; given directory, the startup directory and the System folder. When a call gives fnfErr, the end of
; all calls at $0043A0 selects the next directory of the list and starts the call again. Then this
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
        BEQ.S     VDTRMV1.default               ; 0: the default
        BMI.S     VDTRMV1.reference             ; negative: a volume or a working directory
        BSR.W     GetVCBDrv                     ; positive: a drive
        BRA.S     VDTRMV1.check
VDTRMV1.reference:
        CMPI.W    #WDRfnMax,D0                  ; $8001 to $F000 are working directories
        BLE.S     VDTRMV1.workDir               ; a working directory
        BSR.W     GetVCBRfn                     ; a volume
        BRA.S     VDTRMV1.check
VDTRMV1.workDir:
        BSR.W     GetWDCBRfn                    ; A3 = the WDCB
VDTRMV1.check:
        BEQ.S     VDTRMV1.found
VDTRMV1.noVolume:
        MOVEQ     #nsvErr,D0                    ; for all errors
        RTS
VDTRMV1.default:
        MOVE.L    DefVCBPtr,D0
        BEQ.S     VDTRMV1.noVolume              ; no default volume
        MOVEA.L   D0,A2
        MOVEA.L   WDCBsPtr,A3
        ADDQ.L    #2,A3                         ; the first WDCB has the default directory
VDTRMV1.found:
        MOVEQ     #0,D0
        MOVE.L    A2,ReqstVol                   ; the Disk Switch and external file systems use this
        ; Is a search path permitted? If not, make an empty list.
        BTST      #noPMSP,HFSFlags
        BNE.S     VDTRMV1.noPath                ; a program has set it off with SetPMSP
        BTST      #skipPMSP,HFSFlags
        BEQ.S     VDTRMV1.path                  ; permitted
VDTRMV1.noPath:
        MOVE.L    A4,-(SP)
        MOVEA.L   PMSPPtr,A4
        ADDQ.L    #2,A4                         ; after the word with the size
        MOVEQ     #$17,D0                       ; 24 words: 8 entries of 6 bytes
VDTRMV1.clear:
        CLR.W     (A4)+
        DBF       D0,VDTRMV1.clear
        MOVEA.L   (SP)+,A4
VDTRMV1.ok:
        MOVEQ     #0,D0
        RTS
        ; A call with a directory ID is from a new program. It must not find a file in a different
        ; directory.
VDTRMV1.path:
        BTST      #HFSBit,ioTrap(A0)
        BEQ.S     VDTRMV1.usePath               ; an old call: use the path
        TST.L     ioDirID(A0)
        BNE.S     VDTRMV1.ok                    ; a directory ID: do not use the path
VDTRMV1.usePath:
        MOVEM.L   D2/D4/A1/A4,-(SP)
        MOVEA.L   PMSPPtr,A4
        MOVE.W    PMSPIndx(A4),D4               ; the entry for this try, 0 = there is no list
        BGT.S     VDTRMV1.useEntry              ; a new try: use this entry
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
        BNE.S     VDTRMV1.endOfList             ; MFS has no directories
        ; Entry 2 is the startup directory, if BootDrive is a working directory on the same volume.
        MOVE.W    BootDrive,D0
        BGE.S     VDTRMV1.entry3                ; a drive number: ignore it
        CMPI.W    #WDRfnMax,D0
        BGT.S     VDTRMV1.entry3                ; a volume: ignore it
        BSR.W     GetWDCBRfn                    ; this changes A2 and A3
        BNE.S     VDTRMV1.entry3                ; not correct: ignore it
        CMP.W     vcbVRefNum(A2),D2
        BNE.S     VDTRMV1.entry3                ; a different volume
        MOVE.L    WDDirID(A3),D0
        BSR.S     AddSPEntry
        ; Entry 3 is the System folder of the volume. The Finder information of the volume starts
        ; with its directory ID.
VDTRMV1.entry3:
        MOVEA.L   ReqstVol,A2                   ; A2 = the volume of the call again
        MOVE.L    vcbFndrInfo(A2),D0
        BEQ.S     VDTRMV1.endOfList             ; no System folder
        BSR.S     AddSPEntry
VDTRMV1.endOfList:
        CLR.W     SPVRefNum(A4,D4.W)            ; 0 = the end of the list
        MOVEQ     #2,D4                         ; start with entry 1
        MOVE.W    D4,PMSPIndx(A4)
        MOVE.L    PMSPHook(A4),D0               ; a program can change the list
        BEQ.S     VDTRMV1.useEntry              ; no such program
        MOVEA.L   D0,A1
        JSR       (A1)                          ; A4 = the list, D4 = the entry, A2 = the VCB, A0 = the call
        ; Put the entry into the second WDCB of the table, which has no other use. The caller uses
        ; it as if the call gave this directory.
VDTRMV1.useEntry:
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
; AddSPEntry                                                                                $0051E8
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
; VDTRMV2                                                                                   $00521A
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
        BEQ.S     VDTRMV2.badName               ; no name
        MOVEA.L   D2,A4
        MOVEQ     #0,D2
        MOVEA.L   D2,A3                         ; no WDCB
        MOVE.B    (A4)+,D2                      ; D2 = the length
        BEQ.S     VDTRMV2.badName               ; an empty name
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
        BGT.S     VDTRMV2.byName                ; not empty: it is a volume name
VDTRMV2.byNumber:
        BSR.W     DtrmV1                        ; no volume name: use ioVRefNum. D3 becomes 0
VDTRMV2.done:
        MOVEM.L   (SP)+,D4-D6/A0-A1
        TST.W     D0
        RTS
VDTRMV2.badName:
        MOVEQ     #bdNamErr,D0
        BRA.S     VDTRMV2.done
        ; Compare the name with the names of all volumes.
VDTRMV2.byName:
        MOVE.L    VCBQHdr+qHead,D0
VDTRMV2.check:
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
        BRA.S     VDTRMV2.done
VDTRMV2.next:
        MOVE.L    qLink(A2),D0
        BNE.S     VDTRMV2.check
VDTRMV2.notFound:
        MOVEQ     #nsvErr,D0
        BRA.S     VDTRMV2.done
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
        BNE.S     VDTRMV2.pmspDone              ; TRUE: on
        BSET      #noPMSP,HFSFlags              ; FALSE: off
VDTRMV2.pmspDone:
        MOVEQ     #0,D0                         ; no error
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GETVOLINFO                                                                                $0052B2
;
; The GetVolInfo trap, and HGetVInfo if the HFS bit is set in the trap word. It copies data about a
; volume from the VCB to the parameter block. It also adjusts some numbers, because programs from
; before HFS expect other numbers.
;
; In:    A0.L  parameter block: ioVolIndex: above 0 = volume number in the queue, 0 = use ioVRefNum,
;        below 0 = use the name
; Out:   D0.W  result code
;        ioVRefNum and the fields from ioVCrDate. HGetVInfo gives the fields from ioVSigWord also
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
        BNE.W     GETVOLINFO.done               ; no such volume
        BRA.S     GETVOLINFO.copy
        ; Count through the queue to the given volume.
GETVOLINFO.byIndex:
        MOVEQ     #0,D3                         ; no volume name
        CLR.W     ioVRefNum(A0)                 ; the caller gets the number of the volume here
        MOVE.L    VCBQHdr+qHead,D1
GETVOLINFO.nextVCB:
        BEQ.W     NoSuchVolExit                 ; the end of the queue: nsvErr
        SUBQ.W    #1,D2                         ; D2 = 0: this is the volume
        MOVEA.L   D1,A2
        BEQ.S     GETVOLINFO.copy
        MOVE.L    qLink(A2),D1
        BRA.S     GETVOLINFO.nextVCB
        ; Copy 34 bytes from vcbCrDate to vcbFreeBks. They have the same sequence in the parameter
        ; block.
GETVOLINFO.copy:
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
        BGT.S     GETVOLINFO.refNum             ; by index: the root
        TST.W     D3
        BNE.S     GETVOLINFO.refNum             ; by name: the root
        MOVE.W    ioVRefNum(A0),D1
        BGT.S     GETVOLINFO.refNum             ; a drive: the root
        BLT.S     GETVOLINFO.negative           ; a volume or a working directory
        MOVEQ     #2,D1                         ; 0: the default directory, which is the first WDCB
        BRA.S     GETVOLINFO.workDir
GETVOLINFO.negative:
        CMPI.W    #WDRfnMax,D1
        BGT.S     GETVOLINFO.refNum             ; a volume: the root
        SUBI.W    #WDRfnMin,D1                  ; D1 = the offset of the WDCB
GETVOLINFO.workDir:
        MOVEA.L   WDCBsPtr,A3
        ADDA.W    D1,A3                         ; A3 = the WDCB, for an external file system
        BSR.W     ExtOffLinCk                   ; external or offline?
        BNE.S     GETVOLINFO.refNum             ; yes: do not read the catalog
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
        BRA.S     GETVOLINFO.refNum
GETVOLINFO.keepCount:
        MOVEM.L   (A6)+,A0-A1
        ; Give the volume reference number to the caller. But if the caller gave a volume or a
        ; working directory, do not change the number.
GETVOLINFO.refNum:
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
        BRA.S     GETVOLINFO.external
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
        BNE.S     GETVOLINFO.ok                 ; MFS: complete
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
GETVOLINFO.external:
        MOVE.L    A2,ReqstVol
        BSR.W     TFSVCBTst
        BNE.S     GETVOLINFO.ok                 ; MFS: no test for an external system
        BSR.W     CkExtFS
        BNE.S     GETVOLINFO.done
GETVOLINFO.ok:
        MOVEQ     #0,D0                         ; no error
GETVOLINFO.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SetVolInfo                                                                                $00545A
;
; The SetVolInfo trap. It changes the dates, the software lock, the name and the Finder information
; in the VCB. The data goes to the disk at the next flush.
;
; In:    A0.L  parameter block: ioVRefNum selects the volume, all other fields are new values
;        ioNamePtr  new name, or 0
; Out:   D0.W  result code
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2220-2260
;---------------------------------------------------------------------------------------------------
SetVolInfo:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.W     DtrmV1                        ; A2 = the VCB. The name does not select the volume
        BNE.S     SetVolInfo.done               ; no such volume
        BSR.W     CVFlgs
        BNE.S     SetVolInfo.done               ; not possible to write
        BSR.W     ExtOffLinCk                   ; external or offline?
        BNE.S     SetVolInfo.done               ; yes
        MOVE.L    ioVCrDate(A0),vcbCrDate(A2)
        ; This date has no effect. MarkVCB below replaces it with the current time.
        MOVE.L    ioVLsMod(A0),vcbLsMod(A2)
        MOVE.W    ioVAtrb(A0),D0
        ANDI.W    #$8000,D0                     ; the caller can change only bit 15, the software lock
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
SetVolInfo.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SetVolName                                                                                $0054CE
;
; Puts a new name into a VCB. The name stops at a colon, or after 27 characters.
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
; CVFlgs                                                                                    $005502
;
; Examines the 2 locks of a volume.
;
; In:    A2.L  VCB
; Out:   D0.W  0, vLckdErr (locked by software) or wPrErr (the disk is locked). The condition codes
;        agree with it
; Uses:  D0
; Apple: OS/HFS/TFSVOL.a:2296-2303
;---------------------------------------------------------------------------------------------------
CVFlgs:
        MOVEQ     #vLckdErr,D0
        TST.W     vcbAtrb(A2)                   ; bit 15: the software lock
        BMI.S     CVFlgs.done
        MOVEQ     #wPrErr,D0
        TST.B     vcbAtrb+1(A2)                 ; bit 7: the lock of the disk
        BMI.S     CVFlgs.done
        MOVEQ     #0,D0
CVFlgs.done:
        RTS

;---------------------------------------------------------------------------------------------------
; GetVol                                                                                    $005516
;
; The GetVol trap: gives the name and the number of the default volume. The number is the one from
; the last SetVol. Thus it can be a working directory.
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
        BEQ.S     NoSuchVolExit                 ; no default volume
        MOVEA.L   D0,A2
        MOVE.W    DefVRefNum,ioVRefNum(A0)
        BSR.S     XferVName                     ; give the name
GetVol.done:
        BRA.W     CmdDone                       ; the end of all calls
NoSuchVolExit:
        MOVEQ     #nsvErr,D0                    ; GETVOLINFO uses this exit also
        BRA.S     GetVol.done

;---------------------------------------------------------------------------------------------------
; XferVName                                                                                 $00553A
;
; Gives the name of a volume to the caller. A program can have an error and not set ioNamePtr. Thus
; the routine does not write if the address is 0 or above the memory.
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
        AND.L     Lo3Bytes,D0                   ; remove the high byte of the address, which can have flags
        CMP.L     MemTop,D0
        BGT.S     XferVName.done                ; not an address in RAM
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
; SETVOL                                                                                    $005566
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
; SETDIR                                                                                    $0055A6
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
        ; after the colon. That is permitted here.
        CMPI.W    #bdNamErr,D0
        BNE.S     SETDIR.done                   ; a different error
        TST.B     D2                            ; the length of the name after the volume part
        BNE.S     SETDIR.done                   ; the name is not correct
        MOVEQ     #fsRtDirID,D6                 ; the root
        BRA.S     SETDIR.setDefault
SETDIR.found:
        MOVEQ     #dirNFErr,D0
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     SETDIR.done                   ; a file, not a directory
        MOVE.L    dirDirID(A5),D6
SETDIR.setDefault:
        MOVE.W    vcbVRefNum(A2),DefVRefNum
        MOVEQ     #0,D7                         ; no hint
        BSR.S     SetDefWDCB
        MOVEQ     #0,D0
SETDIR.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GetDir                                                                                    $0055DA
;
; HGetVol: gives the default volume and the default directory. They are in the first WDCB.
;
; In:    A0.L  parameter block
; Out:   D0.W  0 or nsvErr
;        ioVRefNum  the number from the last SetVol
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
        ; from the last SetVol.
        MOVE.W    DefVRefNum,ioVRefNum(A0)
        MOVEQ     #0,D0
GetDir.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; OPENWD                                                                                    $0055FE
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
        BNE.S     OPENWD.done                   ; a different error
        TST.B     D2                            ; the length of the name after the volume part
        BNE.S     OPENWD.done                   ; the name is not correct
        BRA.S     OPENWD.root                   ; only the name of an MFS volume: the root
OPENWD.found:
        MOVEQ     #dirNFErr,D0
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     OPENWD.done                   ; a file, not a directory
        MOVE.L    dirDirID(A5),D6
        CMPI.L    #fsRtDirID,D6
        BEQ.S     OPENWD.root
        MOVEQ     #0,D7                         ; no hint
        BSR.S     PickWDCB
        BRA.S     OPENWD.done
OPENWD.root:
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        MOVEQ     #0,D0
OPENWD.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; SetDefWDCB                                                                                $00563A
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
; FillWDCB                                                                                  $005640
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
; PickWDCB                                                                                  $00565E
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
        BEQ.S     PickWDCB.full                 ; no free WDCB
        BSR.S     FillWDCB
PickWDCB.return:
        MOVE.W    D1,ioVRefNum(A0)
        MOVEQ     #0,D0
        RTS
PickWDCB.full:
        MOVEQ     #tmwdoErr,D0                  ; too many working directories open
        RTS

;---------------------------------------------------------------------------------------------------
; CLOSEWD                                                                                   $0056AA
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
        BHI.S     CLOSEWD.ok                    ; a volume: no error and no work
        BRA.S     CLOSEWD.done                  ; D0 = rfNumErr
CLOSEWD.close:
        SUBI.W    #WDRfnMin,D1                  ; D1 = the offset of the WDCB
        MOVEA.L   WDVCBPtr(A1,D1.W),A2
        TST.W     vcbFSID(A2)
        BEQ.S     CLOSEWD.release               ; this file system
        ; The external file system closes it. It gets the VCB in ReqstVol and the WDCB in D1.
        MOVE.L    A2,ReqstVol
        ADD.L     A1,D1
        MOVEQ     #extFSErr,D0
        BRA.S     CLOSEWD.done
CLOSEWD.release:
        CLR.L     WDVCBPtr(A1,D1.W)             ; 0 = free
CLOSEWD.ok:
        MOVEQ     #0,D0
CLOSEWD.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GETWDINFO                                                                                 $0056E4
;
; Gives the volume, the directory and the process of a working directory. GetWDCBInfo does the work.
;
; In:    A0.L  parameter block: ioWDIndex, ioVRefNum, ioWDProcID
; Out:   D0.W  result code
;        D1.L  address of the WDCB, for an external file system
;        as GetWDCBInfo
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSVOL.a:2709-2720
;---------------------------------------------------------------------------------------------------
GETWDINFO:
        BSR.W     FSQueue                       ; wait until this call is the first in the queue
        BSR.S     GetWDCBInfo
        BNE.S     GETWDINFO.done                ; not found
        EXT.L     D1
        ADD.L     A1,D1                         ; D1 = the address of the WDCB
        MOVE.L    A2,ReqstVol
        BSR.W     CkExtFS                       ; is it for an external file system?
        BNE.S     GETWDINFO.done                ; yes: D0 = extFSErr
        MOVEQ     #0,D0
GETWDINFO.done:
        BRA.W     CmdDone                       ; the end of all calls

;---------------------------------------------------------------------------------------------------
; GetWDCBInfo                                                                               $005700
;
; Finds a working directory by its number or by its position, and copies its data to the parameter
; block. The positions count only the open ones. The caller can select by process and by volume.
;
; Name:  Apple, TFSVOL.a:2725
; In:    A0.L  parameter block:
;              ioWDIndex  above 0 = position, if not = use ioVRefNum
;              ioVRefNum  reference number, or the volume to select, 0 = all volumes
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
        BGT.S     GetWDCBInfo.byIndex           ; by position
        MOVEQ     #0,D1                         ; the high word must be 0 for CkWDRefNum
        MOVE.W    ioVRefNum(A0),D1
        BSR.W     CkWDRefNum
        BEQ.S     GetWDCBInfo.byNumber          ; a correct working directory
        ; Not a working directory. A volume is also good: give its root.
        BSR.W     DtrmV1
        BNE.S     GetWDCBInfo.done              ; not a volume also
        CLR.L     ioWDProcID(A0)
        MOVEQ     #fsRtDirID,D0
        MOVE.L    D0,ioWDDirID(A0)
        MOVE.W    vcbVRefNum(A2),ioWDVRefNum(A0)
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        MOVEQ     #0,D1                         ; no WDCB
        BRA.S     GetWDCBInfo.copyName
GetWDCBInfo.byNumber:
        MOVEQ     #nsvErr,D0
        SUBI.W    #WDRfnMin,D1                  ; D1 = the offset of the WDCB
        TST.L     WDVCBPtr(A1,D1.W)
        BEQ.S     GetWDCBInfo.done              ; does not branch: a free WDCB is an error of CkWDRefNum
        BRA.S     GetWDCBInfo.copy
        ; By position. D2 = the VCB to select, or 0. D3 = the process to select, or 0.
GetWDCBInfo.byIndex:
        MOVEQ     #-$23,D0                      ; not necessary: $00575A does it again
        MOVEQ     #0,D2
        TST.W     ioVRefNum(A0)
        BEQ.S     GetWDCBInfo.count             ; all volumes
        BSR.W     DtrmV3                        ; A2 = the VCB
        BNE.S     GetWDCBInfo.done              ; no such volume
        MOVE.L    A2,D2
GetWDCBInfo.count:
        MOVE.W    ioWDIndex(A0),D4
        MOVE.L    ioWDProcID(A0),D3
        MOVEQ     #nsvErr,D0
        ; Do not use the first 2 WDCBs. Programs do not know them.
        BSR.W     Gt1stWDCB
        BSR.W     GtNxtWDCB
GetWDCBInfo.next:
        BSR.W     GtNxtWDCB
        BCC.S     GetWDCBInfo.done              ; the end of the table: not found
        TST.L     WDVCBPtr(A1,D1.W)
        BEQ.S     GetWDCBInfo.next              ; free: does not count
        TST.L     D3                            ; compare the process?
        BEQ.S     GetWDCBInfo.volume
        CMP.L     WDProcID(A1,D1.W),D3
        BNE.S     GetWDCBInfo.next              ; a different process
GetWDCBInfo.volume:
        TST.L     D2                            ; compare the volume?
        BEQ.S     GetWDCBInfo.countDown
        CMP.L     WDVCBPtr(A1,D1.W),D2
        BNE.S     GetWDCBInfo.next              ; a different volume
GetWDCBInfo.countDown:
        SUBQ.W    #1,D4
        BGT.S     GetWDCBInfo.next              ; not at the position
GetWDCBInfo.copy:
        BSR.S     RetWDInfo                     ; copy the data, A2 = the VCB
GetWDCBInfo.copyName:
        BSR.W     XferVName                     ; D0 = 0: no error
GetWDCBInfo.done:
        TST.W     D0
        RTS
ReadWDCB:
        ; The ReadWDCB call: like GetWDInfo, but it does not wait in the queue, and it does not test
        ; for an external file system. It is for the use of such a file system (TFSVOL.a:85). CmdDone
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
; RetWDInfo                                                                                 $0057A8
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
; RetDefInfo                                                                                $0057AE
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
; CkWDRefNum                                                                                $0057CA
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
        BCC.S     CkWDRefNum.done               ; after the end: error
        SUBQ.W    #2,D1                         ; the size word is not part of a block
        DIVU.W    #WDCBLen,D1
        SWAP      D1                            ; the remainder
        TST.W     D1
        BNE.S     CkWDRefNum.done               ; not the start of a block: error
        MOVE.L    (SP),D1
        SUBI.W    #WDRfnMin,D1
        TST.L     WDVCBPtr(A1,D1.W)             ; a closed WD has no VCB
        BEQ.S     CkWDRefNum.done               ; closed: error
        MOVEQ     #0,D0
CkWDRefNum.done:
        MOVE.L    (SP)+,D1
        TST.W     D0
        RTS
SetUpWDCB:
        ; This code is SetUpWDCB, selector 13 of _HFSDispatch. The trap table enters it, not
        ; CkWDRefNum. The caller is an external file system.
        ; In: A0 = a parameter block with ioVRefNum, ioWDDirID and ioWDProcID. Out: ioVRefNum = the
        ;     new WD, ioResult and D0.W = the error.
        ; The call does not go through the file queue. Thus this code must save the registers and
        ; set A6, the stack of the file system.
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   HFSStkTop,A6
        BSR.W     DtrmV1                        ; find the volume: A2 = its VCB
        BNE.S     CkWDRefNum.setUpExit          ; no such volume: error
        MOVE.L    ioWDDirID(A0),D6
        MOVEQ     #0,D7                         ; the position in the catalog is not known
        BSR.W     PickWDCB                      ; find an equal WDCB, or fill a free one
        BNE.S     CkWDRefNum.setUpExit          ; no free WDCB: error
        MOVE.W    D1,ioVRefNum(A0)              ; PickWDCB wrote this field also
CkWDRefNum.setUpOK:
        MOVEQ     #0,D0
CkWDRefNum.setUpExit:
        MOVEM.L   (SP)+,D3-D7/A1-A6
        MOVE.W    D0,ioResult(A0)               ; the end of a queued call does this, but this call has no queue
        RTS
SetupDef:
        ; This code is SetupDef, selector 14 of _HFSDispatch. It makes a directory the default
        ; directory, again for an external file system.
        ; In: A0 = a parameter block with ioVRefNum, ioWDDirID and ioWDProcID. Out: ioResult and
        ;     D0.W = the error.
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   HFSStkTop,A6
        BSR.W     DtrmV1                        ; find the volume: A2 = its VCB
        BNE.S     CkWDRefNum.setUpExit          ; no such volume: error
        MOVE.W    vcbVRefNum(A2),DefVRefNum     ; the new default volume
        MOVE.L    ioWDDirID(A0),D6
        MOVEQ     #0,D7                         ; the position in the catalog is not known
        BSR.W     SetDefWDCB                    ; fill the first WDCB, the default directory
        BRA.S     CkWDRefNum.setUpOK
MV_GetMFSMap:
        ; _MountVol comes here when the disk is an MFS disk. The code reads the block map of the
        ; volume into memory and does a check of the directory.
        ; In: A2 = the new VCB, with the data of the master directory block. A5 = the cache buffer
        ;     with that block.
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
        BNE.W     MountFreeBlocks               ; no memory: stop the mount
        MOVE.L    A0,vcbMAdr(A2)
        MOVEQ     #2,D3                         ; the master directory block is block 2 of the volume
        ; Copy the map. It can continue in the blocks that follow.
CkWDRefNum.copyMap:
        MOVE.W    0(A5,D7.W),(A0)+
        ADDQ.W    #2,D7                         ; next word of the disk block
        SUBQ.W    #2,D2                         ; number of bytes that remain
        BLE.S     CkWDRefNum.mapIn              ; all of the map is here
        CMPI.W    #$200,D7                      ; end of the disk block?
        BCS.S     CkWDRefNum.copyMap
        ADDQ.W    #1,D3                         ; next disk block
        BSR.W     MFSVolRead                    ; A5 = its buffer
        BNE.S     MFSMtErr                      ; disk error
        MOVEQ     #0,D7                         ; start of the new block
        BRA.S     CkWDRefNum.copyMap
        ; The map and the VCB go to the disk together. If the number of free blocks is different,
        ; the disk has damage.
CkWDRefNum.mapIn:
        BSR.S     CkMFSMap
        BEQ.S     CkMFSVol                      ; the map is good: do a check of the directory
MFSMDBErr:
        MOVEQ     #badMDBErr,D0                 ; the disk has damage
MFSMtErr:
        BSR.S     DisposeMFSMap                 ; D0 = the error
        BRA.W     MountFreeBlocks               ; release the VCB as HFS does

;---------------------------------------------------------------------------------------------------
; DisposeMFSMap                                                                             $005890
;
; Releases the memory of the block map of an MFS volume. The name in the source of Apple is
; MDspsMap.
;
; In:    A2  the VCB
; Out:   none
; Uses:  none
; Name:  ours
; Apple: OS/HFS/MFSVOL.a:150-155
;---------------------------------------------------------------------------------------------------
DisposeMFSMap:
        MOVEM.L   D0/A0,-(SP)                   ; D0 can hold an error code of the caller
        MOVEA.L   vcbMAdr(A2),A0
        _DisposPtr
        CLR.L     vcbMAdr(A2)
        MOVEM.L   (SP)+,D0/A0
        RTS

;---------------------------------------------------------------------------------------------------
; CkMFSMap                                                                                  $0058A4
;
; Counts the free blocks in the block map of an MFS volume and compares the number with the VCB. If
; they are different, the map or the VCB has damage.
;
; In:    A2  the VCB
; Out:   Z set  the numbers are equal
; Uses:  D1, D3, D5
; Apple: OS/HFS/MFSVOL.a:160-173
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
        BNE.S     MFSMtErr                      ; disk error
        ; Release an empty directory block from the cache. Then it does not replace a block with
        ; data.
CkMFSMap.dirBlock:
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
        BEQ.S     CkMFSMap.dirBlock             ; one more directory block
        CMPI.W    #dirFulErr,D0                 ; the usual end of the directory
        BNE.W     MFSMtErr                      ; a disk error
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
; CkFilLen                                                                                  $005944
;
; Corrects the lengths of one fork of an MFS file. It follows the chain of the fork in the block map
; and counts the blocks. If the physical length in the directory is different, the routine writes
; the correct one. Only then does it also decrease a logical length above that.
;
; In:    A2  the VCB
;        A3  the fork in the directory entry: first block (word), logical length (long), physical
;        length (long)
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
; MFSFlush                                                                                  $00599A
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
        BEQ.S     MFSFlush.clean                ; the volume has no drive: do not write
        TST.B     vcbFlags(A2)                  ; bit 7: the VCB has changes
        BPL.S     MFSFlush.caches               ; no changes: write only the cache
        BSR.W     CkMFSMap
        BNE.S     MFSFlush.caches               ; an incorrect map must not go to the disk
        ; Make the first block: the volume data from the VCB, then the map.
        MOVEQ     #2,D3                         ; the master directory block
        BSR.W     MFSMapRead                    ; A5 = a buffer. No read, because the code fills all of it
        BNE.S     MFSFlush.exit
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
MFSFlush.copyMap:
        MOVE.W    (A0)+,0(A5,D7.W)
        ADDQ.W    #2,D7
        SUBQ.W    #2,D2                         ; number of bytes that remain
        BLE.S     MFSFlush.fill                 ; all of the map is out
        CMPI.W    #$200,D7                      ; end of the disk block?
        BCS.S     MFSFlush.copyMap
        ADDQ.W    #1,D3                         ; next disk block
        BSR.W     MFSMapRead                    ; A5 = its buffer
        BNE.S     MFSFlush.exit
        JSR       MarkA5Block(PC)
        MOVEQ     #0,D7
        BRA.S     MFSFlush.copyMap
MFSFlush.fill:
        CMPI.W    #$200,D7                      ; clear the end of the last block
        BCC.S     MFSFlush.caches
        CLR.W     0(A5,D7.W)
        ADDQ.W    #2,D7
        BRA.S     MFSFlush.fill
MFSFlush.caches:
        BSR.W     FlushBuffers                  ; write the cache buffers of this volume
        BNE.S     MFSFlush.exit                 ; does not branch: for MFS, FlushBuffers always gives 0
MFSFlush.clean:
        CLR.B     vcbFlags(A2)                  ; no more changes
        TST.B     FlushOnly
        BNE.S     MFSFlush.ok                   ; the volume stays mounted
        TST.W     vcbDrvNum(A2)
        BEQ.S     MFSFlush.dropVCB              ; off-line: the map is already released
        BSR.W     DisposeMFSMap                 ; release the map
MFSFlush.dropVCB:
        BSR.W     DsposVCB                      ; remove the VCB from the queue
MFSFlush.ok:
        MOVEQ     #0,D0
MFSFlush.exit:
        MOVEM.L   (A6)+,D1-A5
        MOVE.L    (A6)+,-(SP)                   ; back to the A7 stack
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMFSVolInfo                                                                             $005A34
;
; The _GetVolInfo of an MFS volume. This code has no use: no branch and no trap table of this ROM
; goes to it. _GetVolInfo goes to GETVOLINFO, which does the work for HFS and MFS volumes.
;
; In:    A0  the parameter block
;        ioVolIndex  > 0: the number of the volume in the queue. 0: ioVRefNum gives the volume. < 0:
;        the name gives it.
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
        BNE.S     GetMFSVolInfo.exit            ; no such volume: error
        BRA.S     GetMFSVolInfo.info
GetMFSVolInfo.byIndex:
        MOVE.L    VCBQHdr+2,D1                  ; first VCB of the queue
GetMFSVolInfo.nextVCB:
        BEQ.W     NoSuchVolExit                 ; end of the queue: nsvErr
        SUBQ.W    #1,D2                         ; is it this one?
        MOVEA.L   D1,A2                         ; MOVEA keeps the condition codes
        BEQ.S     GetMFSVolInfo.info
        MOVE.L    (A2),D1
        BRA.S     GetMFSVolInfo.nextVCB
        ; Bit 6 of the attributes tells the caller that a file on the volume is open.
GetMFSVolInfo.info:
        BSET      #6,vcbAtrb+1(A2)
        DC.W      $6124                         ; BSR.S Gt1stFCB: first FCB
GetMFSVolInfo.nextFCB:
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BEQ.S     GetMFSVolInfo.copy            ; open file on this volume
        DC.W      $6124                         ; BSR.S GtNxtFCB: next FCB
        BCS.S     GetMFSVolInfo.nextFCB
        BCLR      #6,vcbAtrb+1(A2)              ; no open file
GetMFSVolInfo.copy:
        MOVEQ     #$20,D0                       ; offset of the last word to copy
GetMFSVolInfo.copyWord:
        MOVE.W    vcbCrDate(A2,D0.W),ioVCrDate(A0,D0.W)
        SUBQ.W    #2,D0
        BPL.S     GetMFSVolInfo.copyWord
        BSR.W     XferVName                     ; copy the volume name; D0 = 0
GetMFSVolInfo.exit:
        BRA.W     CmdDone                       ; end of the file call
