; HEAP.s
; Memory Manager: the traps (OS/MemoryMgr/MemoryMgr.a)
; $00DE68-$00E590
;
; This introduction is about the 3 files from HEAP.s to BLOCK2.s.
;
; The Memory Manager gives blocks of RAM to programs and to the other parts of the ROM. They call it
; through traps. _BlockMove, in BLOCK2.s, copies memory for all of them. The file system also calls
; it through the vector JBlockMove.
;
; HEAPS. A heap zone is a part of the RAM with a header of 52 bytes. After the header, the blocks
; follow each other without a space, up to a last block of 12 bytes without data. The system heap
; (SysZone) is the first zone, and the application heap (ApplZone) starts directly after it. In the
; first part of the start-up, the two are one zone (SetUpSysAppZone). A trap that makes a block uses
; TheZone, if the caller does not select the system heap.
;
; BLOCKS. The header of a block has 8 bytes. A pointer to a block points to the data after them.
;
;     byte 0      bits 7-6: the type, 0 = free, 1 = nonrelocatable, 2 = relocatable
;                 bits 3-0: the size correction, bytes at the end that are not for the caller
;     bytes 1-3   the size of the block, with the header
;     bytes 4-7   nonrelocatable: the address of the zone
;                 relocatable: the offset of the master pointer from the start of the zone
;
; ActualS makes the size of each block a multiple of 4, with a minimum of 12 bytes. InitZone makes
; sure that all blocks after the first one start at a multiple of 4. Thus the 68020 gets a long at
; the start of a block in one access to the RAM. After MoveHHi, blocks can be
; at other addresses.
;
; HANDLES. A master pointer holds the address of a relocatable block. A handle is the address of the
; master pointer. When a block moves, only its master pointer changes, and the handle stays correct.
; The high byte of a master pointer has the flags: bit 7 = locked, bit 6 = purgeable, bit 5 =
; resource. The free master pointers of a zone are a list, which starts at hFstFree.
;
; 24-BIT ADDRESSES. The 68020 has addresses of 32 bits. But the flags use the high byte of a master
; pointer, and the size of a block has only 24 bits. Thus this Memory Manager is correct only while
; the machine uses 24-bit addresses (SWAPMMUMODE.s). In that mode, the hardware ignores the high
; byte. The code removes it with Lo3Bytes before it compares addresses. The trap _StripAddress does
; the same for a program that changes to 32-bit addresses.
;
; HOW A TRAP WORKS. Most traps start with a prologue (MMPrologue, MMPPrologue, MMHPrologue). It
; saves the registers and finds the zone, which is in A6 for all internal routines. MMEpilogue
; writes MemErr and puts the registers back. The routines for the flags of a handle, such as HLOCK,
; do not do this.
;
; INCORRECT ADDRESSES. An address without memory can give a bus error, for example in the space of
; an empty slot. A program can give such an address to a trap. DerefHandle (the read of a handle),
; ZoneCheck and RECOVERHANDLE have a special routine at the bus error vector for one read. It puts a
; value into the exception frame of the 68020, and the processor continues as if the read gave this
; value. A test then finds that the value is not correct, and the program gets an error and not a
; system error. The read of the header of a block in WhichZone does not have this protection.
;
; ZoneCheck is the test of a zone. The first block of each zone contains master pointers. It is
; nonrelocatable, thus its header has the address of the zone.
;
; HOW A BLOCK GETS ITS SPACE. AllocBk makes all blocks. First it looks for a free block (BFindS). If
; there is none, BkCompactS tries 4 methods and stops when there is space:
;
;     1. move the relocatable blocks together (CompactHp)
;     2. make the application heap larger (GrowApplZone)
;     3. purge blocks (PurgeHeap)
;     4. call the GrowZone procedure of the program (StdGZ)
;
; StdGZ usually calls the procedure only if no block moves, or if the block that moves is the one
; that must become larger. For all other requests it gives 0, and the block does not move.
;
; A nonrelocatable block divides the free space. Thus MakePtrSpc first tries to clear a space for it
; near the start of the heap. MoveHHi moves a relocatable block up as far as possible, before the
; program locks it.
;
; THE LIMIT OF THE APPLICATION HEAP. The heap starts with 6K bytes and becomes larger up to
; ApplLimit. The stack is above that limit. IAZ and SetApplLimit put the limit a minimum of
; DefltStack bytes below the stack pointer. HiHeapMark is the same limit, or the end of a zone above
; it. StackSpace gives the space from there to the stack pointer.
;
; A NEW APPLICATION HEAP. InitApplZone removes the heap of the program before. LAUNCH in LOADER.s
; and the start-up call it. It has 3 parts, and a patch can replace the first and the last through
; the vectors JIAZInit and JIAZPostInit:
;
;     VIAZINIT       writes the volumes to their disks, clears hooks, stops the sound, and removes
;                    the tasks of VBLQueue and the ports that are in the memory of the program
;     IAZ            closes the resource files of the program and makes the new zone
;     VIAZPOSTINIT   loads the packages again, and corrects the drivers that were in the heap
;
; BLOCKMOVE. The block can be code. Thus _BlockMove first clears the instruction cache of the 68020
; through JCacheFlush. The Memory Manager moves its blocks with the same routine (HBlockMove). This
; keeps a code segment correct when it moves.
;
; FAULTS. SetApplBase, FlushApplPorts, ResrvMem, MaxMem, StackSpace, MaxApplZone, DisposePtr,
; CheckClear, ReallocHandle, RECOVERHANDLE, HFlagsStart and MoveHHi have faults.

;---------------------------------------------------------------------------------------------------
; SetApplBase                                                                               $00DE68
;
; Puts the start of the application heap at a new address and makes the heap empty. The system heap
; continues up to the new address. If the new address is below the end of the system heap, the
; system heap does not change. The application heap then starts directly after it.
;
; Inside Macintosh says that the routine then calls InitApplZone. The ROM calls only IAZ. Thus it
; does not write the volumes to their disks and does not start the packages again. A patch of Apple
; calls InitApplZone before and after this routine (MemoryMgrPatches.a:158-165).
;
; Name:  Apple, OS/MemoryMgr/MemoryMgr.a:739.
; Map:   SETAPPLBASE and HEAP
; In:    A0.L  the new start of the application heap
; Out:   D0.L  0, always
;        ApplZone, TheZone, HeapEnd, ApplLimit, HiHeapMark  the values for the new heap
; Uses:  D0, D1, A0, A1, and what ResErrProc changes
; Apple: OS/MemoryMgr/MemoryMgr.a:739-761
;---------------------------------------------------------------------------------------------------
SetApplBase:
HEAP:
        MOVEM.L   D3/A2-A6,-(SP)
        MOVEA.L   SysZone,A6
        MOVE.L    A0,D0
        ADDQ.L    #3,D0                         ; round up to a multiple of 4
        ANDI.W    #$FFFC,D0
        MOVEA.L   D0,A0
        SUBA.W    #minFree24,A0                 ; the new last block of the system heap
        CMPA.L    bkLim(A6),A0
        BLS.S     SetApplBase.SABInitAppl       ; the system heap is larger than this
        JSR       ZoneAdjustEnd(PC)             ; make the system heap larger
SetApplBase.SABInitAppl:
        BSR.S     IAZ
        MOVEM.L   (SP)+,D3/A2-A6
        RTS

;---------------------------------------------------------------------------------------------------
; InitApplZone                                                                              $00DE8E
;
; The trap _InitApplZone: makes a new, empty application heap. The work has 3 parts. The first and
; the last go through vectors, and a patch can thus replace them: VIAZINIT cleans the system of the
; data of the program before, and VIAZPOSTINIT prepares the new heap.
;
; In:    none
; Out:   D0.L  0, always
;        ApplZone, TheZone, ApplLimit, HeapEnd  for the new heap
; Uses:  D0, D1, A0, A1, and what IAZNotify and ResErrProc change
; Apple: OS/MemoryMgr/MemoryMgr.a:851-861
;---------------------------------------------------------------------------------------------------
InitApplZone:
        MOVEA.L   JIAZInit,A0                   ; the address of VIAZINIT (trap $A0BA), or of a patch
        JSR       (A0)
        BSR.S     IAZ
        MOVEA.L   JIAZPostInit,A0               ; the address of VIAZPOSTINIT (trap $A0BB), or of a patch
        JSR       (A0)
        MOVEQ     #0,D0                         ; no error
        MOVE.W    D0,MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; IAZ                                                                                       $00DEA4
;
; Makes the application heap immediately above the system heap, with a first size of 6K. It sets the
; limit of the heap below the stack.
;
; In:    SP    the limit is this address less DefltStack. In the SE it depends on BufPtr
; Out:   D0.L  0, always
;        ApplZone, TheZone  the new zone
;        ApplLimit, HiHeapMark  the limit
;        HeapEnd  the end of the new zone
; Uses:  D0, D1, A0, A1, and what ResErrProc changes
; Name:  Apple, MemoryMgr.a:876
; Apple: OS/MemoryMgr/MemoryMgr.a:865-945
;---------------------------------------------------------------------------------------------------
IAZ:
        MOVE.L    A6,-(SP)
        _RsrcZoneInit                           ; the resource files of the old heap close
        CLR.L     ApplZone                      ; no zone at this time
        MOVE.L    SP,D1
        SUB.L     DefltStack,D1
        MOVE.L    D1,ApplLimit                  ; D1 = the limit
        MOVE.L    D1,HiHeapMark                 ; the heap did not go above this address
        ; The new zone starts after the last block of the system heap. That block has
        ; 12 bytes.
        MOVEA.L   SysZone,A6
        MOVEA.L   bkLim(A6),A0
        LEA       minFree24(A0),A0
        MOVEA.L   A0,A1
        ADDA.W    #$1800,A1                     ; the first size of the heap: 6K
        CMPA.L    D1,A1
        BCS.S     IAZ.makeZone                  ; there is sufficient space
        MOVEA.L   D1,A1                         ; stop at the limit below the stack
        ; Make the input record of InitZone on the stack, from its end to its start.
IAZ.makeZone:
        CLR.L     -(SP)                         ; pGrowZone: no procedure
        MOVE.W    #$40,-(SP)                    ; cMoreMasters: 64 master pointers in each block
        MOVE.L    A1,-(SP)                      ; limitPtr
        MOVE.L    A0,-(SP)                      ; startPtr
        MOVE.L    A0,ApplZone
        MOVEA.L   SP,A0
        _InitZone
        ADDA.W    #14,SP                        ; remove the record
        MOVEA.L   TheZone,A6
        MOVE.L    bkLim(A6),HeapEnd
        MOVEQ     #0,D0
        MOVE.W    D0,MemErr
        MOVEA.L   (SP)+,A6
        RTS

;---------------------------------------------------------------------------------------------------
; VIAZINIT                                                                                  $00DEF8
;
; The first part of _InitApplZone. It tells the system, clears some variables of the application
; before, and flushes the volumes in the drives. Then it stops all sound and removes the VBL tasks
; (only those of VBLQueue) and the ports of the application before.
;
; In the SE only LAUNCH clears the hooks and removes the VBL tasks. Here each caller of
; _InitApplZone gets this. Its address is in JIAZInit.
;
; In:    IAZNotify  a routine of the system to call first, or 0 or a negative number for none
; Out:   none
; Uses:  D0, D1, A0, A1, and what IAZNotify changes
; Apple: OS/MemoryMgr/MemoryMgr.a:949-1010
;---------------------------------------------------------------------------------------------------
VIAZINIT:
        MOVE.L    IAZNotify,D0
        BLE.S     VIAZINIT.notified             ; none
        MOVEA.L   D0,A0
        JSR       (A0)
VIAZINIT.notified:
        MOVE.W    #-1,WWExist                   ; also QDExist: no windows and no QuickDraw
        ST        FMExist                       ; the fonts have no initial values
        CLR.L     MenuList
        MOVE.L    MinusOne,LastSPExtra          ; a value that makes the font data in memory not correct
        ST        SEvtEnb                       ; system events are on
        ; Flush each volume that is in a drive. The parameter block is on the stack and all zero.
        MOVEQ     #ioVQElSize/2-1,D0
VIAZINIT.clear:
        CLR.W     -(SP)
        DBF       D0,VIAZINIT.clear
        MOVEA.L   SP,A0
        MOVE.L    $0358,D0                      ; VCBQHdr + qHead: the first volume
VIAZINIT.nextVolume:
        BEQ.S     VIAZINIT.flushed              ; end of the list
        MOVEA.L   D0,A1
        MOVE.W    vcbDrvNum(A1),ioVDrvNum(A0)
        BEQ.S     VIAZINIT.skip                 ; the volume is not in a drive
        _FlushVol
VIAZINIT.skip:
        MOVE.L    qLink(A1),D0
        BRA.S     VIAZINIT.nextVolume
VIAZINIT.flushed:
        ADDA.W    #ioVQElSize,SP
        ; The hooks and routines of the application before go away with its heap.
        CLR.L     DragHook
        CLR.L     DeskHook
        LEA       CloseOrnHook,A0
        CLR.L     (A0)+                         ; CloseOrnHook
        CLR.L     (A0)+                         ; RestProc
        CLR.L     (A0)+                         ; SaveProc
        CLR.W     TaskLock                      ; also FScaleDisable, the byte after it
        CLR.L     ResErrProc
        CLR.L     EjectNotify
        MOVEA.L   JSoundDead,A0                 ; SNDAPPDEAD (trap $A0B8), or a patch
        JSR       (A0)                          ; stops the sound of the application
        BSR.W     FlushApplVBLs
        BSR.S     FlushApplPorts                ; ports in the memory of the program
        RTS

;---------------------------------------------------------------------------------------------------
; FlushApplPorts                                                                            $00DF6A
;
; Removes the ports in the memory of the program from PortList. QuickDraw keeps the address of
; each open port there. This memory gets new contents, and the addresses are then not correct.
;
; In:    PortList  a handle: a word with the number of ports, then their addresses. -1 = there is no
;                  list
; Out:   PortList  without the ports of the application
; Uses:  D0, D1, A0, A1
; Name:  Apple, MemoryMgr.a:1032
; Apple: OS/MemoryMgr/MemoryMgr.a:1032-1069
;---------------------------------------------------------------------------------------------------
FlushApplPorts:
        MOVEA.L   PortList,A1
        CMPA.L    MinusOne,A1
        BEQ.S     FlushApplPorts.done           ; no list
        MOVEA.L   (A1),A1
        MOVEA.L   A1,A0                         ; A0 = the count
        MOVE.W    (A1)+,D1                      ; D1 = the number of ports
        BRA.S     FlushApplPorts.next
FlushApplPorts.search:
        MOVE.L    (A1)+,D0                      ; a port
        BSR.W     AppZoneAddr
        BEQ.S     FlushApplPorts.delete         ; it is in the memory of the program
FlushApplPorts.next:
        DBF       D1,FlushApplPorts.search
        BRA.S     FlushApplPorts.done           ; no more ports
        ; Take the port out of the list. Munger replaces its 4 bytes with 0 bytes. The first place
        ; after the count with this value is usually the correct one. There is a fault: Munger
        ; compares at each byte. The port $00aabb00 is also 1 byte after the start of an earlier
        ; port $0000aabb. That port then goes out of the list too.
FlushApplPorts.delete:
        SUBQ.W    #1,(A0)                       ; one port less
        MOVE.L    -(A1),-(SP)                   ; the address to look for
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    PortList,-(SP)                ; h: the list
        MOVEQ     #2,D0
        MOVE.L    D0,-(SP)                      ; offset: start after the count
        PEA       $C(SP)                        ; ptr1: the address above
        MOVEQ     #4,D0
        MOVE.L    D0,-(SP)                      ; len1
        PEA       FlushApplPorts.done(PC)       ; ptr2: not NIL, thus Munger replaces the bytes
        CLR.L     -(SP)                         ; len2: 0 bytes
        _Munger
        ADDQ.W    #8,SP                         ; the result and the address
        BRA.S     FlushApplPorts                ; the block can move: start again from the first port
FlushApplPorts.done:
        RTS

;---------------------------------------------------------------------------------------------------
; VIAZPOSTINIT                                                                              $00DFAE
;
; The last part of _InitApplZone. It loads the packages again, and corrects the drivers that had
; memory in the old heap.
;
; In:    none
; Out:   CurApRefNum  0: no resource file of an application is open
; Uses:  D0, A0
; Apple: OS/MemoryMgr/MemoryMgr.a:1110-1133. That version also clears the cache for PACK 6
;---------------------------------------------------------------------------------------------------
VIAZPOSTINIT:
        _InitAllPacks                           ; the packages were in the heap before
        CLR.W     CurApRefNum                   ; all resource files in the old heap closed
        _RDrvrInstall                           ; InstallRDrivers
        RTS

;---------------------------------------------------------------------------------------------------
; InitZone                                                                                  $00DFB8
;
; Makes a heap zone in a given part of the memory and makes it the current zone. The zone has a
; header of 52 bytes, then one large free block, and at the end a last block of 12 bytes.
; Then the routine allocates the first block of master pointers.
;
; In:    A0.L  a record: startPtr.L, limitPtr.L, cMoreMasters.W (the number of master pointers in a
;              block), pGrowZone.L
; Out:   D0.L  0, always
;        TheZone  the new zone
;        HiHeapMark  the end of the zone, if that is higher and is below the stack
; Uses:  D0, D1, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1161-1301. That source of 1994 also has parts for the 68040, for
;        32-bit zones and for the disk cache.
;---------------------------------------------------------------------------------------------------
InitZone:
        MOVEM.L   A2-A3/A6,-(SP)
        MOVEA.L   A0,A1
        MOVEA.L   (A1)+,A6                      ; startPtr
        MOVE.L    A6,TheZone
        MOVEA.L   A6,A0
        MOVEA.L   A6,A2
        MOVEQ     #heapData/4-1,D1              ; clear the zone header
InitZone.IZClr24:
        CLR.L     (A0)+                         ; this leaves A0 at the first block
        DBF       D1,InitZone.IZClr24
        MOVE.L    (A1)+,D1                      ; limitPtr
        AND.L     Lo3Bytes,D1
        ANDI.W    #$FFFC,D1                     ; round down to a multiple of 4
        MOVEA.L   D1,A3
        ; Make HiHeapMark higher if the new end is above it. A zone above the stack does not count.
        CMPA.L    HiHeapMark,A3
        BLT.S     InitZone.makeLast             ; below the mark
        MOVE.L    SP,D1
        AND.L     Lo3Bytes,D1
        CMPA.L    D1,A3
        BGT.S     InitZone.makeLast             ; above the stack
        MOVE.L    A3,HiHeapMark
InitZone.makeLast:
        MOVEQ     #minFree24,D1
        ; Make the last block and fill the fields of the header in their order. A2 goes through the
        ; header.
        SUBA.L    D1,A3
        MOVE.L    D1,(A3)                       ; a free block of 12 bytes
        MOVE.L    A3,(A2)+                      ; bkLim
        MOVE.L    A0,(A2)+                      ; purgePtr: the first block
        ADDQ.W    #4,A2                         ; hFstFree stays 0: no master pointers
        SUBA.L    A0,A3
        MOVE.L    A3,D0
        MOVE.L    D0,(A2)+                      ; zcbFree: all bytes between the header and the last block
        MOVE.W    (A1)+,D1                      ; cMoreMasters, for later
        MOVE.L    (A1)+,(A2)+                   ; gzProc
        LEA       StdGZ(PC),A1
        MOVE.L    A1,zoneStdGZ-mAllocCnt(A2)    ; it calls the procedure of the user
        MOVE.W    D1,(A2)+                      ; mAllocCnt
        MOVE.W    MMDefFlags,(A2)+              ; flags: the default for all zones
        JSR       MakeBkF(PC)                   ; one free block, with the size in D0
        JSR       HMakeMoreMasters(PC)          ; the first block of master pointers
        ; If the zone does not start at a multiple of 4, the blocks also do not. Then make the block
        ; of master pointers 2 bytes longer, and the free block after it 2 bytes shorter. The blocks
        ; after it start at a multiple of 4.
        MOVE.L    A6,D0
        BTST      #1,D0
        BEQ.S     InitZone.postMPAlign          ; the zone is at a multiple of 4
        SUBQ.L    #2,zcbFree(A6)
        LEA       heapData(A6),A0               ; the block of master pointers
        MOVEA.L   A0,A1
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        ADDA.L    D0,A1                         ; A1 = the free block after it
        ADDQ.B    #2,(A0)                       ; 2 more bytes that the owner does not use
        ADDQ.L    #2,(A0)                       ; 2 more bytes in the block
        SUBQ.L    #2,(A1)
        MOVE.L    (A1),2(A1)                    ; move the header of the free block
        ADDQ.L    #2,A1
        MOVE.L    A1,allocPtr(A6)
InitZone.postMPAlign:
        MOVEM.L   (SP)+,A2-A3/A6
IZCleanExit:
        ; The end of some traps that cannot have an error.
        MOVEQ     #0,D0
        MOVE.W    D0,MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; GetZone                                                                                   $00E052
;
; Gives the current heap zone.
;
; In:    none
; Out:   A0.L  the zone
;        D0.L  0, always
; Uses:  D0, A0
; Apple: OS/MemoryMgr/MemoryMgr.a:1452-1455
;---------------------------------------------------------------------------------------------------
GetZone:
        MOVEA.L   TheZone,A0
        BRA.S     IZCleanExit

;---------------------------------------------------------------------------------------------------
; SetZone                                                                                   $00E058
;
; Sets the current heap zone. The routine does not examine the address.
;
; In:    A0.L  the zone
; Out:   D0.L  0, always
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgr.a:1473-1476
;---------------------------------------------------------------------------------------------------
SetZone:
        MOVE.L    A0,TheZone
        BRA.S     IZCleanExit

;---------------------------------------------------------------------------------------------------
; MaxBlock                                                                                  $00E05E
;
; Tells how large a block can be after a compaction, but does not move a block. It continues in the
; code of CompactMem.
;
; The method: it asks for a block of 8 MB, which no heap can have. CompactHp first looks if a
;             compaction gives the block. Thus the answer is always no, and only the largest size is
;             the result.
;
; ActualS makes each new block a multiple of 4. If the largest free block does not have such a size,
; the result is 2 too large: a block of that size does not fit. A patch of Apple for this ROM takes 2
; from each result above 0 (PatchIIROM.a:3545-3562). Such free blocks come from MoveHHi. It
; divides a block at the size of its stack buffer. That size can be 2 more than a multiple of 4.
; The patch of Apple for MoveHHi makes more of these blocks, because it uses the fast copy more
; frequently.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the largest size, without the header, or memAZErr if the zone is not correct
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1514-1551
;---------------------------------------------------------------------------------------------------
MaxBlock:
        MOVE.L    #maxSize,D0
        JSR       MMPrologue(PC)
        MOVEQ     #1,D1                         ; only look
        BRA.S     CMGuts

;---------------------------------------------------------------------------------------------------
; CompactMem                                                                                $00E06C
;
; Moves the relocatable blocks of a heap down, until there is a free block of the given size. It
; does not purge blocks.
;
; In:    D0.L  the size that the caller wants
;        D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the size of the largest free block that it found, without the header, or memAZErr if
;              the zone is not correct
;        A0.L  the free block, after its header, or NIL if none is sufficiently large. The trap
;              dispatcher then gives the A0 of the caller back
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1518-1551
;---------------------------------------------------------------------------------------------------
CompactMem:
        JSR       MMPrologue(PC)
        MOVEQ     #0,D1                         ; move the blocks
CMGuts:
        JSR       ActualS(PC)                   ; D0 = the size with the header
        LEA       flags(A6),A1
        MOVE.B    (A1),D2                       ; keep the flags of the zone
        TST.B     D1
        BNE.S     CompactMem.onlyLook           ; MaxBlock
        ; fNSelCompct = 1 makes CompactHp move blocks immediately. With 0, it first looks if that
        ; gives a sufficient block.
        BSET      #fNSelCompct,(A1)
        BRA.S     CompactMem.compact
CompactMem.onlyLook:
        BCLR      #fNSelCompct,(A1)
CompactMem.compact:
        JSR       CompactHp(PC)                 ; D1 = the largest size, A0 = the block or 0
        MOVE.B    D2,(A1)                       ; the initial flags
        MOVE.L    D1,D0
        BEQ.S     PMExit                        ; no free block
        SUBQ.L    #blkData24,D0
        MOVE.L    A0,D1
        BEQ.S     PMExit                        ; none is sufficiently large
        BRA.S     PMExitOk                      ; give the address after the header

;---------------------------------------------------------------------------------------------------
; PurgeMem                                                                                  $00E09C
;
; Purges blocks and compacts the heap until there is a free block of the given size. The caller gets
; only yes or no, not the block.
;
; In:    D0.L  the size that the caller wants
;        D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  0, memFullErr, or memAZErr if the zone is not correct
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1602-1615
;---------------------------------------------------------------------------------------------------
PurgeMem:
        JSR       MMPrologue(PC)
        JSR       ActualS(PC)
        JSR       PurgeHeap(PC)
PMExitA0:
        MOVE.L    A0,D0                         ; A0 = the block, or 0
        BNE.S     PurgeMem.PMNNil24
        MOVEQ     #memFullErr,D0
        BRA.S     PMExit
PurgeMem.PMNNil24:
        MOVEQ     #0,D0
PMExitOk:
        ADDQ.L    #blkData24,A0
PMExit:
        JMP       MMEpilogue(PC)

;---------------------------------------------------------------------------------------------------
; PurgeSpace                                                                                $00E0B8
;
; Tells how much space a purge of all purgeable blocks gives. It does not purge.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the sum of all free blocks and of all purgeable blocks that are not locked, or
;              memAZErr if the zone is not correct
;        A0.L  the largest space in one piece, after the purge and a compaction
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1649-1651
;---------------------------------------------------------------------------------------------------
PurgeSpace:
        JSR       MMPrologue(PC)
        JSR       TotePurgeables(PC)
        BRA.S     PMExit

;---------------------------------------------------------------------------------------------------
; FreeMem                                                                                   $00E0C2
;
; Gives the number of free bytes in a heap. They are usually in many blocks.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the number of free bytes, or memAZErr if the zone is not correct
; Uses:  D0, D2, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1673-1676
;---------------------------------------------------------------------------------------------------
FreeMem:
        JSR       MMPrologue(PC)
        MOVE.L    zcbFree(A6),D0
        BRA.S     PMExit

;---------------------------------------------------------------------------------------------------
; ResrvMem                                                                                  $00E0CC
;
; Makes free space as low in the heap as possible, for a block that the caller allocates next and
; then locks. A locked block near the start of the heap does not divide the free space.
;
; In:    D0.L  the size that the caller wants
;        D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  0, memFullErr, or memAZErr if the zone is not correct
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1765-1777
;---------------------------------------------------------------------------------------------------
ResrvMem:
        JSR       MMPrologue(PC)
        ; If there is no free master pointer, the next NewHandle first allocates a block of them.
        ; Then the space must have room for that block also. If mAllocCnt is 0, HMakeMoreMasters
        ; makes 32 master pointers, but this routine adds only the header.
ResrvMem.v24ResrvMem:
        TST.L     hFstFree(A6)
        BNE.S     ResrvMem.makeSpace
        MOVE.W    mAllocCnt(A6),D2
        EXT.L     D2
        ASL.L     #2,D2                         ; 4 bytes for each pointer
        ADDQ.L    #blkData24,D2
        ADD.L     D2,D0
ResrvMem.makeSpace:
        JSR       MakePtrSpc(PC)                ; A2 = the block, or 0
        MOVEA.L   A2,A0
        BRA.S     PMExitA0

;---------------------------------------------------------------------------------------------------
; MaxMem                                                                                    $00E0EA
;
; Purges all blocks of a heap that are purgeable and not locked. It gives the size of the largest
; free block that a compaction can make. It moves no block if the flag fNSelCompct of the zone is 0,
; the default. It also tells how much larger the application heap can become.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the size of the largest free block after a compaction, without the header, or
;              memAZErr if the zone is not correct
;        A0.L  the number of bytes that the application heap can grow, or 0 for a different zone
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1812-1844
;---------------------------------------------------------------------------------------------------
MaxMem:
        JSR       MMPrologue(PC)
        MOVE.L    #maxSize,D0                   ; no block is so large, thus all purgeable blocks go
        MOVEQ     #0,D2                         ; do not make the heap larger
        JSR       BkCompactS(PC)                ; D1 = the largest size
        MOVE.L    D1,D0
        BEQ.S     MaxMem.size                   ; no free block
        SUBQ.L    #blkData24,D0
MaxMem.size:
        SUBA.L    A0,A0                         ; the result for all zones but one
        ; The test is on TheZone and not on the zone in A6. Thus a call for the system heap also
        ; gets the growth of the application heap, if that is the current zone.
        MOVEA.L   ApplZone,A1
        CMPA.L    TheZone,A1
        BNE.S     MaxMem.MMExit24               ; a different zone
        MOVE.L    ApplLimit,D2                  ; D1 = this limit, or a lower one if the stack is near
        JSR       MaxLimit(PC)
        SUB.L     HeapEnd,D1                    ; less the end of the heap now
        MOVEA.L   D1,A0
MaxMem.MMExit24:
        JMP       MMEpilogue(PC)

;---------------------------------------------------------------------------------------------------
; SetGrowZone                                                                               $00E11E
;
; Sets the GrowZone procedure of the current zone. The Memory Manager calls it when the zone has no
; space.
;
; In:    A0.L  the procedure, or NIL
; Out:   D0.L  0, always
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1895-1898
;---------------------------------------------------------------------------------------------------
SetGrowZone:
        MOVEA.L   TheZone,A1
        MOVE.L    A0,gzProc(A1)
        BRA.S     SALOk

;---------------------------------------------------------------------------------------------------
; SetApplLimit                                                                              $00E128
;
; Sets the address above which the application heap cannot grow. The space between this limit and
; the top of the memory is for the stack. If the new limit is too near to the stack, the routine
; uses the stack less DefltStack. The SE does not do this.
;
; In:    A0.L  the new limit
;        SP    for the highest limit that is possible
; Out:   D0.L  0, or memFullErr if the heap is already larger than that
;        ApplLimit, HiHeapMark  the new limit, also after an error
; Uses:  D0, D1, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1921-1947
;---------------------------------------------------------------------------------------------------
SetApplLimit:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        MOVE.L    SP,D1                         ; D1 = the highest limit
        AND.L     Lo3Bytes,D1
        SUB.L     DefltStack,D1
        CMP.L     D0,D1
        BGT.S     SetApplLimit.setLimit         ; the new limit is sufficiently far below the stack
        MOVEA.L   D1,A0                         ; too high: use the highest one
SetApplLimit.setLimit:
        MOVE.L    A0,ApplLimit
        MOVE.L    A0,HiHeapMark
        MOVEA.L   ApplZone,A1
        MOVEA.L   bkLim(A1),A1
        MOVEQ     #memFullErr,D0
        CMPA.L    A0,A1
        BHI.S     SetApplLimit.SALNotOk         ; the heap ends above the limit. The variables keep the new value.
SALOk:
        MOVEQ     #0,D0
SetApplLimit.SALNotOk:
        MOVE.W    D0,MemErr                     ; the exit, with or without an error
        RTS

;---------------------------------------------------------------------------------------------------
; StackSpace                                                                                $00E15C
;
; Gives the number of bytes between the stack and HiHeapMark. This is the limit of the application
; heap, or the end of a zone above the limit. The SE uses the end of the heap.
;
; In:    none
; Out:   D0.L  the number of bytes
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgr.a:1992-1998
;---------------------------------------------------------------------------------------------------
StackSpace:
        ; A comment in Apple's source gives the value: the trap removes 36 bytes of the stack before
        ; its return, and the last block of the heap has 12 bytes. 36 - 12 = 24.
        ; The dispatcher of this ROM removes only 32 bytes. Thus the result is 4 bytes too
        ; large, or 2 if bit 1 of SP is 1.
        MOVEQ     #36-minFree24,D0
        ADD.L     SP,D0
        ANDI.W    #$FFFC,D0
        SUB.L     HiHeapMark,D0
        CLR.W     MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; MaxApplZone                                                                               $00E16E
;
; Makes the application heap as large as ApplLimit permits. The new space becomes one free block.
;
; In:    ApplLimit  the limit
; Out:   D0.L  0, always
;        HeapEnd  the new end of the heap
;        HiHeapMark  not below the new end
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2024-2057
;---------------------------------------------------------------------------------------------------
MaxApplZone:
        MOVE.L    ApplLimit,D0
        ANDI.W    #$FFFC,D0
        MOVE.L    D0,D1
        LEA       HeapEnd,A1
        ; An error in the ROM: if HeapEnd is above ApplLimit, the difference is negative.
        ; SetApplLimit can cause this. The next compare is unsigned and lets it through, and then
        ; the heap is damaged. Apple's source of 1994 has a BCS after the subtraction.
        SUB.L     (A1),D0                       ; D0 = the new bytes
        MOVEQ     #minFree24,D2
        CMP.L     D2,D0
        BCS.S     MaxApplZone.MAZFini           ; too few for a block
        MOVEA.L   (A1),A0                       ; the last block is now the start of the free block
        MOVE.L    D0,(A0)
        MOVE.L    D1,(A1)                       ; HeapEnd
        MOVEA.L   D1,A0
        CMPA.L    HiHeapMark,A0
        BLS.S     MaxApplZone.noNewHigh         ; the mark is not below the new end
        MOVE.L    A0,HiHeapMark
MaxApplZone.noNewHigh:
        MOVEA.L   ApplZone,A1
        MOVE.L    A0,bkLim(A1)
        MOVE.L    D2,(A0)                       ; the new last block
        ADD.L     D0,zcbFree(A1)
MaxApplZone.MAZFini:
        BRA.S     SALOk

;---------------------------------------------------------------------------------------------------
; NEWPTR                                                                                    $00E1A4
;
; Allocates a nonrelocatable block, as low in the heap as possible. MakePtrSpc first moves other
; blocks away.
;
; In:    D0.L  the size
;        D1.W  the trap word. Bit 9 = 1: clear the block. Bit 10 = 1: use the system heap.
; Out:   D0.L  0, memFullErr, or memAZErr if the zone is not correct. Then A0 does not change.
;        A0.L  the block, or NIL
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2140-2153. The code before it is for a system heap that grows.
;---------------------------------------------------------------------------------------------------
NEWPTR:
        JSR       MMPrologue(PC)
        SUBA.L    A1,A1                         ; no handle: a nonrelocatable block
        JSR       MakePtrSpc(PC)
        JSR       AllocBk(PC)
        BEQ.S     NEWPTR.NPNoMem24              ; A0 = 0: no space
        BSR.S     CheckClear
NPOk:
        MOVEQ     #0,D0
NPExit:
        JMP       MMEpilogue(PC)
NEWPTR.NPNoMem24:
        MOVEQ     #memFullErr,D0
        BRA.S     NPExit

;---------------------------------------------------------------------------------------------------
; DisposePtr                                                                                $00E1C0
;
; Makes a nonrelocatable block free. DsposeHandle uses the end of this code for its block.
;
; There is no test for NIL. For NIL, WhichZone reads a header 8 bytes below address 0. In 24-bit
; mode this is $FFFFF8, in the range of the chips. What the read gives there is not known. A patch
; of 1990 returns without an error (MemoryMgrPatches.a:170-177).
;
; In:    A0.L  the block
; Out:   D0.L  0, memROZWarn, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2209-2228
;---------------------------------------------------------------------------------------------------
DisposePtr:
        JSR       MMPPrologue(PC)
DisposeTail:
        BTST      #ROZ,flags(A6)                ; is the zone read-only?
        BNE.S     DisposePtr.DisposeSkip        ; do nothing, and give a warning
        JSR       FreeBk(PC)
        BRA.S     NPOk
DisposePtr.DisposeSkip:
        MOVEQ     #memROZWarn,D0
        BRA.S     NPExit

;---------------------------------------------------------------------------------------------------
; GetPtrSize                                                                                $00E1D6
;
; Gives the size of a nonrelocatable block.
;
; In:    A0.L  the block
; Out:   D0.L  the size, or a negative error code from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2245-2247
;---------------------------------------------------------------------------------------------------
GetPtrSize:
        JSR       MMPPrologue(PC)
        JSR       GetSize(PC)
        BRA.S     NPExit

;---------------------------------------------------------------------------------------------------
; SetPtrSize                                                                                $00E1E0
;
; Changes the size of a nonrelocatable block, which stays at its address. It can become larger only
; if the space after it is free or can become free.
;
; In:    A0.L  the block
;        D0.L  the new size
; Out:   D0.L  0, memFullErr, memROZWarn, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2283-2285
;---------------------------------------------------------------------------------------------------
SetPtrSize:
        JSR       MMPPrologue(PC)
        JSR       SetSize(PC)                   ; A1 is 0: the block has no handle
        BRA.S     NPExit

;---------------------------------------------------------------------------------------------------
; PtrZone                                                                                   $00E1EA
;
; Gives the heap zone of a nonrelocatable block.
;
; In:    A0.L  the block
; Out:   A0.L  the zone
;        D0.L  0, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2311-2313
;---------------------------------------------------------------------------------------------------
PtrZone:
        JSR       MMPPrologue(PC)
        MOVEA.L   A6,A0                         ; MMPPrologue found the zone
        BRA.S     NPOk

;---------------------------------------------------------------------------------------------------
; CheckClear                                                                                $00E1F2
;
; Clears a new block if the trap word has the flag for this.
;
; In:    A0.L  the block
;        D0.L  the size
;        D1.W  the trap word. Bit 9 = 1: clear the block.
; Out:   none
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgr.a:2315-2327
;---------------------------------------------------------------------------------------------------
CheckClear:
        BTST      #clearBit,D1
        BEQ.S     CheckClear.done
        MOVE.L    A0,-(SP)
        ; A fault: there is no test for a negative size. AllocBk gives a block of 12 bytes for -2 to
        ; -11, and the loop then clears about $7FFFFFFF words.
        ADDQ.L    #1,D0                         ; the number of words, rounded up
        LSR.L     #1,D0
CheckClear.clear:
        CLR.W     (A0)+                         ; a size of 0 also clears one word. Each block has at least 4 bytes.
        SUBQ.L    #1,D0
        BGT.S     CheckClear.clear
        MOVEA.L   (SP)+,A0
CheckClear.done:
        RTS

;---------------------------------------------------------------------------------------------------
; NewEmptyHandle                                                                            $00E208
;
; Allocates only a master pointer, which is NIL. ReallocHandle can give it a block later.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   A0.L  the handle, or NIL
;        D0.L  0, memFullErr, or memAZErr if the zone is not correct. Then A0 does not change.
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2347-2360
;---------------------------------------------------------------------------------------------------
NewEmptyHandle:
        JSR       MMPrologue(PC)
        JSR       NextMaster(PC)
        BEQ.S     NHNoMaster                    ; no space for master pointers
        MOVEA.L   A1,A0
        CLR.L     (A0)
        MOVEQ     #0,D0
        JMP       MMEpilogue(PC)

;---------------------------------------------------------------------------------------------------
; NwHandle                                                                                  $00E21C
;
; The trap NewHandle. It allocates a relocatable block and a master pointer for it.
;
; In:    D0.L  the size
;        D1.W  the trap word. Bit 9 = 1: clear the block. Bit 10 = 1: use the system heap.
; Out:   A0.L  the handle, or NIL
;        D0.L  0, memFullErr, or memAZErr if the zone is not correct. Then A0 does not change.
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2387-2425
;---------------------------------------------------------------------------------------------------
NwHandle:
        JSR       MMPrologue(PC)
        JSR       NextMaster(PC)                ; A1 = a free master pointer
        BNE.S     NwHandle.NHMaster
NHNoMaster:
        MOVEQ     #memFullErr,D0
        BRA.S     HNilResult
NwHandle.NHMaster:
        JSR       AllocBk(PC)                   ; this also sets the master pointer
        BEQ.S     NwHandle.NHNoMem
HCheckHandle:
        BSR.S     CheckClear
        MOVEA.L   A1,A0                         ; the result is the handle
NHOk:
        MOVEQ     #0,D0
NHExit:
        JMP       MMEpilogue(PC)
NwHandle.NHNoMem:
        MOVEQ     #memFullErr,D0
        BRA.S     HReleaseMP                    ; give the master pointer back

;---------------------------------------------------------------------------------------------------
; DsposeHandle                                                                              $00E23E
;
; The trap DisposeHandle. It makes a relocatable block and its master pointer free. A handle with no
; block, and the handle NIL, are not errors.
;
; In:    A0.L  the handle
; Out:   D0.L  0, memROZWarn, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2442-2467
;---------------------------------------------------------------------------------------------------
DsposeHandle:
        JSR       MMHPrologue(PC)
        BNE.S     DisposeTail                   ; there is a block: this also makes the master pointer free
        MOVE.L    A1,D0
        BEQ.S     HNilResult                    ; the handle is NIL
        BTST      #ROZ,flags(A6)
        BNE.S     DsposeHandle.HROZResult
        MOVEQ     #0,D0
HReleaseMP:
        JSR       ReleaseMP(PC)                 ; into the list of free master pointers
HNilResult:
        SUBA.L    A0,A0
        BRA.S     NHExit
DsposeHandle.HROZResult:
        CLR.L     (A1)                          ; only set the master pointer to NIL
        BRA.S     NHOk

;---------------------------------------------------------------------------------------------------
; GetHandleSize                                                                             $00E25E
;
; Gives the size of a relocatable block.
;
; In:    A0.L  the handle
; Out:   D0.L  the size, nilHandleErr if there is no block, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2481-2485
;---------------------------------------------------------------------------------------------------
GetHandleSize:
        JSR       MMHPrologue(PC)
        BEQ.S     SHSNil
        JSR       GetSize(PC)
        BRA.S     SHSExit

;---------------------------------------------------------------------------------------------------
; SetHandleSize                                                                             $00E26A
;
; Changes the size of a relocatable block. If the space after it is not sufficient, the block
; can move. A locked block cannot move.
;
; In:    A0.L  the handle
;        D0.L  the new size
; Out:   D0.L  0, nilHandleErr, memFullErr, memROZWarn, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2522-2538
;---------------------------------------------------------------------------------------------------
SetHandleSize:
        JSR       MMHPrologue(PC)
        BNE.S     SetHandleSize.SHSOk
SHSNil:
        MOVEQ     #nilHandleErr,D0
        BRA.S     SHSExit
SetHandleSize.SHSOk:
        JSR       SetSize(PC)
SHSExit:
        MOVEA.L   A1,A0                         ; the handle goes back to the caller
        BRA.S     NHExit

;---------------------------------------------------------------------------------------------------
; HandleZone                                                                                $00E27C
;
; Gives the heap zone of a handle. If the handle has no block, there is no header that tells the
; zone. The result is then the heap that contains the handle, but only if TheZone is the application
; heap or the system heap. For a different zone, or the handle NIL, the result is TheZone.
;
; In:    A0.L  the handle
; Out:   A0.L  the zone
;        D0.L  0, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2560-2562
;---------------------------------------------------------------------------------------------------
HandleZone:
        JSR       MMHPrologue(PC)
        MOVEA.L   A6,A0                         ; MMHPrologue found the zone
        BRA.S     NHOk

;---------------------------------------------------------------------------------------------------
; RECOVERHANDLE                                                                             $00E284
;
; Finds the handle of a relocatable block from its address. The header of the block has the position
; of the master pointer in the zone.
;
; The read of the block header has its own bus error routine. If the address in A0 has no memory,
; the position of the master pointer becomes ROMBase, and the result has no use. Without this
; routine, the trap stops with a system error.
;
; There is a fault. The next read is at ROMBase plus the address of the zone, and has no such
; routine. With 24-bit addresses, a zone at $100000 or higher gives an address in the slot space. If
; that slot has no card, the trap stops with a system error.
;
; The routine does a test: the master pointer must point to the block. If not, the error goes only
; to MemErr. A0 then has an incorrect address, and D0 does not change. memAZErr also goes to D0.
;
; In:    A0.L  the block
;        D1.W  the trap word. Bit 10 = 0 and TheZone is a different zone: TheZone. If not, the
;              routine uses the application heap or the system heap, by the address of the block.
; Out:   A0.L  the handle
;        MemErr  0, memBCErr if the master pointer is a different one, or memAZErr from ZoneCheck
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2586-2633. Apple's routine also looks in a second heap.
;---------------------------------------------------------------------------------------------------
RECOVERHANDLE:
        JSR       MMRHPrologue(PC)
        MOVEA.L   $0008,A2                      ; the bus error vector. A2 keeps the old one
        LEA       RHBusErrHandler(PC),A3
        MOVE.L    A3,$0008
        MOVEA.L   handle-blkData(A0),A1         ; the position of the master pointer
        MOVE.L    A2,$0008                      ; the old vector again
        ADDA.L    A6,A1
        MOVE.L    (A1),D2
        AND.L     Lo3Bytes,D2
        MOVE.L    A0,D1
        AND.L     Lo3Bytes,D1
        SUB.L     D1,D2                         ; 0 if it points to this block
        BEQ.S     RECOVERHANDLE.RecoverExit
        MOVEQ     #memBCErr,D2
RECOVERHANDLE.RecoverExit:
        MOVE.W    D2,MemErr
        MOVEA.L   A1,A0
        JMP       MMNoErrEpilogue(PC)           ; D0 is not a result code here

;---------------------------------------------------------------------------------------------------
; RHBusErrHandler                                                                           $00E2BA
;
; The bus error routine for the read in RECOVERHANDLE. It makes the processor use ROMBase as the
; result of the failed read, and continue with the next step. See HEAPGUTS for the method.
;
; In:    (SP)  the long bus error frame of the 68020 (format $B)
; Out:   the read gives ROMBase
; Uses:  none
; Name:  Apple, MemoryMgr.a:2649
;---------------------------------------------------------------------------------------------------
RHBusErrHandler:
        ANDI.W    #$FEFF,busErrSSW(SP)          ; bit 8 = 0: do not do the read again
        MOVE.L    ROMBase,dataInBuf(SP)         ; the result of the read
        RTE

;---------------------------------------------------------------------------------------------------
; EmptyHandle                                                                               $00E2C8
;
; Purges a relocatable block: the block becomes free, and the master pointer stays, but is NIL. The
; purge flag is not necessary. In a read-only zone, the block stays, and only the master pointer
; changes.
;
; In:    A0.L  the handle
; Out:   A0.L  the handle
;        D0.L  0, memPurErr if the block is locked, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2680-2696
;---------------------------------------------------------------------------------------------------
EmptyHandle:
        JSR       MMHPrologue(PC)
        BNE.S     EmptyHandle.EHNotNIL          ; there is a block
        MOVEQ     #0,D0
        BRA.S     EmptyHandle.EHExit            ; it is empty already: no error
EmptyHandle.EHNotNIL:
        JSR       EH(PC)
EmptyHandle.EHExit:
        BRA.S     SHSExit

;---------------------------------------------------------------------------------------------------
; ReallocHandle                                                                             $00E2D8
;
; Gives a handle a new block of a given size. If the handle has a block, the routine purges it
; first, and the contents go away. There is no test for NIL: the routine then uses the long at
; address 0 as the master pointer.
;
; In:    A0.L  the handle
;        D0.L  the size
; Out:   A0.L  the handle
;        D0.L  0, memPurErr if the block is locked, memFullErr, memROZErr, memROZWarn, or an error
;              from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2727-2757
;---------------------------------------------------------------------------------------------------
ReallocHandle:
        JSR       MMHPrologue(PC)
        ; A fault: there is no test for the handle NIL. The routine then takes the long at address
        ; 0 as the master pointer. If it is not 0, EH purges a block at address -8.
        TST.L     (A1)
        BEQ.S     ReallocHandle.RAHCont         ; no block: only allocate
        BTST      #ROZ,flags(A6)
        BNE.S     ReallocHandle.RAHSkip
        JSR       EH(PC)
        BNE.S     SHSExit                       ; the block is locked
        MOVE.L    D2,D0                         ; the size, from MMHPrologue
ReallocHandle.RAHCont:
        MOVE.L    A1,GZRootHnd                  ; a GrowZone procedure must not touch this handle
        CLR.L     GZRootPtr
        JSR       AllocBk(PC)
        JSR       ClearGZStuff(PC)
        MOVE.L    A0,D2
        BNE.W     HCheckHandle                  ; clear the block if necessary, then return the handle
        MOVEQ     #memFullErr,D0
        BRA.W     SHSExit
        ; A read-only zone: the block stays. It is an error only if the caller wants a larger block.
        ; But the two codes have the same value.
ReallocHandle.RAHSkip:
        JSR       GetSize(PC)
        CMP.L     D0,D2
        BHI.S     ReallocHandle.RAHError        ; larger than the block
        MOVEQ     #memROZWarn,D0
        BRA.W     SHSExit
ReallocHandle.RAHError:
        MOVEQ     #memROZErr,D0
        BRA.W     SHSExit

;---------------------------------------------------------------------------------------------------
; HLOCK                                                                                     $00E320
;
; Locks a block: it cannot move and cannot be purged. The flag is in the high byte of the master
; pointer, which a 24-bit machine does not use as part of the address.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2811-2813
;---------------------------------------------------------------------------------------------------
HLOCK:
        BSR.S     HFlagsStart
        BEQ.S     HFail                         ; no block
        BSET      #lock,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; HUnlock                                                                                   $00E32A
;
; Unlocks a block, so that it can move again.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2836-2840
;---------------------------------------------------------------------------------------------------
HUnlock:
        BSR.S     HFlagsStart
        BEQ.S     HFail
        BCLR      #lock,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; HPurge                                                                                    $00E334
;
; Makes a block purgeable: the Memory Manager can remove it when it must have space.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2867-2871
;---------------------------------------------------------------------------------------------------
HPurge:
        BSR.S     HFlagsStart
        BEQ.S     HFail
        BSET      #purge,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; HNoPurge                                                                                  $00E33E
;
; Makes a block not purgeable.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2897-2915
;---------------------------------------------------------------------------------------------------
HNoPurge:
        BSR.S     HFlagsStart
        BEQ.S     HFail
        BCLR      #purge,(A1)
HGood:
        MOVEQ     #0,D0
        BRA.S     HNoPurge.HExit
HFail:
        MOVEQ     #nilHandleErr,D0
HNoPurge.HExit:
        MOVE.W    D0,MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; HRSRC                                                                                     $00E352
;
; Sets the resource flag of a block, which tells that the block is a resource.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2934-2938
;---------------------------------------------------------------------------------------------------
HRSRC:
        BSR.S     HFlagsStart
        BEQ.S     HFail
        BSET      #resource,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; HNoRSRC                                                                                   $00E35C
;
; Clears the resource flag of a block.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2964-2968
;---------------------------------------------------------------------------------------------------
HNoRSRC:
        BSR.S     HFlagsStart
        BEQ.S     HFail
        BCLR      #resource,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; HFlagsStart                                                                               $00E366
;
; The start of the routines that read or change the flags of a handle. They do not use a prologue:
; they do not look for the zone, and they do not test the handle.
;
; If the handle is NIL, the routine removes its own return address. Thus it returns directly from
; the trap, with D0 = 0 and the old value in MemErr. There is no error code for this case.
;
; Name:  ours
; In:    A0.L  the handle
; Out:   A1.L  the handle without its high byte: the flags are at (A1)
;        CCR   Z = 1: the handle has no block
; Uses:  D0, A1
;---------------------------------------------------------------------------------------------------
HFlagsStart:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        BNE.S     HFlagsStart.notNil
        ADDQ.L    #4,SP                         ; return to the caller of the caller
        RTS
HFlagsStart.notNil:
        MOVEA.L   D0,A1
        MOVE.L    (A1),D0                       ; only for the Z flag
        RTS

;---------------------------------------------------------------------------------------------------
; HGetFlags                                                                                 $00E378
;
; Gives the flag byte of a master pointer: bit 7 = locked, bit 6 = purgeable, bit 5 = resource.
;
; In:    A0.L  the handle
; Out:   D0.L  the flags in the low byte, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2994-3013
;---------------------------------------------------------------------------------------------------
HGetFlags:
        BSR.S     HFlagsStart
        BEQ.S     HFail
        MOVEQ     #0,D0
        MOVE.B    (A1),D0
        CLR.W     MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; HSetFlags                                                                                 $00E386
;
; Sets all flags of a master pointer at the same time.
;
; In:    A0.L  the handle
;        D0.B  the flags: bit 7 = locked, bit 6 = purgeable, bit 5 = resource
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, D1, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:3032-3036
;---------------------------------------------------------------------------------------------------
HSetFlags:
        MOVE.B    D0,D1                         ; HFlagsStart changes D0
        BSR.S     HFlagsStart
        BEQ.S     HFail
        MOVE.B    D1,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; MoreMasters                                                                               $00E390
;
; Allocates one more block of master pointers in the current zone. A program calls it at its start,
; so that these blocks, which cannot move, are all low in the heap.
;
; In:    none
; Out:   D0.L  0, or memFullErr
; Uses:  D0, A1, A2
; Apple: OS/MemoryMgr/MemoryMgr.a:3061-3068
;---------------------------------------------------------------------------------------------------
MoreMasters:
        MOVE.L    A6,-(SP)
        MOVEA.L   TheZone,A6
        MOVEQ     #0,D0
        JSR       HMakeMoreMasters(PC)
        BNE.S     MoreMasters.exit              ; there is a new block
        MOVEQ     #memFullErr,D0
MoreMasters.exit:
        MOVEA.L   (SP)+,A6
        MOVE.W    D0,MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; STRIPADDRESS                                                                              $00E3A8
;
; Removes the high byte of an address, which can contain flags. This makes an address that is
; correct for a 24-bit machine.
;
; In:    D0.L  the address
; Out:   D0.L  the address, with the high byte 0
; Uses:  D0
;---------------------------------------------------------------------------------------------------
STRIPADDRESS:
        AND.L     Lo3Bytes,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MoveHHi                                                                                   $00E3AE
;
; Moves a relocatable block up as far as possible. Then the caller can lock it, and the block does
; not divide the free space of the heap. The limit is the next nonrelocatable or locked block, or
; the end of the heap. The blocks between 2 such limits are an area.
;
; If the area has a sufficient free block at its top, one copy is sufficient. If not, the routine
; moves the block in pieces. It copies the last piece to a buffer on the stack and compacts the
; heap. Then it puts the piece at the top of the area. The heap does not become larger, and the
; routine does not purge blocks.
;
; In:    A0.L  the handle
; Out:   D0.L  0, nilHandleErr, memLockedErr, -1 for less than 1K of stack, or an error from the
;              test of the address, also -1
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:3193-3428. That source of 1994 does nothing for a block in the
;        system zone. There, the low 4 bits of the buffer size are always 0.
;---------------------------------------------------------------------------------------------------
MoveHHi:
        JSR       MMHPrologue(PC)
        BNE.S     MoveHHi.goBubble              ; there is a block
        MOVEQ     #nilHandleErr,D0
MoveHHi.exit1:
        JMP       MMEpilogue(PC)
        ; A4 = the handle, A3 = the end of the zone, D7 = the number of data bytes to move.
MoveHHi.goBubble:
        MOVEA.L   A1,A4                         ; the handle is not NIL
        TST.B     (A4)
        BPL.S     MoveHHi.goAhead               ; the block is not locked
        MOVEQ     #memLockedErr,D0
        BRA.S     MoveHHi.exit1
MoveHHi.goAhead:
        MOVEA.L   bkLim(A6),A3
        SUBQ.L    #blkData24,A0
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        MOVE.L    D1,D7
        SUBQ.L    #blkData24,D7
        ; If the next block cannot move, this block is at the top. Then the result is 0.
        MOVEQ     #0,D0
        ADDA.L    D1,A0
        CMPA.L    A3,A0                         ; A0 = the next block
        BCC.W     MoveHHi.MHHExit               ; it is the last block of the zone
        TST.B     (A0)
        BEQ.S     MoveHHi.makeBuffer            ; a free block: there is work to do
        BPL.W     MoveHHi.MHHExit               ; a nonrelocatable block
        MOVEA.L   handle(A0),A0                 ; its master pointer
        ADDA.L    A6,A0
        TST.B     (A0)
        BMI.W     MoveHHi.MHHExit               ; it is locked
        ; Get the size of the buffer from the free space on the stack. The largest necessary space
        ; is the size of the block + 1K. The buffer gets this less 896 bytes, which stay for the
        ; calls below. Thus it has at least 128 bytes. A fault: the size can be 2
        ; more than a multiple of 4. Free blocks with an incorrect size can stay (see MaxBlock).
MoveHHi.makeBuffer:
        MOVE.L    SP,D1
        AND.L     Lo3Bytes,D1
        SUB.L     HiHeapMark,D1                 ; D1 = the free stack above the heap zones
        MOVE.L    #mhhStack,D2
        MOVE.L    D2,D0
        ADD.L     D7,D0
        CMP.L     D0,D1
        BLT.S     MoveHHi.haveSize              ; use all that is free
        MOVE.L    D0,D1
MoveHHi.haveSize:
        MOVEQ     #-1,D0                        ; no name for this error in Apple's files
        CMP.L     D2,D1
        BLT.W     MoveHHi.MHHExit               ; not sufficient stack
        SUBI.L    #$80,D2                       ; 1024 - 128 = 896
        SUB.L     D2,D1
        SUBA.L    D1,SP
        SUBA.W    #mhhBuffer,SP
        ; Keep the data of the block. TheZone becomes its zone, because the traps below work on
        ; TheZone.
        MOVEA.L   SP,A5
        MOVE.L    D1,mhhBufSize(A5)
        MOVE.L    TheZone,mhhZone(A5)
        MOVE.L    A6,TheZone
        MOVEA.L   (A4),A0
        SUBQ.W    #blkData24,A0
        MOVE.L    (A0),(A5)                     ; mhhOldTag: the tag byte and the size
        MOVE.L    (A4),D0
        AND.L     Lo3Bytes,D0
        MOVE.L    D0,mhhStart(A5)
        MOVE.B    (A4),mhhFlags(A5)
        ; Is there a free block at the top of the area with space for all data? Its header becomes
        ; the header of this block.
        BSR.W     FindRgnTop
        TST.B     (A2)
        BNE.S     MoveHHi.goCont                ; the top block is not free
        MOVE.L    (A2),D1
        MOVE.L    D1,D0
        SUBQ.L    #blkData24,D0
        CMP.L     D0,D7
        BHI.S     MoveHHi.goCont                ; too small
        SUB.L     D7,D0
        BEQ.S     MoveHHi.fits                  ; the same size
        MOVEQ     #minFree24,D2
        CMP.L     D2,D0
        BCS.S     MoveHHi.goCont                ; the remaining bytes are too small for a free block
MoveHHi.fits:
        MOVEA.L   (A4),A0
        MOVEA.L   A2,A1
        ADDA.L    D1,A1                         ; A1 = the end of the free block
        ; Copy all remaining data in one step. Then make the initial block free. EmptyHandle also
        ; calls the purge procedure of the zone, although the data is safe.
MoveHHi.moveRest:
        MOVE.L    D7,D0
        SUBA.L    D0,A1
        SUB.L     D0,zcbFree(A6)
        _BlockMove
        MOVEA.L   A4,A0
        _EmptyHandle
        BRA.S     MoveHHi.MNSFinish
        ; The slow method. D6 = the number of bytes at the top.
MoveHHi.goCont:
        MOVEQ     #0,D6
        BSR.W     FillStkBuf                    ; the last piece goes to the stack buffer
        BSR.W     DoCompact                     ; the free space goes up to the top of the area
        BSR.W     FindRgnTop
        ; Copy the buffer to the end of the free block at the top, below the pieces that are there.
MoveHHi.MoveNxtSeg:
        MOVE.L    (A2),D1
        MOVE.L    mhhBufCnt(A5),D0
        LEA       mhhBuffer(A5),A0
        MOVEA.L   A2,A1
        ADDA.L    D1,A1
        SUBA.L    D0,A1
        ADD.L     D0,D6
        SUB.L     D0,zcbFree(A6)
        _BlockMove
        TST.L     D7
        BEQ.S     MoveHHi.MNSFinish             ; that was the last piece
        ; If the free space below this piece is sufficient for all other bytes, copy them in one
        ; step.
        MOVE.L    A1,D0
        SUB.L     A2,D0
        BEQ.S     MoveHHi.MNSExact              ; no free space: only protect the pieces
        MOVE.L    D0,D1
        SUBQ.L    #blkData24,D1
        SUB.L     D7,D1
        BCS.S     MoveHHi.MNSAdj                ; not sufficient: the next piece
        BEQ.S     MoveHHi.MNSEscape             ; the same size
        ; An error in the ROM: the condition of this branch is incorrect. If the remaining space is
        ; more than 12 bytes, the routine uses the slow method again. If it is less than 12 bytes,
        ; the routine uses the fast method. Then the remaining free block is too small. If it has 2
        ; bytes, the header of the moved block destroys its size. If it has 4 or 6
        ; bytes, a header that SafeReloc writes there destroys the header of the next block.
        ; In Apple's source of 1994 the
        ; branch is BCC, with a change note of 1987-06-02. System 4.1 corrects only the first piece,
        ; because it goes back to this loop. System 4.2, 4.3 and 6.0.8 have the full loop in RAM.
        MOVEQ     #minFree24,D2
        CMP.L     D1,D2
        BCS.S     MoveHHi.MNSAdj
MoveHHi.MNSEscape:
        MOVEA.L   (A4),A0
        BRA.S     MoveHHi.moveRest
        ; Protect the pieces at the top during the next compaction. They get the header of a
        ; nonrelocatable block, which does not move. The header replaces the first 8 data bytes, and
        ; D4 and D5 keep these.
MoveHHi.MNSAdj:
        MOVE.L    D0,(A2)                       ; the free block becomes smaller
MoveHHi.MNSExact:
        MOVEM.L   (A1),D4-D5
        MOVE.L    A6,handle(A1)                 ; for a nonrelocatable block this is the zone
        MOVE.L    D6,(A1)                       ; the size is the number of data bytes
        MOVE.B    #$40,(A1)                     ; nonrelocatable
        MOVE.L    A1,-(SP)
        BSR.S     FillStkBuf
        BSR.W     DoCompact
        BSR.S     FindRgnTop
        MOVEA.L   (SP)+,A1
        MOVEM.L   D4-D5,(A1)                    ; the data bytes again
        BRA.S     MoveHHi.MoveNxtSeg
        ; All data is at the top. Make the header below it and change the master pointer.
MoveHHi.MNSFinish:
        SUBQ.L    #blkData24,A1
        SUBQ.L    #blkData24,zcbFree(A6)
        MOVE.L    A1,D0
        SUB.L     A2,D0
        BEQ.S     MoveHHi.makeHeader            ; no free space below the block
        MOVE.L    D0,(A2)                       ; this is a free block
MoveHHi.makeHeader:
        MOVEA.L   A1,A2
        MOVE.L    (A5),(A2)+                    ; the initial tag byte and size
        MOVEA.L   A4,A0
        SUBA.L    A6,A0                         ; the position of the master pointer in the zone
        MOVE.L    A0,(A2)+
        MOVE.L    A2,(A4)
        MOVE.B    mhhFlags(A5),(A4)
        MOVE.L    mhhZone(A5),TheZone
        MOVEQ     #0,D0
        ADDA.L    mhhBufSize(A5),SP             ; remove the buffer
        ADDA.W    #mhhBuffer,SP
MoveHHi.MHHExit:
        JMP       MMEpilogue(PC)

;---------------------------------------------------------------------------------------------------
; FindRgnTop                                                                                $00E50E
;
; Finds the last block of the area in which MoveHHi works. An area is the space between 2 blocks
; that cannot move.
;
; The routine starts at the block of the handle. If the handle is empty, it starts at the first
; block of the zone. Then areas that end below the initial address of the block do not count.
;
; Name:  Apple, MemoryMgr.a:3680 (FindRgnTop)
; In:    A3.L  the last block of the zone
;        A4.L  the handle
;        A5.L  the stack frame of MoveHHi
;        A6.L  the zone
; Out:   A2.L  the last block before the end of the area
; Uses:  D0, D1, A0-A2
; Apple: OS/MemoryMgr/MemoryMgr.a:3680-3707
;---------------------------------------------------------------------------------------------------
FindRgnTop:
        MOVE.L    (A4),D0
        BEQ.S     FindRgnTop.fromStart          ; the block is empty
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        SUBQ.W    #blkData24,A0
        BRA.S     FindRgnTop.FRTLoop
FindRgnTop.fromStart:
        LEA       heapData(A6),A0
FindRgnTop.FRTLoop:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BEQ.S     FindRgnTop.movable            ; free
        BPL.S     FindRgnTop.areaEnd            ; nonrelocatable: an area ends
        MOVEA.L   handle(A0),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     FindRgnTop.areaEnd            ; locked: an area ends
FindRgnTop.movable:
        MOVEA.L   A0,A2                         ; the last block of the area at this time
        ADDA.L    D1,A0
        CMPA.L    A3,A0
        BCS.S     FindRgnTop.FRTLoop
        BRA.S     FindRgnTop.done               ; the end of the zone
FindRgnTop.areaEnd:
        CMPA.L    mhhStart(A5),A0
        BLS.S     FindRgnTop.movable            ; this area is below the block: continue
FindRgnTop.done:
        RTS

;---------------------------------------------------------------------------------------------------
; FillStkBuf                                                                                $00E548
;
; Copies the last bytes of the block to the stack buffer, for MoveHHi. Then it makes the block
; smaller by this number of bytes, and the space after it becomes a free block. If no bytes stay, it
; empties the handle.
;
; Name:  Apple, MemoryMgr.a:3761 (FillStkBuf)
; In:    D7.L  the number of data bytes in the block
;        A4.L  the handle
;        A5.L  the stack frame of MoveHHi
;        A6.L  the zone
; Out:   D7.L  the number of data bytes that stay in the block
;        mhhBufCnt(A5)  the number of bytes in the buffer
; Uses:  D0-D2, D7, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:3761-3798
;---------------------------------------------------------------------------------------------------
FillStkBuf:
        MOVE.L    mhhBufSize(A5),D0
        CMP.L     D7,D0
        BLT.S     FillStkBuf.haveCount          ; the buffer is smaller than the data
        MOVE.L    D7,D0
FillStkBuf.haveCount:
        LEA       mhhBuffer(A5),A1
        MOVEA.L   (A4),A0
        ADDA.L    D7,A0
        SUBA.L    D0,A0                         ; A0 = the last D0 bytes of the data
        SUB.L     D0,D7
        MOVE.L    D0,mhhBufCnt(A5)
        MOVE.L    D0,D1
        _BlockMove
        MOVEA.L   A4,A0
        MOVE.L    D7,D0
        BNE.S     FillStkBuf.shorten            ; some bytes stay
        _EmptyHandle                            ; the full block becomes free
        RTS
        ; Make the block smaller. The tag byte must stay, because the size is in the same long.
FillStkBuf.shorten:
        MOVEA.L   (A0),A0
        SUBQ.W    #blkData24,A0
        MOVE.B    (A0),D2
        ADDQ.L    #blkData24,D0
        MOVE.L    D0,(A0)
        MOVE.B    D2,(A0)                       ; the initial tag
        ADDA.L    D0,A0
        MOVE.L    D1,(A0)                       ; a free block after it
        ADD.L     D1,zcbFree(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; DoCompact                                                                                 $00E586
;
; Moves the relocatable blocks of the current zone down, for MoveHHi. The request is larger than
; each heap, thus CompactMem continues to the end.
;
; Name:  Apple, MemoryMgr.a:3845
; In:    TheZone  the zone
; Out:   none
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgr.a:3845-3848
;---------------------------------------------------------------------------------------------------
DoCompact:
        MOVE.L    #maxSize,D0
        _CompactMem
        RTS
