; 005A8C-TFSDIR.s
; File system: open, create, delete, move, file information, names (OS/HFS/TFSDIR1-3.a, MFSDIR1-2.a)
; $005A8C-$006968
;
; This module has the calls that use the name of a file or a folder. It finds the item, and then
; reads or changes its directory entry. _Open comes here from the Device Manager. Other traps,
; such as _Create and _Rename, come directly. _CatMove, _DirCreate, _GetCatInfo and _SetCatInfo
; come through _HFSDispatch. The calls for an open file are in 006968-TFSRFN.s.
;
; Each call starts with FSQueue and ends with a jump to CmdDone. The 2 routines are in
; 00404C-SCSIBoot.s.
;
; FROM A NAME TO A FILE. FndFilName does this work for almost all of these calls. It goes through
; a vector to VFNDFILNAME, which continues in FndFN2. The steps are:
;
;     1. DtrmV3 (004838-TFSVOL.s) finds the volume. A name such as Disk:Folder:File starts with the
;        volume name. If not, ioVRefNum selects the volume: 0 = the default, above 0 = a drive,
;        $8001 to $F000 = a working directory, other numbers below 0 = a volume.
;     2. VFNDFILNAME selects the first folder. After a volume name, it is the root (ID 2). If not,
;        it is ioDirID, but only if bit 9 of the trap word is 1 and ioDirID is not 0. In all other
;        conditions, it is the folder of the working directory, the default folder or the root.
;     3. FndFN2 reads one name after the other, up to a colon. CMGETCN gets the record of the name
;        from the catalog, and the ID in this record is the folder for the next name. An empty name
;        between 2 colons is a step up, to the folder that contains the current one.
;
; If the last name is not there, the error is fnfErr. If a folder before it is not there, the
; error is dirNFErr. For _Create, fnfErr is the good result: the name is free.
;
; Programs from before HFS do not know folders. For them, DtrmV1 makes a list of up to 3 folders:
; the given folder, the startup folder and the System Folder. After fnfErr, CmdDone starts the
; call again with the next folder of the list. The list is not for a call with an ioDirID or an
; index, or for a name with a volume or a folder in it.
;
; THE RESULT. If there is no error, FndFilName gives these registers:
;
;     A2   the VCB
;     A4   the last name in the path, and D2 its length
;     A5   HFS: the record in the catalog. MFS: the directory entry
;     D6   HFS: the ID of the folder in which the code looks for the last name.
;     D7   HFS: the number of the catalog node with the record
;
; A5 points into a buffer of the cache. A call that sets data changes it there, and then marks the
; buffer with CMUpdateCN (HFS) or MarkBlock (MFS). CkFilMod is FndFilName with a test for a locked
; volume. After an error it does not come back, but ends the call.
;
; HFS AND MFS. TFSVCBTst looks at the signature in the VCB. For HFS, the routines of
; 007B12-Catalog.s change the catalog. For MFS, a branch goes to code in this module, for example
; to MFSOpen, MFSCreate or FndMFSFile. An MFS volume has one directory without folders. It is a
; group of adjacent blocks, and FndMFSFile reads them from the first one. An entry has:
;
;     0     flags: bit 7 = in use, bit 0 = locked    $18   data fork: logical and physical size
;     1     file type, the version byte              $20   resource fork: the same 3 fields
;     2     16 bytes for the Finder                  $2A   date of creation
;     $12   file number                              $2E   date of change
;     $16   data fork: first allocation block        $32   name, with a length byte
;
; The entries of a block have no space between them, and a flags byte of 0 ends them. An entry
; does not continue in the next block. On MFS, 2 files can have the same name if their types are
; different. For MFS, _DirCreate and _CatMove give an error. _GetCatInfo makes a record for the
; root from the VCB.
;
; OPEN. VFILEOPEN looks for a file control block (FCB) that has the file number 0. Its offset in
; the FCB table is the reference number. The routine copies the sizes and the extents of one fork
; from the directory entry. PermssnChk lets only one FCB write to a fork, but permission 4
; (shared) for all of them is an exception. The FCBs of a file have the same file number and VCB,
; and Gt1stMatch and GtNxtMatch find them. _Delete, _Rename and _GetFileInfo use this too.
;
; INDEX. _GetCatInfo and _GetFileInfo can also give item n of a folder. The VCB keeps the last
; position, thus the next call can continue from there. _GetFileInfo counts only files, and
; _GetCatInfo counts all items. Thus _GetFileInfo starts again from item 1 after a _GetCatInfo by
; index. It also does this after a call that finds an HFS item by its name.
;
; WHERE TO START. Read VFNDFILNAME and FndFN2 first, then FILECREATE and VFILEOPEN with SetupFCB.
; RENAME has special parts, because the name of the root is also the name of the volume.
;
; FAULTS. SetupFCB, CkDirBusy, FILEDELETE, RENAME, FndFN2 and GETFILEINFO have faults. VDTRMV3, in
; 004838-TFSVOL.s, has one for an empty name.

;---------------------------------------------------------------------------------------------------
; Gt1stFCB                                                                                  $005A8C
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
; GtNxtFCB                                                                                  $005A94
;
; Goes to the next FCB.
;
; In:    A1  the array of FCBs
;        D1.W  offset of the current FCB
; Out:   D1.W  offset of the next FCB
;        C set  the offset is in the array. C clear is the end.
; Uses:  D1
; Name:  Apple, TFSDIR1.a:204
; Apple: OS/HFS/TFSDIR1.a:204-206
;---------------------------------------------------------------------------------------------------
GtNxtFCB:
        ADDI.W    #fcbEntLen,D1
        CMP.W     (A1),D1                       ; the first word is the size of the array
        RTS

;---------------------------------------------------------------------------------------------------
; Gt1stMatch                                                                                $005A9C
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
; GtNxtMatch                                                                                $005AAA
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
; OpenRF                                                                                    $005AB4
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
; FILEOPEN                                                                                  $005ABE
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
; VFILEOPEN                                                                                 $005AC4
;
; Opens one fork of a file. It finds a free FCB and the directory entry of the file. Then it copies
; the data of the fork from the entry to the FCB. After that, a read or a write does not use the
; directory. The reference number that the program gets is the offset of the FCB in the array.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioPermssn, ioOwnBuf
;        D1.W  the trap word
; Out:   D0.W  the error: tmfoErr, fnfErr, permErr, opWrErr, or an error of FndFilName
;        ioRefNum  the reference number, or 0 after an error. After opWrErr it is the number of the
;        FCB that has the file open.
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
        BEQ.S     VFILEOPEN.freeFCB             ; found
        BSR.S     GtNxtFCB
        BCS.S     VFILEOPEN.findFCB
        MOVEQ     #tmfoErr,D0                   ; all FCBs are in use
VFILEOPEN.error:
        CLR.W     ioRefNum(A0)                  ; no reference number
VFILEOPEN.exit:
        BRA.W     CmdDone                       ; end of the file call
        ; Find the file. D1 becomes the address of the FCB, and FndFilName keeps it.
VFILEOPEN.freeFCB:
        MOVE.W    D1,ioRefNum(A0)               ; the offset is the reference number
        ADD.L     A1,D1
        BSR.W     FndFilName                    ; A2 = VCB, A5 = the catalog record, A4 and D2 = the name, D6 = the directory
        BNE.S     VFILEOPEN.error               ; no such file, or no such volume
        ; Clear the FCB. The source of Apple gives the reason: an external file system can use an
        ; FCB and not clear it.
        MOVE.L    A0,-(SP)
        MOVEA.L   D1,A0
        MOVEQ     #fcbEntLen/2-1,D0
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
        BNE.S     VFILEOPEN.error               ; it is a directory: we cannot open it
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
        ; The name comes from the program, not from the catalog. Thus small and capital letters can
        ; be different from the name on the disk.
        MOVEQ     #0,D0
        MOVE.W    D2,D0                         ; length of the name
        MOVEA.L   A4,A0
        LEA       fcbCName(A3),A1
        MOVE.B    D0,(A1)+                      ; the length byte
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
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
        ; No: make the FCB free again. PermssnChk gave ioRefNum its value.
        MOVEQ     #fcbEntLen/2-1,D1
VFILEOPEN.clearAgain:
        CLR.W     (A3)+
        DBF       D1,VFILEOPEN.clearAgain
        BRA.W     VFILEOPEN.exit

;---------------------------------------------------------------------------------------------------
; SetupFCB                                                                                  $005BA8
;
; Fills the FCB and ends the _Open call. If the same fork is open through a different FCB, the new
; FCB must get the length from there. The length in the directory can be incorrect, because a write
; changes only the FCBs. A bug prevents this for a resource fork, see below.
;
; In:    A0  the parameter block
;        A2  the VCB
;        A3  the FCB
;        D2.L  file number
;        D3.W  flags and file type
;        D4.W  first block
;        D5.L  logical length
;        D6.L  physical length
;        D7.W  MFS: the directory block. HFS: 0.
; Out:   D0.W  0
; Uses:  D0-D2, D4-D6, A0, A1, A3, A4, and what ExtFSHook and the completion routine change
; Name:  Apple, TFSDIR1.a:497
; Apple: OS/HFS/TFSDIR1.a:497-549
;---------------------------------------------------------------------------------------------------
SetupFCB:
        MOVE.L    D2,(A3)+                      ; fcbFlNm
        MOVE.W    D3,(A3)+                      ; fcbFlags
        MOVE.W    D4,(A3)+                      ; fcbSBlk
        MOVE.L    D5,(A3)+                      ; fcbEOF
        MOVE.L    D6,(A3)+                      ; fcbPLen
        CLR.L     (A3)+                         ; fcbCrPs: the mark is at the start of the file
        MOVE.L    A2,(A3)+                      ; fcbVPtr
        ; The program can give a buffer of 522 bytes for this file. The first 10 bytes are for the
        ; cache, then come the 512 bytes of data.
        MOVEA.L   ioOwnBuf(A0),A4
        MOVE.L    A4,D0
        BEQ.S     SetupFCB.noBuffer             ; no buffer
        CLR.L     (A4)+
        CLR.L     (A4)+
        CLR.W     (A4)
        BSET      #5,(A4)                       ; the buffer is empty
        ADDQ.W    #2,A4                         ; the start of the data
SetupFCB.noBuffer:
        MOVE.L    A4,(A3)+                      ; fcbBfAdr
        MOVE.W    D7,(A3)+                      ; fcbFlPos
        ADDQ.L    #4,A3                         ; fcbClmpSize has its value
        CLR.L     (A3)+                         ; fcbBTCBPtr
        ; Offset 5 of the VCB is the low byte of qType, not vcbFlags. Apple's comment says that the bit
        ; shows that a file was open here, and asks where it has a use (TFSDIR1.a:527). No code in
        ; this ROM was found that reads it.
        BSET      #7,qType+1(A2)
        ; Look for a different FCB with the same fork.
        MOVE.W    ioRefNum(A0),D4               ; the new FCB
        BSR.W     Gt1stMatch
SetupFCB.nextFCB:
        CMP.W     D1,D4
        BEQ.S     SetupFCB.other                ; this is the new FCB
        MOVE.B    fcbMdRByt(A1,D1.W),D5
        MOVE.B    D5,D6
        ; A bug, also in the source of 1994. The fork bit of the new FCB is bit 9 of D3, but D3.B has
        ; bits 0 to 7: for HFS it is 0, for MFS it is the file type. The test below sees only the
        ; fork bit of the other FCB. A new FCB for a resource fork does not get the length of
        ; another FCB of that fork.
        EOR.B     D3,D6                         ; D6 = fcbMdRByt of the other FCB, changed by D3.B
        LSR.B     #2,D6                         ; bit 1, the fork bit, goes into C
        BCC.S     SetupFCB.sameFork             ; for HFS: the other FCB is a data fork
SetupFCB.other:
        BSR.W     GtNxtMatch
        BEQ.S     SetupFCB.nextFCB
        BRA.S     SetupFCB.done                 ; no other FCB
        ; AdjEOF copies the length to all FCBs of the fork, thus one call is sufficient. It also
        ; sets the flag for a changed file. The code puts the initial flags back.
SetupFCB.sameFork:
        JSR       AdjEOF(PC)
        MOVE.B    D5,fcbMdRByt(A1,D1.W)
SetupFCB.done:
        MOVEQ     #0,D0
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; PermssnChk                                                                                $005C06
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
; VPERMSSNCHK                                                                               $005C0C
;
; Looks if a program can open a fork with the permission in ioPermssn. Many programs can read a
; fork, but only one can write to it, unless all of them ask for shared access. The lock bit of the
; directory entry and the write bit of the FCB are the same bit (8), and the routine uses this.
;
; In:    A0  the parameter block. ioPermssn: 0 = what is possible, 1 = read, 2 = write, 3 = read and
;        write, 4 = shared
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
        BEQ.S     VPERMSSNCHK.readOnly          ; read only is always possible
        ; One instruction does 2 operations: it looks at the lock bit, and it gives the permission
        ; to write.
        BSET      #fcbFlgWBit,D3
        BEQ.S     VPERMSSNCHK.noLock            ; the file has no lock
        TST.B     ioPermssn(A0)
        BEQ.S     VPERMSSNCHK.readOnly          ; 0 = what is possible: read only
        CLR.W     ioRefNum(A0)
        MOVEQ     #permErr,D0                   ; the program wants to write, but the file has a lock
        BRA.S     VPERMSSNCHK.return
VPERMSSNCHK.noLock:
        BTST      #2,ioPermssn(A0)              ; permission 4: shared access
        BEQ.S     VPERMSSNCHK.checkOthers
        BSET      #fcbFlgSBit,D3
VPERMSSNCHK.checkOthers:
        BRA.S     VPERMSSNCHK.scan
VPERMSSNCHK.readOnly:
        BCLR      #fcbFlgWBit,D3
        MOVEQ     #0,D0
VPERMSSNCHK.return:
        RTS
        ; The program wants to write. Look at each FCB of this file. If permission 0 finds a fork
        ; that is open for write, it does not change to read only. It gets opWrErr.
VPERMSSNCHK.scan:
        BSR.W     Gt1stMatch
VPERMSSNCHK.nextFCB:
        BNE.S     VPERMSSNCHK.good              ; no more FCBs: good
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
        BRA.S     VPERMSSNCHK.exit
VPERMSSNCHK.good:
        MOVEQ     #0,D0
VPERMSSNCHK.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CreateDir                                                                                 $005C70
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
; FILECREATE                                                                                $005C7C
;
; The trap _Create. It makes a new, empty file. The name must not be in the directory, thus
; FndFilName must give fnfErr. For an HFS volume the catalog manager adds the record.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioFileType (the version byte)
;        D1.W  the trap word
; Out:   D0.W  the error: dupFNErr, dirNFErr, wrgVolTypErr, bdNamErr, vLckdErr, wPrErr, or an error of
;        FndFilName, MFSCreate or CMSVCS
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR1.a:656-711
;---------------------------------------------------------------------------------------------------
FILECREATE:
        BSR.W     FSQueue                       ; wait in the file queue
        BCLR      #dirCN,HFSFlags               ; a file, not a directory
CreateCN:
        ; _DirCreate enters here.
        BSR.W     FndFilName
        BNE.S     FILECREATE.notFound           ; no such name: continue
        MOVEQ     #dupFNErr,D0                  ; the directory has this name
        BRA.S     FILECREATE.exit
FILECREATE.notFound:
        CMPI.W    #fnfErr,D0
        BNE.S     FILECREATE.exit               ; a different error
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     FILECREATE.exit               ; it has a lock
        BSR.W     TFSVCBTst
        BEQ.S     FILECREATE.hfs                ; HFS volume
        BTST      #dirCN,HFSFlags
        BEQ.W     MFSCreate                     ; a file on an MFS volume
        MOVEQ     #wrgVolTypErr,D0              ; MFS has no directories
        BRA.S     FILECREATE.exit
        ; This is an HFS volume. D1 = the version byte in the high word, and the record type in the
        ; low word.
FILECREATE.hfs:
        MOVE.B    ioFileType(A0),D1
        SWAP      D1
        MOVE.B    #cmFilCN,D1
        BTST      #dirCN,HFSFlags
        BEQ.S     FILECREATE.create
        MOVE.B    #cmDirCN,D1
FILECREATE.create:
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
        BNE.S     FILECREATE.exit
        MOVEQ     #dirNFErr,D0                  ; there is no such directory
        BRA.S     FILECREATE.exit
FILECREATE.made:
        BTST      #dirCN,HFSFlags
        BEQ.S     FILECREATE.noError
        MOVE.L    D1,ioDirID(A0)                ; give the ID of the new directory
FILECREATE.noError:
        MOVEQ     #0,D0
FILECREATE.exit:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; PushCName                                                                                 $005CF8
;
; Makes a Pascal string on the A6 stack from a name in the path name of the caller. The catalog
; manager must have the name as a string with a length byte. PopCName removes it.
;
; In:    A4  the characters
;        D2.W  number of characters
;        A6  the stack of the file system
; Out:   A0  the string, or 0 if there are no characters
;        D2.W  number of characters, made even, for PopCName.
;        A6  the new top of the stack: a word with the length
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
; PopCName                                                                                  $005D28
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
        BNE.S     PopCName.mfsExit              ; no
        BRA.W     SetupFCB
        CLR.W     ioRefNum(A0)                  ; no code goes here
PopCName.mfsExit:
        BRA.W     CmdDone
MFSCreate:
        ; The _Create of a file on an MFS volume. A2 = the VCB, A4 = the name, D2.W = its length.
        TST.W     D2
        BEQ.S     PopCName.badName              ; an empty name is not correct
        ; A colon divides the names of a path, thus a name on the disk must not have one.
        MOVE.W    D2,D0
PopCName.nextChar:
        SUBQ.W    #1,D0
        BLT.S     PopCName.makeEntry            ; no colon: good
        CMPI.B    #':',0(A4,D0.W)
        BNE.S     PopCName.nextChar
PopCName.badName:
        MOVEQ     #bdNamErr,D0
PopCName.createExit:
        BRA.W     CmdDone                       ; end of the file call
PopCName.makeEntry:
        BSR.S     FndFilSpc                     ; A5 = space for the entry, D5 = its length
        BNE.S     PopCName.createExit           ; the directory is full, or a disk error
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
        BRA.S     PopCName.createExit

;---------------------------------------------------------------------------------------------------
; MFSCtlFlush                                                                               $005DDA
;
; Writes the changed directory blocks of an MFS volume to the disk, but only if the cache is almost
; full of them. FlushCache makes that decision: it writes when not more than a quarter of the
; buffers are free or have no changes.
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
; FndFilSpc                                                                                 $005DE8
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
        BRA.S     FndFilSpc.blockRead
FndFilSpc.nextBlock:
        BSR.W     MFSRdNxtDB
FndFilSpc.blockRead:
        BNE.S     FndFilSpc.return              ; no more blocks, or a disk error
        MOVEQ     #0,D0
FndFilSpc.nextEntry:
        TST.B     flFlags(A5,D0.W)
        BEQ.S     FndFilSpc.space               ; no more entries in this block
        BSR.S     GtNxEntry
        BCS.S     FndFilSpc.nextEntry           ; one more entry is possible in this block
FndFilSpc.space:
        MOVE.W    D0,D4
        ADD.W     D5,D4
        CMPI.W    #bufSiz,D4
        ; The entry must end before the end of the block. If it ends at the last byte, the code also
        ; goes to the next block.
        BCC.S     FndFilSpc.nextBlock
        JSR       MarkA5Block(PC)               ; the caller will change the buffer
        LEA       0(A5,D0.W),A5
        CLR.L     vcbDirIndex(A2)               ; GetFileInfo by index must start again
        MOVEQ     #0,D0
FndFilSpc.return:
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; GtNxEntry                                                                                 $005E24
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
; Gt1stWDCB                                                                                 $005E3A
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
; GtNxtWDCB                                                                                 $005E42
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
; Gt1stWDVMatch                                                                             $005E4A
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
WDVMatchLoop:
        CMPA.L    WDVCBPtr(A1,D1.W),A2
        BEQ.S     WDVMatchRTS                   ; found: Z is set

;---------------------------------------------------------------------------------------------------
; GtNxtWDVMatch                                                                             $005E52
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
        BCS.S     WDVMatchLoop                  ; one more WDCB
        MOVE.W    #0,CCR                        ; the end: clear Z
WDVMatchRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; CkDirBusy                                                                                 $005E5C
;
; Looks if a directory is open as a WD (working directory). _Delete must not remove such a
; directory.
;
; A bug: the routine also examines the second WDCB, which is not a WD. VDTRMV1 puts a directory of
; the search path into it, and it stays there after the call. Thus _Delete can give fBsyErr for an
; empty directory that is not open.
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
; CkFileBusy                                                                                $005E82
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
; FILEDELETE                                                                                $005EA6
;
; The trap _Delete. It removes a file or an empty directory. The file must not be open and must not
; have a lock. For a file, the routine first releases the disk blocks of the 2 forks, then it
; removes the record from the catalog.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error: fLckdErr, fBsyErr (open, or the directory is not empty), or an error of
;        CkFilMod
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
        BNE.S     FILEDELETE.exit
        BCLR      #dirCN,HFSFlags
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     FILEDELETE.notDir
        BSET      #dirCN,HFSFlags
        BSR.S     CkDirBusy                     ; is it open as a WD?
        BRA.S     FILEDELETE.checked
FILEDELETE.notDir:
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     FILEDELETE.delete             ; not a file and not a directory
        MOVE.L    D2,-(A6)                      ; CkFileBusy changes D2, the length of the name
        BSR.S     CkFileBusy
        MOVE.L    (A6)+,D2
        TST.W     D0
FILEDELETE.checked:
        BNE.S     FILEDELETE.exit               ; it is open: error
FILEDELETE.delete:
        BSR.W     PushCName                     ; A0 = the name with a length byte
        MOVE.L    D2,-(A6)
        MOVE.L    D7,D2                         ; position in the catalog
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     FILEDELETE.noBlocks           ; a directory has no blocks
        MOVE.L    filFlNum(A5),D0
        JSR       TrashFBlocks(PC)              ; remove the blocks of the file from the cache
        MOVE.L    D6,D0                         ; the directory of the file
        JSR       FXM(PC)                       ; release the blocks on the disk
        BNE.S     FILEDELETE.exit
FILEDELETE.noBlocks:
        MOVE.L    D6,D0                         ; the directory of the record
        JSR       CMDELETECN(PC)                ; remove the record from the catalog
        MOVE.L    (A6)+,D2
        BSR.W     PopCName
        ; A positive error is from the catalog manager. The end of the file call changes each
        ; positive error to fsDSIntErr. This code looks for only one of them. Thus a _Delete of the
        ; root directory gives fsDSIntErr. The Apple source of 1994 gives paramErr
        ; (TFSDIR2.a:295-297). But if a WDCB has the root directory, CkDirBusy gives fBsyErr first.
        ; The first WDCB has the default directory. The second one has a directory that VDTRMV1 put
        ; there.
        CMPI.W    #cmnotempty,D0
        BNE.S     FILEDELETE.exit
        MOVEQ     #fBsyErr,D0                   ; the directory is not empty
FILEDELETE.exit:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; RENAME                                                                                    $005F1C
;
; The trap _Rename. It gives a new name to a file, a directory or a volume. The 2 names must be in
; the same directory. The name of the root directory is also the name of the volume, thus the
; routine keeps the 2 names equal, up to 27 characters.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioNewName. To rename a volume,
;        ioNewName is the new volume name with a colon after it.
;        D1.W  the trap word
; Out:   D0.W  the error: bdNamErr, dupFNErr, fLckdErr, or an error of FndFilName or CVFlgs
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSDIR2.a:333-556
;---------------------------------------------------------------------------------------------------
RENAME:
        BSR.W     FSQueue                       ; wait in the file queue
        ; Find the volume of the new name. A volume name in it is not necessary.
        MOVE.L    ioNewName(A0),D2
        BSR.W     VDTRMV2                       ; D2, A4 = the name after the colon, D3 = length of the volume name
        BNE.W     RENAME.newVolume              ; no such volume: it can be the new name of a volume
        TST.W     D2
        BEQ.W     RENAME.volume                 ; only a volume name
        MOVEA.L   A2,A1                         ; volume of the new name
        MOVE.W    D3,D7                         ; not 0: the new name has a volume name in it
        MOVEM.L   D2/A4,FSTemp8                 ; keep the new name
        BSR.W     DtrmV3                        ; volume of the old name
        BNE.S     RENAME.fail                   ; no such volume
        CMPA.L    A1,A2
        BEQ.S     RENAME.sameVolume             ; the same volume
        TST.W     D7
        BEQ.S     RENAME.sameVolume             ; the new name has no volume name: use the volume of the old name
RENAME.badName:
        MOVEQ     #bdNamErr,D0                  ; a file cannot go to a different volume or directory
RENAME.fail:
        CMPI.W    #btexists,D0                  ; a code of the B*-tree. CMRENAMECN gives cmexists ($31), not btexists ($21)
        BNE.S     RENAME.exit
        MOVEQ     #dupFNErr,D0
RENAME.exit:
        BRA.W     CmdDone                       ; end of the file call
RENAME.sameVolume:
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     RENAME.fail                   ; it has a lock
        BSR.W     TFSVCBTst
        BNE.W     MFSRename                     ; MFS volume
        ; HFS volume. Find the file with the old name.
        BSR.W     FndFilName                    ; A5 = the record, D6 = its directory, D7 = position in the catalog
        BNE.S     RENAME.fail                   ; no such file
        MOVEQ     #fLckdErr,D0
        BTST      #filWrtFlag,filFlags(A5)
        BNE.S     RENAME.fail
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
        BNE.S     RENAME.fail                   ; a different error
        CMP.L     D4,D6                         ; the 2 directories
        BNE.W     RENAME.badName                ; not the same: _Rename does not move a file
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
        BNE.W     RENAME.fail
        CMPI.L    #fsRtParID,D6
        BEQ.W     RENAME.fail                   ; the root has no FCB
        ; The file can be open. Each FCB has the name and the position in the catalog, thus change
        ; them too.
        MOVEM.L   FSTemp8,D2/A4
        BSR.W     PushCName
        MOVE.L    D2,-(A6)
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        JSR       CMGETCN(PC)                   ; A1 = the new record
        MOVE.L    (A6)+,D2
        BSR.W     PopCName
        TST.W     D0
        BNE.W     RENAME.fail
        MOVE.B    D2,D3                         ; length of the new name
        MOVEA.L   A1,A5
        MOVEA.L   A4,A0                         ; the characters
        ; Error in the ROM: the code does not look at the type of the record. For a directory,
        ; offset $14 is not a file number, but the end of dirBkDat and the first word of dirUsrInfo.
        ; If an open file has that number, its FCB gets the name of the directory. The Apple source
        ; of 1994 looks at the type (TFSDIR2.a:485).
        MOVE.L    filFlNum(A5),D2
        BSR.W     Gt1stMatch
        BNE.W     RENAME.fail                   ; the file is not open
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
RENAME.ok:
        MOVEQ     #0,D0
RENAME.out:
        BRA.W     RENAME.fail
        ; The new name has an unknown volume name. This is correct only if the caller renames a
        ; volume.
RENAME.newVolume:
        CMPI.W    #nsvErr,D0
        BNE.S     RENAME.out
        TST.W     D2
        BNE.W     RENAME.badName                ; there is a file name after the colon, or no colon
RENAME.volume:
        TST.W     D3                            ; length of the volume name
        BEQ.S     RENAME.out                    ; the name is only a colon: no change. D0 is 0, or nsvErr for an incorrect ioVRefNum
        BSR.W     DtrmV3                        ; the volume that gets the name
        BNE.S     RENAME.out
        BSR.W     CVFlgs                        ; can we write on it?
        BNE.S     RENAME.out
        CMPI.W    #TSigWord,vcbSigWord(A2)      ; the same test as TFSVCBTst
        BEQ.S     RENAME.hfsVolume
        TST.W     vcbDrvNum(A2)
        ; An MFS volume that is off-line does not get the name, but D0 is 0. Thus the caller gets no
        ; error.
        BEQ.S     RENAME.out
        BRA.S     RENAME.setName
RENAME.hfsVolume:
        BSR.W     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.S     RENAME.out
        ; A name of more than 27 characters gives no error here. The VCB gets the first 27, and the
        ; catalog gets the name from the VCB. The Apple source of 1994 gives bdNamErr
        ; (TFSDIR2.a:515-516).
RENAME.setName:
        MOVEA.L   ioNewName(A0),A1
        BSR.W     SetVolName                    ; change the VCB. SetVolName stops at the colon
        BSR.W     TFSVCBTst
        BNE.S     RENAME.ok                     ; MFS keeps the name only in the volume data
        MOVEQ     #0,D2                         ; position in the catalog is not known
        MOVEQ     #fsRtDirID,D0
        MOVEA.L   D2,A0                         ; no name: the directory itself
        LEA       vcbVN(A2),A1                  ; the new name
        JSR       CMRENAMECN(PC)                ; rename the root directory also
        BRA.W     RENAME.fail

;---------------------------------------------------------------------------------------------------
; TFMOVE                                                                                    $0060D8
;
; Selector 5 of _HFSDispatch, _CatMove. It moves a file or a directory to a different directory on
; the same volume. Only the catalog changes, not the data on the disk. The new directory comes from
; ioNewName, ioNewDirID, or the 2 together.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioNewName, ioNewDirID
;        D1.W  the trap word
; Out:   D0.W  the error: bdNamErr (a different volume, or the target is not a directory), paramErr
;        (an MFS volume), dupFNErr, badMovErr, or an error of FndFilName or CVFlgs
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
        BNE.S     TFMOVE.exit                   ; no such volume
        CMPA.L    A1,A2
        BEQ.S     TFMOVE.sameVolume             ; the same volume
        TST.W     D7
        BEQ.S     TFMOVE.sameVolume             ; the new name has no volume name: use the volume of the file
TFMOVE.badName:
        MOVEQ     #bdNamErr,D0
TFMOVE.exit:
        BRA.W     CmdDone                       ; end of the file call
TFMOVE.sameVolume:
        BSR.W     CVFlgs                        ; can we write on the volume?
        BNE.S     TFMOVE.exit
        BSR.W     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.S     TFMOVE.exit
        MOVEQ     #paramErr,D0
        BSR.W     TFSVCBTst
        BNE.S     TFMOVE.exit                   ; MFS has no directories
        ; Find the file.
        BSR.W     FndFilName                    ; A5 = the record, D6 = its directory, D7 = position in the catalog
        BNE.S     TFMOVE.exit                   ; no such file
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
        ; gives the record of the directory. Thus D2 is not 0 here, and the BRA has no use.
        CMPI.W    #bdNamErr,D0
        BNE.S     TFMOVE.exit
        TST.W     D2                            ; length of the name
        BNE.S     TFMOVE.badName                ; the name is incorrect
        BRA.S     TFMOVE.move
TFMOVE.found:
        CMPI.B    #cdrDirRec,(A5)
        BNE.S     TFMOVE.badName                ; the target is a file
        MOVE.L    dirDirID(A5),D6               ; the new directory
        MOVEQ     #0,D7                         ; position in the catalog is not known
TFMOVE.move:
        MOVEM.L   FSTemp8,D2/A4
        CMP.L     D4,D6
        BEQ.S     TFMOVE.ok                     ; the file is in that directory: no move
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
        BRA.W     TFMOVE.exit
TFMOVE.moved:
        MOVE.L    D3,D2                         ; the file number
        BEQ.S     TFMOVE.ok                     ; a directory has no FCB
        BSR.W     Gt1stMatch
        BNE.S     TFMOVE.ok                     ; the file is not open
TFMOVE.nextFCB:
        MOVE.L    D7,fcbCatPos(A1,D1.W)
        MOVE.L    D6,fcbDirID(A1,D1.W)          ; the new directory
        BSR.W     GtNxtMatch
        BEQ.S     TFMOVE.nextFCB
TFMOVE.ok:
        MOVEQ     #0,D0
        BRA.W     TFMOVE.exit
MFSDelete:
        ; The _Delete of a file on an MFS volume. A1 = the cache buffer, A2 = the VCB, A5 = the
        ; directory entry.
        MOVEQ     #fLckdErr,D0
        BTST      #0,flFlags(A5)
        BNE.S     TFMOVE.mfsExit
        BSR.W     CkFileBusy
        BNE.S     TFMOVE.mfsExit                ; the file is open: error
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
TFMOVE.mfsExit:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; GtEntryLen                                                                                $00620C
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
; RemovEntry                                                                                $00621C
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
        BNE.S     RemovEntry.renameExit         ; the name is in use, or a different error
RemovEntry.findOld:
        BSR.W     FndFilName                    ; A5 = the entry, A1 = its cache buffer
        BNE.S     RemovEntry.renameExit
        MOVEQ     #fLckdErr,D0
        BTST      #0,flFlags(A5)
        BNE.S     RemovEntry.renameExit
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
        BSR.W     MarkVCBTime                   ; the volume has a change
        BSR.W     MFSCtlFlush                   ; write the directory if the cache is almost full
        MOVEQ     #0,D0
RemovEntry.renameExit:
        BRA.W     CmdDone                       ; end of the file call
        ; There is no space for the longer name. Put the old entry back. It can go to a different
        ; position, and then the sequence of the files changes.
RemovEntry.noSpace:
        MOVE.B    flNam(A6),D2                  ; length of the old name
        BSR.W     FndFilSpc
        BEQ.S     RemovEntry.putBack
        MOVEA.L   A4,A6
        MOVEQ     #fsRnErr,D0                   ; the file is no longer in the directory
        BRA.S     RemovEntry.renameExit
RemovEntry.putBack:
        MOVEA.L   A5,A3
RemovEntry.copyOld:
        MOVE.W    (A6)+,(A5)+
        CMPA.L    A6,A4
        BNE.S     RemovEntry.copyOld
        BSR.S     AdjFlPos
        MOVEQ     #dirFulErr,D0
        BRA.S     RemovEntry.renameExit

;---------------------------------------------------------------------------------------------------
; AdjFlPos                                                                                  $0062DE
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
; SETFILTYPE                                                                                $0062F8
;
; The trap _SetFilType. It changes the type (version byte) of a file on an MFS volume. On MFS, files
; with the same name and different types are different files. Thus the routine first makes sure that
; no file has the name with the new type. HFS does not have such a byte, and an HFS volume always
; gives an error.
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
; SetFilLock                                                                                $006330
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
; RSTFILLOCK                                                                                $00633A
;
; The trap _RstFilLock. It clears the lock bit of a file. _SetFilLock uses the same code. If the bit
; already has the correct value, the routine does not write to the disk.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS)
;        D1.W  the trap word
; Out:   D0.W  the error: fnfErr (also for a directory), or an error of CkFilMod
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
        BNE.S     RSTFILLOCK.noChange           ; it had a lock before
        BRA.S     SRFLXit1
RSTFILLOCK.unlock:
        BCLR      #filWrtFlag,filFlags(A5)
        BEQ.S     RSTFILLOCK.noChange           ; it had no lock before
SRFLXit1:
        ; SetFileInfo and SetCatInfo also end here: write the changed record in the catalog.
        MOVE.L    D7,D2                         ; position in the catalog, but 0 if the last name is a request for a parent
        JSR       CMUpdateCN(PC)
        BRA.S     SRFLXit3
RSTFILLOCK.noChange:
        MOVEQ     #0,D0
SRFLXit3:
        BRA.W     CmdDone                       ; end of the file call

;---------------------------------------------------------------------------------------------------
; SETFILEINFO                                                                               $00637C
;
; The trap _SetFileInfo. It changes the Finder data and the 2 dates of a file. A lock on the file
; does not prevent this.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFlUsrWds, ioFlCrDat, ioFlMdDat
;        D1.W  the trap word
; Out:   D0.W  the error: fnfErr (also for a directory), or an error of CkFilMod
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
; SetCatInfo                                                                                $0063AE
;
; Selector 10 of _HFSDispatch, _SetCatInfo. It changes the Finder data and the 3 dates of a file or
; a directory. For an MFS volume it is the same as _SetFileInfo.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFlUsrWds, ioFlxFndrInfo,
;        ioFlCrDat, ioFlMdDat, ioFlBkDat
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
        BNE.S     SetCatInfo.update
        MOVEM.L   ioDrUsrWds(A0),D1-D4          ; 16 bytes for the Finder
        MOVEM.L   D1-D4,dirUsrInfo(A5)
        MOVEM.L   ioDrFndrInfo(A0),D0-D3        ; 16 more bytes for the Finder
        MOVEM.L   D0-D3,dirFndrInfo(A5)
        MOVEM.L   ioDrCrDat(A0),D0-D2           ; date of creation, date of change, date of backup
        MOVEM.L   D0-D2,dirCrDat(A5)
SetCatInfo.ok:
        MOVEQ     #0,D0
SetCatInfo.update:
        BRA.W     SRFLXit1

;---------------------------------------------------------------------------------------------------
; CkFilMod                                                                                  $006420
;
; Finds a file and makes sure that the volume permits a change. After an error it does not return to
; its caller, but ends the file call with that error. This makes each caller shorter.
;
; In:    as for VFNDFILNAME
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
; FndFilName                                                                                $006436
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
; VFNDFILNAME                                                                               $00643C
;
; Finds the volume and the first directory for a name. Then it continues into FndFN2, which looks
; for the name. If the name starts with a volume name, the first directory is the root directory. If
; not, it is ioDirID, when the trap has the HFS bit and ioDirID is not 0. If that is not the case,
; it is the directory of the WD, or the root directory.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFileType (MFS), ioTrap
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
        ; and reads the bytes after the name. The call then gives dirNFErr or bdNamErr for a correct
        ; directory. The Apple source of 1994 corrects this (TFSVOL.a:1699).
        BEQ.S     VFNDFILNAME.volumeFound
FndFNRTS:
        RTS
VFNDFILNAME.volumeFound:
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
; FndFN2                                                                                    $006470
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
; Out:   as for VFNDFILNAME. Errors: dirNFErr (a directory in the path), fnfErr (the last name),
;        bdNamErr (a name has more than 31 characters)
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
        BRA.W     FndFN2.return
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
        ; look for the directory again, and give dirNFErr ($005CE2). The patch of Apple for this is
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
FndFN2.return:
        MOVEM.L   (A6)+,D1/A0-A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; ExtOffLinCk                                                                               $006560
;
; Makes sure that this file system can use a volume: it is not for an external file system, and it
; is on-line.
;
; In:    A2  the VCB
; Out:   D0.W  0, extFSErr or volOffLinErr. The condition codes agree with it.
;        ReqstVol  the VCB, for an external file system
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
; GetCatInfo                                                                                $006576
;
; Selector 9 of _HFSDispatch, _GetCatInfo. It gives all data of a file or a directory. The code is
; in GETFILEINFO. The bit hfsReq tells that code which of the 2 calls it is.
;
; In:    A0  the parameter block. ioFDirIndex: > 0 = the item with this number in the directory, 0 =
;        the item with the name, < 0 = the directory itself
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
; GETFILEINFO                                                                               $006588
;
; The trap _GetFileInfo. It gives the data of a file to the caller, from a name or from an index. If
; the file is open, the lengths come from the FCB, because the directory can have incorrect lengths.
; An index counts only files, not directories. The VCB keeps the position of the last file that the
; routine found. Thus a loop through all files does not start again each time.
;
; In:    A0  the parameter block: ioFileName, ioVRefNum, ioDirID, ioFDirIndex (> 0 = the file with
;        this number, if not, use the name)
;        D1.W  the trap word
; Out:   D0.W  the error: fnfErr, dirNFErr, or an error of FndFilName
;        ioFlAttrib  bit 0 = lock, bit 2 = resource fork is open, bit 3 = data fork is open, bit 4 =
;        directory, bit 7 = one of the 2 forks is open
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
        BGT.S     GETFILEINFO.byIndex           ; > 0: by index
        ; By name. An MFS volume gives bdNamErr if ioFileName is 0, or if no name follows the volume
        ; name. Then the caller gets a false record of the root directory. _GetFileInfo also gets it,
        ; but it must give only files. The Apple source of 1994 corrects this (TFSDIR3.a:607-609).
        BSR.W     FndFilName
        BEQ.S     GETFILEINFO.byName
        CMPI.W    #bdNamErr,D0
        BNE.W     GETFILEINFO.exit
        TST.B     D2                            ; length of the name
        BNE.W     GETFILEINFO.exit              ; the name is incorrect
        BRA.S     GETFILEINFO.fakeRoot          ; no name: the root directory
GETFILEINFO.byName:
        BSR.W     TFSVCBTst
        BNE.W     GETFILEINFO.mfsInfo           ; MFS volume
        MOVE.L    D6,D1                         ; the parent directory. If the last name is empty, it is not the parent
        BRA.W     GETFILEINFO.haveRecord
GetDirInfo:
        ; By index, or the directory itself. First find the volume and the directory.
        MOVEQ     #0,D1                         ; index 0 = the directory itself
GETFILEINFO.byIndex:
        BSET      #skipPMSP,HFSFlags            ; do not try the search path after fnfErr
        BSR.W     DtrmV1                        ; A2 = VCB, A3 = WDCB or 0
        BNE.W     GETFILEINFO.exit              ; no such volume
        BSR.S     ExtOffLinCk                   ; it must be on-line, and it must be our volume
        BNE.W     GETFILEINFO.exit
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
        BEQ.S     GETFILEINFO.hfs               ; HFS volume
        MOVEQ     #dirNFErr,D0                  ; MFS has only the root directory
        CMPI.L    #fsRtDirID,D6
        BNE.W     GETFILEINFO.exit
        TST.W     D1
        BGT.W     GETFILEINFO.mfsByIndex        ; MFS file by index
        ; Make a false record for the root directory of an MFS volume. Its fields come from the VCB.
        ; An empty name on an HFS volume can also come here, because of the error at VFNDFILNAME. FndFN2
        ; then gives bdNamErr, and the low byte of the address of the name is 0.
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
        BEQ.S     GETFILEINFO.ok                ; the caller does not want the name
        TST.W     ioFDirIndex(A0)
        BEQ.S     GETFILEINFO.ok                ; the caller gave the name
        MOVEA.L   D0,A1
        LEA       vcbVN(A2),A0                  ; the volume name is the name of the root
        MOVEQ     #1,D0                         ; for the length byte
        ADD.B     (A0),D0
        _BlockMove
GETFILEINFO.ok:
        MOVEQ     #0,D0
        BRA.S     GETFILEINFO.exit
GETFILEINFO.hfs:
        MOVEQ     #fsRtParID,D0                 ; directory 1 has no record
        CMP.L     D0,D6
        BEQ.S     GETFILEINFO.notFound
        TST.W     D1
        BNE.S     GETFILEINFO.indexed
        ; The directory itself.
        MOVEM.L   A0-A1,-(A6)
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        SUBA.L    A0,A0                         ; no name: the directory itself
        JSR       CMGETCN(PC)                   ; A1 = the record, A0 = its key, D2 = its position
        BNE.S     GETFILEINFO.lookupError
        MOVE.L    D2,D7
        BRA.S     GETFILEINFO.gotItem
        ; By index. _GetCatInfo counts all items. Thus the index is also the position in the
        ; directory.
GETFILEINFO.indexed:
        BTST      #hfsReq,HFSFlags
        BNE.S     GETFILEINFO.anyItem           ; _GetCatInfo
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
        BNE.S     GETFILEINFO.lookupError       ; no more items, or an error
        MOVE.L    D2,D7
        ADDQ.W    #1,D1
        CMPI.B    #cdrFilRec,(A1)
        BNE.S     GETFILEINFO.nextItem          ; a directory: do not count it
        DBF       D5,GETFILEINFO.nextItem       ; skip this file
        BRA.S     GETFILEINFO.gotItem
GETFILEINFO.lookupError:
        MOVEM.L   (A6)+,A0-A1
        CMPI.W    #cmnotfound,D0
        BNE.S     GETFILEINFO.exit
GETFILEINFO.notFound:
        MOVEQ     #fnfErr,D0
GETFILEINFO.exit:
        BRA.W     CmdDone                       ; end of the file call
        ; _GetCatInfo by index. CMGETOFF keeps its position in the same VCB fields as the code
        ; above, but this index counts directories too. The value -1 is higher than each index, thus
        ; the next _GetFileInfo starts again.
GETFILEINFO.anyItem:
        MOVEM.L   A0-A1,-(A6)
        MOVE.W    #-1,vcbDirIndex(A2)
        MOVE.L    D6,D0
        MOVE.L    D7,D2
        SUBA.L    A0,A0
        JSR       CMGETOFF(PC)
        BNE.S     GETFILEINFO.lookupError
        ; Copy the name to the caller.
GETFILEINFO.gotItem:
        LEA       ckrCName(A0),A3
        MOVE.L    ckrParID(A0),D1
        MOVEA.L   A1,A5                         ; the record
        MOVEM.L   (A6)+,A0-A1
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETFILEINFO.haveRecord        ; the caller does not want the name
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
GETFILEINFO.haveRecord:
        BTST      #hfsReq,HFSFlags
        BNE.S     GETFILEINFO.catalog           ; _GetCatInfo
        CMPI.B    #cdrFilRec,(A5)
        BNE.S     GETFILEINFO.notFound          ; _GetFileInfo does not give directories
        LEA       ioFlAttrib(A0),A4
        MOVEQ     #$18,D0                       ; up to ioFlMdDat
        LEA       filFlags(A5),A3
GETFILEINFO.copyFile:
        MOVE.W    (A3)+,(A4)+
        DBF       D0,GETFILEINFO.copyFile
        BCLR      #ioDirFlg,ioFlAttrib(A0)
        ; Is the file open? Look at each FCB of the file. The code for MFS volumes also comes here.
GETFILEINFO.openForks:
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
        BRA.W     GETFILEINFO.exit
        ; Copy all data for _GetCatInfo.
GETFILEINFO.catalog:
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
        BRA.W     GETFILEINFO.openForks
        ; A directory has a different sequence of fields, thus the code copies them one by one.
GETFILEINFO.directory:
        CMPI.B    #cdrDirRec,(A5)
        BNE.W     GETFILEINFO.notFound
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
        BRA.W     GETFILEINFO.exit
SetMFlType:
        ; The end of _SetFilType for an MFS volume. A1 = the cache buffer, A5 = the directory entry.
        MOVE.B    ioNewType(A0),flTyp(A5)
        BRA.S     GETFILEINFO.mfsChanged
ChgMFlLock:
        ; The end of _SetFilLock and _RstFilLock for an MFS volume.
        TST.B     FLckUnlck
        BEQ.S     GETFILEINFO.mfsUnlock
        BSET      #0,flFlags(A5)
        BNE.S     GETFILEINFO.mfsDone           ; it had a lock before
        BRA.S     GETFILEINFO.mfsChanged
GETFILEINFO.mfsUnlock:
        BCLR      #0,flFlags(A5)
        BEQ.S     GETFILEINFO.mfsDone           ; it had no lock before
GETFILEINFO.mfsChanged:
        MOVEA.L   A1,A0
        JSR       MarkBlock(PC)                 ; the cache must write this block
        BSR.W     MFSCtlFlush                   ; write the directory if the cache is almost full
GETFILEINFO.mfsDone:
        MOVEQ     #0,D0
        BRA.W     CmdDone
SetMFlInfo:
        ; The end of _SetFileInfo and _SetCatInfo for an MFS volume.
        MOVEM.L   ioFlUsrWds(A0),D1-D4          ; 16 bytes for the Finder
        MOVEM.L   D1-D4,flUsrWds(A5)
        MOVEM.L   ioFlCrDat(A0),D1-D2           ; date of creation, date of change
        MOVEM.L   D1-D2,flCrDat(A5)
        BRA.S     GETFILEINFO.mfsChanged
FndMFSFile:
        ; The end of FndFN2 for an MFS volume: look for a name in the directory. The type byte must
        ; be equal also. The code reads the blocks from the first one, and stops after vcbNmFls
        ; files.
        ; In: A0 = the parameter block, A2 = the VCB, A4 and D2 = the name. Out: D0.W = fnfErr,
        ;     bdNamErr, a disk error or 0, A1 = the cache buffer, A5 = the entry.
        MOVEA.L   (SP)+,A3                      ; the A7 stack changes during an asynchronous read
        TST.B     D2
        BNE.S     GETFILEINFO.mfsName
        MOVEQ     #bdNamErr,D0                  ; no name
        BRA.S     GETFILEINFO.mfsReturn
GETFILEINFO.mfsName:
        MOVE.W    vcbNmFls(A2),D7
        BEQ.S     GETFILEINFO.mfsNotFound       ; the volume has no files
        BSR.W     MFSRd1stDB                    ; A5 = first block of the directory
GETFILEINFO.blockRead:
        BEQ.S     GETFILEINFO.scanBlock
        CMPI.W    #dirFulErr,D0                 ; the end of the directory
        BNE.S     GETFILEINFO.mfsReturn         ; a disk error
GETFILEINFO.mfsNotFound:
        MOVEQ     #fnfErr,D0
        BRA.S     GETFILEINFO.mfsReturn
GETFILEINFO.scanBlock:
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
        BEQ.S     GETFILEINFO.mfsNotFound
        MOVE.W    D4,D0
        BSR.W     GtNxEntry                     ; D0 = offset of the next entry
        BCS.S     GETFILEINFO.nextEntry
GETFILEINFO.nextBlock:
        BSR.W     MFSRdNxtDB
        BRA.S     GETFILEINFO.blockRead
GETFILEINFO.mfsFound:
        MOVEA.L   A5,A1                         ; the cache buffer
        LEA       0(A5,D4.W),A5
GETFILEINFO.mfsReturn:
        JMP       (A3)
        ; _GetFileInfo or _GetCatInfo by index on an MFS volume. The VCB keeps the last block and
        ; the index of its first file. Thus a loop through all files does not start again each time.
GETFILEINFO.mfsByIndex:
        CMP.W     vcbNmFls(A2),D1
        BHI.S     GETFILEINFO.mfsNoFile         ; the volume does not have so many files
        MOVE.W    vcbBlLn(A2),D5
        MOVE.W    vcbDirSt(A2),D3
        ADD.W     D3,D5                         ; D5 = the block after the directory
        MOVE.W    vcbDirIndex(A2),D7            ; index of the first file in the block
        BEQ.S     GETFILEINFO.mfsFromStart      ; 0: a file came or went, start again
        CMP.W     D7,D1
        BCS.S     GETFILEINFO.mfsFromStart      ; the index is lower: start again
        MOVE.W    vcbDirBlk(A2),D3
        BRA.S     GETFILEINFO.mfsBlock
GETFILEINFO.mfsFromStart:
        MOVEQ     #1,D7
GETFILEINFO.mfsBlock:
        CMP.W     D5,D3
        BCC.S     GETFILEINFO.mfsNoFile         ; the end of the directory
        MOVE.W    D3,vcbDirBlk(A2)
        MOVE.W    D7,vcbDirIndex(A2)
        BSR.W     MFSDirRead                    ; A5 = the block
        ; A disk error also goes to fnfErr. The caller does not see the true error.
        BNE.S     GETFILEINFO.mfsNoFile
        MOVEQ     #0,D0
GETFILEINFO.mfsEntry:
        MOVEQ     #0,D6
        TST.B     flFlags(A5,D0.W)
        BEQ.S     GETFILEINFO.mfsNext           ; no more files in this block
        CMP.W     D7,D1
        BEQ.S     GETFILEINFO.mfsGot            ; this is the file
        ADDQ.W    #1,D7
        BSR.W     GtNxEntry
        BCS.S     GETFILEINFO.mfsEntry
GETFILEINFO.mfsNext:
        ADDQ.W    #1,D3
        BRA.S     GETFILEINFO.mfsBlock
GETFILEINFO.mfsNoFile:
        MOVEQ     #fnfErr,D0
        BRA.W     CmdDone
GETFILEINFO.mfsGot:
        LEA       0(A5,D0.W),A5
        LEA       flNam(A5),A3
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETFILEINFO.mfsInfo           ; the caller does not want the name
        MOVEA.L   D0,A4
        MOVE.B    (A3),D0                       ; length of the name
GETFILEINFO.mfsCopyName:
        MOVE.B    (A3)+,(A4)+
        SUBQ.B    #1,D0
        BCC.S     GETFILEINFO.mfsCopyName
        ; The fields of the MFS entry also have the same sequence as the parameter block.
GETFILEINFO.mfsInfo:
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
        BRA.W     GETFILEINFO.openForks

;---------------------------------------------------------------------------------------------------
; TFSBitTst                                                                                 $00695C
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
; TFSVolTst                                                                                 $006964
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
