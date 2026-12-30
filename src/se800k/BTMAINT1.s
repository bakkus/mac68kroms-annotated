; BTMAINT1.s
; File system: search in a B*-tree, and moves of records between nodes (OS/HFS/BTMAINT1.a)
;
; The start of BTSVCS.s also tells about this file.
;
; FAULTS. SplitLt has a fault.

;---------------------------------------------------------------------------------------------------
; RotateLt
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
RotateLt.RLFitLoop:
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
        BGE.S     RotateLt.RLRotate             ; it was good: do the move
        MOVEQ     #-1,D0                        ; no position is good
        BRA.W     RotateLt.RLExit1
RotateLt.leftFits:
        MOVE.W    D6,D0
        LSL.W     #1,D0                         ; 2 * D6 = all the data
        SUB.W     D2,D0                         ; D0 = data that stays in the right node
        CMP.W     D1,D0
        BGT.S     RotateLt.RLCkSplit            ; the right node is too full
        MOVE.W    D3,D7                         ; the 2 nodes fit: keep this position
RotateLt.RLCkSplit:
        CMP.W     D6,D2                         ; is the left node 50 % or more?
        BLT.S     RotateLt.nextRecord           ; no: move one more record
        BEQ.S     RotateLt.usePosition          ; 50 %: this position is the best
        SWAP      D7                            ; more than 50 %: the position before comes first
RotateLt.usePosition:
        TST.W     D7
        BGE.S     RotateLt.RLRotate             ; good: do the move
        SWAP      D7                            ; not good: look at the other position
        TST.W     D7
        BGE.S     RotateLt.RLRotate             ; good: do the move
RotateLt.nextRecord:
        SWAP      D7                            ; this position becomes the position before
        MOVE.W    #-1,D7                        ; the next record: nothing fits yet
        ADDQ.W    #1,D3
        MOVE.W    ndNRecs(A2),D1
        ADD.W     ndNRecs(A3),D1                ; D1 = the last common index
        CMP.W     D1,D3
        BLE.S     RotateLt.RLFitLoop
        MOVEQ     #-1,D0                        ; no more records: the new record does not fit
        BRA.S     RotateLt.RLExit1
        ; Step 3: do the move. The low word of D7 is the common index of the last record that goes
        ;         to the left node.
RotateLt.RLRotate:
        MOVE.W    ndNRecs(A2),D3
RotateLt.moveNext:
        CMP.W     D3,D4                         ; is this the position of the new record?
        BNE.S     RotateLt.moveOld
        MOVEA.L   A2,A1
        MOVEA.L   A5,A0
        MOVE.W    D5,D0
        MOVE.W    ndNRecs(A1),D1                ; add it at the end of the left node
        JSR       InsertRec(PC)
        BNE.S     RotateLt.RLDeepShit           ; a fault: step 2 found that it fits
        MOVEA.L   A1,A5                         ; keep the node and the index for the caller
        MOVE.W    D1,D5
        BRA.S     RotateLt.moved
RotateLt.moveOld:
        MOVEA.L   A2,A0
        MOVEA.L   A3,A1
        BSR.W     RotRecLt                      ; the first record of the right node goes to the end of the left node
        BNE.S     RotateLt.RLDeepShit
RotateLt.moved:
        CMP.W     D7,D3                         ; was it the last one?
        BEQ.S     RotateLt.RLCheckRt
        ADDQ.W    #1,D3
        BRA.S     RotateLt.moveNext
        ; Step 4: the new record goes to the right node if its position is after the last record
        ;         that moved.
RotateLt.RLCheckRt:
        CMP.W     D7,D4
        BLE.S     RotateLt.RLExit               ; the new record is in the left node
        MOVEA.L   A3,A1
        MOVEA.L   A5,A0
        MOVE.W    D5,D0
        MOVE.W    D4,D1
        SUB.W     D7,D1
        SUBQ.W    #1,D1                         ; D1 = index in the right node, without the records that went left
        JSR       InsertRec(PC)                 ; InsertRec gives back A1 and D1 for the caller
        BNE.S     RotateLt.RLDeepShit
        CLR.W     D0
        BRA.S     RotateLt.RLExit1
        ; The nodes are incomplete, thus the system must stop. After _SysError there is no RTS: the
        ; code continues with the result "no error".
RotateLt.RLDeepShit:
        MOVEQ     #dsBadRotate,D0
        _SysError
RotateLt.RLExit:
        CLR.W     D0
        MOVEA.L   A5,A1                         ; the node and the index from step 3
        MOVE.W    D5,D1
RotateLt.RLExit1:
        MOVEM.L   (SP)+,D2-D7/A2-A5
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SplitLt
;
; Adds a record to a full B-tree node when the node at its left is also full or does not exist. It
; makes a new empty node and links it between them. Then it calls RotateLt, which divides the
; records between the new node and the full node. The new node is always at the left of the full
; node.
; In:    A0.L  the new record
;        D0.W  its size in bytes
;        A2.L  the buffer of the left node, 0 = the full node is the first of its level. The routine
;        releases this buffer, but not after an error of AllocNode
;        A3.L  the buffer of the full node, which stays the right node
;        D1.W  the index in the full node where the new record must go
;        A4.L  the BTCB. btcLevel is the level of the full node, and the path table has the number
;        of the full node
;        A6.L  the file system stack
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
        BNE.S     SplitLt.SLExit1
        MOVE.L    D1,D3                         ; D3 = number of the new node
        MOVE.L    A2,D0                         ; is there a left node?
        BEQ.S     SplitLt.SLInit
        ; The left node points forward to the new node. Its buffer is dirty and goes back to the
        ; cache. A bug: if InitNode gives an error after this, the left node points to a node that
        ;        InitNode did not clear.
        MOVE.L    D3,(A2)                       ; ndFlink
        MOVEQ     #kRBdirty,D1
        MOVEA.L   A2,A0
        JSR       RelNode(PC)
        BNE.S     SplitLt.SLExit1
SplitLt.SLInit:
        MOVE.L    D3,D1
        JSR       InitNode(PC)                  ; get a buffer with an empty node
        BNE.S     SplitLt.SLExit1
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
        BNE.S     SplitLt.SLRotate              ; not a leaf
        TST.L     ndBlink(A2)
        BNE.S     SplitLt.SLRotate              ; there is a leaf before it
        MOVE.L    D3,btcFNode(A4)               ; the new node is the first leaf of the tree
SplitLt.SLRotate:
        MOVEA.L   D7,A0
        MOVE.W    D6,D0
        MOVE.W    D5,D1
        JSR       RotateLt(PC)
        BEQ.S     SplitLt.SLExit
        BRA.S     SplitLt.SLExit1               ; D0 = -1, but the new node stays in the chain, without an index record
SplitLt.SLExit:
        CLR.W     D0
        MOVE.L    D3,D2                         ; number of the new node
SplitLt.SLExit1:
        MOVEM.L   (A6)+,D3-D7/A3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TreeSearch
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
; VTREESEARCH
;
; Finds a key in a B-tree. It goes from the root down to a leaf, one node for each level. It writes
; the path into the path table of the B-tree variables. An entry has the number of the node and the
; index of the record that the search followed. VBTINSERT and VBTDELETE use this path to go up.
; In:    A0.L  the key
;        A4.L  the BTCB. btcVarPtr points to the B-tree variables, with the path table at the start
;        A6.L  the file system stack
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
        BRA.S     VTREESEARCH.TSExit
VTREESEARCH.start:
        MOVEQ     #1,D6                         ; the root is level 1
        MOVE.L    btcRoot(A4),D3                ; D3 = the number of the node
        ; One level: get the node and find the key in it.
VTREESEARCH.TSLoop:
        MOVEQ     #0,D1                         ; no flags
        MOVE.L    D3,D2
        JSR       GetNode(PC)
        BNE.S     VTREESEARCH.TSExit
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
        BEQ.S     VTREESEARCH.TSDone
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
        BRA.S     VTREESEARCH.TSLoop
        ; The leaf: here the caller gets the position for a new record, not the index in the path
        ;           table.
VTREESEARCH.TSDone:
        MOVE.W    D6,btcLevel(A4)
        MOVE.W    D4,D1
        MOVE.W    D5,D0
        MOVE.L    D3,D2
VTREESEARCH.TSExit:
        MOVEM.L   (A6)+,D3-D7/A2-A3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; RotRecLt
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
        BEQ.S     RotRecLt.RRLDelete
        MOVEQ     #-1,D0
        BRA.S     RotRecLt.RRLExit
RotRecLt.RRLDelete:
        CLR.W     D1                            ; index 0
        JSR       DeleteRec(PC)
        CLR.W     D0
RotRecLt.RRLExit:
        TST.W     D0
        MOVEM.L   (SP)+,A2-A3                   ; a MOVEM does not change the flags
        RTS
