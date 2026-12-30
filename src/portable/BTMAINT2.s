; BTMAINT2.s
; File system: small routines for one node of a B*-tree (OS/HFS/BTMAINT2.a)
; $00E2CA-$00E6B8
;
; The start of BTSVCS.s also tells about this file.
;
; FAULTS. ChkNode and UpdIKey have faults.

;---------------------------------------------------------------------------------------------------
; BuildIRec                                                                                 $00E2CA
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
; ChkNode                                                                                   $00E2EC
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
        ; and is good for a limit above 0. DIVU gives a quotient of 16 bits. If the file has 65536
        ; nodes or more, the division overflows and D0 keeps the size of the file. The limit
        ; is then the low word of that size, and is incorrect.
        MOVEM.L   D1-D2/A0-A2,-(SP)
        MOVE.W    btcRefNum(A4),D1              ; the file control block of the B-tree file
        MOVEA.L   FCBSPtr,A2
        MOVE.L    fcbPLen(A2,D1.W),D0
        DIVU.W    btcNodeSize(A4),D0
        MOVEQ     #0,D1
        MOVE.W    D0,D1                         ; D1 = number of nodes
        CMP.L     (A1),D1                       ; ndFlink
        BLS.S     ChkNode.CNBadNode
        CMP.L     ndBlink(A1),D1
        BLS.S     ChkNode.CNBadNode
        ; Test 2: the type must be -1 (leaf), 0 (index), 1 (header) or 2 (map). The addition of 1
        ; makes one unsigned compare sufficient.
        MOVE.B    ndType(A1),D0
        ADDQ.B    #1,D0
        CMPI.B    #3,D0                         ; the highest type (ndMapNode) + 1
        BHI.S     ChkNode.CNBadNode
        ; Test 3: a node cannot be higher than the tree.
        MOVE.B    ndNHeight(A1),D0
        CMP.B     btcDepth+1(A4),D0             ; the low byte of the depth
        BHI.S     ChkNode.CNBadNode
        ; Test 4: the number of records. The smallest record has 4 bytes, and its offset has 2.
        MOVEQ     #0,D1
        MOVE.W    btcNodeSize(A4),D1
        MOVEQ     #-lenND,D0
        ADD.L     D1,D0
        DIVU.W    #6,D0
        CMP.W     ndNRecs(A1),D0
        BCS.S     ChkNode.CNBadNode
        ; Test 5: the table of offsets at the end of the node. The loop starts at the lowest word of
        ; the table, the offset of the free space. It goes up to the offset of record 0.
        ; Each offset must be even, not less than 14, and smaller than the offset before it.
ChkNode.CNChkOff:
        MOVE.W    ndNRecs(A1),D1
        MOVE.W    D1,D0
        BSR.W     GetOffset                     ; A0 = the offset word of the free space
        MOVEQ     #2,D2                         ; first limit: the free space can start at this word, not after it
        ADD.L     A0,D2
        SUB.L     A1,D2
ChkNode.offset:
        MOVE.W    (A0)+,D0
        BTST      #0,D0
        BNE.S     ChkNode.CNBadNode             ; an odd offset
        CMPI.W    #lenND,D0
        BCS.S     ChkNode.CNBadNode             ; it points into the node descriptor
        CMP.W     D2,D0
        BCC.S     ChkNode.CNBadNode             ; not smaller than the one before
        MOVE.W    D0,D2
        DBF       D1,ChkNode.offset
        BRA.S     ChkNode.CNExit
ChkNode.CNBadNode:
        MOVEQ     #btbadNode,D0
        BRA.S     ChkNode.CNExit1
ChkNode.CNExit:
        CLR.W     D0
ChkNode.CNExit1:
        MOVEM.L   (SP)+,D1-D2/A0-A2
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; ClrNode                                                                                   $00E370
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
; DeleteRec                                                                                 $00E38C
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
; GetLtSib                                                                                  $00E3DC
;
; Gets the node at the left of a node, on the same level. It uses the rearward link of the node. The
; remaining code is in GetRtSib.
; In:    A0.L  the buffer of the node
;        A4.L  the BTCB
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, also when there is no such node. Other = an error from GetNode. The
;              flags agree with D0.W
;        D1.L  the number of the node at the left, 0 = none
;        A1.L  its buffer, if D1 is not 0. The caller must release it
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTMAINT2.a:374-406
;---------------------------------------------------------------------------------------------------
GetLtSib:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D3,-(A6)
        CLR.B     D3                            ; 0 = left
        BRA.S     GSRtSib1

;---------------------------------------------------------------------------------------------------
; GetRtSib                                                                                  $00E3E6
;
; Gets the node at the right of a node, on the same level. It uses the forward link of the node.
; In:    A0.L  the buffer of the node
;        A4.L  the BTCB
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, also when there is no such node. Other = an error from GetNode. The
;              flags agree with D0.W
;        D1.L  the number of the node at the right, 0 = none
;        A1.L  its buffer, if D1 is not 0. The caller must release it
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTMAINT2.a:380-406
;---------------------------------------------------------------------------------------------------
GetRtSib:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D3,-(A6)
        MOVEQ     #1,D3                         ; 1 = right
GSRtSib1:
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
        BRA.S     GetRtSib.GSExit
GetRtSib.get:
        MOVEQ     #0,D1                         ; no flags
        BSR.S     GetNode
        BNE.S     GetRtSib.GSExit1              ; an error: D1 is 0
        MOVE.L    D2,D1
        MOVEA.L   A0,A1
GetRtSib.GSExit:
        CLR.W     D0
GetRtSib.GSExit1:
        MOVEM.L   (A6)+,D2-D3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMaxKey                                                                                 $00E416
;
; Calculates where the data starts in an index record. All keys of index nodes have the same length.
; The routine adds 1 for the length byte, and 1 more to get the next even number.
;
; In:    A4.L  the BTCB
; Out:   D0.W  the length of the key with its length byte, as an even number
; Uses:  D0
; Apple: OS/HFS/BTMAINT2.a:425-432
;---------------------------------------------------------------------------------------------------
GetMaxKey:
        MOVEQ     #2,D0
        ADD.W     btcKeyLen(A4),D0
        LSR.W     #1,D0
        LSL.W     #1,D0                         ; clear bit 0
        RTS

;---------------------------------------------------------------------------------------------------
; GetNode                                                                                   $00E422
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
; VGETNODE                                                                                  $00E428
;
; Gets a node of a B-tree file into a cache buffer, and examines it. A bad node does not stay in the
; cache. Thus the next call reads it from the disk again.
; In:    D1.B  flags for GetBlock (kGBexist, kGBnoRead and others)
;        D2.L  the number of the node
;        A4.L  the BTCB
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, btbadNode = a bad node, other = an error from GetBlock. The flags agree
;              with D0.W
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
        BNE.S     VGETNODE.GNExit
        MOVEA.L   A0,A1
        BSR.W     ChkNode
        BEQ.S     VGETNODE.GNExit               ; the node is good
        MOVE.W    D0,-(A6)                      ; keep the error code
        MOVEQ     #kRBtrash,D1                  ; remove the bad node from the cache
        MOVEA.L   btcCQPtr(A4),A1
        JSR       RelBlock(PC)
        MOVE.W    (A6)+,D0
VGETNODE.GNExit:
        MOVEM.L   (A6)+,D1/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetNodeSiz                                                                                $00E45C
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
; GetOffset                                                                                 $00E474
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
;---------------------------------------------------------------------------------------------------
GetOffset:
        BSR.S     GetOffA
        MOVE.W    (A0),D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetOffA                                                                                   $00E47A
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
; GetRecA                                                                                   $00E48C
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
; InitNode                                                                                  $00E4A8
;
; Gets a cache buffer for a new node and makes an empty node in it. It does not read the node from
; the disk. The
; caller must write the type, the height and the links.
; In:    D1.L  the number of the node
;        A4.L  the BTCB
;        A6.L  the file system stack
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
        BNE.S     InitNode.INExit1
        BSR.W     ClrNode
        MOVE.W    btcNodeSize(A4),D2
        MOVE.W    #lenND,-2(A0,D2.W)            ; the free space starts after the node descriptor
        CLR.W     D0
InitNode.INExit1:
        MOVEM.L   (A6)+,D1-D2/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; InsertRec                                                                                 $00E4DA
;
; Adds a record to a node, if the node has sufficient free space. It moves the records after the
; position for a new record up, to make a hole, and adds one word to the table of offsets.
; In:    A0.L  the new record
;        D0.W  its size in bytes
;        A1.L  the buffer of the node
;        D1.W  the index for the new record
;        A4.L  the BTCB
; Out:   D0.W  0 = no error, -1 = the record does not fit, and the node did not change. The flags
;              agree with D0.W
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
        BGE.S     InsertRec.IRInsert            ; sufficient
        MOVEQ     #-1,D0                        ; does not fit
        BRA.S     InsertRec.IRExit
InsertRec.IRInsert:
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
InsertRec.IRExit:
        MOVEM.L   (SP)+,D1-D7/A1-A5
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LocBTCB                                                                                   $00E54C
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
; LocRec                                                                                    $00E556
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
; LocTPR                                                                                    $00E588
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
; MovOffLt                                                                                  $00E598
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
; MovOffRt                                                                                  $00E5A8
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
; MovRecLt                                                                                  $00E5BE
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
        BLE.S     MovRecLt.MovlExit
        SUBQ.W    #1,D0
MovRecLt.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D0,MovRecLt.copy
MovRecLt.MovlExit:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; MovRecRt                                                                                  $00E5D4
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
        BLE.S     MovRecRt.MovrExit
        ADDA.W    D0,A0                         ; the high ends
        ADDA.W    D0,A1
        SUBQ.W    #1,D0
MovRecRt.copy:
        MOVE.B    -(A0),-(A1)
        DBF       D0,MovRecRt.copy
MovRecRt.MovrExit:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; RelNode                                                                                   $00E5EE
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
; VRELNODE                                                                                  $00E5F4
;
; Releases the cache buffer of a node. The caller can give 0 in place of a buffer, and the routine
; then does nothing. Thus the exit code of a B-tree routine can release all its node pointers
; without a test.
; In:    A0.L  the buffer, 0 = none
;        D1.B  flags for RelBlock (kRBdirty, kRBtrash, kRBwrite)
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, other = an error of RelBlock. The flags agree with D0.W
; Uses:  D0
; Apple: OS/HFS/BTMAINT2.a:969-993, without the node check for debug
;---------------------------------------------------------------------------------------------------
VRELNODE:
        MOVE.L    (SP)+,-(A6)
        MOVE.L    A1,-(A6)
        MOVE.L    A0,D0                         ; D0.W = 0 is also the result
        BEQ.S     VRELNODE.RNExit
        ; A1 is not set to the cache queue here. If D1 has kRBwrite, RelBlock copies A1 to A3, but
        ; WriteBlock does not use A3. VUPDALTMDB uses that option, but it calls RelBlock directly.
        JSR       RelBlock(PC)
VRELNODE.RNExit:
        MOVEA.L   (A6)+,A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SearchNode                                                                                $00E608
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
        BGT.S     SearchNode.SrchExit           ; an empty node
SearchNode.SrchLoop:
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
        BEQ.S     SearchNode.SrchEQ
        BGT.S     SearchNode.SrchGT
        MOVE.W    D4,D3                         ; smaller: look below the middle
        SUBQ.W    #1,D3
        CMP.W     D3,D2
        BLE.S     SearchNode.SrchLoop
        BRA.S     SearchNode.SrchExit
SearchNode.SrchEQ:
        CLR.W     D0
        BRA.S     SearchNode.SrchRet
SearchNode.SrchGT:
        MOVE.W    D4,D2                         ; look above the middle
        ADDQ.W    #1,D2
        CMP.W     D3,D2
        BLE.S     SearchNode.SrchLoop
SearchNode.SrchExit:
        MOVE.W    D2,D4                         ; the position for a new record
        MOVEQ     #btnotfound,D0
SearchNode.SrchRet:
        MOVE.W    D4,D1
        MOVEM.L   (SP)+,D2-D5/A1-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; UpdDRec                                                                                   $00E664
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
        BRA.S     UpdDRec.UDExit
UpdDRec.clear:
        CLR.B     (A1)+
UpdDRec.zeros:
        DBF       D0,UpdDRec.clear
UpdDRec.UDExit:
        MOVEM.L   (SP)+,D0-D1/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; UpdIKey                                                                                   $00E686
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
