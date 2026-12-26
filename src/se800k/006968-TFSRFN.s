; 006968-TFSRFN.s
; File system: read, write, size and close of an open file (OS/HFS/TFSRFN1-3.a, MFSRFN1-3.a)
; $006968-$007262
;
; This module has the calls that use the reference number of an open file. _Read, _Write and
; _Close come here from the Device Manager, if the number is positive. The other traps come
; directly. _GetFCBInfo, _LockRng and _UnlockRng come through _HFSDispatch. _Open is in
; 005A8C-TFSDIR.s.
;
; FCB. The reference number is the offset of a file control block in the table at FCBSPtr. The
; table starts with a word that has its size. Then come FCBs of 94 bytes each. Thus the first
; numbers are 2, 96 and 190. RfNCall examines the number and finds the FCB. An FCB is for one
; fork.
;
;     0     fcbFlNm: the file number, 0 = the FCB is free
;     4     fcbMdRByt: bit 0 = open for write, 1 = resource fork, 4 = shared access,
;           5 = the file has a lock, 6 = always 0 (see FClose), 7 = changed
;     6     fcbSBlk: the first allocation block (MFS only)
;     8     fcbEOF: the logical size                $C    fcbPLen: the physical size
;     $10   fcbCrPs: the mark                       $14   fcbVPtr: the VCB
;     $18   fcbBfAdr: a buffer of the program, or 0
;     $1C   fcbFlPos: the block of the directory entry (MFS only)
;     $1E   fcbClmpSize: the clump size             $22   fcbBTCBPtr: for a B*-tree
;     $26   fcbExtRec: the first 3 extents          $32   fcbFType: the type for the Finder
;     $36   fcbCatPos: a node of the catalog        $3A   fcbDirID: the folder
;     $3E   fcbCName: the name, a string of up to 31 characters
;
; The fields from $22 are for HFS only. No code in this ROM reads fcbCatPos.
;
; While a file is open, the FCB has the correct sizes. A write does not change the directory
; entry. FClose does this. If a fork is open through more than one FCB, AdjEOF gives the sizes and
; the extents of one FCB to the others.
;
; READ AND WRITE. Seek calculates the new mark. Then FileRead or FILEWRITE divides the request:
;
;     1. The part up to the end of the first block, if the mark is in a block. GetBlock gets this
;        block into the cache, and DoPart copies the bytes.
;     2. The full blocks. CacheRdIP and CacheWrIP move them directly between the disk and the buffer
;        of the program. One transfer has only blocks that are adjacent on the disk.
;     3. The part of the last block, again through the cache.
;
; The cache keeps a block that DoPart changed, for example until the close. Thus CacheRdIP first
; writes the changed blocks of the file, and CacheWrIP removes previous copies from the cache. If
; the program gave a buffer in ioOwnBuf, the parts of this file go through that buffer.
;
; There are 2 special modes of _Read. The newline mode copies each byte through the cache, until
; the character or the end. Read-verify compares the disk with the buffer of the program. _GetFPos
; and _SetFPos are reads of 0 bytes.
;
; FROM THE MARK TO THE DISK. Lg2Phys changes a position in the file to a disk block, and tells how
; many bytes after it are adjacent. The cache calls it. For HFS, MapFBlock (007262-Extents.s)
; looks in the 3 extents of the FCB, and then in the extents tree. For MFS, Lg2Phys follows a
; chain in the block map, which is in memory. The map has a link of 12 bits for each allocation
; block: the number of the next block, 1 = the last block, 0 = free. The first allocation block of
; MFS is number 2.
;
; HOW A FILE GROWS. If a write ends after fcbPLen, Alloc gets all the necessary space before the
; first byte moves, or gives dskFulErr. For HFS, EXTENDFILE does this. It allocates full clumps,
; but fcbPLen becomes only as large as necessary. The extents keep the remainder for the next
; write. For MFS, MFSAlloc adds one block after the other to the chain. New space keeps the data
; that was on the disk. _Allocate also accepts a part, if the disk does not have all the space.
;
; On HFS, a smaller _SetEOF frees only full extents. FClose frees the blocks that stay after the
; physical end. FClose has code to increase this end first, but the code has no effect. Bit 6 of
; fcbMdRByt is always 0.
;
; CLOSE. FClose does the work for _Close and _FlushFile. _FlushVol and _UnmountVol also call it
; for the open files of a volume. If the file changed, it writes the sizes, the extents and the date
; into the directory entry. For a changed resource fork of 128 bytes or more on HFS, it also puts a
; copy of the catalog record into the first block. Then it writes the changed blocks of the file.
; At the end, it clears the FCB, but not if FlushOnly is set.
;
; STRANGE. After BSR ReadBlock, the next instructions are not the return point. They are a
; subroutine for ReadBlock, which sets the arguments of GetBlock. RdFileBlk is an example.
;
; WHERE TO START. Read FileRead with Seek, RdFileBlk and DoPart, then FILEWRITE, Alloc and FClose.
; For MFS, read VLG2PHYS and GtNxBlk.
;
; FAULTS. FileRead, FClose and FndFCB have faults.

;---------------------------------------------------------------------------------------------------
; TFSVCBTst                                                                                 $006968
;
; Tells an HFS volume from an MFS volume. Apple's source calls HFS "TFS", and an HFS volume has the
; signature 'BD'. Almost all of the file system code makes this test before it uses a field that
; only one of the formats has.
;
; In:    A2.L  the volume control block (VCB)
; Out:   Z     set = HFS, clear = MFS
; Uses:  none
; Apple: OS/HFS/Cache/DiskCache.a:1398-1400
;---------------------------------------------------------------------------------------------------
TFSVCBTst:
        CMPI.W    #TSigWord,vcbSigWord(A2)      ; 'BD'
        RTS

;---------------------------------------------------------------------------------------------------
; Seek                                                                                      $006970
;
; Starts each read and write: gets the byte count and moves the mark of the file. The mark does not
; go after the end of the file. If the caller wants such a position, the routine puts the mark at
; the end and gives the remainder in D2. Read makes an error of the remainder, and Write makes the
; file longer.
;
; In:    A0.L  the parameter block: ioReqCount, ioPosMode, ioPosOffset
;        A1.L  the FCB table
;        D1.W  the refnum: the offset of the file control block (FCB) in the table
; Out:   D0.L  0, paramErr (the count is negative) or posErr (the position is before the start of
;        the file)
;        D2.L  the position that the caller wants, minus the end of the file. Only good when D0 is 0
;        D4.L  the logical end of the file
;        D5.L  the new mark
;        D7.L  ioReqCount
; Uses:  D0, D2, D4, D5, D7
; Apple: OS/HFS/TFSRFN1.a:151-193
;---------------------------------------------------------------------------------------------------
Seek:
        CLR.L     ioActCount(A0)                ; no bytes moved
        MOVEQ     #paramErr,D0
        MOVE.L    ioReqCount(A0),D7
        BMI.S     Seek.exit                     ; a negative count: error
        MOVE.L    ioPosOffset(A0),D2
        MOVE.L    fcbCrPs(A1,D1.W),D5           ; the previous mark
        MOVE.L    fcbEOF(A1,D1.W),D4
        ; One ROXR makes the tests of both bits. It puts bit 1 of the mode in the carry and bit 0 in
        ; the sign bit.
        MOVE.B    ioPosMode+1(A0),D0            ; bits 0 and 1 are the mode
        ROXR.B    #2,D0
        BCC.S     Seek.notRelative              ; fsAtMark or fsFromStart
        BMI.S     Seek.fromMark                 ; fsFromMark
        MOVE.L    D4,D5                         ; fsFromLEOF: start at the end
Seek.fromMark:
        ADD.L     D2,D5
        BRA.S     Seek.check
Seek.notRelative:
        BPL.S     Seek.check                    ; fsAtMark: keep the mark
        MOVE.L    D2,D5                         ; fsFromStart: the offset is the position
        ; For a mode with an offset, the sign flag tells here if the new position is negative.
Seek.check:
        BPL.S     Seek.positive
        MOVEQ     #posErr,D0                    ; before the start: Seek does not store the mark
        BRA.S     Seek.exit
Seek.positive:
        MOVE.L    D5,D2
        SUB.L     D4,D2
        BLE.S     Seek.set                      ; not after the end
        MOVE.L    D4,D5                         ; after the end: stop at the end
Seek.set:
        MOVE.L    D5,fcbCrPs(A1,D1.W)
        MOVEQ     #0,D0                         ; no error
Seek.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetFPos                                                                                   $0069B2
;
; The _GetFPos trap: gives the mark of an open file. It is a read of no bytes that does not move the
; mark. FileRead gives the mark back in ioPosOffset, but not after an error of RfNCall.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioPosOffset  the mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:213-215
;---------------------------------------------------------------------------------------------------
GetFPos:
        CLR.B     ioPosMode+1(A0)               ; fsAtMark

;---------------------------------------------------------------------------------------------------
; SetFPos                                                                                   $0069B6
;
; The _SetFPos trap: moves the mark of an open file. It is a read of no bytes, because Seek does all
; the work. If the position is after the end of the file, the mark goes to the end and the result is
; eofErr.
;
; In:    A0.L  the parameter block: ioRefNum, ioPosMode, ioPosOffset
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioPosOffset  the new mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:236-238
;---------------------------------------------------------------------------------------------------
SetFPos:
        CLR.L     ioReqCount(A0)                ; no bytes

;---------------------------------------------------------------------------------------------------
; FileRead                                                                                  $0069BA
;
; The _Read call for a file. It reads the parts of a block at the start and the end through the
; cache. It reads the full blocks between them directly into the buffer of the caller. Bits 6 and 7
; of ioPosMode change the work. Bit 7 stops the read after a given character (newline mode). Bit 6
; compares the disk with the buffer and does not copy (read-verify).
;
; In:    A0.L  the parameter block: ioRefNum, ioBuffer, ioReqCount, ioPosMode, ioPosOffset
;        D1.W  the trap word
;        A6.L  the file system stack
; Out:   D0.W  the result code, also in ioResult. eofErr = the file is too short, ioErr = a
;        difference
;        ioActCount   the number of bytes read
;        ioPosOffset  the new mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:269-386
;---------------------------------------------------------------------------------------------------
FileRead:
        ; Wait for a turn in the file system queue. Then find the FCB and move the mark.
        BSR.W     FSQueue
        BSR.W     RfNCall                       ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.W     FileRead.done                 ; not open, or the volume is not available
        BSR.S     Seek                          ; D5 = the mark, D7 = the count
        BNE.S     FileRead.setMark
        ; Read only to the end of the file. The check at the end finds the difference and gives
        ; eofErr.
        NEG.L     D2                            ; bytes from the mark to the end
        BMI.S     FileRead.eof                  ; the caller wants a position after the end
        CMP.L     D2,D7
        BLE.S     FileRead.count
        MOVE.L    D2,D7                         ; not as many bytes as the caller wants
FileRead.count:
        TST.L     D7
        BEQ.S     FileRead.ok                   ; no bytes to move: only the check at .result is left
        ; The shift puts bit 7 of the mode in the carry. That bit selects newline mode.
        MOVE.W    ioPosMode(A0),D2
        LSR.W     #8,D2
        BCS.S     FileRead.newline
        ; Read-verify must compare with the disk and not with the cache. First write all changed
        ; blocks of the file.
        BTST      #6,ioPosMode+1(A0)            ; read-verify?
        BEQ.S     FileRead.start
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    D1,D0                         ; the refnum
        MOVEQ     #0,D1                         ; write the blocks, but keep them in the cache
        MOVEA.L   vcbBufAdr(A2),A1              ; the cache of the volume
        ST        CacheFlag                     ; the cache must not put this off
        JSR       FlushCache(PC)
        MOVEM.L   (A6)+,D1/A1
        ; If the mark is not at the start of a block, read the part of that block that the caller
        ; wants.
FileRead.start:
        MOVE.W    D5,D2
        ANDI.W    #$1FF,D2
        BEQ.S     FileRead.blocks               ; at the start of a block
FileRead.part:
        BSR.W     RdFileBlk                     ; A5 = the block in the cache
        BNE.S     FileRead.result
        BTST      #6,ioPosMode+1(A0)
        SNE       D0                            ; -1 = compare, 0 = copy to the caller
        BSR.W     DoPart
        BNE.S     FileRead.result               ; the compare found a difference
        ; Read as many full blocks as possible directly into the buffer of the caller. CacheRdIP
        ; reads only blocks that are adjacent on the disk. Thus the loop can do this more than one
        ; time.
FileRead.blocks:
        MOVE.L    D7,D4
        BEQ.S     FileRead.ok                   ; the caller has all bytes
        ANDI.W    #$FE00,D4                     ; only full blocks
        TST.L     D4
        BEQ.S     FileRead.part                 ; less than one block to move
        JSR       CacheRdIP(PC)                 ; D6 = the number of bytes read
        BNE.S     FileRead.result
        BSR.W     UpdteCntPos
        BRA.S     FileRead.blocks
        ; The end. If no other error occurred, a count that is too small is eofErr.
FileRead.ok:
        MOVEQ     #0,D0
FileRead.result:
        TST.W     D0
        BNE.S     FileRead.setMark
        MOVE.L    ioActCount(A0),D2
        CMP.L     ioReqCount(A0),D2
        BEQ.S     FileRead.setMark              ; the caller got all bytes
FileRead.eof:
        MOVEQ     #eofErr,D0
        ; A bug: after an error of Seek, the next two lines still store D5. For posErr, D5 is the
        ;        negative position, and it becomes the mark of the file. For paramErr, D5 has no
        ;        value from this call. The source of 1994 has the same code.
FileRead.setMark:
        MOVE.L    D5,fcbCrPs(A1,D1.W)
        MOVE.L    D5,ioPosOffset(A0)            ; the caller always gets the mark
FileRead.done:
        BRA.W     CmdDone                       ; end of the call: give the result code
        ; Newline mode: copy byte by byte through the cache until the character comes. This mode
        ; does not compare, also if bit 6 is set.
FileRead.newline:
        BSR.S     RdFileBlk                     ; A5 = the block, D6 = 512
        BNE.S     FileRead.result
        MOVE.L    D5,D2
        ANDI.W    #$1FF,D2                      ; the offset in the block
        MOVEA.L   ioBuffer(A0),A3
        MOVE.L    ioActCount(A0),D4             ; the offset in the buffer
FileRead.nextByte:
        MOVE.B    0(A5,D2.W),D0
        MOVE.B    D0,0(A3,D4.L)
        ADDQ.L    #1,ioActCount(A0)
        ADDQ.L    #1,D4
        ADDQ.W    #1,D2
        ADDQ.L    #1,D5
        CMP.B     ioPosMode(A0),D0              ; the newline character is the high byte
        BNE.S     FileRead.notNewline
        MOVEQ     #0,D0                         ; found: no error, also if the count is small
        BRA.S     FileRead.setMark
FileRead.notNewline:
        SUBQ.L    #1,D7
        BEQ.S     FileRead.ok                   ; the count is complete
        CMP.W     D6,D2                         ; the end of the block?
        BCS.S     FileRead.nextByte
        BRA.S     FileRead.newline              ; yes: get the next block

;---------------------------------------------------------------------------------------------------
; PreRdFileBlk                                                                              $006A8A
;
; Gets the block at the mark for a write that does not fill it. If the block is after the previous
; end of the file, its contents have no value, and the routine does not read it from the disk. The
; instructions after the BSR are a subroutine for ReadBlock.
;
; In:    D1.W  the refnum
;        D3.L  the previous end of the file, rounded up to a full block
;        D5.L  the mark
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Name:  Apple, TFSRFN1.a:413
; Apple: OS/HFS/TFSRFN1.a:413-418
;---------------------------------------------------------------------------------------------------
PreRdFileBlk:
        BSR.S     ReadBlock
        CMP.L     D3,D5
        BCS.S     RdFileB1                      ; the block has data of the file: read it
        MOVEQ     #kGBnoRead,D1
        BRA.S     RdFileB1

;---------------------------------------------------------------------------------------------------
; RdFileBlk                                                                                 $006A94
;
; Gets the block at the mark for a read. For a read-verify, the block comes from the disk, also if
; the cache has it. The instructions after the BSR are a subroutine for ReadBlock.
;
; In:    D1.W  the refnum
;        D5.L  the mark
;        A0.L  the parameter block: ioPosMode
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Apple: OS/HFS/TFSRFN1.a:420-431
;---------------------------------------------------------------------------------------------------
RdFileBlk:
        BSR.S     ReadBlock
        BTST      #6,ioPosMode+1(A0)            ; read-verify?
        BEQ.S     RdFileB1
        MOVEQ     #kGBRead,D1                   ; read the block again
RdFileB1:
        MOVEA.L   vcbBufAdr(A2),A1              ; the cache of the volume
        MOVE.L    D5,D2
        LSR.L     #8,D2                         ; 512 bytes: the number of the block in the file
        LSR.L     #1,D2
        RTS                                     ; to ReadBlock

;---------------------------------------------------------------------------------------------------
; ReadBlock                                                                                 $006AAC
;
; Gets one block from a cache and releases it at once. The caller writes BSR ReadBlock and puts the
; code that sets the arguments of GetBlock directly after it. ReadBlock calls that code, and then
; returns to the caller of the caller. The buffer stays good only until the next call to the cache.
; The return address goes to the file system stack, because the stack of the caller must be empty
; while the disk works.
;
; In:    (SP).L   the address of the code that sets D0.W = refnum, D1.B = options, D2.L = block
;        number, A1 = cache
;        4(SP).L  the return address
;        D1.W  the refnum of a file, for a caller that does not set D0
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Apple: OS/HFS/TFSRFN1.a:435-452
;---------------------------------------------------------------------------------------------------
ReadBlock:
        MOVEM.L   D1-D2/A0-A1,-(A6)
        MOVEA.L   (SP)+,A1                      ; the code after the BSR
        MOVE.L    (SP)+,-(A6)                   ; the return address
        MOVE.W    D1,D0
        MOVEQ     #0,D1                         ; no options
        MOVEQ     #2,D6                         ; D6 = 512
        LSL.L     #8,D6
        JSR       (A1)                          ; set the arguments
        ADDQ.B    #kGBrelease,D1                ; do not keep the buffer locked
        JSR       GetBlock(PC)
        MOVEA.L   A0,A5
        MOVE.L    (A6)+,-(SP)                   ; the return address comes back
        MOVEM.L   (A6)+,D1-D2/A0-A1
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FILEWRITE                                                                                 $006AD0
;
; The _Write call for a file. If the data go after the end of the file, the routine first makes the
; file longer. Then it writes full blocks directly from the buffer of the caller and parts of blocks
; through the cache. A write can start after the previous end. The routine does not clear the bytes
; between: they keep old data from the disk or the cache.
;
; In:    A0.L  the parameter block: ioRefNum, ioBuffer, ioReqCount, ioPosMode, ioPosOffset
;        D1.W  the trap word
;        A6.L  the file system stack
; Out:   D0.W  the result code, also in ioResult
;        ioActCount   the number of bytes written
;        ioPosOffset  the new mark
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN1.a:477-564
;---------------------------------------------------------------------------------------------------
FILEWRITE:
        ; Wait for a turn in the file system queue. Then make sure that the caller can write to the
        ; file.
        BSR.W     FSQueue
        BSR.W     TstMod                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     FILEWRITE.done
        BSR.W     Seek                          ; D4 = the end, D5 = the mark, D7 = the count
        BNE.S     FILEWRITE.failed              ; to a BNE that also branches
        TST.L     D2
        BMI.S     FILEWRITE.inFile              ; not after the end
        ADD.L     D2,D5                         ; after the end: use the position that the caller wants
        ; D3 = the previous end of the file, rounded up to a full block. Blocks after it have no
        ; data to keep.
FILEWRITE.inFile:
        MOVE.L    #$1FF,D3
        ADD.L     D4,D3
        ANDI.W    #$FE00,D3
        ; If the write ends after the end of the file, set a new end. If it ends after the allocated
        ; space, get more space.
        MOVE.L    D5,D4
        ADD.L     D7,D4
        CMP.L     fcbEOF(A1,D1.W),D4
        BLS.S     FILEWRITE.write               ; the end of the file does not change
        SUB.L     fcbPLen(A1,D1.W),D4
        BLS.S     FILEWRITE.newEnd              ; the allocated space is sufficient
        BSR.W     Alloc                         ; get all D4 bytes, or give dskFulErr
FILEWRITE.failed:
        BNE.S     FILEWRITE.getMark             ; the mark stays where Seek put it
FILEWRITE.newEnd:
        MOVE.L    D5,D4
        ADD.L     D7,D4
        MOVE.L    D4,fcbEOF(A1,D1.W)
        ; If the mark is not at the start of a block, write the first part through the cache.
FILEWRITE.write:
        MOVE.W    D5,D0
        ANDI.W    #$1FF,D0
        BEQ.S     FILEWRITE.blocks              ; at the start of a block
FILEWRITE.part:
        BSR.W     PreRdFileBlk                  ; A5 = the block in the cache
        BNE.S     FILEWRITE.result
        MOVEQ     #1,D0                         ; 1 = copy from the caller to the block
        BSR.S     DoPart
        JSR       MarkA5Block(PC)               ; the cache writes the block to the disk after this
        ; Write as many full blocks as possible directly from the buffer of the caller. CacheWrIP
        ; writes only blocks that are adjacent on the disk. Thus the loop can do this more than one
        ; time.
FILEWRITE.blocks:
        MOVE.L    D7,D4
        BEQ.S     FILEWRITE.ok                  ; no more bytes to write
        ANDI.W    #$FE00,D4                     ; only full blocks
        TST.L     D4
        BEQ.S     FILEWRITE.part                ; less than one block to move
        JSR       CacheWrIP(PC)                 ; D6 = the number of bytes written
        BNE.S     FILEWRITE.result
        BSR.S     UpdteCntPos
        BRA.S     FILEWRITE.blocks
FILEWRITE.ok:
        MOVEQ     #0,D0
        ; Other FCBs can be open for the same file. Give them the new size, also after an error.
FILEWRITE.result:
        BSR.W     AdjEOF
        MOVE.L    D5,fcbCrPs(A1,D1.W)
FILEWRITE.getMark:
        MOVE.L    fcbCrPs(A1,D1.W),ioPosOffset(A0) ; the caller always gets the mark
FILEWRITE.done:
        BRA.W     CmdDone                       ; end of the call: give the result code

;---------------------------------------------------------------------------------------------------
; UpdteCntPos                                                                               $006B50
;
; Counts the bytes that a read or a write moved.
;
; In:    D6.L  the number of bytes moved
;        A0.L  the parameter block
; Out:   D7.L  less D6: the bytes still to move
;        D5.L  plus D6: the mark
;        ioActCount  plus D6
; Uses:  D5, D7
; Apple: OS/HFS/TFSRFN1.a:566-570
;---------------------------------------------------------------------------------------------------
UpdteCntPos:
        SUB.L     D6,D7
        ADD.L     D6,ioActCount(A0)
        ADD.L     D6,D5
        RTS

;---------------------------------------------------------------------------------------------------
; DoPart                                                                                    $006B5A
;
; Copies or compares a part of one block, from the mark to the end of the block or to the end of the
; request. It does this for read, for write and for read-verify. The sign of D0 selects one of them.
;
; In:    D0.B  above 0 = write, 0 = read, below 0 = compare
;        D5.L  the mark
;        D6.L  512
;        D7.L  the bytes of the request not moved before this part
;        A0.L  the parameter block: ioBuffer, ioActCount
;        A5.L  the block in the cache
; Out:   D0.L, Z  0, or ioErr if the compare found a difference
;        D5, D7, ioActCount  changed for the bytes of this part, also if the compare finds a
;        difference
; Uses:  D0, D2, D5-D7, A3
; Apple: OS/HFS/TFSRFN1.a:574-608
;---------------------------------------------------------------------------------------------------
DoPart:
        MOVE.L    D5,D2
        ANDI.W    #$1FF,D2                      ; the offset of the mark in the block
        SUB.W     D2,D6                         ; the bytes from the mark to the end of the block
        CMP.L     D6,D7
        BCC.S     DoPart.sized
        MOVE.L    D7,D6                         ; the request ends before the block
DoPart.sized:
        MOVEA.L   ioBuffer(A0),A3
        ADDA.L    ioActCount(A0),A3             ; where the last part stopped
        BSR.S     UpdteCntPos                   ; this does not change D0
        MOVEM.L   D1/A0-A2,-(SP)
        MOVEA.L   A3,A0                         ; for a write: from the caller
        MOVEA.L   A5,A1                         ; to the block
        ADDA.W    D2,A1
        TST.B     D0
        BGT.S     DoPart.copy                   ; write
        BMI.S     DoPart.compare                ; compare
        EXG       A0,A1                         ; read: the other direction
DoPart.copy:
        MOVE.L    D6,D0
        MOVEA.L   JBlockMove,A2                 ; directly, not through the trap
        JSR       (A2)
DoPart.ok:
        MOVEQ     #0,D0
DoPart.exit:
        MOVEM.L   (SP)+,D1/A0-A2
        RTS
DoPart.compare:
        MOVEQ     #ioErr,D0                     ; the result if the loop finds a difference
        SUBQ.W    #1,D6
DoPart.nextByte:
        CMPM.B    (A0)+,(A1)+
        DBNE      D6,DoPart.nextByte
        BNE.S     DoPart.exit                   ; a difference
        BRA.S     DoPart.ok

;---------------------------------------------------------------------------------------------------
; MFSRd1stDB                                                                                $006BA2
;
; Reads the first block of the directory of an MFS volume and prepares a loop through all of its
; blocks. MFSRdNxtDB gets the others. MFS has one flat directory in adjacent blocks. Thus a counter
; is sufficient to find the next one.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        D3.W  the number of the block
;        A5.L  the block in the cache
;        MaxDB  the number of the block after the directory
; Uses:  D0, D3, D6, A5
; Name:  Apple, MFSRFN1.a:70
; Apple: OS/HFS/MFSRFN1.a:70-79
;---------------------------------------------------------------------------------------------------
MFSRd1stDB:
        MOVE.W    vcbBlLn(A2),D0                ; the number of directory blocks
        MOVE.W    vcbDirSt(A2),D3               ; the first of them
        ADD.W     D3,D0
        MOVE.W    D0,MaxDB
        BRA.S     MFSDirRead

;---------------------------------------------------------------------------------------------------
; MFSRdNxtDB                                                                                $006BB2
;
; Reads the next block of the directory of an MFS volume. The end of the directory gives dirFulErr.
; That is the correct error for a caller that looks for free space. A caller that looks for a name
; must change it.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
;        CurDB, MaxDB  the block of the last read and the end, from MFSRd1stDB
; Out:   D0.W, Z  the result code, or dirFulErr after the last block
;        D3.W  the number of the block
;        A5.L  the block in the cache
; Uses:  D0, D3, D6, A5
; Name:  Apple, MFSRFN1.a:85
; Apple: OS/HFS/MFSRFN1.a:85-91
;---------------------------------------------------------------------------------------------------
MFSRdNxtDB:
        MOVE.W    CurDB,D3
        ADDQ.W    #1,D3
        CMP.W     MaxDB,D3
        BCS.S     MFSDirRead                    ; a block of the directory: read it
        MOVEQ     #dirFulErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MFSDirRead                                                                                $006BC2
;
; Gets a directory block of an MFS volume from the control cache, and records it as the current
; directory block. The instructions after the BSR are a subroutine for ReadBlock.
;
; In:    D3.W  the number of the block on the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Name:  Apple, MFSRFN1.a:96
; Apple: OS/HFS/MFSRFN1.a:96-100
;---------------------------------------------------------------------------------------------------
MFSDirRead:
        MOVE.W    D3,CurDB
        BSR.W     ReadBlock
        MOVEA.L   SysCtlCPtr,A1
        BRA.S     MFSMapR2

;---------------------------------------------------------------------------------------------------
; MFSVolRead                                                                                $006BD0
;
; Gets a block of the master directory or of the block map of an MFS volume, from the volume cache.
; The BRA after the BSR is the start of a subroutine for ReadBlock.
;
; In:    D3.W  the number of the block on the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the block in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Name:  Apple, MFSRFN1.a:105
; Apple: OS/HFS/MFSRFN1.a:105-107
;
;---------------------------------------------------------------------------------------------------
MFSVolRead:
        BSR.W     ReadBlock
        BRA.S     MFSMapR1

;---------------------------------------------------------------------------------------------------
; MFSMapRead                                                                                $006BD6
;
; Gets a cache buffer for a block of the master directory or the block map of an MFS volume, but
; does not read the block. The caller writes a full new block into the buffer. The instructions
; after the BSR are a subroutine for ReadBlock, and the routines before this one share its end.
;
; In:    D3.W  the number of the block on the volume
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        A5.L  the buffer in the cache
;        D6.L  512
; Uses:  D0, D6, A5
; Apple: OS/HFS/MFSRFN1.a:112-122
;---------------------------------------------------------------------------------------------------
MFSMapRead:
        BSR.W     ReadBlock
        MOVEQ     #kGBnoRead,D1
MFSMapR1:
        MOVEA.L   SysVolCPtr,A1
MFSMapR2:
        MOVEQ     #0,D2
        MOVE.W    D3,D2
        MOVE.W    vcbVRefNum(A2),D0             ; below 0: a block of the volume, not of a file
        RTS                                     ; to ReadBlock

;---------------------------------------------------------------------------------------------------
; FlushFile                                                                                 $006BEA
;
; The _FlushFile trap: writes all changed data of an open file to the disk. It also puts the size
; and the date into the directory, but the cache can keep the directory blocks in memory
; (VFLUSHCACHE). It is a close that stops before the routine makes the FCB free.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:129-131
;---------------------------------------------------------------------------------------------------
FlushFile:
        BSR.W     FSQueue
        ST        FlushOnly                     ; FClose must not close
        BRA.S     FlCls1

;---------------------------------------------------------------------------------------------------
; FILECLOSE                                                                                 $006BF4
;
; The _Close call for a file. All the work is in FClose.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:229-239
;---------------------------------------------------------------------------------------------------
FILECLOSE:
        BSR.W     FSQueue
        CLR.B     FlushOnly
FlCls1:
        BSR.W     RfNCall                       ; (A1,D1.W) = the FCB, A2 = the VCB
        BEQ.S     FILECLOSE.close
        ; A file on an offline volume can close. Its data went to the disk when the volume went
        ; offline.
        CMPI.W    #volOffLinErr,D0
        BNE.S     FILECLOSE.exit
FILECLOSE.close:
        BSR.S     FClose
FILECLOSE.exit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; FClose                                                                                    $006C0E
;
; Closes a file, or only flushes it. If the file changed, the routine gives back the blocks that the
; file does not use. It also writes the size, the extents and the date into the directory. Then it
; writes the changed blocks in the cache. At the end it clears the FCB, also after most errors. A
; resource fork gets a copy of its catalog record in its first block. This copy helps a program that
; repairs a damaged disk (Technical Note 74). Thus do not put other data at the start of that fork.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum: the offset of the FCB in the table
;        A2.L  the VCB
;        A6.L  the file system stack
;        FlushOnly  not 0 = flush, but do not close
; Out:   D0.W, Z  the result code. The routine ignores an error of FlushCache
; Uses:  D0, and D6 for an MFS file
; Name:  Apple, TFSRFN2.a:292
; Apple: OS/HFS/TFSRFN2.a:296-530
;---------------------------------------------------------------------------------------------------
FClose:
        MOVE.L    (SP)+,-(A6)                   ; the stack must be empty while the disk works
        MOVEM.L   D1-D3/A0-A5,-(A6)
        BSR.W     TFSVCBTst
        BNE.W     FClose.mfs
        ; A file with a B-tree control block (BTCB) is a B-tree. First write the tree, or close it.
        ; The BLS is an error in this ROM. It does not do the step for the extents tree and the
        ; catalog (numbers 3 and 4), and does it for B-trees of the user. Apple's source of 1994 has
        ; BHS. Its notes of 1987-08-19 tell that FClose did not release the control blocks at an
        ; eject, at an offline and at the removal of a volume. A patch for the SE corrects it:
        ; PatchSEROM.a:2272-2436. System 4.2 is the first one with this patch.
        TST.L     fcbBTCBPtr(A1,D1.W)
        BEQ.S     FClose.notTree                ; not a B-tree
        CMPI.L    #fsUsrCNID,fcbFlNm(A1,D1.W)
        BLS.S     FClose.notTree
        MOVE.W    D1,D0
        TST.B     FlushOnly
        BNE.S     FClose.flushTree
        JSR       BTClose(PC)                   ; this also writes the tree
        BRA.S     FClose.treeDone
FClose.flushTree:
        JSR       BTFlush(PC)
FClose.treeDone:
        BNE.W     FClose.exit                   ; an error: the file stays open
        ; No work on the directory or the cache for an offline volume, and none for the files with
        ; numbers below 16. These are parts of the volume itself, and the catalog has no record
        ; for them.
FClose.notTree:
        MOVEQ     #0,D0
        TST.W     vcbDrvNum(A2)                 ; 0 = offline
        BEQ.W     FClose.free
        CMPI.L    #fsUsrCNID,fcbFlNm(A1,D1.W)
        BCS.W     FClose.free
        BCLR      #fcbModBit,fcbMdRByt(A1,D1.W)
        BEQ.W     FClose.flush                  ; the file did not change
        ; Give back the blocks after the physical end. EXTENDFILE and SETEOF can keep such blocks in
        ; the extents. The source of 1994 differs here: it has no round-up to a clump (those lines
        ; are comments there), and it does not truncate if a second path to the same fork is open.
        ; A fault: this ROM does not look for a second path. The second FCB does not change, but the
        ; last blocks of its extents are free. A different file can get these blocks. A write
        ; through the second path then goes into that file. This needs shared access for the 2
        ; paths. A patch for the SE in System 7 corrects this (FileMgrPatches.a:3961-4044).
        BSR.W     TstMod1                       ; is it possible to write to the file?
        BNE.S     FClose.catalog                ; no: only write the catalog record
        MOVE.L    fcbPLen(A1,D1.W),D3
        BTST      #fcbOwnClp,fcbMdRByt(A1,D1.W)
        BEQ.S     FClose.truncate               ; always: _Open sets the bit, but SetupFCB clears it
        MOVEM.L   D0-D1,-(SP)
        MOVE.L    D3,D0
        MOVE.L    fcbClmpSize(A1,D1.W),D1
        BSR.W     RoundAlloc                    ; D0 = allocation blocks for a full number of clumps
        MOVE.L    vcbAlBlkSiz(A2),D1
        MULU.W    D1,D0
        MOVE.L    D0,D3                         ; the physical end, rounded up to a clump
        MOVEM.L   (SP)+,D0-D1
FClose.truncate:
        MOVEQ     #0,D2                         ; 0 = free all blocks after D3
        JSR       TRUNCATEFILE(PC)
        BNE.W     FClose.flushErr
        BCLR      #fcbModBit,fcbMdRByt(A1,D1.W) ; TRUNCATEFILE set it again
        ; Find the record of the file in the catalog.
FClose.catalog:
        MOVE.L    A1,-(A6)
        MOVE.L    fcbDirID(A1,D1.W),D0
        LEA       fcbCName(A1,D1.W),A0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       CMGETCN(PC)                   ; A0 = the key, A1 = the record, D2 = the hint
        MOVEA.L   A1,A5
        MOVEA.L   (A6)+,A1
        BNE.W     FClose.flushErr               ; the MOVEAs do not change the flags
        ; Copy the first three extents to the fields of the correct fork.
        MOVEM.L   A0-A1,-(SP)
        LEA       fcbExtRec(A1,D1.W),A0
        LEA       filExtRec(A5),A3
        BTST      #fcbFlgRBit,fcbFlags(A1,D1.W) ; the resource fork?
        BEQ.S     FClose.extents
        LEA       filRExtRec(A5),A3
FClose.extents:
        MOVEA.L   A3,A1
        MOVEQ     #lenxdr,D0
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        ; Copy the start block and the sizes, set the date, and write the record.
        LEA       filStBlk(A5),A3
        BSR.W     UpDatFlNtry
        MOVE.L    Time,filMdDat(A5)             ; the date of this change
        JSR       CMUpdateCN(PC)
        BNE.S     FClose.flushErr
        ; A resource fork of 128 bytes or more has a system area at offset 16. Put a copy of the
        ; catalog record there, from offset 48: name, Finder data, date of creation and the size of
        ; each fork.
        BTST      #fcbFlgRBit,fcbFlags(A1,D1.W)
        BEQ.S     FClose.flush
        CMPI.L    #$80,fcbEOF(A1,D1.W)          ; is there space for the copy?
        BCS.S     FClose.flush
        MOVEM.L   D1/A1,-(A6)
        MOVEA.L   A0,A3                         ; the key
        MOVEA.L   vcbBufAdr(A2),A1
        MOVE.W    D1,D0                         ; the refnum
        MOVEQ     #0,D1
        MOVEQ     #0,D2                         ; block 0 of the file
        JSR       GetBlock(PC)
        BNE.S     FClose.noCopy                 ; the routine ignores this error
        MOVE.L    A0,-(SP)
        LEA       rhdCopy(A0),A1
        LEA       ckrCName(A3),A0
        MOVEQ     #$20,D0                       ; the name: a string of 31 characters
        _BlockMove
        MOVEQ     #$20,D0                       ; _BlockMove changed D0
        ADDA.L    D0,A1
        LEA       filFlags(A5),A0
        MOVEQ     #$12,D0                       ; the flags and the first Finder data
        _BlockMove
        MOVEQ     #$12,D0
        ADDA.L    D0,A1
        LEA       filFndrInfo(A5),A0
        MOVEQ     #$10,D0                       ; more Finder data
        _BlockMove
        MOVEQ     #$10,D0
        ADDA.L    D0,A1
        MOVE.L    filCrDat(A5),(A1)+
        MOVE.L    filLgLen(A5),(A1)+
        MOVE.L    filRLgLen(A5),(A1)+
        MOVEA.L   (SP)+,A0
        MOVEA.L   vcbBufAdr(A2),A1
        MOVEQ     #kRBdirty,D1                  ; the cache must write the block
        JSR       RelBlock(PC)
FClose.noCopy:
        MOVEM.L   (A6)+,D1/A1
FClose.flush:
        MOVEQ     #0,D0
        ; Write the changed blocks of the file. If the file closes, the cache must also release the
        ; blocks, because another file can get this refnum.
FClose.flushErr:
        MOVEM.L   D0-D1/A1,-(A6)
        MOVE.W    D1,D0                         ; the refnum
        MOVEQ     #0,D1                         ; keep the blocks
        TST.B     FlushOnly
        BNE.S     FClose.trashSet
        MOVEQ     #kFCtrash,D1
FClose.trashSet:
        MOVEA.L   vcbBufAdr(A2),A1
        JSR       FlushCache(PC)
        BSR.W     TFSVCBTst
        BEQ.S     FClose.restore
        BSR.W     MFSCtlFlush                   ; MFS: the directory blocks also, if only a small number of buffers is free
FClose.restore:
        MOVEM.L   (A6)+,D0-D1/A1
        ; Clear the FCB. A file number of 0 makes it free.
FClose.free:
        TST.B     FlushOnly
        BNE.S     FClose.exit
        LEA       0(A1,D1.W),A3
        MOVEQ     #fcbEntLen/2-1,D2
FClose.clear:
        CLR.W     (A3)+
        DBF       D2,FClose.clear
FClose.exit:
        MOVEM.L   (A6)+,D1-D3/A0-A5
        MOVE.L    (A6)+,-(SP)                   ; the return address comes back
        TST.W     D0
        RTS
        ; For MFS, find the file in the directory block that Open recorded in the FCB, and write the
        ; new sizes there.
FClose.mfs:
        BCLR      #fcbModBit,fcbMdRByt(A1,D1.W)
        BEQ.S     FClose.flush                  ; the file did not change
        MOVE.W    fcbFlPos(A1,D1.W),D3          ; the block of the directory entry
        BSR.W     MFSDirRead
        BNE.S     FClose.flushErr
        MOVEQ     #0,D0                         ; the first entry of the block
        MOVE.L    fcbFlNm(A1,D1.W),D3
FClose.entry:
        CMP.L     flFlNum(A5,D0.W),D3
        BEQ.S     FClose.found
        BSR.W     GtNxEntry                     ; D0 = the next entry
        BCS.S     FClose.entry
        MOVEQ     #fnfErr,D0                    ; no entry for this file
        BRA.S     FClose.flushErr
FClose.found:
        LEA       flStBlk(A5,D0.W),A3
        BSR.S     UpDatFlNtry
        MOVE.L    Time,flMdDat(A5,D0.W)         ; the date of this change
        JSR       MarkA5Block(PC)               ; the cache must write the block
        BRA.S     FClose.flush

;---------------------------------------------------------------------------------------------------
; UpDatFlNtry                                                                               $006DD8
;
; Copies the start block, the logical size and the physical size from an FCB to the fields of its
; fork. In the catalog record, in the MFS directory entry and in the block of _GetFileInfo, the
; resource fork fields are 10 bytes after those of the data fork. Thus one routine is sufficient for
; the three.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum
;        A3.L  the field for the start block of the data fork
; Out:   none
; Uses:  D3, A3
; Apple: OS/HFS/TFSRFN2.a:535-547
;---------------------------------------------------------------------------------------------------
UpDatFlNtry:
        MOVE.L    A4,-(SP)
        LEA       fcbFlags(A1,D1.W),A4
        MOVE.W    (A4)+,D3
        LSL.W     #7,D3                         ; fcbFlgRBit to the carry
        BCC.S     UpDatFlNtry.copy              ; the data fork
        ADDA.W    #$A,A3                        ; to the fields of the resource fork
UpDatFlNtry.copy:
        MOVE.W    (A4)+,(A3)+                   ; fcbSBlk
        MOVE.L    (A4)+,(A3)+                   ; fcbEOF
        MOVE.L    (A4)+,(A3)+                   ; fcbPLen
        MOVEA.L   (SP)+,A4
        RTS

;---------------------------------------------------------------------------------------------------
; GetEOF                                                                                    $006DF2
;
; The _GetEOF trap: gives the logical size of an open file.
;
; In:    A0.L  the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioLEOF  the logical size, if there is no error
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:567-574
;---------------------------------------------------------------------------------------------------
GetEOF:
        BSR.W     FSQueue
        BSR.S     RfNCall                       ; (A1,D1.W) = the FCB
        BNE.S     GetEOF.exit
        MOVE.L    fcbEOF(A1,D1.W),ioLEOF(A0)
GetEOF.exit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; RfNCall                                                                                   $006E04
;
; Finds the FCB for a refnum, through a vector in low memory. The vector is an entry of the OS trap
; table. Thus the System can replace the routine. In the ROM, it is VRFNCALL.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   as VRFNCALL
; Uses:  D0-D2, A1, A2
; Name:  Apple, TFSRFN2.a:604
; Apple: OS/HFS/TFSRFN2.a:604-606
;---------------------------------------------------------------------------------------------------
RfNCall:
        MOVE.L    JRfNCall,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VRFNCALL                                                                                  $006E0A
;
; Finds the FCB for the refnum in a parameter block, and makes sure that its volume is available.
; Almost each call on an open file starts here. A refnum is the offset of the FCB in the FCB table.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   D0.W, Z  0, rfNumErr, fnOpnErr, volOffLinErr, or extFSErr (the volume is of an external
;        file system)
;        D1.L  the refnum
;        D2.L  the file number
;        A1.L  the FCB table: (A1,D1.W) is the FCB
;        A2.L  the VCB, only if the refnum is good
;        ReqstVol  the VCB, also for an external file system
; Uses:  D0-D2, A1, A2
; Apple: OS/HFS/TFSRFN2.a:607-623
;---------------------------------------------------------------------------------------------------
VRFNCALL:
        MOVEA.L   FCBSPtr,A1
        MOVEQ     #0,D1
        MOVE.W    ioRefNum(A0),D1
        BSR.S     CkFileRfn
        BNE.S     VRFNCALL.exit                 ; D0 = the error
        MOVE.L    fcbFlNm(A1,D1.W),D2
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVE.L    A2,ReqstVol
        BSR.W     ExtOffLinCk
VRFNCALL.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CkFileRfn                                                                                 $006E2C
;
; Examines a refnum before the code uses it as an offset. The FCB table starts with a word that has
; its length. Each FCB has 94 bytes. Thus a good refnum is 2 more than a multiple of 94.
;
; In:    D1.W  the refnum
;        A1.L  the FCB table
; Out:   D0.L, Z  0, rfNumErr (not a refnum) or fnOpnErr (the FCB is free)
; Uses:  D0, D2
; Name:  Apple, TFSRFN2.a:627
; Apple: OS/HFS/TFSRFN2.a:627-644
;---------------------------------------------------------------------------------------------------
CkFileRfn:
        MOVEQ     #rfNumErr,D0
        MOVEQ     #0,D2
        MOVE.W    D1,D2
        DIVU.W    #fcbEntLen,D2
        SWAP      D2                            ; the remainder
        SUBQ.W    #2,D2
        BNE.S     CkFileRfn.exit
        CMP.W     (A1),D1                       ; after the end of the table?
        BCC.S     CkFileRfn.exit
        MOVEQ     #fnOpnErr,D0
        TST.L     fcbFlNm(A1,D1.W)              ; 0 = a free FCB
        BEQ.S     CkFileRfn.exit
        MOVEQ     #0,D0                         ; good
CkFileRfn.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TstMod                                                                                    $006E4E
;
; Makes sure that the caller can write to an open file, through a vector in the OS trap table. In
; the ROM, the vector has the address of VTSTMOD.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   as VTSTMOD
; Uses:  D0-D2, A1, A2
; Name:  Apple, TFSRFN2.a:664
; Apple: OS/HFS/TFSRFN2.a:664-666
;---------------------------------------------------------------------------------------------------
TstMod:
        MOVE.L    JTstMod,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VTSTMOD                                                                                   $006E54
;
; Finds the FCB for a refnum and makes sure that the caller can write to the file. If the FCB is
; good, the routine continues in TstMod1.
;
; In:    A0.L  the parameter block: ioRefNum
; Out:   D0.W, Z  0, an error of VRFNCALL, or an error of TstMod1
;        D1, D2, A1, A2  as VRFNCALL
; Uses:  D0-D2, A1, A2
; Apple: OS/HFS/TFSRFN2.a:667-670
;---------------------------------------------------------------------------------------------------
VTSTMOD:
        BSR.S     RfNCall
        BNE.S     TMExit                        ; not a good refnum

;---------------------------------------------------------------------------------------------------
; TstMod1                                                                                   $006E58
;
; Makes sure that it is possible to write to an open file. The file must be open for write, and the
; volume must not have a lock. FClose uses this entry, because it has no parameter block.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum
;        A2.L  the VCB
; Out:   D0.W, Z  0, wrPermErr, or the lock error of CVFlgs (wPrErr or vLckdErr)
; Uses:  D0
; Name:  Apple, TFSRFN2.a:672
; Apple: OS/HFS/TFSRFN2.a:672-679
;---------------------------------------------------------------------------------------------------
TstMod1:
        MOVEQ     #wrPermErr,D0
        BTST      #fcbWrtBit,fcbMdRByt(A1,D1.W) ; open for write?
        BEQ.S     TMExit
        BSR.W     CVFlgs                        ; is there a lock on the volume?
TMExit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetFCBInfo                                                                                $006E6A
;
; The _GetFCBInfo call: gives data about an open file. The caller selects the file with a refnum, or
; with an index to list all open files. If the file is on a volume of an external file system, the
; result is extFSErr. That system then gets the call.
;
; In:    A0.L  the parameter block: ioRefNum, ioVRefNum, ioFCBIndx, ioFileName (0 = no name wanted)
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult
;        ioRefNum, ioFCBFlNm to ioFCBParID  the data of the FCB, and the name of the file at
;        ioFileName
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:706-737
;---------------------------------------------------------------------------------------------------
GetFCBInfo:
        BSR.W     FSQueue
        BSR.S     FndFCB                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     GetFCBInfo.exit               ; no such file
        MOVE.W    D1,ioRefNum(A0)               ; for a caller that gave an index
        LEA       0(A1,D1.W),A3
        MOVE.L    A0,-(SP)
        LEA       ioFCBFlNm(A0),A1
        MOVEA.L   A3,A0
        ; The first 20 bytes of an FCB have the same order as the fields of the parameter block.
        ; They are file number, flags, start block, logical size, physical size, mark.
        MOVEQ     #ioFIStILen,D0
        _BlockMove
        MOVEA.L   (SP)+,A0
        MOVE.W    vcbVRefNum(A2),ioFCBVRefNum(A0)
        MOVE.L    fcbClmpSize(A3),ioFCBClpSiz(A0)
        MOVE.L    fcbDirID(A3),ioFCBParID(A0)
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GetFCBInfo.noName             ; the caller wants no name
        MOVEA.L   D0,A1
        MOVE.L    A0,-(SP)
        LEA       fcbCName(A3),A0
        MOVEQ     #1,D0                         ; the length byte and the characters
        ADD.B     (A0),D0
        _BlockMove
        MOVEA.L   (SP)+,A0
GetFCBInfo.noName:
        MOVE.L    A2,ReqstVol                   ; an external file system finds its volume here
        MOVE.L    A3,D1                         ; and the address of the FCB in D1
        BSR.W     CkExtFS                       ; 0 or extFSErr
GetFCBInfo.exit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; FndFCB                                                                                    $006EBE
;
; Finds the open file that _GetFCBInfo wants. An index counts only the files of one volume if the
; caller gives a volume. It does not count the extents tree and the catalog of HFS volumes. An odd
; refnum stops the system with an address error. The routine reads the VCB address from the FCB,
; also if CkFileRfn gives an error for the refnum.
;
; In:    A0.L  the parameter block: ioRefNum, ioVRefNum, ioFCBIndx (0 = use the refnum)
; Out:   D0.W, Z  0, rfNumErr, fnOpnErr (also: the index is too large), or nsvErr (no such volume)
;        D1.W  the refnum
;        A1.L  the FCB table
;        A2.L  the VCB, if there is no error
; Uses:  D0-D3, A1-A3, and what PMSPHook changes
; Apple: OS/HFS/TFSRFN2.a:739-781
;---------------------------------------------------------------------------------------------------
FndFCB:
        MOVEA.L   FCBSPtr,A1
        MOVE.W    ioRefNum(A0),D1
        MOVE.W    ioFCBIndx(A0),D0
        BEQ.S     FndFCB.found                  ; no index: use the refnum
        MOVEQ     #0,D2
        MOVE.W    ioVRefNum(A0),D2              ; 0 = files of all volumes
        BEQ.S     FndFCB.allVolumes
        MOVE.W    D2,D0
        BSR.W     DtrmV1                        ; A2 = the VCB for a volume, drive or working directory
        BNE.S     FndFCB.exit                   ; no such volume
        MOVE.L    A2,D2                         ; count only files on this volume
        MOVE.W    ioFCBIndx(A0),D0              ; the call changed D0
        ; Count the FCBs that are in use until the index is 0.
FndFCB.allVolumes:
        BSR.W     Gt1stFCB                      ; the first FCB
FndFCB.nextFCB:
        MOVE.L    fcbFlNm(A1,D1.W),D3
        BEQ.S     FndFCB.skip                   ; a free FCB
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        BSR.W     TFSVCBTst
        BNE.S     FndFCB.userFile               ; MFS: all file numbers are correct
        CMPI.L    #fsUsrCNID,D3                 ; HFS: below 16 are the control files of the volume
        BCS.S     FndFCB.skip
FndFCB.userFile:
        TST.L     D2
        BEQ.S     FndFCB.match                  ; all volumes
        CMP.L     fcbVPtr(A1,D1.W),D2
        BNE.S     FndFCB.skip
FndFCB.match:
        SUBQ.W    #1,D0
        BEQ.S     FndFCB.found
FndFCB.skip:
        BSR.W     GtNxtFCB                      ; the next FCB, carry = there is one
        BCS.S     FndFCB.nextFCB
        MOVEQ     #fnOpnErr,D0
        BRA.S     FndFCB.exit
FndFCB.found:
        BSR.W     CkFileRfn
        ; This instruction also operates with a bad refnum. An odd one gives an address error.
        MOVEA.L   fcbVPtr(A1,D1.W),A2
FndFCB.exit:
        TST.W     D0
        RTS
LockRng:
        ; The _LockRng and _UnlockRng calls (Apple: OS/HFS/TFSRFN2.a:804-823). On a local volume
        ; they lock no bytes: they only make sure that the file is open and give no error. For a
        ; volume of an external file system the result is extFSErr, and that system gets the call.
        ; In:   A0.L  the parameter block: ioRefNum. D1.W  the trap word
        ; Out:  D0.W  the result code, also in ioResult
        BSR.W     FSQueue
        BSR.W     RfNCall
        BNE.S     FndFCB.lockExit
        MOVEQ     #0,D0
FndFCB.lockExit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; toAlloc                                                                                   $006F32
;
; Gives a file more space, for _Allocate and _AllocContig. The calls have the same code, and bit 9
; of the trap word shows the difference. An MFS volume ignores the bit.
;
; In:    D4.L  the number of bytes to add
;        A0.L  the parameter block: ioTrap
;        A1.L, D1.W  the FCB
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        D6.L  the number of bytes added
; Uses:  D0, D6
; Apple: OS/HFS/TFSRFN2.a:909-917
;---------------------------------------------------------------------------------------------------
toAlloc:
        MOVEQ     #0,D0                         ; no options: one piece first, then smaller pieces
        BSR.W     TFSVCBTst
        BNE.W     AllocSt                       ; MFS
        BSR.W     TFSBitTst                     ; bit 9 of the trap word
        BEQ.S     toAlloc.extend
        MOVEQ     #kEFContig,D0
toAlloc.extend:
        BRA.W     AllocTFS

;---------------------------------------------------------------------------------------------------
; FILEALLOC                                                                                 $006F48
;
; The _Allocate and _AllocContig calls: give an open file more space on the disk, but do not change
; its logical size. If the disk does not have all the space, the result is dskFulErr. _Allocate then
; keeps the space that it got. On an HFS volume it does not say how much: after an error from
; toAlloc, the routine does not write ioActCount and does not call AdjEOF.
;
; In:    A0.L  the parameter block: ioRefNum, ioReqCount
;        D1.W  the trap word: bit 9 set = the space must be in one piece
; Out:   D0.W  the result code, also in ioResult
;        ioActCount  the number of bytes added, a multiple of the allocation block size
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:919-944
;---------------------------------------------------------------------------------------------------
FILEALLOC:
        BSR.W     FSQueue
        BSR.W     TstMod                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     FILEALLOC.exit                ; the caller cannot write to the file
        MOVEQ     #0,D6                         ; no bytes added
        MOVE.L    ioReqCount(A0),D4
        BEQ.S     FILEALLOC.report
        ; With no free blocks, do not call toAlloc at all, for HFS or MFS. In Apple's source, this
        ; test is a repair for an error in the code for MFS.
        TST.W     vcbFreeBks(A2)
        BEQ.S     FILEALLOC.report              ; the disk is full
        BSR.S     toAlloc
        BNE.S     FILEALLOC.exit
FILEALLOC.report:
        MOVE.L    D6,ioActCount(A0)
        BSR.S     AdjEOF                        ; give the size to the other FCBs of the file
        MOVEQ     #dskFulErr,D0
        CMP.L     ioReqCount(A0),D6             ; did the caller get all the bytes?
        BCS.S     FILEALLOC.exit
        MOVEQ     #0,D0
FILEALLOC.exit:
        BRA.W     CmdDone

;---------------------------------------------------------------------------------------------------
; SETEOF                                                                                    $006F78
;
; The _SetEOF call: sets the logical size of an open file. A larger size gets more blocks, and a
; smaller size gives blocks back. Bit 9 of the trap word makes it the physical size. Then the
; logical size only changes if it is larger than the new size.
;
; In:    A0.L  the parameter block: ioRefNum, ioLEOF
;        D1.W  the trap word
; Out:   D0.W  the result code, also in ioResult. After dskFulErr the size is not changed
; Uses:  D0-D2, A0, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/TFSRFN2.a:985-1057
;---------------------------------------------------------------------------------------------------
SETEOF:
        BSR.W     FSQueue
        BSR.W     TstMod                        ; (A1,D1.W) = the FCB, A2 = the VCB
        BNE.S     SETEOF.exit                   ; the caller cannot write to the file
        MOVE.L    ioLEOF(A0),D7
        MOVE.L    D7,D4
        SUB.L     fcbPLen(A1,D1.W),D4
        BHI.S     SETEOF.longer                 ; more space is necessary
        BCS.S     SETEOF.shorter                ; less space is sufficient
SEOFOK:
        ; The space is correct. Set the logical size, and move the mark back if it is after the new
        ; end.
        BSR.W     TFSBitTst                     ; bit 9 of the trap word
        BEQ.S     SETEOF.setEOF                 ; a logical size
        CMP.L     fcbEOF(A1,D1.W),D7
        BCC.S     SETEOF.done                   ; the logical size is in the new space
SETEOF.setEOF:
        MOVE.L    D7,fcbEOF(A1,D1.W)
        CMP.L     fcbCrPs(A1,D1.W),D7
        BCC.S     SETEOF.done
        MOVE.L    D7,fcbCrPs(A1,D1.W)           ; the mark was after the new end
SETEOF.done:
        BSR.S     AdjEOF                        ; give the size to the other FCBs of the file
        MOVEQ     #0,D0
SETEOF.exit:
        BRA.W     CmdDone
        ; Less space. For HFS, TRUNCATEFILE frees the blocks.
SETEOF.shorter:
        BSR.W     TFSVolTst                     ; A2 = the VCB. HFS or MFS?
        BNE.S     MFSShrtnF                     ; MFS
        MOVE.L    D7,D4
        MOVE.L    D4,D3                         ; the new size
        ; This option frees full extents only. FClose frees the last blocks. A program that makes a
        ; file short and then long again does not make the disk do the work two times.
        MOVEQ     #kTFTrunExt,D2
        JSR       TRUNCATEFILE(PC)
        BNE.S     SETEOF.exit
ShrtnTrash:
        ; The cache can have changed blocks from the part that is free after this. Remove them,
        ; because another file can get these disk blocks. If the cache wrote them after that, the
        ; data of that file would be gone.
        MOVEM.L   D0-D2,-(A6)
        MOVE.W    D1,D0                         ; the refnum
        MOVE.L    fcbPLen(A1,D1.W),D1           ; from the new end
        MOVEQ     #-1,D2                        ; to the end of the file
        JSR       TrashBlocks(PC)
        MOVEM.L   (A6)+,D0-D2
        BRA.S     SEOFOK
SETEOF.longer:
        JSR       Alloc(PC)                     ; get D4 bytes, or dskFulErr
        BNE.S     SETEOF.exit
        BRA.S     SEOFOK

;---------------------------------------------------------------------------------------------------
; AdjEOF                                                                                    $006FE2
;
; Gives the size of one FCB to all other FCBs of the same file, through a vector in the OS trap
; table. In the ROM, the vector has the address of VADJEOF.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum of the FCB with the new size
; Out:   none
; Uses:  none
; Name:  Apple, TFSRFN2.a:1081
; Apple: OS/HFS/TFSRFN2.a:1081-1083
;---------------------------------------------------------------------------------------------------
AdjEOF:
        MOVE.L    JAdjEOF,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VADJEOF                                                                                   $006FE8
;
; Gives the size, the start block and the extents of one FCB to all FCBs that are open for the same
; fork of the same file. Each open has a different FCB, and a change through one of them must go to
; the others. It also marks the FCB as changed. Thus FClose writes the directory.
;
; In:    A1.L  the FCB table
;        D1.W  the refnum of the FCB with the new size
; Out:   none
; Uses:  none
; Apple: OS/HFS/TFSRFN2.a:1084-1118
;---------------------------------------------------------------------------------------------------
VADJEOF:
        MOVEM.L   D0-D6/A0-A5,-(SP)
        ADDA.W    D1,A1
        MOVE.L    (A1)+,D2                      ; fcbFlNm
        BSET      #fcbModBit,(A1)               ; fcbMdRByt
        MOVE.W    (A1),D0                       ; fcbFlags
        ; One MOVEM gets fcbSBlk to D3, fcbEOF to D4, fcbPLen to D5, the mark to D6 and fcbVPtr to
        ; A2. The flags and the start block come as one long in D3.
        MOVEM.L   (A1)+,D3-D6/A2
        MOVE.W    D0,D6                         ; the mark is not necessary: keep the flags there
        LEA       fcbExtRec-fcbBfAdr(A1),A1     ; A1 points to fcbBfAdr
        MOVEM.L   (A1)+,A3-A5                   ; the three extents
        BSR.W     Gt1stMatch                    ; the first FCB with this file number and VCB
        BNE.S     VADJEOF.exit                  ; none
VADJEOF.nextFCB:
        LEA       fcbFlags(A1,D1.W),A0
        MOVE.W    (A0)+,D0
        EOR.W     D6,D0                         ; which flags are different?
        LSL.W     #7,D0                         ; fcbFlgRBit to the carry
        BCS.S     VADJEOF.otherFork             ; the other fork
        MOVE.W    D3,(A0)+                      ; fcbSBlk
        MOVE.L    D4,(A0)+                      ; fcbEOF
        MOVE.L    D5,(A0)+                      ; fcbPLen
        ; MOVEM to memory has no (A0)+ form. Thus A0 goes to the end of the extents, and the MOVEM
        ; goes down from there.
        LEA       fcbExtRec+lenxdr-fcbCrPs(A0),A0
        MOVEM.L   A3-A5,-(A0)
VADJEOF.otherFork:
        BSR.W     GtNxtMatch
        BEQ.S     VADJEOF.nextFCB
VADJEOF.exit:
        MOVEM.L   (SP)+,D0-D6/A0-A5
        RTS
MFSShrtnF:
        ; The part of SETEOF that makes an MFS file shorter (Apple: OS/HFS/MFSRFN2.a:31-57). It
        ; follows the chain of blocks in the block map to the new last block, marks that block as
        ; the end, and frees the others.
        ; In:   D7.L = the new logical size. A1, D1.W = the FCB. A2 = the VCB
        MOVEQ     #0,D6                         ; the new physical size
        MOVE.W    fcbSBlk(A1,D1.W),D3
        MOVE.L    vcbAlBlkSiz(A2),D2
        MOVE.L    D7,D4
        BNE.S     VADJEOF.count                 ; the file keeps some blocks
        CLR.W     fcbSBlk(A1,D1.W)              ; size 0: free the full chain
        BRA.S     VADJEOF.free
VADJEOF.nextBlock:
        MOVE.W    D5,D3
VADJEOF.count:
        ADD.L     D2,D6                         ; one more block for the file
        BSR.W     GtNxBlk                       ; D5 = the block after D3
        SUB.L     D2,D4
        BHI.S     VADJEOF.nextBlock             ; the new end is not in this block
        CMP.L     fcbPLen(A1,D1.W),D6           ; does the file have more blocks than that?
        BCC.W     SEOFOK                        ; no: keep the space
        MOVE.W    D5,-(SP)                      ; the first block to free
        MOVEQ     #1,D5                         ; 1 = the last block of a file
        BSR.W     SubMrk
        MOVE.W    (SP)+,D3
VADJEOF.free:
        BSR.W     DAlBlks
        MOVE.L    D6,fcbPLen(A1,D1.W)
        MOVE.L    D6,D4                         ; not necessary: no code after this uses D4
        BRA.W     ShrtnTrash

;---------------------------------------------------------------------------------------------------
; Alloc                                                                                     $007070
;
; Gives a file more space: all of the bytes, or none and dskFulErr. FILEWRITE and SETEOF use it. An
; MFS file goes to MFSAlloc.
;
; In:    D4.L  the number of bytes to add
;        A1.L, D1.W  the FCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
;        D6.L  the number of bytes added
;        A2.L  the VCB
; Uses:  D0, D6, A2
; Name:  Apple, TFSRFN3.a:82
; Apple: OS/HFS/TFSRFN3.a:82-94
;---------------------------------------------------------------------------------------------------
Alloc:
        BSR.W     TFSVolTst                     ; A2 = the VCB. HFS or MFS?
        BNE.W     MFSAlloc
        MOVEQ     #kEFAll,D0
AllocTFS:
        ; toAlloc enters here with its own options in D0. D3 of the caller and the return address go
        ; to the file system stack, because the stack must be empty while the disk works.
        MOVE.L    (SP)+,-(A6)
        MOVE.L    D3,-(A6)
        MOVE.W    D0,D3                         ; the options
        JSR       EXTENDFILE(PC)
        MOVE.L    (A6)+,D3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; Lg2Phys                                                                                   $00708C
;
; Finds the disk blocks for a position in a file, through a vector in the OS trap table. In the ROM,
; the vector has the address of VLG2PHYS.
;
; In:    as VLG2PHYS
; Out:   as VLG2PHYS
; Uses:  D0, D3, D6, A2
; Apple: OS/HFS/MFSRFN3.a:58-64
;---------------------------------------------------------------------------------------------------
Lg2Phys:
        MOVE.L    JLg2Phys,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VLG2PHYS                                                                                  $007092
;
; Finds where a part of a file is on the disk, and how many bytes after that are adjacent. The cache
; then moves them in one disk operation. For HFS this is MapFBlock. For MFS the routine here follows
; the chain in the block map. The MFS code calculates disk block numbers as words. Thus a volume can
; have at most 65535 blocks of 512 bytes.
;
; In:    A1.L, D1.W  the FCB
;        D4.L  the number of bytes wanted, a multiple of 512 and not 0
;        D5.L  the position in the file, a multiple of 512
; Out:   D0.W  MFS: 0, or fxRangeErr if the blocks are not in the file area. HFS: as VMAPFBLOCK
;        D3.L  the first disk block
;        D6.L  the number of adjacent bytes, at most D4
;        A2.L  the VCB
; Uses:  D0, D3, D6, A2
; Apple: OS/HFS/MFSRFN3.a:65-156
;---------------------------------------------------------------------------------------------------
VLG2PHYS:
        BSR.W     TFSVolTst                     ; A2 = the VCB
        BNE.S     VLG2PHYS.mfs                  ; MFS
        JMP       MapFBlock(PC)
        ; MFS. Change the numbers of bytes to numbers of 512-byte blocks.
VLG2PHYS.mfs:
        MOVEM.L   D1-D2/D4-D5/D7,-(SP)
        MOVE.L    vcbAlBlkSiz(A2),D7
        MOVE.W    fcbSBlk(A1,D1.W),D3
        ADD.L     D5,D4
        SUBQ.L    #1,D4                         ; the last byte that the caller wants
        MOVEQ     #9,D1
        MOVEQ     #0,D6
        LSR.L     D1,D4                         ; D4 = the block of the last byte
        LSR.L     D1,D7                         ; D7 = blocks in an allocation block
        MOVE.L    D5,D2
        LSR.L     D1,D2                         ; D2 = the block of the first byte
        BRA.S     VLG2PHYS.test
        ; Follow the chain to the allocation block of the first byte.
VLG2PHYS.nextLink:
        BSR.S     GtNxBlk
        MOVE.W    D5,D3
        SUB.W     D7,D4
        SUB.W     D7,D2
VLG2PHYS.test:
        CMP.W     D7,D2
        BCC.S     VLG2PHYS.nextLink
        ; The disk block = (allocation block - 2) * D7 + D2 + the start of the file area. The first
        ; allocation block is number 2.
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    D7,D0
        ADD.W     D2,D0
        ADD.W     vcbAlBlSt(A2),D0
        MOVE.L    D0,-(SP)
        ; Add allocation blocks while the next link is the next block on the disk.
VLG2PHYS.add:
        MOVE.W    D7,D0
        SUB.W     D2,D0                         ; the blocks from D2 to the end of this allocation block
        ADD.W     D0,D6
        ; The test is accurate only if D2 is 0 at the start. If not, D4 stays too large by D2, and
        ; the loop can add 1 allocation block too many. The limit to D4 at the end corrects D6. The
        ; source of 1994 has the same code.
        SUB.W     D0,D4
        BMI.S     VLG2PHYS.range                ; the last byte is in this one
        BSR.S     GtNxBlk
        MOVEQ     #0,D2                         ; use the next one from its start
        ADDQ.W    #1,D3
        CMP.W     D3,D5
        BEQ.S     VLG2PHYS.add                  ; adjacent
        ; Make sure that all blocks are in the file area. Apple's source gives the reason: an
        ; incorrect block number can destroy a disk.
VLG2PHYS.range:
        MOVE.L    (SP)+,D3
        MOVE.W    D3,D0
        ADD.W     D6,D0
        MOVE.W    vcbAlBlSt(A2),D4
        MULU.W    vcbNmAlBlks(A2),D7
        ADD.W     D4,D7                         ; the block after the file area
        CMP.W     D7,D0
        BHI.S     VLG2PHYS.bad
        CMP.W     D4,D3
        BCS.S     VLG2PHYS.bad                  ; before the file area: the directory is there
        ASL.L     D1,D6                         ; blocks to bytes
        MOVEM.L   (SP)+,D1-D2/D4-D5/D7
        CMP.L     D4,D6
        BLS.S     VLG2PHYS.ok
        MOVE.L    D4,D6                         ; not more than the caller wants
VLG2PHYS.ok:
        MOVEQ     #0,D0
        RTS
VLG2PHYS.bad:
        MOVEM.L   (SP)+,D1-D2/D4-D5/D7
        MOVE.W    #fxRangeErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GtNxBlk                                                                                   $00711A
;
; Gets the link of an allocation block from the block map of an MFS volume. The link is the next
; block of the same file, 1 for the last block of a file, or 0 for a free block. Each link has 12
; bits. Thus 3 bytes have 2 links.
;
; In:    D3.W  the allocation block, 2 or more
;        A2.L  the VCB
; Out:   D5.W, Z  the link. The high word of D5 has no meaning
; Uses:  D5
; Apple: OS/HFS/MFSRFN3.a:179-196
;---------------------------------------------------------------------------------------------------
GtNxBlk:
        MOVEM.L   D0/A2,-(SP)
        MOVEA.L   vcbMAdr(A2),A2                ; the block map in memory
        MOVE.W    D3,D0
        SUBQ.W    #2,D0                         ; the map starts with block 2
        MULU.W    #btsPrBlk,D0                  ; the position of the link in bits
        ; The rotate divides by 16. The word number stays in the low word, and the remainder goes to
        ; the top 4 bits.
        ROR.L     #4,D0
        ASL.W     #1,D0                         ; the byte offset of the word
        MOVE.L    0(A2,D0.W),D5                 ; the link is in this long
        CLR.W     D0
        ROL.L     #4,D0                         ; the remainder: 0, 4, 8 or 12
        ADDI.W    #$C,D0                        ; turn left: the link comes to the low 12 bits
        ROL.L     D0,D5
        ANDI.W    #$FFF,D5
        MOVEM.L   (SP)+,D0/A2
        RTS
MFSAlloc:
        ; MFSAlloc (Apple: OS/HFS/MFSRFN3.a:226-305) adds allocation blocks to an MFS file. It gives
        ; all the bytes or none.
        ; AllocSt, the entry of FILEALLOC, gives as much as the disk has.
        ; In:   D4.L = the number of bytes to add. A1, D1.W = the FCB. A2 = the VCB
        ; Out:  D0.L, Z = 0 or dskFulErr. D6.L = the number of bytes added. After dskFulErr, D6 is
        ;       the free space, and the file does not change
        MOVE.L    D4,D0                         ; all bytes are necessary
AllocSt:
        MOVEM.L   D1-D5/D7-A3,-(SP)             ; D0 = the smallest number of bytes that is good
        MOVE.L    vcbAlBlkSiz(A2),D7
        MOVE.L    D7,D6
        MULU.W    vcbFreeBks(A2),D6             ; D6 = the free bytes on the volume
        CMP.L     D6,D4
        BLS.S     GtNxBlk.enough
        MOVE.L    D6,D4                         ; only as much as the disk has
GtNxBlk.enough:
        CMP.L     D0,D4
        BCC.S     GtNxBlk.add
        MOVEQ     #dskFulErr,D0
GtNxBlk.exit:
        MOVEM.L   (SP)+,D1-D5/D7-A3
        RTS
        ; Find the last block of the file. A file with no blocks gets its first one.
GtNxBlk.add:
        MOVE.L    fcbPLen(A1,D1.W),D2
        MOVEQ     #0,D6                         ; bytes added
        MOVE.W    fcbSBlk(A1,D1.W),D3
        BNE.S     GtNxBlk.follow
        BSR.S     GetFreeBk                     ; D5 = a free block
        MOVE.W    D5,fcbSBlk(A1,D1.W)
        MOVE.W    D5,D3
        MOVEQ     #1,D5                         ; 1 = the last block of a file
        BSR.W     SubMrk
        BRA.S     GtNxBlk.added
GtNxBlk.nextLink:
        MOVE.W    D5,D3
GtNxBlk.follow:
        BSR.S     GtNxBlk
        CMPI.W    #1,D5                         ; the last block?
        BNE.S     GtNxBlk.nextLink
        ; Add one block. The block directly after the last one is best. If it is not free, look for
        ; a large free area.
GtNxBlk.addBlock:
        CMP.W     vcbNmAlBlks(A2),D3
        BHI.S     GtNxBlk.search                ; the last block of the volume
        ADDQ.W    #1,D3
        BSR.S     GtNxBlk                       ; D5 = the link of the block after it
        SUBQ.W    #1,D3
        TST.W     D5
        BNE.S     GtNxBlk.search                ; not free
        MOVE.W    D3,D5
        ADDQ.W    #1,D5
GtNxBlk.link:
        BSR.W     SubMrk                        ; the last block points to the new one
        MOVE.W    D5,D3
        MOVEQ     #1,D5                         ; and the new one is the last
        BSR.S     SubMrk
GtNxBlk.added:
        ADD.L     D7,D6
        ADD.L     D7,D2
        SUBQ.W    #1,vcbFreeBks(A2)
        CMP.L     D6,D4
        BHI.S     GtNxBlk.addBlock              ; not sufficient
        MOVE.L    D2,fcbPLen(A1,D1.W)
        BSR.W     MarkVCB                       ; the volume must go to the disk
        MOVEQ     #0,D0
        BRA.S     GtNxBlk.exit
GtNxBlk.search:
        BSR.S     GetFreeBk
        BRA.S     GtNxBlk.link

;---------------------------------------------------------------------------------------------------
; GetFreeBk                                                                                 $0071C8
;
; Looks for a free area in the block map of an MFS volume, and gives its first block. It selects the
; first area that is sufficient for the bytes that are still necessary, but not less than one clump.
; If no area is sufficient, it selects the largest.
;
; In:    D4.L  the number of bytes to add to the file
;        D6.L  the number of bytes added before this call
;        D7.L  the size of an allocation block in bytes
;        A2.L  the VCB
; Out:   D5.L  the first block of the area, or 0 if no block is free
; Uses:  D5
; Apple: OS/HFS/MFSRFN3.a:310-367
;---------------------------------------------------------------------------------------------------
GetFreeBk:
        MOVEM.L   D0-D4/D6/A1/A3,-(SP)
        SUB.L     D6,D4
        CMP.L     vcbClpSiz(A2),D4
        BCC.S     GetFreeBk.sized
        MOVE.L    vcbClpSiz(A2),D4
GetFreeBk.sized:
        MOVEA.L   vcbMAdr(A2),A1
        MOVEA.W   vcbNmAlBlks(A2),A3
        ADDQ.W    #1,A3                         ; the last block: the numbers start at 2
        MOVEQ     #0,D5                         ; bit 0: link A or link B
        MOVEQ     #2,D0                         ; the block
        MOVEQ     #2,D2                         ; the start of this area
        MOVEQ     #0,D3                         ; the size of this area in bytes
        MOVEQ     #0,D6                         ; the size of the largest area
        CLR.W     -(SP)                         ; the start of the largest area
        ; The 3 bytes of 2 links are AA AB BB. For link A, A1 stays at the middle byte. Link B uses
        ; it again.
GetFreeBk.nextBlock:
        MOVE.B    (A1)+,D1
        LSL.W     #8,D1
        BCHG      #0,D5
        BNE.S     GetFreeBk.linkB               ; link B
        MOVE.B    (A1),D1
        LSR.W     #4,D1
        BRA.S     GetFreeBk.test                ; the shift sets Z for the test
GetFreeBk.linkB:
        MOVE.B    (A1)+,D1
        ANDI.W    #$FFF,D1                      ; remove the 4 bits of link A
GetFreeBk.test:
        BNE.S     GetFreeBk.inUse               ; not 0: the block is in use
        ADD.L     D7,D3
        CMP.L     D6,D3
        BLS.S     GetFreeBk.free
        MOVE.L    D3,D6                         ; the largest area found
        MOVE.W    D2,(SP)
        CMP.L     D4,D3
        BCC.S     GetFreeBk.exit                ; sufficient: stop
GetFreeBk.free:
        ADDQ.W    #1,D0
        BRA.S     GetFreeBk.more
GetFreeBk.inUse:
        ADDQ.W    #1,D0
        MOVE.W    D0,D2                         ; a new area can start after this block
        MOVEQ     #0,D3
GetFreeBk.more:
        CMP.W     A3,D0
        BLS.S     GetFreeBk.nextBlock
GetFreeBk.exit:
        MOVE.W    (SP)+,D5
        MOVEM.L   (SP)+,D0-D4/D6/A1/A3
        RTS

;---------------------------------------------------------------------------------------------------
; SubMrk                                                                                    $00722A
;
; Writes the link of an allocation block in the block map of an MFS volume. It changes only the map
; in memory. The caller must mark the volume as changed.
;
; In:    D3.W  the allocation block, 2 or more
;        D5.W  the new link: the next block, 1 = the last block of the file, 0 = free
;        A2.L  the VCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/MFSRFN3.a:388-412
;---------------------------------------------------------------------------------------------------
SubMrk:
        MOVEM.L   D0/D6/A2,-(SP)
        MOVEA.L   vcbMAdr(A2),A2                ; the block map in memory
        MOVE.W    D3,D0
        SUBQ.W    #2,D0                         ; the map starts with block 2
        MULU.W    #btsPrBlk,D0                  ; the position of the link in bits
        ; As in GtNxBlk: the word number goes to the low word, and the remainder to the top 4 bits.
        ROR.L     #4,D0
        ASL.W     #1,D0                         ; the byte offset of the word
        MOVE.L    0(A2,D0.W),D6                 ; the link is in this long
        ; SWAP keeps the offset for the write. The remainder comes down to bits 0-3.
        SWAP      D0
        LSR.W     #8,D0
        LSR.W     #4,D0
        ADDI.W    #$C,D0
        ROL.L     D0,D6                         ; turn left: the link comes to the low 12 bits
        ANDI.W    #$F000,D6
        OR.W      D5,D6
        ROR.L     D0,D6                         ; turn back
        SWAP      D0
        MOVE.L    D6,0(A2,D0.W)
        MOVEM.L   (SP)+,D0/D6/A2
        RTS
