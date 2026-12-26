; 0081AC-BTree.s
; File system: B*-trees (OS/HFS/BTSVCS.a, BTALLOC.a, BTMAINT1-2.a)
; $0081AC-$0091EE
;
; A B*-tree is a file with records in the order of their keys. Each HFS volume has 2 of them: the
; extents tree (007262-Extents.s) and the catalog (007B12-Catalog.s). These modules make the keys
; and the records. This module finds, adds and erases them, and does not use their data.
; MountVolOnce opens the 2 trees. For each tree, it gives BTOpen a routine that compares 2 keys.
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
; A record starts with the length byte of the key, then the key. The data start at the next even
; address. LocRec finds the key and the data.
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
; The part from $18 is a copy of record 0 of the header node. If btcDirty is 1, BTFlush writes it
; back. The marker is the last record that BTSearch or BTGetRecord used. BTGetRecord goes from there
; to the next or the previous record. It uses the links of the leaf nodes, not the index nodes.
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
; NAMES. A routine such as BTSearch only jumps through a vector in low memory, and a patch can
; change the vector. The code is in VBTSEARCH. The jump to VBTCLOSE is at the end of
; 007B12-Catalog.s.
;
; WHERE TO START. Read GetOffA, LocRec and SearchNode for the node, and then VTREESEARCH. Read
; InsertRec, RotateLt and SplitLt before VBTINSERT.
;
; FAULTS. VBTDELETE, VBTFLUSH, VBTINSERT, VBTOPEN, VBTSEARCH, VEXTBTFILE, UpdAltMDB, SplitLt,
; ChkNode, GetMaxKey and UpdIKey have faults.

;---------------------------------------------------------------------------------------------------
; VBTCLOSE                                                                                  $0081AC
;
; Closes a B-tree file. It flushes the file, tells the cache to remove its blocks and releases its
; BTCB, the control block of the B-tree code. It does not close the FCB.
;
; In:    D0.W  refnum of the file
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
        BNE.S     VBTCLOSE.exit                 ; error: the file stays open
        MOVE.W    D3,D0
        MOVEQ     #kFCtrash,D1                  ; flush again. VFLUSHCACHE can go to its exit before it makes the blocks empty
        MOVEA.L   btcCQPtr(A4),A1
        JSR       FlushCache(PC)
        BNE.S     VBTCLOSE.exit
        MOVEA.L   A4,A0
        _DisposPtr
        MOVEA.L   FCBSPtr,A4
        CLR.L     fcbBTCBPtr(A4,D3.W)           ; the FCB has no BTCB
        CLR.W     D0
VBTCLOSE.exit:
        MOVEM.L   (A6)+,D1-D4/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTDelete                                                                                  $0081E6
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
; VBTDELETE                                                                                 $0081EC
;
; Erases the record with a given key from a B-tree. The records are in the leaf nodes. Each node
; above has one index record for each node below it: the first key of that node and its number. Thus
; the change of a leaf can change the levels above it, and the routine goes up one level at a time.
; The flag btcKeyUpd shows that the first key of a node is different. The flag btcDelIRec shows that
; a node is empty and that its index record must go.
;
; In:    D0.W  refnum of the B-tree file
;        A0.L  key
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
        BNE.W     VBTDELETE.exit                ; no such key, or a disk error
        MOVE.W    D1,D5
        ; Step 2: erase record D5 of node A3. From here the code is the same for a leaf and for an
        ;         index node.
VBTDELETE.level:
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
        BNE.S     VBTDELETE.isEmpty
        SUBQ.L    #1,btcNRecs(A4)               ; the count is for records in leaf nodes only
        ; Step 3: if the node is empty, remove it from the chain of nodes on this level and free it.
VBTDELETE.isEmpty:
        TST.W     ndNRecs(A3)
        BGT.S     VBTDELETE.up                  ; it has more records
        MOVEA.L   A3,A0
        JSR       GetLtSib(PC)                  ; A1 = the node to the left
        BNE.W     VBTDELETE.exit
        TST.L     D1                            ; its number, 0 = none
        BEQ.S     VBTDELETE.right
        MOVE.L    (A3),(A1)                     ; its ndFLink does not point to node A3 after this
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A1,A0
        JSR       RelNode(PC)
VBTDELETE.right:
        MOVEA.L   A3,A0
        JSR       GetRtSib(PC)                  ; A1 = the node to the right
        BNE.W     VBTDELETE.exit
        TST.L     D1
        BEQ.S     VBTDELETE.ends
        MOVE.L    ndBlink(A3),ndBlink(A1)       ; the same for its ndBlink
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A1,A0
        JSR       RelNode(PC)
VBTDELETE.ends:
        CMPI.B    #ndLeafNode,ndType(A3)
        BNE.S     VBTDELETE.free
        TST.L     ndBlink(A3)
        BNE.S     VBTDELETE.lastLf
        MOVE.L    (A3),btcFNode(A4)             ; it was the first leaf: the next one is first
VBTDELETE.lastLf:
        TST.L     (A3)                          ; ndFLink
        BNE.S     VBTDELETE.free
        MOVE.L    ndBlink(A3),btcLNode(A4)      ; it was the last leaf
VBTDELETE.free:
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
VBTDELETE.up:
        SUBQ.W    #1,btcLevel(A4)
        BEQ.S     VBTDELETE.root                ; this was the root
        BTST      #btcKeyUpd,(A4)
        BNE.S     VBTDELETE.parent
        BTST      #btcDelIRec,(A4)
        BEQ.W     VBTDELETE.ok                  ; no work
VBTDELETE.parent:
        MOVE.W    btcLevel(A4),D0
        JSR       LocTPR(PC)
        MOVE.W    tprRIndx(A0),D5               ; D5 = the index record for node A3
        MOVE.L    (A0),D2                       ; D2 = the number of the node above
        MOVEQ     #0,D1
        JSR       GetNode(PC)
        BNE.W     VBTDELETE.exit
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
        ; A bug: this must be a long move. The high word of D3 is from the caller, and step 5 uses
        ;        all of D3. If that word is not 0, FREENODE does not find the node in the map, and
        ;        the node stays allocated. CMDELETECN has the ID of the folder in D3. Thus this
        ;        occurs if you erase the files of a folder that has an ID above $FFFF. Apple corrected
        ;        it in 1989 (BTSVCS.a:359).
        MOVE.W    D2,D3
        BCLR      #btcDelIRec,(A4)              ; must the index record go?
        BEQ.S     VBTDELETE.keyOnly
        BRA.W     VBTDELETE.level               ; yes: erase it with the same code
VBTDELETE.keyOnly:
        BTST      #btcKeyUpd,(A4)
        BNE.S     VBTDELETE.up                  ; the key change continues one level up
        BRA.S     VBTDELETE.ok
        ; Step 5: at the root. The tree can be empty, or it can have a level that is not necessary.
VBTDELETE.root:
        MOVE.L    A3,D0                         ; did step 3 free the root?
        BNE.S     VBTDELETE.shrink
        CLR.W     btcDepth(A4)                  ; yes: the tree is empty
        CLR.L     btcRoot(A4)
        BRA.S     VBTDELETE.ok
VBTDELETE.shrink:
        CMPI.W    #1,ndNRecs(A3)
        BGT.S     VBTDELETE.ok                  ; the root has more than one record
        TST.B     ndType(A3)                    ; ndIndxNode = 0
        BNE.S     VBTDELETE.ok                  ; the root is a leaf: one record is good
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
        MOVE.L    D3,D1                         ; D3 = the number of the node, the high word can be incorrect
        MOVE.W    btcRefNum(A4),D0
        JSR       FREENODE(PC)                  ; the code does not test the result
        MOVE.L    btcRoot(A4),D3
        MOVE.L    D3,D2
        MOVEQ     #0,D1
        JSR       GetNode(PC)
        BNE.S     VBTDELETE.exit
        MOVEA.L   A0,A3
        BRA.S     VBTDELETE.shrink              ; do this step again with the new root
VBTDELETE.ok:
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.W     D0
VBTDELETE.exit:
        MOVE.W    D0,-(A6)                      ; keep the result code
        ; A bug: after a disk error of TreeSearch at the root, A3 is the A1 of the caller, not a
        ;        node. RelBlock then clears bit 6 of the byte at A3-2. For the thread in CMDELETECN
        ;        ($007CBC), that byte is in the return address of this routine on the A6 stack.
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
; BTFlush                                                                                   $008398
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
; VBTFLUSH                                                                                  $00839E
;
; Flushes a B-tree file. If the header data in the BTCB changed, the routine first copies it into
; the header node, which is node 0. Then it flushes the blocks of the file. FlushCache can keep the
; blocks in memory, if CacheFlag is zero and the cache has sufficient clean buffers.
;
; In:    D0.W  refnum of the file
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
        ;        there is no data to write. The version of 1994 gives 0 (BTSVCS.a:459).
        BEQ.S     VBTFLUSH.exit                 ; off-line
        JSR       LocBTCB(PC)                   ; A4 = BTCB
        BCLR      #btcDirty,(A4)                ; test the flag and clear it
        BEQ.S     VBTFLUSH.blocks               ; the header did not change
        MOVEQ     #0,D1
        MOVEQ     #0,D2                         ; node 0 = the header node
        JSR       GetNode(PC)
        BNE.S     VBTFLUSH.exit                 ; error: the flag is clear, but the disk has the previous header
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
        BNE.S     VBTFLUSH.exit
VBTFLUSH.blocks:
        MOVE.W    D3,D0
        MOVEQ     #0,D1                         ; keep the blocks in the cache
        MOVEA.L   btcCQPtr(A4),A1
        JSR       FlushCache(PC)
VBTFLUSH.exit:
        MOVEM.L   (A6)+,D1-D4/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTGetRecord                                                                               $0083FC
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
; VBTGETRECORD                                                                              $008402
;
; Gets a record by its position. The position is relative to the last record that BTSearch or
; BTGetRecord used. The BTCB keeps this marker: btcNodeM is the node and btcIndexM is the index in
; it. The leaf nodes are a chain in the sequence of the keys. Thus the routine does not use the
; index nodes.
;
; In:    D0.W  refnum of the B-tree file
;        D1.W  how many records to move: 1 = the next record, 0 = the same record, -1 = the previous
;        record
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) if there is no marker or no
;        such record, or an error of GetNode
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
        BRA.S     VBTGETRECORD.exit
VBTGETRECORD.move:
        ADD.W     D5,D4                         ; this index can be in a different node
VBTGETRECORD.node:
        BSR.S     GRGetNode                     ; release node A3 and get node D3
        BNE.S     VBTGETRECORD.exit
VBTGETRECORD.test:
        TST.W     D4
        BLT.S     VBTGETRECORD.left             ; before the first record of this node
        MOVE.W    ndNRecs(A3),D1
        CMP.W     D1,D4
        BLT.S     VBTGETRECORD.found
        MOVE.L    (A3),D0                       ; after the last record: ndFLink, the next node
        BEQ.S     VBTGETRECORD.atEnd
        MOVE.L    D0,D3
        SUB.W     D1,D4                         ; the index in the next node
        BRA.S     VBTGETRECORD.node
VBTGETRECORD.atEnd:
        MOVE.W    D1,D4                         ; put the marker on the last record
        SUBQ.W    #1,D4
        BRA.S     VBTGETRECORD.none
VBTGETRECORD.left:
        MOVE.L    ndBlink(A3),D0                ; the previous node
        BEQ.S     VBTGETRECORD.atStart
        MOVE.L    D0,D3
        BSR.S     GRGetNode
        BNE.S     VBTGETRECORD.exit
        ADD.W     ndNRecs(A3),D4                ; the index in the previous node
        BRA.S     VBTGETRECORD.test
VBTGETRECORD.atStart:
        MOVEQ     #0,D4                         ; put the marker on the first record
VBTGETRECORD.none:
        MOVE.L    D3,btcNodeM(A4)
        MOVE.W    D4,btcIndexM(A4)
        MOVEQ     #btnotfound,D0
        BRA.S     VBTGETRECORD.exit
VBTGETRECORD.found:
        MOVE.W    D4,D1
        MOVEA.L   A3,A1
        JSR       LocRec(PC)                    ; A0, A1, D1 = key, data, length
        MOVE.L    D3,btcNodeM(A4)               ; the new marker
        MOVE.W    D4,btcIndexM(A4)
        CLR.W     D0
        ; The routine releases the node, but the pointers stay good until the cache uses the buffer
        ; again.
VBTGETRECORD.exit:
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
; GRGetNode                                                                                 $00848C
;
; Releases node A3 and gets node D3 in its position. A part of VBTGETRECORD.
;
; In:    A3.L  node to release, or 0
;        D3.L  number of the next node
;        A4.L  BTCB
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
; GRRelNode                                                                                 $0084A2
;
; Releases node A3. A part of VBTGETRECORD.
;
; In:    A3.L  node to release, or 0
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
; BTINSERT                                                                                  $0084B4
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
; VBTINSERT                                                                                 $0084BA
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
; Out:   D0.W  result code, also in the condition codes: btexists($21), btnoFit($23), or the code of
;        a different error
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
        ;         divides a node and the tree gets a new root.
        MOVEQ     #1,D3
        ADD.W     btcDepth(A4),D3
        CMP.L     btcFree(A4),D3
        BLE.S     VBTINSERT.start
VBTINSERT.extend:
        JSR       EXTBTFILE(PC)                 ; make the file longer
        BNE.W     VBTINSERT.exit                ; error, for example a full disk
        CMP.L     btcFree(A4),D3
        BGT.S     VBTINSERT.extend              ; not sufficient
VBTINSERT.start:
        MOVE.W    btcRefNum(A4),D0
        BSR.W     BTSetUp                       ; space for the path and for one index record
        MOVEM.L   D6-D7,-(A6)                   ; keep the length and the address of the data for step 4
        MOVEQ     #0,D4                         ; 0 = no node to release
        SUBA.L    A2,A2
        SUBA.L    A3,A3
        CLR.L     btcNodeM(A4)                  ; BTGetRecord cannot continue from its last record
        ; Step 2: make the record in the variables. Only the key is correct. The bytes after the
        ;         key, also those after the end of the variables, are random.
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
        JSR       TreeSearch(PC)                ; A1 = leaf, D2 = its number, D1 = index
        MOVEA.L   A1,A3
        BNE.S     VBTINSERT.notIn
        MOVEQ     #btexists,D0                  ; found: the key is in the tree
        BRA.W     VBTINSERT.clean
VBTINSERT.notIn:
        CMPI.W    #btnotfound,D0
        BNE.W     VBTINSERT.clean               ; disk error
        MOVE.L    D2,D3                         ; D3 = number of the leaf
        MOVE.W    D1,D5                         ; D5 = index for the new record
        TST.W     btcLevel(A4)
        BGT.S     VBTINSERT.insert
        ; The tree is empty. The first leaf is also the root.
        MOVE.W    btcRefNum(A4),D0
        JSR       AllocNode(PC)                 ; D1 = number of the new node
        BNE.W     VBTINSERT.clean
        MOVE.L    D1,D3
        JSR       InitNode(PC)
        BNE.W     VBTINSERT.clean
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
        ;         index node.
VBTINSERT.insert:
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVEA.L   A3,A1
        MOVE.W    D5,D1
        JSR       InsertRec(PC)                 ; possible only if the node has sufficient space
        BNE.S     VBTINSERT.full
        TST.W     D5                            ; is it the first record of the node?
        BNE.S     VBTINSERT.in
        BSET      #btcKeyUpd,(A4)               ; yes: the key in the level above is not correct
        BRA.S     VBTINSERT.in
        ; Node A3 is full. Try to move records to the node on the left.
VBTINSERT.full:
        MOVEA.L   A3,A0
        JSR       GetLtSib(PC)                  ; A1 = that node, D1 = its number
        BNE.W     VBTINSERT.clean
        TST.L     D1
        BEQ.S     VBTINSERT.split               ; there is none
        MOVE.L    D1,D2
        MOVEA.L   A1,A2
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVE.W    D5,D1
        JSR       RotateLt(PC)                  ; the result: A1 = the node with the new record, D1 = its index
        BNE.S     VBTINSERT.split               ; not sufficient space there
        BRA.S     VBTINSERT.both
VBTINSERT.split:
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVE.W    D5,D1
        JSR       SplitLt(PC)                   ; A2, D2 = the new node on the left. A1, D1 as above
        BEQ.S     VBTINSERT.newNode
        MOVEQ     #btnoFit,D0                   ; each error gives this code, also a disk error
        BRA.W     VBTINSERT.clean
VBTINSERT.newNode:
        BSET      #btcNewIRec,(A4)              ; the level above needs a record for the new node
VBTINSERT.both:
        BSET      #btcKeyUpd,(A4)               ; the first record of node A3 is different
        MOVE.W    D1,D5
        MOVEA.L   A2,A0
        JSR       MarkBlock(PC)                 ; node A2 changed
VBTINSERT.in:
        MOVEA.L   A3,A0
        JSR       MarkBlock(PC)                 ; node A3 changed
        ; In a leaf, replace the random data of step 2 with the data from the caller.
        CMPI.B    #ndLeafNode,ndType(A1)
        BNE.S     VBTINSERT.upYet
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
VBTINSERT.upYet:
        BTST      #btcKeyUpd,(A4)
        BNE.S     VBTINSERT.parent
        BTST      #btcNewIRec,(A4)
        BEQ.W     VBTINSERT.ok                  ; no work
VBTINSERT.parent:
        SUBQ.W    #1,btcLevel(A4)
        BEQ.W     VBTINSERT.root                ; that was the root
        MOVE.W    btcLevel(A4),D0
        JSR       LocTPR(PC)                    ; A0 = the entry for this level in the path
        MOVE.W    tprRIndx(A0),D5               ; D5 = the index record for node A3
        MOVE.L    (A0),D3                       ; D3 = number of the node above
        ; A bug: after an error of GetNode, the code at the end does not remove this long from the
        ;        A6 stack. Thus the routine gets incorrect registers and an incorrect return
        ;        address. Apple's source of 1994 has the same code.
        MOVE.L    D2,-(A6)                      ; keep the number of the left node
        MOVEQ     #0,D1
        MOVE.L    D3,D2
        JSR       GetNode(PC)
        BNE.W     VBTINSERT.clean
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
        BEQ.W     VBTINSERT.upYet               ; no new record on this level
        MOVEA.L   btcVarPtr(A4),A0              ; D7, D6 = the index record
        LEA       btVRecord(A0),A0
        MOVE.L    A0,D7
        JSR       GetMaxKey(PC)                 ; an index record has a key of full length
        ADDQ.W    #4,D0                         ; and a node number of 4 bytes
        MOVE.W    D0,D6
        BCLR      #btcNewIRec,(A4)
        ; D5 is the index record of the node that was full. The new node is on its left. Thus its
        ; record goes to position D5.
        BRA.W     VBTINSERT.insert
        ; Step 6: the root. If the routine divided it, make a new root with two index records.
        ; A bug: there is no test of the depth. The path has space for 8 levels only. If the tree has
        ;        9 levels, the last entry replaces the start of the new key.
VBTINSERT.root:
        BTST      #btcNewIRec,(A4)
        BEQ.S     VBTINSERT.ok                  ; the root is the same node
        MOVE.W    btcRefNum(A4),D0
        JSR       AllocNode(PC)
        BNE.S     VBTINSERT.clean
        MOVE.L    D1,D3                         ; D3 = number of the new root
        MOVE.L    D3,D1                         ; not necessary: D1 has this value
        JSR       InitNode(PC)
        BNE.S     VBTINSERT.clean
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
VBTINSERT.ok:
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.W     D0
VBTINSERT.clean:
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
VBTINSERT.exit:
        MOVEM.L   (A6)+,D1/D3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTOpen                                                                                    $008754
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
; VBTOPEN                                                                                   $00875A
;
; Prepares a B-tree file for use. The FCB of the file must be open. The routine makes a BTCB, the
; control block of the B-tree code, in the system heap. Then it reads the header node, tests the
; values in it and copies them into the BTCB. After an error it does not release the BTCB, and
; MountVolOnce does not do this. Thus the memory is lost at each such mount.
;
; In:    D0.W  refnum of the file
;        A0.L  routine that compares two keys
;        A1.L  cache for the nodes
; Out:   D0.W  result code, also in the condition codes: btbadHdr($25), or the code of a memory or
;        disk error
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
        BNE.W     VBTOPEN.exit                  ; no memory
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
        BNE.S     VBTOPEN.exit                  ; disk error
        MOVEA.L   A0,A2
        LEA       lenND(A2),A0                  ; A0 = the header record, after the node descriptor
        ; Test the header. The file size and all node numbers must agree with it.
        MOVE.W    bthNodeSize(A0),D0
        BEQ.S     VBTOPEN.badHdr
        MOVE.W    D0,D1
        ANDI.W    #$1FF,D1                      ; it must be a multiple of 512
        BNE.S     VBTOPEN.badHdr
        MOVE.L    fcbPLen(A3,D3.W),D2           ; the size of the file
        ; A bug: DIVU overflows if the file has 65536 nodes (32 MB) or more. D2 then keeps the size
        ;        of the file, and the number of nodes is the low word of that size. VEXTBTFILE makes
        ;        the same error, thus this number agrees with the header. But the free count can be
        ;        higher than this number. Then the header is bad, and the disk does not mount.
        DIVU.W    D0,D2                         ; D2 = the number of nodes
        SWAP      D2                            ; clear the remainder
        CLR.W     D2
        SWAP      D2
        CMP.L     bthNNodes(A0),D2
        BNE.S     VBTOPEN.badHdr
        CMP.L     bthFree(A0),D2                ; not more free nodes than nodes
        BCS.S     VBTOPEN.badHdr
        SUBQ.L    #1,D2                         ; D2 = the last node number
        ; A bug: the depth is a word, and this compares only its high byte. The path in the variables
        ; has 8 entries, but a depth of 9 to 2303 also passes the test.
        CMPI.B    #btMaxDepth,(A0)
        BHI.S     VBTOPEN.badHdr
        CMP.L     bthRoot(A0),D2
        BCS.S     VBTOPEN.badHdr
        CMP.L     bthFNode(A0),D2
        BCS.S     VBTOPEN.badHdr
        CMP.L     bthLNode(A0),D2
        BCC.S     VBTOPEN.good
VBTOPEN.badHdr:
        MOVEQ     #btbadHdr,D0
        BRA.S     VBTOPEN.release
VBTOPEN.good:
        MOVE.W    #$1D,D0                       ; lenMemBTH bytes
        LEA       lenND(A2),A0
        LEA       btcDepth(A4),A1               ; the copy goes from btcDepth to the end of the BTCB
VBTOPEN.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D0,VBTOPEN.copy
        CLR.W     D0
VBTOPEN.release:
        MOVE.W    D0,-(A6)                      ; keep the result code
        MOVEA.L   D5,A1
        MOVEQ     #0,D1                         ; no options
        MOVEA.L   A2,A0
        JSR       RelBlock(PC)
        BEQ.S     VBTOPEN.result
        MOVE.W    D0,(A6)                       ; an error of RelBlock replaces the result
VBTOPEN.result:
        MOVE.W    (A6)+,D0
VBTOPEN.exit:
        MOVEM.L   (A6)+,D1-D5/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTSearch                                                                                  $00880C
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
; VBTSEARCH                                                                                 $008812
;
; Finds the record with a given key in a B-tree. The caller can give the number of the node where
; the record was the last time. The routine looks in that node first. This is faster, because it
; does not go through the tree from the root.
;
; In:    D0.W  refnum of the B-tree file
;        A0.L  key
;        D2.L  node to look in first, or 0 (Apple: the hint)
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) or an error of GetNode
;        A0.L  key of the record, in the cache. Only if the key is found
;        A1.L  data of the record, in the cache. Only if the key is found
;        D1.W  length of the data. After btnotfound: the index where a record with this key must go
;        D2.L  node that has the record. After btnotfound: the leaf where a record with this key must go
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
        BEQ.S     VBTSEARCH.tree                ; no node number from the caller
        MOVEQ     #0,D1                         ; no options
        ; A bug: after an error, the branches at $00882A and $00884E go to .release without a result
        ;        code on the A6 stack. The code there pulls a word that is not a result. Thus A6 is
        ;        2 bytes too high, and the routine gets incorrect registers and an incorrect return
        ;        address. Apple's source of 1994 has the same code. The RelNode of this ROM does
        ;        not give an error here. Thus only a patch can cause the branch at $00884E.
        JSR       GetNode(PC)
        BNE.S     VBTSEARCH.release             ; disk error, or ChkNode does not accept the node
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
        BEQ.S     VBTSEARCH.found               ; D1 = index
VBTSEARCH.notHere:
        MOVEA.L   A2,A0
        MOVEQ     #0,D1
        JSR       RelNode(PC)
        BNE.S     VBTSEARCH.release
VBTSEARCH.tree:
        MOVEA.L   A3,A0
        JSR       TreeSearch(PC)                ; A1 = leaf, D2 = its number, D1 = index
        MOVEA.L   A1,A2
        BEQ.S     VBTSEARCH.found
        CMPI.W    #btnotfound,D0
        BNE.S     VBTSEARCH.exit                ; disk error: there is no node to release
        ; Set the marker for BTGetRecord, also if the key is not in the tree. Then D1 is the index
        ; for a new record with this key, and the record before it has the next smaller key.
        ; VXFSEARCH uses this.
VBTSEARCH.found:
        MOVE.W    D1,D5
        MOVE.W    D0,-(A6)                      ; keep the result code
        MOVE.L    D2,btcNodeM(A4)
        MOVE.W    D5,btcIndexM(A4)
        TST.W     (A6)                          ; did we find the key?
        BNE.S     VBTSEARCH.release             ; no
        MOVE.W    D5,D0                         ; not necessary: LocRec uses D1
        MOVEA.L   A2,A1
        JSR       LocRec(PC)                    ; A0, A1, D1 = key, data, length
VBTSEARCH.release:
        MOVEM.L   D1-D2/A0-A1,-(A6)             ; keep the results
        MOVEA.L   A2,A0
        MOVEQ     #0,D1
        JSR       RelNode(PC)                   ; release node A2
        MOVEM.L   (A6)+,D1-D2/A0-A1
        MOVE.W    (A6)+,D0                      ; the result code
VBTSEARCH.exit:
        BSR.S     BTCleanUp                     ; remove the variables from the A6 stack
        MOVEM.L   (A6)+,D3-D7/A2-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTUpdate                                                                                  $008896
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
; VBTUPDATE                                                                                 $00889C
;
; Marks a node as changed. A caller changes the data of a record in the cache, at the address that
; BTSearch or BTGetRecord gave, and then calls this routine.
;
; In:    D0.W  refnum of the B-tree file
;        D2.L  number of the node
; Out:   D0.W  result code, also in the condition codes: chnotfound(3) if the node is not in the
;        cache, or a different error
; Uses:  D0
; Apple: OS/HFS/BTSVCS.a:1318-1338
;---------------------------------------------------------------------------------------------------
VBTUPDATE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A0-A1/A4,-(A6)
        JSR       LocBTCB(PC)                   ; A4 = BTCB
        MOVEQ     #kGBexist,D1                  ; only a node in the cache: a copy from the disk does not have the change
        JSR       GetNode(PC)
        BNE.S     VBTUPDATE.exit
        MOVEQ     #kRBdirty,D1
        JSR       RelNode(PC)
        BNE.S     VBTUPDATE.exit
        CLR.W     D0
VBTUPDATE.exit:
        MOVEM.L   (A6)+,D1/A0-A1/A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BTCleanUp                                                                                 $0088C2
;
; Removes the space that BTSetUp made on the A6 stack.
;
; In:    A4.L  BTCB
;        A6.L  as it was after BTSetUp
; Out:   A6.L  as it was before BTSetUp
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
; BTSetUp                                                                                   $0088D0
;
; Prepares the BTCB for a B-tree call. It makes space on the A6 stack for the variables: the path
; from the root to the leaf, and one index record.
;
; In:    D0.W  refnum of the B-tree file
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
; CalBTVars                                                                                 $0088EE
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

;---------------------------------------------------------------------------------------------------
; AllocNode                                                                                 $0088F8
;
; Goes to the routine in the low-memory vector JAllocNode. In this ROM it is VALLOCNODE.
;
; In:    as for VALLOCNODE
; Out:   as from VALLOCNODE
; Uses:  D0, D1, A0, A1
; Name:  Apple, BTALLOC.a:128, and the map
; Map:   ALLOCNODE and BTALLOC
; Apple: OS/HFS/BTALLOC.a:116-130
;---------------------------------------------------------------------------------------------------
AllocNode:
BTALLOC:
        MOVE.L    JAllocNode,-(SP)              ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VALLOCNODE                                                                                $0088FE
;
; Finds a free node in a B-tree file and marks it as used. The B-tree has its own map: one bit for
; each node, 1 = used. The first part of the map is in the header node. If the file is large, more
; parts are in map nodes, which are a chain.
;
; In:    A4.L  BTCB
; Out:   D0.W  result code, also in the condition codes: btnospace($22) or an error of GetNode
;        D1.L  number of the node
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTALLOC.a:131-221
;---------------------------------------------------------------------------------------------------
VALLOCNODE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D4/A2-A3,-(A6)
        MOVEQ     #0,D4                         ; D4 = the node number of the first bit in this part
        SUBA.L    A2,A2                         ; start with the header node
VALLOCNODE.nextMap:
        BSR.W     GetMap                        ; A1 = the next part of the map, D1 = its size in bytes
        BEQ.S     VALLOCNODE.look
        CMPI.W    #btnotfound,D0
        BNE.S     VALLOCNODE.exit               ; disk error
        MOVEQ     #btnospace,D0                 ; no more parts
        BRA.S     VALLOCNODE.exit
        ; Look at 32 nodes at a time. The size of each part is a multiple of 4 bytes.
VALLOCNODE.look:
        MOVE.W    D1,D2
        LSR.W     #2,D2
        SUBQ.W    #1,D2
        MOVEA.L   A1,A0
VALLOCNODE.nextLong:
        MOVE.L    (A0)+,D0
        CMPI.L    #-1,D0                        ; is a bit 0?
        BNE.S     VALLOCNODE.free
        DBF       D2,VALLOCNODE.nextLong
        EXT.L     D1                            ; go to the next part:
        LSL.L     #3,D1                         ; 8 nodes for each byte
        ADD.L     D1,D4
        BRA.S     VALLOCNODE.nextMap
VALLOCNODE.free:
        MOVE.W    #$1F,D2                       ; bit 31 is the first node
VALLOCNODE.nextBit:
        BTST      D2,D0
        BEQ.S     VALLOCNODE.gotBit
        DBF       D2,VALLOCNODE.nextBit
VALLOCNODE.gotBit:
        BSET      D2,D0                         ; mark it as used
        MOVE.L    D0,D3                         ; D3 = the new long
        LEA       -4(A0),A0                     ; A0 is after that long
        MOVEA.L   A0,A3                         ; A3 = its address
        ; Node number = D4 + 8 * offset of the long + 31 - bit number.
        SUBA.L    A1,A0                         ; offset of the long in this part
        MOVE.L    A0,D1
        LSL.L     #3,D1
        ADDI.L    #$1F,D1
        EXT.L     D2
        SUB.L     D2,D1
        ADD.L     D4,D1
        MOVE.L    btcNNodes(A4),D0              ; the map can have more bits than the file has nodes
        CMP.L     D1,D0
        BGT.S     VALLOCNODE.use
        BSR.W     RelMap
        MOVEQ     #btnospace,D0                 ; the bit is after the last node: the file is full
        BRA.S     VALLOCNODE.exit
VALLOCNODE.use:
        MOVE.L    D3,(A3)
        MOVEA.L   A2,A0                         ; the map node changed
        JSR       MarkBlock(PC)
        SUBQ.L    #1,btcFree(A4)
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.W     D0
        BSR.W     RelMap                        ; D0 = the result
VALLOCNODE.exit:
        MOVEM.L   (A6)+,D2-D4/A2-A3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; EXTBTFILE                                                                                 $00898E
;
; Goes to the routine in the low-memory vector JExtBTFile. In this ROM it is VEXTBTFILE.
;
; In:    as for VEXTBTFILE
; Out:   as from VEXTBTFILE
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTALLOC.a:229-248
;---------------------------------------------------------------------------------------------------
EXTBTFILE:
        MOVE.L    JExtBTFile,-(SP)              ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VEXTBTFILE                                                                                $008994
;
; Makes a B-tree file larger by one clump, the unit of fcbClmpSize. If the disk has less space, a
; smaller part is sufficient. If the map of the B-tree has less bits than necessary, the first new
; node becomes a map node. At the end the routine writes the new size also into the alternate MDB,
; the copy near the end of the disk.
;
; In:    A4.L  BTCB
; Out:   D0.W  result code, also in the condition codes: dskFulErr or a different error
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTALLOC.a:249-375
;---------------------------------------------------------------------------------------------------
VEXTBTFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D6/A2,-(A6)
        ; Step 1: get more space for the file.
        MOVE.W    btcRefNum(A4),D1
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVEQ     #0,D3                         ; no options
        MOVE.L    fcbClmpSize(A1,D1.W),D4
        JSR       EXTENDFILE(PC)
        BEQ.S     VEXTBTFILE.count
        CMPI.W    #-$22,D0                      ; dskFulErr
        ; A bug: the file can have a part of the space here, but btcNNodes stays. The disk does not
        ;        mount again. A disk with many small free parts can cause it: the extents tree cannot
        ;        have more than 3 extents.
        BNE.W     VEXTBTFILE.exit               ; a different error
        TST.L     D6                            ; did it get a part of the space?
        BEQ.W     VEXTBTFILE.exit               ; no
        ; Step 2: D3 and D4 = the first new node, D5 and D6 = the last new node.
VEXTBTFILE.count:
        MOVE.L    btcNNodes(A4),D3
        MOVE.L    D3,D4
        MOVE.L    fcbPLen(A1,D1.W),D5
        ; A bug: DIVU overflows if the file has 65536 nodes (32 MB) or more. D5 then keeps the size
        ;        of the file, and btcNNodes becomes the low word of that size. The step from 65535
        ;        to 65538 nodes gives 1024.
        DIVU.W    btcNodeSize(A4),D5
        SWAP      D5                            ; clear the remainder
        CLR.W     D5
        SWAP      D5
        MOVE.L    D5,btcNNodes(A4)
        SUBQ.L    #1,D5
        MOVE.L    D5,D6
        ; Step 3: find the part of the map that has the bit of the last new node. After each part,
        ;         D3 and D5 are relative to the start of the next part.
        SUBA.L    A2,A2                         ; start with the header node
VEXTBTFILE.nextMap:
        BSR.W     GetMap                        ; A1 = the next part of the map, D1 = its size in bytes
        BNE.W     VEXTBTFILE.exit
        EXT.L     D1                            ; 8 nodes for each byte
        LSL.L     #3,D1
        SUB.L     D1,D3
        SUB.L     D1,D5
        BGE.S     VEXTBTFILE.more               ; the last node is after this part
        SUBQ.L    #1,D4                         ; the map is sufficient. All new nodes are free: D6 - D4 must include the first one
        BRA.S     VEXTBTFILE.free
VEXTBTFILE.more:
        TST.L     (A2)                          ; ndFLink: is there one more map node?
        BNE.S     VEXTBTFILE.nextMap
        ; Step 4: the map is too short. Node D4 becomes the new map node. It must have the mark
        ;         "used" in the map.
        ; A bug: the routine makes one map node only. If more than 3936 nodes are after the
        ;        previous end of the map, the last ones have no bit.
        MOVE.L    D4,(A2)                       ; ndFLink of the last map node
        TST.L     D3                            ; is its bit in this part?
        BGE.S     VEXTBTFILE.noBit              ; no, it is the first bit of the new part
        ADD.L     D1,D3                         ; D3 = bit number in this part
        DIVU.W    #8,D3                         ; byte offset, and the bit in that byte
        MOVE.W    D3,D0
        CLR.W     D3
        SWAP      D3
        MOVEQ     #7,D1                         ; the first node has the high bit
        SUB.L     D3,D1
        BSET      D1,0(A1,D0.W)
        MOVEQ     #-1,D3                        ; -1: the mark is complete
VEXTBTFILE.noBit:
        MOVEA.L   A2,A0
        JSR       MarkBlock(PC)
        BSR.W     RelMap                        ; release it
        BNE.S     VEXTBTFILE.exit
        MOVE.L    D4,D1
        JSR       InitNode(PC)                  ; A0 = a clean node in the cache
        BNE.S     VEXTBTFILE.exit
        MOVEA.L   A0,A2
        MOVE.B    #ndMapNode,ndType(A2)
        MOVE.W    #1,ndNRecs(A2)
        ; The map is one record. It fills the node, without the descriptor (14 bytes) and the two
        ; record offsets at the end (4 bytes).
        ; VALLOCNODE reads the map in longs. Thus the size must be a multiple of 4.
        MOVE.W    btcNodeSize(A4),D1
        MOVEQ     #-$12,D0
        ADD.W     D1,D0
        LSR.W     #2,D0
        LSL.W     #2,D0
        ADDI.W    #lenND,D0
        MOVE.W    D0,-4(A2,D1.W)                ; the second offset: the end of the record
        TST.L     D3                            ; is the map node the first bit of this new part?
        BLT.S     VEXTBTFILE.bitDone            ; no, step 4 set its bit in the previous part
        MOVE.B    #$80,lenND(A2)                ; yes: mark the first node of this part as used
VEXTBTFILE.bitDone:
        MOVEA.L   A2,A0
        JSR       MarkBlock(PC)
        ; Step 5: count the new free nodes. A new map node is not in this count.
VEXTBTFILE.free:
        SUB.L     D4,D6
        ADD.L     D6,btcFree(A4)
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.B     D0                            ; no effect: RelMap replaces D0
        BSR.W     RelMap                        ; D0 = the result
        ST        CacheFlag                     ; FlushCache must write all changed blocks the next time
        BSR.W     UpdAltMDB                     ; does not change D0
VEXTBTFILE.exit:
        MOVEM.L   (A6)+,D2-D6/A2
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FREENODE                                                                                  $008A7C
;
; Goes to the routine in the low-memory vector JFreeNode. In this ROM it is VFREENODE.
;
; In:    as for VFREENODE
; Out:   as from VFREENODE
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTALLOC.a:383-397
;---------------------------------------------------------------------------------------------------
FREENODE:
        MOVE.L    JFreeNode,-(SP)               ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VFREENODE                                                                                 $008A82
;
; Marks a node of a B-tree file as free: it clears the bit of the node in the map. The file keeps
; its size.
;
; In:    D1.L  number of the node
;        A4.L  BTCB
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) if the map has no bit for
;        this node, or an error of GetNode
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTALLOC.a:398-444
;---------------------------------------------------------------------------------------------------
VFREENODE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D3/A2,-(A6)
        MOVE.L    D1,D3                         ; D3 = node number
        SUBA.L    A2,A2                         ; start with the header node
VFREENODE.nextMap:
        BSR.S     GetMap                        ; A1 = the next part of the map, D1 = its size in bytes
        BNE.S     VFREENODE.exit
        EXT.L     D1                            ; 8 nodes for each byte
        LSL.L     #3,D1
        SUB.L     D1,D3                         ; D3 = the number relative to the next part
        BGE.S     VFREENODE.nextMap             ; not in this part
        ADD.L     D1,D3                         ; D3 = bit number in this part
        DIVU.W    #8,D3                         ; byte offset, and the bit in that byte
        MOVEQ     #0,D0
        MOVE.W    D3,D0                         ; D0 = byte offset
        CLR.W     D3
        SWAP      D3                            ; D3 = the bit
        MOVEQ     #7,D1                         ; the first node has the high bit
        SUB.L     D3,D1
        BCLR      D1,0(A1,D0.W)
        MOVEA.L   A2,A0                         ; the map node changed
        JSR       MarkBlock(PC)
        ADDQ.L    #1,btcFree(A4)
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.B     D0                            ; no effect: RelMap replaces D0
        BSR.S     RelMap
VFREENODE.exit:
        MOVEM.L   (A6)+,D2-D3/A2
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMap                                                                                    $008ACA
;
; Gets the next part of the map of a B-tree file, and releases the node of the part before it. The
; first part is record 2 of the header node. All other parts are record 0 of a map node.
;
; In:    A2.L  node of the last part, or 0 = get the first part
;        A4.L  BTCB
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) after the last part, or an
;        error of GetNode
;        A1.L  the part of the map
;        D1.W  its size in bytes
;        A2.L  its node, or 0 if there is no node
;        D2.L  number of this node
; Uses:  D0-D2, A0-A2
; Apple: OS/HFS/BTALLOC.a:457-523
;---------------------------------------------------------------------------------------------------
GetMap:
        MOVE.L    (SP)+,-(A6)
        MOVEQ     #0,D2                         ; node 0 = the header node
        MOVE.L    A2,D0
        BEQ.S     GetMap.get
        MOVE.L    (A2),D2                       ; ndFLink, the next map node
        BSR.S     RelMap                        ; also sets A2 to 0
        BNE.S     GetMap.exit
        TST.L     D2                            ; is there one?
        BNE.S     GetMap.get
        MOVEQ     #btnotfound,D0
        BRA.S     GetMap.exit
GetMap.get:
        MOVEQ     #0,D1                         ; no options
        JSR       GetNode(PC)
        BNE.S     GetMap.exit
        MOVEA.L   A0,A2
        MOVEQ     #0,D0                         ; record 0 of a map node
        CMPI.B    #ndHdrNode,ndType(A2)
        BNE.S     GetMap.record
        MOVEQ     #2,D0                         ; record 2 of the header node
GetMap.record:
        MOVEA.L   A2,A1
        JSR       GetRecA(PC)
        MOVE.L    A0,D1                         ; its start
        MOVE.W    ndNRecs(A2),D0                ; the map is the last record: after it is the free space
        JSR       GetRecA(PC)
        MOVEA.L   D1,A1
        SUBA.L    A1,A0
        MOVE.W    A0,D1                         ; the size
        CLR.W     D0
GetMap.exit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; RelMap                                                                                    $008B14
;
; Releases the node that GetMap gave. A change stays in the cache, because the caller uses MarkBlock
; for it.
;
; In:    A2.L  node, or 0
; Out:   D0.W  result code, also in the condition codes
;        A2.L  0
; Uses:  D0, A2
; Apple: OS/HFS/BTALLOC.a:531-559
;---------------------------------------------------------------------------------------------------
RelMap:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A0-A1,-(A6)
        MOVEQ     #0,D1                         ; no options
        MOVEA.L   A2,A0
        JSR       RelNode(PC)
        SUBA.L    A2,A2                         ; thus GetMap does not release it again
        MOVEM.L   (A6)+,D1/A0-A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; UpdAltMDB                                                                                 $008B2E
;
; Writes the new size and the first extents of a B-tree file into the alternate MDB. This is a copy
; of the MDB in the block before the last block of the disk. Apple added this for the Scavenger, a
; program that repairs disks (BTALLOC.a:31). The caller does not see an error.
;
; In:    A4.L  BTCB of the extents file or of the catalog
; Out:   none
; Uses:  none
; Name:  Apple, BTALLOC.a:586
; Apple: OS/HFS/BTALLOC.a:567-747. That version finds the disk size in a different way
;---------------------------------------------------------------------------------------------------
UpdAltMDB:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D0-D2/A0-A3/A5,-(A6)
        MOVE.W    btcRefNum(A4),D1
        MOVEA.L   FCBSPtr,A5
        LEA       0(A5,D1.W),A5                 ; A5 = FCB
        MOVEA.L   fcbVPtr(A5),A2                ; A2 = VCB
        MOVE.W    vcbDrvNum(A2),D2
        JSR       FindDrive(PC)                 ; A3 = drive queue element
        BNE.S     UpdAltMDB.exit                ; no such drive
        ; Find the size of the disk in blocks. The element of a floppy drive does not contain it.
        ; The routine assumes that drives 1 and 2 are floppy drives. It knows only disks of 400K and
        ; 800K. For a disk of 720K or 1440K in a SuperDrive the size is incorrect. The ROMs of the SE
        ; FDHD and the Classic have the same code, although their drivers use these disks. The patch
        ; of Apple gets the size from the .Sony driver with a _Status call (PatchSEROM.a:4043-4225).
        MOVEQ     #0,D2
        MOVE.W    dQDrvSz(A3),D2
        CMPI.W    #2,dQDrive(A3)
        BGT.S     UpdAltMDB.notSony
        MOVE.W    #$320,D2                      ; 400K: 800 blocks
        TST.B     twoSideFmt-dqel(A3)           ; the disk has two sides? The .Sony driver keeps this byte in the element
        BEQ.S     UpdAltMDB.notSony
        ASL.L     #1,D2                         ; 800K: 1600 blocks
UpdAltMDB.notSony:
        TST.W     qType(A3)                     ; does the element have a size of 32 bits?
        BEQ.S     UpdAltMDB.haveSize
        MOVE.L    dQDrvSz(A3),D2                ; yes: the low word is first
        SWAP      D2
        ; A bug: SUBQ.W changes only the low word of the size. If the disk has 65536 * n or
        ;        65536 * n + 1 blocks, the block number is 65536 too high, after the end of the
        ;        disk. Then the read gives an error or finds no MDB, and the copy does not
        ;        change. The source of 1994 has SUBQ.L (BTALLOC.a:702), but the patch for the SE has
        ;        the same error (PatchSEROM.a:4216). This is possible only on a
        ;        hard disk. The driver of the HD20 sends the number to the disk without a test. But
        ;        an HD20 has only 38965 blocks, thus it does not get this bug. The SCSI protocol
        ;        of Apple's drives (062-2075) gives an error for a read after the end of the drive.
        ;        The status is CHECK CONDITION and the sense key is ILLEGAL REQUEST. A drive
        ;        has this block only if there are 65535 or more blocks after the end of the volume.
        ;        The SCSI driver of Apple HD SC Setup 1.5 (1987) does not compare the block with the
        ;        size of the volume. It gives ioErr if the same block has an error 5 times.
UpdAltMDB.haveSize:
        SUBQ.W    #2,D2                         ; the block before the last
        ; Read the copy. The buffer is in the cache of the B-trees.
        MOVE.W    vcbVRefNum(A2),D0             ; a block of the volume, not of a file
        MOVEQ     #kGBRead,D1                   ; always read it from the disk
        MOVEA.L   btcCQPtr(A4),A1
        JSR       GetBlock(PC)
        BNE.S     UpdAltMDB.exit
        MOVEQ     #kRBtrash,D1                  ; if this is not an MDB, do not keep the block
        CMPI.W    #'BD',(A0)                    ; drSigWord of an HFS volume
        BNE.S     UpdAltMDB.release
        LEA       drCTFlSize(A0),A3
        MOVEQ     #fsCTCNID,D0
        CMP.L     (A5),D0                       ; fcbFlNm: is it the catalog?
        BEQ.S     UpdAltMDB.copy
        MOVEQ     #fsXTCNID,D0
        CMP.L     (A5),D0
        BNE.S     UpdAltMDB.release             ; it is also not the extents file
        LEA       drXTFlSize(A0),A3
UpdAltMDB.copy:
        MOVE.L    fcbPLen(A5),(A3)+             ; the size. The extents are after it
        MOVEQ     #2,D0                         ; 3 extents of 4 bytes
        LEA       fcbExtRec(A5),A1
UpdAltMDB.nextExt:
        MOVE.L    (A1)+,(A3)+
        DBF       D0,UpdAltMDB.nextExt
        MOVE.L    Time,drLsMod(A0)
        MOVEQ     #kRBwrite,D1                  ; write the block immediately
UpdAltMDB.release:
        JSR       RelBlock(PC)
UpdAltMDB.exit:
        MOVEM.L   (A6)+,D0-D2/A0-A3/A5          ; D0 is again the value from the caller
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; RotateLt                                                                                  $008BC8
;
; Adds a record to a full B-tree node when the node at its left has free space. The routine moves
; records from the start of the right node to the end of the left node. The new record goes to its
; correct position in one of the 2 nodes. The routine first calculates the result, and changes the
; nodes only if they can hold all the data. It tries to get 2 nodes of almost the same size.
;
; For this, the routine gives each record a common index. The records of the left node come first,
; then the records of the right node, with the new record in its position between them.
; In:    A0.L  the new record
;        D0.W  its size in bytes
;        A2.L  the buffer of the left node
;        A3.L  the buffer of the right node
;        D1.W  the index in the right node where the new record must go
;        A4.L  the B-tree control block (BTCB)
; Out:   D0.W  0 = no error, -1 = the record does not fit, and the nodes did not change. The flags
;        agree with D0.W
;        A1.L  the buffer of the node that has the new record
;        D1.W  the index of the new record in that node
; Uses:  D0, D1, A0, A1
; Name:  Apple, BTMAINT1.a:104, and the map
; Map:   ROTATELT and BTMAINT1
; Apple: OS/HFS/BTMAINT1.a:104-255
;---------------------------------------------------------------------------------------------------
RotateLt:
BTMAINT1:
        ; Step 1: D6 = 50 % of all the data in bytes. This is the data of the left node, the right
        ;         node, and the new record with its 2-byte offset.
        MOVEM.L   D2-D7/A2-A5,-(SP)
        MOVEA.L   A0,A5                         ; A5 = the new record
        MOVE.W    D0,D5                         ; D5 = its size
        MOVEA.L   A2,A1
        JSR       GetNodeSiz(PC)
        MOVE.W    D0,D2                         ; D2 = data in the left node, in bytes
        MOVEA.L   A3,A1
        JSR       GetNodeSiz(PC)
        ADD.W     D2,D0
        ADD.W     D5,D0
        ADDQ.W    #2,D0                         ; 2 = the offset word of the new record
        LSR.W     #1,D0
        MOVE.W    D0,D6                         ; D6 = the necessary size of the left node
        ; Step 2: calculate the result of each move, but move no record. D3 is the common index of
        ;         the record that moves to the left node. D2 is the size of the left node after the
        ;         move. The 2 words of D7 keep the last 2 results. The low word is for this record,
        ;         the high word is for the record before it. A word is the index if the 2 nodes fit,
        ;         and -1 if they do not fit.
        MOVE.W    ndNRecs(A2),D3                ; the first record to move: index 0 of the right node
        MOVE.W    D1,D4
        ADD.W     D3,D4                         ; D4 = common index of the new record
        MOVEQ     #-1,D7                        ; nothing fits yet
RotateLt.tryNext:
        CMP.W     D3,D4                         ; is this the position of the new record?
        BNE.S     RotateLt.oldRecord
        ADD.W     D5,D2                         ; yes: the new record goes to the left node
        BRA.S     RotateLt.addOffset
RotateLt.oldRecord:
        MOVE.W    D3,D0                         ; change the common index to an index in the right node
        SUB.W     ndNRecs(A2),D0
        CMP.W     D4,D3
        BLE.S     RotateLt.getSize              ; before the new record
        SUBQ.W    #1,D0                         ; after it: the new record used one index
RotateLt.getSize:
        JSR       GetRecA(PC)                   ; A1 is the right node
        ADD.W     D0,D2
RotateLt.addOffset:
        ADDQ.W    #2,D2                         ; each record has an offset word
        MOVE.W    btcNodeSize(A4),D1
        SUBI.W    #lenND+2,D1                   ; D1 = most data that a node can hold
        CMP.W     D1,D2
        BLE.S     RotateLt.leftFits             ; the left node can hold it
        SWAP      D7                            ; the left node is too full: use the position before, if it was good
        TST.W     D7
        BGE.S     RotateLt.rotate               ; it was good: do the move
        MOVEQ     #-1,D0                        ; no position is good
        BRA.W     RotateLt.exit
RotateLt.leftFits:
        MOVE.W    D6,D0
        LSL.W     #1,D0                         ; 2 * D6 = all the data
        SUB.W     D2,D0                         ; D0 = data that stays in the right node
        CMP.W     D1,D0
        BGT.S     RotateLt.checkSplit           ; the right node is too full
        MOVE.W    D3,D7                         ; the 2 nodes fit: keep this position
RotateLt.checkSplit:
        CMP.W     D6,D2                         ; is the left node 50 % or more?
        BLT.S     RotateLt.nextRecord           ; no: move one more record
        BEQ.S     RotateLt.usePosition          ; 50 %: this position is the best
        SWAP      D7                            ; more than 50 %: the position before comes first
RotateLt.usePosition:
        TST.W     D7
        BGE.S     RotateLt.rotate               ; good: do the move
        SWAP      D7                            ; not good: look at the other position
        TST.W     D7
        BGE.S     RotateLt.rotate               ; good: do the move
RotateLt.nextRecord:
        SWAP      D7                            ; this position becomes the position before
        MOVE.W    #-1,D7                        ; the next record: nothing fits yet
        ADDQ.W    #1,D3
        MOVE.W    ndNRecs(A2),D1
        ADD.W     ndNRecs(A3),D1                ; D1 = the last common index
        CMP.W     D1,D3
        BLE.S     RotateLt.tryNext
        MOVEQ     #-1,D0                        ; no more records: the new record does not fit
        BRA.S     RotateLt.exit
        ; Step 3: do the move. The low word of D7 is the common index of the last record that goes
        ;         to the left node.
RotateLt.rotate:
        MOVE.W    ndNRecs(A2),D3
RotateLt.moveNext:
        CMP.W     D3,D4                         ; is this the position of the new record?
        BNE.S     RotateLt.moveOld
        MOVEA.L   A2,A1
        MOVEA.L   A5,A0
        MOVE.W    D5,D0
        MOVE.W    ndNRecs(A1),D1                ; add it at the end of the left node
        JSR       InsertRec(PC)
        BNE.S     RotateLt.badRotate            ; a fault: step 2 found that it fits
        MOVEA.L   A1,A5                         ; keep the node and the index for the caller
        MOVE.W    D1,D5
        BRA.S     RotateLt.moved
RotateLt.moveOld:
        MOVEA.L   A2,A0
        MOVEA.L   A3,A1
        BSR.W     RotRecLt                      ; the first record of the right node goes to the end of the left node
        BNE.S     RotateLt.badRotate
RotateLt.moved:
        CMP.W     D7,D3                         ; was it the last one?
        BEQ.S     RotateLt.checkRight
        ADDQ.W    #1,D3
        BRA.S     RotateLt.moveNext
        ; Step 4: the new record goes to the right node if its position is after the last record
        ;         that moved.
RotateLt.checkRight:
        CMP.W     D7,D4
        BLE.S     RotateLt.okLeft               ; the new record is in the left node
        MOVEA.L   A3,A1
        MOVEA.L   A5,A0
        MOVE.W    D5,D0
        MOVE.W    D4,D1
        SUB.W     D7,D1
        SUBQ.W    #1,D1                         ; D1 = index in the right node, without the records that went left
        JSR       InsertRec(PC)                 ; InsertRec gives back A1 and D1 for the caller
        BNE.S     RotateLt.badRotate
        CLR.W     D0
        BRA.S     RotateLt.exit
        ; The nodes are incomplete, thus the system must stop. After _SysError there is no RTS: the
        ; code continues with the result "no error".
RotateLt.badRotate:
        MOVEQ     #dsBadRotate,D0
        _SysError
RotateLt.okLeft:
        CLR.W     D0
        MOVEA.L   A5,A1                         ; the node and the index from step 3
        MOVE.W    D5,D1
RotateLt.exit:
        MOVEM.L   (SP)+,D2-D7/A2-A5
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SplitLt                                                                                   $008CB8
;
; Adds a record to a full B-tree node when the node at its left is also full or does not exist. It
; makes a new empty node and links it between them. Then it calls RotateLt, which divides the
; records between the new node and the full node. The new node is always at the left of the full
; node.
; In:    A0.L  the new record
;        D0.W  its size in bytes
;        A2.L  the buffer of the left node, 0 = the full node is the first of its level. The routine
;        releases this buffer
;        A3.L  the buffer of the full node, which stays the right node
;        D1.W  the index in the full node where the new record must go
;        A4.L  the BTCB. btcLevel is the level of the full node, and the path table has the number
;        of the full node
; Out:   D0.W  0 = no error, -1 = the record does not fit, other = an error from a called routine.
;        The flags agree with D0.W
;        A1.L  the buffer of the node that has the new record
;        D1.W  the index of the new record in that node
;        A2.L  the buffer of the new node
;        D2.L  the number of the new node
; Uses:  D0-D2, A0-A2
; Apple: OS/HFS/BTMAINT1.a:289-366
;---------------------------------------------------------------------------------------------------
SplitLt:
        ; The routines that can wait for the disk keep their return address and registers on the
        ; stack at A6.
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D3-D7/A3,-(A6)
        MOVE.L    A0,D7
        MOVE.W    D0,D6
        MOVE.W    D1,D5
        MOVE.W    btcLevel(A4),D0
        JSR       LocTPR(PC)
        MOVE.L    (A0),D4                       ; D4 = number of the full node, from the path table
        MOVE.W    btcRefNum(A4),D0
        JSR       AllocNode(PC)
        BNE.S     SplitLt.exit
        MOVE.L    D1,D3                         ; D3 = number of the new node
        MOVE.L    A2,D0                         ; is there a left node?
        BEQ.S     SplitLt.initNew
        ; The left node points forward to the new node. Its buffer is dirty and goes back to the
        ; cache.
        ; A bug: if InitNode gives an error after this, the left node points to an empty node.
        MOVE.L    D3,(A2)                       ; ndFlink
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A2,A0
        JSR       RelNode(PC)
        BNE.S     SplitLt.exit
SplitLt.initNew:
        MOVE.L    D3,D1
        JSR       InitNode(PC)                  ; get a buffer with an empty node
        BNE.S     SplitLt.exit
        ; The new node gets the type of the full node. It comes between the left node and the full
        ; node in the chain of links.
        MOVEA.L   A0,A2                         ; A2 = the new node, the left node from here on
        MOVE.B    ndType(A3),ndType(A2)
        MOVE.L    ndBlink(A3),ndBlink(A2)
        MOVE.L    D4,(A2)                       ; forward link = the full node
        MOVE.L    D3,ndBlink(A3)
        MOVEQ     #1,D0                         ; height = depth - level + 1, thus a leaf has the height 1
        ADD.W     btcDepth(A4),D0
        SUB.W     btcLevel(A4),D0
        MOVE.B    D0,ndNHeight(A2)
        CMPI.B    #ndLeafNode,ndType(A2)
        BNE.S     SplitLt.addRecord             ; not a leaf
        TST.L     ndBlink(A2)
        BNE.S     SplitLt.addRecord             ; there is a leaf before it
        MOVE.L    D3,btcFNode(A4)               ; the new node is the first leaf of the tree
SplitLt.addRecord:
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVE.W    D5,D1
        JSR       RotateLt(PC)
        BEQ.S     SplitLt.ok
        BRA.S     SplitLt.exit                  ; D0 = -1, but the new node stays in the tree
SplitLt.ok:
        CLR.W     D0
        MOVE.L    D3,D2                         ; number of the new node
SplitLt.exit:
        MOVEM.L   (A6)+,D3-D7/A3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TreeSearch                                                                                $008D42
;
; Finds a key in a B-tree. This is only the jump through the vector JTreeSearch, and a patch can
; replace the routine there. VTREESEARCH is the routine in the ROM, and it has the inputs and the
; outputs.
; In:    JTreeSearch  address of the routine
; Out:   as VTREESEARCH
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/BTMAINT1.a:395-397
;---------------------------------------------------------------------------------------------------
TreeSearch:
        MOVE.L    JTreeSearch,-(SP)             ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VTREESEARCH                                                                               $008D48
;
; Finds a key in a B-tree. It goes from the root down to a leaf, one node for each level. It writes
; the path into the path table of the B-tree variables. An entry has the number of the node and the
; index of the record that the search followed. VBTINSERT and VBTDELETE use this path to go up.
; In:    A0.L  the key
;        A4.L  the BTCB. btcVarPtr points to the B-tree variables, with the path table at the start
; Out:   D0.W  0 = found, btnotfound = not found, other = an error from GetNode. The flags agree
;        with D0.W
;        A1.L  the buffer of the leaf, which the caller must release. 0 = the tree is empty. After an
;        error other than btnotfound, A1 is not a buffer. It has the value from before the call, or
;        it is the node of the level above, which the routine released. VBTSEARCH does not release
;        it then. VBTINSERT and VBTDELETE do
;        D1.W  the index of the record, or the index where a record with this key must go
;        D2.L  the number of the leaf
;        btcLevel(A4)  the level of the leaf, 0 = the tree is empty
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/BTMAINT1.a:398-479
;---------------------------------------------------------------------------------------------------
VTREESEARCH:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D3-D7/A2-A3,-(A6)
        MOVE.L    A0,D7                         ; D7 = the key
        TST.W     btcDepth(A4)
        BGT.S     VTREESEARCH.start             ; the tree has a root
        ; An empty tree: no node, index 0.
        MOVEQ     #btnotfound,D0
        SUBA.L    A1,A1
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        CLR.W     btcLevel(A4)
        BRA.S     VTREESEARCH.exit
VTREESEARCH.start:
        MOVEQ     #1,D6                         ; the root is level 1
        MOVE.L    btcRoot(A4),D3                ; D3 = the number of the node
        ; One level: get the node and find the key in it.
VTREESEARCH.level:
        MOVEQ     #0,D1                         ; no flags
        MOVE.L    D3,D2
        JSR       GetNode(PC)
        BNE.S     VTREESEARCH.exit
        MOVEA.L   A0,A1                         ; A1 = the node
        MOVEA.L   D7,A0
        JSR       SearchNode(PC)
        MOVE.W    D0,D5                         ; D5 = found or not
        MOVE.W    D1,D4                         ; D4 = the index
        ; Write the path table. An index record has the smallest key of the node below it. If the
        ; key is not in this node, the correct branch is thus the record before the position for a
        ; new record.
        MOVE.W    D6,D0                         ; the entry for this level
        JSR       LocTPR(PC)
        MOVEA.L   A0,A3
        MOVE.L    D3,(A3)                       ; tprNodeN = this node
        MOVE.W    D4,D2
        TST.W     D5
        BEQ.S     VTREESEARCH.setIndex          ; found: this record is the branch
        SUBQ.W    #1,D2
        BGE.S     VTREESEARCH.setIndex
        MOVE.W    D4,D2                         ; smaller than all keys: follow record 0
VTREESEARCH.setIndex:
        MOVE.W    D2,tprRIndx(A3)
        CMP.W     btcDepth(A4),D6               ; is this level the leaf?
        BEQ.S     VTREESEARCH.leaf
        ; Not a leaf. The data of an index record is the number of the node on the next level.
        MOVE.W    D2,D1
        MOVE.L    A1,-(SP)
        JSR       LocRec(PC)                    ; A1 = the data of the record
        MOVE.L    (A1),D3                       ; D3 = the next node
        MOVEA.L   (SP)+,A1
        MOVEQ     #0,D1                         ; no flags
        MOVEA.L   A1,A0
        JSR       RelNode(PC)                   ; no check for an error
        ADDQ.W    #1,D6
        BRA.S     VTREESEARCH.level
        ; The leaf: here the caller gets the position for a new record, not the index in the path
        ;           table.
VTREESEARCH.leaf:
        MOVE.W    D6,btcLevel(A4)
        MOVE.W    D4,D1
        MOVE.W    D5,D0
        MOVE.L    D3,D2
VTREESEARCH.exit:
        MOVEM.L   (A6)+,D3-D7/A2-A3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; RotRecLt                                                                                  $008DCC
;
; Moves the first record of a node to the end of the node at its left.
; In:    A0.L  the buffer of the left node
;        A1.L  the buffer of the right node
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, -1 = the record does not fit in the left node. The flags agree with
;        D0.W
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTMAINT1.a:507-535
;---------------------------------------------------------------------------------------------------
RotRecLt:
        MOVEM.L   A2-A3,-(SP)
        MOVEA.L   A0,A2
        MOVEA.L   A1,A3
        MOVEQ     #0,D0
        JSR       GetRecA(PC)                   ; D0 = size of record 0
        LEA       lenND(A1),A0                  ; record 0 is always directly after the node descriptor
        MOVEA.L   A2,A1
        MOVE.W    ndNRecs(A1),D1                ; index = after the last record
        JSR       InsertRec(PC)
        MOVEA.L   A3,A1                         ; a MOVEA keeps the flags of InsertRec
        BEQ.S     RotRecLt.delete
        MOVEQ     #-1,D0
        BRA.S     RotRecLt.exit
RotRecLt.delete:
        CLR.W     D1                            ; index 0
        JSR       DeleteRec(PC)
        CLR.W     D0
RotRecLt.exit:
        TST.W     D0
        MOVEM.L   (SP)+,A2-A3                   ; a MOVEM does not change the flags
        RTS

;---------------------------------------------------------------------------------------------------
; BuildIRec                                                                                 $008E00
;
; Makes an index record for a node in the record buffer of the B-tree variables. The record has the
; first key of the node and then the number of the node. VBTINSERT puts this record into the parent
; node.
; In:    A1.L  the buffer of the node
;        D0.L  the number of the node
;        A4.L  the BTCB
; Out:   A1.L  the new index record
; Uses:  D0, A0, A1
; Name:  Apple, BTMAINT2.a:136, and the map
; Map:   BUILDIREC and BTMAINT2
; Apple: OS/HFS/BTMAINT2.a:136-150
;---------------------------------------------------------------------------------------------------
BuildIRec:
BTMAINT2:
        MOVE.L    D2,-(SP)
        MOVE.L    D0,D2                         ; D2 = the number of the node
        CLR.W     D0
        BSR.W     GetRecA                       ; A0 = record 0, which starts with its key
        MOVEA.L   btcVarPtr(A4),A1
        LEA       btVRecord(A1),A1
        JSR       UpdIKey(PC)                   ; copy the key and fill it with zeros to the full length
        BSR.W     GetMaxKey                     ; D0 = length of the key area
        MOVE.L    D2,0(A1,D0.W)                 ; the number of the node comes after the key
        MOVE.L    (SP)+,D2
        RTS

;---------------------------------------------------------------------------------------------------
; ChkNode                                                                                   $008E22
;
; Examines each node that VGETNODE gets. It finds most types of damage before the damage can
; cause a bad memory access.
; In:    A1.L  the buffer of the node
;        A4.L  the BTCB
; Out:   D0.W  0 = good, btbadNode = bad. The flags agree with D0.W
; Uses:  D0
; Apple: OS/HFS/BTMAINT2.a:172-251
;---------------------------------------------------------------------------------------------------
ChkNode:
        ; Test 1: the 2 links must be smaller than the number of nodes in the file. 0 is "no link"
        ;         and is good for a limit above 0. DIVU gives a quotient of 16 bits. If the file has 65536
        ;         nodes or more, the division overflows and D0 keeps the size of the file. The limit
        ;         is then the low word of that size, and is incorrect.
        MOVEM.L   D1-D2/A0-A2,-(SP)
        MOVE.W    btcRefNum(A4),D1              ; the file control block of the B-tree file
        MOVEA.L   FCBSPtr,A2
        MOVE.L    fcbPLen(A2,D1.W),D0
        DIVU.W    btcNodeSize(A4),D0
        MOVEQ     #0,D1
        MOVE.W    D0,D1                         ; D1 = number of nodes
        CMP.L     (A1),D1                       ; ndFlink
        BLS.S     ChkNode.bad
        CMP.L     ndBlink(A1),D1
        BLS.S     ChkNode.bad
        ; Test 2: the type must be -1 (leaf), 0 (index), 1 (header) or 2 (map). The addition of 1
        ;         makes one unsigned compare sufficient.
        MOVE.B    ndType(A1),D0
        ADDQ.B    #1,D0
        CMPI.B    #3,D0                         ; the highest type (ndMapNode) + 1
        BHI.S     ChkNode.bad
        ; Test 3: a node cannot be higher than the tree.
        MOVE.B    ndNHeight(A1),D0
        CMP.B     btcDepth+1(A4),D0             ; the low byte of the depth
        BHI.S     ChkNode.bad
        ; Test 4: the number of records. The smallest record has 4 bytes, and its offset has 2.
        MOVEQ     #0,D1
        MOVE.W    btcNodeSize(A4),D1
        MOVEQ     #-lenND,D0
        ADD.L     D1,D0
        DIVU.W    #6,D0
        CMP.W     ndNRecs(A1),D0
        BCS.S     ChkNode.bad
        ; Test 5: the table of offsets at the end of the node. The loop starts at the lowest word of
        ;         the table, the offset of the free space. It goes up to the offset of record 0.
        ;         Each offset must be even, not less than 14, and smaller than the offset before it.
        MOVE.W    ndNRecs(A1),D1
        MOVE.W    D1,D0
        BSR.W     GetOffset                     ; A0 = the offset word of the free space
        MOVEQ     #2,D2                         ; first limit: the free space can start at this word, not after it
        ADD.L     A0,D2
        SUB.L     A1,D2
ChkNode.offset:
        MOVE.W    (A0)+,D0
        BTST      #0,D0
        BNE.S     ChkNode.bad                   ; an odd offset
        CMPI.W    #lenND,D0
        BCS.S     ChkNode.bad                   ; it points into the node descriptor
        CMP.W     D2,D0
        BCC.S     ChkNode.bad                   ; not smaller than the one before
        MOVE.W    D0,D2
        DBF       D1,ChkNode.offset
        BRA.S     ChkNode.good
ChkNode.bad:
        MOVEQ     #btbadNode,D0
        BRA.S     ChkNode.exit
ChkNode.good:
        CLR.W     D0
ChkNode.exit:
        MOVEM.L   (SP)+,D1-D2/A0-A2
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; ClrNode                                                                                   $008EA6
;
; Fills the buffer of a node with zeros.
; In:    A0.L  the buffer
;        A4.L  the BTCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:271-284
;---------------------------------------------------------------------------------------------------
ClrNode:
        MOVEM.L   D0-D1/A0,-(SP)
        MOVEQ     #3,D1                         ; round up to full long words
        ADD.W     btcNodeSize(A4),D1
        LSR.W     #2,D1
        SUBQ.W    #1,D1
        MOVEQ     #0,D0
ClrNode.clear:
        MOVE.L    D0,(A0)+
        DBF       D1,ClrNode.clear
        MOVEM.L   (SP)+,D0-D1/A0
        RTS

;---------------------------------------------------------------------------------------------------
; DeleteRec                                                                                 $008EC2
;
; Removes a record from a node. It moves the records after it down to close the hole, and corrects
; the table of offsets. It does not clear the bytes that become free.
; In:    A1.L  the buffer of the node
;        D1.W  the index of the record
;        A4.L  the BTCB
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTMAINT2.a:305-349
;---------------------------------------------------------------------------------------------------
DeleteRec:
        MOVEM.L   D2-D6/A2-A5,-(SP)
        MOVE.W    D1,D5                         ; D5 = the index
        MOVE.W    D1,D0
        JSR       GetOffset(PC)
        MOVE.L    A0,D6                         ; D6 = address of the offset word of the record
        MOVE.W    D0,D4                         ; D4 = its offset
        LEA       -2(A0),A3                     ; the table goes down in memory: the next record is 2 bytes lower
        MOVE.W    (A3),D3                       ; D3 = offset of the next record
        MOVE.W    ndNRecs(A1),D0
        JSR       GetOffset(PC)
        MOVEA.L   A0,A2                         ; not used after this
        MOVE.W    D0,D2                         ; D2 = offset of the free space
        ; Move all the data from the next record to the free space down to the start of the removed
        ; record.
        MOVEA.L   A1,A5                         ; A5 = the node
        LEA       0(A5,D3.W),A0
        LEA       0(A5,D4.W),A1
        MOVE.W    D2,D0
        SUB.W     D3,D0                         ; count of bytes
        JSR       MovRecLt(PC)
        ; Move the offset words after it up by one word, and subtract the size of the removed record
        ; from each.
        SUBQ.W    #1,ndNRecs(A5)
        MOVEA.L   A3,A0
        MOVEA.L   D6,A1
        MOVE.W    ndNRecs(A5),D0
        SUB.W     D5,D0                         ; count - 1. The offset of the free space also moves
        MOVE.W    D4,D1
        SUB.W     D3,D1                         ; minus the size of the removed record
        JSR       MovOffRt(PC)
        MOVEM.L   (SP)+,D2-D6/A2-A5
        RTS

;---------------------------------------------------------------------------------------------------
; GetLtSib                                                                                  $008F12
;
; Gets the node at the left of a node, on the same level. It uses the rearward link of the node. The
; remaining code is in GetRtSib.
; In:    A0.L  the buffer of the node
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, also when there is no such node. Other = an error from GetNode. The
;        flags agree with D0.W
;        D1.L  the number of the node at the left, 0 = none
;        A1.L  its buffer, if D1 is not 0. The caller must release it
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTMAINT2.a:374-406
;---------------------------------------------------------------------------------------------------
GetLtSib:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D3,-(A6)
        CLR.B     D3                            ; 0 = left
        BRA.S     GetSib

;---------------------------------------------------------------------------------------------------
; GetRtSib                                                                                  $008F1C
;
; Gets the node at the right of a node, on the same level. It uses the forward link of the node.
; In:    A0.L  the buffer of the node
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, also when there is no such node. Other = an error from GetNode. The
;        flags agree with D0.W
;        D1.L  the number of the node at the right, 0 = none
;        A1.L  its buffer, if D1 is not 0. The caller must release it
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTMAINT2.a:380-406
;---------------------------------------------------------------------------------------------------
GetRtSib:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D3,-(A6)
        MOVEQ     #1,D3                         ; 1 = right
GetSib:
        ; GetLtSib continues here with D3.B = 0.
        TST.B     D3
        BNE.S     GetRtSib.right
        MOVE.L    ndBlink(A0),D2
        BRA.S     GetRtSib.haveLink
GetRtSib.right:
        MOVE.L    (A0),D2                       ; ndFlink
GetRtSib.haveLink:
        BNE.S     GetRtSib.get                  ; the 2 MOVE.L instructions set the flags for this branch
        MOVEQ     #0,D1                         ; link 0: no node
        BRA.S     GetRtSib.ok
GetRtSib.get:
        MOVEQ     #0,D1                         ; no flags
        BSR.S     GetNode
        BNE.S     GetRtSib.exit                 ; an error: D1 is 0
        MOVE.L    D2,D1
        MOVEA.L   A0,A1
GetRtSib.ok:
        CLR.W     D0
GetRtSib.exit:
        MOVEM.L   (A6)+,D2-D3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMaxKey                                                                                 $008F4C
;
; Calculates where the data starts in an index record. All keys of index nodes have the same length.
;
; The result is too small by 2 if the maximum key length is even, because the routine does not count
; the length byte correctly. The 2 B-trees of HFS have odd maximum lengths (37 and 7), and for these
; the result is correct. Apple's later source adds 2, not 1, with the date 1989-05-04.
; In:    A4.L  the BTCB
; Out:   D0.W  the length of the key with its length byte, as an even number
; Uses:  D0
; Apple: OS/HFS/BTMAINT2.a:425-432, with a 2 in place of the 1
;---------------------------------------------------------------------------------------------------
GetMaxKey:
        MOVEQ     #1,D0
        ADD.W     btcKeyLen(A4),D0
        LSR.W     #1,D0
        LSL.W     #1,D0                         ; clear bit 0
        RTS

;---------------------------------------------------------------------------------------------------
; GetNode                                                                                   $008F58
;
; Gets a node of a B-tree file into a cache buffer. This is only the jump through the vector
; JGetNode, and a patch can replace the routine there. VGETNODE is the routine in the ROM, and it
; has the inputs and the outputs.
; In:    JGetNode  address of the routine
; Out:   as VGETNODE
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:458-460
;---------------------------------------------------------------------------------------------------
GetNode:
        MOVE.L    JGetNode,-(SP)                ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VGETNODE                                                                                  $008F5E
;
; Gets a node of a B-tree file into a cache buffer, and examines it. A bad node does not stay in the
; cache. Thus the next call reads it from the disk again.
; In:    D1.B  flags for GetBlock (kGBexist, kGBnoRead and others)
;        D2.L  the number of the node
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, btbadNode = a bad node, other = an error from GetBlock. The flags agree
;        with D0.W
;        A0.L  the buffer. The caller must release it with RelNode
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:461-484
;---------------------------------------------------------------------------------------------------
VGETNODE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    btcRefNum(A4),D0
        MOVEA.L   btcCQPtr(A4),A1
        JSR       GetBlock(PC)                  ; a node is one block of the file
        BNE.S     VGETNODE.exit
        MOVEA.L   A0,A1
        BSR.W     ChkNode
        BEQ.S     VGETNODE.exit                 ; the node is good
        MOVE.W    D0,-(A6)                      ; keep the error code
        MOVEQ     #kRBtrash,D1                  ; remove the bad node from the cache
        MOVEA.L   btcCQPtr(A4),A1
        JSR       RelBlock(PC)
        MOVE.W    (A6)+,D0
VGETNODE.exit:
        MOVEM.L   (A6)+,D1/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetNodeSiz                                                                                $008F92
;
; Calculates how many bytes a node uses: the records and their offset words, without the node
; descriptor and the offset of the free space.
; In:    A1.L  the buffer of the node
;        A4.L  the BTCB
; Out:   D0.W  the size in bytes
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:503-513
;---------------------------------------------------------------------------------------------------
GetNodeSiz:
        MOVE.L    D1,-(SP)
        MOVE.W    ndNRecs(A1),D1
        MOVE.W    D1,D0
        JSR       GetOffset(PC)                 ; the offset of the free space is the end of the records
        SUBI.W    #lenND,D0
        LSL.W     #1,D1                         ; 2 bytes for each record
        ADD.W     D1,D0
        MOVE.L    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; GetOffset                                                                                 $008FAA
;
; Gets the offset of a record from the table at the end of the node. The table grows down: the last
; word of the node is the offset of record 0, the word before it is for record 1. The index ndNRecs
; gives the offset of the free space.
; In:    A1.L  the buffer of the node
;        D0.W  the index of the record
;        A4.L  the BTCB
; Out:   D0.W  the offset of the record from the start of the node
;        A0.L  the address of the offset word
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:534-537
;
;---------------------------------------------------------------------------------------------------
GetOffset:
        BSR.S     GetOffA
        MOVE.W    (A0),D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetOffA                                                                                   $008FB0
;
; Calculates the address of an offset word in a node.
; In:    A1.L  the buffer of the node
;        D0.W  the index of the record
;        A4.L  the BTCB
; Out:   A0.L  the address of the offset word
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:542-549
;---------------------------------------------------------------------------------------------------
GetOffA:
        SUBA.L    A0,A0
        MOVEA.W   btcNodeSize(A4),A0
        ADDA.L    A1,A0                         ; the end of the node
        LSL.W     #1,D0
        NEG.W     D0
        LEA       -2(A0,D0.W),A0                ; end - 2 - 2 * index
        RTS

;---------------------------------------------------------------------------------------------------
; GetRecA                                                                                   $008FC2
;
; Gets the address and the size of a record.
; In:    A1.L  the buffer of the node
;        D0.W  the index of the record
;        A4.L  the BTCB
; Out:   A0.L  the address of the record, which starts with its key
;        D0.W  the size of the record in bytes
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:570-585
;---------------------------------------------------------------------------------------------------
GetRecA:
        MOVEM.L   D1-D2,-(SP)
        MOVE.W    D0,D1
        BSR.S     GetOffset
        MOVE.W    D0,D2                         ; D2 = offset of the record
        MOVE.W    D1,D0
        ADDQ.W    #1,D0
        BSR.S     GetOffset                     ; the next record, or the free space
        SUB.W     D2,D0                         ; size = the difference
        LEA       0(A1,D2.W),A0
        MOVEM.L   (SP)+,D1-D2
        RTS

;---------------------------------------------------------------------------------------------------
; InitNode                                                                                  $008FDE
;
; Gets a cache buffer for a new node and makes an empty node in it. It does not read the disk. The
; caller must write the type, the height and the links.
; In:    D1.L  the number of the node
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, other = an error from GetBlock. The flags agree with D0.W
;        A0.L  the buffer with the empty node
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:607-633
;---------------------------------------------------------------------------------------------------
InitNode:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D2/A1,-(A6)
        MOVE.L    D1,D2
        MOVE.W    btcRefNum(A4),D0
        MOVEQ     #kGBnoRead,D1                 ; the contents of the block are not necessary
        MOVEA.L   btcCQPtr(A4),A1
        JSR       GetBlock(PC)
        BNE.S     InitNode.exit
        BSR.W     ClrNode
        MOVE.W    btcNodeSize(A4),D2
        MOVE.W    #lenND,-2(A0,D2.W)            ; the free space starts after the node descriptor
        CLR.W     D0
InitNode.exit:
        MOVEM.L   (A6)+,D1-D2/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; InsertRec                                                                                 $009010
;
; Adds a record to a node, if the node has sufficient free space. It moves the records after the
; position for a new record up, to make a hole, and adds one word to the table of offsets.
; In:    A0.L  the new record
;        D0.W  its size in bytes
;        A1.L  the buffer of the node
;        D1.W  the index for the new record
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, -1 = the record does not fit, and the node did not change. The flags
;        agree with D0.W
;        A1.L, D1.W  as at the entry: the node and the index of the new record
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:659-727
;---------------------------------------------------------------------------------------------------
InsertRec:
        MOVEM.L   D1-D7/A1-A5,-(SP)
        MOVE.W    D0,D7                         ; D7 = the size
        MOVE.W    D1,D6                         ; D6 = the index
        MOVE.L    A0,D5                         ; D5 = the new record
        MOVE.W    D1,D0
        JSR       GetOffset(PC)
        MOVE.W    D0,D4                         ; D4 = offset for the new record
        MOVE.W    ndNRecs(A1),D0
        JSR       GetOffset(PC)
        MOVEA.L   A0,A3                         ; A3 = the offset word of the free space
        MOVE.W    D0,D3                         ; D3 = offset of the free space
        ; The free bytes are between the end of the records and the lowest offset word. The new
        ; record and its offset word must fit there.
        MOVE.L    A3,D1
        MOVEQ     #0,D0
        MOVE.W    D3,D0
        ADD.L     A1,D0
        SUB.L     D0,D1                         ; D1 = the free bytes
        MOVEQ     #2,D0
        ADD.W     D7,D0
        CMP.W     D0,D1
        BGE.S     InsertRec.fits                ; sufficient
        MOVEQ     #-1,D0                        ; does not fit
        BRA.S     InsertRec.exit
InsertRec.fits:
        MOVEA.L   A1,A5                         ; A5 = the node
        ; Move the records from the position for a new record to the free space up by the size of
        ; the new record.
        LEA       0(A5,D4.W),A0
        LEA       0(A0,D7.W),A1
        MOVE.W    D3,D0
        SUB.W     D4,D0
        JSR       MovRecRt(PC)
        ; Move the offset words from the position for a new record down by one word, and add the
        ; size of the new record to each.
        MOVEA.L   A3,A0
        LEA       -2(A0),A1
        MOVE.W    ndNRecs(A5),D0
        SUB.W     D6,D0                         ; count - 1. The offset of the free space also moves
        MOVE.W    D7,D1
        JSR       MovOffLt(PC)
        ; Copy the new record into the hole. The offset word for its index did not change and is
        ; correct.
        MOVEA.L   D5,A0
        LEA       0(A5,D4.W),A1
        MOVE.W    D7,D0
        JSR       MovRecLt(PC)
        ADDQ.W    #1,ndNRecs(A5)
        CLR.W     D0
InsertRec.exit:
        MOVEM.L   (SP)+,D1-D7/A1-A5
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LocBTCB                                                                                   $009082
;
; Finds the B-tree control block of an open B-tree file.
; In:    D0.W  the reference number of the file
; Out:   A4.L  the BTCB
; Uses:  A4
; Apple: OS/HFS/BTMAINT2.a:744-750
;---------------------------------------------------------------------------------------------------
LocBTCB:
        MOVEA.L   FCBSPtr,A4
        MOVEA.L   fcbBTCBPtr(A4,D0.W),A4
        RTS

;---------------------------------------------------------------------------------------------------
; LocRec                                                                                    $00908C
;
; Finds the key and the data of a record. The key starts with its length byte, and the data starts
; at the next even address after the key.
; In:    A1.L  the buffer of the node
;        D1.W  the index of the record
;        A4.L  the BTCB
; Out:   A0.L  the key
;        A1.L  the data
;        D1.W  the size of the data in bytes
; Uses:  D1, A0, A1
; Apple: OS/HFS/BTMAINT2.a:772-797
;---------------------------------------------------------------------------------------------------
LocRec:
        MOVEM.L   D0/D2-D3,-(SP)
        MOVE.W    D1,D3
        MOVE.W    D3,D0
        JSR       GetRecA(PC)
        MOVE.L    A0,D2                         ; D2 = the record
        MOVE.W    D3,D0
        ADDQ.W    #1,D0
        JSR       GetRecA(PC)                   ; after the last record, its size in D0 is not valid
        MOVE.L    A0,D1                         ; D1 = the end of the record
        MOVEA.L   D2,A0                         ; the key is the start of the record
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #2,D0                         ; the length byte, and 1 to round up
        LSR.L     #1,D0
        LSL.L     #1,D0                         ; D0 = length of the key area, even
        SUB.L     D2,D1
        SUB.L     D0,D1                         ; the rest of the record is the data
        MOVEA.L   A0,A1
        ADDA.L    D0,A1
        MOVEM.L   (SP)+,D0/D2-D3
        RTS

;---------------------------------------------------------------------------------------------------
; LocTPR                                                                                    $0090BE
;
; Finds the entry of the path table for a level of the tree. The entry has the number of a node
; (tprNodeN) and the index of a record in it (tprRIndx). VTREESEARCH fills the table.
; In:    D0.W  the level, 1 = the root
;        A4.L  the BTCB
; Out:   A0.L  the entry
; Uses:  D0, A0
; Apple: OS/HFS/BTMAINT2.a:815-820
;---------------------------------------------------------------------------------------------------
LocTPR:
        SUBQ.W    #1,D0
        MULU.W    #lenTPR,D0
        MOVEA.L   btcVarPtr(A4),A0
        LEA       btVTPTable(A0,D0.L),A0
        RTS

;---------------------------------------------------------------------------------------------------
; MovOffLt                                                                                  $0090CE
;
; Moves words of the table of offsets to a lower address, and adds a value to each. InsertRec uses
; it to make a hole in the table.
; In:    D0.W  the number of words - 1
;        D1.W  the value to add
;        A0.L  the lowest word to move
;        A1.L  its new position, below A0
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:841-849
;---------------------------------------------------------------------------------------------------
MovOffLt:
        MOVEM.L   D0-D2/A0-A1,-(SP)
MovOffLt.move:
        MOVE.W    (A0)+,D2                      ; from the low end, because the 2 areas overlap
        ADD.W     D1,D2
        MOVE.W    D2,(A1)+
        DBF       D0,MovOffLt.move
        BRA.S     MovOExit

;---------------------------------------------------------------------------------------------------
; MovOffRt                                                                                  $0090DE
;
; Moves words of the table of offsets to a higher address, and adds a value to each. DeleteRec uses
; it to close the hole in the table.
; In:    D0.W  the number of words - 1
;        D1.W  the value to add
;        A0.L  the highest word to move
;        A1.L  its new position, above A0
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:869-879
;---------------------------------------------------------------------------------------------------
MovOffRt:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        CMPM.W    (A0)+,(A1)+                   ; only adds 2 to A0 and A1, because the loop subtracts first
MovOffRt.move:
        MOVE.W    -(A0),D2                      ; from the high end, because the 2 areas overlap
        ADD.W     D1,D2
        MOVE.W    D2,-(A1)
        DBF       D0,MovOffRt.move
MovOExit:
        MOVEM.L   (SP)+,D0-D2/A0-A1             ; the exit of MovOffLt also
        RTS

;---------------------------------------------------------------------------------------------------
; MovRecLt                                                                                  $0090F4
;
; Copies bytes to a lower address, or between 2 separate areas. It starts at the low end, so the
; areas can overlap.
; In:    D0.W  the number of bytes. Zero or a negative number copies nothing
;        A0.L  from
;        A1.L  to
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:898-909
;---------------------------------------------------------------------------------------------------
MovRecLt:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        TST.W     D0
        BLE.S     MovRecLt.exit
        SUBQ.W    #1,D0
MovRecLt.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D0,MovRecLt.copy
MovRecLt.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; MovRecRt                                                                                  $00910A
;
; Copies bytes to a higher address. It starts at the high end, so the areas can overlap.
; In:    D0.W  the number of bytes. Zero or a negative number copies nothing
;        A0.L  from, the low end
;        A1.L  to, the low end
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:928-941
;---------------------------------------------------------------------------------------------------
MovRecRt:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        TST.W     D0
        BLE.S     MovRecRt.exit
        ADDA.W    D0,A0                         ; the high ends
        ADDA.W    D0,A1
        SUBQ.W    #1,D0
MovRecRt.copy:
        MOVE.B    -(A0),-(A1)
        DBF       D0,MovRecRt.copy
MovRecRt.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; RelNode                                                                                   $009124
;
; Releases the cache buffer of a node. This is only the jump through the vector JRelNode, and a
; patch can replace the routine there. VRELNODE is the routine in the ROM, and it has the inputs and
; the outputs.
; In:    JRelNode  address of the routine
; Out:   as VRELNODE
; Uses:  D0
; Apple: OS/HFS/BTMAINT2.a:966-968
;---------------------------------------------------------------------------------------------------
RelNode:
        MOVE.L    JRelNode,-(SP)                ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VRELNODE                                                                                  $00912A
;
; Releases the cache buffer of a node. The caller can give 0 in place of a buffer, and the routine
; then does nothing. Thus the exit code of a B-tree routine can release all its node pointers
; without a test.
; In:    A0.L  the buffer, 0 = none
;        D1.B  flags for RelBlock (kRBdirty, kRBtrash, kRBwrite)
; Out:   D0.W  0 = no error, other = an error of RelBlock. The flags agree with D0.W
; Uses:  D0
; Apple: OS/HFS/BTMAINT2.a:969-993, without the node check for debug
;---------------------------------------------------------------------------------------------------
VRELNODE:
        MOVE.L    (SP)+,-(A6)
        MOVE.L    A1,-(A6)
        MOVE.L    A0,D0                         ; D0.W = 0 is also the result
        BEQ.S     VRELNODE.exit
        ; A1 is not set to the cache queue here. If D1 has kRBwrite, RelBlock copies A1 to A3, but
        ; WriteBlock does not use A3. UpdAltMDB uses that option, but it calls RelBlock directly.
        JSR       RelBlock(PC)
VRELNODE.exit:
        MOVEA.L   (A6)+,A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SearchNode                                                                                $00913E
;
; Finds a key in one node with a binary search. The order of the keys is different for each B-tree,
; so the BTCB has the address of a routine that compares 2 keys.
; In:    A0.L  the key
;        A1.L  the buffer of the node
;        A4.L  the BTCB
; Out:   D0.W  0 = found, btnotfound = not found. The flags agree with D0.W
;        D1.W  the index of the record, or the index where a record with this key must go
; Uses:  D0, D1
; Apple: OS/HFS/BTMAINT2.a:1021-1081
;---------------------------------------------------------------------------------------------------
SearchNode:
        MOVEM.L   D2-D5/A1-A3,-(SP)
        MOVEA.L   A0,A3                         ; A3 = the key
        MOVEA.L   A1,A2                         ; A2 = the node
        MOVE.L    btcKeyCR(A4),D5               ; D5 = the compare routine
        CLR.W     D2                            ; D2 = lowest index that is possible
        MOVE.W    ndNRecs(A2),D3
        SUBQ.W    #1,D3                         ; D3 = highest index that is possible
        CMP.W     D3,D2
        BGT.S     SearchNode.notFound           ; an empty node
SearchNode.try:
        MOVE.W    D2,D4
        ADD.W     D3,D4
        LSR.W     #1,D4                         ; D4 = the middle
        MOVE.W    D4,D0
        MOVEA.L   A2,A1
        JSR       GetRecA(PC)
        MOVEA.L   A0,A1                         ; A1 = the key of this record
        MOVEA.L   A3,A0
        MOVE.L    A4,-(SP)                      ; the compare routine is called through A4
        MOVEA.L   D5,A4
        JSR       (A4)                          ; D0.W = 0: same, > 0: the key in A0 is the larger one
        MOVEA.L   (SP)+,A4
        TST.W     D0
        BEQ.S     SearchNode.found
        BGT.S     SearchNode.larger
        MOVE.W    D4,D3                         ; smaller: look below the middle
        SUBQ.W    #1,D3
        CMP.W     D3,D2
        BLE.S     SearchNode.try
        BRA.S     SearchNode.notFound
SearchNode.found:
        CLR.W     D0
        BRA.S     SearchNode.exit
SearchNode.larger:
        MOVE.W    D4,D2                         ; look above the middle
        ADDQ.W    #1,D2
        CMP.W     D3,D2
        BLE.S     SearchNode.try
SearchNode.notFound:
        MOVE.W    D2,D4                         ; the position for a new record
        MOVEQ     #btnotfound,D0
SearchNode.exit:
        MOVE.W    D4,D1
        MOVEM.L   (SP)+,D2-D5/A1-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; UpdDRec                                                                                   $00919A
;
; Writes the data of a record in a node. The size of the record does not change here: InsertRec made
; the space before.
; In:    A0.L  the new data, 0 = fill the data with zeros
;        D0.W  the size of the data in bytes
;        A1.L  the buffer of the node
;        D1.W  the index of the record
;        A4.L  the BTCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:1103-1121
;---------------------------------------------------------------------------------------------------
UpdDRec:
        MOVEM.L   D0-D1/A0-A2,-(SP)
        MOVEA.L   A0,A2
        JSR       LocRec(PC)                    ; A1 = the data area of the record
        MOVE.L    A2,D1
        BEQ.S     UpdDRec.zeros                 ; no data: the DBF comes first, thus D0 = 0 clears nothing
        MOVEA.L   D1,A0
        EXT.L     D0
        _BlockMove
        BRA.S     UpdDRec.exit
UpdDRec.clear:
        CLR.B     (A1)+
UpdDRec.zeros:
        DBF       D0,UpdDRec.clear
UpdDRec.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; UpdIKey                                                                                   $0091BC
;
; Writes a key into an index record. Keys in index nodes have a fixed length. The routine gives the
; key the maximum length and fills the end with zeros. A key that is too long is cut.
; In:    A0.L  the key
;        A1.L  the index record
;        A4.L  the BTCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTMAINT2.a:1142-1166
;---------------------------------------------------------------------------------------------------
UpdIKey:
        MOVEM.L   D0-D1/A0-A2,-(SP)
        MOVEA.L   A0,A2
        MOVE.W    btcKeyLen(A4),D1
        MOVE.B    D1,(A1)+                      ; the length byte is always the maximum
        MOVEA.L   A2,A0
        ; The length is a signed byte here, but unsigned in LocRec. The keys of HFS are too short
        ; for a difference. A bug: if a damaged disk has a length of $80 or more, the loop copies
        ; 65408 bytes or more.
        MOVE.B    (A0)+,D0
        EXT.W     D0
        SUB.W     D0,D1                         ; D1 = number of zeros
        BGE.S     UpdIKey.copyTest
        ADD.W     D1,D0                         ; too long: D0 = the maximum
        BRA.S     UpdIKey.copyTest
UpdIKey.copy:
        MOVE.B    (A0)+,(A1)+
UpdIKey.copyTest:
        DBF       D0,UpdIKey.copy
        TST.W     D1
        BLE.S     UpdIKey.exit                  ; no zeros necessary
        BRA.S     UpdIKey.fillTest
UpdIKey.fill:
        CLR.B     (A1)+
UpdIKey.fillTest:
        DBF       D1,UpdIKey.fill
UpdIKey.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A2
        RTS
