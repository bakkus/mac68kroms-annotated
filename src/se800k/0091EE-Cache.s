; 0091EE-Cache.s
; File system: block cache and disk access (OS/HFS/Cache.a, CacheIO.a)
; $0091EE-$009896
;
; The cache keeps disk blocks of 512 bytes in RAM for the file system. The last part of the module,
; from CacheIO, does all reads and writes of the file system through the disk driver.
;
; THE 3 CACHES. InitFS makes them in the system heap. The numbers are for a Macintosh with more than
; 128K bytes of RAM. The caller of GetBlock or FlushCache selects the cache with A1.
;
;     variable      buffers    its blocks
;     SysBMCPtr     1          HFS: the volume bitmap
;     SysVolCPtr    2          the MDB, the MFS block map, and the data of files
;     SysCtlCPtr    16         HFS: the nodes of the B*-trees. MFS: the directory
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
; the block is in the cache, the buffer moves to the start of the ring. If not, GetBlock selects an
; empty buffer, or the clean one with the oldest use, or a dirty one. Before it uses a dirty one, it
; writes all dirty buffers of the same file or volume. The buffer stays in use until RelBlock. With
; the flag gbrelease, GetBlock releases the buffer itself. The data is then good only until the
; next use of the cache.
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
; FAULTS. VFLUSHCACHE has faults.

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
        BNE.S     VFLUSHCACHE.setUp             ; a different cache: write
        TST.B     CacheFlag
        BNE.S     VFLUSHCACHE.setUp             ; the caller wants a write in all conditions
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
        BHI.W     VFLUSHCACHE.exit              ; more are free: write nothing
        ; Step 2: find the file. D3 = file number, D6.B = fork, A2 = the volume.
VFLUSHCACHE.setUp:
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
VFLUSHCACHE.pass:
        MOVEQ     #0,D2                         ; nothing found in this pass
        MOVEA.L   A3,A4
VFLUSHCACHE.next:
        MOVEA.L   (A4),A4                       ; cbhFlink
        CMPA.L    A3,A4
        BNE.S     VFLUSHCACHE.examine           ; not back at the header
        TST.L     D2
        BEQ.S     VFLUSHCACHE.exit              ; nothing found: all done
        MOVEA.L   A1,A4
        MOVE.L    cbhDBlk(A4),D4
        BRA.S     VFLUSHCACHE.write
VFLUSHCACHE.examine:
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.next
        CMPA.L    cbhVCBPtr(A4),A2              ; the same volume?
        BNE.S     VFLUSHCACHE.next
        TST.W     D1
        BLT.S     VFLUSHCACHE.agrees            ; a volume: all its buffers agree
        CMP.L     cbhFlNum(A4),D3               ; the same file?
        BNE.S     VFLUSHCACHE.next
        CMP.B     cbhFkType(A4),D6              ; the same fork?
        BNE.S     VFLUSHCACHE.next
VFLUSHCACHE.agrees:
        TST.L     D2                            ; the first one in this pass?
        BEQ.S     VFLUSHCACHE.lowest
        CMP.L     cbhDBlk(A4),D2
        BLT.S     VFLUSHCACHE.next              ; there is a lower one
VFLUSHCACHE.lowest:
        CMP.L     cbhDBlk(A4),D4
        BGE.S     VFLUSHCACHE.next              ; an earlier pass did this one
        MOVE.L    cbhDBlk(A4),D2
        MOVEA.L   A4,A1                         ; the best one until here
        BRA.S     VFLUSHCACHE.next
        ; Write the buffer, and make it empty if the caller wants that and nobody uses it.
VFLUSHCACHE.write:
        BTST      #cbhdirty,cbhFlags(A4)
        BEQ.S     VFLUSHCACHE.trash
        JSR       WriteBlock(PC)                ; no check for an error
        BCLR      #cbhdirty,cbhFlags(A4)
VFLUSHCACHE.trash:
        BTST      #fCtrash,D5
        BEQ.S     VFLUSHCACHE.pass
        BTST      #cbhinuse,cbhFlags(A4)
        BNE.S     VFLUSHCACHE.pass              ; in use: it stays
        BSR.W     MarkEmpty
        BRA.S     VFLUSHCACHE.pass
VFLUSHCACHE.exit:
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
;        immediately
;        D2.L  the number of the block in the file or on the volume
;        A1.L  the cache queue header
;        A2.L  the VCB, if D0.W is for a volume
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
        BLT.W     VGETBLOCK.volume              ; a volume
        ; A file: look for a buffer with the same volume, file number, fork and file block.
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVE.L    fcbFlNm(A1,D1.W),D7           ; D7 = file number
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        SNE       D4                            ; D4 = fork, $FF = resource fork
        MOVEA.L   A3,A4
VGETBLOCK.nextFile:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     VGETBLOCK.ownBuffer           ; back at the header: not in the cache
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VGETBLOCK.nextFile
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VGETBLOCK.nextFile
        CMP.L     cbhFlNum(A4),D7
        BNE.S     VGETBLOCK.nextFile
        CMP.B     cbhFkType(A4),D4
        BNE.S     VGETBLOCK.nextFile
        CMP.L     cbhFlBlk(A4),D2
        BEQ.W     VGETBLOCK.found
        BRA.S     VGETBLOCK.nextFile
        ; The block can also be in the private buffer of the file.
VGETBLOCK.ownBuffer:
        BSR.W     CACHE
        BEQ.S     VGETBLOCK.map                 ; the file has none
        BTST      #cbhempty,cobFlags(A4)
        BNE.S     VGETBLOCK.map
        CMP.L     cobFlBlk(A4),D2
        BEQ.W     VGETBLOCK.ok                  ; it is there
        ; Lg2Phys finds the disk block for a byte position in the file.
VGETBLOCK.map:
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
        BNE.W     VGETBLOCK.exit                ; no such block in the file, or a disk error
        ; A file with a private buffer does not use the cache: write the old block, then read the
        ; new one into the private buffer.
        MOVE.L    fcbBfAdr(A1,D1.W),D0
        BEQ.S     VGETBLOCK.findFree
        BSR.W     FlushOwnBuf                   ; also sets A4
        MOVE.L    D2,cobDBlk(A4)
        MOVE.L    D6,cobFlBlk(A4)
        CLR.B     cobFlags(A4)                  ; not empty, not dirty
        JSR       CacheIO(PC)                   ; read. A4 is the private buffer
        BEQ.W     VGETBLOCK.ok                  ; no error
        BSR.W     MarkEmpty                     ; the contents are not good
        BRA.W     VGETBLOCK.exit
        ; A volume: there is no file, and the block number is already the disk block.
VGETBLOCK.volume:
        MOVEQ     #0,D1
        MOVEQ     #0,D7
        MOVEQ     #-1,D6                        ; D6 = no block in a file
        MOVEQ     #0,D4
        ; Look for a free buffer, and for a volume also for the block. A0 = the last empty buffer,
        ; A1 = the oldest clean one, A5 = the oldest dirty one.
VGETBLOCK.findFree:
        SUBA.L    A0,A0
        SUBA.L    A1,A1
        SUBA.L    A5,A5
        MOVEA.L   A3,A4
VGETBLOCK.nextBuffer:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     VGETBLOCK.select              ; back at the header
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
        BEQ.W     VGETBLOCK.found               ; the block is in the cache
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
VGETBLOCK.select:
        BTST      #gbexist,D3
        BEQ.S     VGETBLOCK.selectFree
        MOVEQ     #chnotfound,D0                ; the caller wants only a block from the cache
        BRA.W     VGETBLOCK.exit
VGETBLOCK.selectFree:
        MOVEA.L   A0,A4                         ; an empty one?
        MOVE.L    A4,D0
        BNE.S     VGETBLOCK.assign
        MOVEA.L   A1,A4                         ; a clean one?
        MOVE.L    A4,D0
        BNE.S     VGETBLOCK.assign
        MOVEA.L   A5,A4                         ; a dirty one?
        MOVE.L    A4,D0
        BNE.S     VGETBLOCK.writeDirty
        MOVEQ     #chNoBuf,D0                   ; all buffers are in use
        BRA.W     VGETBLOCK.exit
        ; Only dirty buffers are free. Write all dirty blocks of the file or volume, not only one.
        ; The source of Apple gives the cause (Cache.a:556-557): the disk must not get one changed
        ; block of a B-tree without the others. CacheFlag makes FlushCache write the
        ; control cache also.
VGETBLOCK.writeDirty:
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
        BNE.S     VGETBLOCK.assign
        ST        CacheFlag                     ; the control cache is full of dirty buffers: FlushCache must write it now
        ; Give the buffer to the new block.
VGETBLOCK.assign:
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
        BNE.S     VGETBLOCK.requeue             ; the caller writes the full block
        ; Read the block. The disk driver puts the tag bytes of the sector into low memory. On an
        ; HFS volume, BufTgDate is the write count of the block. The VCB must not have a smaller
        ; count, so that each write gets a new and higher number. VSETUPTAGS writes these counts.
        ; A 720K or 1440K disk has no tags. The SE FDHD and the Classic can read such a disk. Their
        ; driver puts the CRC of the data and 2 status bytes into BufTgDate (jtMRdData). The code
        ; here uses them as a count. Thus the write count of such a volume changes to an incorrect
        ; number.
VGETBLOCK.read:
        CLR.L     BufTgDate
        JSR       CacheIO(PC)
        BNE.S     VGETBLOCK.readError
        JSR       TFSVCBTst(PC)                 ; HFS?
        BNE.S     VGETBLOCK.requeue             ; MFS: the tag is a date
        MOVE.L    BufTgDate,D0
        CMP.L     vcbWrCnt(A2),D0
        BLS.S     VGETBLOCK.requeue
        MOVE.L    D0,vcbWrCnt(A2)
        BRA.S     VGETBLOCK.requeue
VGETBLOCK.readError:
        CLR.B     cbhFlags(A4)
        BSR.W     MarkEmpty
        BRA.S     VGETBLOCK.exit
        ; The block is in the cache.
VGETBLOCK.found:
        BSET      #cbhinuse,cbhFlags(A4)        ; mark it, and examine the old value
        BEQ.S     VGETBLOCK.wasFree             ; it was free
        MOVEQ     #chInUse,D0
        BRA.S     VGETBLOCK.exit
VGETBLOCK.wasFree:
        BTST      #gbRead,D3
        BNE.S     VGETBLOCK.read                ; the caller wants the contents of the disk
        ; Move the buffer to the start of the queue: it is the newest one.
VGETBLOCK.requeue:
        JSR       DQCBuf(PC)
        MOVEA.L   A3,A0
        JSR       NQCBuf(PC)
        BTST      #gbrelease,D3
        BEQ.S     VGETBLOCK.ok
        BCLR      #cbhinuse,cbhFlags(A4)
VGETBLOCK.ok:
        LEA       cbhData(A4),A0
        MOVEQ     #0,D0
VGETBLOCK.exit:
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
;        D1.W  the data size of a buffer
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
        BNE.S     InitCache.exit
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
InitCache.exit:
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
        BRA.S     VRELBLOCK.ok
VRELBLOCK.notTrash:
        BTST      #rbdirty,D1
        BEQ.S     VRELBLOCK.notDirty
        BSET      #cbhdirty,cbhFlags(A4)
VRELBLOCK.notDirty:
        BTST      #rbwrite,D1
        BEQ.S     VRELBLOCK.ok
        MOVEA.L   A1,A3                         ; WriteBlock of this ROM does not use A3
        JSR       WriteBlock(PC)
        BCLR      #cbhdirty,cbhFlags(A4)        ; clean, also after an error
        BRA.S     VRELBLOCK.exit
VRELBLOCK.ok:
        CLR.W     D0
VRELBLOCK.exit:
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
VTRASHVBLKS.next:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     VTRASHVBLKS.exit              ; back at the header
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VTRASHVBLKS.next
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VTRASHVBLKS.next
        BSR.W     MarkEmpty
        BRA.S     VTRASHVBLKS.next
VTRASHVBLKS.exit:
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
        BRA.S     TrashStart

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
        BLE.S     TrashExit
        MOVEA.L   FCBSPtr,A1
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        MOVE.L    fcbFlNm(A1,D1.W),D3           ; D3 = file number
        BTST      #fcbRscBit,fcbMdRByt(A1,D1.W)
        SNE       D6                            ; D6 = fork
        ; The private buffer is not in the queue, so examine it here.
        BSR.W     CACHE
        BEQ.S     TrashStart
        BTST      #cbhempty,cobFlags(A4)
        BNE.S     TrashStart
        MOVE.L    cobFlBlk(A4),D0
        CMP.L     D4,D0
        BLT.S     TrashStart
        CMP.L     D5,D0
        BGT.S     TrashStart
        BSR.W     MarkEmpty
TrashStart:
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
VTRASHBLOCKS.next:
        MOVEA.L   (A4),A4
        CMPA.L    A3,A4
        BEQ.S     TrashExit                     ; back at the header
        BTST      #cbhempty,cbhFlags(A4)
        BNE.S     VTRASHBLOCKS.next
        CMPA.L    cbhVCBPtr(A4),A2
        BNE.S     VTRASHBLOCKS.next
        CMP.L     cbhFlNum(A4),D3
        BNE.S     VTRASHBLOCKS.next
        TST.W     D1
        BEQ.S     VTRASHBLOCKS.trash            ; all blocks of the file
        CMP.B     cbhFkType(A4),D6
        BNE.S     VTRASHBLOCKS.next
        MOVE.L    cbhFlBlk(A4),D0
        CMP.L     D4,D0
        BLT.S     VTRASHBLOCKS.next
        CMP.L     D5,D0
        BGT.S     VTRASHBLOCKS.next
VTRASHBLOCKS.trash:
        BSR.W     MarkEmpty
        BRA.S     VTRASHBLOCKS.next
TrashExit:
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
        BNE.S     VCACHERDIP.exit               ; a MOVEM keeps the flags of FlushCache
        JSR       Lg2Phys(PC)                   ; D3 = first disk block, D6 = number of bytes
        BNE.S     VCACHERDIP.exit
        JSR       RdBlocks(PC)
VCACHERDIP.exit:
        BRA.S     RdWrIPExit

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
; Out:   D0.W  0 = no error, other = an error. The flags agree with D0.W
;        D6.L  the number of bytes to write, from Lg2Phys. It can be less than D4
; Uses:  D0, D6
; Apple: OS/HFS/Cache.a:1020-1043
;---------------------------------------------------------------------------------------------------
VCACHEWRIP:
        MOVE.L    (SP)+,-(A6)
        MOVE.L    D3,-(A6)
        JSR       Lg2Phys(PC)                   ; D3 = first disk block, D6 = number of bytes
        BNE.S     RdWrIPExit
        MOVEM.L   D1-D2,-(A6)
        MOVE.W    D1,D0
        MOVE.L    D5,D1
        MOVE.L    D6,D2
        BSR.W     TrashBlocks                   ; the cache has old data for these bytes
        MOVEM.L   (A6)+,D1-D2
        JSR       WrBlocks(PC)
RdWrIPExit:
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

;---------------------------------------------------------------------------------------------------
; CacheIO                                                                                   $009702
;
; Reads a disk block into a cache buffer or into a private buffer.
; In:    A4.L  the cache buffer header, with the disk block in cbhDBlk
;        A2.L  the VCB
; Out:   D0.W  0 = no error, offLinErr = the disk is not in the drive, ioErr = all other errors. The
;        flags agree with D0.W
; Uses:  D0
; Name:  Apple, map: the name of the module
; Map:   CACHEIO, READOWNBUF and READBLOCK. The last 2 are in CacheIO.a:108-109. TFSRFN1.a has a
;        different routine, ReadBlock. The assembler reads READBLOCK and ReadBlock as 2 names
; Apple: OS/HFS/CacheIO.a:108-114 and 157-176
;---------------------------------------------------------------------------------------------------
CacheIO:
READOWNBUF:
READBLOCK:
        MOVE.L    (SP)+,-(A6)                   ; VBASICIO gets the return address and D1-A5 from the stack at A6
        MOVEM.L   D1-A5,-(A6)
        MOVEQ     #0,D1                         ; 0 = read
        BRA.S     SetUpIO

;---------------------------------------------------------------------------------------------------
; WriteOwnBuf                                                                               $00970C
;
; Writes the private buffer of a file to the disk.
; In:    A4.L  the address of the data - lenCBH
;        A1.L, D1.W  the FCB table and the reference number of the file
;        A2.L  the VCB
; Out:   D0.W  as CacheIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:132-135
;
;---------------------------------------------------------------------------------------------------
WriteOwnBuf:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        BRA.S     WriteFBlk

;---------------------------------------------------------------------------------------------------
; WriteBlock                                                                                $009714
;
; Writes a cache buffer to its disk block. It does not change the dirty flag: the callers do that.
; In:    A4.L  the cache buffer header
; Out:   D0.W  as CacheIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:137-176
;---------------------------------------------------------------------------------------------------
WriteBlock:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        MOVEA.L   cbhVCBPtr(A4),A2
        MOVE.L    cbhDBlk(A4),D0                ; for a volume block: the tag has the disk block
        MOVE.W    cbhFRefNum(A4),D1
        BEQ.S     WriteBlock.tags               ; no file
WriteFBlk:
        MOVEA.L   FCBSPtr,A1
        MOVE.L    cbhFlBlk(A4),D0               ; for a file: the tag has the file block
WriteBlock.tags:
        BSR.W     SetUpTags
        MOVEQ     #1,D1                         ; 1 = write
SetUpIO:
        ; Fill the parameter block of the File Manager. There is only one, because the File Manager
        ; does one call at a time.
        LEA       Params,A0
        MOVE.W    vcbDrvNum(A2),ioDrvNum(A0)
        MOVE.W    vcbDRefNum(A2),ioRefNum(A0)
        LEA       cbhData(A4),A1
        MOVE.L    A1,ioBuffer(A0)
        MOVE.W    #1,ioPosMode(A0)              ; from the start of the disk
        MOVE.L    #bufSiz,ioByteCount(A0)
        MOVE.L    cbhDBlk(A4),D0
        LSL.L     #8,D0
        ADD.L     D0,D0                         ; block * 512
        MOVE.L    D0,ioPosOffset(A0)
CallBasicIO:
        ; All disk access of the File Manager goes through this vector. A0 = the parameter block,
        ; D1.B = 0 for a read.
        MOVE.L    JBasicIO,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; VBASICIO                                                                                  $00976E
;
; Calls the disk driver for the File Manager, and continues the File Manager when the driver is
; ready. All disk access of the File Manager comes here.
;
; This is the reason for the stack at A6. Each File Manager routine that can come here moves its
; return address and registers from the usual stack to the stack at A6. Thus, when VBASICIO has
; started the driver, the usual stack is the same as at the start of the call to the File Manager.
; One RTS then goes back to the program, and the File Manager waits. When the driver is done, it
; calls RWIOComp in an interrupt. RWIOComp loads A6 again and continues the File Manager after the
; read or write. The File Manager code has no special parts for this.
; In:    A0.L  the parameter block, complete but for ioCompletion
;        D1.B  0 = read, other = write
;        FSCallAsync  0 = wait for the driver
;        (A6)  D1-D7/A0-A5 of the caller, then its return address
; Out:   D0.W  0 = no error, offLinErr = the disk is not in the drive, ioErr = all other errors. The
;        flags agree with D0.W
;        FSIOErr  the error of the driver, if D0.W is ioErr
;        D1-D7, A0-A5 from the stack at A6
; Uses:  D0-D7, A0-A6. D1-D7 and A0-A5 get the values of the caller again
; Apple: Patches/PatchPlusROM.a:2822-2882, the repaired version for the Macintosh Plus: the same
;        code. OS/HFS/CacheIO.a:183-317 also has a test of the SCSI bus, keeps all registers at
;        RWCont, and gives notEnoughMemoryErr to the caller
;---------------------------------------------------------------------------------------------------
VBASICIO:
        MOVE.L    A6,HFSStkPtr                  ; for the completion routine
        TST.B     FSCallAsync
        BNE.S     VBASICIO.async
        TST.B     D1
        BNE.S     VBASICIO.syncWrite
        _Read
        BRA.S     RWGetStack
VBASICIO.syncWrite:
        _Write
        BRA.S     RWGetStack
VBASICIO.async:
        LEA       RWIOComp(PC),A1
        MOVE.L    A1,ioCompletion(A0)
        ; The driver can be done before the trap returns, or after. The code after the trap and the
        ; completion routine each set hfsContd. The one that finds the bit set is the last of the 2,
        ; and it continues the File Manager. The first one only returns.
        BCLR      #hfsContd,HFSFlags
        TST.B     D1
        BNE.S     VBASICIO.asyncWrite
        DC.W      $A402                         ; _Read ,ASYNC
        BRA.S     VBASICIO.started
VBASICIO.asyncWrite:
        DC.W      $A403                         ; _Write ,ASYNC
VBASICIO.started:
        BEQ.S     VBASICIO.wait                 ; no error from the driver
        TST.W     ioResult(A0)
        BLE.S     RWCont                        ; an error: do not wait, continue the file call here
VBASICIO.wait:
        BSET      #hfsContd,HFSFlags
        BNE.S     RWGetStack                    ; the driver is ready: continue here
RWReturn:
        ; This RTS goes back to the program. If RWIOComp continued the File Manager, the RTS goes to
        ; .restore.
        RTS

;---------------------------------------------------------------------------------------------------
; RWIOComp                                                                                  $0097AE
;
; The completion routine for an asynchronous disk access. It usually runs in an interrupt, and
; continues the File Manager there. The File Manager can call VBASICIO again for the next block:
; then that RTS comes back here.
; In:    D0.W  the result of the driver
;        HFSStkPtr  the stack at A6, from VBASICIO
; Out:   as VBASICIO, for the File Manager routine that waits
; Uses:  D0-D3, A0-A3
; Apple: Patches/PatchPlusROM.a:2859-2882, OS/HFS/CacheIO.a:291-317
;---------------------------------------------------------------------------------------------------
RWIOComp:
        BSET      #hfsContd,HFSFlags
        BEQ.S     RWReturn                      ; the trap did not return: VBASICIO continues
RWCont:
        MOVEM.L   D4-D7/A4-A6,-(SP)             ; an interrupt routine must not change these registers
        PEA       RWIOComp.restore(PC)          ; the RTS of the File Manager comes to .restore
RWGetStack:
        MOVEA.L   HFSStkPtr,A6
        MOVEM.L   (A6)+,D1-A5                   ; the registers of the File Manager routine
        MOVE.L    (A6)+,-(SP)                   ; its return address
        TST.W     D0
        BEQ.S     RWIOComp.setFlags             ; no error
        CMPI.W    #-$41,D0                      ; offLinErr = -65
        BEQ.S     RWIOComp.setFlags             ; this error goes to the caller without a change
        MOVE.W    D0,FSIOErr                    ; keep the error of the driver
        MOVEQ     #-$24,D0                      ; ioErr = -36
RWIOComp.setFlags:
        TST.W     D0
        RTS
RWIOComp.restore:
        MOVEM.L   (SP)+,D4-D7/A4-A6
        RTS

;---------------------------------------------------------------------------------------------------
; RdBlocks                                                                                  $0097E2
;
; Reads blocks from the disk into the buffer of the program. This is only the jump through the
; vector JRdBlocks, and a patch can replace the routine there. VRDBLOCKS is the routine in the ROM,
; and it has the inputs and the outputs.
; In:    JRdBlocks  address of the routine
; Out:   as VRDBLOCKS
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:342-344
;---------------------------------------------------------------------------------------------------
RdBlocks:
        MOVE.L    JRdBlocks,-(SP)               ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VRDBLOCKS                                                                                 $0097E8
;
; Reads blocks that are together on the disk into the buffer of the program. VWRBLOCKS uses the same
; code for a write.
; In:    A0.L  the parameter block of the program. The data goes to ioBuffer + ioActCount
;        A2.L  the VCB
;        D3.L  the first disk block
;        D6.L  the number of bytes
; Out:   D0.W  as VBASICIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:345-375
;---------------------------------------------------------------------------------------------------
VRDBLOCKS:
        MOVEQ     #0,D0                         ; 0 = read
RdWrBlocks:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        MOVEA.L   ioBuffer(A0),A5
        ADDA.L    ioActCount(A0),A5             ; after the bytes of earlier parts
        MOVE.W    D0,D1
        MOVEQ     #rdVerify,D0                  ; keep only the verify bit of the position mode
        AND.B     ioPosMode+1(A0),D0
        LEA       Params,A0                     ; the parameter block of the File Manager
        MOVE.W    vcbDRefNum(A2),ioRefNum(A0)
        MOVE.W    vcbDrvNum(A2),ioDrvNum(A0)
        MOVE.L    A5,ioBuffer(A0)
        MOVE.L    D6,ioReqCount(A0)
        MOVE.W    #1,ioPosMode(A0)              ; from the start of the disk
        OR.B      D0,ioPosMode+1(A0)            ; the driver can do a verify
        MOVE.L    D3,D0
        LSL.L     #8,D0
        ADD.L     D0,D0                         ; block * 512
        MOVE.L    D0,ioPosOffset(A0)
        BRA.W     CallBasicIO

;---------------------------------------------------------------------------------------------------
; WrBlocks                                                                                  $009830
;
; Writes blocks from the buffer of the program to the disk. This is only the jump through the vector
; JWrBlocks, and a patch can replace the routine there. VWRBLOCKS is the routine in the ROM, and it
; has the inputs and the outputs.
; In:    JWrBlocks  address of the routine
; Out:   as VWRBLOCKS
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:377-379
;---------------------------------------------------------------------------------------------------
WrBlocks:
        MOVE.L    JWrBlocks,-(SP)               ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VWRBLOCKS                                                                                 $009836
;
; Writes blocks that are together on the disk from the buffer of the program.
; In:    A0.L  the parameter block of the program. The data comes from ioBuffer + ioActCount
;        A1.L, D1.W  the FCB table and the reference number of the file
;        A2.L  the VCB
;        D3.L  the first disk block
;        D5.L  the byte position in the file, for the tag
;        D6.L  the number of bytes
; Out:   D0.W  as VBASICIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:380-388
;---------------------------------------------------------------------------------------------------
VWRBLOCKS:
        MOVE.L    D5,D0
        LSR.L     #8,D0
        LSR.L     #1,D0                         ; D0 = the first file block
        BSR.S     SetUpTags
        MOVEQ     #1,D0                         ; 1 = write
        BRA.S     RdWrBlocks

;---------------------------------------------------------------------------------------------------
; SetUpTags                                                                                 $009842
;
; Makes the tag bytes for a disk write. This is only the jump through the vector JSetUpTags, and a
; patch can replace the routine there. VSETUPTAGS is the routine in the ROM, and it has the inputs.
; In:    JSetUpTags  address of the routine
; Out:   as VSETUPTAGS
; Uses:  D0
; Name:  Apple, CacheIO.a:390
; Apple: OS/HFS/CacheIO.a:390-392
;---------------------------------------------------------------------------------------------------
SetUpTags:
        MOVE.L    JSetUpTags,-(SP)              ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VSETUPTAGS                                                                                $009848
;
; Makes the tag bytes for a disk write in low memory. A tag says which file a disk block belongs to,
; so that a repair program can put a damaged disk together again. The driver of the SE FDHD and of
; the Classic does not write tags to a 720K or 1440K disk.
; In:    D0.L  the file block, or the disk block for a volume block
;        D1.W  the reference number of the file, 0 = a volume block
;        A1.L  the FCB table
;        A2.L  the VCB
; Out:   BufTgFNum.L  the file number
;        BufTgFFlg.W  the file flags in the high byte. The low byte is bits 16-23 of the block
;        number
;        BufTgFBkNum.W  the low word of the block number
;        BufTgDate.L  HFS: the write count of the volume, MFS: the time
;        HFSTagData  two long words: the Finder type and the directory of the file, or 0
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:393-424
;---------------------------------------------------------------------------------------------------
VSETUPTAGS:
        TST.W     D1
        BEQ.S     VSETUPTAGS.volume
        MOVE.L    fcbFlNm(A1,D1.W),BufTgFNum
        MOVE.L    D0,BufTgFFlg                  ; also writes BufTgFBkNum
        MOVE.B    fcbMdRByt(A1,D1.W),BufTgFFlg  ; writes the flags over the high byte of the block number
        MOVE.L    fcbFType(A1,D1.W),HFSTagData
        MOVE.L    fcbDirID(A1,D1.W),HFSTagData+4
VSETUPTAGS.date:
        JSR       TFSVCBTst(PC)                 ; HFS?
        BNE.S     VSETUPTAGS.mfs
        MOVE.L    vcbWrCnt(A2),BufTgDate        ; the order of the writes
        ADDQ.L    #1,vcbWrCnt(A2)
        RTS
VSETUPTAGS.volume:
        MOVE.L    D0,BufTgFFlg
        MOVEQ     #fsRtParID,D0                 ; the file number of a volume block
        MOVE.L    D0,BufTgFNum
        CLR.L     HFSTagData
        CLR.L     HFSTagData+4
        BRA.S     VSETUPTAGS.date
VSETUPTAGS.mfs:
        MOVE.L    Time,BufTgDate
        RTS
