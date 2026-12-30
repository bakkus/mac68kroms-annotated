; BTALLOC.s
; File system: used and free nodes of a B*-tree (OS/HFS/BTALLOC.a)
; $00DD62-$00E092
;
; The start of BTSVCS.s also tells about this file.
;
; FAULTS. VEXTBTFILE has faults.

;---------------------------------------------------------------------------------------------------
; AllocNode                                                                                 $00DD62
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
; VALLOCNODE                                                                                $00DD68
;
; Finds a free node in a B-tree file and marks it as used. The B-tree has its own map: one bit for
; each node, 1 = used. The first part of the map is in the header node. If the file is large, more
; parts are in map nodes, which are a chain.
;
; In:    A4.L  BTCB
;        A6.L  the file system stack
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
VALLOCNODE.ANGetMap:
        BSR.W     GetMap                        ; A1 = the next part of the map, D1 = its size in bytes
        BEQ.S     VALLOCNODE.ANSearch
        CMPI.W    #btnotfound,D0
        BNE.S     VALLOCNODE.ANExit1            ; an error of GetNode
        MOVEQ     #btnospace,D0                 ; no more parts
        BRA.S     VALLOCNODE.ANExit1
        ; Look at 32 nodes at a time. The size of each part is a multiple of 4 bytes.
VALLOCNODE.ANSearch:
        MOVE.W    D1,D2
        LSR.W     #2,D2
        SUBQ.W    #1,D2
        MOVEA.L   A1,A0
VALLOCNODE.nextLong:
        MOVE.L    (A0)+,D0
        CMPI.L    #-1,D0                        ; is a bit 0?
        BNE.S     VALLOCNODE.ANFound
        DBF       D2,VALLOCNODE.nextLong
        EXT.L     D1                            ; go to the next part:
        LSL.L     #3,D1                         ; 8 nodes for each byte
        ADD.L     D1,D4
        BRA.S     VALLOCNODE.ANGetMap
VALLOCNODE.ANFound:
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
        BGT.S     VALLOCNODE.ANAlloc
        BSR.W     RelMap
        MOVEQ     #btnospace,D0                 ; the bit is after the last node: the file is full
        BRA.S     VALLOCNODE.ANExit1
VALLOCNODE.ANAlloc:
        MOVE.L    D3,(A3)
        MOVEA.L   A2,A0                         ; the map node changed
        JSR       MarkBlock(PC)
        SUBQ.L    #1,btcFree(A4)
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.W     D0
        BSR.W     RelMap                        ; D0 = the result
VALLOCNODE.ANExit1:
        MOVEM.L   (A6)+,D2-D4/A2-A3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; EXTBTFILE                                                                                 $00DDF8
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
; VEXTBTFILE                                                                                $00DDFE
;
; Makes a B-tree file larger by one clump, the unit of fcbClmpSize. If the disk has less space, a
; smaller part is sufficient. If the map of the B-tree has less bits than necessary, the first new
; node becomes a map node. At the end the routine writes the new size also into the alternate MDB,
; the copy near the end of the disk.
;
; In:    A4.L  BTCB
;        A6.L  the file system stack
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
        BEQ.S     VEXTBTFILE.EFCalRange
        CMPI.W    #-$22,D0                      ; dskFulErr
        ; A bug: the file can have a part of the space here, but btcNNodes stays. The disk does not
        ; mount again. A disk with many small free parts can cause it: the extents tree cannot
        ; have more than 3 extents.
        BNE.W     VEXTBTFILE.EFExit1            ; a different error
        TST.L     D6                            ; did it get a part of the space?
        BEQ.W     VEXTBTFILE.EFExit1            ; no
        ; Step 2: D3 and D4 = the first new node, D5 and D6 = the last new node.
VEXTBTFILE.EFCalRange:
        MOVE.L    btcNNodes(A4),D3
        MOVE.L    D3,D4
        MOVE.L    fcbPLen(A1,D1.W),D5
        ; A bug: DIVU overflows if the file has 65536 nodes (32 MB) or more. D5 then keeps the size
        ; of the file, and btcNNodes becomes the low word of that size. The step from 65535
        ; to 65538 nodes gives 1024.
        DIVU.W    btcNodeSize(A4),D5
        SWAP      D5                            ; clear the remainder
        CLR.W     D5
        SWAP      D5
        MOVE.L    D5,btcNNodes(A4)
        SUBQ.L    #1,D5
        MOVE.L    D5,D6
        ; Step 3: find the part of the map that has the bit of the last new node. After each part,
        ; D3 and D5 are relative to the start of the next part.
        ; A fault: an error in step 3 or 4 goes to the exit before the code sets btcDirty. The
        ; header on the disk can then keep the old number of nodes, and VBTOPEN refuses the tree.
        SUBA.L    A2,A2                         ; start with the header node
VEXTBTFILE.EFGetMap:
        BSR.W     GetMap                        ; A1 = the next part of the map, D1 = its size in bytes
        BNE.W     VEXTBTFILE.EFExit1
        EXT.L     D1                            ; 8 nodes for each byte
        LSL.L     #3,D1
        SUB.L     D1,D3
        SUB.L     D1,D5
        BGE.S     VEXTBTFILE.more               ; the last node is after this part
        SUBQ.L    #1,D4                         ; the map is sufficient. All new nodes are free: D6 - D4 must include the first one
        BRA.S     VEXTBTFILE.EFUpdFree
VEXTBTFILE.more:
        TST.L     (A2)                          ; ndFLink: is there one more map node?
        BNE.S     VEXTBTFILE.EFGetMap
        ; Step 4: the map is too short. Node D4 becomes the new map node. It must have the mark
        ; "used" in the map.
        ; A bug: the routine makes one map node only. If more than 3936 nodes are after the
        ; previous end of the map, the last ones have no bit.
VEXTBTFILE.EFAddMap:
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
        BNE.S     VEXTBTFILE.EFExit1
VEXTBTFILE.EFNewMap:
        MOVE.L    D4,D1
        JSR       InitNode(PC)                  ; A0 = a clean node in the cache
        BNE.S     VEXTBTFILE.EFExit1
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
VEXTBTFILE.EFUpdFree:
        SUB.L     D4,D6
        ADD.L     D6,btcFree(A4)
        BSET      #btcDirty,(A4)                ; BTFlush must write the header
        CLR.B     D0                            ; no effect: RelMap replaces D0
        BSR.W     RelMap                        ; D0 = the result
        ST        CacheFlag                     ; FlushCache must write all changed blocks the next time
        BSR.W     UpdAltMDB                     ; does not change D0
VEXTBTFILE.EFExit1:
        MOVEM.L   (A6)+,D2-D6/A2
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FREENODE                                                                                  $00DEE6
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
; VFREENODE                                                                                 $00DEEC
;
; Marks a node of a B-tree file as free: it clears the bit of the node in the map. The file keeps
; its size.
;
; In:    D1.L  number of the node
;        A4.L  BTCB
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) if the map has no bit for
;              this node, or an error of GetNode
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/BTALLOC.a:398-444
;---------------------------------------------------------------------------------------------------
VFREENODE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D2-D3/A2,-(A6)
        MOVE.L    D1,D3                         ; D3 = node number
        SUBA.L    A2,A2                         ; start with the header node
VFREENODE.FNGetMap:
        BSR.S     GetMap                        ; A1 = the next part of the map, D1 = its size in bytes
        BNE.S     VFREENODE.FNExit1
        EXT.L     D1                            ; 8 nodes for each byte
        LSL.L     #3,D1
        SUB.L     D1,D3                         ; D3 = the number relative to the next part
        BGE.S     VFREENODE.FNGetMap            ; not in this part
VFREENODE.FNFound:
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
VFREENODE.FNExit1:
        MOVEM.L   (A6)+,D2-D3/A2
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetMap                                                                                    $00DF34
;
; Gets the next part of the map of a B-tree file, and releases the node of the part before it. The
; first part is record 2 of the header node. All other parts are record 0 of a map node.
;
; In:    A2.L  node of the last part, or 0 = get the first part
;        A4.L  BTCB
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: btnotfound($20) after the last part, or an
;              error of GetNode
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
        BEQ.S     GetMap.GMGetNode
        MOVE.L    (A2),D2                       ; ndFLink, the next map node
        BSR.S     RelMap                        ; also sets A2 to 0
        BNE.S     GetMap.GMExit
        TST.L     D2                            ; is there one?
        BNE.S     GetMap.GMGetNode
        MOVEQ     #btnotfound,D0
        BRA.S     GetMap.GMExit
GetMap.GMGetNode:
        MOVEQ     #0,D1                         ; no options
        JSR       GetNode(PC)
        BNE.S     GetMap.GMExit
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
GetMap.GMExit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; RelMap                                                                                    $00DF7E
;
; Releases the node that GetMap gave. A change stays in the cache, because the caller uses MarkBlock
; for it.
;
; In:    A2.L  node, or 0
;        A6.L  the file system stack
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
; UpdAltMDB                                                                                 $00DF98
;
; Brings the copy of the MDB on the disk to date, after a B-tree file became larger. It only jumps
; through the vector JUpdAltMDB, and a patch can thus replace VUPDALTMDB.
;
; In:    as VUPDALTMDB
; Out:   none
; Uses:  none
; Name:  Apple, BTALLOC.a:586
; Apple: OS/HFS/BTALLOC.a:586-588
;---------------------------------------------------------------------------------------------------
UpdAltMDB:
        MOVE.L    JUpdAltMDB,-(SP)
        RTS                                     ; jumps there

;---------------------------------------------------------------------------------------------------
; VUPDALTMDB                                                                                $00DF9E
;
; Writes the new size and the first extents of a B-tree file into the alternate MDB. This is a copy
; of the MDB in the block before the last block of the disk. Apple added this for the Scavenger, a
; program that repairs disks (BTALLOC.a:31). The caller does not see an error.
;
; The routine needs the size of the disk. For a floppy disk, it asks the driver .Sony for the list
; of formats, which tells the format of the disk in the drive. The SE only knows disks of 400K and
; 800K here, thus its number is wrong for a disk of 720K or 1440K.
;
; In:    A4.L  BTCB of the extents file or of the catalog
;        A6.L  the file system stack
; Out:   none
; Uses:  none
; Apple: OS/HFS/BTALLOC.a:589-747
;---------------------------------------------------------------------------------------------------
VUPDALTMDB:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D0-D2/A0-A3/A5,-(A6)
        MOVE.W    btcRefNum(A4),D1
        MOVEA.L   FCBSPtr,A5
        LEA       0(A5,D1.W),A5                 ; A5 = FCB
        MOVEA.L   fcbVPtr(A5),A2                ; A2 = VCB
        MOVE.W    vcbDrvNum(A2),D2
        JSR       FindDrive(PC)                 ; A3 = drive queue element
        BNE.W     VUPDALTMDB.uaExit             ; no such drive
        ; Find the size of the disk in blocks.
        MOVEM.L   D0-D1/A0/A2,-(SP)
        SUBA.W    #$80,SP                       ; space for 16 formats of 8 bytes
        MOVEA.L   SP,A2
        MOVEQ     #ioQElSize/2-1,D0             ; a parameter block, all zero
VUPDALTMDB.clear:
        CLR.W     -(SP)
        DBF       D0,VUPDALTMDB.clear
        MOVEA.L   SP,A0
        MOVEQ     #0,D2
        MOVE.W    dQDrvSz(A3),D2                ; the size, for all disks but floppy disks
        CMPI.W    #dskRfN,dQRefNum(A3)          ; is it a drive of .Sony?
        BNE.S     VUPDALTMDB.ckVersn            ; no: other drivers can have errors in their _Status calls (BTALLOC.a:642-646)
        MOVE.W    dQDrive(A3),ioVRefNum(A0)
        MOVE.W    dQRefNum(A3),ioRefNum(A0)
        MOVE.W    #6,csCode(A0)                 ; 6: give the list of formats
        MOVE.W    #$10,csParam(A0)              ; the maximum number of formats
        MOVE.L    A2,csParam+2(A0)              ; where to put them
        _Status
        BNE.S     VUPDALTMDB.guessiz            ; an error: guess the size
        MOVE.W    csParam(A0),D0                ; the number of formats
        BEQ.S     VUPDALTMDB.guessiz            ; none: guess the size
        SUBQ.W    #1,D0
VUPDALTMDB.nextFormat:
        BTST      #6,4(A2)                      ; bit 6 of the flags: the format of the disk that is in the drive
        BNE.S     VUPDALTMDB.thisFormat         ; found
        ADDQ.W    #8,A2                         ; the next format
        DBF       D0,VUPDALTMDB.nextFormat
        BRA.S     VUPDALTMDB.guessiz            ; no entry has the bit: guess the size
VUPDALTMDB.thisFormat:
        MOVE.L    (A2),D2                       ; its number of blocks
        BRA.S     VUPDALTMDB.GVSzExit
VUPDALTMDB.guessiz:
        MOVE.W    #800,D2                       ; 400K: 800 blocks
        TST.B     dQDrvSz(A3)                   ; the disk has two sides? The .Sony driver keeps this byte in the element
        BEQ.S     VUPDALTMDB.ckVersn
        ADD.L     D2,D2                         ; 800K: 1600 blocks
VUPDALTMDB.ckVersn:
        TST.W     qType(A3)                     ; does the element have a size of 32 bits?
        BEQ.S     VUPDALTMDB.GVSzExit
        MOVE.L    dQDrvSz(A3),D2                ; yes: the low word is first
        SWAP      D2
VUPDALTMDB.GVSzExit:
        ADDA.W    #ioQElSize+128,SP             ; release the parameter block and the list
        MOVEM.L   (SP)+,D0-D1/A0/A2
        SUBQ.L    #2,D2                         ; the block before the last, with all 32 bits
        ; Read the copy. The buffer is in the cache of the B-trees.
        MOVE.W    vcbVRefNum(A2),D0             ; a block of the volume, not of a file
        MOVEQ     #kGBRead,D1                   ; always read it from the disk
        MOVEA.L   btcCQPtr(A4),A1
        JSR       GetBlock(PC)
        BNE.S     VUPDALTMDB.uaExit
        MOVEQ     #kRBtrash,D1                  ; if this is not an MDB, do not keep the block
        CMPI.W    #'BD',(A0)                    ; drSigWord of an HFS volume
        BNE.S     VUPDALTMDB.uaRelBlk
VUPDALTMDB.uaUpdate:
        LEA       drCTFlSize(A0),A3
        MOVEQ     #fsCTCNID,D0
        CMP.L     (A5),D0                       ; fcbFlNm: is it the catalog?
        BEQ.S     VUPDALTMDB.copy
        MOVEQ     #fsXTCNID,D0
        CMP.L     (A5),D0
        BNE.S     VUPDALTMDB.uaRelBlk           ; it is also not the extents file
        LEA       drXTFlSize(A0),A3
VUPDALTMDB.copy:
        MOVE.L    fcbPLen(A5),(A3)+             ; the size. The extents are after it
        MOVEQ     #2,D0                         ; 3 extents of 4 bytes
        LEA       fcbExtRec(A5),A1
VUPDALTMDB.nextExt:
        MOVE.L    (A1)+,(A3)+
        DBF       D0,VUPDALTMDB.nextExt
        MOVE.L    Time,drLsMod(A0)
        MOVEQ     #kRBwrite,D1                  ; write the block immediately
VUPDALTMDB.uaRelBlk:
        JSR       RelBlock(PC)
VUPDALTMDB.uaExit:
        MOVEM.L   (A6)+,D0-D2/A0-A3/A5          ; D0 is again the value from the caller
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS
