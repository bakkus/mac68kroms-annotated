; 007262-Extents.s
; File system: volume space and file extents (OS/HFS/VSM.a, FXM.a)
; $007262-$007B12
;
; This module gives the space of a volume to the files, and finds the position of a file on the
; disk. The unit is the allocation block, which has one or more disk blocks of 512 bytes. Its size
; is in vcbAlBlkSiz. Below, a "block" is an allocation block.
;
; Only the first routine, DAlBlks, is for MFS volumes. The other MFS routines for the space are in
; 006968-TFSRFN.s, for example GtNxBlk, MFSAlloc and GetFreeBk. All other routines here are for HFS.
;
; FREE SPACE ON HFS. The volume bitmap has one bit for each block, and 1 = used. The first bit is
; for block 0. The bitmap starts at disk block vcbVBMSt, and each of its disk blocks has 4096 bits.
; It has a different cache from the files, and vcbMAdr is the address of that cache. ReadBM gives 32
; bits of the bitmap, and the bit of the block is the sign bit. NextBit goes to the next bit.
;
; vcbFreeBks is the number of free blocks. If the last unmount of a volume was not correct,
; MountVolOnce compares the extents with the bitmap (BLKCHK). Then it counts the free blocks again
; (UPDATEFREE).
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
; NAMES. A routine such as TRUNCATEFILE only jumps through a vector in the OS trap table, and a
; patch can change the vector. The code is in VTRUNCATEFILE. VSM and FXM are such jumps too. Most
; routines keep their registers and return address on the file system stack (A6), because the stack
; at A7 can change during a disk operation.
;
; WHERE TO START. Read VREADBM, XRSearch, VXFSEARCH and VMAPFBLOCK first, and then VBLKALLOC and
; VEXTENDFILE.
;
; FAULTS. VBLKALLOC, VEXTENDFILE and VMAPFBLOCK have faults.

;---------------------------------------------------------------------------------------------------
; DAlBlks                                                                                   $007262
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
        BEQ.S     DAlBlks.exit                  ; a file with no blocks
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
DAlBlks.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; VSM                                                                                       $007282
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
; VBLKALLOC                                                                                 $007288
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
        BEQ.W     VBLKALLOC.full                ; no free block on the volume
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
VBLKALLOC.look:
        BSR.W     ReadBM
        TST.W     D1
        BMI.W     VBLKALLOC.exit                ; D0 = the error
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
        BNE.W     VBLKALLOC.full                ; the second time around: the disk is full
VBLKALLOC.onVolume:
        TST.W     D1
        BMI.W     VBLKALLOC.exit
        TST.L     D0
        BPL.S     VBLKALLOC.free                ; bit 31 = 0: a free block
        BSR.W     FrBitScan                     ; D2 = the next block to examine, or the end
        BRA.S     VBLKALLOC.scan
VBLKALLOC.free:
        SUBA.W    D2,A1                         ; the blocks from here to the end
        BTST      #0,D3
        BEQ.S     VBLKALLOC.allocate            ; not in one piece: use what is here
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
        ; A bug: D4 stays on the A6 stack here. Thus .exit reads each register from an
        ; incorrect position. The A1 of the caller becomes the return address. For VEXTENDFILE, A1 is
        ; the address of an extent record.
        BMI.W     VBLKALLOC.exit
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
        BEQ.W     VBLKALLOC.look                ; not around the end: look more
        SWAP      D3                            ; the start block
        CMP.W     D2,D3
        BLS.S     VBLKALLOC.giveUp              ; again at the start: give up
        SWAP      D3
        BRA.W     VBLKALLOC.look
VBLKALLOC.giveUp:
        ROL.L     D1,D0                         ; turn the long back
        MOVE.L    D0,0(A0,D6.W)
        BRA.W     VBLKALLOC.full
        ; The area is large enough. The count moved the position in the bitmap, so go back to block
        ; D2.
VBLKALLOC.fits:
        MOVE.L    (A6)+,D4
        ROL.L     D1,D0
        MOVE.L    D0,0(A0,D6.W)
        BSR.W     ReadBM
        TST.W     D1
        BMI.W     VBLKALLOC.exit
        ; Round the request up to full clumps, and mark blocks until a condition below stops the
        ; loop.
VBLKALLOC.allocate:
        MOVEM.L   D0-D1,-(A6)
        MOVE.L    D4,D0
        MOVE.L    fcbClmpSize(A3),D1
        JSR       RoundAlloc(PC)
        MOVE.L    D0,D4
        MOVEM.L   (A6)+,D0-D1
        MOVEQ     #0,D7                         ; blocks marked
VBLKALLOC.mark:
        TST.W     D4
        BEQ.S     VBLKALLOC.done                ; sufficient
        CMP.W     A1,D7
        BCC.S     VBLKALLOC.done                ; the end of the volume
        TST.L     D0
        BMI.S     VBLKALLOC.done                ; a used block
        TST.W     vcbFreeBks(A2)
        BEQ.S     VBLKALLOC.done                ; the count says that the volume is full
        SUBQ.W    #1,vcbFreeBks(A2)
        JSR       MarkVCB(PC)
        BSET      #31,D0                        ; 1 = used
        ADDQ.W    #1,D7
        SUBQ.W    #1,D4
        JSR       MarkBlock(PC)                 ; the cache must write this bitmap block
        BSR.W     NextBit
        TST.W     D1
        BGE.S     VBLKALLOC.mark                ; no error from the disk
        BRA.S     VBLKALLOC.exit
        ; The next search starts at this area and not after it. The 1994 source gives the cause. A
        ; close or a SetEOF can free the last part of the area. The next file can then use that
        ; part.
VBLKALLOC.done:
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
VBLKALLOC.exit:
        MOVEM.L   (A6)+,D1/D4-A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS
VBLKALLOC.full:
        MOVEQ     #0,D3
        MOVEQ     #dskFulErr,D0
        BRA.S     VBLKALLOC.exit

;---------------------------------------------------------------------------------------------------
; BLKDEALLOC                                                                                $0073DC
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
; VBLKDEALLOC                                                                               $0073E2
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
; BLKCHK                                                                                    $007422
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
; UPDATEFREE                                                                                $00747C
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
; ReadBM                                                                                    $0074AA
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
; VREADBM                                                                                   $0074B0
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
; NextBit                                                                                   $0074DE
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
        BNE.S     NextBitExit                   ; more bits in this long
        BSR.S     NextWord
NextBitExit:
        MOVE.L    (A6)+,-(SP)                   ; FrBitScan also ends here
        RTS

;---------------------------------------------------------------------------------------------------
; FrBitScan                                                                                 $0074EC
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
        BNE.S     NextBitExit                   ; a free block is in this long
        ADD.W     D1,D2                         ; jump over the remainder of the long
        CMP.W     A1,D2
        BCC.S     FrBitScan.atEnd               ; that is after the end of the volume
        BSR.S     NextWord
        BRA.S     FrBitScan.test
        ; The last long of the volume. Go back, so that the caller finds the end bit by bit.
FrBitScan.atEnd:
        SUB.W     D1,D2
        BRA.S     NextBitExit

;---------------------------------------------------------------------------------------------------
; NextWord                                                                                  $007506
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
        BCS.S     NextWord.sameBlock            ; the same bitmap block
        ADDQ.W    #1,D5
        BSR.S     GetBMBlk
        BEQ.S     NextWord.newBlock
        MOVEQ     #-1,D1                        ; an error: D0 has it
        BRA.S     NextWord.exit
NextWord.newBlock:
        CLR.W     D6
NextWord.sameBlock:
        MOVE.L    0(A0,D6.W),D0
        MOVEQ     #32,D1
NextWord.exit:
        MOVE.L    (A6)+,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; GetBMBlk                                                                                  $00752A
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

;---------------------------------------------------------------------------------------------------
; FXM                                                                                       $007550
;
; Frees all space of a file on an HFS volume, through a vector in the OS trap table. Apple's source
; calls this entry DeallocFile. FXM is the name of the source file. In the ROM, the vector has the
; address of VDEALLOCFILE.
;
; Map:   FXM and DEALLOCFILE
; In:    as VDEALLOCFILE
; Out:   as VDEALLOCFILE
; Uses:  D0
; Apple: OS/HFS/FXM.a:135-137
;---------------------------------------------------------------------------------------------------
FXM:
DEALLOCFILE:
        MOVE.L    JDeallocFile,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VDEALLOCFILE                                                                              $007556
;
; Frees all disk space of a file on an HFS volume, for _Delete. It does the data fork first and then
; the resource fork. The first 3 extents of a fork are in its catalog record. More extents are in
; the extents tree, and the routine also deletes those records. The caller must delete the catalog
; record.
;
; In:    D0.L  the directory of the file
;        A0.L  the name of the file
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
; Uses:  D0
; Apple: OS/HFS/FXM.a:138-251
;---------------------------------------------------------------------------------------------------
VDEALLOCFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A1/A3-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for a key and an extent record
        MOVEA.L   A0,A3
        MOVE.L    D0,D7
        CLR.B     D6                            ; 0 = the data fork
        ; Find the catalog record of the file and the extents of this fork.
VDEALLOCFILE.fork:
        CLR.W     D4                            ; the first block of the file
        MOVEA.L   A3,A0
        MOVE.L    D7,D0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       CMGETCN(PC)                   ; A1 = the record
        BNE.W     VDEALLOCFILE.exit
        CMPI.B    #cdrFilRec,(A1)
        BEQ.S     VDEALLOCFILE.isFile
        MOVEQ     #cmnotfound,D0
        BNE.W     VDEALLOCFILE.exit             ; always branches: this is not a file
VDEALLOCFILE.isFile:
        MOVE.L    filFlNum(A1),D5
        LEA       fxvxkrOff(A4),A0
        CLR.W     xkrFABN(A0)                   ; 0: the extents come from the catalog
        TST.B     D6
        BNE.S     VDEALLOCFILE.resource
        LEA       filExtRec(A1),A1
        BRA.S     VDEALLOCFILE.haveExtents
VDEALLOCFILE.resource:
        LEA       filRExtRec(A1),A1
        BRA.S     VDEALLOCFILE.haveExtents
        ; The next record of this fork. Its key in the extents tree is the fork, the file number,
        ; and the number of the first block in the file (FABN).
VDEALLOCFILE.nextRecord:
        LEA       fxvxkrOff(A4),A0
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        MOVE.B    D6,xkrFkType(A0)
        MOVE.L    D5,xkrFNum(A0)
        MOVE.W    D4,xkrFABN(A0)
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #0,D2
        JSR       BTSearch(PC)                  ; A1 = the extent record
        BEQ.S     VDEALLOCFILE.haveExtents
        CMPI.W    #btnotfound,D0
        BEQ.S     VDEALLOCFILE.forkDone         ; no more extents in this fork
        BRA.S     VDEALLOCFILE.exit
        ; Free the extents of the record, from a copy. The record is in a cache buffer that is not
        ; locked. But the loop uses only the cache of the bitmap, not the cache of the B*-trees. Thus
        ; the copy is not necessary in the ROM. The file system of 1985 for the Hard Disk 20 also has the
        ; copy and the 2 caches.
VDEALLOCFILE.haveExtents:
        LEA       fxvxdrOff(A4),A0
        MOVEQ     #lenxdr/4-1,D0
VDEALLOCFILE.copy:
        MOVE.L    (A1)+,(A0)+
        DBF       D0,VDEALLOCFILE.copy
        LEA       fxvxdrOff(A4),A1
        CLR.W     D1
VDEALLOCFILE.extent:
        MOVE.W    xdrStABN(A1,D1.W),D2
        MOVE.W    xdrNumABlks(A1,D1.W),D3
        BEQ.S     VDEALLOCFILE.deleteRecord     ; an empty extent: the end
        JSR       BLKDEALLOC(PC)
        BNE.S     VDEALLOCFILE.exit
        ADD.W     D3,D4                         ; the first block after this extent
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BLE.S     VDEALLOCFILE.extent
VDEALLOCFILE.deleteRecord:
        LEA       fxvxkrOff(A4),A0
        TST.W     xkrFABN(A0)
        BEQ.S     VDEALLOCFILE.recordDone       ; from the catalog: the caller deletes it
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     VDEALLOCFILE.exit
VDEALLOCFILE.recordDone:
        TST.W     D3
        BNE.S     VDEALLOCFILE.nextRecord       ; the record was full: look for the next one
VDEALLOCFILE.forkDone:
        NOT.B     D6
        BNE.W     VDEALLOCFILE.fork             ; now the resource fork (D6 = $FF)
        CLR.W     D0
        BSR.W     XFFlush                       ; flush the extents tree (see VFLUSHCACHE)
VDEALLOCFILE.exit:
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; EXTENDFILE                                                                                $007624
;
; Gives a file on an HFS volume more space, through a vector in the OS trap table. In the ROM, the
; vector has the address of VEXTENDFILE.
;
; In:    as VEXTENDFILE
; Out:   as VEXTENDFILE
; Uses:  D0, D6
; Apple: OS/HFS/FXM.a:279-281
;---------------------------------------------------------------------------------------------------
EXTENDFILE:
        MOVE.L    JExtendFile,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VEXTENDFILE                                                                               $00762A
;
; Gives a file on an HFS volume more space. It first uses the space that the extents have after the
; physical end of the file. Then it allocates new blocks, if possible directly after the last
; extent. It tries to get one piece, and takes smaller pieces only if that is not possible.
; VBLKALLOC can give full clumps, but the physical end goes only as far as the request. The extents
; keep the remainder for the next call, and FClose frees it.
;
; In:    D1.W  the refnum
;        D3.B  options: kEFAll = all bytes or none, kEFContig = only one piece
;        D4.L  the number of bytes to add
;        A1.L  the FCB table
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  0, dskFulErr, fxOvFlErr, or an error of the disk
;        D6.L  the number of bytes added. With dskFulErr it can be more than 0: the file keeps these
;        bytes
;        fcbPLen, fcbExtRec  the new size and extents
; Uses:  D0, D6
; Apple: OS/HFS/FXM.a:282-458
;---------------------------------------------------------------------------------------------------
VEXTENDFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D5/D7-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for flags, a key and an extent record
        LEA       0(A1,D1.W),A3
        MOVE.L    fcbPLen(A3),-(A6)             ; to calculate D6 at the end
        BTST      #0,D3                         ; kEFAll: all bytes or none?
        BEQ.S     VEXTENDFILE.start
        MOVE.W    vcbFreeBks(A2),D0
        MULU.W    vcbAlBlkSiz+2(A2),D0
        CMP.L     D4,D0
        BCC.S     VEXTENDFILE.start             ; there is sufficient free space
        MOVEQ     #dskFulErr,D0
        BRA.W     VEXTENDFILE.exit
VEXTENDFILE.start:
        BSET      #fxvTContig,(A4)              ; first try to get one piece
        BTST      #1,D3                         ; kEFContig
        BEQ.S     VEXTENDFILE.round
        BSET      #fxvFContig,(A4)              ; and do not try smaller pieces
        ; Round the request up to full allocation blocks.
VEXTENDFILE.round:
        MOVE.L    vcbAlBlkSiz(A2),D0
        ADD.L     D0,D4
        SUBQ.L    #1,D4
        DIVU.W    D0,D4
        MULU.W    D0,D4
        ; If the extents already have the last byte of the new size, only the physical end must
        ; change.
        MOVE.L    fcbPLen(A3),D0
        ADD.L     D4,D0
        SUBQ.L    #1,D0
        BSR.W     XFSearch                      ; A1 + D1 = the extent, D3 = the block after it
        BNE.S     VEXTENDFILE.notMapped
        ADD.L     D4,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        BRA.W     VEXTENDFILE.ok
        ; First use the space that is left in the extents.
VEXTENDFILE.notMapped:
        CMPI.W    #fxRangeErr,D0
        BNE.W     VEXTENDFILE.exit
        MOVE.L    D2,D7                         ; the position of the record in the tree
        MOVE.W    D3,D6                         ; D6 = the number of blocks in the extents
        MOVE.W    D6,D0
        MULU.W    vcbAlBlkSiz+2(A2),D0
        SUB.L     fcbPLen(A3),D0
        BEQ.S     VEXTENDFILE.addSpace          ; no such space
        ADD.L     D0,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        SUB.L     D0,D4                         ; the bytes that new blocks must give
        ; Allocate new blocks. The best place is directly after the last extent. An empty file has 0
        ; there, and VBLKALLOC then selects the place.
VEXTENDFILE.addSpace:
        MOVE.W    xdrStABN(A1,D1.W),D5
        ADD.W     xdrNumABlks(A1,D1.W),D5
VEXTENDFILE.allocate:
        MOVE.W    D5,D2
        BTST      #fxvTContig,(A4)
        SNE       D3
        JSR       VSM(PC)                       ; D2 = the first block, D3 = the number of blocks
        BEQ.S     VEXTENDFILE.gotSpace
        CMPI.W    #dskFulErr,D0
        BNE.W     VEXTENDFILE.exit
        BCLR      #fxvTContig,(A4)              ; now try smaller pieces
        BEQ.W     VEXTENDFILE.exit              ; that was the second try: the disk is full
        BTST      #fxvFContig,(A4)
        BNE.W     VEXTENDFILE.exit              ; the caller wants only one piece
        BRA.S     VEXTENDFILE.allocate
        ; Put the new blocks in the extents: make the last extent longer, or use the next entry of
        ; the record, or make a new record in the extents tree.
VEXTENDFILE.gotSpace:
        CMP.W     D2,D5
        BNE.S     VEXTENDFILE.newExtent         ; not directly after the last extent
        ADD.W     D3,xdrNumABlks(A1,D1.W)
        BRA.S     VEXTENDFILE.updateRecord
VEXTENDFILE.newExtent:
        TST.W     xdrNumABlks(A1,D1.W)
        BEQ.S     VEXTENDFILE.useEntry          ; an empty file: use the first entry
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BGT.S     VEXTENDFILE.newRecord         ; the record is full
VEXTENDFILE.useEntry:
        MOVE.W    D2,xdrStABN(A1,D1.W)
        MOVE.W    D3,xdrNumABlks(A1,D1.W)
VEXTENDFILE.updateRecord:
        MOVE.L    D7,D2
        BSR.W     XRUpdate
        BNE.W     VEXTENDFILE.exit
        MOVE.L    D2,D7
        BRA.S     VEXTENDFILE.added
        ; After an error in this part, the bitmap shows the new blocks as used, but they are in no
        ; extent. No file can use them.
VEXTENDFILE.newRecord:
        MOVE.L    (A3),D5                       ; fcbFlNm
        CMPI.L    #fsXTCNID,D5                  ; the extents tree itself?
        BNE.S     VEXTENDFILE.makeKey
        MOVEQ     #fxOvFlErr,D0                 ; it cannot keep its own extents
        BRA.S     VEXTENDFILE.exit
VEXTENDFILE.makeKey:
        LEA       fxvxkrOff(A4),A0
        LEA       fxvxdrOff(A4),A1
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        CLR.B     xkrFkType(A0)                 ; 0 = the data fork
        BTST      #fcbRscBit,fcbMdRByt(A3)
        SNE       xkrFkType(A0)                 ; $FF = the resource fork
        MOVE.L    D5,xkrFNum(A0)
        MOVE.W    D6,xkrFABN(A0)                ; the first block of the new extent
        MOVE.W    #lenxdr/2-1,D0
VEXTENDFILE.clear:
        CLR.W     (A1)+
        DBF       D0,VEXTENDFILE.clear
        LEA       fxvxdrOff(A4),A1
        CLR.W     D1
        MOVE.W    D2,xdrStABN(A1,D1.W)
        MOVE.W    D3,xdrNumABlks(A1,D1.W)
        MOVE.L    D1,-(A6)
        MOVE.W    #lenxdr,D1
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTINSERT(PC)
        MOVE.L    (A6)+,D1
        TST.W     D0
        BNE.S     VEXTENDFILE.exit
        MOVE.L    D2,D7
VEXTENDFILE.added:
        ADD.W     D3,D6
        MULU.W    vcbAlBlkSiz+2(A2),D3
        ADD.L     D3,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        SUB.L     D3,D4
        BGT.W     VEXTENDFILE.addSpace          ; more bytes are necessary
        ADD.L     D4,fcbPLen(A3)                ; D4 is 0 or below: do not count the remainder of the clump
VEXTENDFILE.ok:
        CLR.W     D0
        BSR.W     XFFlush                       ; flush the extents tree (see VFLUSHCACHE)
        ; A bug: after XFFlush, A3 can be FCBSPtr and not the FCB (see XFFlush). Then D6 is wrong.
        ;        This occurs when the FCB of the extents tree has fcbModBit set. VEXTBTFILE can keep
        ;        it set: after dskFulErr with less space than fcbClmpSize, no XFFlush follows. The
        ;        B-tree code ignores D6 if D0 is 0, but FILEALLOC puts D6 in ioActCount and compares
        ;        it with the request. The source of 1994 has the same code.
VEXTENDFILE.exit:
        MOVE.L    fcbPLen(A3),D6
        MOVE.L    (A6)+,D1
        SUB.L     D1,D6                         ; the bytes added
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-D5/D7-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FXMKeyCmp                                                                                 $0077A0
;
; Compares two keys of the extents tree. The B-tree code calls it. The order is: file number, then
; fork (data before resource), then the first block in the file.
;
; In:    A0.L  the search key
;        A1.L  the key in the tree
; Out:   D0.W, N, Z  -1, 0 or 1: the search key is lower, equal or higher
; Uses:  D0
; Apple: OS/HFS/FXM.a:478-510
;---------------------------------------------------------------------------------------------------
FXMKeyCmp:
        MOVEM.L   A0-A1,-(SP)
        MOVE.L    xkrFNum(A0),D0
        CMP.L     xkrFNum(A1),D0
        BHI.S     FXMKeyCmp.higher
        BCS.S     FXMKeyCmp.lower
        MOVE.B    xkrFkType(A0),D0
        CMP.B     xkrFkType(A1),D0
        BHI.S     FXMKeyCmp.higher
        BCS.S     FXMKeyCmp.lower
        MOVE.W    xkrFABN(A0),D0
        CMP.W     xkrFABN(A1),D0
        BHI.S     FXMKeyCmp.higher
        BCS.S     FXMKeyCmp.lower
        CLR.W     D0
        BRA.S     FXMKeyCmp.exit
FXMKeyCmp.lower:
        MOVE.W    #-1,D0
        BRA.S     FXMKeyCmp.exit
FXMKeyCmp.higher:
        MOVE.W    #1,D0
FXMKeyCmp.exit:
        MOVEM.L   (SP)+,A0-A1
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; MapFBlock                                                                                 $0077DE
;
; Finds the disk blocks for a position in a file on an HFS volume, through a vector in the OS trap
; table. In the ROM, the vector has the address of VMAPFBLOCK.
;
; In:    as VMAPFBLOCK
; Out:   as VMAPFBLOCK
; Uses:  D0, D3, D6
; Apple: OS/HFS/FXM.a:535-537
;---------------------------------------------------------------------------------------------------
MapFBlock:
        MOVE.L    JMapFBlock,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VMAPFBLOCK                                                                                $0077E4
;
; Finds where a part of a file on an HFS volume is on the disk, and how many bytes after that are
; adjacent. The answer stops at the end of the extent, at the physical end of the file, or at the
; end of the request. This ROM has an error here that can destroy data on a disk of more than 32 MB.
; See the ADD.W at $00783E.
;
; In:    D1.W  the refnum
;        D4.L  the number of bytes wanted
;        D5.L  the position in the file
;        A1.L  the FCB table
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  0, fxRangeErr (no extent has the position), or an error of the disk
;        D3.L  the first disk block
;        D6.L  the number of adjacent bytes, at most D4
; Uses:  D0, D3, D6
; Apple: OS/HFS/FXM.a:538-611
;---------------------------------------------------------------------------------------------------
VMAPFBLOCK:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D2/D4-D5/D7-A1/A3-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for a key and an extent record
        LEA       0(A1,D1.W),A3
        MOVE.L    D5,D0
        BSR.W     XFSearch                      ; A1 + D1 = the extent, D3 = the block after it
        BNE.S     VMAPFBLOCK.exit
        LEA       0(A1,D1.W),A1
        MOVE.W    D3,D1                         ; D1 = the first block of the extent in the file
        SUB.W     xdrNumABlks(A1),D1
        ; D2 = the end of the extent or the physical end of the file. Use the one that comes first.
        MOVE.W    D3,D2
        MULU.W    vcbAlBlkSiz+2(A2),D2
        MOVE.L    fcbPLen(A3),D0
        CMP.L     D0,D2
        BLE.S     VMAPFBLOCK.endFound
        MOVE.L    D0,D2
VMAPFBLOCK.endFound:
        DIVU.W    vcbAlBlkSiz+2(A2),D2
        ; The disk block = (allocation block * D6) + the block in the allocation block + the start
        ; of the file area (D7).
        MOVE.L    vcbAlBlkSiz(A2),D6
        DIVU.W    #512,D6                       ; disk blocks in an allocation block
        MOVEQ     #0,D7
        MOVE.W    vcbAlBlSt(A2),D7
        MOVE.L    D5,D3
        DIVU.W    vcbAlBlkSiz+2(A2),D3
        SWAP      D3                            ; the remainder: bytes in the allocation block
        MOVEQ     #0,D0
        MOVE.W    D3,D0
        LSR.L     #8,D0
        LSR.L     #1,D0                         ; D0 = the disk block in the allocation block
        SWAP      D3
        SUB.W     D1,D3                         ; the allocation block in the extent
        ADD.W     (A1),D3                       ; xdrStABN
        MULU.W    D6,D3
        ; This is an error. The ADD.W loses the carry to the high word. If the sum goes through a
        ; multiple of 65536, the result is 65536 blocks too low, and a write destroys other data.
        ; This occurs only if D6 is not a power of 2, for example with allocation blocks of 1.5 KB.
        ; Apple corrected it to ADD.L on 1987-03-24 (OS/HFS/FXM.a:22-25 and 589). The patch for the
        ; SE replaces the full routine (PatchSEROM.a:4439-4535). It tells that the extents tree was
        ; the first file with damage, because it is at allocation block 0. System 4.1 has this
        ; correction in PTCH 0.
        ADD.W     D0,D3
        ADD.L     D7,D3
        MOVE.W    D2,D6                         ; the end, in full allocation blocks
        MULU.W    vcbAlBlkSiz+2(A2),D6
        SUB.L     D5,D6                         ; the adjacent bytes
        CMP.L     D4,D6
        BCS.S     VMAPFBLOCK.ok
        MOVE.L    D4,D6                         ; not more than the caller wants
VMAPFBLOCK.ok:
        MOVEQ     #0,D0
VMAPFBLOCK.exit:
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-D2/D4-D5/D7-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TRUNCATEFILE                                                                              $007860
;
; Makes a file on an HFS volume shorter, through a vector in the OS trap table. In the ROM, the
; vector has the address of VTRUNCATEFILE.
;
; In:    as VTRUNCATEFILE
; Out:   as VTRUNCATEFILE
; Uses:  D0
; Apple: OS/HFS/FXM.a:640-642
;---------------------------------------------------------------------------------------------------
TRUNCATEFILE:
        MOVE.L    JTruncateFile,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VTRUNCATEFILE                                                                             $007866
;
; Sets a lower physical end for a file on an HFS volume and frees the blocks after it. With the
; option kTFTrunExt, it keeps the full extent that has the new end, and frees only the extents after
; it.
;
; In:    D1.W  the refnum
;        D2.B  options: kTFTrunExt
;        D3.L  the new physical end. The routine rounds it up to a full allocation block
;        A1.L  the FCB table
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  0, fxRangeErr (the new end is after the last extent), or an error of the disk
;        fcbPLen, fcbExtRec  the new size and extents
; Uses:  D0
; Apple: OS/HFS/FXM.a:643-789
;---------------------------------------------------------------------------------------------------
VTRUNCATEFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for a key and an extent record
        LEA       0(A1,D1.W),A3
        MOVE.B    D2,D6                         ; the options
        ; Round the new end up to a full allocation block.
        MOVE.L    D3,D5
        MOVE.L    vcbAlBlkSiz(A2),D0
        ADD.L     D0,D5
        SUBQ.L    #1,D5
        DIVU.W    D0,D5
        MULU.W    D0,D5
        MOVE.L    D5,D0
        SUBQ.L    #1,D0                         ; the last byte of the file
        BGE.S     VTRUNCATEFILE.notEmpty
        ; The new size is 0: free all extents, and start with those in the FCB.
        MOVE.L    D5,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        SUBA.L    A0,A0                         ; 0 = the record is in the FCB
        MOVEQ     #0,D7
        LEA       fcbExtRec(A3),A1
        CLR.W     D4                            ; the first block of the file
        BRA.W     VTRUNCATEFILE.allExtents
        ; Find the extent that has the last byte.
VTRUNCATEFILE.notEmpty:
        BSR.W     XFSearch                      ; A1 + D1 = the extent, D3 = the block after it
        BNE.W     VTRUNCATEFILE.exit
        MOVE.L    D2,D7                         ; the position of the record in the tree
        MOVE.W    D3,D4                         ; the first block of the next extent
        MOVE.L    D5,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        BTST      #0,D6                         ; kTFTrunExt: keep the full extent?
        BEQ.S     VTRUNCATEFILE.cutExtent
        MOVE.W    xdrNumABlks(A1,D1.W),D3       ; not 0: look at the next extents also
        BRA.W     VTRUNCATEFILE.nextExtent
        ; Free the blocks of this extent that are after the new end.
VTRUNCATEFILE.cutExtent:
        MOVE.L    D5,D0
        SUBQ.L    #1,D0
        DIVU.W    vcbAlBlkSiz+2(A2),D0          ; D0 = the last block of the file
        SUB.W     D0,D3
        SUBQ.W    #1,D3                         ; D3 = the blocks after it
        BEQ.S     VTRUNCATEFILE.cut             ; none
        MOVE.W    xdrStABN(A1,D1.W),D2
        ADD.W     xdrNumABlks(A1,D1.W),D2
        SUB.W     D3,D2                         ; D2 = the first of them
        JSR       BLKDEALLOC(PC)
        BNE.W     VTRUNCATEFILE.exit
VTRUNCATEFILE.cut:
        MOVE.W    D3,D0
        MOVE.W    xdrNumABlks(A1,D1.W),D3       ; not 0: look at the next extents also
        SUB.W     D0,xdrNumABlks(A1,D1.W)
        BNE.S     VTRUNCATEFILE.nextExtent
        CLR.W     xdrStABN(A1,D1.W)
        BRA.S     VTRUNCATEFILE.nextExtent
        ; Get the next extent record from the extents tree, and work with a copy.
VTRUNCATEFILE.nextRecord:
        LEA       fxvxkrOff(A4),A0
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        BTST      #fcbRscBit,fcbMdRByt(A3)
        SNE       xkrFkType(A0)                 ; $FF = the resource fork
        MOVE.L    (A3),xkrFNum(A0)
        MOVE.W    D4,xkrFABN(A0)
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       BTSearch(PC)
        BEQ.S     VTRUNCATEFILE.copyRecord
        CMPI.W    #btnotfound,D0
        BEQ.S     VTRUNCATEFILE.ok              ; no more extents
        BRA.S     VTRUNCATEFILE.exit
VTRUNCATEFILE.copyRecord:
        MOVE.L    D2,D7                         ; the position of the record in the tree
        LEA       fxvxdrOff(A4),A0
        MOVEQ     #lenxdr/4-1,D0
VTRUNCATEFILE.copy:
        MOVE.L    (A1)+,(A0)+
        DBF       D0,VTRUNCATEFILE.copy
        LEA       fxvxkrOff(A4),A0
        LEA       fxvxdrOff(A4),A1
        ; Free all extents of the record from offset D1.
VTRUNCATEFILE.allExtents:
        CLR.W     D1
VTRUNCATEFILE.extent:
        MOVE.W    xdrStABN(A1,D1.W),D2
        MOVE.W    xdrNumABlks(A1,D1.W),D3
        BEQ.S     VTRUNCATEFILE.recordDone      ; an empty extent: the end
        JSR       BLKDEALLOC(PC)
        BNE.S     VTRUNCATEFILE.exit
        CLR.L     xdrStABN(A1,D1.W)
        ADD.W     D3,D4                         ; the first block of the next extent
VTRUNCATEFILE.nextExtent:
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BLE.S     VTRUNCATEFILE.extent
        ; Write the record again, or delete it if it is empty.
VTRUNCATEFILE.recordDone:
        TST.W     xdrNumABlks(A1)
        BEQ.S     VTRUNCATEFILE.emptyRecord
        MOVE.L    D7,D2
        BSR.W     XRUpdate                      ; the routine ignores an error from here
        BRA.S     VTRUNCATEFILE.more
VTRUNCATEFILE.emptyRecord:
        MOVE.L    A0,D0
        BEQ.S     VTRUNCATEFILE.more            ; the record in the FCB stays
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     VTRUNCATEFILE.exit
VTRUNCATEFILE.more:
        TST.W     D3
        BNE.W     VTRUNCATEFILE.nextRecord      ; the record was full: look for the next one
VTRUNCATEFILE.ok:
        CLR.W     D0
        BSR.S     XFFlush                       ; flush the extents tree (see VFLUSHCACHE)
VTRUNCATEFILE.exit:
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FXSetUp                                                                                   $007990
;
; Makes space for the variables of the extents code on the file system stack. Apple's source calls
; them FXVars: one byte of flags, the key of an extent record, and the record. The caller removes
; them with ADDA.W #lenFXVars,A6.
;
; In:    A6.L  the file system stack
; Out:   A4.L, A6.L  the variables
; Uses:  A4, A6
; Apple: OS/HFS/FXM.a:815-821
;---------------------------------------------------------------------------------------------------
FXSetUp:
        SUBA.W    #lenFXVars,A6
        MOVEA.L   A6,A4
        CLR.B     (A4)                          ; fxvFlags
        RTS

;---------------------------------------------------------------------------------------------------
; XFFlush                                                                                   $00799A
;
; Flushes the extents tree (VFLUSHCACHE can keep the blocks in RAM). If the tree has a new size,
; it also writes the master directory block, because that block has the size and the extents of the
; tree.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
; Uses:  D0. A3 also, if it writes the MDB: FlushMDB loads A3 with FCBSPtr and does not restore it
; Name:  Apple, FXM.a:841
; Apple: OS/HFS/FXM.a:841-865
;---------------------------------------------------------------------------------------------------
XFFlush:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    vcbXTRef(A2),D1
        MOVE.W    D1,D0
        JSR       BTFlush(PC)
        BNE.S     XFFlush.exit
        MOVEA.L   FCBSPtr,A1
        BTST      #fcbModBit,fcbMdRByt(A1,D1.W) ; did the FCB of the tree change?
        BEQ.S     XFFlush.ok
        JSR       MarkVCB(PC)
        JSR       FlushMDB(PC)
        BNE.S     XFFlush.exit
XFFlush.ok:
        CLR.W     D0
XFFlush.exit:
        MOVEM.L   (A6)+,D1/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XFSearch                                                                                  $0079CE
;
; Finds the extent for a position in a file, through a vector in the OS trap table. In the ROM, the
; vector has the address of VXFSEARCH.
;
; In:    as VXFSEARCH
; Out:   as VXFSEARCH
; Uses:  D0-D3, A0, A1
; Name:  Apple, FXM.a:897
; Apple: OS/HFS/FXM.a:897-899
;---------------------------------------------------------------------------------------------------
XFSearch:
        MOVE.L    JXFSearch,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VXFSEARCH                                                                                 $0079D4
;
; Finds the extent that has a given byte of a file on an HFS volume. It looks in the 3 extents of
; the FCB first, and then in the extents tree. If no extent has the byte, the result is the last
; extent, with fxRangeErr. VEXTENDFILE uses that to find the end of the file.
;
; In:    D0.L  the position in the file
;        A2.L  the VCB
;        A3.L  the FCB
;        A4.L  the variables from FXSetUp
;        A6.L  the file system stack
; Out:   D0.W, Z  0, fxRangeErr, or an error of the disk
;        D1.W  the offset of the extent in the record
;        D2.L  the position of the record in the tree (a hint for BTSearch), or 0
;        D3.W  the block of the file that comes after the extent
;        A0.L  the key of the record, or 0 = the record in the FCB
;        A1.L  the extent record
; Uses:  D0-D3, A0, A1
; Apple: OS/HFS/FXM.a:900-1005
;---------------------------------------------------------------------------------------------------
VXFSEARCH:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D4-D6,-(A6)
        MOVE.L    D0,D4
        DIVU.W    vcbAlBlkSiz+2(A2),D4          ; D4 = the allocation block in the file (FABN)
        MOVE.L    (A3),D5                       ; fcbFlNm
        SUBA.L    A0,A0                         ; 0 = the record in the FCB
        MOVEQ     #0,D2
        LEA       fcbExtRec(A3),A1
        MOVE.W    D4,D0
        CLR.W     D3                            ; the record starts at block 0 of the file
        BSR.W     XRSearch
        BEQ.W     VXFSEARCH.ok                  ; found
        ; Not in the FCB. If the record in the FCB is full, the extents tree can have more.
        CMPI.W    #maxExtOff,D1
        BLT.W     VXFSEARCH.exit                ; not full: fxRangeErr
        TST.W     xdrNumABlks(A1,D1.W)
        BEQ.W     VXFSEARCH.exit                ; not full: fxRangeErr
        CMPI.L    #fsXTCNID,D5
        BEQ.W     VXFSEARCH.exit                ; the extents tree has no extents in itself
        ; Look in the tree for a record that starts at this block. Usually it starts before, and
        ; BTSearch does not find the key. The record before that position is then the correct one,
        ; if it has the same file and fork.
        LEA       fxvxkrOff(A4),A0
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        BTST      #fcbRscBit,fcbMdRByt(A3)
        SNE       D6
        MOVE.B    D6,xkrFkType(A0)
        MOVE.L    D5,xkrFNum(A0)
        MOVE.W    D4,xkrFABN(A0)
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       BTSearch(PC)
        BEQ.S     VXFSEARCH.found
        CMPI.W    #btnotfound,D0
        BNE.S     VXFSEARCH.exit
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #-1,D1                        ; the record before
        JSR       BTGetRecord(PC)
        BEQ.S     VXFSEARCH.sameFile
        CMPI.W    #btnotfound,D0
        BEQ.S     VXFSEARCH.noRecord
        BRA.S     VXFSEARCH.exit
VXFSEARCH.sameFile:
        CMP.L     xkrFNum(A0),D5
        BNE.S     VXFSEARCH.noRecord
        CMP.B     xkrFkType(A0),D6
        BEQ.S     VXFSEARCH.found
        ; The tree has no record for this fork. The last extent of the FCB is the last extent of the
        ; file.
VXFSEARCH.noRecord:
        SUBA.L    A0,A0
        MOVEQ     #0,D2
        LEA       fcbExtRec(A3),A1
        MOVE.W    #maxExtOff,D1
        MOVEQ     #fxRangeErr,D0
        BRA.S     VXFSEARCH.exit
        ; Copy the key and the record, because the cache can use the buffer again. Then look in the
        ; record.
VXFSEARCH.found:
        MOVE.L    A1,-(SP)
        LEA       fxvxkrOff(A4),A1
        MOVEQ     #lenxkr/4-1,D0
VXFSEARCH.copyKey:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,VXFSEARCH.copyKey
        MOVEA.L   (SP)+,A0
        LEA       fxvxdrOff(A4),A1
        MOVEQ     #lenxdr/4-1,D0
VXFSEARCH.copyRecord:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,VXFSEARCH.copyRecord
        LEA       fxvxkrOff(A4),A0
        LEA       fxvxdrOff(A4),A1
        MOVE.W    xkrFABN(A0),D3                ; the first block of the record
        MOVE.W    D4,D0
        BSR.S     XRSearch
        BNE.S     VXFSEARCH.exit
VXFSEARCH.ok:
        CLR.W     D0
VXFSEARCH.exit:
        MOVEM.L   (A6)+,D4-D6
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XRSearch                                                                                  $007AA8
;
; Looks in one extent record for an allocation block of a file. It adds the lengths of the extents
; until the sum is larger than the number of the block.
;
; In:    D0.W  the allocation block in the file (FABN)
;        D3.W  the FABN of the first block of the record
;        A1.L  the extent record
; Out:   D0.W, Z  0, or fxRangeErr (the block is after the last extent)
;        D1.W  the offset of the extent in the record, or of the last extent that is in use
;        D3.W  the FABN after that extent
; Uses:  D0, D1, D3
; Apple: OS/HFS/FXM.a:1031-1056
;---------------------------------------------------------------------------------------------------
XRSearch:
        MOVE.L    D2,-(SP)
        MOVE.W    D0,D2
        CLR.W     D1
XRSearch.extent:
        MOVE.W    xdrNumABlks(A1,D1.W),D0
        BEQ.S     XRSearch.notFound             ; an empty extent: the end
        ADD.W     D0,D3                         ; the block after this extent
        CMP.W     D2,D3
        BHI.S     XRSearch.found                ; found
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BLE.S     XRSearch.extent
XRSearch.notFound:
        SUBQ.W    #lenExt,D1                    ; back to the last extent
        BGE.S     XRSearch.rangeErr
        CLR.W     D1                            ; an empty file: the first entry
XRSearch.rangeErr:
        MOVEQ     #fxRangeErr,D0
        BRA.S     XRSearch.exit
XRSearch.found:
        CLR.W     D0
XRSearch.exit:
        MOVE.L    (SP)+,D2
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XRUpdate                                                                                  $007AD4
;
; Stores a changed extent record. An extent record shows where a part of a file is on the disk. The
; first record of a file is in its FCB. All other records are in the extents file, which is a
; B-tree.
;
; In:    A0.L  key of the record in the extents file, or 0 = the record is in the FCB
;        A2.L  VCB
;        A3.L  FCB
;        A4.L  variables of the extent manager, with the new record at fxvxdrOff
;        D2.L  node to look in first, or 0 (Apple: the hint)
; Out:   D0.W  result code, also in the condition codes
;        D2.L  node that has the record. With A0 = 0, D2 does not change
; Uses:  D0, D2
; Apple: OS/HFS/FXM.a:1062-1112
;---------------------------------------------------------------------------------------------------
XRUpdate:
        MOVE.L    (SP)+,-(A6)                   ; the file system keeps its data on a stack at A6
        MOVEM.L   D1/A0-A1,-(A6)                ; the routine keeps D1, A0 and A1
        MOVE.L    A0,D0                         ; is there a key?
        BNE.S     XRUpdate.inFile               ; yes: the record is in the extents file
        BSET      #fcbModBit,fcbMdRByt(A3)      ; no: the caller changed the FCB, mark it
        BRA.S     XRUpdate.ok                   ; done
XRUpdate.inFile:
        MOVE.W    vcbXTRef(A2),D0               ; the extents file
        JSR       BTSearch(PC)                  ; A1 = the record in the cache
        BNE.S     XRUpdate.exit                 ; not found, or a disk error
        LEA       fxvxdrOff(A4),A0              ; the new record
        MOVEQ     #2,D0                         ; 3 extents of 4 bytes
XRUpdate.copy:
        MOVE.L    (A0)+,(A1)+                   ; the new record replaces it
        DBF       D0,XRUpdate.copy
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTUpdate(PC)                  ; mark the node in D2 as changed
        BNE.S     XRUpdate.exit
XRUpdate.ok:
        CLR.W     D0
XRUpdate.exit:
        MOVEM.L   (A6)+,D1/A0-A1                ; D0 has the result
        MOVE.L    (A6)+,-(SP)
        TST.W     D0                            ; the caller can branch on the result
        RTS
