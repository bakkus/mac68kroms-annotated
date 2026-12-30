; CACHE.s
; File system: block cache (OS/HFS/Cache.a)
; $0091EE-$009702
;
; This introduction is about the 2 files CACHE.s and CacheIO.s.
;
; The cache keeps disk blocks of 512 bytes in RAM for the file system. CacheIO.s does all reads and
; writes of the file system through the disk driver.
;
; THE 3 CACHES. InitFS makes them in the system heap. The numbers are for a Macintosh with more than
; 128K bytes of RAM. The caller of GetBlock or FlushCache selects the cache with A1.
;
;     variable      buffers    its blocks
;     SysBMCPtr     1          HFS: the volume bitmap
;     SysVolCPtr    2          the MDB, the MFS block map, and the data of files
;     SysCtlCPtr    16         HFS: nodes of the B*-trees, copy of the MDB. MFS: the directory
;
; RECORDS. A cache is one memory block: a header of 12 bytes, and then the buffers. The buffers are
; a ring through the header, with the newest first. A buffer has a header of 28 bytes and the data:
;
;     0    the next buffer                       $12  the block on the disk
;     4    the buffer before this one            $16  the block in the file
;     8    the VCB                               $1A  flags: bit 7 = dirty, 6 = in use, 5 = empty
;     $C   the file number                       $1B  the fork, $FF = resource fork
;     $10  the refnum, 0 = a volume block        $1C  the data
;
; A buffer knows its volume only by the address of the VCB. Thus the buffers must become empty when
; the VCB goes away (TrashVBlks). Other modules have only the address of the data in a buffer.
;
; A BLOCK COMES IN. GetBlock gets the number of a file or a volume, and the number of a block. If
; the block is in the cache, the buffer moves to the start of the ring. But if that buffer is in
; use, the result is chInUse. If the block is not in the cache, GetBlock selects an empty buffer, or
; the clean one with the oldest use, or a dirty one. Before it uses a dirty one, it writes all dirty
; buffers of the same file or volume. The buffer stays in use until RelBlock. With the flag
; gbrelease, GetBlock releases the buffer itself. The data is then good only until the next use of
; the cache.
;
; A BLOCK GOES TO THE DISK. MarkBlock only sets the dirty flag. These events cause the write:
;
;     - GetBlock must use a dirty buffer for a new block.
;     - A file closes, or a call flushes it, or flushes, ejects or unmounts a volume (FlushCache).
;     - A routine changes the catalog, the extents tree or the MFS directory (FlushCache).
;     - CacheRdIP reads a part of the file directly from the disk (FlushCache).
;     - A read with verify compares the file with the disk (FlushCache).
;     - RelBlock gets the flag rbwrite. FlushMDB does this for the MDB, UpdAltMDB for its copy.
;
; But FlushCache writes nothing from the cache of the B*-trees while more than 25 % of its buffers
; are free to use. Thus the catalog record of a new file can stay in RAM after the file closes. If
; CacheFlag is not 0, FlushCache always writes. A flush of the volume sets it. CmdDone clears it.
;
; FULL BLOCKS. CacheRdIP and CacheWrIP move full blocks between the disk and the buffer of the
; program. CacheRdIP first writes the dirty buffers of the file, because the disk must have the new
; data. CacheWrIP makes the buffers for the same blocks empty. A program can also give a buffer for
; one file (ioOwnBuf). GetBlock then reads the blocks of this file into that buffer.
;
; DISK ACCESS. VBASICIO calls _Read or _Write of the disk driver. For an asynchronous file call, it
; starts the driver and returns to the program. RWIOComp is the completion routine. It continues the
; file call, usually in an interrupt, with the registers from the stack at A6. Before a write,
; SetUpTags puts the tag bytes of the block into low memory.
;
; WHERE TO START. Read VGETBLOCK, VRELBLOCK and VFLUSHCACHE, and then VBASICIO with RWIOComp.
;
; FAULTS. VFLUSHCACHE, FlushOwnBuf, VGETBLOCK and VRELBLOCK have faults.

;---------------------------------------------------------------------------------------------------
; CACHE                                                                                     $0091EE
;
; Finds the private buffer of an open file. A program can give a buffer of its own to a file when it
; opens the file (ioOwnBuf). The cache routines see it as one more cache buffer. The address in A4
; is 28 bytes below the data, thus the cobXXX fields have the same offsets as in a cache buffer.
; In:    A1.L  the FCB table (FCBSPtr)
;        D1.W  the reference number of the file
; Out:   Z flag  set = the file has no private buffer
;        D0.L  the address of the data in the private buffer, 0 = none
;        A4.L  that address - lenCBH, if there is a buffer
; Uses:  D0, A4
; Name:  Apple, map: the name of the module. The routine is GetOwnBuf in Cache.a:187
; Apple: OS/HFS/Cache.a:187-193. The source of 1994 does not support private buffers: there the
;        routine always finds none
;---------------------------------------------------------------------------------------------------
CACHE:
        MOVE.L    fcbBfAdr(A1,D1.W),D0
        BEQ.S     CACHE.exit
        MOVEA.L   D0,A4
        SUBA.W    #lenCBH,A4                    ; a SUBA does not change the Z flag
CACHE.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FlushOwnBuf                                                                               $0091FC
;
; Writes the private buffer of a file to the disk, if the file has one and its contents changed.
; In:    A1.L  the FCB table
;        D1.W  the reference number of the file
;        A2.L  the volume control block (VCB)
;        A6.L  the file system stack
; Out:   A4.L  as CACHE
; Uses:  D0, A4
; Apple: OS/HFS/Cache.a:195-205
;---------------------------------------------------------------------------------------------------
FlushOwnBuf:
        BSR.S     CACHE
        BEQ.S     FlushOwnBuf.exit              ; no private buffer
        BTST      #cbhempty,cobFlags(A4)
        BNE.S     FlushOwnBuf.exit              ; it contains no block
        BCLR      #cbhdirty,cobFlags(A4)        ; it is clean from here on, also after a write error
        BEQ.S     FlushOwnBuf.exit              ; it was clean
        MOVE.L    (SP)+,-(A6)                   ; the write can wait for the disk: see VBASICIO
        JSR       WriteOwnBuf(PC)               ; the callers do not examine the result
        MOVE.L    (A6)+,-(SP)
FlushOwnBuf.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; FlushCache                                                                                $00921A
;
; Writes the changed cache buffers of a file or of a volume to the disk. This is only the jump
; through the vector JFlushCache, and a patch can replace the routine there. VFLUSHCACHE is the
; routine in the ROM, and it has the inputs and the outputs.
; In:    JFlushCache  address of the routine
; Out:   as VFLUSHCACHE
; Uses:  D0
; Apple: OS/HFS/Cache.a:207-209
;---------------------------------------------------------------------------------------------------
FlushCache:
        MOVE.L    JFlushCache,-(SP)             ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VFLUSHCACHE                                                                               $009220
;
; Writes the changed cache buffers of a file or of a volume to the disk, in the order of their disk
; blocks. Thus the head of the disk moves in one direction. For each block, the routine examines the
; full queue again and finds the lowest block above the last one.
;
; The routine does not write or empty the control cache (B-trees) if over 25 % of its buffers are
; free to use. The B-trees change frequently, and this makes the File Manager faster. The caller
; sets CacheFlag if the data must go to the disk.
;
; The caller gets no information about a write error. The routine marks the buffer as clean after
; each write, and always returns 0.
; In:    D0.W  > 0: the reference number of a file, < 0: a volume reference number. 0 is not
;        permitted, because D3 and D6 have no value then
;        D1.B  flags: bit fCtrash = also make the buffers empty that are not in use
;        A1.L  the cache queue header
;        A2.L  the VCB, if D0.W is for a volume
;        A6.L  the file system stack
;        CacheFlag  not 0 = always write. The exit of each File Manager call clears it ($0043A0)
;        SysCtlCPtr  the queue header of the control cache
; Out:   D0.W  0. The flags agree with D0.W
; Uses:  D0
; Apple: OS/HFS/Cache.a:210-339
;---------------------------------------------------------------------------------------------------
VFLUSHCACHE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D6/A0-A4,-(A6)
        ; Step 1: is it the control cache, and can the write wait?
        CMPA.L    SysCtlCPtr,A1
        BNE.S     VFLUSHCACHE.FCSetUp           ; a different cache: write
        TST.B     CacheFlag
        BNE.S     VFLUSHCACHE.FCSetUp           ; the caller wants a write in all conditions
        MOVEQ     #0,D5                         ; D5 = number of buffers that are free to use
        MOVEA.L   A1,A3                         ; the header is also the first link of the ring
        MOVEA.L   A3,A4
VFLUSHCACHE.countNext:
        MOVEA.L   (A4),A4                       ; cbhFlink
        CMPA.L    A3,A4
        BEQ.S     VFLUSHCACHE.counted           ; back at the header: all counted
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.countIt           ; empty: free to use
        BTST      #cbhinuse,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.countNext         ; in use
        BTST      #cbhdirty,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.countNext         ; dirty
VFLUSHCACHE.countIt:
        ADDQ.W    #1,D5
        BRA.S     VFLUSHCACHE.countNext
VFLUSHCACHE.counted:
        MOVE.W    cqhNumBuf(A3),D6
        LSR.W     #2,D6                         ; 25 % of the buffers
        CMP.W     D6,D5
        BHI.W     VFLUSHCACHE.FCExit            ; more are free: write nothing
        ; Step 2: find the file. D3 = file number, D6.B = fork, A2 = the volume.
VFLUSHCACHE.FCSetUp:
        MOVE.B    D1,D5                         ; D5 = the flags
        MOVEA.L   A1,A3                         ; A3 = the queue header
        MOVE.W    D0,D1
        BLE.S     VFLUSHCACHE.start             ; a volume: A2 comes from the caller
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        BSR.S     FlushOwnBuf                   ; the private buffer is not in the queue
        MOVE.L    fcbFlNm(A1,D1.W),D3
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        SNE       D6                            ; $FF = resource fork, 0 = data fork
        ; Step 3: one pass for each buffer. D4 = the block of the last pass, D2 = the lowest block
        ;         above D4 in this pass, A1 = its buffer. D4 starts at 0, thus the routine never
        ;         writes a buffer with disk block 0.
VFLUSHCACHE.start:
        MOVEQ     #0,D4
VFLUSHCACHE.FCSearch:
        MOVEQ     #0,D2                         ; nothing found in this pass
        MOVEA.L   A3,A4
VFLUSHCACHE.FCNextLoop:
        MOVEA.L   (A4),A4                       ; cbhFlink
        CMPA.L    A3,A4
        BNE.S     VFLUSHCACHE.examine           ; not back at the header
        TST.L     D2
        BEQ.S     VFLUSHCACHE.FCExit            ; nothing found: all done
        MOVEA.L   A1,A4
        MOVE.L    cbhDBlk(A4),D4
        BRA.S     VFLUSHCACHE.FCFlush
VFLUSHCACHE.examine:
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.FCNextLoop
        CMPA.L    cbhVCBPtr(A4),A2              ; the same volume?
        BNE.S     VFLUSHCACHE.FCNextLoop
        TST.W     D1
        BLT.S     VFLUSHCACHE.agrees            ; a volume: all its buffers agree
        CMP.L     cbhFlNum(A4),D3               ; the same file?
        BNE.S     VFLUSHCACHE.FCNextLoop
        CMP.B     cbhFkType(A4),D6              ; the same fork?
        BNE.S     VFLUSHCACHE.FCNextLoop
VFLUSHCACHE.agrees:
        TST.L     D2                            ; the first one in this pass?
        BEQ.S     VFLUSHCACHE.lowest
        CMP.L     cbhDBlk(A4),D2
        BLT.S     VFLUSHCACHE.FCNextLoop        ; there is a lower one
VFLUSHCACHE.lowest:
        CMP.L     cbhDBlk(A4),D4
        BGE.S     VFLUSHCACHE.FCNextLoop        ; an earlier pass did this one
        MOVE.L    cbhDBlk(A4),D2
        MOVEA.L   A4,A1                         ; the best one until here
        BRA.S     VFLUSHCACHE.FCNextLoop
        ; Write the buffer, and make it empty if the caller wants that and nobody uses it.
VFLUSHCACHE.FCFlush:
        BTST      #cbhdirty,cbhFlags(A4)
        BEQ.S     VFLUSHCACHE.trash
        JSR       WriteBlock(PC)                ; no check for an error
        BCLR      #cbhdirty,cbhFlags(A4)
VFLUSHCACHE.trash:
        BTST      #fCtrash,D5
        BEQ.S     VFLUSHCACHE.FCSearch
        BTST      #cbhinuse,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.FCSearch          ; in use: it stays
        BSR.W     MarkEmpty
        BRA.S     VFLUSHCACHE.FCSearch
VFLUSHCACHE.FCExit:
        CLR.W     D0
        MOVEM.L   (A6)+,D1-D6/A0-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetBlock                                                                                  $009304
;
; Gets a block of a file or of a volume into a cache buffer. This is only the jump through the
; vector JGetBlock, and a patch can replace the routine there. VGETBLOCK is the routine in the ROM,
; and it has the inputs and the outputs.
; In:    JGetBlock  address of the routine
; Out:   as VGETBLOCK
; Uses:  D0, A0
; Apple: OS/HFS/Cache.a:393-395
;---------------------------------------------------------------------------------------------------
GetBlock:
        MOVE.L    JGetBlock,-(SP)               ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VGETBLOCK                                                                                 $00930A
;
; Gets a block of a file or of a volume into a cache buffer, and marks the buffer as "in use" until
; RelBlock. If the block is not in the cache, the routine reads it into a free buffer. The first
; selection is an empty buffer, then the clean buffer with the oldest use, then a dirty buffer.
;
; The queue is a ring through the header. The newest buffer is first and the oldest is last. Thus
; the last buffer that a search finds is the oldest.
; In:    D0.W  >= 0: the reference number of a file, < 0: a volume reference number
;        D1.B  flags: bit gbRead = read the block again if it is in the cache, gbexist = use only a
;        block that is in the cache, gbnoRead = do not read, gbrelease = release the buffer
;        immediately. If the block is in the private buffer or goes there, the flags have no effect
;        D2.L  the number of the block in the file or on the volume
;        A1.L  the cache queue header
;        A2.L  the VCB, if D0.W is for a volume
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, chNoBuf = all buffers are in use, chInUse = the block is in use,
;        chnotfound = not in the cache (only with gbexist), other = an error from Lg2Phys or from
;        the disk. The flags agree with D0.W
;        A0.L  the 512 bytes of data, in the cache buffer or in the private buffer of the file
; Uses:  D0, A0
; Apple: OS/HFS/Cache.a:396-649
;---------------------------------------------------------------------------------------------------
VGETBLOCK:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D7/A1-A5,-(A6)
        MOVE.B    D1,D3                         ; D3 = the flags
        MOVEA.L   A1,A3                         ; A3 = the queue header
        MOVE.W    D0,D1                         ; D1 = the reference number
        BLT.W     VGETBLOCK.GBVolRef            ; a volume
        ; A file: look for a buffer with the same volume, file number, fork and file block.
VGETBLOCK.GBFSearch:
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVE.L    fcbFlNm(A1,D1.W),D7           ; D7 = file number
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        SNE       D4                            ; D4 = fork, $FF = resource fork
        MOVEA.L   A3,A4
VGETBLOCK.tbSearch:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     VGETBLOCK.ownBuffer           ; back at the header: not in the cache
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VGETBLOCK.tbSearch
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VGETBLOCK.tbSearch
        CMP.L     cbhFlNum(A4),D7
        BNE.S     VGETBLOCK.tbSearch
        CMP.B     cbhFkType(A4),D4
        BNE.S     VGETBLOCK.tbSearch
        CMP.L     cbhFlBlk(A4),D2
        BEQ.W     VGETBLOCK.GBFoundIt
        BRA.S     VGETBLOCK.tbSearch
        ; The block can also be in the private buffer of the file.
VGETBLOCK.ownBuffer:
        BSR.W     CACHE
        BEQ.S     VGETBLOCK.GBMapFBlk           ; the file has none
        BTST      #cbhempty,cobFlags(A4)
        BNE.S     VGETBLOCK.GBMapFBlk
        CMP.L     cobFlBlk(A4),D2
        BEQ.W     VGETBLOCK.GBExit              ; it is there
        ; Lg2Phys finds the disk block for a byte position in the file.
VGETBLOCK.GBMapFBlk:
        MOVEM.L   D3-D4,-(A6)
        MOVEQ     #0,D4
        MOVE.W    cqhBufSize(A3),D4             ; D4 = number of bytes
        MOVE.L    D2,D5
        LSL.L     #8,D5
        ADD.L     D5,D5                         ; D5 = byte position, the block * 512
        JSR       Lg2Phys(PC)
        MOVE.L    D2,D6                         ; D6 = the block in the file
        MOVE.L    D3,D2                         ; D2 = the block on the disk
        MOVEM.L   (A6)+,D3-D4
        TST.W     D0                            ; the 2 MOVE.L changed the flags of Lg2Phys
        BNE.W     VGETBLOCK.GBExit1             ; an error of Lg2Phys: no such block in the file, or an error in the extents tree or from the disk
        ; A file with a private buffer does not use the cache: write the old block, then read the
        ; new one into the private buffer.
        MOVE.L    fcbBfAdr(A1,D1.W),D0
        BEQ.S     VGETBLOCK.GBLSearch
        BSR.W     FlushOwnBuf                   ; also sets A4
        MOVE.L    D2,cobDBlk(A4)
        MOVE.L    D6,cobFlBlk(A4)
        CLR.B     cobFlags(A4)                  ; not empty, not dirty
        JSR       CacheIO(PC)                   ; read. A4 is the private buffer
        BEQ.W     VGETBLOCK.GBExit              ; no error
        BSR.W     MarkEmpty                     ; the contents are not good
        BRA.W     VGETBLOCK.GBExit1
        ; A volume: there is no file, and the block number is already the disk block.
VGETBLOCK.GBVolRef:
        MOVEQ     #0,D1
        MOVEQ     #0,D7
        MOVEQ     #-1,D6                        ; D6 = no block in a file
        MOVEQ     #0,D4
        ; Look for a free buffer, and for a volume also for the block. A0 = the last empty buffer,
        ; A1 = the oldest clean one, A5 = the oldest dirty one.
VGETBLOCK.GBLSearch:
        SUBA.L    A0,A0
        SUBA.L    A1,A1
        SUBA.L    A5,A5
        MOVEA.L   A3,A4
VGETBLOCK.nextBuffer:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     VGETBLOCK.GBSelect            ; back at the header
        BTST      #cbhempty,cbhFlags(A4)
        BEQ.S     VGETBLOCK.notEmpty
        MOVEA.L   A4,A0
        BRA.S     VGETBLOCK.nextBuffer
VGETBLOCK.notEmpty:
        TST.W     D1                            ; a file: the first search did not find the block
        BNE.S     VGETBLOCK.other
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VGETBLOCK.other
        CMP.L     cbhDBlk(A4),D2
        BEQ.W     VGETBLOCK.GBFoundIt           ; the block is in the cache
VGETBLOCK.other:
        BTST      #cbhinuse,cbhFlags(A4)
        BNE.S     VGETBLOCK.nextBuffer          ; in use: not available
        BTST      #cbhdirty,cbhFlags(A4)
        BEQ.S     VGETBLOCK.clean
        MOVEA.L   A4,A5
        BRA.S     VGETBLOCK.nextBuffer
VGETBLOCK.clean:
        MOVEA.L   A4,A1
        BRA.S     VGETBLOCK.nextBuffer
        ; Not in the cache. Select the buffer.
VGETBLOCK.GBSelect:
        BTST      #gbexist,D3
        BEQ.S     VGETBLOCK.selectFree
        MOVEQ     #chnotfound,D0                ; the caller wants only a block from the cache
        BRA.W     VGETBLOCK.GBExit1
VGETBLOCK.selectFree:
        MOVEA.L   A0,A4                         ; an empty one?
        MOVE.L    A4,D0
        BNE.S     VGETBLOCK.GBAssign
        MOVEA.L   A1,A4                         ; a clean one?
        MOVE.L    A4,D0
        BNE.S     VGETBLOCK.GBAssign
        MOVEA.L   A5,A4                         ; a dirty one?
        MOVE.L    A4,D0
        BNE.S     VGETBLOCK.GBWrite
        MOVEQ     #chNoBuf,D0                   ; all buffers are in use
        BRA.W     VGETBLOCK.GBExit1
        ; Only dirty buffers are free. Write all dirty blocks of the file or volume, not only one.
        ; The source of Apple gives the cause (Cache.a:556-557): the disk must not get one changed
        ; block of a B-tree without the others. CacheFlag makes FlushCache write the
        ; control cache also.
VGETBLOCK.GBWrite:
        MOVEM.L   D0-D2/A1-A2,-(A6)
        MOVE.B    CacheFlag,D2
        ST        CacheFlag
        MOVEQ     #0,D1                         ; do not make the buffers empty
        MOVEA.L   A3,A1
        MOVEA.L   cbhVCBPtr(A4),A2
        MOVE.W    cbhFRefNum(A4),D0
        BGT.S     VGETBLOCK.flush               ; a block of a file
        MOVE.W    vcbVRefNum(A2),D0
VGETBLOCK.flush:
        JSR       FlushCache(PC)
        MOVE.B    D2,CacheFlag
        MOVEM.L   (A6)+,D0-D2/A1-A2
        CMPA.L    SysCtlCPtr,A3
        BNE.S     VGETBLOCK.GBAssign
        ST        CacheFlag                     ; from here to the end of the file call, FlushCache always writes the control cache
        ; Give the buffer to the new block.
VGETBLOCK.GBAssign:
        BSET      #cbhinuse,cbhFlags(A4)
        BCLR      #cbhempty,cbhFlags(A4)
        BCLR      #cbhdirty,cbhFlags(A4)
        MOVE.L    A2,cbhVCBPtr(A4)
        MOVE.L    D2,cbhDBlk(A4)
        MOVE.W    D1,cbhFRefNum(A4)             ; 0 for a volume
        MOVE.L    D7,cbhFlNum(A4)
        MOVE.B    D4,cbhFkType(A4)
        MOVE.L    D6,cbhFlBlk(A4)
        BTST      #gbnoRead,D3
        BNE.S     VGETBLOCK.GBReQueue           ; the caller does not need the contents of the disk
        ; Read the block. The disk driver puts the tag bytes of the sector into low memory. On an
        ; HFS volume, BufTgDate is the write count of the block. The VCB must not have a smaller
        ; count. The next write then gets this number or a higher one. VSETUPTAGS writes these
        ; counts. A 720K or 1440K disk has no tags. The SE FDHD and the Classic can read such a
        ; disk. Their driver puts the CRC of the data and 2 status bytes into BufTgDate (jtMRdData).
        ; The code here uses them as a count. Thus the write count of such a volume changes to an
        ; incorrect number.
VGETBLOCK.gbReadBlk:
        CLR.L     BufTgDate
        JSR       CacheIO(PC)
        BNE.S     VGETBLOCK.readError
        JSR       TFSVCBTst(PC)                 ; HFS?
        BNE.S     VGETBLOCK.GBReQueue           ; MFS: the tag is a date
        MOVE.L    BufTgDate,D0
        CMP.L     vcbWrCnt(A2),D0
        BLS.S     VGETBLOCK.GBReQueue
        MOVE.L    D0,vcbWrCnt(A2)
        BRA.S     VGETBLOCK.GBReQueue
VGETBLOCK.readError:
        CLR.B     cbhFlags(A4)
        BSR.W     MarkEmpty
        BRA.S     VGETBLOCK.GBExit1
        ; The block is in the cache.
VGETBLOCK.GBFoundIt:
        BSET      #cbhinuse,cbhFlags(A4)        ; mark it, and examine the old value
        BEQ.S     VGETBLOCK.wasFree             ; it was free
        MOVEQ     #chInUse,D0
        BRA.S     VGETBLOCK.GBExit1
VGETBLOCK.wasFree:
        BTST      #gbRead,D3
        BNE.S     VGETBLOCK.gbReadBlk           ; the caller wants the contents of the disk
        ; Move the buffer to the start of the queue: it is the newest one.
VGETBLOCK.GBReQueue:
        JSR       DQCBuf(PC)
        MOVEA.L   A3,A0
        JSR       NQCBuf(PC)
        BTST      #gbrelease,D3
        BEQ.S     VGETBLOCK.GBExit
        BCLR      #cbhinuse,cbhFlags(A4)
VGETBLOCK.GBExit:
        LEA       cbhData(A4),A0
        MOVEQ     #0,D0
VGETBLOCK.GBExit1:
        MOVEM.L   (A6)+,D1-D7/A1-A5
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; InitCache                                                                                 $0094EE
;
; Makes a new cache queue in the system heap, with all its buffers empty. One memory block holds the
; queue header and then the buffers. Each buffer has a header of 28 bytes and the data.
; In:    D0.W  the number of buffers
;        D1.L  the data size of a buffer. The high word must be 0
;        A6.L  a stack with 24 free bytes. InitFS does not set A6: it is the A6 of BootMe
; Out:   D0.W  0 = no error, other = an error from _NewPtr. The flags agree with D0.W
;        A1.L  the cache queue header
; Uses:  D0, A1
; Apple: OS/HFS/Cache.a:671-712
;---------------------------------------------------------------------------------------------------
InitCache:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D3/A0/A4,-(A6)
        MOVE.W    D0,D2
        MOVE.W    D1,D3
        ADDI.W    #lenCBH,D1
        MOVEQ     #0,D0
        MOVE.W    D2,D0
        MULU.W    D1,D0
        ADDI.L    #LenCQH,D0
        _NewPtrSysClear                         ; the system heap, filled with zeros
        BNE.S     InitCache.ICExit1
        MOVEA.L   A0,A1
        MOVE.L    A1,(A1)                       ; cqhFlink: an empty ring points to itself
        MOVE.L    A1,cqhBlink(A1)
        MOVE.W    D2,cqhNumBuf(A1)
        MOVE.W    D3,cqhBufSize(A1)
        LEA       LenCQH(A1),A4                 ; A4 = the first buffer
        SUBQ.W    #1,D2
InitCache.nextBuffer:
        MOVEA.L   A1,A0
        JSR       NQCBuf(PC)
        BSR.S     MarkEmpty
        ADDA.L    D1,A4                         ; D1 = header and data
        DBF       D2,InitCache.nextBuffer
        CLR.W     D0
InitCache.ICExit1:
        MOVEM.L   (A6)+,D1-D3/A0/A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; MarkEmpty                                                                                 $00953C
;
; Marks a cache buffer as empty. The in-use flag and the dirty flag do not change.
; In:    A4.L  the cache buffer header
; Out:   none
; Uses:  none
; Name:  Apple, Cache.a:715
; Apple: OS/HFS/Cache.a:715-717
;---------------------------------------------------------------------------------------------------
MarkEmpty:
        BSET      #cbhempty,cbhFlags(A4)
        CLR.L     cbhDBlk(A4)
        RTS

;---------------------------------------------------------------------------------------------------
; MarkBlock                                                                                 $009548
;
; Marks a cache buffer as dirty. This is only the jump through the vector JMarkBlock, and a patch
; can replace the routine there. VMARKBLOCK is the routine in the ROM.
; In:    JMarkBlock  address of the routine
;        A0.L  the data in the cache buffer
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:738-740
;---------------------------------------------------------------------------------------------------
MarkBlock:
        MOVE.L    JMarkBlock,-(SP)              ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VMARKBLOCK                                                                                $00954E
;
; Marks a cache buffer as dirty. The File Manager writes it to the disk later.
; In:    A0.L  the data in the cache buffer, or in a private buffer
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:741-744
;---------------------------------------------------------------------------------------------------
VMARKBLOCK:
        BSET      #cbhdirty,cbhFlags-cbhData(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; MarkA5Block                                                                               $009556
;
; Marks a cache buffer as dirty, for a caller that has the address of the data in A5.
; In:    A5.L  the data in the cache buffer
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:746-750
;
;---------------------------------------------------------------------------------------------------
MarkA5Block:
        EXG       A0,A5
        BSR.S     MarkBlock
        EXG       A0,A5
        RTS

;---------------------------------------------------------------------------------------------------
; RelBlock                                                                                  $00955E
;
; Releases a cache buffer. This is only the jump through the vector JRelBlock, and a patch can
; replace the routine there. VRELBLOCK is the routine in the ROM, and it has the inputs and the
; outputs.
; In:    JRelBlock  address of the routine
; Out:   as VRELBLOCK
; Uses:  D0
; Apple: OS/HFS/Cache.a:780-782
;---------------------------------------------------------------------------------------------------
RelBlock:
        MOVE.L    JRelBlock,-(SP)               ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VRELBLOCK                                                                                 $009564
;
; Releases a cache buffer that GetBlock gave. The caller can also mark the buffer as dirty or empty,
; or write it to the disk immediately.
; In:    A0.L  the data in the cache buffer
;        D1.B  flags: bit rbtrash = make the buffer empty and lose its changes, rbdirty = mark it as
;        dirty, rbwrite = write it immediately
;        A1.L  the cache queue header, only for rbwrite
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, other = an error from the write. The flags agree with D0.W
; Uses:  D0
; Apple: OS/HFS/Cache.a:783-813
;---------------------------------------------------------------------------------------------------
VRELBLOCK:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A0-A1/A3-A4,-(A6)
        LEA       -lenCBH(A0),A4                ; A4 = the header of the buffer
        BCLR      #cbhinuse,cbhFlags(A4)
        BTST      #rbtrash,D1
        BEQ.S     VRELBLOCK.notTrash
        BSR.S     MarkEmpty
        BCLR      #cbhdirty,cbhFlags(A4)
        BRA.S     VRELBLOCK.RBExit
VRELBLOCK.notTrash:
        BTST      #rbdirty,D1
        BEQ.S     VRELBLOCK.notDirty
        BSET      #cbhdirty,cbhFlags(A4)
VRELBLOCK.notDirty:
        BTST      #rbwrite,D1
        BEQ.S     VRELBLOCK.RBExit
        MOVEA.L   A1,A3                         ; WriteBlock of this ROM does not use A3
        JSR       WriteBlock(PC)
        BCLR      #cbhdirty,cbhFlags(A4)        ; clean, also after an error
        BRA.S     VRELBLOCK.RBExit1
VRELBLOCK.RBExit:
        CLR.W     D0
VRELBLOCK.RBExit1:
        MOVEM.L   (A6)+,D1/A0-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TrashVBlks                                                                                $0095B0
;
; Makes all cache buffers of a volume empty. This is only the jump through the vector JTrashVBlks,
; and a patch can replace the routine there. VTRASHVBLKS is the routine in the ROM.
; In:    JTrashVBlks  address of the routine
;        A1.L, A2.L  as VTRASHVBLKS
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:834-836
;---------------------------------------------------------------------------------------------------
TrashVBlks:
        MOVE.L    JTrashVBlks,-(SP)             ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VTRASHVBLKS                                                                               $0095B6
;
; Makes all cache buffers of a volume empty, and does not write them. This is necessary when the VCB
; goes away. A buffer knows its volume only by the address of the VCB, and a new VCB can get the
; same address.
; In:    A1.L  the cache queue header
;        A2.L  the VCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:837-856
;---------------------------------------------------------------------------------------------------
VTRASHVBLKS:
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   A1,A3
        MOVEA.L   A3,A4
VTRASHVBLKS.tvbSearch:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     VTRASHVBLKS.tvbExit           ; back at the header
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VTRASHVBLKS.tvbSearch
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VTRASHVBLKS.tvbSearch
        BSR.W     MarkEmpty
        BRA.S     VTRASHVBLKS.tvbSearch
VTRASHVBLKS.tvbExit:
        MOVEM.L   (SP)+,A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; TrashFBlocks                                                                              $0095DE
;
; Makes all volume cache buffers of a file empty, for the two forks. The callers are the routines
; that delete a file.
; In:    D0.L  the file number
;        A2.L  the VCB
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:881-885
;---------------------------------------------------------------------------------------------------
TrashFBlocks:
        MOVEM.L   D0-D6/A0-A4,-(SP)
        MOVE.L    D0,D3                         ; D3 = file number
        MOVEQ     #0,D1                         ; 0 = all blocks, the two forks
        BRA.S     TBStartSearch

;---------------------------------------------------------------------------------------------------
; TrashBlocks                                                                               $0095E8
;
; Makes the volume cache buffers for a part of a file empty. SetEOF uses it when a file becomes
; shorter. VCACHEWRIP uses it when new data goes directly to the disk.
; In:    D0.W  the reference number of the file. Zero or a negative number does nothing
;        D1.L  the first byte position
;        D2.L  the number of bytes, -1 = to the end of the file
; Out:   none
; Uses:  none
; Apple: OS/HFS/Cache.a:887-925
;---------------------------------------------------------------------------------------------------
TrashBlocks:
        MOVEM.L   D0-D6/A0-A4,-(SP)
        MOVEQ     #9,D3                         ; 2^9 = 512 bytes in a block
        MOVE.L    D1,D4
        LSR.L     D3,D4                         ; D4 = the first block
        MOVEQ     #-1,D5                        ; D5 = the highest number if D2 = -1
        CMP.L     D2,D5
        BEQ.S     TrashBlocks.lastBlock
        MOVE.L    D2,D5
        ADD.L     D1,D5
        SUBQ.L    #1,D5                         ; the last byte, not the one after it
TrashBlocks.lastBlock:
        LSR.L     D3,D5                         ; D5 = the last block
        MOVE.W    D0,D1
        BLE.S     tbExit
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVE.L    fcbFlNm(A1,D1.W),D3           ; D3 = file number
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        SNE       D6                            ; D6 = fork
        ; The private buffer is not in the queue, so examine it here.
        BSR.W     CACHE
        BEQ.S     TBStartSearch
        BTST      #cbhempty,cobFlags(A4)
        BNE.S     TBStartSearch
        MOVE.L    cobFlBlk(A4),D0
        CMP.L     D4,D0
        BLT.S     TBStartSearch
        CMP.L     D5,D0
        BGT.S     TBStartSearch
        BSR.W     MarkEmpty
TBStartSearch:
        ; The jump through the vector comes after the MOVEM at the start. Thus a patch at
        ; JTrashBlocks must also remove the registers from the stack.
        MOVE.L    JTrashBlocks,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; VTRASHBLOCKS                                                                              $00963C
;
; The second half of TrashBlocks and TrashFBlocks: the search through the volume cache. It is not a
; full routine. It removes the registers that TrashBlocks or TrashFBlocks put on the stack.
; In:    D1.W  0 = all blocks of the two forks, other = only the fork D6 and the blocks D4 to D5
;        D3.L  the file number
;        D4.L, D5.L  the first and the last file block
;        D6.B  the fork, $FF = resource fork
;        A2.L  the VCB
;        (SP)  D0-D6/A0-A4 of the caller, then its return address
; Out:   none
; Uses:  D0-D6, A0-A4. They get the values of the caller again
; Apple: OS/HFS/Cache.a:926-962
;---------------------------------------------------------------------------------------------------
VTRASHBLOCKS:
        MOVEA.L   vcbBufAdr(A2),A3              ; A3 = the queue header of the volume cache
        MOVEA.L   A3,A4
VTRASHBLOCKS.tbSearch:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     tbExit                        ; back at the header
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VTRASHBLOCKS.tbSearch
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VTRASHBLOCKS.tbSearch
        CMP.L     cbhFlNum(A4),D3
        BNE.S     VTRASHBLOCKS.tbSearch
        TST.W     D1
        BEQ.S     VTRASHBLOCKS.tbTrash          ; all blocks of the file
        CMP.B     cbhFkType(A4),D6
        BNE.S     VTRASHBLOCKS.tbSearch
        MOVE.L    cbhFlBlk(A4),D0
        CMP.L     D4,D0
        BLT.S     VTRASHBLOCKS.tbSearch
        CMP.L     D5,D0
        BGT.S     VTRASHBLOCKS.tbSearch
VTRASHBLOCKS.tbTrash:
        BSR.W     MarkEmpty
        BRA.S     VTRASHBLOCKS.tbSearch
tbExit:
        MOVEM.L   (SP)+,D0-D6/A0-A4
        RTS

;---------------------------------------------------------------------------------------------------
; CacheRdIP                                                                                 $00967E
;
; Reads a part of a file directly into the buffer of the program. This is only the jump through the
; vector JCacheRdIP, and a patch can replace the routine there. VCACHERDIP is the routine in the
; ROM, and it has the inputs and the outputs.
; In:    JCacheRdIP  address of the routine
; Out:   as VCACHERDIP
; Uses:  D0, D6
; Apple: OS/HFS/Cache.a:994-996
;---------------------------------------------------------------------------------------------------
CacheRdIP:
        MOVE.L    JCacheRdIP,-(SP)              ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VCACHERDIP                                                                                $009684
;
; Reads a part of a file directly from the disk into the buffer of the program, and does not put it
; into the cache ("read in place"). It first writes the dirty buffers of the file, because the disk
; must have the newest data. One call reads only blocks that are together on the disk.
; In:    A0.L  the parameter block of the program
;        A1.L, D1.W  the FCB table and the reference number of the file
;        A2.L  the VCB
;        D4.L  the maximum number of bytes
;        D5.L  the byte position in the file
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, other = an error. The flags agree with D0.W
;        D6.L  the number of bytes to read, from Lg2Phys. It can be less than D4
; Uses:  D0, D6
; Apple: OS/HFS/Cache.a:997-1015
;---------------------------------------------------------------------------------------------------
VCACHERDIP:
        MOVE.L    (SP)+,-(A6)
        MOVE.L    D3,-(A6)
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    D1,D0
        MOVEQ     #0,D1                         ; do not make the buffers empty
        MOVEA.L   vcbBufAdr(A2),A1
        BSR.W     FlushCache
        MOVEM.L   (A6)+,D1/A1
        BNE.S     VCACHERDIP.rdIPExit           ; a MOVEM keeps the flags of FlushCache
        JSR       Lg2Phys(PC)                   ; D3 = first disk block, D6 = number of bytes
        BNE.S     VCACHERDIP.rdIPExit
        JSR       RdBlocks(PC)
VCACHERDIP.rdIPExit:
        BRA.S     wrIPExit

;---------------------------------------------------------------------------------------------------
; CacheWrIP                                                                                 $0096AA
;
; Writes a part of a file directly from the buffer of the program. This is only the jump through the
; vector JCacheWrIP, and a patch can replace the routine there. VCACHEWRIP is the routine in the
; ROM, and it has the inputs and the outputs.
; In:    JCacheWrIP  address of the routine
; Out:   as VCACHEWRIP
; Uses:  D0, D6
; Apple: OS/HFS/Cache.a:1017-1019
;---------------------------------------------------------------------------------------------------
CacheWrIP:
        MOVE.L    JCacheWrIP,-(SP)              ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VCACHEWRIP                                                                                $0096B0
;
; Writes a part of a file directly from the buffer of the program to the disk ("write in place").
; Buffers with old data for these blocks become empty. One call writes only blocks that are together
; on the disk.
; In:    A0.L  the parameter block of the program
;        A1.L, D1.W  the FCB table and the reference number of the file
;        A2.L  the VCB
;        D4.L  the maximum number of bytes
;        D5.L  the byte position in the file
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, other = an error. The flags agree with D0.W
;        D6.L  the number of bytes to write, from Lg2Phys. It can be less than D4
; Uses:  D0, D6
; Apple: OS/HFS/Cache.a:1020-1043
;---------------------------------------------------------------------------------------------------
VCACHEWRIP:
        MOVE.L    (SP)+,-(A6)
        MOVE.L    D3,-(A6)
        JSR       Lg2Phys(PC)                   ; D3 = first disk block, D6 = number of bytes
        BNE.S     wrIPExit
        MOVEM.L   D1-D2,-(A6)
        MOVE.W    D1,D0
        MOVE.L    D5,D1
        MOVE.L    D6,D2
        BSR.W     TrashBlocks                   ; the cache has old data for these bytes
        MOVEM.L   (A6)+,D1-D2
        JSR       WrBlocks(PC)
wrIPExit:
        MOVE.L    (A6)+,D3
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DQCBuf                                                                                    $0096D8
;
; Removes a cache buffer from the queue.
; In:    A4.L  the cache buffer header
; Out:   none
; Uses:  none
; Name:  Apple, Cache.a:1061
; Apple: OS/HFS/Cache.a:1061-1070
;---------------------------------------------------------------------------------------------------
DQCBuf:
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   cbhBlink(A4),A0
        MOVEA.L   (A4),A1                       ; cbhFlink
        MOVE.L    A1,(A0)
        MOVE.L    A0,cbhBlink(A1)
        MOVEM.L   (SP)+,A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; NQCBuf                                                                                    $0096EE
;
; Puts a cache buffer into the queue, after a given element. After the queue header is the position
; of the newest buffer.
; In:    A4.L  the cache buffer header
;        A0.L  the element before it, or the queue header
; Out:   none
; Uses:  none
; Name:  Apple, Cache.a:1084
; Apple: OS/HFS/Cache.a:1084-1095
;---------------------------------------------------------------------------------------------------
NQCBuf:
        MOVE.L    A1,-(SP)
        MOVEA.L   (A0),A1
        MOVE.L    A1,(A4)
        MOVE.L    A4,cbhBlink(A1)
        MOVE.L    A4,(A0)
        MOVE.L    A0,cbhBlink(A4)
        MOVEA.L   (SP)+,A1
        RTS
