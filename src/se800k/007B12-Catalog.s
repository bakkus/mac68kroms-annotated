; 007B12-Catalog.s
; File system: the catalog (OS/HFS/CMSVCS.a, CMMAINT.a)
; $007B12-$0081AC
;
; The catalog is the directory of an HFS volume, with a record for each file and folder. The calls
; in 005A8C-TFSDIR.s use this module to find, make, erase and move items, and to change their
; names. FClose, the routine that frees a file, _GetVolInfo and the mount of a volume also use it.
;
; The catalog is a B*-tree in a file with the ID 4, and vcbCTRef in the VCB is its reference
; number. The B*-tree routines (0081AC-BTree.s) find, add and erase records by a key, but do not
; know the contents. This module makes the keys and the records. At the mount, the B*-tree code
; gets the address of CMKeyCmp, which compares 2 keys.
;
; KEY. BuildKey makes it. The data of a record starts at the next even address after the key.
;
;     0    the length of the key without this byte: 6 + the characters of the name
;     1    0
;     2    the parent ID: the ID of the folder that contains the item
;     6    the name, a string of up to 31 characters
;
; The keys are in the order of the parent ID, and then of the name. For the sequence, `a` and `A`
; are equal. Thus all items of a folder are together. If a folder gets a new name or moves, it
; keeps its ID. Thus the keys of the items in it do not change.
;
; RECORDS. The first byte is the type.
;
;     Folder, type 1, 70 bytes                 File, type 2, 102 bytes
;     2     flags                              2     flags: bit 0 = locked
;     4     the number of items in it          3     the version byte of _Create
;     6     its ID                             4     16 bytes for the Finder
;     $A    date of creation                   $14   the file number
;     $E    date of change                     $18   data fork: start block (no use in HFS),
;     $12   date of backup                           logical size, physical size
;     $16   32 bytes for the Finder            $22   resource fork: the same 3 fields
;                                              $2C   dates of creation, change and backup
;     Thread, type 3, 46 bytes                 $38   16 more bytes for the Finder
;     $A    the parent ID of the folder        $48   clump size in allocation blocks, or 0
;     $E    the name of the folder             $4A   the first 3 extents of the data fork
;                                              $56   the first 3 extents of the resource fork
;
; Each folder has 2 records. The folder record is with the other items of its parent. The key of
; the thread has the ID of this folder and an empty name. Thus the thread comes directly before
; the items of the folder. In this ROM a file has no thread. The root has the ID 2, and its parent
; ID is 1. Files and folders get their numbers from the same counter, vcbNxtCNID.
;
; HOW A SEARCH GOES. The caller gives a folder ID and a name, or only the ID of a folder. LOCCREC
; makes the key and calls BTSearch. If there is a name, this finds the item. If not, it finds the
; thread. LOCCNODE then reads the parent ID and the name in the thread, and calls LOCCREC again
; for the folder record. The results are addresses in the cache. They are good only until the
; cache uses the buffer again. For a search with a name, the caller can give a node number in D2.
; BTSearch looks there first.
;
; CMGETOFF gets item n of a folder, for a list. It finds the thread, which is item 0, and then
; moves n records with BTGetRecord. The VCB keeps the folder in vcbDirIDM and the number in
; vcbOffsM. Thus the next call moves from there. CMUpdateCN does not change this position. The
; other calls clear vcbDirIDM, because they move the marker of the B*-tree or change the sequence.
;
; HOW A CHANGE GOES. CMSetUp makes space on the A6 stack for one key, and for a record at $26. A
; new name or a new parent is a new key. Thus CMMOVECN adds a second record and then erases the
; first one. CMRENAMECN does the same, but not if only small letters become capital letters or the
; opposite. They also correct the thread. If an item comes or goes, the record of the folder gets
; a new count and a new date, and BTUpdate marks the node. UpdVCnts and UpdRtCnts correct the
; counts in the VCB. At the end, CMFlush calls BTFlush. The changed nodes can stay in the cache
; after that (see VFLUSHCACHE).
;
; ERRORS. A positive result is an internal code: cmnotfound ($30), cmexists ($31), cmnotempty
; ($32) or cmRootCN ($33). The callers change most of them to usual errors. CmdDone gives
; fsDSIntErr for the others.
;
; WHERE TO START. Read BuildKey, CMKeyCmp, VLOCCREC and LOCCNODE first. Then CMCreateCN shows the
; 2 records of a folder. The last routine, BTClose, is the first entry of the B*-tree code.
;
; FAULTS. CMRENAMECN ignores 2 errors. CMCreateCN, CMDELETECN, CMMOVECN, CMRENAMECN and CMUpdateCN
; do not mark the VCB as changed.

;---------------------------------------------------------------------------------------------------
; CMCreateCN                                                                                $007B12
;
; Makes a new file or directory in the catalog of a volume. The catalog is a B-tree. The key of a
; record is the ParID plus the name. The ParID is the DirID of the directory that contains the item.
; A directory also gets a thread record. The key of the thread is the DirID of the new directory,
; and its data is the ParID and the name. Thus the file system can find a directory from its DirID
; only.
;
; In:    D0.L  ParID
;        A0.L  name
;        D1.L  low byte: cdrDirRec or cdrFilRec. Low byte of the high word: file type for filTyp
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes: cmexists($31), cmnotfound($30) if there is
;        no such ParID, or a different error
;        D1.L  DirID of the new directory. For a file the value has no use
;        D2.L  node that has the new record
; Uses:  D0-D2
; Name:  Apple, CMSVCS.a:127, and the map
; Map:   CMCREATECN and CMSVCS
; Apple: OS/HFS/CMSVCS.a:102-287
;---------------------------------------------------------------------------------------------------
CMCreateCN:
CMSVCS:
        ; The routine does not change D6 when it makes a file. Thus D1 is then equal to the D6 of
        ; the caller.
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D3-A4,-(A6)
        BSR.W     CMSetUp                       ; A4 = space for one key and one data record
        CLR.L     vcbDirIDM(A2)                 ; CMGETOFF must start again: the sequence changes
        MOVE.L    D1,D5                         ; D5 = the type of the record and of the file
        MOVE.L    D0,D3                         ; D3 = ParID
        MOVEA.L   A0,A3                         ; A3 = the name
        ; Step 1: make sure that there is a directory with this ParID. A key without a name finds
        ;         the thread of a directory.
        SUBA.L    A0,A0
        MOVEQ     #0,D2                         ; look in all the tree
        JSR       LOCCREC(PC)
        BNE.W     CMCreateCN.exit               ; no such directory
        ; Step 2: make the key and the data record of the new item.
        MOVE.L    D3,D0
        MOVEA.L   A3,A0
        LEA       (A4),A1                       ; the key goes to the start of the variables
        JSR       BuildKey(PC)
        LEA       cdrOff(A4),A1                 ; the data record goes after the key
        MOVEA.L   A1,A0
        MOVE.W    #lenfil/2-1,D0                ; the size of the larger record
CMCreateCN.clear:
        CLR.W     (A0)+
        DBF       D0,CMCreateCN.clear
        MOVE.B    D5,(A1)                       ; cdrType
        MOVE.L    Time,D2                       ; D2 = the time
        CMPI.B    #cdrDirRec,D5
        BNE.S     CMCreateCN.file
        MOVE.L    vcbNxtCNID(A2),D6             ; D6 = DirID of the new directory
        MOVE.L    D6,dirDirID(A1)
        ADDQ.L    #1,vcbNxtCNID(A2)             ; the next item gets the next number
        MOVE.L    D2,dirCrDat(A1)
        MOVE.L    D2,dirMdDat(A1)
        MOVEQ     #lendir,D1
        BRA.S     CMCreateCN.insert
CMCreateCN.file:
        MOVE.L    D2,filCrDat(A1)
        MOVE.L    D2,filMdDat(A1)
        MOVE.L    vcbNxtCNID(A2),filFlNum(A1)   ; files and directories use the same numbers
        ADDQ.L    #1,vcbNxtCNID(A2)
        SWAP      D5                            ; the file type is in the high word
        MOVE.B    D5,filTyp(A1)
        SWAP      D5                            ; the record type is in the low byte again
        MOVEQ     #lenfil,D1
        ; Step 3: put the record into the catalog.
CMCreateCN.insert:
        MOVE.W    vcbCTRef(A2),D0
        LEA       (A4),A0                       ; the key
        JSR       BTINSERT(PC)                  ; D2 = the node that has the record
        BEQ.S     CMCreateCN.thread
        CMPI.W    #btexists,D0
        BNE.W     CMCreateCN.exit               ; a different error
        MOVEQ     #cmexists,D0                  ; the name is in use
        BRA.W     CMCreateCN.exit
        ; Step 4: a directory also gets a thread record. Its key has the new DirID and no name.
CMCreateCN.thread:
        MOVE.L    D2,D7                         ; D7 = the node, for the caller
        CMPI.B    #cdrDirRec,D5
        BNE.S     CMCreateCN.parent             ; a file has no thread in this ROM
        MOVE.L    D6,D0                         ; the new DirID is the key
        SUBA.L    A0,A0                         ; no name
        LEA       (A4),A1
        JSR       BuildKey(PC)
        LEA       cdrOff(A4),A1
        MOVE.W    #lenthd/2-1,D0
CMCreateCN.clear2:
        CLR.W     (A1)+
        DBF       D0,CMCreateCN.clear2
        LEA       cdrOff(A4),A1
        MOVE.B    #cdrThdRec,(A1)
        MOVE.L    D3,thdParID(A1)
        MOVEA.L   A3,A0
        LEA       thdCName(A1),A1
        JSR       UpdCName(PC)
        MOVE.W    vcbCTRef(A2),D0
        MOVE.W    #lenthd,D1
        LEA       (A4),A0
        LEA       cdrOff(A4),A1
        JSR       BTINSERT(PC)
        BEQ.S     CMCreateCN.parent
        ; The thread did not go in. Remove the directory record again. A directory must always have
        ; a thread.
        MOVE.L    D0,-(A6)                      ; keep the first error
        MOVE.L    D3,D0
        MOVEA.L   A3,A0
        LEA       (A4),A1
        JSR       BuildKey(PC)
        MOVEA.L   A1,A0                         ; A0 = the key of the directory record
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTDelete(PC)                  ; an error here has no effect
        MOVE.L    (A6)+,D0
        CMPI.W    #btexists,D0
        BNE.S     CMCreateCN.exit
        MOVEQ     #cmexists,D0
        BRA.S     CMCreateCN.exit
        ; Step 5: the directory that contains the new item has one more item and a new date.
CMCreateCN.parent:
        MOVE.L    D3,D0
        SUBA.L    A0,A0                         ; no name: go through the thread
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)                  ; A1 = the directory record, in the cache
        BNE.S     CMCreateCN.exit
        ADDQ.W    #1,dirVal(A1)                 ; the number of items in it
        MOVE.L    Time,dirMdDat(A1)
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)                  ; mark the node as changed
        BNE.S     CMCreateCN.exit
        ; Step 6: correct the counts of the volume and flush the catalog.
        MOVE.B    D5,D0
        MOVE.L    D3,D1
        MOVEQ     #1,D2                         ; one more
        BSR.W     UpdVCnts
        CLR.W     D0
        MOVE.L    D6,D1                         ; the DirID, if this is a directory
        MOVE.L    D7,D2
        ; This sets only the date in the VCB. It does not mark the VCB as changed, although the
        ; counts and vcbNxtCNID are new. In 1994 the routine calls MarkVCB (CMSVCS.a:279).
        JSR       MarkVCBTime(PC)               ; keeps D0 to D2
        JSR       CMFlush(PC)                   ; flush the catalog: D0 = its result
CMCreateCN.exit:
        ADDA.W    #lenCMVars,A6                 ; remove the variables that CMSetUp made
        MOVEM.L   (A6)+,D3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0                            ; the caller can branch on the result
        RTS

;---------------------------------------------------------------------------------------------------
; CMDELETECN                                                                                $007C58
;
; Removes a file or an empty directory from the catalog. It does not release the disk space of a
; file. That is the work of the caller.
;
; In:    D0.L  ParID of the item, or the DirID of a directory
;        A0.L  name, or 0 if D0 is a DirID
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30), cmnotempty($32), cmRootCN,
;        or a disk error
; Uses:  D0
; Apple: OS/HFS/CMSVCS.a:293-419, without the file threads of that version
;---------------------------------------------------------------------------------------------------
CMDELETECN:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D6/A0-A1/A3-A4,-(A6)
        BSR.W     CMSetUp                       ; A4 = space for one key and one data record
        CLR.L     vcbDirIDM(A2)                 ; CMGETOFF must start again
        MOVE.L    D0,D3                         ; D3 and A3 have no use after this
        MOVEA.L   A0,A3
        ; Step 1: find the record. If the caller gives only a DirID, LOCCNODE goes through the
        ;         thread. After the call, the key of the directory or file record is always at A4.
        MOVEQ     #0,D2                         ; look in all the tree
        JSR       LOCCNODE(PC)
        BNE.W     CMDELETECN.exit
        MOVE.B    (A1),D4                       ; D4 = cdrType
        MOVE.L    ckrParID(A0),D6               ; D6 = ParID
        CMPI.B    #cdrDirRec,D4
        BNE.S     CMDELETECN.erase              ; a file: no more tests
        MOVE.L    dirDirID(A1),D5               ; D5 = DirID, for the thread
        CMPI.L    #fsRtDirID,D5
        BNE.S     CMDELETECN.empty
        MOVEQ     #cmRootCN,D0                  ; the root directory must stay
        BRA.S     CMDELETECN.exit
CMDELETECN.empty:
        TST.W     dirVal(A1)                    ; are there items in the directory?
        BEQ.S     CMDELETECN.erase              ; no
        MOVEQ     #cmnotempty,D0
        BRA.S     CMDELETECN.exit
        ; Step 2: erase the record, and for a directory also its thread.
CMDELETECN.erase:
        LEA       (A4),A0                       ; the key from LOCCNODE
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     CMDELETECN.exit
        CMPI.B    #cdrDirRec,D4
        BNE.S     CMDELETECN.parent
        SUBA.L    A0,A0                         ; no name
        MOVE.L    D5,D0                         ; the key of the thread is the DirID
        LEA       (A4),A1
        JSR       BuildKey(PC)
        LEA       (A4),A0
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     CMDELETECN.exit
        ; Step 3: the directory that contained the item has one item less and a new date.
CMDELETECN.parent:
        MOVE.L    D6,D0
        SUBA.L    A0,A0                         ; no name: go through the thread
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)
        BNE.S     CMDELETECN.exit
        SUBQ.W    #1,dirVal(A1)
        MOVE.L    Time,dirMdDat(A1)
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)
        BNE.S     CMDELETECN.exit
        ; Step 4: correct the counts of the volume and flush the catalog.
        MOVE.B    D4,D0
        MOVE.L    D6,D1
        MOVEQ     #-1,D2                        ; one less
        BSR.W     UpdVCnts
        CLR.W     D0
        JSR       MarkVCBTime(PC)               ; the date only: this does not mark the VCB as changed
        JSR       CMFlush(PC)                   ; flush the catalog: D0 = its result
CMDELETECN.exit:
        ADDA.W    #lenCMVars,A6
        MOVEM.L   (A6)+,D1-D6/A0-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMGETCN                                                                                   $007D04
;
; Finds a file or a directory in the catalog. The results point into the cache. Thus the caller must
; use them before the next call that reads a node.
;
; In:    D0.L  ParID of the item, or the DirID of a directory
;        A0.L  name, or 0 if D0 is a DirID
;        D2.L  node to look in first, or 0
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30) or a disk error
;        A0.L  key of the record
;        A1.L  data of the record
;        D2.L  node that has the record
; Uses:  D0, D2, A0, A1
; Apple: OS/HFS/CMSVCS.a:425-467
;---------------------------------------------------------------------------------------------------
CMGETCN:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/D3/A3-A4,-(A6)
        BSR.W     CMSetUp                       ; A4 = space for one key
        CLR.L     vcbDirIDM(A2)                 ; LOCCNODE moves the marker of the B-tree: CMGETOFF must start again
        JSR       LOCCNODE(PC)                  ; also goes from a thread to its directory
        ADDA.W    #lenCMVars,A6
        MOVEM.L   (A6)+,D1/D3/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0                            ; the caller can branch on the result
        RTS

;---------------------------------------------------------------------------------------------------
; CMGETOFF                                                                                  $007D24
;
; Gets item number n of a directory. A program that lists a directory gets item 1, then item 2, and
; continues to the last. All items of a directory are in one group in the catalog, directly after
; the thread record of the directory. The routine keeps the DirID and the last number in the VCB.
; Thus it only moves some records from the last position, and does not go through the tree for each
; item.
;
; In:    D0.L  DirID of the directory
;        D1.W  number of the item, from 1
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30) if there is no such
;        directory or item, or a disk error
;        A0.L  key of the record
;        A1.L  data of the record
;        D2.L  node that has the record
; Uses:  D0, D2, A0, A1
; Apple: OS/HFS/CMSVCS.a:473-548
;---------------------------------------------------------------------------------------------------
CMGETOFF:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/D3-D4/A4,-(A6)
        BSR.W     CMSetUp                       ; A4 = space for one key
        MOVE.L    D0,D3                         ; D3 = the directory
        MOVE.W    D1,D4                         ; D4 = the number of the item
        MOVE.L    vcbDirIDM(A2),D1              ; the directory of the last call
        BEQ.S     CMGETOFF.search               ; none
        CMP.L     D3,D1
        BEQ.S     CMGETOFF.get                  ; the same directory: the marker is good
        ; A different directory: go to its thread, which is item 0. D2 has no value for this, but
        ; LOCCREC clears it if there is no name.
CMGETOFF.search:
        CLR.L     vcbDirIDM(A2)                 ; no marker, if there is an error
        MOVE.L    D3,D0
        SUBA.L    A0,A0
        JSR       LOCCREC(PC)
        BNE.S     CMGETOFF.exit                 ; no such directory
        MOVE.L    D3,vcbDirIDM(A2)
        CLR.W     vcbOffsM(A2)                  ; the marker of the B-tree is on item 0
CMGETOFF.get:
        MOVE.W    vcbCTRef(A2),D0
        MOVE.W    D4,D1
        SUB.W     vcbOffsM(A2),D1               ; how many records to move, also back
        JSR       BTGetRecord(PC)               ; moves from the last record that the B-tree code used
        BEQ.S     CMGETOFF.check
        CMPI.W    #btnotfound,D0
        BNE.S     CMGETOFF.error
CMGETOFF.none:
        MOVEQ     #cmnotfound,D0
CMGETOFF.error:
        CLR.L     vcbDirIDM(A2)                 ; the marker is not good
        BRA.S     CMGETOFF.exit
CMGETOFF.check:
        CMP.L     ckrParID(A0),D3               ; does this record have the same ParID?
        BNE.S     CMGETOFF.none                 ; no: we are after the last item
        MOVE.W    D4,vcbOffsM(A2)
CMGETOFF.exit:
        ADDA.W    #lenCMVars,A6
        MOVEM.L   (A6)+,D1/D3-D4/A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMMOVECN                                                                                  $007D88
;
; Moves a file or a directory to a different directory of the same volume. The items in a moved
; directory do not change. They have its DirID in their keys, and the DirID stays the same.
;
; In:    D0.L, A0.L  the item to move: ParID and name, or DirID and 0
;        D1.L, A1.L  the new directory, also as ParID and name, or DirID and 0
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30), cmexists($31) if the name
;        is in use there, badMovErr, or a different error
;        D2.L  node that has the moved record
; Uses:  D0, D2
; Apple: OS/HFS/CMSVCS.a:554-794, without the file threads of that version
;---------------------------------------------------------------------------------------------------
CMMOVECN:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/D3-A1/A3-A4,-(A6)
        BSR.W     CMSetUp                       ; A4 = space for one key and one data record
        CLR.L     vcbDirIDM(A2)                 ; CMGETOFF must start again
        MOVE.L    D1,D5                         ; D5, D6 = the new directory, as the caller gave it
        MOVE.L    A1,D6
        MOVE.L    D0,D3                         ; D3, A3 = the item to move
        MOVEA.L   A0,A3
        ; Step 1: find the item.
        MOVEQ     #0,D2                         ; look in all the tree
        JSR       LOCCNODE(PC)
        BNE.W     CMMOVECN.exit
        MOVEQ     #0,D4                         ; D4 = 0: a file
        CMPI.B    #cdrDirRec,(A1)
        BNE.S     CMMOVECN.dest
        MOVE.L    dirDirID(A1),D4               ; D4 = its DirID: a directory
        ; Step 2: find the new directory.
CMMOVECN.dest:
        MOVE.L    D5,D0
        MOVEA.L   D6,A0
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)
        BNE.W     CMMOVECN.exit
        CMPI.B    #cdrDirRec,(A1)
        BEQ.S     CMMOVECN.isDir
        MOVE.W    #-$7A,D0                      ; badMovErr: the destination is a file
        BRA.W     CMMOVECN.exit
        ; Step 3: a directory cannot go into its subtree. Go from the new directory up to the root
        ;         and look for it.
CMMOVECN.isDir:
        MOVE.L    dirDirID(A1),D7               ; D7 = DirID of the new directory
        TST.L     D4                            ; do we move a directory?
        BEQ.S     CMMOVECN.move                 ; no: no tests are necessary
        CMPI.L    #fsRtDirID,D4
        BEQ.S     CMMOVECN.bad                  ; the root cannot move
        CMP.L     D4,D7                         ; is it the same directory?
        BEQ.S     CMMOVECN.bad
CMMOVECN.up:
        MOVE.L    ckrParID(A0),D0               ; the next directory above
        CMP.L     D4,D0
        BEQ.S     CMMOVECN.bad                  ; the new directory is in the moved directory
        CMPI.L    #fsRtDirID,D0
        BLE.S     CMMOVECN.move                 ; at the root: the move is good
        SUBA.L    A0,A0                         ; find it by its DirID
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)
        BNE.W     CMMOVECN.exit
        BRA.S     CMMOVECN.up
CMMOVECN.bad:
        MOVE.W    #-$7A,D0                      ; badMovErr
        BRA.W     CMMOVECN.exit
        ; Step 4: copy the key and the data record of the item.
CMMOVECN.move:
        MOVE.L    D3,D0
        MOVEA.L   A3,A0
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)
        BNE.W     CMMOVECN.exit
        CMP.L     ckrParID(A0),D7               ; is it in that directory before the move?
        BNE.S     CMMOVECN.copy                 ; no
        MOVE.L    D2,D7                         ; yes: the move is complete
        BRA.W     CMMOVECN.done
CMMOVECN.copy:
        MOVE.L    A1,-(SP)                      ; the data record
        LEA       (A4),A1                       ; to A4
        MOVEQ     #1,D0
        ADD.B     (A0),D0                       ; the length does not include the length byte
        _BlockMove
        MOVEA.L   (SP)+,A0
        LEA       cdrOff(A4),A1
        MOVE.W    D1,D0                         ; D1 = the length from LOCCNODE
        EXT.L     D0
        _BlockMove
        ; Step 5: put in the record with the new ParID. Step 7 erases the initial record only after
        ;         this. Thus, after an error between the steps, the item has more than one record,
        ;         but not none.
        LEA       (A4),A0
        MOVE.L    ckrParID(A0),D4               ; D4 = the initial ParID
        MOVE.L    D7,ckrParID(A0)               ; the new ParID
        LEA       cdrOff(A4),A1
        MOVEQ     #lenfil,D1
        CMPI.B    #cdrFilRec,(A1)
        BEQ.S     CMMOVECN.insert
        MOVEQ     #lendir,D1
        MOVE.L    Time,dirMdDat(A1)             ; a moved directory gets a new date, a file does not
CMMOVECN.insert:
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTINSERT(PC)
        BEQ.S     CMMOVECN.target
        CMPI.W    #btexists,D0
        BNE.W     CMMOVECN.exit                 ; a different error
        MOVEQ     #cmexists,D0
        BNE.W     CMMOVECN.exit                 ; always goes: D0 is not 0
        ; Step 6: the new directory has one more item and a new date.
CMMOVECN.target:
        MOVE.L    D2,D7                         ; D7 = the node, for the caller
        MOVE.L    ckrParID(A0),D0
        EXG       D5,D0                         ; D5 = the DirID, D0 = the value from the caller
        MOVEA.L   D6,A0
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)
        BNE.W     CMMOVECN.exit
        ADDQ.W    #1,dirVal(A1)
        MOVE.L    Time,dirMdDat(A1)
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)
        BNE.W     CMMOVECN.exit
        LEA       cdrOff(A4),A1
        MOVE.B    (A1),D0                       ; its type
        MOVE.L    D5,D1
        MOVEQ     #1,D2                         ; one more, if the new directory is the root
        BSR.W     UpdRtCnts                     ; the total counts of the volume stay the same
        ; Step 7: erase the initial record.
        MOVE.L    D3,D0
        MOVEA.L   A3,A0
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)                  ; puts the initial key at A4 again
        BNE.S     CMMOVECN.exit
        LEA       (A4),A0
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     CMMOVECN.exit
        ; Step 8: the thread of a moved directory gets the new ParID.
        LEA       cdrOff(A4),A1
        CMPI.B    #cdrDirRec,(A1)
        BNE.S     CMMOVECN.source               ; a file has no thread
        MOVE.L    dirDirID(A1),D0
        SUBA.L    A0,A0                         ; no name: only the thread
        MOVEQ     #0,D2
        JSR       LOCCREC(PC)
        BNE.S     CMMOVECN.exit
        MOVE.L    D5,thdParID(A1)
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)
        BNE.S     CMMOVECN.exit
        ; Step 9: the initial directory has one item less and a new date.
CMMOVECN.source:
        MOVE.L    D4,D0
        SUBA.L    A0,A0
        MOVEQ     #0,D2
        JSR       LOCCNODE(PC)
        BNE.S     CMMOVECN.exit
        SUBQ.W    #1,dirVal(A1)
        MOVE.L    Time,dirMdDat(A1)
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)
        BNE.S     CMMOVECN.exit
        LEA       cdrOff(A4),A1
        MOVE.B    (A1),D0
        MOVE.L    D4,D1
        MOVEQ     #-1,D2                        ; one less, if the initial directory is the root
        BSR.W     UpdRtCnts
CMMOVECN.done:
        CLR.W     D0
        MOVE.L    D7,D2                         ; the node of the new record
        JSR       MarkVCBTime(PC)               ; the date only: this does not mark the VCB as changed
        JSR       CMFlush(PC)                   ; flush the catalog
CMMOVECN.exit:
        ADDA.W    #lenCMVars,A6
        MOVEM.L   (A6)+,D1/D3-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMRENAMECN                                                                                $007F2E
;
; Gives a file or a directory a new name. The name is a part of the key. Thus the routine puts in a
; record with the new key and then erases the initial record. For the catalog, `a` and `A` are equal
; in a key. Thus a change from `a` to `A` does not make a new key, and BTINSERT gives btexists($21).
; Then the routine only replaces the name in the key of the record.
;
; In:    D0.L  ParID of the item, or the DirID of a directory
;        A0.L  initial name, or 0 if D0 is a DirID
;        A1.L  new name
;        D2.L  node to look in first, or 0
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30), cmexists($31), or a
;        different error
;        D2.L  node that has the record
; Uses:  D0, D2
; Apple: OS/HFS/CMSVCS.a:800-967, without the file threads of that version
;---------------------------------------------------------------------------------------------------
CMRENAMECN:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/D3-A1/A3-A4,-(A6)
        BSR.W     CMSetUp                       ; A4 = space for one key and one data record
        CLR.L     vcbDirIDM(A2)                 ; CMGETOFF must start again
        MOVE.L    D0,D3                         ; D3, A3 = the item
        MOVEA.L   A0,A3
        MOVE.L    A1,D5                         ; D5 = the new name
        ; Step 1: find the record and copy its data.
        JSR       LOCCNODE(PC)
        BNE.W     CMRENAMECN.exit
        MOVE.L    D2,D4                         ; D4 = the node of the initial record
        MOVE.W    D1,D6                         ; D6 = the length of the data
        MOVEA.L   A1,A0
        LEA       cdrOff(A4),A1
        MOVE.W    D6,D0
        EXT.L     D0
        _BlockMove
        ; Step 2: put in the data with the new key. The ParID comes from the key at A4, because D3
        ;         can be the DirID of the item.
        LEA       (A4),A1
        MOVE.L    ckrParID(A1),D0
        MOVEA.L   D5,A0
        JSR       BuildKey(PC)
        MOVEA.L   A1,A0
        LEA       cdrOff(A4),A1
        MOVE.W    D6,D1
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTINSERT(PC)
        BEQ.S     CMRENAMECN.erase              ; the new name is free
        CMPI.W    #btexists,D0
        BNE.W     CMRENAMECN.exit
        ; Step 3: the key is in use. If it is the same item, the new name and the initial name are
        ;         equal for the catalog.
        LEA       (A4),A1
        MOVE.L    ckrParID(A1),D0
        MOVEA.L   D5,A0
        MOVEQ     #0,D2                         ; look in all the tree
        JSR       LOCCNODE(PC)                  ; A0 = the key, A1 = the data, in the cache
        BNE.W     CMRENAMECN.exit
        MOVE.L    D2,D7                         ; D7 = the node, for the caller
        MOVE.L    A0,D6                         ; D6 = the key in the node
        LEA       cdrOff(A4),A0                 ; the data from step 1
        MOVE.B    (A0),D0
        CMP.B     (A1),D0                       ; the same type?
        BNE.S     CMRENAMECN.inUse
        CMPI.B    #cdrDirRec,D0
        BNE.S     CMRENAMECN.cmpFile
        MOVE.L    dirDirID(A1),D1
        CMP.L     dirDirID(A0),D1
        BEQ.S     CMRENAMECN.replace            ; the same directory
        BRA.S     CMRENAMECN.inUse
CMRENAMECN.cmpFile:
        MOVE.L    filFlNum(A1),D1
        CMP.L     filFlNum(A0),D1
        BEQ.S     CMRENAMECN.replace            ; the same file
CMRENAMECN.inUse:
        MOVEQ     #cmexists,D0                  ; a different item has the new name
        BRA.S     CMRENAMECN.exit
CMRENAMECN.replace:
        MOVEA.L   D6,A1
        LEA       ckrCName(A1),A1               ; the name in the key
        MOVEA.L   D5,A0
        JSR       UpdCName(PC)                  ; replace it
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)                  ; mark the node as changed
        BRA.S     CMRENAMECN.thread             ; a bug: the code does not test the result
        ; Step 4: the new record is in the catalog. Find the initial record again and erase it.
CMRENAMECN.erase:
        MOVE.L    D2,D7                         ; D7 = the node, for the caller
        MOVE.L    D3,D0
        MOVEA.L   A3,A0
        MOVE.L    D4,D2                         ; look in its node first
        JSR       LOCCNODE(PC)                  ; puts the initial key at A4 again
        BNE.S     CMRENAMECN.exit
        LEA       (A4),A0
        MOVE.W    vcbCTRef(A2),D0
        MOVEQ     #0,D2
        JSR       BTDelete(PC)
        BNE.S     CMRENAMECN.exit
        ; Step 5: the thread of a directory also contains the name.
CMRENAMECN.thread:
        LEA       cdrOff(A4),A1
        CMPI.B    #cdrDirRec,(A1)
        BNE.S     CMRENAMECN.done               ; a file has no thread
        MOVE.L    dirDirID(A1),D0
        SUBA.L    A0,A0                         ; no name: only the thread
        MOVEQ     #0,D2
        JSR       LOCCREC(PC)
        BNE.S     CMRENAMECN.exit
        MOVEA.L   D5,A0
        LEA       thdCName(A1),A1
        JSR       UpdCName(PC)
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)                  ; here also the code does not test the result
CMRENAMECN.done:
        CLR.W     D0
        MOVE.L    D7,D2                         ; the node of the record
        JSR       MarkVCBTime(PC)               ; the date only: this does not mark the VCB as changed
        JSR       CMFlush(PC)                   ; flush the catalog
CMRENAMECN.exit:
        ADDA.W    #lenCMVars,A6
        MOVEM.L   (A6)+,D1/D3-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMUpdateCN                                                                                $008036
;
; Marks a catalog node as changed and flushes the catalog. The caller has changed a record in the
; cache, at the address that CMGETCN gave.
;
; In:    D2.L  the node, from CMGETCN
;        A2.L  VCB
; Out:   D0.W  result code, also in the condition codes
; Uses:  D0, A4. A3 also, if CMFlush writes the MDB
; Apple: OS/HFS/CMSVCS.a:973-1010
;---------------------------------------------------------------------------------------------------
CMUpdateCN:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D2/A0-A1,-(A6)
        BSR.S     CMSetUp                       ; there is no use for the variables here
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTUpdate(PC)                  ; the node must be in the cache
        BEQ.S     CMUpdateCN.ok
        ; In this ROM, BTUpdate does not give $20. If the node is not in the cache, the code is
        ; chnotfound(3) from GetBlock.
        CMPI.W    #btnotfound,D0
        BNE.S     CMUpdateCN.exit
        MOVEQ     #cmnotfound,D0
        BRA.S     CMUpdateCN.exit
CMUpdateCN.ok:
        JSR       MarkVCBTime(PC)               ; the date only: this does not mark the VCB as changed
        JSR       CMFlush(PC)                   ; D0 = the result of the flush
CMUpdateCN.exit:
        ADDA.W    #lenCMVars,A6
        MOVEM.L   (A6)+,D1-D2/A0-A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMSetUp                                                                                   $008068
;
; Goes to the routine in the low-memory vector JCMSetUp. In this ROM it is VCMSETUP. Seven of the CM
; routines that use the variables call this first. Thus a patch of this one vector can get control
; in all of them.
;
; In:    none. All registers go to VCMSETUP
; Out:   A4.L, A6.L  as from VCMSETUP
; Uses:  A4, A6
; Name:  Apple, CMSVCS.a:1035
; Apple: OS/HFS/CMSVCS.a:1023-1037
;---------------------------------------------------------------------------------------------------
CMSetUp:
        MOVE.L    JCMSetUp,-(SP)                ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VCMSETUP                                                                                  $00806E
;
; Makes space on the A6 stack for the variables of a catalog routine: one key at offset 0, and one
; data record at cdrOff. That routine removes the space at its end. The routine does not clear the
; space.
;
; Out:   A4.L  the variables
;        A6.L  the same address, lenCMVars below the value before the call
; Uses:  A4, A6
; Apple: OS/HFS/CMSVCS.a:1038-1042
;---------------------------------------------------------------------------------------------------
VCMSETUP:
        SUBA.W    #lenCMVars,A6
        MOVEA.L   A6,A4                         ; A4 does not change when more data goes on the A6 stack
        RTS

;---------------------------------------------------------------------------------------------------
; UpdVCnts                                                                                  $008076
;
; Corrects the counts of files and directories in the VCB after a change of the catalog. The entry
; UpdRtCnts corrects only the counts for the root directory. A move uses that entry, because it does
; not change the total counts.
;
; In:    D0.B  type of the item: cdrDirRec or cdrFilRec
;        D1.L  ParID of the item
;        D2.L  1 or -1
;        A2.L  VCB
; Out:   none
; Uses:  none
; Name:  Apple, CMSVCS.a:1063
; Apple: OS/HFS/CMSVCS.a:1048-1079
;---------------------------------------------------------------------------------------------------
UpdVCnts:
        CMPI.B    #cdrDirRec,D0
        BNE.S     UpdVCnts.file
        ADD.L     D2,vcbDirCnt(A2)
        BRA.S     UpdRtCnts
UpdVCnts.file:
        ADD.L     D2,vcbFilCnt(A2)

;---------------------------------------------------------------------------------------------------
; UpdRtCnts                                                                                 $008086
;
; Corrects the counts of files and directories in the root directory. For an item in a different
; directory it does not change a count.
;
; In:    D0.B  type of the item: cdrDirRec or cdrFilRec
;        D1.L  ParID of the item
;        D2.W  1 or -1
;        A2.L  VCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/CMSVCS.a:1070-1079
;---------------------------------------------------------------------------------------------------
UpdRtCnts:
        CMPI.L    #fsRtDirID,D1
        BNE.S     UpdRtCnts.exit                ; the item is not in the root directory
        CMPI.B    #cdrDirRec,D0
        BNE.S     UpdRtCnts.file
        ADD.W     D2,vcbNmRtDirs(A2)
        BRA.S     UpdRtCnts.exit
UpdRtCnts.file:
        ADD.W     D2,vcbNmFls(A2)
UpdRtCnts.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; BuildKey                                                                                  $0080A0
;
; Makes a key for the catalog: the length of the key, a zero byte, the ParID and the name. A key
; without a name is the key of a thread record. Then the ParID field has the DirID of the directory.
;
; In:    D0.L  ParID, or a DirID for a thread
;        A0.L  name, or 0
;        A1.L  space for the key
; Out:   none
; Uses:  none
; Name:  Apple, CMMAINT.a:88, and the map
; Map:   BUILDKEY and CMMAINT
; Apple: OS/HFS/CMMAINT.a:75-108
;---------------------------------------------------------------------------------------------------
BuildKey:
CMMAINT:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVE.B    #6,(A1)                       ; ckrKeyLen: the zero byte, the ParID and the length byte of the name
        CLR.B     ckrResrv1(A1)
        MOVE.L    D0,ckrParID(A1)
        CLR.B     ckrCName(A1)                  ; an empty name
        MOVE.L    A0,D0                         ; is there a name?
        BEQ.S     BuildKey.exit                 ; no
        MOVE.L    A1,-(SP)
        LEA       ckrCName(A1),A1
        BSR.W     UpdCName                      ; copies not more than 31 characters
        MOVE.B    (A1),D0                       ; the length after the copy
        MOVEA.L   (SP)+,A1
        ADD.B     D0,(A1)                       ; the key gets longer by the name
BuildKey.exit:
        MOVEM.L   (SP)+,D0/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; CMFlush                                                                                   $0080CE
;
; Flushes the catalog file of a volume. If the size of the file changed, its size and its extents in
; the MDB are not correct. Then the routine writes the MDB also.
;
; In:    A2.L  VCB
; Out:   D0.W  result code of BTFlush, also in the condition codes
; Uses:  D0. A3 also, if it writes the MDB: FlushMDB loads A3 with FCBSPtr and does not restore it
; Apple: OS/HFS/CMMAINT.a:114-150
;---------------------------------------------------------------------------------------------------
CMFlush:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    vcbCTRef(A2),D1               ; D1 = refnum = offset of the FCB
        MOVE.W    D1,D0
        JSR       BTFlush(PC)
        BNE.S     CMFlush.exit                  ; disk error
        MOVEA.L   FCBSPtr,A1
        BTST      #fcbModBit,fcbMdRByt(A1,D1.W) ; did the size or the extents change?
        BEQ.S     CMFlush.ok                    ; no
        JSR       MarkVCB(PC)                   ; this also sets the date in the VCB
        JSR       FlushMDB(PC)                  ; writes the MDB and clears the bit
        ; FlushMDB gives no error: it puts back the D0 of its caller, which is 0 here. The branch
        ; has no effect.
        BNE.S     CMFlush.exit
CMFlush.ok:
        CLR.W     D0
CMFlush.exit:
        MOVEM.L   (A6)+,D1/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMKeyCmp                                                                                  $008102
;
; Compares two keys of the catalog. This gives the catalog its sequence: first the ParID, then the
; name. Thus all items of a directory are together, and the thread is before them, because its name
; is empty. The B-tree code calls the routine through btcKeyCR.
;
; In:    A0.L  first key
;        A1.L  key to compare it with
; Out:   D0.W  1, 0 or -1: the first key is larger, equal or smaller. Also in the condition codes
; Uses:  D0
; Apple: OS/HFS/CMMAINT.a:156-210
;---------------------------------------------------------------------------------------------------
CMKeyCmp:
        MOVEM.L   D1-D2/A0-A3,-(SP)
        MOVEA.L   A0,A2                         ; A2 = first key
        MOVEA.L   A1,A3                         ; A3 = the other key
        MOVE.L    ckrParID(A2),D0
        CMP.L     ckrParID(A3),D0
        BHI.S     CMKeyCmp.larger               ; an unsigned compare: a ParID is not negative
        BCS.S     CMKeyCmp.smaller
        LEA       ckrCName(A2),A0               ; the same ParID: compare the names
        LEA       ckrCName(A3),A1
        MOVEQ     #0,D0                         ; D0 = both lengths, one in each word
        MOVE.B    (A0)+,D0                      ; A0 = the characters of the name
        SWAP      D0
        MOVE.B    (A1)+,D0
        _RelString                              ; `a` and `A` are equal
        BEQ.S     CMKeyCmp.equal
        BGT.S     CMKeyCmp.larger
CMKeyCmp.smaller:
        MOVEQ     #-1,D0
        BRA.S     CMKeyCmp.exit
CMKeyCmp.equal:
        MOVEQ     #0,D0
        BRA.S     CMKeyCmp.exit
CMKeyCmp.larger:
        MOVEQ     #1,D0
CMKeyCmp.exit:
        MOVEM.L   (SP)+,D1-D2/A0-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LOCCNODE                                                                                  $00813E
;
; Finds the record of a file or a directory. If the caller gives only a DirID, LOCCREC finds the
; thread. The thread contains the ParID and the name of the directory, and with these the routine
; finds the directory record.
;
; In:    D0.L  ParID of the item, or the DirID of a directory
;        A0.L  name, or 0 if D0 is a DirID
;        D2.L  node to look in first, or 0
;        A2.L  VCB
;        A4.L  catalog variables from CMSetUp
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30) or a disk error
;        A0.L  key of the record, in the cache
;        A1.L  data of the record, in the cache
;        D1.W  length of the data
;        D2.L  node that has the record
;        (A4)  the key of the record that the routine found
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/CMMAINT.a:216-263
;---------------------------------------------------------------------------------------------------
LOCCNODE:
        MOVE.L    (SP)+,-(A6)
        JSR       LOCCREC(PC)
        BNE.S     LOCCNODE.exit                 ; not found
        CMPI.B    #cdrThdRec,(A1)
        BNE.S     LOCCNODE.exit                 ; a file or directory record: complete
        LEA       thdCName(A1),A0
        MOVE.L    thdParID(A1),D0
        BSR.W     LOCCREC                       ; D2 = the node of the thread: look there first
LOCCNODE.exit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LOCCREC                                                                                   $00815E
;
; Goes to the routine in the low-memory vector JLocCRec. In this ROM it is VLOCCREC.
;
; In:    as for VLOCCREC
; Out:   as from VLOCCREC
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/CMMAINT.a:269-298
;---------------------------------------------------------------------------------------------------
LOCCREC:
        MOVE.L    JLocCRec,-(SP)                ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VLOCCREC                                                                                  $008164
;
; Finds one record in the catalog. With a name it is a file or directory record. Without a name it
; is the thread of a directory.
;
; In:    D0.L  ParID, or a DirID for a thread
;        A0.L  name, or 0
;        D2.L  node to look in first, or 0. The routine uses it only with a name
;        A2.L  VCB
;        A4.L  catalog variables from CMSetUp
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30) or a disk error
;        A0.L  key of the record, in the cache
;        A1.L  data of the record, in the cache
;        D1.W  length of the data
;        D2.L  node that has the record
;        (A4)  the key that the routine made
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/CMMAINT.a:299-327
;---------------------------------------------------------------------------------------------------
VLOCCREC:
        MOVE.L    (SP)+,-(A6)
        LEA       (A4),A1                       ; the key goes to the start of the variables
        JSR       BuildKey(PC)
        MOVE.L    A0,D0                         ; is there a name?
        BNE.S     VLOCCREC.find
        MOVEQ     #0,D2                         ; no: do not use the node number
VLOCCREC.find:
        LEA       (A4),A0
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTSearch(PC)
        BEQ.S     VLOCCREC.exit
        CMPI.W    #btnotfound,D0
        BNE.S     VLOCCREC.exit                 ; disk error
        MOVEQ     #cmnotfound,D0
VLOCCREC.exit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; UpdCName                                                                                  $00818C
;
; Copies a name into a record of the catalog. It cuts a name that is longer than 31 characters. It
; does not clear the remaining bytes of the field.
;
; In:    A0.L  name
;        A1.L  field for the name, 32 bytes
; Out:   none
; Uses:  none
; Apple: OS/HFS/CMMAINT.a:334-359
;---------------------------------------------------------------------------------------------------
UpdCName:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        MOVEQ     #0,D0                         ; D0 = length of the name
        MOVE.B    (A0)+,D0
        MOVEQ     #cmMaxCName,D1
        CMP.W     D1,D0
        BLE.S     UpdCName.copy
        MOVE.W    D1,D0                         ; too long: cut it
UpdCName.copy:
        MOVE.B    D0,(A1)+                      ; the length byte
        _BlockMove                              ; the characters
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; BTClose                                                                                   $0081A6
;
; Goes to the routine in the low-memory vector JBTClose. In this ROM it is VBTCLOSE. Each routine
; that other files call in the B-tree code has a vector of this type. Thus a patch can replace the
; routine.
;
; In:    as for VBTCLOSE
; Out:   as from VBTCLOSE
; Uses:  D0
; Name:  Apple, BTSVCS.a:143, and the map
; Map:   BTCLOSE and BTSVCS
; Apple: OS/HFS/BTSVCS.a:129-145
;---------------------------------------------------------------------------------------------------
BTClose:
BTSVCS:
        MOVE.L    JBTClose,-(SP)                ; push the address of the routine
        RTS                                     ; and jump to it: no register changes
