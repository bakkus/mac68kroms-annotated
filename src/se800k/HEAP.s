; HEAP.s
; Memory Manager: the traps (OS/MemoryMgr/MemoryMgr.a)
; $00A352-$00A9B8
;
; This introduction is about the 3 files from HEAP.s to BLOCK2.s.
;
; The Memory Manager gives blocks of RAM to programs and to the other parts of the ROM. They call it
; through traps. BlockMove, in BLOCK2.s, copies memory for all of them. The file system also
; calls BlockMove through the vector JBlockMove.
;
; HEAPS. A heap zone is a part of the RAM with a header of 52 bytes. After the header, the blocks
; follow each other without a space, up to a last block of 12 bytes without data. The system heap
; (SysZone) is the first zone, and the application heap (ApplZone) starts directly after it. In the
; first part of the start-up, the two are one zone (SetUpSysAppZone). A trap that makes a block uses
; TheZone, if the caller does not select the system heap. The application heap starts with 6K bytes
; and becomes larger up to ApplLimit. The stack is above that limit.
;
; BLOCKS. The header of a block has 8 bytes. A pointer to a block points to the data after them.
;
;     byte 0      bits 7-6: the type, 0 = free, 1 = nonrelocatable, 2 = relocatable
;                 bits 3-0: the size correction, bytes at the end that are not for the caller
;     bytes 1-3   the size of the block, with the header
;     bytes 4-7   nonrelocatable: the address of the zone
;                 relocatable: the offset of the master pointer from the start of the zone
;
; HANDLES. A master pointer holds the address of a relocatable block. A handle is the address of the
; master pointer. When a block moves, only its master pointer changes, and the handle stays correct.
; The high byte of a master pointer has the flags: bit 7 = locked, bit 6 = purgeable, bit 5 =
; resource. Thus an address has only 24 bits here, and the code removes the high byte with Lo3Bytes.
; The free master pointers of a zone are a list, which starts at hFstFree.
;
; HOW A TRAP WORKS. Most traps start with a prologue (MMPrologue, MMPPrologue, MMHPrologue). It
; saves the registers and finds the zone, which is in A6 for all internal routines. MMEpilogue
; writes MemErr and puts the registers back. The routines for the flags of a handle, such as HLock,
; do not do this.
;
; HOW A BLOCK GETS ITS SPACE. AllocBk makes all blocks. First it looks for a free block (BFindS). If
; there is none, BkCompactS tries 4 methods and stops when there is space:
;
;     1. move the relocatable blocks together (CompactHp)
;     2. make the application heap larger (GrowApplZone)
;     3. purge blocks (PurgeHeap)
;     4. call the GrowZone procedure of the program (StdGZ)
;
; A nonrelocatable block divides the free space. Thus MakePtrSpc first tries to clear a space for it
; near the start of the heap.
;
; WHERE TO START. Read InitZone, NwHandle, AllocBk, BkCompactS and CompactHp first. They show the
; zone, the block and the handle in use. Then read NewPtr with MakePtrSpc and MakeSpace, and then
; SetSize. MoveHHi, with the 3 routines after it, and BlockMove are separate parts.
;
; FAULTS. MoveHHi, MaxApplZone, IAZ, ResrvMem, DisposePtr, CheckClear, SetApplBase, InitApplZone,
; MaxMem, StackSpace, ReallocHandle and HFlagsStart have faults.

;---------------------------------------------------------------------------------------------------
; SetApplBase                                                                               $00A352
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
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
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
; IAZ                                                                                       $00A378
;
; Makes a new, empty application heap of 6K bytes directly after the system heap. The heap becomes
; larger later, when it has no space.
;
; There is a fault: the new limit comes from BufPtr and not from the stack pointer. LAUNCH puts the
; stack at BufPtr, and there the limit is good. But BootSetup has its stack in the middle of RAM.
; Thus the limit is above the stack while the INIT resources run. Then _MoveHHi gives the error -1,
; and _MaxApplZone puts the heap over the stack. A patch in System 4.2, 4.3 and 6.0.8 calculates the
; limit again from SP.
;
; Name:  Apple, OS/MemoryMgr/MemoryMgr.a:876
; In:    SysZone  the system heap
; Out:   D0.L  0, always
;        ApplZone, TheZone, HeapEnd, ApplLimit, HiHeapMark  the values for the new heap
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: OS/MemoryMgr/MemoryMgr.a:876-936. There, the limit is SP - DefltStack.
;---------------------------------------------------------------------------------------------------
IAZ:
        MOVE.L    A6,-(SP)
        _RsrcZoneInit                           ; the resource maps of the application go away with its heap
        CLR.L     ApplZone
        JSR       ToMaxLimit(PC)                ; D2 = BufPtr - DefltStack, D1 = the limit below the stack
        MOVE.L    D2,ApplLimit
        MOVE.L    D2,HiHeapMark                 ; so that the mark is not below the limit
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
; InitApplZone                                                                              $00A3CA
;
; Prepares the memory for a new application. It tells the system, clears some variables of the
; application before, flushes the volumes in the drives, and makes the application heap empty.
;
; LAUNCH also clears DragHook, DeskHook and other hooks and removes the VBL tasks of the application.
; This routine does not do that. If a different caller uses it, these can point into the heap from
; before. A patch of Apple does this work here (MemoryMgrPatches.a:120-148).
;
; In:    IAZNotify  a routine of the system to call first, or 0 or a negative number for none
; Out:   D0.L  0, always
; Uses:  D0-D2, A0, A1, and what IAZNotify and ResErrProc change
; Apple: OS/MemoryMgr/MemoryMgr.a:851-861, 949-980
;---------------------------------------------------------------------------------------------------
InitApplZone:
        MOVE.L    IAZNotify,D0
        BLE.S     InitApplZone.notified         ; none
        MOVEA.L   D0,A0
        JSR       (A0)
InitApplZone.notified:
        MOVE.W    #-1,WWExist                   ; also QDExist: no windows and no QuickDraw
        CLR.L     MenuList
        MOVE.L    MinusOne,LastSPExtra          ; a value that makes the font data in memory not correct
        ST        SEvtEnb                       ; system events are on
        ; Flush each volume that is in a drive. The parameter block is on the stack and all zero.
        MOVEQ     #ioVQElSize/2-1,D0
InitApplZone.clear:
        CLR.W     -(SP)
        DBF       D0,InitApplZone.clear
        MOVEA.L   SP,A0
        MOVE.L    $0358,D0                      ; VCBQHdr + qHead: the first volume
InitApplZone.nextVolume:
        BEQ.S     InitApplZone.flushed          ; end of the list
        MOVEA.L   D0,A1
        MOVE.W    vcbDrvNum(A1),ioVDrvNum(A0)
        BEQ.S     InitApplZone.skip             ; the volume is not in a drive
        _FlushVol
InitApplZone.skip:
        MOVE.L    qLink(A1),D0
        BRA.S     InitApplZone.nextVolume
InitApplZone.flushed:
        ADDA.W    #ioVQElSize,SP
        BSR.W     IAZ
        _InitAllPacks                           ; the packages were in the heap before
        MOVEQ     #0,D0
        MOVE.W    D0,MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; InitZone                                                                                  $00A41A
;
; Makes a heap zone in a given part of the memory and makes it the current zone. The zone has a
; header of 52 bytes, then one large free block, and at the end a last block of 12 bytes.
; Then the routine allocates the first block of master pointers.
;
; In:    A0.L  a record: startPtr.L, limitPtr.L, cMoreMasters.W (the number of master pointers in a
;        block), pGrowZone.L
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
; GetZone                                                                                   $00A4B4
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
; SetZone                                                                                   $00A4BA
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
; MaxBlock                                                                                  $00A4C0
;
; Tells how large a block can be after a compaction, but does not move a block. It continues in the
; code of CompactMem.
;
; The method: it asks for a block of 8 MB, which no heap can have. CompactHp first looks if a
;             compaction gives the block. Thus the answer is always no, and only the largest size is
;             the result.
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
; CompactMem                                                                                $00A4CE
;
; Moves the relocatable blocks of a heap down, until there is a free block of the given size. It
; does not purge blocks.
;
; In:    D0.L  the size that the caller wants
;        D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the size of the largest free block that it found, without the header,
;        or memAZErr if the zone is not correct
;        A0.L  the free block, after its header, or NIL if none is sufficiently large. The trap
;        dispatcher then gives the A0 of the caller back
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
; PurgeMem                                                                                  $00A4FE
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
; PurgeSpace                                                                                $00A51A
;
; Tells how much space a purge of all purgeable blocks gives. It does not purge.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the sum of all free blocks and of all purgeable blocks that are not locked,
;        or memAZErr if the zone is not correct
;        A0.L  the largest space in one piece, after the purge and a compaction
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1649-1651
;---------------------------------------------------------------------------------------------------
PurgeSpace:
        JSR       MMPrologue(PC)
        JSR       TotePurgeables(PC)
        BRA.S     PMExit

;---------------------------------------------------------------------------------------------------
; FreeMem                                                                                   $00A524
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
; ResrvMem                                                                                  $00A52E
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
; MaxMem                                                                                    $00A54C
;
; Purges all blocks of a heap that are purgeable and not locked. It gives the size of the largest
; free block that a compaction can make. It moves no block if the flag fNSelCompct of the zone is 0,
; the default. It also tells how much larger the application heap can become.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the size of the largest free block after a compaction, without the header,
;        or memAZErr if the zone is not correct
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
; SetGrowZone                                                                               $00A580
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
; SetApplLimit                                                                              $00A58A
;
; Sets the address above which the application heap cannot grow. The space between this limit and
; the top of the memory is for the stack.
;
; In:    A0.L  the new limit
; Out:   D0.L  0, or memFullErr if the heap is already larger than that
;        ApplLimit, HiHeapMark  the new limit, also after an error
; Uses:  D0, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1921-1947. Apple's routine also keeps the limit below the stack.
;---------------------------------------------------------------------------------------------------
SetApplLimit:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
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
; StackSpace                                                                                $00A5AE
;
; Gives the number of bytes between the stack and the end of the application heap.
;
; In:    none
; Out:   D0.L  the number of bytes
;        A0.L  ApplZone
; Uses:  D0, A0
; Apple: OS/MemoryMgr/MemoryMgr.a:1992-1998. Apple's routine uses HiHeapMark and not ApplZone.
;---------------------------------------------------------------------------------------------------
StackSpace:
        ; A comment in Apple's source gives the value: the trap removes 36 bytes of the stack before
        ; its return, and the last block of the heap has 12 bytes. 36 - 12 = 24.
        ; The dispatcher of this ROM removes only 32 bytes. Thus the result is 4 bytes too
        ; large, or 2 if bit 1 of SP is 1.
        MOVEQ     #36-minFree24,D0
        ADD.L     SP,D0
        ANDI.W    #$FFFC,D0
        MOVEA.L   ApplZone,A0
        SUB.L     bkLim(A0),D0
        CLR.W     MemErr
        RTS

;---------------------------------------------------------------------------------------------------
; MaxApplZone                                                                               $00A5C2
;
; Makes the application heap as large as ApplLimit permits. The new space becomes one free block.
;
; In:    ApplLimit  the limit
; Out:   D0.L  0, always
;        HeapEnd  the new end of the heap
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2024-2057. Apple's routine also sets HiHeapMark.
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
        MOVEA.L   ApplZone,A1
        MOVE.L    A0,bkLim(A1)
        MOVE.L    D2,(A0)                       ; the new last block
        ADD.L     D0,zcbFree(A1)
MaxApplZone.MAZFini:
        BRA.S     SALOk

;---------------------------------------------------------------------------------------------------
; NewPtr                                                                                    $00A5EE
;
; Allocates a nonrelocatable block, as low in the heap as possible. MakePtrSpc first moves other
; blocks away.
;
; In:    D0.L  the size
;        D1.W  the trap word. Bit 9 = 1: clear the block. Bit 10 = 1: use the system heap.
; Out:   D0.L  0, memFullErr, or memAZErr if the zone is not correct. Then A0 does not change
;        A0.L  the block, or NIL
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2140-2153. The code before it is for a system heap that grows.
;---------------------------------------------------------------------------------------------------
NewPtr:
        JSR       MMPrologue(PC)
        SUBA.L    A1,A1                         ; no handle: a nonrelocatable block
        JSR       MakePtrSpc(PC)
        JSR       AllocBk(PC)
        BEQ.S     NewPtr.NPNoMem24              ; A0 = 0: no space
        BSR.S     CheckClear
NPOk:
        MOVEQ     #0,D0
NPExit:
        JMP       MMEpilogue(PC)
NewPtr.NPNoMem24:
        MOVEQ     #memFullErr,D0
        BRA.S     NPExit

;---------------------------------------------------------------------------------------------------
; DisposePtr                                                                                $00A60A
;
; Makes a nonrelocatable block free. DsposeHandle uses the end of this code for its block.
;
; There is no test for NIL. For NIL, WhichZone reads a header 8 bytes below address 0, which is
; $FFFFF8. The SE has no device there. The read gives no bus error, but the data is not known
; (Guide to the Macintosh Family Hardware, second edition, page 126). If the header is 0, the
; result is memWZErr. A patch of 1990 returns without an error (MemoryMgrPatches.a:170-177).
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
; GetPtrSize                                                                                $00A620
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
; SetPtrSize                                                                                $00A62A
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
; PtrZone                                                                                   $00A634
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
; CheckClear                                                                                $00A63C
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
        ; -9, and the loop then clears about $7FFFFFFF words.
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
; NewEmptyHandle                                                                            $00A652
;
; Allocates only a master pointer, which is NIL. ReallocHandle can give it a block later.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   A0.L  the handle, or NIL
;        D0.L  0, memFullErr, or memAZErr if the zone is not correct. Then A0 does not change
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
; NwHandle                                                                                  $00A666
;
; The trap NewHandle. It allocates a relocatable block and a master pointer for it.
;
; In:    D0.L  the size
;        D1.W  the trap word. Bit 9 = 1: clear the block. Bit 10 = 1: use the system heap.
; Out:   A0.L  the handle, or NIL
;        D0.L  0, memFullErr, or memAZErr if the zone is not correct. Then A0 does not change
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
; DsposeHandle                                                                              $00A688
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
; GetHandleSize                                                                             $00A6A8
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
; SetHandleSize                                                                             $00A6B4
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
; HandleZone                                                                                $00A6C6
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
; RecoverHandle                                                                             $00A6CE
;
; Finds the handle of a relocatable block from its address. The header of the block has the position
; of the master pointer in the zone.
;
; The routine does a test: the master pointer must point to the block. If not, the error goes only to
; MemErr. A0 then has an incorrect address, and D0 does not change. memAZErr also goes to D0.
;
; In:    A0.L  the block
;        D1.W  the trap word. Bit 10 = 0 and TheZone is a different zone: TheZone. If not, the
;        routine uses the application heap or the system heap, by the address of the block.
; Out:   A0.L  the handle
;        MemErr  0, memBCErr if the master pointer is a different one, or memAZErr from ZoneCheck
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2586-2633. Apple's routine also looks in a second heap,
;        and has a bus error handler.
;---------------------------------------------------------------------------------------------------
RecoverHandle:
        JSR       MMRHPrologue(PC)
        MOVEA.L   handle-blkData(A0),A1         ; the position of the master pointer
        ADDA.L    A6,A1
        MOVE.L    (A1),D2
        AND.L     Lo3Bytes,D2
        MOVE.L    A0,D1
        AND.L     Lo3Bytes,D1
        SUB.L     D1,D2                         ; 0 if it points to this block
        BEQ.S     RecoverHandle.RecoverExit
        MOVEQ     #memBCErr,D2
RecoverHandle.RecoverExit:
        MOVE.W    D2,MemErr
        MOVEA.L   A1,A0
        JMP       MMNoErrEpilogue(PC)           ; D0 is not a result code here

;---------------------------------------------------------------------------------------------------
; EmptyHandle                                                                               $00A6F4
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
; ReallocHandle                                                                             $00A704
;
; Gives a handle a new block of a given size. If the handle has a block, the routine purges it
; first, and the contents go away. There is no test for NIL: the routine then uses the long at
; address 0 as the master pointer.
;
; In:    A0.L  the handle
;        D0.L  the size
; Out:   A0.L  the handle
;        D0.L  0, memPurErr if the block is locked, memFullErr, memROZErr, memROZWarn, or an error
;        from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2727-2757
;---------------------------------------------------------------------------------------------------
ReallocHandle:
        JSR       MMHPrologue(PC)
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
        BRA.S     SHSExit
        ; A read-only zone: the block stays. It is an error only if the caller wants a larger block.
        ; But the two codes have the same value.
ReallocHandle.RAHSkip:
        JSR       GetSize(PC)
        CMP.L     D0,D2
        BHI.S     ReallocHandle.RAHError        ; larger than the block
        MOVEQ     #memROZWarn,D0
        BRA.S     SHSExit
ReallocHandle.RAHError:
        MOVEQ     #memROZErr,D0
        BRA.W     SHSExit

;---------------------------------------------------------------------------------------------------
; HLock                                                                                     $00A748
;
; Locks a block: it cannot move and cannot be purged. The flag is in the high byte of the master
; pointer, which a 24-bit machine does not use as part of the address.
;
; In:    A0.L  the handle
; Out:   D0.L  0, or nilHandleErr if the handle has no block
; Uses:  D0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2811-2813
;---------------------------------------------------------------------------------------------------
HLock:
        BSR.S     HFlagsStart
        BEQ.S     HFail                         ; no block
        BSET      #lock,(A1)
        BRA.S     HGood

;---------------------------------------------------------------------------------------------------
; HUnlock                                                                                   $00A752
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
; HPurge                                                                                    $00A75C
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
; HNoPurge                                                                                  $00A766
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
; HRSRC                                                                                     $00A77A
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
; HNoRSRC                                                                                   $00A784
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
; HFlagsStart                                                                               $00A78E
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
; HGetFlags                                                                                 $00A7A0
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
; HSetFlags                                                                                 $00A7AE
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
; MoreMasters                                                                               $00A7B8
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
; StripAddress                                                                              $00A7D0
;
; Removes the high byte of an address, which can contain flags. This makes an address that is
; correct for a 24-bit machine.
;
; In:    D0.L  the address
; Out:   D0.L  the address, with the high byte 0
; Uses:  D0
;---------------------------------------------------------------------------------------------------
StripAddress:
        AND.L     Lo3Bytes,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MoveHHi                                                                                   $00A7D6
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
; Out:   D0.L  0, nilHandleErr, memLockedErr, an address error, or -1 for less than 1K of stack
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
        ; calls below. Thus it has at least 128 bytes.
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
; FindRgnTop                                                                                $00A936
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
; FillStkBuf                                                                                $00A970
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
; DoCompact                                                                                 $00A9AE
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
