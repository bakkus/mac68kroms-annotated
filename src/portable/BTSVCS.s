; BTSVCS.s
; File system: the calls of the B*-trees (OS/HFS/BTSVCS.a)
; $00D610-$00DD62
;
; This introduction is about the 4 files from BTSVCS.s to BTMAINT2.s.
;
; A B*-tree is a file with records in the order of their keys. Each HFS volume has 2 of them: the
; extents tree (FXM.s) and the catalog (CMSVCS.s). That code makes the keys and the records.
; These 4 files find, add and erase them, and do not use their data. The mount of a volume opens the
; 2 trees (AccessBT in TURBOFS.s). For each tree, it gives BTOpen a routine that compares 2 keys.
;
; NODES. The file has nodes of 512 bytes. The number of a node is its block in the file, and a node
; uses one buffer of the cache. The first 14 bytes of a node are its descriptor:
;
;     0    ndFLink, the next node on the same level, 0 = none
;     4    ndBLink, the previous node on the same level, 0 = none
;     8    ndType: $FF = leaf, 0 = index, 1 = header, 2 = map
;     9    ndNHeight: 1 = leaf, and 1 more for each level above
;     $A   ndNRecs, the number of records
;
; The records start at $E, one after the other. A table of words is at the end of the node. The last
; word is the offset of record 0, the word before it is for record 1, and so on. The lowest word is
; the offset of the free space, which is between the records and the table. Thus the next offset
; shows where a record ends.
;
; A record of a leaf or an index node starts with the length byte of the key, then the key. The
; data start at the next even address. LocRec finds the key and the data.
;
; KINDS OF NODES.
;
;     leaf      The records of the caller. The links connect the leaf nodes in key order.
;     index     One record for each node of the level below: its first key and its number (a long).
;               These keys all have the maximum length, with zeros at the end.
;     header    Node 0. Record 0 has the data of the tree. Record 2 is the first part of a map. It
;               has one bit for each node, 1 = used.
;     map       One record, the next part of this map. The chain starts at ndFLink of the header.
;
; CONTROL BLOCK. BTOpen makes a BTCB for each tree, and fcbBTCBPtr in the FCB points to it.
;
;     0    flags: btcDirty, and the work for the level above: btcKeyUpd, btcNewIRec, btcDelIRec
;     2    the refnum                           $1A  the root node
;     4    the routine that compares 2 keys     $1E  the number of records in the leaf nodes
;     8    the cache                            $22  the first leaf
;     $C   the variables of a call              $26  the last leaf
;     $10  the level of the node in use         $2A  the size of a node
;     $12  the marker: the last node            $2C  the maximum length of a key
;     $16  the marker: the last index           $2E  the number of nodes
;     $18  the depth, 0 = an empty tree         $32  the number of free nodes
;
; The part from $18 is a copy of record 0 of the header node. If btcDirty is 1, BTFlush copies it
; back into that node. The marker is the last position that BTSearch or BTGetRecord found.
; BTGetRecord goes from there to the next or the previous record. It uses the links of the leaf
; nodes, not the index nodes.
;
; VBTCLOSE releases a BTCB. Only VFCLOSE calls it, and only for the 2 trees of a volume. This occurs
; when the volume goes offline or away (FlushBuffers in TURBOFS.s).
;
; SEARCH. The caller can give BTSearch the number of a leaf, and BTSearch looks there first. If the
; key is not there, TreeSearch starts at the root, which is level 1. SearchNode finds the position
; of the key in one node. In an index node, TreeSearch follows the record with the same key. If
; there is none, it follows the record before that position, or record 0. In the leaf, the result is
; the record, or the position for a new one.
;
; TreeSearch also writes the path. For each level, this is the number of the node and the index of
; the record. VBTINSERT and VBTDELETE use it to go up again, because a node has no link to the level
; above. The path is on the file system stack (A6), where BTSetUp makes space for 8 levels.
;
; HOW A RECORD GOES IN. VBTINSERT starts at the leaf and goes up:
;
;     1. EXTBTFILE makes the file longer if necessary. There must be a free node for each level and
;        one for a new root.
;     2. TreeSearch finds the leaf. InsertRec puts the record there if there is sufficient space.
;        If the tree is empty, a new leaf is also the root.
;     3. If the node is full, RotateLt moves records from its start to the end of the left node.
;     4. If this is not possible, SplitLt makes a new node on the left. RotateLt then divides the
;        records between the new node and the full node.
;     5. If the first key of a node is different after this, UpdIKey corrects its index record. A
;        new node needs a new index record, which BuildIRec makes. This record goes into the node
;        above with the same code, from InsertRec on.
;     6. If the root was full and SplitLt divided it, a new root gets 2 index records.
;
; HOW A RECORD GOES OUT. VBTDELETE removes the record with DeleteRec. It never puts the records of 2
; nodes together, also if the nodes are almost empty. Only an empty node goes out of the tree. The
; code removes it from the chain, and FREENODE clears its bit in the map. Then the same code erases
; its index record on the level above. If the root is an index node with one record, the node below
; it becomes the root.
;
; SIZE OF THE FILE. VEXTBTFILE makes the file larger by one clump, or by less if the disk is almost
; full. The first new node becomes a map node if the map is too short. VUPDALTMDB then writes the
; new size and the extents into the copy of the master directory block near the end of the disk. For
; a floppy disk, it asks the disk driver for the number of blocks. FREENODE does not make the file
; smaller. The code calculates the number of nodes with a DIVU, which has a result of 16 bits. Thus
; a tree with 65,536 nodes (32 MB) or more gets an incorrect number.
;
; NAMES. A routine such as BTSearch only jumps through a vector in the OS trap table, and a patch
; can change the vector. The code is in VBTSEARCH. BTClose jumps to VBTCLOSE, AllocNode jumps to
; VALLOCNODE, RotateLt moves records to the left node, and BuildIRec makes an index record.
;
; FAULTS. VBTDELETE, VBTFLUSH, VBTINSERT, VBTOPEN and VBTSEARCH have faults.

;---------------------------------------------------------------------------------------------------
; BTClose                                                                                   $00D610
;
; Goes to the routine in the low-memory vector JBTClose. In this ROM it is VBTCLOSE. Each routine
; that the other parts of the file system call has a vector of this type. Thus a patch can replace
; the routine.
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

;---------------------------------------------------------------------------------------------------
; VBTCLOSE                                                                                  $00D616
;
; Closes a B-tree file. It flushes the file, tells the cache to remove its blocks and releases its
; BTCB, the control block of the B-tree code. It does not close the FCB.
;
; In:    D0.W  refnum of the file
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:146-179
;---------------------------------------------------------------------------------------------------
VBTCLOSE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D4/A0-A4,-(A6)
        MOVE.W    D0,D3                         ; D3 = refnum
        MOVE.W    D3,D0
        JSR       LocBTCB(PC)                   ; A4 = BTCB
        JSR       BTFlush(PC)
        ; If the volume is off-line, BTFlush gives the refnum as an error (look at VBTFLUSH). Then
        ; the BTCB stays in memory.
        BNE.S     VBTCLOSE.BCExit               ; error: the file stays open
        MOVE.W    D3,D0
        MOVEQ     #kFCtrash,D1                  ; flush again. VFLUSHCACHE can go to its exit before it makes the blocks empty
        MOVEA.L   btcCQPtr(A4),A1
        JSR       FlushCache(PC)
        BNE.S     VBTCLOSE.BCExit
        MOVEA.L   A4,A0
        _DisposPtr
        MOVEA.L   FCBSPtr,A4
        CLR.L     fcbBTCBPtr(A4,D3.W)           ; the FCB has no BTCB
        CLR.W     D0
VBTCLOSE.BCExit:
        MOVEM.L   (A6)+,D1-D4/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTDelete                                                                                  $00D650
;
; Goes to the routine in the low-memory vector JBTDelete. In this ROM it is VBTDELETE.
;
; In:    as for VBTDELETE
; Out:   as from VBTDELETE
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:187-202
;---------------------------------------------------------------------------------------------------
BTDelete:
        MOVE.L    JBTDelete,-(SP)               ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTDELETE                                                                                 $00D656
;
; Erases the record with a given key from a B-tree. The records are in the leaf nodes. Each node
; above has one index record for each node below it: the first key of that node and its number. Thus
; the change of a leaf can change the levels above it, and the routine goes up one level at a time.
; The flag btcKeyUpd shows that the first key of a node is different. The flag btcDelIRec shows that
; a node is empty and that its index record must go.
;
; In:    D0.W  refnum of the B-tree file
;        A0.L  key
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) or an error of GetNode
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:203-439. That version also counts the writes
;---------------------------------------------------------------------------------------------------
VBTDELETE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D5/A0-A4,-(A6)
        ; In all the routine: A3 = the node of this level, A2 = the node above it. D5 = the index of
        ; the record in A3.
        ; D3 = the number of node A3, but only above the leaf level.
        BSR.W     BTSetUp                       ; A4 = BTCB, with space for the path
        CLR.L     btcNodeM(A4)                  ; BTGetRecord cannot continue from its last record
        SUBA.L    A2,A2                         ; 0 = no node to release
        SUBA.L    A3,A3
        ; Step 1: find the leaf. TreeSearch also writes the path from the root to the leaf into the
        ;         variables.
        JSR       TreeSearch(PC)                ; A1 = leaf, D1 = index of the record
        MOVEA.L   A1,A3                         ; MOVEA does not change the condition codes
        BNE.W     VBTDELETE.BDExit1             ; no such key, or an error of GetNode
        MOVE.W    D1,D5
        ; Step 2: erase record D5 of node A3. From here the code is the same for a leaf and for an
        ;         index node.
VBTDELETE.BDDelete:
        MOVEA.L   A3,A1
        MOVE.W    D5,D1
        JSR       DeleteRec(PC)
        MOVEA.L   A3,A0
        JSR       MarkBlock(PC)
        TST.W     D5                            ; was it the first record?
        BNE.S     VBTDELETE.count
        BSET      #btcKeyUpd,(A4)               ; yes: the key in the node above is not correct
VBTDELETE.count:
        CMPI.B    #ndLeafNode,ndType(A3)
        BNE.S     VBTDELETE.BDRemove
        SUBQ.L    #1,btcNRecs(A4)               ; the count is for records in leaf nodes only
        ; Step 3: if the node is empty, remove it from the chain of nodes on this level and free it.
VBTDELETE.BDRemove:
        TST.W     ndNRecs(A3)
        BGT.S     VBTDELETE.BDNxtLev            ; it has more records
        MOVEA.L   A3,A0
        JSR       GetLtSib(PC)                  ; A1 = the node to the left
        BNE.W     VBTDELETE.BDExit1
        TST.L     D1                            ; its number, 0 = none
        BEQ.S     VBTDELETE.right
        MOVE.L    (A3),(A1)                     ; its ndFLink does not point to node A3 after this
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A1,A0
        JSR       RelNode(PC)
VBTDELETE.right:
        MOVEA.L   A3,A0
        JSR       GetRtSib(PC)                  ; A1 = the node to the right
        BNE.W     VBTDELETE.BDExit1
        TST.L     D1
        BEQ.S     VBTDELETE.BDUpdPtrs
        MOVE.L    ndBlink(A3),ndBlink(A1)       ; the same for its ndBlink
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A1,A0
        JSR       RelNode(PC)
VBTDELETE.BDUpdPtrs:
        CMPI.B    #ndLeafNode,ndType(A3)
        BNE.S     VBTDELETE.BDFree
        TST.L     ndBlink(A3)
        BNE.S     VBTDELETE.lastLf
        MOVE.L    (A3),btcFNode(A4)             ; it was the first leaf: the next one is first
VBTDELETE.lastLf:
        TST.L     (A3)                          ; ndFLink
        BNE.S     VBTDELETE.BDFree
        MOVE.L    ndBlink(A3),btcLNode(A4)      ; it was the last leaf
VBTDELETE.BDFree:
        MOVEA.L   A3,A0
        JSR       ClrNode(PC)                   ; all bytes 0
        MOVEQ     #kRBdirty,D1
        JSR       RelNode(PC)
        SUBA.L    A3,A3                         ; A3 = 0: there is no node to release
        MOVE.W    btcLevel(A4),D0
        JSR       LocTPR(PC)                    ; A0 = the entry for this level in the path
        MOVE.L    (A0),D1                       ; D1 = the number of the node, tprNodeN
        MOVE.W    btcRefNum(A4),D0
        JSR       FREENODE(PC)                  ; clear its bit in the map
        BSET      #btcDelIRec,(A4)              ; its index record must go also
        BCLR      #btcKeyUpd,(A4)               ; thus a new key is not necessary
        ; Step 4: go up one level, if there is work there.
VBTDELETE.BDNxtLev:
        SUBQ.W    #1,btcLevel(A4)
        BEQ.S     VBTDELETE.BDRoot              ; this was the root
        BTST      #btcKeyUpd,(A4)
        BNE.S     VBTDELETE.parent
        BTST      #btcDelIRec,(A4)
        BEQ.W     VBTDELETE.BDExit              ; no work
VBTDELETE.parent:
        MOVE.W    btcLevel(A4),D0
        JSR       LocTPR(PC)
        MOVE.W    tprRIndx(A0),D5               ; D5 = the index record for node A3
        MOVE.L    (A0),D2                       ; D2 = the number of the node above
        MOVEQ     #0,D1
        JSR       GetNode(PC)
        BNE.W     VBTDELETE.BDExit1
        MOVEA.L   A0,A2                         ; A2 = the node above
        BTST      #btcKeyUpd,(A4)
        BEQ.S     VBTDELETE.child
        ; Copy the first key of node A3 into its index record.
        MOVE.W    D5,D0                         ; A1 = the index record, A0 = the first key of A3
        MOVEA.L   A2,A1
        JSR       GetRecA(PC)
        MOVE.L    A0,-(SP)
        MOVEA.L   A3,A1
        CLR.W     D0
        JSR       GetRecA(PC)
        MOVEA.L   (SP)+,A1
        JSR       UpdIKey(PC)                   ; fills a short key with zero bytes
        MOVEA.L   A2,A0
        JSR       MarkBlock(PC)
        TST.W     D5                            ; was the index record the first in its node?
        BEQ.S     VBTDELETE.child               ; yes: the next level must also get the new key
        BCLR      #btcKeyUpd,(A4)
VBTDELETE.child:
        MOVEQ     #0,D1                         ; release the lower node
        MOVEA.L   A3,A0
        JSR       RelNode(PC)
        MOVEA.L   A2,A3                         ; the node above is the node of the next turn
        MOVE.L    D2,D3                         ; the number of the node: step 5 uses all 32 bits
        BCLR      #btcDelIRec,(A4)              ; must the index record go?
        BEQ.S     VBTDELETE.keyOnly
        BRA.W     VBTDELETE.BDDelete            ; yes: erase it with the same code
VBTDELETE.keyOnly:
        BTST      #btcKeyUpd,(A4)
        BNE.S     VBTDELETE.BDNxtLev            ; the key change continues one level up
        BRA.S     VBTDELETE.BDExit
        ; Step 5: at the root. The tree can be empty, or it can have a level that is not necessary.
VBTDELETE.BDRoot:
        MOVE.L    A3,D0                         ; did step 3 free the root?
        BNE.S     VBTDELETE.BDUpdDepth
        CLR.W     btcDepth(A4)                  ; yes: the tree is empty
        CLR.L     btcRoot(A4)
        BRA.S     VBTDELETE.BDExit
VBTDELETE.BDUpdDepth:
        CMPI.W    #1,ndNRecs(A3)
        BGT.S     VBTDELETE.BDExit              ; the root has more than one record
        TST.B     ndType(A3)                    ; ndIndxNode = 0
        BNE.S     VBTDELETE.BDExit              ; the root is a leaf: one record is good
        ; The root is an index node with one record. The node that this record points to becomes the
        ; root.
        SUBQ.W    #1,btcDepth(A4)
        MOVEQ     #0,D1
        MOVEA.L   A3,A1
        JSR       LocRec(PC)                    ; A1 = the data of the index record: a node number
        MOVE.L    (A1),btcRoot(A4)
        MOVEA.L   A3,A0
        JSR       ClrNode(PC)
        MOVEQ     #kRBdirty,D1
        JSR       RelNode(PC)
        SUBA.L    A3,A3
        MOVE.L    D3,D1                         ; the number of the root, all 32 bits
        MOVE.W    btcRefNum(A4),D0
        JSR       FREENODE(PC)                  ; the code does not test the result
        MOVE.L    btcRoot(A4),D3
        MOVE.L    D3,D2
        MOVEQ     #0,D1
        JSR       GetNode(PC)
        BNE.S     VBTDELETE.BDExit1
        MOVEA.L   A0,A3
        BRA.S     VBTDELETE.BDUpdDepth          ; do this step again with the new root
VBTDELETE.BDExit:
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.W     D0
VBTDELETE.BDExit1:
        MOVE.W    D0,-(A6)                      ; keep the result code
        ; A bug: after an error of GetNode at the root, A3 is the A1 of the caller, not a
        ;        node. RelBlock then clears bit 6 of the byte at A3-2. For the thread in CMDELETECN
        ;        ($00D126), that byte is in the return address of this routine on the A6 stack.
        MOVEA.L   A3,A0                         ; the last node, or 0
        MOVEQ     #0,D1
        JSR       RelNode(PC)
        MOVE.W    (A6)+,D0
        BSR.W     BTCleanUp                     ; remove the path from the A6 stack
        MOVEM.L   (A6)+,D1-D5/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTFlush                                                                                   $00D802
;
; Goes to the routine in the low-memory vector JBTFlush. In this ROM it is VBTFLUSH.
;
; In:    as for VBTFLUSH
; Out:   as from VBTFLUSH
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:447-463
;---------------------------------------------------------------------------------------------------
BTFlush:
        MOVE.L    JBTFlush,-(SP)                ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTFLUSH                                                                                  $00D808
;
; Flushes a B-tree file. If the header data in the BTCB changed, the routine first copies it into
; the header node, which is node 0. Then it flushes the blocks of the file. FlushCache can keep the
; blocks in memory, if CacheFlag is zero and the cache has sufficient clean buffers.
;
; In:    D0.W  refnum of the file
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes. For an off-line volume it is the refnum
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:464-518
;---------------------------------------------------------------------------------------------------
VBTFLUSH:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D4/A0-A4,-(A6)
        MOVE.W    D0,D3                         ; D3 = refnum
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D3.W),A2
        TST.W     vcbDrvNum(A2)
        ; A bug: D0 contains the refnum here, which is not 0. Thus the caller gets an error, but
        ; there is no data to write. The version of 1994 gives 0 (BTSVCS.a:459).
        BEQ.S     VBTFLUSH.BFExit               ; off-line
        JSR       LocBTCB(PC)                   ; A4 = BTCB
        BCLR      #btcDirty,(A4)                ; test the flag and clear it
        BEQ.S     VBTFLUSH.BFFlush              ; the header did not change
        MOVEQ     #0,D1
        MOVEQ     #0,D2                         ; node 0 = the header node
        JSR       GetNode(PC)
        BNE.S     VBTFLUSH.BFExit               ; error: the flag is clear, but the disk has the previous header
        MOVEA.L   A0,A3
        MOVE.W    #$1D,D0                       ; lenMemBTH bytes
        LEA       btcDepth(A4),A0               ; from btcDepth to the end of the BTCB
        LEA       lenND(A3),A1                  ; the header record is after the node descriptor
VBTFLUSH.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D0,VBTFLUSH.copy
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A3,A0
        JSR       RelNode(PC)
        BNE.S     VBTFLUSH.BFExit
VBTFLUSH.BFFlush:
        MOVE.W    D3,D0
        MOVEQ     #0,D1                         ; keep the blocks in the cache
        MOVEA.L   btcCQPtr(A4),A1
        JSR       FlushCache(PC)
VBTFLUSH.BFExit:
        MOVEM.L   (A6)+,D1-D4/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTGetRecord                                                                               $00D866
;
; Goes to the routine in the low-memory vector JBTGetRecord. In this ROM it is VBTGETRECORD.
;
; In:    as for VBTGETRECORD
; Out:   as from VBTGETRECORD
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/BTSVCS.a:526-550
;---------------------------------------------------------------------------------------------------
BTGetRecord:
        MOVE.L    JBTGetRecord,-(SP)            ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTGETRECORD                                                                              $00D86C
;
; Gets a record by its position. The position is relative to the last record that BTSearch or
; BTGetRecord used. The BTCB keeps this marker: btcNodeM is the node and btcIndexM is the index in
; it. The leaf nodes are a chain in the sequence of the keys. Thus the routine does not use the
; index nodes.
;
; In:    D0.W  refnum of the B-tree file
;        D1.W  how many records to move: 1 = the next record, 0 = the same record, -1 = the previous
;              record
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) if there is no marker or no
;              such record, or an error of GetNode
;        A0.L  key of the record, in the cache
;        A1.L  data of the record, in the cache
;        D1.W  length of the data
;        D2.L  node that has the record
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/BTSVCS.a:551-635
;---------------------------------------------------------------------------------------------------
VBTGETRECORD:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D3-D5/A2-A4,-(A6)
        BSR.W     BTSetUp                       ; A4 = BTCB
        MOVE.W    D1,D5                         ; D5 = how many records to move
        SUBA.L    A3,A3                         ; A3 = 0: there is no node to release
        MOVE.W    btcIndexM(A4),D4              ; D4 = index
        MOVE.L    btcNodeM(A4),D3               ; D3 = node
        BNE.S     VBTGETRECORD.move
        MOVEQ     #btnotfound,D0                ; no marker: BTInsert and BTDelete clear it
        BRA.S     VBTGETRECORD.GRExit1
VBTGETRECORD.move:
        ADD.W     D5,D4                         ; this index can be in a different node
VBTGETRECORD.GRLocate:
        BSR.S     GRGetNode                     ; release node A3 and get node D3
        BNE.S     VBTGETRECORD.GRExit1
VBTGETRECORD.test:
        TST.W     D4
        BLT.S     VBTGETRECORD.left             ; before the first record of this node
        MOVE.W    ndNRecs(A3),D1
        CMP.W     D1,D4
        BLT.S     VBTGETRECORD.GRGotIt
        MOVE.L    (A3),D0                       ; after the last record: ndFLink, the next node
        BEQ.S     VBTGETRECORD.atEnd
        MOVE.L    D0,D3
        SUB.W     D1,D4                         ; the index in the next node
        BRA.S     VBTGETRECORD.GRLocate
VBTGETRECORD.atEnd:
        MOVE.W    D1,D4                         ; put the marker on the last record
        SUBQ.W    #1,D4
        BRA.S     VBTGETRECORD.none
VBTGETRECORD.left:
        MOVE.L    ndBlink(A3),D0                ; the previous node
        BEQ.S     VBTGETRECORD.atStart
        MOVE.L    D0,D3
        BSR.S     GRGetNode
        BNE.S     VBTGETRECORD.GRExit1
        ADD.W     ndNRecs(A3),D4                ; the index in the previous node
        BRA.S     VBTGETRECORD.test
VBTGETRECORD.atStart:
        MOVEQ     #0,D4                         ; put the marker on the first record
VBTGETRECORD.none:
        MOVE.L    D3,btcNodeM(A4)
        MOVE.W    D4,btcIndexM(A4)
        MOVEQ     #btnotfound,D0
        BRA.S     VBTGETRECORD.GRExit1
VBTGETRECORD.GRGotIt:
        MOVE.W    D4,D1
        MOVEA.L   A3,A1
        JSR       LocRec(PC)                    ; A0, A1, D1 = key, data, length
        MOVE.L    D3,btcNodeM(A4)               ; the new marker
        MOVE.W    D4,btcIndexM(A4)
        CLR.W     D0
        ; The routine releases the node, but the pointers stay good until the cache uses the buffer
        ; again.
VBTGETRECORD.GRExit1:
        MOVEM.L   D0-D1/A0-A1,-(A6)             ; keep the results
        BSR.S     GRRelNode                     ; release node A3
        MOVEM.L   (A6)+,D0-D1/A0-A1
        MOVE.L    D3,D2
        BSR.W     BTCleanUp                     ; remove the variables from the A6 stack
        MOVEM.L   (A6)+,D3-D5/A2-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GRGetNode                                                                                 $00D8F6
;
; Releases node A3 and gets node D3 in its position. A part of VBTGETRECORD.
;
; In:    A3.L  node to release, or 0
;        D3.L  number of the next node
;        A4.L  BTCB
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes
;        A3.L  the new node, or 0 after an error
; Uses:  D0-D2, A0, A3
; Apple: OS/HFS/BTSVCS.a:641-655
;---------------------------------------------------------------------------------------------------
GRGetNode:
        MOVE.L    (SP)+,-(A6)
        BSR.S     GRRelNode
        MOVEQ     #0,D1                         ; no options
        MOVE.L    D3,D2
        JSR       GetNode(PC)
        BNE.S     GRGetNode.exit
        MOVEA.L   A0,A3
GRGetNode.exit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GRRelNode                                                                                 $00D90C
;
; Releases node A3. A part of VBTGETRECORD.
;
; In:    A3.L  node to release, or 0
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes
;        A3.L  0
; Uses:  D0, D1, A0, A3
; Apple: OS/HFS/BTSVCS.a:659-673
;---------------------------------------------------------------------------------------------------
GRRelNode:
        MOVE.L    (SP)+,-(A6)
        MOVEQ     #0,D1                         ; no options: the node did not change
        MOVEA.L   A3,A0
        JSR       RelNode(PC)                   ; does not do work if A0 is 0
        SUBA.L    A3,A3                         ; thus the next call does not release it again
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTINSERT                                                                                  $00D91E
;
; Goes to the routine in the low-memory vector JBTInsert. In this ROM it is VBTINSERT.
;
; In:    as for VBTINSERT
; Out:   as from VBTINSERT
; Uses:  D0, D2
; Apple: OS/HFS/BTSVCS.a:681-700
;---------------------------------------------------------------------------------------------------
BTINSERT:
        MOVE.L    JBTInsert,-(SP)               ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTINSERT                                                                                 $00D924
;
; Puts a new record into a B-tree. The record goes into the leaf node where its key belongs. If that
; node is full, the routine moves records to the node on its left. If that is not possible, it
; divides the node: a new node on the left gets the first part of the records. Each change of a
; first key and each new node also changes the level above. Thus the routine goes up one level at a
; time, and can add a new root at the end.
;
; In:    D0.W  refnum of the B-tree file
;        A0.L  key
;        A1.L  data of the record
;        D1.W  length of the data
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btexists($21), btnoFit($23), or the code of
;              a different error
;        D2.L  node that has the new record
; Uses:  D0, D2
; Apple: OS/HFS/BTSVCS.a:701-1056. That version also counts the writes
;---------------------------------------------------------------------------------------------------
VBTINSERT:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/D3-A4,-(A6)
        ; The routine uses these registers for all levels. A3 = the node for the record, D3 = its
        ; number, D5 = the index of the record.
        ; A2 = the node on its left, D2 = its number. D7 = the record, D6 = its length. D4 = the
        ; node of the level above.
        JSR       LocBTCB(PC)
        MOVE.L    A1,D7                         ; the data
        MOVE.W    D1,D6                         ; its length
        MOVE.L    A0,D5                         ; D5 = the key
        ; Step 1: make sure that there are sufficient free nodes. In the worst condition, each level
        ; divides a node and the tree gets a new root.
        MOVEQ     #1,D3
        ADD.W     btcDepth(A4),D3
        CMP.L     btcFree(A4),D3
        BLE.S     VBTINSERT.BIInit
VBTINSERT.extend:
        JSR       EXTBTFILE(PC)                 ; make the file longer
        BNE.W     VBTINSERT.BIExit2             ; error, for example a full disk
        CMP.L     btcFree(A4),D3
        BGT.S     VBTINSERT.extend              ; not sufficient
VBTINSERT.BIInit:
        MOVE.W    btcRefNum(A4),D0
        BSR.W     BTSetUp                       ; space for the path and for one index record
        MOVEM.L   D6-D7,-(A6)                   ; keep the length and the address of the data for step 4
        MOVEQ     #0,D4                         ; 0 = no node to release
        SUBA.L    A2,A2
        SUBA.L    A3,A3
        CLR.L     btcNodeM(A4)                  ; BTGetRecord cannot continue from its last record
        ; Step 2: make the record in the variables. Only the key is correct. The bytes after the
        ; key, also those after the end of the variables, are random.
        ; Their number is correct, and step 4 writes the data into the node.
        MOVEA.L   btcVarPtr(A4),A1
        LEA       btVRecord(A1),A1
        MOVEA.L   D5,A0
        MOVEQ     #0,D0
        MOVE.B    (A0),D0                       ; length of the key
        ADDQ.L    #2,D0                         ; add the length byte, and make the sum even
        LSR.L     #1,D0
        LSL.L     #1,D0
        ADD.W     D0,D6                         ; the length of key and data together
        _BlockMove                              ; copy the key
        ADDQ.W    #1,D6                         ; make the length even
        LSR.W     #1,D6
        LSL.W     #1,D6
        MOVE.L    A1,D7                         ; D7 = the record
        ; Step 3: find the position of the key.
VBTINSERT.BISearch:
        JSR       TreeSearch(PC)                ; A1 = leaf, D2 = its number, D1 = index
        MOVEA.L   A1,A3
        BNE.S     VBTINSERT.notIn
        MOVEQ     #btexists,D0                  ; found: the key is in the tree
        BRA.W     VBTINSERT.BIExit1
VBTINSERT.notIn:
        CMPI.W    #btnotfound,D0
        BNE.W     VBTINSERT.BIExit1             ; an error of GetNode
        MOVE.L    D2,D3                         ; D3 = number of the leaf
        MOVE.W    D1,D5                         ; D5 = index for the new record
        TST.W     btcLevel(A4)
        BGT.S     VBTINSERT.BIInsert
        ; The tree is empty. The first leaf is also the root.
        MOVE.W    btcRefNum(A4),D0
        JSR       AllocNode(PC)                 ; D1 = number of the new node
        BNE.W     VBTINSERT.BIExit1
        MOVE.L    D1,D3
        JSR       InitNode(PC)
        BNE.W     VBTINSERT.BIExit1
        MOVEA.L   A0,A3
        MOVE.B    #ndLeafNode,ndType(A3)
        MOVEQ     #1,D0
        MOVE.B    D0,ndNHeight(A3)
        MOVE.W    D0,btcDepth(A4)
        MOVE.L    D3,btcRoot(A4)
        MOVE.L    D3,btcFNode(A4)
        MOVE.L    D3,btcLNode(A4)
        MOVE.W    #1,btcLevel(A4)
        ; Step 4: put record D7 into node A3. From here the code is the same for a leaf and for an
        ; index node.
VBTINSERT.BIInsert:
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVEA.L   A3,A1
        MOVE.W    D5,D1
        JSR       InsertRec(PC)                 ; possible only if the node has sufficient space
        BNE.S     VBTINSERT.BIRotate
        TST.W     D5                            ; is it the first record of the node?
        BNE.S     VBTINSERT.BIInsDone
        BSET      #btcKeyUpd,(A4)               ; yes: the key in the level above is not correct
        BRA.S     VBTINSERT.BIInsDone
        ; Node A3 is full. Try to move records to the node on the left.
VBTINSERT.BIRotate:
        MOVEA.L   A3,A0
        JSR       GetLtSib(PC)                  ; A1 = that node, D1 = its number
        BNE.W     VBTINSERT.BIExit1
        TST.L     D1
        BEQ.S     VBTINSERT.BISplit             ; there is none
        MOVE.L    D1,D2
        MOVEA.L   A1,A2
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVE.W    D5,D1
        JSR       RotateLt(PC)                  ; the result: A1 = the node with the new record, D1 = its index
        BNE.S     VBTINSERT.BISplit             ; not sufficient space there
        BRA.S     VBTINSERT.BISplit1
VBTINSERT.BISplit:
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVE.W    D5,D1
        JSR       SplitLt(PC)                   ; A2, D2 = the new node on the left. A1, D1 as above
        BEQ.S     VBTINSERT.newNode
        MOVEQ     #btnoFit,D0                   ; each error gives this code, also a disk error
        BRA.W     VBTINSERT.BIExit1
VBTINSERT.newNode:
        BSET      #btcNewIRec,(A4)              ; the level above needs a record for the new node
VBTINSERT.BISplit1:
        BSET      #btcKeyUpd,(A4)               ; the first record of node A3 can be different
        MOVE.W    D1,D5
        MOVEA.L   A2,A0
        JSR       MarkBlock(PC)                 ; node A2 changed
VBTINSERT.BIInsDone:
        MOVEA.L   A3,A0                         ; the record is in
        JSR       MarkBlock(PC)                 ; node A3 changed
        ; In a leaf, replace the random data of step 2 with the data from the caller.
        CMPI.B    #ndLeafNode,ndType(A1)
        BNE.S     VBTINSERT.BICkDone
        MOVEM.L   (A6),D0/A0                    ; length and address from the start of the routine
        JSR       UpdDRec(PC)
        ADDQ.L    #1,btcNRecs(A4)               ; the count is for records in leaf nodes only
        MOVE.W    D5,btcIndexM(A4)
        MOVE.L    D3,D0                         ; which node has the record?
        CMPA.L    A3,A1
        BEQ.S     VBTINSERT.mark                ; node A3
        MOVE.L    D2,D0                         ; node A2
VBTINSERT.mark:
        MOVE.L    D0,btcNodeM(A4)               ; for the result in D2
        ; Step 5: go up one level, if there is work there.
VBTINSERT.BICkDone:
        BTST      #btcKeyUpd,(A4)
        BNE.S     VBTINSERT.BINxtLev
        BTST      #btcNewIRec,(A4)
        BEQ.W     VBTINSERT.BIExit              ; no work
VBTINSERT.BINxtLev:
        SUBQ.W    #1,btcLevel(A4)
        BEQ.W     VBTINSERT.BIRoot              ; that was the root
        MOVE.W    btcLevel(A4),D0
        JSR       LocTPR(PC)                    ; A0 = the entry for this level in the path
        MOVE.W    tprRIndx(A0),D5               ; D5 = the index record for node A3
        MOVE.L    (A0),D3                       ; D3 = number of the node above
        ; A bug: after an error of GetNode, the code at the end does not remove this long from the
        ; A6 stack. Thus the routine gets incorrect registers and an incorrect return
        ; address. Apple's source of 1994 has the same code.
        MOVE.L    D2,-(A6)                      ; keep the number of the left node
        MOVEQ     #0,D1
        MOVE.L    D3,D2
        JSR       GetNode(PC)
        BNE.W     VBTINSERT.BIExit1
        MOVE.L    A0,D4                         ; D4 = the node above
        MOVE.L    (A6)+,D2
        BTST      #btcKeyUpd,(A4)
        BEQ.S     VBTINSERT.child
        ; Copy the first key of node A3 into its index record.
        MOVE.W    D5,D0
        MOVEA.L   D4,A1
        JSR       GetRecA(PC)
        MOVE.L    A0,-(SP)
        MOVEA.L   A3,A1
        CLR.W     D0
        JSR       GetRecA(PC)
        MOVEA.L   (SP)+,A1
        JSR       UpdIKey(PC)                   ; A1 = the index record, A0 = the first key of A3
        MOVEA.L   D4,A0
        JSR       MarkBlock(PC)
        TST.W     D5                            ; was the index record the first in its node?
        BEQ.S     VBTINSERT.child               ; yes: the next level must also get the new key
        BCLR      #btcKeyUpd,(A4)
VBTINSERT.child:
        MOVEQ     #0,D1                         ; release node A3
        MOVEA.L   A3,A0
        JSR       RelNode(PC)
        MOVEA.L   D4,A3                         ; the node above is the node of the next turn
        MOVEQ     #0,D4
VBTINSERT.BINewRec:
        BTST      #btcNewIRec,(A4)
        BEQ.S     VBTINSERT.relLeft
        MOVEA.L   A2,A1                         ; make an index record for the new left node in the variables:
        MOVE.L    D2,D0                         ; its first key and its number
        JSR       BuildIRec(PC)
VBTINSERT.relLeft:
        MOVEQ     #0,D1                         ; release node A2
        MOVEA.L   A2,A0
        JSR       RelNode(PC)
        SUBA.L    A2,A2
        BTST      #btcNewIRec,(A4)
        BEQ.W     VBTINSERT.BICkDone            ; no new record on this level
        MOVEA.L   btcVarPtr(A4),A0              ; D7, D6 = the index record
        LEA       btVRecord(A0),A0
        MOVE.L    A0,D7
        JSR       GetMaxKey(PC)                 ; an index record has a key of full length
        ADDQ.W    #4,D0                         ; and a node number of 4 bytes
        MOVE.W    D0,D6
        BCLR      #btcNewIRec,(A4)
        ; D5 is the index record of the node that was full. The new node is on its left. Thus its
        ; record goes to position D5.
        BRA.W     VBTINSERT.BIInsert
        ; Step 6: the root. If the routine divided it, make a new root with two index records.
        ; A bug: there is no test of the depth. The path has space for 8 levels only. If the tree
        ;        has
        ; 9 levels, the last entry replaces the start of the new key.
VBTINSERT.BIRoot:
        BTST      #btcNewIRec,(A4)
        BEQ.S     VBTINSERT.BIExit              ; the root is the same node
        MOVE.W    btcRefNum(A4),D0
        JSR       AllocNode(PC)
        BNE.S     VBTINSERT.BIExit1
        MOVE.L    D1,D3                         ; D3 = number of the new root
        MOVE.L    D3,D1                         ; not necessary: D1 has this value
        JSR       InitNode(PC)
        BNE.S     VBTINSERT.BIExit1
        MOVE.L    A0,D4                         ; D4 = the new root
        CLR.B     ndType(A0)                    ; ndIndxNode = 0
        MOVEQ     #1,D0
        ADD.W     btcDepth(A4),D0
        MOVE.B    D0,ndNHeight(A0)
        MOVEA.L   A2,A1                         ; first record: the left node
        MOVE.L    D2,D0
        JSR       BuildIRec(PC)                 ; make the index record in the variables
        JSR       GetMaxKey(PC)
        ADDQ.W    #4,D0
        MOVEA.L   btcVarPtr(A4),A0
        LEA       btVRecord(A0),A0
        MOVEA.L   D4,A1
        CLR.W     D1
        JSR       InsertRec(PC)
        MOVE.W    #1,D0                         ; second record: the initial root, node A3
        JSR       LocTPR(PC)                    ; its number is in the first entry of the path
        MOVE.L    (A0),D0
        MOVEA.L   A3,A1
        JSR       BuildIRec(PC)
        JSR       GetMaxKey(PC)
        ADDQ.W    #4,D0
        MOVEA.L   btcVarPtr(A4),A0
        LEA       btVRecord(A0),A0
        MOVEA.L   D4,A1
        MOVE.W    #1,D1
        JSR       InsertRec(PC)
        MOVEA.L   D4,A0
        JSR       MarkBlock(PC)
        ADDQ.W    #1,btcDepth(A4)               ; the tree has one more level
        MOVE.L    D3,btcRoot(A4)
VBTINSERT.BIExit:
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.W     D0
VBTINSERT.BIExit1:
        MOVE.W    D0,-(A6)                      ; keep the result code
        MOVEA.L   A2,A0                         ; release the 3 nodes, or 0
        MOVEQ     #0,D1
        JSR       RelNode(PC)
        MOVEA.L   A3,A0
        JSR       RelNode(PC)
        MOVEA.L   D4,A0
        JSR       RelNode(PC)
        MOVE.W    (A6)+,D0
        MOVE.L    btcNodeM(A4),D2               ; the result in D2
        CLR.L     btcNodeM(A4)                  ; the marker is not for BTGetRecord
        BSR.W     BTCleanUp                     ; remove the variables from the A6 stack
        ADDQ.L    #8,A6                         ; and D6-D7 from step 1
VBTINSERT.BIExit2:
        MOVEM.L   (A6)+,D1/D3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTOpen                                                                                    $00DBBE
;
; Goes to the routine in the low-memory vector JBTOpen. In this ROM it is VBTOPEN.
;
; In:    as for VBTOPEN
; Out:   as from VBTOPEN
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:1064-1083
;---------------------------------------------------------------------------------------------------
BTOpen:
        MOVE.L    JBTOpen,-(SP)                 ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTOPEN                                                                                   $00DBC4
;
; Prepares a B-tree file for use. The FCB of the file must be open. The routine makes a BTCB, the
; control block of the B-tree code, in the system heap. Then it reads the header node, tests the
; values in it and copies them into the BTCB. After an error it does not release the BTCB, and
; MountVolOnce does not do this. Thus the memory is lost at each such mount.
;
; In:    D0.W  refnum of the file
;        A0.L  routine that compares two keys
;        A1.L  cache for the nodes
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btbadHdr($25), or an error of _NewPtr or
;              GetBlock
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:1084-1180
;---------------------------------------------------------------------------------------------------
VBTOPEN:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D5/A0-A4,-(A6)
        MOVE.W    D0,D3                         ; D3 = refnum
        MOVE.L    A0,D4                         ; D4 = the routine that compares
        MOVE.L    A1,D5                         ; D5 = the cache
        MOVEQ     #LenBTCB,D0
        _NewPtrSysClear                         ; all bytes are 0
        BNE.W     VBTOPEN.BOExit1               ; no memory
        MOVEA.L   A0,A4                         ; A4 = BTCB
        MOVEA.L   FCBSPtr,A3
        MOVE.L    A4,fcbBTCBPtr(A3,D3.W)        ; LocBTCB finds the BTCB here
        MOVE.W    D3,btcRefNum(A4)
        MOVE.L    D4,btcKeyCR(A4)
        MOVE.L    D5,btcCQPtr(A4)
        ; Read the header node. It is block 0 of the file.
        MOVE.W    D3,D0
        MOVEA.L   D5,A1
        MOVEQ     #0,D1                         ; a usual read
        MOVEQ     #0,D2
        JSR       GetBlock(PC)
        BNE.S     VBTOPEN.BOExit1               ; an error of GetBlock
        MOVEA.L   A0,A2
VBTOPEN.BOChkHdr:
        LEA       lenND(A2),A0                  ; A0 = the header record, after the node descriptor
        ; Test the header. The file size and all node numbers must agree with it.
        MOVE.W    bthNodeSize(A0),D0
        BEQ.S     VBTOPEN.BOBadHdr
        MOVE.W    D0,D1
        ANDI.W    #$1FF,D1                      ; it must be a multiple of 512
        BNE.S     VBTOPEN.BOBadHdr
        MOVE.L    fcbPLen(A3,D3.W),D2           ; the size of the file
        ; A bug: DIVU overflows if the file has 65536 nodes (32 MB) or more. D2 then keeps the size
        ; of the file, and the number of nodes is the low word of that size. VEXTBTFILE makes
        ; the same error, thus this number agrees with the header. But the free count can be
        ; higher than this number. Then the header is bad, and the disk does not mount.
        DIVU.W    D0,D2                         ; D2 = the number of nodes
        SWAP      D2                            ; clear the remainder
        CLR.W     D2
        SWAP      D2
        CMP.L     bthNNodes(A0),D2
        BNE.S     VBTOPEN.BOBadHdr
        CMP.L     bthFree(A0),D2                ; not more free nodes than nodes
        BCS.S     VBTOPEN.BOBadHdr
        SUBQ.L    #1,D2                         ; D2 = the last node number
        ; A bug: the depth is a word, and this compares only its high byte. The path in the
        ;        variables
        ; has 8 entries, but a depth of 9 to 2303 also passes the test.
        CMPI.B    #btMaxDepth,(A0)
        BHI.S     VBTOPEN.BOBadHdr
        CMP.L     bthRoot(A0),D2
        BCS.S     VBTOPEN.BOBadHdr
        CMP.L     bthFNode(A0),D2
        BCS.S     VBTOPEN.BOBadHdr
        CMP.L     bthLNode(A0),D2
        BCC.S     VBTOPEN.BOCpyBTH
VBTOPEN.BOBadHdr:
        MOVEQ     #btbadHdr,D0
        BRA.S     VBTOPEN.BOExit
VBTOPEN.BOCpyBTH:
        MOVE.W    #$1D,D0                       ; lenMemBTH bytes
        LEA       lenND(A2),A0
        LEA       btcDepth(A4),A1               ; the copy goes from btcDepth to the end of the BTCB
VBTOPEN.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D0,VBTOPEN.copy
        CLR.W     D0
VBTOPEN.BOExit:
        MOVE.W    D0,-(A6)                      ; keep the result code
        MOVEA.L   D5,A1
        MOVEQ     #0,D1                         ; no options
        MOVEA.L   A2,A0
        JSR       RelBlock(PC)
        BEQ.S     VBTOPEN.result
        MOVE.W    D0,(A6)                       ; an error of RelBlock replaces the result
VBTOPEN.result:
        MOVE.W    (A6)+,D0
VBTOPEN.BOExit1:
        MOVEM.L   (A6)+,D1-D5/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTSearch                                                                                  $00DC76
;
; Goes to the routine in the low-memory vector JBTSearch. In this ROM it is VBTSEARCH.
;
; In:    as for VBTSEARCH
; Out:   as from VBTSEARCH
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/BTSVCS.a:1189-1213
;---------------------------------------------------------------------------------------------------
BTSearch:
        MOVE.L    JBTSearch,-(SP)               ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTSEARCH                                                                                 $00DC7C
;
; Finds the record with a given key in a B-tree. The caller can give the number of the node where
; the record was the last time. The routine looks in that node first. This is faster, because it
; does not go through the tree from the root.
;
; In:    D0.W  refnum of the B-tree file
;        A0.L  key
;        D2.L  node to look in first, or 0 (Apple: the hint)
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) or an error of GetNode
;        A0.L  key of the record, in the cache. Only if the key is found
;        A1.L  data of the record, in the cache. Only if the key is found
;        D1.W  length of the data. After btnotfound: the index where a record with this key must go
;        D2.L  node that has the record. After btnotfound: the leaf where a record with this key
;              must go
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/BTSVCS.a:1214-1293
;---------------------------------------------------------------------------------------------------
VBTSEARCH:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D3-D7/A2-A4,-(A6)
        BSR.W     BTSetUp                       ; A4 = BTCB, with space for the path
        MOVEA.L   A0,A3                         ; A3 = key
        SUBA.L    A2,A2                         ; A2 = 0: there is no node to release
        TST.L     D2
        BEQ.S     VBTSEARCH.BSTSrch             ; no node number from the caller
        MOVEQ     #0,D1                         ; no options
        ; A bug: after an error, the branches at $00DC94 and $00DCB8 go to .BSExit without a result
        ; code on the A6 stack. The code there pulls a word that is not a result. Thus A6 is
        ; 2 bytes too high, and the routine gets incorrect registers and an incorrect return
        ; address. Apple's source of 1994 has the same code. The RelNode of this ROM does
        ; not give an error here. Thus only a patch can cause the branch at $00DCB8.
        JSR       GetNode(PC)
        BNE.S     VBTSEARCH.BSExit              ; an error of GetNode, for example btbadNode
        MOVEA.L   A0,A2
        ; The node can have a different use after the last time. Thus the routine uses it only if it
        ; is a leaf with records.
        CMPI.B    #ndLeafNode,ndType(A0)
        BNE.S     VBTSEARCH.notHere
        TST.W     ndNRecs(A0)
        BLE.S     VBTSEARCH.notHere
        MOVEA.L   A3,A0
        MOVEA.L   A2,A1
        JSR       SearchNode(PC)
        BEQ.S     VBTSEARCH.BSTSrch1            ; D1 = index
VBTSEARCH.notHere:
        MOVEA.L   A2,A0
        MOVEQ     #0,D1
        JSR       RelNode(PC)
        BNE.S     VBTSEARCH.BSExit
VBTSEARCH.BSTSrch:
        MOVEA.L   A3,A0
        JSR       TreeSearch(PC)                ; A1 = leaf, D2 = its number, D1 = index
        MOVEA.L   A1,A2
        BEQ.S     VBTSEARCH.BSTSrch1
        CMPI.W    #btnotfound,D0
        BNE.S     VBTSEARCH.BSExit1             ; an error of GetNode: there is no node to release
        ; Set the marker for BTGetRecord, also if the key is not in the tree. Then D1 is the index
        ; for a new record with this key, and the record before it has the next smaller key.
        ; VXFSEARCH uses this.
VBTSEARCH.BSTSrch1:
        MOVE.W    D1,D5
        MOVE.W    D0,-(A6)                      ; keep the result code
        MOVE.L    D2,btcNodeM(A4)
        MOVE.W    D5,btcIndexM(A4)
        TST.W     (A6)                          ; did we find the key?
        BNE.S     VBTSEARCH.BSExit              ; no
        MOVE.W    D5,D0                         ; not necessary: LocRec uses D1
        MOVEA.L   A2,A1
        JSR       LocRec(PC)                    ; A0, A1, D1 = key, data, length
VBTSEARCH.BSExit:
        MOVEM.L   D1-D2/A0-A1,-(A6)             ; keep the results
        MOVEA.L   A2,A0
        MOVEQ     #0,D1
        JSR       RelNode(PC)                   ; release node A2
        MOVEM.L   (A6)+,D1-D2/A0-A1
        MOVE.W    (A6)+,D0                      ; the result code
VBTSEARCH.BSExit1:
        BSR.S     BTCleanUp                     ; remove the variables from the A6 stack
        MOVEM.L   (A6)+,D3-D7/A2-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTUpdate                                                                                  $00DD00
;
; Goes to the routine in the low-memory vector JBTUpdate. In this ROM it is VBTUPDATE.
;
; In:    as for VBTUPDATE
; Out:   as from VBTUPDATE
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:1301-1317
;---------------------------------------------------------------------------------------------------
BTUpdate:
        MOVE.L    JBTUpdate,-(SP)               ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VBTUPDATE                                                                                 $00DD06
;
; Marks a node as changed. A caller changes the data of a record in the cache, at the address that
; BTSearch or BTGetRecord gave, and then calls this routine.
;
; In:    D0.W  refnum of the B-tree file
;        D2.L  number of the node
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: chnotfound(3) if the node is not in the
;              cache, or a different error
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:1318-1338
;---------------------------------------------------------------------------------------------------
VBTUPDATE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A0-A1/A4,-(A6)
        JSR       LocBTCB(PC)                   ; A4 = BTCB
        MOVEQ     #kGBexist,D1                  ; only a node in the cache: a copy from the disk does not have the change
        JSR       GetNode(PC)
        BNE.S     VBTUPDATE.BUExit
        MOVEQ     #kRBdirty,D1
        JSR       RelNode(PC)
        BNE.S     VBTUPDATE.BUExit
        CLR.W     D0
VBTUPDATE.BUExit:
        MOVEM.L   (A6)+,D1/A0-A1/A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTCleanUp                                                                                 $00DD2C
;
; Removes the space that BTSetUp made on the A6 stack.
;
; In:    A4.L  BTCB
;        A6.L  the file system stack
; Out:   A6.L  higher by the size of the variables
; Uses:  A6
; Name:  Apple, BTSVCS.a:1362
; Apple: OS/HFS/BTSVCS.a:1351-1370
;---------------------------------------------------------------------------------------------------
BTCleanUp:
        MOVE.L    D0,-(SP)                      ; keep the result code of the caller
        BSR.S     CalBTVars                     ; D0 = the size
        ADDA.L    D0,A6
        CLR.L     btcVarPtr(A4)
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTSetUp                                                                                   $00DD3A
;
; Prepares the BTCB for a B-tree call. It makes space on the A6 stack for the variables: the path
; from the root to the leaf, and one index record.
;
; In:    D0.W  refnum of the B-tree file
;        A6.L  the file system stack
; Out:   A4.L  BTCB
;        A6.L  lower by the size of the variables
; Uses:  A4, A6
; Apple: OS/HFS/BTSVCS.a:1378-1404
;---------------------------------------------------------------------------------------------------
BTSetUp:
        MOVE.L    D0,-(SP)
        JSR       LocBTCB(PC)                   ; A4 = BTCB
        BSR.S     CalBTVars                     ; D0 = the size
        SUBA.L    D0,A6
        MOVE.L    A6,btcVarPtr(A4)
        BCLR      #btcNewIRec,(A4)              ; no work for the level above
        BCLR      #btcDelIRec,(A4)
        BCLR      #btcKeyUpd,(A4)
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CalBTVars                                                                                 $00DD58
;
; Gives the size of the variables for a B-tree call.
;
; In:    A4.L  BTCB
; Out:   D0.L  size in bytes
; Uses:  D0
; Name:  Apple, BTSVCS.a:1421
; Apple: OS/HFS/BTSVCS.a:1412-1425
;---------------------------------------------------------------------------------------------------
CalBTVars:
        JSR       GetMaxKey(PC)                 ; the key in an index record always has this length
        ADDI.W    #$34,D0                       ; $30 bytes for the path (8 levels, 6 bytes each) and 4 for the node number in the index record
        RTS
