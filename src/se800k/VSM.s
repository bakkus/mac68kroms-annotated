; VSM.s
; File system: volume space (OS/HFS/VSM.a)
;
; This introduction is about the 2 files VSM.s and FXM.s.
;
; These files give the space of a volume to the files, and find the position of a file on the disk.
; The unit is the allocation block, which has one or more disk blocks of 512 bytes. Its size is in
; vcbAlBlkSiz. Below, a "block" is an allocation block.
;
; All routines here are for HFS. The routines for the space of MFS volumes are in TURBOFS.s, for
; example DAlBlks, GtNxBlk, MFSAlloc and GetFreeBk.
;
; FREE SPACE ON HFS. The volume bitmap has one bit for each block, and 1 = used. The first bit is
; for block 0. The bitmap starts at disk block vcbVBMSt, and each of its disk blocks has 4096 bits.
; It has a different cache from the files, and vcbMAdr is the address of that cache. ReadBM gives 32
; bits of the bitmap, and the bit of the block is the sign bit. NextBit goes to the next bit.
;
; vcbFreeBks is the number of free blocks. If the last unmount of a volume was not correct, the
; mount compares the extents with the bitmap (BLKCHK) and counts the free blocks again (UPDATEFREE).
; MountVolOnce does this in the SE, and VMTCHECK in the Mac II and the Portable.
;
; FREE SPACE ON MFS. The block map is in memory, and vcbMAdr is its address. It has 12 bits for each
; block, and the first block has the number 2. The value is 0 for a free block, and 1 for the last
; block of a file. All other values are the number of the next block of the same file. Thus an MFS
; file is a chain, which starts at fcbSBlk. It has no extents.
;
; EXTENTS. An extent is a group of adjacent blocks: a word with the first block, and a word with the
; number of blocks. An extent record has 3 extents, thus 12 bytes. An extent with 0 blocks is the
; end. The 2 forks of a file have different extents:
;
;     the first record    in the catalog record of the file. For the extents tree and the catalog,
;                         it is in the master directory block (MDB).
;                         A copy is in the FCB (fcbExtRec) while the file is open.
;     more records        in the extents tree, which is a B*-tree.
;
; The extents tree has no records for its own extents. Thus it has at most 3 extents. FXMKeyCmp
; compares the keys of 2 records: first the file number, then the fork, then the block. A key has
; these 8 bytes:
;
;     0    the length of the key, 7
;     1    the fork, 0 = data, $FF = resource
;     2    the file number, a long
;     6    the block in the file where the first extent of the record starts, a word
;
; FROM A POSITION TO A DISK BLOCK. The cache calls Lg2Phys, which goes to MapFBlock for HFS.
;
;     1. XFSearch divides the position by the size of a block. The result is a block of the file.
;     2. XRSearch adds the lengths of the extents in the FCB until the sum is above that number.
;     3. If the block is after these 3 extents, XFSearch looks for it in the extents tree. Usually
;        no record starts at that block. Then the record before that position is the correct one,
;        if it has the same file and fork.
;     4. MapFBlock changes the block to a disk block. Block 0 is at disk block vcbAlBlSt. It also
;        gives the number of adjacent bytes, for a read or write of more than one disk block.
;
; MORE SPACE. _Write, _SetEOF, _Allocate and the B*-tree code call EXTENDFILE.
;
;     1. It uses the blocks that the extents have after the physical end (fcbPLen).
;     2. It calls VSM (VBLKALLOC) for new blocks. VBLKALLOC looks for free blocks from the end of
;        the last extent on, or from vcbAllocPtr if the file is empty. The first try is for one
;        piece. The second try is for smaller pieces, but not if the caller must have one piece.
;     3. If the new blocks are directly after the last extent, that extent becomes longer. If not,
;        they become the next extent. When the record is full, a new one goes into the extents tree.
;     4. It does steps 2 and 3 again until the file has sufficient space.
;
; VBLKALLOC gives full clumps if the free area is large enough. Thus the extents can have blocks
; after the physical end. FClose usually makes them free again.
;
; LESS SPACE. TRUNCATEFILE makes the blocks after a new end free, for _SetEOF and FClose. For
; _SetEOF, it does this only with full extents. For _Delete, FXM (VDEALLOCFILE) does this with all
; blocks of the 2 forks. BLKDEALLOC clears the bits in the bitmap. The data stay on the disk.
;
; After a change of the extents, XFFlush calls BTFlush for the extents tree. If the FCB of the tree
; has the mark for a change, XFFlush also writes the master directory block.
;
; NAMES. A routine such as TRUNCATEFILE only jumps through a vector in the OS trap table, and a
; patch can change the vector. The code is in VTRUNCATEFILE. VSM and FXM are such jumps too. Most
; routines keep their registers and return address on the file system stack (A6), because the stack
; at A7 can change during a disk operation.
;
; WHERE TO START. Read VREADBM, XRSearch, VXFSEARCH and VMAPFBLOCK first, and then VBLKALLOC and
; VEXTENDFILE.
;
; FAULTS. VBLKALLOC has a fault.

;---------------------------------------------------------------------------------------------------
; VSM
;
; Allocates space on an HFS volume, through a vector in the OS trap table. Apple's source calls this
; entry BlkAlloc. VSM is the name of the source file. In the ROM, the vector has the address of
; VBLKALLOC.
;
; Map:   VSM and BLKALLOC
; In:    as VBLKALLOC
; Out:   as VBLKALLOC
; Uses:  D0, D2, D3
; Apple: OS/HFS/VSM.a:129-131
;---------------------------------------------------------------------------------------------------
VSM:
BLKALLOC:
        MOVE.L    JBlkAlloc,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VBLKALLOC
;
; Finds free allocation blocks in the volume bitmap of an HFS volume and marks them as used. In the
; bitmap, the first bit is block 0, and 1 = used. The search starts at a given block, goes to the
; end of the volume, and continues from block 0. If the caller wants one piece, the routine finds an
; area that is sufficient for the full request, or gives dskFulErr. If not, it uses the first free
; block and the free blocks directly after it. The result can then be less than the request, and the
; caller must call again. The routine rounds the request up to full clumps of the file, but it also
; accepts an area that is too small for that.
;
; In:    D2.W  the block where the search starts, or 0 = start at vcbAllocPtr
;        D3.B  bit 0 set = in one piece
;        D4.L  the number of bytes
;        A2.L  the VCB
;        A3.L  the FCB, for its clump size
;        A6.L  the file system stack
; Out:   D0.W, Z  0, dskFulErr, or an error of the disk
;        D2.W  the first block of the area
;        D3.W  the number of blocks, or 0 after dskFulErr
;        vcbFreeBks  less the number of blocks
; Uses:  D0, D2, D3
; Apple: OS/HFS/VSM.a:132-324
;---------------------------------------------------------------------------------------------------
VBLKALLOC:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/D4-A1,-(A6)
        TST.W     vcbFreeBks(A2)
        BEQ.W     VBLKALLOC.bkAllocFull         ; no free block on the volume
        ; D3 has three flags in its low word. Bit 0: in one piece. Bit 7: the search starts at
        ; vcbAllocPtr, so change that pointer at the end. Bit 15: the search went around the end of
        ; the volume. The high word is the start block.
        ANDI.W    #1,D3
        TST.W     D2
        BNE.S     VBLKALLOC.started             ; the caller gave a start block
        MOVE.W    vcbAllocPtr(A2),D2
        BSET      #7,D3
VBLKALLOC.started:
        SWAP      D3
        MOVE.W    D2,D3
        SWAP      D3
        BCLR      #15,D3                        ; not around the end
        ; Get the bitmap at block D2. D0 = 32 bits of the bitmap, turned so that the bit of block D2
        ; is bit 31. D1 = the number of bits from that one to the end of the long. D1 is below 0
        ; after an error.
VBLKALLOC.blkLoop:
        BSR.W     ReadBM
        TST.W     D1
        BMI.W     VBLKALLOC.BkAllocExit         ; D0 = the error
        MOVEA.W   vcbNmAlBlks(A2),A1
        ; Find a free block.
VBLKALLOC.scan:
        CMP.W     A1,D2
        BCS.S     VBLKALLOC.onVolume            ; not at the end of the volume
        ROL.L     D1,D0                         ; turn the long back
        MOVE.L    D0,0(A0,D6.W)
        CLR.W     D2                            ; continue from block 0
        BSR.W     ReadBM
        BSET      #15,D3
        BNE.W     VBLKALLOC.bkAllocFull         ; the second time around: the disk is full
VBLKALLOC.onVolume:
        TST.W     D1
        BMI.W     VBLKALLOC.BkAllocExit
        TST.L     D0
        BPL.S     VBLKALLOC.bkAlFree            ; bit 31 = 0: a free block
        BSR.W     FrBitScan                     ; D2 = the next block to examine, or the end
        BRA.S     VBLKALLOC.scan
VBLKALLOC.bkAlFree:
        SUBA.W    D2,A1                         ; the blocks from here to the end
        BTST      #0,D3
        BEQ.S     VBLKALLOC.bkAllocDoIt         ; not in one piece: use what is here
        ; In one piece: first count the free blocks from here, and do not mark them.
        MOVE.L    D4,-(A6)
        MOVEM.L   D0-D1,-(A6)
        MOVE.L    D4,D0
        MOVE.W    vcbAlBlkSiz+2(A2),D1
        JSR       DivUp(PC)                     ; bytes to blocks, rounded up
        MOVE.L    D0,D4
        MOVEM.L   (A6)+,D0-D1
        CLR.W     D7                            ; free blocks found
VBLKALLOC.count:
        CMP.W     D7,D4
        BLS.S     VBLKALLOC.fits                ; the area is large enough
        CMP.W     A1,D7
        BEQ.S     VBLKALLOC.tooSmall            ; the end of the volume
        TST.L     D0
        BMI.S     VBLKALLOC.tooSmall            ; a used block: the area is too small
        ADDQ.W    #1,D7
        BSR.W     NextBit
        TST.W     D1
        ; A bug: D4 stays on the A6 stack here. Thus .BkAllocExit reads each register
        ; from an incorrect position. The A1 of the caller becomes the return address. For
        ; VEXTENDFILE, A1 is the address of an extent record.
        BMI.W     VBLKALLOC.BkAllocExit
        BRA.S     VBLKALLOC.count
        ; The area is too small. Continue after it, until the search is again at its start.
VBLKALLOC.tooSmall:
        MOVE.L    (A6)+,D4
        ADD.W     D7,D2
        CMP.W     A1,D7
        BCS.S     VBLKALLOC.again               ; not at the end of the volume
        BTST      #$F,D3
        BNE.S     VBLKALLOC.giveUp              ; the second time around: give up
        BSET      #$F,D3
        CLR.W     D2                            ; continue from block 0
VBLKALLOC.again:
        BTST      #$F,D3
        BEQ.W     VBLKALLOC.blkLoop             ; not around the end: look more
        SWAP      D3                            ; the start block
        CMP.W     D2,D3
        BLS.S     VBLKALLOC.giveUp              ; again at the start: give up
        SWAP      D3
        BRA.W     VBLKALLOC.blkLoop
VBLKALLOC.giveUp:
        ROL.L     D1,D0                         ; turn the long back
        MOVE.L    D0,0(A0,D6.W)
        BRA.W     VBLKALLOC.bkAllocFull
        ; The area is large enough. The count moved the position in the bitmap, so go back to block
        ; D2.
VBLKALLOC.fits:
        MOVE.L    (A6)+,D4
        ROL.L     D1,D0
        MOVE.L    D0,0(A0,D6.W)
        BSR.W     ReadBM
        TST.W     D1
        BMI.W     VBLKALLOC.BkAllocExit
        ; Round the request up to full clumps, and mark blocks until a condition below stops the
        ; loop.
VBLKALLOC.bkAllocDoIt:
        MOVEM.L   D0-D1,-(A6)
        MOVE.L    D4,D0
        MOVE.L    fcbClmpSize(A3),D1
        JSR       RoundAlloc(PC)
        MOVE.L    D0,D4
        MOVEM.L   (A6)+,D0-D1
        MOVEQ     #0,D7                         ; blocks marked
VBLKALLOC.mark:
        TST.W     D4
        BEQ.S     VBLKALLOC.BkAllocOK           ; sufficient
        CMP.W     A1,D7
        BCC.S     VBLKALLOC.BkAllocOK           ; the end of the volume
        TST.L     D0
        BMI.S     VBLKALLOC.BkAllocOK           ; a used block
        TST.W     vcbFreeBks(A2)
        BEQ.S     VBLKALLOC.BkAllocOK           ; the count says that the volume is full
        SUBQ.W    #1,vcbFreeBks(A2)
        JSR       MarkVCB(PC)
        BSET      #31,D0                        ; 1 = used
        ADDQ.W    #1,D7
        SUBQ.W    #1,D4
        JSR       MarkBlock(PC)                 ; the cache must write this bitmap block
        BSR.W     NextBit
        TST.W     D1
        BGE.S     VBLKALLOC.mark                ; no error from the disk
        BRA.S     VBLKALLOC.BkAllocExit
        ; The next search starts at this area and not after it. The 1994 source gives the cause. A
        ; close or a SetEOF can free the last part of the area. The next file can then use that
        ; part.
VBLKALLOC.BkAllocOK:
        BTST      #7,D3
        BEQ.S     VBLKALLOC.store               ; the caller gave a start block
        MOVE.W    D2,D4
        CMP.W     vcbNmAlBlks(A2),D4
        BCS.S     VBLKALLOC.setPtr
        CLR.W     D4
VBLKALLOC.setPtr:
        MOVE.W    D4,vcbAllocPtr(A2)
VBLKALLOC.store:
        ROL.L     D1,D0                         ; turn the long back
        MOVE.L    D0,0(A0,D6.W)
        JSR       MarkBlock(PC)
        MOVE.L    D7,D3                         ; the number of blocks
        MOVEQ     #0,D0
VBLKALLOC.BkAllocExit:
        MOVEM.L   (A6)+,D1/D4-A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS
VBLKALLOC.bkAllocFull:
        MOVEQ     #0,D3
        MOVEQ     #dskFulErr,D0
        BRA.S     VBLKALLOC.BkAllocExit

;---------------------------------------------------------------------------------------------------
; BLKDEALLOC
;
; Frees allocation blocks of an HFS volume, through a vector in the OS trap table. In the ROM, the
; vector has the address of VBLKDEALLOC.
;
; In:    as VBLKDEALLOC
; Out:   as VBLKDEALLOC
; Uses:  D0
; Apple: OS/HFS/VSM.a:358-360
;---------------------------------------------------------------------------------------------------
BLKDEALLOC:
        MOVE.L    JBlkDeAlloc,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VBLKDEALLOC
;
; Clears the bits of adjacent allocation blocks in the volume bitmap of an HFS volume. The routine
; does not test the bits first. If a block was free before the call, the number of free blocks in
; the VCB becomes too large.
;
; In:    D2.W  the first block
;        D3.W  the number of blocks
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        vcbFreeBks  plus the number of blocks
; Uses:  D0
; Apple: OS/HFS/VSM.a:361-395
;---------------------------------------------------------------------------------------------------
VBLKDEALLOC:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D6/A0,-(A6)
        MOVEQ     #0,D0
        TST.W     D3
        BEQ.S     VBLKDEALLOC.exit              ; no blocks
        BSR.W     ReadBM                        ; the bit of block D2 = bit 31 of D0
VBLKDEALLOC.next:
        TST.W     D1
        BMI.S     VBLKDEALLOC.exit              ; an error of the disk: D0 has it
        BCLR      #31,D0                        ; 0 = free
        JSR       MarkBlock(PC)                 ; the cache must write this bitmap block
        ADDQ.W    #1,vcbFreeBks(A2)
        JSR       MarkVCB(PC)
        SUBQ.W    #1,D3
        BEQ.S     VBLKDEALLOC.store
        BSR.W     NextBit
        BRA.S     VBLKDEALLOC.next
VBLKDEALLOC.store:
        ROL.L     D1,D0                         ; turn the long back
        MOVE.L    D0,0(A0,D6.W)
        MOVEQ     #0,D0
VBLKDEALLOC.exit:
        MOVEM.L   (A6)+,D1-D6/A0
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; BLKCHK
;
; Makes sure that the bitmap of an HFS volume shows the blocks of an extent record as used. It sets
; each bit that is 0. The mount of a volume uses it if the last unmount was not correct and the
; volume has no lock. VBLKALLOC can give a block with a bit of 0 to a second file.
;
; In:    A0.L  the extent record: 3 extents
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.L, Z  0 = all bits were correct, -1 = the routine set one or more bits, or an error of
;        the disk
;        A0.L  the bitmap block in the cache, or the extent record if it has no blocks
; Uses:  D0, A0
; Apple: OS/HFS/VSM.a:430-470
;---------------------------------------------------------------------------------------------------
BLKCHK:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D7/A1,-(A6)
        MOVEA.L   A0,A1
        MOVEQ     #0,D3                         ; no bits changed
        MOVEQ     #0,D7
BLKCHK.extent:
        MOVE.W    xdrStABN(A1,D7.W),D2
        MOVEQ     #0,D4
        MOVE.W    xdrNumABlks(A1,D7.W),D4
        BEQ.S     BLKCHK.result                 ; an empty extent: the end
        BSR.S     ReadBM                        ; the bit of block D2 = bit 31 of D0
        BRA.S     BLKCHK.test                   ; the DBF counts first
BLKCHK.block:
        BSET      #31,D0
        BNE.S     BLKCHK.next                   ; the bit was correct
        MOVEQ     #-1,D3                        ; the bitmap was wrong
        JSR       MarkBlock(PC)
BLKCHK.next:
        ADDQ.W    #1,D2
        ROL.L     #1,D0
        SUBQ.W    #1,D1
        BGT.S     BLKCHK.test                   ; more bits in this long
        TST.W     D4
        BEQ.S     BLKCHK.store                  ; no more blocks: the long is back in position
        BSR.W     NextWord                      ; the next long of the bitmap
BLKCHK.test:
        TST.W     D1
        BMI.S     BLKCHK.exit                   ; an error of the disk: D0 has it
        DBF       D4,BLKCHK.block
        ROL.L     D1,D0                         ; turn the long back
BLKCHK.store:
        MOVE.L    D0,0(A0,D6.W)
        ADDQ.W    #lenExt,D7
        CMPI.W    #lenxdr,D7
        BCS.S     BLKCHK.extent
BLKCHK.result:
        MOVE.L    D3,D0
BLKCHK.exit:
        MOVEM.L   (A6)+,D1-D7/A1
        MOVE.L    (A6)+,-(SP)
        TST.L     D0
        RTS

;---------------------------------------------------------------------------------------------------
; UPDATEFREE
;
; Counts the free allocation blocks in the bitmap of an HFS volume and writes the number into the
; VCB. The mount of a volume uses it if the last unmount was not correct. After an error of the disk,
; the number in the VCB does not change, and the caller does not get the error.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
; Out:   vcbFreeBks  the number of free blocks
; Uses:  none
; Apple: OS/HFS/VSM.a:497-520
;---------------------------------------------------------------------------------------------------
UPDATEFREE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D0-D6/A0-A1,-(A6)
        MOVEQ     #0,D4                         ; free blocks
        MOVEQ     #0,D2                         ; start at block 0
        BSR.S     ReadBM
        MOVE.W    vcbNmAlBlks(A2),D2            ; blocks to examine
UPDATEFREE.test:
        TST.W     D1
        BMI.S     UPDATEFREE.exit               ; an error of the disk
        TST.L     D0
        BMI.S     UPDATEFREE.used               ; a used block
        ADDQ.W    #1,D4
UPDATEFREE.used:
        SUBQ.W    #1,D2
        BEQ.S     UPDATEFREE.done
        BSR.S     NextBit
        BRA.S     UPDATEFREE.test
UPDATEFREE.done:
        MOVE.W    D4,vcbFreeBks(A2)
UPDATEFREE.exit:
        MOVEM.L   (A6)+,D0-D6/A0-A1
        MOVE.L    (A6)+,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ReadBM
;
; Gets the bit of an allocation block from the volume bitmap, through a vector in the OS trap table.
; In the ROM, the vector has the address of VREADBM.
;
; In:    as VREADBM
; Out:   as VREADBM
; Uses:  D0, D1, D5, D6, A0
; Name:  Apple, VSM.a:550
; Apple: OS/HFS/VSM.a:550-552
;---------------------------------------------------------------------------------------------------
ReadBM:
        MOVE.L    JReadBM,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VREADBM
;
; Starts work in the volume bitmap at a given allocation block. It gives 32 bits of the bitmap, and
; turns them so that the wanted bit is the sign bit. The caller can then test the bit with TST.L or
; BMI, and go to the next bit with NextBit. Before the caller stores the long again, it must turn it
; back with ROL.L D1.
;
; In:    D2.W  the allocation block
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.L  the 32 bits, or the error code
;        D1.W  the number of bits from the wanted one to the end of the long (1-32), or -1 after an
;        error
;        D5.W  the number of the bitmap block
;        D6.W  the offset of the long in it
;        A0.L  the bitmap block in the cache
; Uses:  D0, D1, D5, D6, A0
; Apple: OS/HFS/VSM.a:553-576
;---------------------------------------------------------------------------------------------------
VREADBM:
        MOVE.L    (SP)+,-(A6)
        MOVE.W    D2,D5
        LSR.W     #8,D5                         ; 4096 bits in a block
        LSR.W     #4,D5
        MOVE.W    D2,D6
        ANDI.W    #$FE0,D6                      ; the bits 5-11 select the long
        LSR.W     #3,D6                         ; the offset of the long in bytes
        MOVE.W    D2,D1
        ANDI.W    #$1F,D1                       ; the bit in the long, from the left
        BSR.S     GetBMBlk
        BEQ.S     VREADBM.read
        MOVEQ     #-1,D1                        ; an error: D0 has it
        BRA.S     VREADBM.exit
VREADBM.read:
        MOVE.L    0(A0,D6.W),D0
        ROL.L     D1,D0
        NEG.W     D1
        ADDI.W    #32,D1
VREADBM.exit:
        MOVE.L    (A6)+,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; NextBit
;
; Goes to the next bit of the volume bitmap. After the last bit of a long, it stores the long and
; gets the next one.
;
; In:    D0, D1, D5, D6, A0  the position in the bitmap, from VREADBM
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0, D1, D5, D6, A0  the new position. D1 is -1 after an error, and D0 has the error code
; Uses:  D0, D1, D5, D6, A0
; Apple: OS/HFS/VSM.a:598-604
;---------------------------------------------------------------------------------------------------
NextBit:
        MOVE.L    (SP)+,-(A6)
        ROL.L     #1,D0
        SUBQ.W    #1,D1
        BNE.S     NxtBitRTS                     ; more bits in this long
        BSR.S     NextWord
NxtBitRTS:
        MOVE.L    (A6)+,-(SP)                   ; FrBitScan also ends here
        RTS

;---------------------------------------------------------------------------------------------------
; FrBitScan
;
; Helps VBLKALLOC to find a free block. It goes to the next bit, and then jumps over full longs that
; have only used blocks. The caller examines the other longs bit by bit.
;
; In:    D0, D1, D5, D6, A0  the position in the bitmap, from VREADBM
;        D2.W  the allocation block of that position
;        A1.W  the number of allocation blocks of the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0, D1, D5, D6, A0  the new position. D1 is -1 after an error, and D0 has the error code
;        D2.W  the allocation block of the new position
; Uses:  D0-D2, D5, D6, A0
; Apple: OS/HFS/VSM.a:608-620
;---------------------------------------------------------------------------------------------------
FrBitScan:
        MOVE.L    (SP)+,-(A6)
        ADDQ.W    #1,D2
        BSR.S     NextBit
FrBitScan.test:
        CMP.L     MinusOne,D0                   ; MinusOne = $FFFFFFFF: 32 used blocks
        BNE.S     NxtBitRTS                     ; a free block is in this long
        ADD.W     D1,D2                         ; jump over the remainder of the long
        CMP.W     A1,D2
        BCC.S     FrBitScan.atEnd               ; that is after the end of the volume
        BSR.S     NextWord
        BRA.S     FrBitScan.test
        ; The last long of the volume. Go back, so that the caller finds the end bit by bit.
FrBitScan.atEnd:
        SUB.W     D1,D2
        BRA.S     NxtBitRTS

;---------------------------------------------------------------------------------------------------
; NextWord
;
; Stores the current long of the volume bitmap and gets the next one, from the next bitmap block if
; necessary. It does not tell the cache that the block changed. A caller that changes a bit must
; call MarkBlock.
;
; In:    D0.L  the current long, turned back to its position
;        D5.W, D6.W, A0  the position in the bitmap, from VREADBM
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.L  the next long, or the error code
;        D1.W  32, or -1 after an error
;        D5, D6, A0  the new position
; Uses:  D0, D1, D5, D6, A0
; Name:  Apple, VSM.a:650
; Apple: OS/HFS/VSM.a:650-672
;---------------------------------------------------------------------------------------------------
NextWord:
        MOVE.L    (SP)+,-(A6)
        MOVE.L    D0,0(A0,D6.W)
        ADDQ.W    #4,D6
        CMPI.W    #512,D6
        BCS.S     NextWord.nwGetLong            ; the same bitmap block
        ADDQ.W    #1,D5
        BSR.S     GetBMBlk
        BEQ.S     NextWord.nwRstIndex
        MOVEQ     #-1,D1                        ; an error: D0 has it
        BRA.S     NextWord.nwExit
NextWord.nwRstIndex:
        CLR.W     D6                            ; a new block of the bitmap
NextWord.nwGetLong:
        MOVE.L    0(A0,D6.W),D0
        MOVEQ     #32,D1
NextWord.nwExit:
        MOVE.L    (A6)+,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; GetBMBlk
;
; Gets a block of the volume bitmap through the bitmap cache, which all HFS volumes use. The cache
; does not keep the buffer locked. In the VCB of an HFS volume, vcbMAdr is the address of this cache.
; For an MFS volume, the same field is the address of the block map in memory.
;
; In:    D5.W  the number of the bitmap block, from 0
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A0.L  the bitmap block in the cache
; Uses:  D0, A0
; Apple: OS/HFS/VSM.a:695-710
;---------------------------------------------------------------------------------------------------
GetBMBlk:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D2/A1-A2,-(A6)
        MOVE.W    vcbVRefNum(A2),D0             ; below 0: a block of the volume, not of a file
        MOVEQ     #0,D2
        MOVE.W    vcbVBMSt(A2),D2
        ADD.W     D5,D2
        MOVEA.L   vcbMAdr(A2),A1
        MOVEQ     #kGBrelease,D1
        JSR       GetBlock(PC)
        MOVEM.L   (A6)+,D1-D2/A1-A2
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS
