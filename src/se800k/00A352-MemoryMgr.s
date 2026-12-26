; 00A352-MemoryMgr.s
; Memory Manager (OS/MemoryMgr/MemoryMgr.a, MemoryMgrInternal.a)
; $00A352-$00B4FC
;
; The Memory Manager gives blocks of RAM to programs and to the other parts of the ROM. They call it
; through traps. The last routine, BlockMove, copies memory for all of them. The file system also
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
; FAULTS. IAZ, ResrvMem, MaxApplZone, MoveHHi, ActualS, SetSize and SafeReloc have faults.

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
        BLS.S     SetApplBase.makeApplHeap      ; the system heap is larger than this
        JSR       ZoneAdjustEnd(PC)             ; make the system heap larger
SetApplBase.makeApplHeap:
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
InitZone.clear:
        CLR.L     (A0)+                         ; this leaves A0 at the first block
        DBF       D1,InitZone.clear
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
        BEQ.S     InitZone.aligned              ; the zone is at a multiple of 4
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
InitZone.aligned:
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
; Out:   D0.L  the largest size, without the header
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
; Out:   D0.L  the size of the largest free block that it found, without the header
;        A0.L  the free block, after its header, or NIL if none is sufficiently large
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
; Out:   D0.L  0, or memFullErr
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1602-1615
;---------------------------------------------------------------------------------------------------
PurgeMem:
        JSR       MMPrologue(PC)
        JSR       ActualS(PC)
        JSR       PurgeHeap(PC)
PMExitA0:
        MOVE.L    A0,D0                         ; A0 = the block, or 0
        BNE.S     PurgeMem.found
        MOVEQ     #memFullErr,D0
        BRA.S     PMExit
PurgeMem.found:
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
; Out:   D0.L  the sum of all free and purgeable blocks
;        A0.L  the largest space in one piece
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
; Out:   D0.L  the number of free bytes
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
; Out:   D0.L  0, or memFullErr
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:1765-1777
;---------------------------------------------------------------------------------------------------
ResrvMem:
        JSR       MMPrologue(PC)
        ; If there is no free master pointer, the next NewHandle first allocates a block of them.
        ; Then the space must have room for that block also. If mAllocCnt is 0, HMakeMoreMasters
        ; makes 32 master pointers, but this routine adds only the header.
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
; Purges all purgeable blocks of a heap and compacts it. It gives the size of the largest free block
; and tells how much the heap can grow.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap.
; Out:   D0.L  the size of the largest free block, without the header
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
        BNE.S     MaxMem.exit                   ; a different zone
        MOVE.L    ApplLimit,D2                  ; D1 = this limit, or a lower one if the stack is near
        JSR       MaxLimit(PC)
        SUB.L     HeapEnd,D1                    ; less the end of the heap now
        MOVEA.L   D1,A0
MaxMem.exit:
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
        BHI.S     SetApplLimit.exit             ; the heap ends above the limit. The variables keep the new value.
SALOk:
        MOVEQ     #0,D0
SetApplLimit.exit:
        MOVE.W    D0,MemErr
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
        ; The dispatcher of this ROM removes only 32 bytes. Thus the result is 4 bytes too large.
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
        BCS.S     MaxApplZone.done              ; too few for a block
        MOVEA.L   (A1),A0                       ; the last block is now the start of the free block
        MOVE.L    D0,(A0)
        MOVE.L    D1,(A1)                       ; HeapEnd
        MOVEA.L   D1,A0
        MOVEA.L   ApplZone,A1
        MOVE.L    A0,bkLim(A1)
        MOVE.L    D2,(A0)                       ; the new last block
        ADD.L     D0,zcbFree(A1)
MaxApplZone.done:
        BRA.S     SALOk

;---------------------------------------------------------------------------------------------------
; NewPtr                                                                                    $00A5EE
;
; Allocates a nonrelocatable block, as low in the heap as possible. MakePtrSpc first moves other
; blocks away.
;
; In:    D0.L  the size
;        D1.W  the trap word. Bit 9 = 1: clear the block. Bit 10 = 1: use the system heap.
; Out:   D0.L  0, or memFullErr
;        A0.L  the block, or NIL
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2140-2153. The code before it is for a system heap that grows.
;---------------------------------------------------------------------------------------------------
NewPtr:
        JSR       MMPrologue(PC)
        SUBA.L    A1,A1                         ; no handle: a nonrelocatable block
        JSR       MakePtrSpc(PC)
        JSR       AllocBk(PC)
        BEQ.S     NewPtr.full                   ; A0 = 0: no space
        BSR.S     CheckClear
NPOk:
        MOVEQ     #0,D0
NPExit:
        JMP       MMEpilogue(PC)
NewPtr.full:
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
        BNE.S     DisposePtr.readOnly           ; do nothing, and give a warning
        JSR       FreeBk(PC)
        BRA.S     NPOk
DisposePtr.readOnly:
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
;        D0.L  0, or memFullErr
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
;        D0.L  0, or memFullErr
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2387-2425
;---------------------------------------------------------------------------------------------------
NwHandle:
        JSR       MMPrologue(PC)
        JSR       NextMaster(PC)                ; A1 = a free master pointer
        BNE.S     NwHandle.allocate
NHNoMaster:
        MOVEQ     #memFullErr,D0
        BRA.S     HNilResult
NwHandle.allocate:
        JSR       AllocBk(PC)                   ; this also sets the master pointer
        BEQ.S     NwHandle.full
HCheckHandle:
        BSR.S     CheckClear
        MOVEA.L   A1,A0                         ; the result is the handle
NHOk:
        MOVEQ     #0,D0
NHExit:
        JMP       MMEpilogue(PC)
NwHandle.full:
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
        BNE.S     DsposeHandle.readOnly
        MOVEQ     #0,D0
HReleaseMP:
        JSR       ReleaseMP(PC)                 ; into the list of free master pointers
HNilResult:
        SUBA.L    A0,A0
        BRA.S     NHExit
DsposeHandle.readOnly:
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
; Changes the size of a relocatable block. If the space after it is not sufficient, the block moves.
;
; In:    A0.L  the handle
;        D0.L  the new size
; Out:   D0.L  0, nilHandleErr, memFullErr, memROZWarn, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2522-2538
;---------------------------------------------------------------------------------------------------
SetHandleSize:
        JSR       MMHPrologue(PC)
        BNE.S     SetHandleSize.notNil
SHSNil:
        MOVEQ     #nilHandleErr,D0
        BRA.S     SHSExit
SetHandleSize.notNil:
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
;        D1.W  the trap word. Bit 10 = 1: the system heap or the application heap, not TheZone.
; Out:   A0.L  the handle
;        MemErr  0, memBCErr if the master pointer is a different one, or memAZErr from ZoneCheck
; Uses:  D0-D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2586-2633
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
        BEQ.S     RecoverHandle.good
        MOVEQ     #memBCErr,D2
RecoverHandle.good:
        MOVE.W    D2,MemErr
        MOVEA.L   A1,A0
        JMP       MMNoErrEpilogue(PC)           ; D0 is not a result code here

;---------------------------------------------------------------------------------------------------
; EmptyHandle                                                                               $00A6F4
;
; Purges a relocatable block: the block becomes free, and the master pointer stays, but is NIL. The
; purge flag is not necessary.
;
; In:    A0.L  the handle
; Out:   A0.L  the handle
;        D0.L  0, memPurErr if the block is locked, or an error from the test of the address
; Uses:  D0, D2, A0, A1
; Apple: OS/MemoryMgr/MemoryMgr.a:2680-2696
;---------------------------------------------------------------------------------------------------
EmptyHandle:
        JSR       MMHPrologue(PC)
        BNE.S     EmptyHandle.purge             ; there is a block
        MOVEQ     #0,D0
        BRA.S     EmptyHandle.exit              ; it is empty already: no error
EmptyHandle.purge:
        JSR       EH(PC)
EmptyHandle.exit:
        BRA.S     SHSExit

;---------------------------------------------------------------------------------------------------
; ReallocHandle                                                                             $00A704
;
; Gives a handle a new block of a given size. If the handle has a block, the routine purges it
; first, and the contents go away.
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
        BEQ.S     ReallocHandle.allocate        ; no block: only allocate
        BTST      #ROZ,flags(A6)
        BNE.S     ReallocHandle.readOnly
        JSR       EH(PC)
        BNE.S     SHSExit                       ; the block is locked
        MOVE.L    D2,D0                         ; the size, from MMHPrologue
ReallocHandle.allocate:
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
ReallocHandle.readOnly:
        JSR       GetSize(PC)
        CMP.L     D0,D2
        BHI.S     ReallocHandle.tooLarge        ; larger than the block
        MOVEQ     #memROZWarn,D0
        BRA.S     SHSExit
ReallocHandle.tooLarge:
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
        BRA.S     HNoPurge.exit
HFail:
        MOVEQ     #nilHandleErr,D0
HNoPurge.exit:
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
        BNE.S     MoveHHi.notNil                ; there is a block
        MOVEQ     #nilHandleErr,D0
MoveHHi.exit1:
        JMP       MMEpilogue(PC)
        ; A4 = the handle, A3 = the end of the zone, D7 = the number of data bytes to move.
MoveHHi.notNil:
        MOVEA.L   A1,A4
        TST.B     (A4)
        BPL.S     MoveHHi.unlocked              ; the block is not locked
        MOVEQ     #memLockedErr,D0
        BRA.S     MoveHHi.exit1
MoveHHi.unlocked:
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
        BCC.W     MoveHHi.exit                  ; it is the last block of the zone
        TST.B     (A0)
        BEQ.S     MoveHHi.makeBuffer            ; a free block: there is work to do
        BPL.W     MoveHHi.exit                  ; a nonrelocatable block
        MOVEA.L   handle(A0),A0                 ; its master pointer
        ADDA.L    A6,A0
        TST.B     (A0)
        BMI.W     MoveHHi.exit                  ; it is locked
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
        BLT.W     MoveHHi.exit                  ; not sufficient stack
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
        MOVE.L    (A0),(A5)                     ; mhhOldTag: the flags, and the size correction
        MOVE.L    (A4),D0
        AND.L     Lo3Bytes,D0
        MOVE.L    D0,mhhStart(A5)
        MOVE.B    (A4),mhhFlags(A5)
        ; Is there a free block at the top of the area with space for all data? Its header becomes
        ; the header of this block.
        BSR.W     FindRgnTop
        TST.B     (A2)
        BNE.S     MoveHHi.inPieces              ; the top block is not free
        MOVE.L    (A2),D1
        MOVE.L    D1,D0
        SUBQ.L    #blkData24,D0
        CMP.L     D0,D7
        BHI.S     MoveHHi.inPieces              ; too small
        SUB.L     D7,D0
        BEQ.S     MoveHHi.fits                  ; the same size
        MOVEQ     #minFree24,D2
        CMP.L     D2,D0
        BCS.S     MoveHHi.inPieces              ; the remaining bytes are too small for a free block
MoveHHi.fits:
        MOVEA.L   (A4),A0
        MOVEA.L   A2,A1
        ADDA.L    D1,A1                         ; A1 = the end of the free block
        ; Copy all remaining data in one step. Then make the initial block free. EmptyHandle also
        ; calls the purge procedure of the zone, although the data is safe.
MoveHHi.copyRest:
        MOVE.L    D7,D0
        SUBA.L    D0,A1
        SUB.L     D0,zcbFree(A6)
        _BlockMove
        MOVEA.L   A4,A0
        _EmptyHandle
        BRA.S     MoveHHi.finish
        ; The slow method. D6 = the number of bytes at the top.
MoveHHi.inPieces:
        MOVEQ     #0,D6
        BSR.W     FillStkBuf                    ; the last piece goes to the stack buffer
        BSR.W     DoCompact                     ; the free space goes up to the top of the area
        BSR.W     FindRgnTop
        ; Copy the buffer to the end of the free block at the top, below the pieces that are there.
MoveHHi.nextPiece:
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
        BEQ.S     MoveHHi.finish                ; that was the last piece
        ; If the free space below this piece is sufficient for all other bytes, copy them in one
        ; step.
        MOVE.L    A1,D0
        SUB.L     A2,D0
        BEQ.S     MoveHHi.protect               ; no free space: only protect the pieces
        MOVE.L    D0,D1
        SUBQ.L    #blkData24,D1
        SUB.L     D7,D1
        BCS.S     MoveHHi.makeTemp              ; not sufficient: the next piece
        BEQ.S     MoveHHi.restFits              ; the same size
        ; An error in the ROM: the condition of this branch is incorrect. If the remaining space is
        ; more than 12 bytes, the routine uses the slow method again. If it is less than 12 bytes,
        ; the routine uses the fast method. Then the remaining free block is too small. If it has 2
        ; bytes, the header of the moved block destroys its size. In Apple's source of 1994 the
        ; branch is BCC, with a change note of 1987-06-02. System 4.1 corrects only the first piece,
        ; because it goes back to this loop. System 4.2, 4.3 and 6.0.8 have the full loop in RAM.
        MOVEQ     #minFree24,D2
        CMP.L     D1,D2
        BCS.S     MoveHHi.makeTemp
MoveHHi.restFits:
        MOVEA.L   (A4),A0
        BRA.S     MoveHHi.copyRest
        ; Protect the pieces at the top during the next compaction. They get the header of a
        ; nonrelocatable block, which does not move. The header replaces the first 8 data bytes, and
        ; D4 and D5 keep these.
MoveHHi.makeTemp:
        MOVE.L    D0,(A2)                       ; the free block becomes smaller
MoveHHi.protect:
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
        BRA.S     MoveHHi.nextPiece
        ; All data is at the top. Make the header below it and change the master pointer.
MoveHHi.finish:
        SUBQ.L    #blkData24,A1
        SUBQ.L    #blkData24,zcbFree(A6)
        MOVE.L    A1,D0
        SUB.L     A2,D0
        BEQ.S     MoveHHi.makeHeader            ; no free space below the block
        MOVE.L    D0,(A2)                       ; this is a free block
MoveHHi.makeHeader:
        MOVEA.L   A1,A2
        MOVE.L    (A5),(A2)+                    ; the initial flags and size
        MOVEA.L   A4,A0
        SUBA.L    A6,A0                         ; the position of the master pointer in the zone
        MOVE.L    A0,(A2)+
        MOVE.L    A2,(A4)
        MOVE.B    mhhFlags(A5),(A4)
        MOVE.L    mhhZone(A5),TheZone
        MOVEQ     #0,D0
        ADDA.L    mhhBufSize(A5),SP             ; remove the buffer
        ADDA.W    #mhhBuffer,SP
MoveHHi.exit:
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
        BRA.S     FindRgnTop.nextBlock
FindRgnTop.fromStart:
        LEA       heapData(A6),A0
FindRgnTop.nextBlock:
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
        BCS.S     FindRgnTop.nextBlock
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

;---------------------------------------------------------------------------------------------------
; HEAPGUTS                                                                                  $00A9B8
;
; Gets the master pointer of a handle. The internal routines of the Memory Manager start here.
;
; Name:  Apple, map: the name of the module. The routine is DerefHandle in
;        MemoryMgrInternal.a:513
; In:    A0.L  the handle
; Out:   A0.L  the master pointer, with its flags, or NIL
;        A1.L  the handle without its high byte, or NIL
;        CCR   Z = 1: the handle is NIL or has no block
; Uses:  D0, A0, A1
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:513-536, without the bus error handler
;---------------------------------------------------------------------------------------------------
HEAPGUTS:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        MOVEA.L   D0,A1
        BEQ.S     HEAPGUTS.done                 ; a NIL handle is not read
        MOVEA.L   (A1),A0
        MOVE.L    A0,D0                         ; only for the flags
HEAPGUTS.done:
        RTS

;---------------------------------------------------------------------------------------------------
; WhichZone                                                                                 $00A9CA
;
; Finds the zone of a block and tests the zone. The header of a nonrelocatable block has the address
; of the zone. The header of a relocatable block has the offset of its master pointer in the zone,
; thus the handle less this offset is the zone.
;
; Name:  Apple, MemoryMgrInternal.a:581
; In:    A0.L  the block
;        A1.L  the handle, for a relocatable block
; Out:   A0.L  the block, with the high byte 0
;        A6.L  the zone
;        D0.L  0, memWZErr if the block is free, or memAZErr
;        CCR   agrees with D0
; Uses:  D0, A0, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:586-610
;---------------------------------------------------------------------------------------------------
WhichZone:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        SUBQ.L    #blkData24,A0
        TST.B     (A0)
        BEQ.S     WhichZone.free                ; a free block has no owner: error
        BMI.S     WhichZone.relocatable         ; relocatable
        MOVEA.L   handle(A0),A6                 ; the zone
        BRA.S     WhichZone.check
WhichZone.relocatable:
        MOVEA.L   A1,A6
        SUBA.L    handle(A0),A6
WhichZone.check:
        BSR.S     ZoneCheck
WhichZone.exit:
        ADDQ.L    #blkData24,A0                 ; this sets no flags
        RTS
WhichZone.free:
        MOVEQ     #memWZErr,D0
        BRA.S     WhichZone.exit

;---------------------------------------------------------------------------------------------------
; ZoneCheck                                                                                 $00A9F0
;
; Tests if an address is the start of a heap zone. The first block of a zone is always a block of
; master pointers. It is nonrelocatable, thus its header has the address of the zone.
;
; Name:  Apple, MemoryMgrInternal.a:662
; In:    A6.L  the zone
; Out:   A6.L  the zone, with the high byte 0
;        D0.L  0, or memAZErr
;        CCR   agrees with D0
; Uses:  D0, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:674-691
;---------------------------------------------------------------------------------------------------
ZoneCheck:
        MOVE.L    A0,-(SP)
        MOVE.L    A6,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A6
        MOVE.L    heapData+handle(A6),D0
        AND.L     Lo3Bytes,D0
        SUB.L     A6,D0
        BEQ.S     ZoneCheck.exit                ; good
        MOVEQ     #memAZErr,D0
ZoneCheck.exit:
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; MMPPrologue                                                                               $00AA0C
;
; The start of the traps that get a pointer. It saves the registers, finds the zone of the block,
; and returns to the trap routine. MMEpilogue is the other end. If the test finds an error, the trap
; routine does not run.
;
; In:    A0.L  the block
; Out:   A0.L  the block, with the high byte 0
;        A1.L  0: there is no handle
;        A6.L  the zone
;        D0, D2  D0 of the caller
;        (SP)  the saved registers D3-D7 and A2-A6
; Uses:  D0, D2, A0, A1, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:721-743 has more code, for 32-bit zones
;---------------------------------------------------------------------------------------------------
MMPPrologue:
        MOVEA.L   (SP)+,A1                      ; the registers must be below the return address
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2                         ; WhichZone changes D0
        SUBA.L    A1,A1
        BSR.S     WhichZone
        BMI.S     MMFail                        ; error
        MOVE.L    D2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MMHPrologue                                                                               $00AA20
;
; The start of the traps that get a handle. It saves the registers, finds the block and the zone,
; and returns to the trap routine. If the test finds an error, the trap routine does not run.
;
; If the handle has no block, there is no header that tells the zone. Then the routine selects
; TheZone, ApplZone or SysZone.
;
; In:    A0.L  the handle
; Out:   A0.L  the block, or NIL
;        A1.L  the handle, with the high byte 0
;        A6.L  the zone
;        D0, D2  D0 of the caller
;        D7.L  the same as A0
;        CCR   Z = 1: there is no block
;        (SP)  the saved registers D3-D7 and A2-A6
; Uses:  D0, D2, D7, A0, A1, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:798-884 has more code, for 32-bit zones
;---------------------------------------------------------------------------------------------------
MMHPrologue:
        MOVEA.L   (SP)+,A1                      ; the registers must be below the return address
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        MOVEA.L   TheZone,A6
        BSR.S     HEAPGUTS
        BEQ.S     MMHPrologue.noBlock           ; no block
        BSR.S     WhichZone
MMHPrologue.common:
        BMI.S     MMFail                        ; error
        MOVE.L    D2,D0
        MOVE.L    A0,D7                         ; the trap routines use the Z flag of this
        RTS
        ; No block. If TheZone is the application heap or the system heap, use the heap that
        ; contains the handle. The application heap is above the system heap, thus one compare is
        ; sufficient. If TheZone is a different zone, use it.
MMHPrologue.noBlock:
        MOVE.L    A1,D0
        BEQ.S     MMHPrologue.checkZone         ; the handle is NIL: use TheZone
        CMPA.L    ApplZone,A6
        BEQ.S     MMHPrologue.whichHeap
        CMPA.L    SysZone,A6
        BNE.S     MMHPrologue.checkZone         ; a different zone
        MOVEA.L   ApplZone,A6
MMHPrologue.whichHeap:
        CMP.L     A6,D0
        BHI.S     MMHPrologue.checkZone         ; the handle is in the application heap
        MOVEA.L   SysZone,A6
MMHPrologue.checkZone:
        BSR.S     ZoneCheck
        BRA.S     MMHPrologue.common
MMFail:
        ADDQ.L    #4,SP                         ; do not return to the trap routine
        BRA.S     MMExit

;---------------------------------------------------------------------------------------------------
; MMPrologue                                                                                $00AA60
;
; The start of the traps that work on a zone and get no block. It saves the registers, sets the
; zone, and returns to the trap routine. The flag SYS of the trap selects the system heap.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap. If not, use TheZone.
; Out:   A6.L  the zone
;        D0, D2  D0 of the caller
;        (SP)  the saved registers D3-D7 and A2-A6
; Uses:  D0, D2, A1, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:993-1027 has more code, for 32-bit zones
;---------------------------------------------------------------------------------------------------
MMPrologue:
        MOVEA.L   (SP)+,A1                      ; the registers must be below the return address
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        MOVEA.L   TheZone,A6
        BTST      #tSysOrCurZone,D1
        BEQ.S     MMPrologue.check
        MOVEA.L   SysZone,A6
MMPrologue.check:
        BSR.W     ZoneCheck
        BMI.S     MMFail                        ; not a zone: error
        MOVE.L    D2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MMRHPrologue                                                                              $00AA82
;
; The start of RecoverHandle. It is MMPrologue with one more step. If the zone is the application
; heap or the system heap, the address of the block selects one of them.
;
; In:    A0.L  the block
;        D1.W  the trap word. Bit 10 = 1: the system heap or the application heap, and not TheZone.
; Out:   A6.L  the zone
;        D0, D2  D0 of the caller
;        (SP)  the saved registers D3-D7 and A2-A6
; Uses:  D0, D2, A1, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1040-1093 has more code, for 32-bit zones
;---------------------------------------------------------------------------------------------------
MMRHPrologue:
        MOVEA.L   (SP)+,A1                      ; the registers must be below the return address
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        MOVEA.L   TheZone,A6
        BTST      #tSysOrCurZone,D1
        BNE.S     MMRHPrologue.system
        CMPA.L    SysZone,A6
        BEQ.S     MMRHPrologue.whichHeap
        CMPA.L    ApplZone,A6
        BNE.S     MMRHPrologue.check            ; a different zone: use it
MMRHPrologue.system:
        MOVEA.L   SysZone,A6
MMRHPrologue.whichHeap:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        CMP.L     ApplZone,D0
        BLS.S     MMRHPrologue.check            ; the block is below the application heap
        MOVEA.L   ApplZone,A6
MMRHPrologue.check:
        BSR.W     ZoneCheck
        BMI.S     MMFail                        ; not a zone: error
        MOVE.L    D2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MMEpilogue                                                                                $00AAC0
;
; The end of most Memory Manager traps. It sets MemErr, puts back the registers that the prologue
; saved, and returns to the trap dispatcher.
;
; In:    D0.L  a negative error code, or 0 or a positive number for no error. A size is a possible
;        result.
;        (SP)  the saved registers D3-D7 and A2-A6
; Out:   MemErr  0, or the error code
; Uses:  D3-D7, A2-A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1130-1139
;---------------------------------------------------------------------------------------------------
MMEpilogue:
        CLR.W     MemErr
        TST.L     D0
        BGE.S     MMNoErrEpilogue               ; no error
MMExit:
        MOVE.W    D0,MemErr

;---------------------------------------------------------------------------------------------------
; MMNoErrEpilogue                                                                           $00AACC
;
; The end of MMEpilogue, for a trap routine that has set MemErr.
;
; In:    (SP)  the saved registers D3-D7 and A2-A6
; Out:   none
; Uses:  D3-D7, A2-A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1136-1139
;---------------------------------------------------------------------------------------------------
MMNoErrEpilogue:
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS

;---------------------------------------------------------------------------------------------------
; MakeBkF                                                                                   $00AAD2
;
; Makes the header of a free block: the size, with the tag 0. It does not change the number of free
; bytes of the zone.
;
; Name:  Apple, MemoryMgrInternal.a:1167 (a24MakeBkF)
; In:    A0.L  the block
;        D0.L  the size, with the header
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
MakeBkF:
        MOVE.L    D0,(A0)
        CLR.B     (A0)
        RTS

;---------------------------------------------------------------------------------------------------
; EH                                                                                        $00AAD8
;
; Purges the block of a handle, for EmptyHandle and ReallocHandle.
;
; In:    A0.L  the block
;        A1.L  the handle
;        A6.L  the zone
; Out:   D0.L  0, or memPurErr if the block is locked
;        CCR   agrees with D0
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1276-1295
;---------------------------------------------------------------------------------------------------
EH:
        BTST      #lock,(A1)
        BNE.S     EH.locked
        BTST      #ROZ,flags(A6)
        BNE.S     EH.readOnly                   ; a read-only zone
        SUBQ.L    #blkData24,A0
        BSR.S     PurgeBlock
        ADDQ.L    #blkData24,A0
EH.ok:
        MOVEQ     #0,D0
EH.exit:
        RTS
EH.locked:
        MOVEQ     #memPurErr,D0
        BRA.S     EH.exit
EH.readOnly:
        CLR.L     (A1)                          ; the block stays, only the handle becomes empty
        BRA.S     EH.ok

;---------------------------------------------------------------------------------------------------
; CallPurgeProc                                                                             $00AAF8
;
; Calls the purge procedure of the zone, if there is one. The owner of the zone can then save the
; data of the block before the purge.
;
; In:    A1.L  the handle of the block
;        A6.L  the zone
; Out:   none
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1342-1352
;---------------------------------------------------------------------------------------------------
CallPurgeProc:
        TST.L     purgeProc(A6)
        BEQ.S     CallPurgeProc.done            ; there is none
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.L    A1,-(SP)                      ; its argument, which the procedure removes
        MOVEA.L   purgeProc(A6),A1
        JSR       (A1)
        MOVEM.L   (SP)+,D0-D2/A0-A1
CallPurgeProc.done:
        RTS

;---------------------------------------------------------------------------------------------------
; PurgeBlock                                                                                $00AB10
;
; Purges one block: it calls the purge procedure, sets the master pointer to NIL, and makes the
; block free.
;
; Name:  Apple, MemoryMgrInternal.a:1375 (PurgeBlock)
; In:    A0.L  the header of the block
;        A1.L  the handle
;        A6.L  the zone
; Out:   none
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1375-1384
;---------------------------------------------------------------------------------------------------
PurgeBlock:
        MOVE.L    D0,-(SP)
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0                   ; the size without the tag
        BSR.S     CallPurgeProc
        CLR.L     (A1)                          ; the purge flag goes away also
        BSR.S     MakeBkF
        BSR.W     AdjustFree                    ; more free bytes in the zone
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; PurgeHeap                                                                                 $00AB26
;
; Purges blocks to get a free space of a given size, and then compacts the heap. It purges no more
; than necessary, if that is possible.
;
; First it looks for a sufficient space of free, purgeable and movable blocks that follow each
; other. It counts only the free and the purgeable blocks. It starts at purgePtr, which goes through
; the heap from call to call. Thus the same blocks are not always the first to go. If there is no
; such space, the routine purges all purgeable blocks.
;
; Name:  Apple, MemoryMgrInternal.a:1429 (a24PurgeHeap)
; In:    D0.L  the size, with the header
;        A6.L  the zone
; Out:   A0.L  a sufficient free block, or 0
;        D1.L  the size of the largest free block that the compaction found
; Uses:  D1, A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1429-1507
;---------------------------------------------------------------------------------------------------
PurgeHeap:
        MOVEM.L   D2/A1-A4,-(SP)
        ; Step 1: look for space. A0 = start of the purge, A2 = next block, D2 = the sum of its free
        ;         and purgeable blocks.
PurgeHeap.search:
        MOVEA.L   bkLim(A6),A3
        LEA       heapData(A6),A0
        BTST      #fNSelPurge,flags(A6)
        BNE.S     PurgeHeap.purgeAll            ; the zone always wants a full purge
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
PurgeHeap.nextBlock:
        MOVE.L    (A2),D1
        AND.L     Lo3Bytes,D1
        MOVEA.L   A2,A4
        ADDA.L    D1,A2
        TST.B     (A4)
        BEQ.S     PurgeHeap.count               ; free: count it
        BPL.S     PurgeHeap.barrier             ; nonrelocatable: the space ends here
        MOVEA.L   handle(A4),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PurgeHeap.barrier             ; locked: the space ends here
        BTST      #purge,(A1)
        BEQ.S     PurgeHeap.advance             ; not purgeable: do not count it, but it can move
        CMPA.L    purgePtr(A6),A4
        BCS.S     PurgeHeap.newStart            ; purgeable, but below purgePtr: start after it
PurgeHeap.count:
        ADD.L     D1,D2
        CMP.L     D0,D2
        BCS.S     PurgeHeap.advance             ; not sufficient yet
        BRA.S     PurgeHeap.purgeNext           ; sufficient: purge from A0 to A2
PurgeHeap.barrier:
        MOVEQ     #0,D2
PurgeHeap.newStart:
        MOVEA.L   A2,A0
PurgeHeap.advance:
        CMPA.L    A3,A2
        BCS.S     PurgeHeap.nextBlock
        ; The end of the zone. If purgePtr was not at the start of the zone, go through the zone
        ; again from the start.
        LEA       heapData(A6),A0
        CMPA.L    purgePtr(A6),A0
        BEQ.S     PurgeHeap.purgeAll            ; it was at the start: there is no such space
        MOVE.L    A0,purgePtr(A6)
        BRA.S     PurgeHeap.search
PurgeHeap.purgeAll:
        MOVEA.L   A3,A2                         ; purge up to the end of the zone
        ; Step 2: purge all purgeable blocks from A0 to A2. A single block that is sufficient ends
        ;         the loop.
PurgeHeap.purgeNext:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BPL.S     PurgeHeap.skip                ; free or nonrelocatable
        MOVEA.L   handle(A0),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PurgeHeap.skip                ; locked
        BTST      #purge,(A1)
        BEQ.S     PurgeHeap.skip                ; not purgeable
        BSR.W     PurgeBlock
        CMP.L     D0,D1
        BCC.S     PurgeHeap.compact             ; this block is sufficient
PurgeHeap.skip:
        ADDA.L    D1,A0
        MOVE.L    A0,purgePtr(A6)               ; the next call starts here
        CMPA.L    A2,A0
        BCS.S     PurgeHeap.purgeNext
        ; Step 3: put the free space together. The results are from CompactHp.
PurgeHeap.compact:
        BSR.S     CompactHpNear
        MOVEM.L   (SP)+,D2/A1-A4
        RTS

;---------------------------------------------------------------------------------------------------
; TotePurgeables                                                                            $00ABB8
;
; Adds the sizes of all free and purgeable blocks of a zone, and finds the largest space that a
; purge and a compaction can give. A nonrelocatable or locked block is the end of a space.
;
; Name:  Apple, MemoryMgrInternal.a:1614 (a24TotePurgeables)
; In:    A6.L  the zone
; Out:   D0.L  the sum for the zone
;        A0.L  the largest sum for one space
; Uses:  D0-D2, A0-A2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1614-1660
;---------------------------------------------------------------------------------------------------
TotePurgeables:
        MOVEQ     #0,D0                         ; D0 = the sum for the zone
        MOVE.L    D0,D1                         ; D1 = the sum for this space
        MOVEA.L   D0,A0                         ; A0 = the largest
        LEA       heapData(A6),A1
TotePurgeables.nextBlock:
        CMPA.L    bkLim(A6),A1
        BCC.S     TotePurgeables.endOfSpace     ; the end of the zone
        MOVE.L    (A1),D2
        AND.L     Lo3Bytes,D2
        TST.B     (A1)
        BEQ.S     TotePurgeables.count          ; free
        BPL.S     TotePurgeables.barrier        ; nonrelocatable
        MOVEA.L   handle(A1),A2
        ADDA.L    A6,A2
        TST.B     (A2)
        BMI.S     TotePurgeables.barrier        ; locked
        BTST      #purge,(A2)
        BEQ.S     TotePurgeables.advance        ; not purgeable: it can move, but gives no space
TotePurgeables.count:
        ADD.L     D2,D1
TotePurgeables.advance:
        ADDA.L    D2,A1
        BRA.S     TotePurgeables.nextBlock
        ; The end of a space. The next instructions are also the end of the routine, and one RTS has
        ; 2 functions. At a barrier, the PEA puts the address .advance on the stack, thus the RTS
        ; continues the loop. At the end of the zone there is no PEA, and the RTS returns to the
        ; caller.
TotePurgeables.barrier:
        PEA       TotePurgeables.advance(PC)
TotePurgeables.endOfSpace:
        ADD.L     D1,D0
        CMPA.L    D1,A0
        BCC.S     TotePurgeables.notLarger      ; not the largest
        MOVEA.L   D1,A0
TotePurgeables.notLarger:
        MOVEQ     #0,D1                         ; a new space starts
        RTS

;---------------------------------------------------------------------------------------------------
; CallGZProc                                                                                $00ABF8
;
; Calls the standard GrowZone function of the zone, StdGZ. That function calls the GrowZone
; procedure of the user.
;
; In:    D0.L  the number of bytes that are necessary
;        A6.L  the zone
; Out:   D2.L  the number of bytes that the function made free, or 0
; Uses:  D2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1726-1743
;---------------------------------------------------------------------------------------------------
CallGZProc:
        MOVE.L    zoneStdGZ(A6),D2
        BEQ.S     CallGZProc.done               ; there is none
        MOVEM.L   D0-D1/D3-A6,-(SP)
        MOVEA.L   zoneStdGZ(A6),A1
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    D0,-(SP)
        JSR       (A1)
        MOVE.L    (SP)+,D2                      ; the function removed its argument
        MOVEM.L   (SP)+,D0-D1/D3-A6
CallGZProc.done:
        RTS

;---------------------------------------------------------------------------------------------------
; CompactHpNear                                                                             $00AC14
;
; A jump to CompactHp. The callers can use a short BSR, which saves 2 bytes for each call.
;
; Name:  ours
; In:    the same as CompactHp
; Out:   the same as CompactHp
; Uses:  D1, A0, the same as CompactHp
;---------------------------------------------------------------------------------------------------
CompactHpNear:
        BRA.W     CompactHp

;---------------------------------------------------------------------------------------------------
; BkCompactS                                                                                $00AC18
;
; Makes a free block of a given size, if that is possible. It tries these methods, one after the
; other:
;
;   1. compact the heap
;   2. make the application heap larger
;   3. purge blocks
;   4. call the GrowZone procedure, until it gives no more space
;
; Name:  Apple, MemoryMgrInternal.a:1777 (a24BkCompactS)
; In:    D0.L  the size, with the header
;        D2.L  0: do not make the heap larger and do not call the GrowZone procedure. MaxMem uses
;        this.
;        A6.L  the zone
; Out:   A0.L  the free block, or 0
;        D1.L  the size of the largest free block
;        CCR   agrees with A0
; Uses:  D1, A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1777-1807
;---------------------------------------------------------------------------------------------------
BkCompactS:
        MOVEM.L   D0/D2,-(SP)
        BSR.S     CompactHpNear
        CMP.L     D1,D0
        BLS.S     BkCompactS.done               ; sufficient
        ; Only the application heap can become larger.
        CMPA.L    ApplZone,A6
        BNE.S     BkCompactS.purge              ; a different zone
        TST.L     D2
        BEQ.S     BkCompactS.purge              ; the caller does not want it
        BSR.W     GrowApplZone
        BSR.S     CompactHpNear
        CMP.L     D1,D0
        BLS.S     BkCompactS.done
BkCompactS.purge:
        BSR.W     PurgeHeap                     ; this also compacts the heap
        CMP.L     D1,D0
        BLS.S     BkCompactS.done
        TST.L     D2
        BEQ.S     BkCompactS.done               ; the caller does not want more
BkCompactS.askGrowZone:
        BSR.S     CallGZProc                    ; D2 = the bytes that it made free
        BSR.S     CompactHpNear
        CMP.L     D1,D0
        BLS.S     BkCompactS.done
        TST.L     D2
        BNE.S     BkCompactS.askGrowZone        ; it helped: call it again
        SUBA.L    A0,A0                         ; no space
BkCompactS.done:
        MOVE.L    A0,D2                         ; only to set the flags
        MOVEM.L   (SP)+,D0/D2
        RTS

;---------------------------------------------------------------------------------------------------
; BFindS                                                                                    $00AC58
;
; Finds a free block of a given size, and does not move or purge a block. It also makes one block
; from free blocks that follow each other.
;
; It starts at allocPtr, the position of the last allocation or compaction. Thus it does not examine
; the full start of the heap each time. If there is no such block from there to the end, it starts
; again from the first block.
;
; Name:  Apple, MemoryMgrInternal.a:1871 (BFindS)
; In:    D0.L  the size, with the header
;        A6.L  the zone
; Out:   A0.L  the free block, or 0
;        CCR   agrees with A0
; Uses:  A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1871-1919
;---------------------------------------------------------------------------------------------------
BFindS:
        MOVEM.L   D1-D2/A1-A2,-(SP)
        MOVE.L    Lo3Bytes,D2
        LEA       allocPtr(A6),A2
        BTST      #fNoRvrAlloc,flags(A6)
        BEQ.S     BFindS.start
        CLR.L     (A2)                          ; in this zone, always start at the first block
BFindS.start:
        MOVE.L    (A2),D1
        MOVEA.L   D1,A1
        BNE.S     BFindS.nextBlock              ; start at allocPtr
        LEA       heapData(A6),A1
BFindS.nextBlock:
        CMPA.L    bkLim(A6),A1
        BCC.S     BFindS.atEnd                  ; the end of the zone
        MOVE.L    (A1),D1
        TST.B     (A1)
        BEQ.S     BFindS.merge
BFindS.skip:
        AND.L     D2,D1                         ; the size without the tag
        ADDA.L    D1,A1
        BRA.S     BFindS.nextBlock
        ; A free block: add all free blocks that follow it. A1 = the first one, D1 = the sum.
BFindS.merge:
        MOVEA.L   A1,A0
        ADDA.L    D1,A0
        TST.B     (A0)
        BNE.S     BFindS.merged                 ; not free
        CMPA.L    bkLim(A6),A0
        BCC.S     BFindS.merged                 ; the last block looks like a free one, but it stays
        ADD.L     (A0),D1                       ; a free block has the tag 0, thus the long is the size
        MOVE.L    D1,(A1)
        BRA.S     BFindS.merge
BFindS.merged:
        CMP.L     D0,D1
        BCS.S     BFindS.skip                   ; too small
        MOVEA.L   A1,A0
        BRA.S     BFindS.done
BFindS.atEnd:
        TST.L     (A2)
        BEQ.S     BFindS.none                   ; it started at the first block: there is no such block
        CLR.L     (A2)                          ; start again from the first block
        BRA.S     BFindS.start
BFindS.none:
        SUBA.L    A0,A0
BFindS.done:
        MOVE.L    A0,(A2)                       ; also allocPtr for the next search
        MOVEM.L   (SP)+,D1-D2/A1-A2
        RTS

;---------------------------------------------------------------------------------------------------
; AllocBk                                                                                   $00ACB4
;
; Allocates a block. This is the routine for all allocations. If there is no sufficient free block,
; it compacts, purges and calls GrowZone procedures through BkCompactS.
;
; Name:  Apple, MemoryMgrInternal.a:2002 (a24AllocBK)
; In:    D0.L  the size that the caller wants, without the header
;        A1.L  the handle, which gets the address, or 0 for a nonrelocatable block
;        A6.L  the zone
; Out:   A0.L  the data of the block, or 0
;        CCR   agrees with A0
; Uses:  A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2002-2047
;---------------------------------------------------------------------------------------------------
AllocBk:
        MOVEM.L   D0-D5,-(SP)
        MOVE.L    D0,D4
        BSR.W     ActualS                       ; D0 = the size with the header
        BSR.S     BFindS
        BNE.S     AllocBk.found
        MOVEQ     #-1,D2                        ; all methods are permitted
        BSR.W     BkCompactS
        BNE.S     AllocBk.found                 ; there is space
        SUBA.L    A0,A0                         ; no space
        BRA.S     AllocBk.exit
        ; The header: a relocatable block has the tag 2 and the offset of its master pointer. A
        ;             nonrelocatable block has the tag 1 and the zone.
AllocBk.found:
        MOVE.L    D0,D2
        MOVE.L    (A0),D0                       ; the size of the free block
        MOVE.L    A1,D5
        BEQ.S     AllocBk.nonrelocatable
        SUB.L     A6,D5
        MOVEQ     #2,D1                         ; relocatable
        MOVEQ     #-1,D3                        ; at the end of the free space, if the zone wants that
        BRA.S     AllocBk.make
AllocBk.nonrelocatable:
        MOVE.L    A6,D5
        MOVEQ     #1,D1
        MOVEQ     #0,D3                         ; always at the start of the free space
AllocBk.make:
        BSR.S     MakeBk
        MOVE.L    D5,handle(A0)
        MOVE.L    D4,D0
        BSR.S     SetLogSize                    ; the number of bytes at the end that are not for the caller
        ADDQ.L    #blkData24,A0
        MOVE.L    A1,D5
        BEQ.S     AllocBk.exit                  ; no master pointer
        MOVE.L    A0,(A1)                       ; the flags of a new handle are all 0
AllocBk.exit:
        MOVE.L    A0,D0                         ; only to set the flags
        MOVEM.L   (SP)+,D0-D5
        RTS

;---------------------------------------------------------------------------------------------------
; SetLogSize                                                                                $00ACFE
;
; Writes the size correction into the header of a block: the number of bytes at its end that the
; caller does not know about. It is in the low 4 bits of the tag byte.
;
; Name:  Apple, MemoryMgrInternal.a:2122 (SetLogSize)
; In:    A0.L  the header of the block
;        D0.L  the size that the caller wants
; Out:   none
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2122-2132
;---------------------------------------------------------------------------------------------------
SetLogSize:
        MOVE.L    D1,-(SP)
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1                   ; the size of the block
        SUBQ.L    #blkData24,D1
        SUB.L     D0,D1
        ANDI.B    #$F,D1
        ANDI.B    #$C0,(A0)                     ; only the tag stays
        OR.B      D1,(A0)
        MOVE.L    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; MakeBk                                                                                    $00AD18
;
; Makes an allocated block from a free block. If the remaining space is sufficient for a free block,
; it divides the free block. If not, the new block gets all of it.
;
; Name:  Apple, MemoryMgrInternal.a:2184 (a24MakeBK)
; In:    A0.L  the free block
;        A6.L  the zone
;        D0.L  the size of the free block
;        D1.L  the tag: 1 = nonrelocatable, 2 = relocatable
;        D2.L  the size that is necessary, with the header
;        D3.W  -1: use the end of the free block, if the flag fRelAtEnd of the zone is also 1
; Out:   A0.L  the header of the new block
; Uses:  A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2184-2214
;---------------------------------------------------------------------------------------------------
MakeBk:
        MOVEM.L   D0-D2/D4/A1,-(SP)
        MOVE.L    D0,D4
        SUB.L     D2,D0                         ; D0 = the bytes that stay
        MOVEA.L   A0,A1
        CMPI.L    #minFree24,D0
        BCS.S     MakeBk.useAll                 ; too small for a free block
        TST.W     D3
        BEQ.S     MakeBk.atStart
        TST.B     flags(A6)                     ; fRelAtEnd is the sign bit
        BPL.S     MakeBk.atStart
        ADDA.L    D0,A1                         ; the new block is after the free part
        BRA.S     MakeBk.makeFree
MakeBk.atStart:
        ADDA.L    D2,A0                         ; the free part is after the new block
MakeBk.makeFree:
        BSR.W     MakeBkF
        BRA.S     MakeBk.makeHeader
MakeBk.useAll:
        MOVE.L    D4,D2
MakeBk.makeHeader:
        MOVE.L    D2,D0
        NEG.L     D0
        BSR.W     AdjustFree                    ; less free space in the zone
        MOVEA.L   A1,A0
        ROR.L     #2,D1                         ; the tag goes to the 2 high bits
        ADD.L     D2,D1
        MOVE.L    D1,(A0)
        MOVEM.L   (SP)+,D0-D2/D4/A1
        RTS

;---------------------------------------------------------------------------------------------------
; HBlockMove                                                                                $00AD58
;
; Copies memory with BlockMove, through its vector and not through the trap. This is faster, and it
; keeps all registers.
;
; Name:  Apple, MemoryMgrInternal.a:2270
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes
; Out:   none
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2270-2276
;---------------------------------------------------------------------------------------------------
HBlockMove:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVEA.L   JBlockMove,A2                 ; the entry of the trap $A02E in the trap table
        JSR       (A2)
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; CompactHp                                                                                 $00AD68
;
; Moves relocatable blocks down to put the free blocks together. It stops when there is a free block
; of the given size, or at the end of the zone.
;
; If the flag fNSelCompct of the zone is 0, the routine is careful: it first only counts (D5 = -1).
; It moves blocks only in an area where this gives a sufficient free block. An area ends at a
; nonrelocatable or locked block.
;
; Name:  Apple, MemoryMgrInternal.a:2321 (a24CompactHp)
; In:    D0.L  the size, with the header
;        A6.L  the zone
; Out:   A0.L  the free block, or 0
;        D1.L  the size of the largest free block that it found or only counted
; Uses:  D1, A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2321-2395
;---------------------------------------------------------------------------------------------------
CompactHp:
        MOVEM.L   D0/D2-D5/A1-A4,-(SP)
        ; D3 = the necessary size, D1 = the largest size until now.
        MOVE.L    D0,D3
        MOVEQ     #0,D1
        LEA       heapData(A6),A0
        BRA.S     CompactHp.testFree
        ; Step 1: find the next free block. All blocks before it are in their correct position.
CompactHp.seekFree:
        MOVE.L    (A0),D4
        AND.L     Lo3Bytes,D4
        ADDA.L    D4,A0
        CMPA.L    bkLim(A6),A0
        BCC.S     CompactHp.newArea             ; the end of the zone
CompactHp.testFree:
        TST.B     (A0)
        BNE.S     CompactHp.seekFree
CompactHp.newArea:
        BTST      #fNSelCompct,flags(A6)
        SEQ       D5                            ; -1: only count
        MOVEA.L   A0,A2                         ; to come back here and move the blocks
        ; Step 2: go through the area. A0 = the source, A1 = the destination, D2 = the free bytes
        ;         until now.
CompactHp.again:
        MOVEA.L   A0,A1
        MOVEQ     #0,D2
CompactHp.nextBlock:
        CMPA.L    bkLim(A6),A0
        BCC.S     CompactHp.atEnd               ; the end of the zone
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        TST.B     (A0)
        BEQ.S     CompactHp.free                ; free
        BPL.S     CompactHp.barrier             ; nonrelocatable: the area ends
        MOVEA.L   handle(A0),A3
        ADDA.L    A6,A3
        TST.B     (A3)
        BMI.S     CompactHp.barrier             ; locked: the area ends
        TST.B     D5
        BNE.S     CompactHp.advance             ; only count
        ; Move a relocatable block down to A1 and correct its master pointer. The flags in the high
        ; byte must stay.
        LEA       blkData24(A1),A4
        MOVE.B    (A3),D4
        MOVE.L    A4,(A3)
        MOVE.B    D4,(A3)
        BSR.S     HBlockMove
        ADDA.L    D0,A1
        BRA.S     CompactHp.advance
CompactHp.free:
        ADD.L     D0,D2
        MOVEA.L   A1,A3                         ; the result, if this is sufficient
        CMP.L     D3,D2
        BCS.S     CompactHp.advance             ; not sufficient
        TST.B     D5
        BEQ.S     CompactHp.found               ; the blocks moved: ready
        CLR.B     D5                            ; the count shows that a move helps: go back and do it
        MOVEA.L   A2,A0
        BRA.S     CompactHp.again
CompactHp.advance:
        ADDA.L    D0,A0
        BRA.S     CompactHp.nextBlock
CompactHp.barrier:
        BSR.S     MakeFree                      ; one free block from all free bytes of the area
        BRA.S     CompactHp.seekFree
CompactHp.atEnd:
        SUBA.L    A3,A3
CompactHp.found:
        BSR.S     MakeFree
        MOVEA.L   A3,A0
        MOVE.L    A0,allocPtr(A6)               ; the next allocation looks here first
        MOVEM.L   (SP)+,D0/D2-D5/A1-A4
        RTS

;---------------------------------------------------------------------------------------------------
; MakeFree                                                                                  $00ADEC
;
; Makes one free block from the free space that CompactHp has moved together, and keeps the largest
; size.
;
; Name:  Apple, MemoryMgrInternal.a:2472 (MakeFree)
; In:    A1.L  the start of the free space
;        D1.L  the largest size until now
;        D2.L  the size of the free space, or 0
;        D5.B  -1: the blocks did not move, only count
; Out:   D1.L  the largest size
; Uses:  D1
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2472-2481
;---------------------------------------------------------------------------------------------------
MakeFree:
        TST.L     D2
        BEQ.S     MakeFree.done                 ; no free space
        TST.B     D5
        BNE.S     MakeFree.compare              ; only count
        MOVE.L    D2,(A1)                       ; the tag is 0
MakeFree.compare:
        CMP.L     D2,D1
        BCC.S     MakeFree.done
        MOVE.L    D2,D1
MakeFree.done:
        RTS

;---------------------------------------------------------------------------------------------------
; ToMaxLimit                                                                                $00ADFE
;
; Calculates the default limit for the application heap: BufPtr less DefltStack, the default size of
; the stack. It continues in MaxLimit.
;
; In:    none
; Out:   D1.L  the limit, not too near to the stack
;        D2.L  BufPtr - DefltStack
; Uses:  D1, D2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2521-2522
;---------------------------------------------------------------------------------------------------
ToMaxLimit:
        MOVE.L    BufPtr,D2
        SUB.L     DefltStack,D2

;---------------------------------------------------------------------------------------------------
; MaxLimit                                                                                  $00AE06
;
; Makes a limit for the application heap safe: the heap must stay MinStack bytes below the stack
; pointer.
;
; Name:  Apple, MemoryMgrInternal.a:2523 (a24MaxLimit)
; In:    D2.L  the limit that the caller wants
; Out:   D1.L  the lower one of this limit and SP - MinStack
;        D2.L  the limit of the caller, rounded down to a multiple of 4
; Uses:  D1, D2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2523-2546
;---------------------------------------------------------------------------------------------------
MaxLimit:
        ANDI.W    #$FFFC,D2
        MOVE.L    SP,D1
        AND.L     Lo3Bytes,D1
        SUB.L     MinStack,D1
        ANDI.W    #$FFFC,D1
        CMP.L     D2,D1
        BCS.S     MaxLimit.done                 ; the stack sets the limit
        MOVE.L    D2,D1
MaxLimit.done:
        RTS

;---------------------------------------------------------------------------------------------------
; ZoneAdjustEnd                                                                             $00AE20
;
; Moves the end of a zone up. The space between the initial end and the new end becomes a free
; block.
;
; Name:  Apple, MemoryMgrInternal.a:2592 (a24ZoneAdjustEnd)
; In:    A0.L  the new last block
;        A6.L  the zone
; Out:   none
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2592-2607
;---------------------------------------------------------------------------------------------------
ZoneAdjustEnd:
        MOVEM.L   D0/A0/A2-A3,-(SP)
        MOVEA.L   A0,A3
        MOVEA.L   bkLim(A6),A0
        MOVE.L    A3,D0
        SUB.L     A0,D0
        MOVE.L    #minFree24,(A3)               ; the new last block: a free block of 12 bytes
        BSR.W     MakeBkF                       ; the initial last block is the start of the free block
        BSR.W     AdjustFree
        MOVE.L    A3,bkLim(A6)
        MOVEM.L   (SP)+,D0/A0/A2-A3
        RTS

;---------------------------------------------------------------------------------------------------
; GrowApplZone                                                                              $00AE42
;
; Makes the application heap larger for a block of a given size. It adds space in steps of 1K. If
; ApplLimit or the stack is nearer, the heap becomes larger only up to there. The caller must
; examine if the new space is sufficient.
;
; Name:  ours, because GrowZone is the name of the procedure of the user. Apple,
;        MemoryMgrInternal.a:2672, has a24GrowZone.
; In:    D0.L  the size, with the header
;        A6.L  the application heap
; Out:   HeapEnd  the new end
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2672-2709
;---------------------------------------------------------------------------------------------------
GrowApplZone:
        MOVEM.L   D0-D3/A0-A2,-(SP)
        ; D0 = the size, rounded up to 1K. A size that is a multiple of 1K gets 1K more.
        ADDI.L    #$400,D0
        ANDI.W    #$FC00,D0
        MOVE.L    D0,D3                         ; no code reads D3. In Apple's source the line that used it is a comment
        MOVE.L    ApplLimit,D2
        BSR.S     MaxLimit                      ; D1 = the limit
        MOVE.L    HeapEnd,D2
        CMP.L     D2,D1
        BLS.S     GrowApplZone.done             ; the heap is at its limit
        ADD.L     D0,D2
        BCS.S     GrowApplZone.done             ; more than 32 bits
        CMP.L     D2,D1
        BCS.S     GrowApplZone.toLimit          ; the limit is nearer
        MOVE.L    D2,D1
        MOVEQ     #0,D3
        BRA.S     GrowApplZone.grow
GrowApplZone.toLimit:
        MOVE.L    D1,D0
        SUB.L     HeapEnd,D0
        CMPI.L    #minFree24,D0
        BCS.S     GrowApplZone.done             ; too small for a block
GrowApplZone.grow:
        MOVE.L    D1,HeapEnd
        MOVEA.L   D1,A0
        BSR.S     ZoneAdjustEnd
GrowApplZone.done:
        MOVEM.L   (SP)+,D0-D3/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; ActualS                                                                                   $00AE8A
;
; Calculates the size of a block in the heap from the size that the caller wants: it adds the header
; and makes the size even. A block has at least 12 bytes.
;
; There is no test for a negative size, and the result of the additions can be a small number. A size
; of -1 to -9 thus gives a block of 12 bytes. For -10 to -17 the first result is a very large size.
; StdGZ gives this size to _ResrvMem, which adds the header again and gets a small size. _ResrvMem
; thus gives no error, and BkCompactS tries again without end.
;
; Name:  Apple, MemoryMgrInternal.a:2774 (a24ActualS)
; In:    D0.L  the size that the caller wants
; Out:   D0.L  the size of the block
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2774-2794 makes the size a multiple of 4
;---------------------------------------------------------------------------------------------------
ActualS:
        ADDQ.L    #blkData24,D0
        ADDQ.L    #1,D0
        ANDI.W    #$FFFE,D0
        CMPI.L    #minFree24,D0
        BCC.S     ActualS.done
        MOVEQ     #minFree24,D0
ActualS.done:
        RTS

;---------------------------------------------------------------------------------------------------
; GetSize                                                                                   $00AE9E
;
; Gives the size of the data in a block: the size of the block, less the header and the size
; correction.
;
; Name:  Apple, MemoryMgrInternal.a:2837 (a24GetSize)
; In:    A0.L  the block
; Out:   D0.L  the size
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2837-2848
;---------------------------------------------------------------------------------------------------
GetSize:
        MOVE.L    D1,-(SP)
        SUBQ.L    #blkData24,A0
        MOVEQ     #$F,D1                        ; the size correction is in these bits
        AND.B     (A0),D1
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        SUBQ.L    #blkData24,D0
        SUB.L     D1,D0
        ADDQ.L    #blkData24,A0
        MOVE.L    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; ClearGZStuff                                                                              $00AEB6
;
; Tells the GrowZone procedures that no block is in work. GZRootHnd and GZRootPtr show which block
; the procedures must not touch.
;
; In:    none
; Out:   GZRootHnd, GZRootPtr  0
; Uses:  none
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2876-2880
;---------------------------------------------------------------------------------------------------
ClearGZStuff:
        CLR.L     GZRootHnd
        CLR.L     GZRootPtr
        RTS

;---------------------------------------------------------------------------------------------------
; SetSize                                                                                   $00AEC0
;
; Changes the size of a block. A smaller block is easy: the end becomes a free block. For a larger
; block, the routine tries these methods:
;
;   1. use the free space directly after the block
;   2. move the block down into free space before it, if the block can move and the space is not too
;   small
;   3. move or purge the blocks after it (MakeSpace)
;   4. allocate a new block and copy the data (RelocRel), if the block can move
;
; For a pointer, the handle in A1 is 0. But the code does not test this before it reads and writes
; the flags at (A1). Thus for a pointer it saves, changes and restores the byte at address 0.
;
; Name:  Apple, MemoryMgrInternal.a:2927 (a24SetSize)
; In:    A0.L  the block
;        A1.L  the handle, or 0 for a nonrelocatable block
;        A6.L  the zone
;        D0.L  the new size, without the header
; Out:   D0.L  0, memFullErr, or memROZWarn if the zone is read-only and the block must become
;        smaller by 12 bytes or more
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2927-3206. That source of 1994 also has a part for the
;        68040, and it corrects allocPtr at .gotSpace.
;---------------------------------------------------------------------------------------------------
SetSize:
        MOVEM.L   D1-D6/A0-A3,-(SP)
        ; D1 = the new size, D3 = the new size of the block with the header, D2 and D4 = the size of
        ; the block now. A2 = its header.
        MOVE.B    (A1),-(SP)                    ; the flags of the master pointer
        MOVE.L    D0,D1
        BSR.S     ActualS
        MOVE.L    D0,D3
        BSR.S     GetSize                       ; D0 = the size now
        CMP.L     D0,D1
        BEQ.W     SetSize.ok                    ; the same size: nothing to do
        MOVEA.L   A0,A2
        SUBQ.L    #blkData24,A2
        MOVE.L    (A2),D2
        AND.L     Lo3Bytes,D2
        MOVE.L    D2,D4
        CMP.L     D2,D3
        BEQ.W     SetSize.setLogSize            ; the block stays the same, only the size correction changes
        BCS.W     SetSize.shrink                ; a smaller block
        ; The block must become larger. A GrowZone procedure must not touch it: GZRootHnd and
        ; GZRootPtr tell it which block this is.
        MOVE.L    D3,D5
        SUB.L     D2,D5                         ; D5 = the number of bytes to add
        MOVE.L    A1,GZRootHnd
        MOVE.L    A0,GZRootPtr
        ; Method 1: D6 = the free space directly after the block.
        MOVEA.L   A2,A3
        ADDA.L    D4,A3
        MOVEQ     #0,D6
SetSize.countAfter:
        CMPA.L    bkLim(A6),A3
        BCC.S     SetSize.counted               ; the end of the zone
        TST.B     (A3)
        BNE.S     SetSize.counted               ; not free
        ADD.L     (A3),D6                       ; a free block has the tag 0, thus the long is the size
        ADDA.L    (A3),A3
        BRA.S     SetSize.countAfter
SetSize.counted:
        SUB.L     D6,D5                         ; D5 = the number of bytes that are missing
        BLS.W     SetSize.makeSpace             ; none: MakeSpace gets them easily
        MOVE.L    A1,D0
        BEQ.W     SetSize.makeSpace             ; a nonrelocatable block
        TST.B     (SP)
        BMI.W     SetSize.makeSpace             ; locked
        ; Method 2: look for free space directly before the block. Go from the start of the zone and
        ;           put free blocks together. At the end D0 = the free space directly before the
        ;           block, and A0 = its start.
        LEA       heapData(A6),A3
SetSize.nextBefore:
        CMPA.L    A2,A3
        BCC.S     SetSize.decide                ; this is the block
        MOVE.L    (A3),D0
        TST.B     (A3)
        BEQ.S     SetSize.freeBefore            ; a free block
        AND.L     Lo3Bytes,D0
        ADDA.L    D0,A3
        MOVEQ     #0,D0                         ; there is an allocated block between: start at 0 again
        BRA.S     SetSize.nextBefore
SetSize.freeBefore:
        MOVEA.L   A3,A0
        MOVEQ     #0,D0
SetSize.merge:
        CMPA.L    allocPtr(A6),A3
        BNE.S     SetSize.add
        MOVE.L    A0,allocPtr(A6)               ; this block goes away: use the merged one
SetSize.add:
        ADD.L     (A3),D0
        ADDA.L    (A3),A3
        TST.B     (A3)
        BEQ.S     SetSize.merge                 ; one more free block
        MOVE.L    D0,(A0)
        BRA.S     SetSize.nextBefore
        ; Move the block down only if the free space is more than 1/4 of the missing bytes. D5 = the
        ; distance, at least 12 bytes, because it becomes a free block after the moved block.
SetSize.decide:
        MOVE.L    D5,D6
        LSR.L     #2,D6
        CMP.L     D6,D0
        BLS.S     SetSize.noSlide               ; too small
        MOVEQ     #minFree24,D6
        CMP.L     D5,D6
        BLS.S     SetSize.distance
        MOVE.L    D6,D5
        ; If there is more free space than necessary, move the block only as far as necessary. If
        ; less than 24 bytes are left then, use all of it.
SetSize.distance:
        MOVEQ     #minFree24+minFree24,D6
        ADD.L     D5,D6
        CMP.L     D6,D0
        BCS.S     SetSize.slide                 ; use all of it
        SUB.L     D5,D0
        MOVE.L    D0,(A0)                       ; the lower part stays free
        ADDA.L    D0,A0
        MOVE.L    D5,D0
        ; Move the block down by D0 bytes to A0. The free space is then after the block.
SetSize.slide:
        MOVE.L    A0,(A1)                       ; the new address
        ADDQ.L    #blkData24,(A1)
        MOVE.B    (SP),(A1)                     ; with the initial flags
        MOVEM.L   D0/A1,-(SP)
        CMPA.L    allocPtr(A6),A2
        BNE.S     SetSize.copy
        MOVE.L    A0,allocPtr(A6)               ; it must not point into the moved block
SetSize.copy:
        EXG       A0,A2                         ; A0 = the source, A2 = the destination
        MOVEA.L   A2,A1
        MOVE.L    D4,D0
        BSR.W     HBlockMove
        MOVEA.L   A2,A0
        ADDA.L    D4,A0
        MOVE.L    (SP)+,(A0)                    ; a free block with the size D0 from above
        MOVEA.L   (SP)+,A1
        LEA       blkData24(A2),A0
        MOVE.L    A0,GZRootPtr
        BRA.S     SetSize.makeSpace             ; continue with method 3
        ; There was no move down. If the next block is an allocated one and larger than the new size
        ; of this block, do not move that one. Method 4 copies less.
SetSize.noSlide:
        MOVEA.L   A2,A0
        ADDA.L    D4,A0
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        CMP.L     D0,D3
        BCC.S     SetSize.makeSpace             ; the next block is not larger
        TST.B     (A0)
        BNE.S     SetSize.relocate              ; go to method 4
        ; Method 3: make space after the block. The lock flag keeps the block itself in its position
        ;           during this.
SetSize.makeSpace:
        MOVEA.L   A2,A0
        MOVE.L    D3,D0
        SUB.L     D2,D0                         ; the number of bytes to add
        ADDA.L    D2,A2                         ; the position after the block
        BSET      #lock,(A1)
        BSR.W     MakeSpace
        BCLR      #lock,(A1)
        MOVE.L    A2,D4
        BNE.S     SetSize.gotSpace              ; there is space after the block
        ; Method 4: a new block. The purge flag is 0 during this, because the data must stay.
SetSize.relocate:
        MOVE.L    A1,D4
        BEQ.S     SetSize.full                  ; a nonrelocatable block cannot move
        TST.B     (SP)
        BMI.S     SetSize.full                  ; locked
        MOVE.L    D1,D0
        BCLR      #purge,(A1)
        BSR.W     RelocRel                      ; D0 = 0 or memFullErr
        MOVE.B    (SP),(A1)                     ; the initial flags
        BSR.W     ClearGZStuff
        BRA.S     SetSize.exit
SetSize.full:
        BSR.W     ClearGZStuff
        MOVEQ     #memFullErr,D0
        BRA.S     SetSize.exit
        ; There is a sufficient free block at A2, after the block at A0. Put them together, and then
        ; give back the space that is not necessary. The block at A2 is not a block after this step.
        ; But allocPtr cannot point to it, because MakeSpace always clears allocPtr.
SetSize.gotSpace:
        BSR.W     ClearGZStuff
        MOVE.L    (A2),D0
        MOVE.L    D0,D4
        ADD.L     D2,D4                         ; D4 = the size of the 2 blocks
        MOVEA.L   A0,A2
        MOVE.B    (A2),D5                       ; the tag byte must stay
        MOVE.L    D4,(A2)
        MOVE.B    D5,(A2)
        NEG.L     D0                            ; less free space in the zone
        BSR.S     AdjustFree
        ; Make the block smaller, from D4 to D3 bytes. The end becomes a free block, if it has at
        ; least 12 bytes.
SetSize.shrink:
        SUB.L     D3,D4
        CMPI.L    #minFree24,D4
        BCS.S     SetSize.setLogSize
        BTST      #ROZ,flags(A6)
        BNE.S     SetSize.readOnly              ; a read-only zone
        MOVEA.L   A2,A0
        ADDA.L    D3,A0
        MOVE.B    (A2),D5                       ; the tag byte must stay
        MOVE.L    D3,(A2)
        MOVE.B    D5,(A2)
        MOVE.L    D4,D0
        BSR.W     MakeBkF                       ; the free block at the end
        BSR.S     AdjustFree
SetSize.setLogSize:
        MOVEA.L   A2,A0                         ; the new size correction
        MOVE.L    D1,D0
        BSR.W     SetLogSize
SetSize.ok:
        MOVEQ     #0,D0
SetSize.exit:
        MOVE.B    (SP)+,(A1)                    ; the initial flags
        MOVEM.L   (SP)+,D1-D6/A0-A3
        RTS
SetSize.readOnly:
        MOVEQ     #memROZWarn,D0
        BRA.S     SetSize.exit

;---------------------------------------------------------------------------------------------------
; AdjustFree                                                                                $00B03A
;
; Adds a signed number to the count of free bytes in a zone. The count cannot be negative. If it is,
; the heap is defective and the system stops.
;
; In:    D0.L  the change of the count, in bytes: negative when a block goes into use
;        A6.L  the zone
; Out:   none
; Uses:  no register
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3509-3516. That test is on the carry, not on the sign.
;---------------------------------------------------------------------------------------------------
AdjustFree:
        ADD.L     D0,zcbFree(A6)
        BMI.S     AdjustFree.corrupt            ; negative count: system error
        RTS
AdjustFree.corrupt:
        MOVEQ     #negZcbFreeErr,D0
        ; There is no RTS after this trap. If the trap returns, execution continues in NextMaster.
        _SysError

;---------------------------------------------------------------------------------------------------
; NextMaster                                                                                $00B046
;
; Gets one master pointer from the free list of a zone. If the list is empty, the routine first
; makes a new block of master pointers.
;
; In:    A6.L  the zone
; Out:   A1.L  the address of the master pointer, which is the new handle, or 0 if the zone has no
;        space
;        Z     1 if the zone has no space
; Uses:  A1, A2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3557-3572
; Name:  Apple, MemoryMgrInternal.a:3557 (a24NextMaster)
;---------------------------------------------------------------------------------------------------
NextMaster:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   hFstFree(A6),A1               ; head of the free list
        MOVE.L    A1,D0
        BNE.S     NextMaster.get                ; the list has one
        BSR.S     HMakeMoreMasters
        BEQ.S     NextMaster.exit               ; no space for more: A1 = 0
NextMaster.get:
        MOVE.L    (A1),hFstFree(A6)             ; a free master pointer holds the address of the next one
        MOVE.L    A1,D0                         ; Z = 0 for the caller
NextMaster.exit:
        MOVEM.L   (SP)+,D0/A0                   ; MOVEM keeps the flags
        RTS

;---------------------------------------------------------------------------------------------------
; HMakeMoreMasters                                                                          $00B062
;
; Makes a block of new master pointers and puts each of them on the free list of the zone. The block
; is nonrelocatable. Thus the routine first tries to clear a space near the start of the heap.
;
; In:    A6.L  the zone. Its field mAllocCnt gives the number of master pointers.
; Out:   A1.L  the first master pointer on the free list, or 0 if the zone has no space
;        Z     1 if the zone has no space
; Uses:  A1, A2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3620-3648
; Name:  Apple, MemoryMgrInternal.a:3620 (a24HMakeMoreMasters)
;---------------------------------------------------------------------------------------------------
HMakeMoreMasters:
        MOVEM.L   D0-D1/A0,-(SP)
        MOVE.W    mAllocCnt(A6),D0
        EXT.L     D0
        BGT.S     HMakeMoreMasters.count        ; the count is good
        MOVEQ     #dfltMasters,D0               ; zero or negative: use 32
HMakeMoreMasters.count:
        MOVE.L    D0,D1                         ; D1 = the loop count
        ASL.L     #2,D0                         ; 4 bytes for each
        BSR.S     MakePtrSpc                    ; its result is not used: the allocation finds the space
        SUBA.L    A1,A1                         ; no handle: a nonrelocatable block
        BSR.W     AllocBk
        BEQ.S     HMakeMoreMasters.exit         ; no space: A1 is 0
        MOVEA.L   A0,A1                         ; A0 = the data of the new block
HMakeMoreMasters.release:
        BSR.S     ReleaseMP                     ; put it on the free list
        ADDQ.L    #4,A1
        SUBQ.W    #1,D1
        BNE.S     HMakeMoreMasters.release
        SUBQ.L    #4,A1                         ; back to the last one, the head of the list
HMakeMoreMasters.exit:
        MOVE.L    A1,D0                         ; Z shows the result
        MOVEM.L   (SP)+,D0-D1/A0
        RTS

;---------------------------------------------------------------------------------------------------
; ReleaseMP                                                                                 $00B092
;
; Puts a master pointer at the head of the free list of its zone. The free master pointers are a
; list: each one holds the address of the next.
;
; In:    A1.L  the master pointer
;        A6.L  the zone
; Out:   none
; Uses:  no register
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3703-3706
;---------------------------------------------------------------------------------------------------
ReleaseMP:
        MOVE.L    hFstFree(A6),(A1)             ; the previous head is the next one
        MOVE.L    A1,hFstFree(A6)
        RTS

;---------------------------------------------------------------------------------------------------
; MakePtrSpc                                                                                $00B09C
;
; Makes free space for a nonrelocatable block, as low in the heap as possible. A nonrelocatable
; block in the middle of the heap divides the free space, thus the Memory Manager puts it near the
; start.
;
; The routine looks for a group of blocks that are free or can move. MakeSpace then moves the
; relocatable blocks of that group to other positions. If no group is good and the zone is the
; application heap, the routine makes the zone larger and tries one more time.
;
; In:    D0.L  the logical size of the block
;        A6.L  the zone
; Out:   A2.L  the header of the free block, or 0 if there is none
; Uses:  A2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3755-3946
; Name:  Apple, MemoryMgrInternal.a:3755 (a24MakePtrSpc)
;---------------------------------------------------------------------------------------------------
MakePtrSpc:
        MOVEM.L   D0-D4/A0-A1/A3-A4,-(SP)
        BSR.W     ActualS                       ; D0 = the size with the header
        MOVEA.L   A6,A4                         ; A4 = the start of the zone, always equal to A6 here
        CMPA.L    ApplZone,A6
        SEQ       D3                            ; -1 = the application heap, which can become larger
        ; Start a scan at the first block. A2 = the start of the group, D2 = its size.
MakePtrSpc.scan:
        LEA       heapData(A4),A0
        MOVEA.L   (A6),A3                       ; A3 = the last block (bkLim)
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
        ; Look at one block. A free block or a relocatable block that is not locked makes the group
        ; larger.
MakePtrSpc.block:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1                   ; size, without the tag byte
        TST.B     (A0)                          ; the tag: 0 = free, bit 7 = relocatable
        BEQ.S     MakePtrSpc.add
        BPL.S     MakePtrSpc.skip               ; nonrelocatable: the group ends
        MOVEA.L   handle24(A0),A1               ; offset of the master pointer from the zone
        ADDA.L    A6,A1
        TST.B     (A1)                          ; bit 7 of the master pointer = locked
        BMI.S     MakePtrSpc.skip               ; locked: the group ends
MakePtrSpc.add:
        ADD.L     D1,D2
        ADDA.L    D1,A0
        CMP.L     D0,D2
        BCS.S     MakePtrSpc.next               ; too small: next block
        BSR.S     MakeSpace                     ; try to clear the group
        MOVE.L    A2,D2
        BNE.S     MakePtrSpc.result             ; got the space
        ; MakeSpace did not make the space. It can call a GrowZone procedure, which can change the
        ; blocks. Thus the address in A0 is not safe.
        ; Walk again from the first block to a block after A0. Stop only at a free, nonrelocatable
        ; or locked block.
        ; The cause is in a comment of 1986: below the block that RelocRel moves, there must be a
        ; block that cannot move (MemoryMgrInternal.a:3796-3803).
        LEA       heapData(A4),A2
MakePtrSpc.walk:
        MOVE.L    (A2),D1
        AND.L     Lo3Bytes,D1
        ADDA.L    D1,A2
        TST.B     (A2)                          ; the tag
        BPL.S     MakePtrSpc.candidate          ; free or nonrelocatable: a possible start
        MOVEA.L   handle24(A2),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BPL.S     MakePtrSpc.walkNext           ; not locked: continue
MakePtrSpc.candidate:
        CMPA.L    A0,A2
        BHI.S     MakePtrSpc.restart            ; after the initial position: start here
MakePtrSpc.walkNext:
        CMPA.L    A3,A2                         ; end of the heap?
        BCS.S     MakePtrSpc.walk
MakePtrSpc.restart:
        MOVEA.L   A2,A0                         ; A0 = the new position
        SUBA.L    A2,A2                         ; no result
MakePtrSpc.result:
        MOVE.L    A2,D2
        BNE.S     MakePtrSpc.exit               ; done
        BRA.S     MakePtrSpc.newGroup
        ; The group ended. Start a new group at the next block.
MakePtrSpc.skip:
        ADDA.L    D1,A0
MakePtrSpc.newGroup:
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
MakePtrSpc.next:
        CMPA.L    A3,A0                         ; end of the heap?
        BCS.S     MakePtrSpc.block
        ; No group was good. The flag in D3 is -1 only for the first scan of the application heap.
        ; The ADDQ makes it 0, and then 1.
        ADDQ.B    #1,D3
        BNE.S     MakePtrSpc.fail               ; not the application heap, or the 2nd time: no space
        BSR.W     GrowApplZone                  ; make the heap larger
        BRA.S     MakePtrSpc.scan
MakePtrSpc.fail:
        SUBA.L    A2,A2
MakePtrSpc.exit:
        MOVEM.L   (SP)+,D0-D4/A0-A1/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; MakeSpace                                                                                 $00B122
;
; Makes one free block from a group of blocks. The routine moves each relocatable block of the group
; to a different position in the zone. If a block cannot move but is purgeable, the routine purges
; it. It stops when the free space is sufficient. The same block can move many times: see
; SafeReloc.
;
; In:    D0.L  the size that is necessary, with the header
;        A2.L  the header of the first block of the group
;        A6.L  the zone
; Out:   A2.L  the free block, or 0 if it is smaller than D0
; Uses:  A2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3982-4039
; Name:  Apple, MemoryMgrInternal.a:3982 (a24MakeSpace)
;---------------------------------------------------------------------------------------------------
MakeSpace:
        MOVEM.L   D0-D3/A0-A1/A3,-(SP)
        MOVE.L    D0,D1                         ; D1 = the necessary size
        MOVEA.L   A2,A3                         ; A3 = the current block
        MOVEQ     #0,D3                         ; D3 = the total free size
MakeSpace.loop:
        CMP.L     D1,D3
        BCC.S     MakeSpace.stop                ; sufficient
        CMPA.L    (A6),A3
        BCC.S     MakeSpace.stop                ; end of the zone
        TST.B     (A3)                          ; the tag: 0 = free, bit 7 = relocatable
        BEQ.S     MakeSpace.free                ; free: use it
        BPL.S     MakeSpace.stop                ; nonrelocatable: stop
        MOVEA.L   handle24(A3),A1
        ADDA.L    A6,A1                         ; A1 = the handle
        MOVE.B    (A1),D2                       ; D2 = the flags of the master pointer
        BMI.S     MakeSpace.stop                ; locked: stop
        BSR.S     SafeReloc
        BEQ.S     MakeSpace.free                ; it moved
        BTST      #purge,D2
        BEQ.S     MakeSpace.stop                ; not purgeable: stop
        MOVEA.L   (A1),A0
        SUBQ.L    #blkData24,A0                 ; from the data to the header
        BSR.W     PurgeBlock
        ; The block at A3 is free. Add it to the free space.
MakeSpace.free:
        MOVEA.L   A3,A0
        MOVE.L    (A0),D0
        CMPA.L    allocPtr(A6),A0               ; does the scan for free blocks start here?
        BNE.S     MakeSpace.grow
        CLR.L     allocPtr(A6)                  ; this header goes away: no start point
MakeSpace.grow:
        ADD.L     D0,D3
        ADDA.L    D0,A3
        BRA.S     MakeSpace.loop
        ; Write one header for all of the free space, also if it is too small.
MakeSpace.stop:
        AND.L     Lo3Bytes,D3
        BEQ.S     MakeSpace.test                ; no free space: no header
        MOVE.L    D3,(A2)                       ; tag 0 = a free block
MakeSpace.test:
        CMP.L     D1,D3
        BCC.S     MakeSpace.exit                ; sufficient
        SUBA.L    A2,A2                         ; too small: no result
MakeSpace.exit:
        CLR.L     allocPtr(A6)                  ; the next scan starts at the first block
        MOVEM.L   (SP)+,D0-D3/A0-A1/A3
        RTS

;---------------------------------------------------------------------------------------------------
; SafeReloc                                                                                 $00B182
;
; Moves a relocatable block to a different position while MakeSpace makes a free block below it. The
; allocation of the new block can walk through the heap and use free blocks. Thus the routine first
; gives the new free space the header of a nonrelocatable block. After the move it makes the space
; free again.
;
; There is a fault. Only the space that MakeSpace has at this time gets the header. The remaining
; space that is necessary stays free. BFindS starts at allocPtr, and can find the free space directly
; after the block that moves. MakeSpace then comes to the same block again and moves it again, until
; the block is after the new space. The number of moves is almost the necessary size / the size of the
; block. Thus a small block is the slowest.
;
; Examples, at 7.8336 MHz:
;
;   1 block of 4 bytes, _NewPtr of 294464 bytes:     24540 moves, 9.7 seconds
;   30 blocks of 100 bytes, _NewPtr of 100000 bytes: 926 moves, 0.44 seconds
;
; The fault also occurs in real programs and in the ROM itself. These times are without wait
; states for the RAM. Thus the times on an SE are longer:
;
;   BASIC 3.0, _ResrvMem, block of 938568 bytes: 2583 moves of 36 blocks, 1.67 seconds.
;   OpenIt, _NewPtr of 9728 bytes (SCSI driver):  541 moves of 2 blocks, 0.22 seconds.
;   InitCache, _NewPtr of 8652 bytes (a floppy):  481 moves of 2 blocks, 0.20 seconds.
;
; If allocPtr is 0, BFindS starts at the first block of the zone. If there is a sufficient free
; block below the group, each block then moves only one time. The flag fNoRvrAlloc of the zone has the
; same effect. The 1994 source has the same method.
;
; In:    A1.L  the handle of the block to move
;        A2.L  the header of the free space that MakeSpace makes
;        D3.L  the size of that space, 0 if there is none
;        A6.L  the zone
; Out:   D0.L  0, or memFullErr if there is no space for the block
;        Z     1 if the block moved
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:4128-4150
; Name:  Apple, MemoryMgrInternal.a:4128 (a24SafeReloc)
;---------------------------------------------------------------------------------------------------
SafeReloc:
        MOVE.L    A0,-(SP)
        MOVE.L    D3,D0
        BEQ.S     SafeReloc.move                ; no free space: no header is necessary
        MOVE.L    D3,(A2)
        ORI.L     #nRelTag,(A2)                 ; a nonrelocatable block for this time
        MOVE.L    A6,handle24(A2)               ; a nonrelocatable block has its zone here
        NEG.L     D0                            ; the space is not free for this time
        BSR.W     AdjustFree
SafeReloc.move:
        MOVEA.L   (A1),A0                       ; A0 = the data of the block
        BSR.W     GetSize                       ; D0 = its logical size
        BSR.S     RelocRel
        MOVEA.L   D0,A0                         ; keep the result
        MOVE.L    D3,D0
        BEQ.S     SafeReloc.exit
        MOVE.L    D3,(A2)                       ; tag 0: free again
        BSR.W     AdjustFree
SafeReloc.exit:
        MOVE.L    A0,D0                         ; result and flags
        MOVEA.L   (SP)+,A0
        RTS

;---------------------------------------------------------------------------------------------------
; RelocRel                                                                                  $00B1B4
;
; Moves a relocatable block: it allocates a new block, copies the data, and points the master
; pointer to the copy. SetSize also uses the routine, with a size that is larger than the initial
; one.
;
; The new block starts as nonrelocatable. After the copy, the blocks interchange their types. Then
; the routine frees the initial block as a nonrelocatable block, and the master pointer stays in
; use.
;
; In:    A1.L  the handle
;        D0.L  the logical size of the new block
;        A6.L  the zone
; Out:   D0.L  0, or memFullErr if there is no space
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:4229-4289
; Name:  Apple, MemoryMgrInternal.a:4229 (a24RelocRel)
;---------------------------------------------------------------------------------------------------
RelocRel:
        MOVEM.L   D1-D2/A0-A2,-(SP)
        MOVEA.L   A1,A2                         ; A2 = the handle
        MOVE.L    A1,GZMoveHnd                  ; for the GrowZone procedure: this handle moves
        MOVE.B    (A2),D1                       ; D1 = the flags of the master pointer
        SUBA.L    A1,A1                         ; no handle: a nonrelocatable block
        BSR.W     AllocBk
        BEQ.S     RelocRel.noSpace              ; no space
        ; The allocation can purge blocks, also this one. Then there is no data to copy, and the
        ; purge made space. The routine frees the new block again.
        TST.L     (A2)
        BEQ.S     RelocRel.free                 ; purged
        MOVEA.L   A0,A1                         ; A1 = the new data
        MOVEA.L   (A2),A0                       ; A0 = the initial data
        BSR.W     GetSize                       ; D0 = the initial logical size: copy only this
        BSR.W     HBlockMove                    ; BlockMove, all registers stay
        ; Interchange the high 4 bits of the tag bytes, which hold the block type. The low 4 bits
        ; are the size correction and do not change.
        SUBQ.L    #blkData24,A0                 ; the initial header
        SUBQ.L    #blkData24,A1                 ; the new header
        MOVEQ     #-$10,D0                      ; mask $F0
        AND.B     (A0),D0
        EOR.B     D0,(A0)                       ; clear the type of the initial block
        MOVEQ     #-$10,D2
        AND.B     (A1),D2
        EOR.B     D2,(A1)                       ; clear the type of the new block
        OR.B      D0,(A1)                       ; new block: relocatable
        OR.B      D2,(A0)                       ; initial block: nonrelocatable
        ADDQ.L    #handle24,A0
        ADDQ.L    #handle24,A1
        MOVE.L    (A0),(A1)+                    ; offset of the master pointer. A1 = the new data
        MOVE.L    A1,(A2)                       ; the handle points to the copy
        MOVE.B    D1,(A2)                       ; with its initial flags
        MOVE.L    A6,(A0)+                      ; a nonrelocatable block has its zone here. A0 = the initial data
RelocRel.free:
        BSR.S     FreeBk                        ; the initial block, or the new one after a purge
        MOVEQ     #0,D0
RelocRel.exit:
        CLR.L     GZMoveHnd                     ; no handle moves
        MOVEM.L   (SP)+,D1-D2/A0-A2
        RTS
RelocRel.noSpace:
        MOVE.B    D1,(A2)                       ; put the flags back
        MOVEQ     #-$6C,D0                      ; memFullErr
        BRA.S     RelocRel.exit

;---------------------------------------------------------------------------------------------------
; FreeBk                                                                                    $00B20C
;
; Makes a block free. If the block is relocatable, its master pointer goes back to the free list of
; the zone. If the block is free before the call, the routine changes nothing.
;
; In:    A0.L  the data of the block
;        A6.L  the zone
; Out:   none
; Uses:  no register
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:4371-4390
; Name:  Apple, MemoryMgrInternal.a:4371 (a24FreeBk)
;---------------------------------------------------------------------------------------------------
FreeBk:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        SUBQ.L    #blkData24,A0                 ; the header
        MOVE.L    (A0),D0
        MOVE.L    D0,D1
        AND.L     Lo3Bytes,D0                   ; D0 = the size
        EOR.L     D0,D1                         ; D1 = the tag byte only
        BEQ.S     FreeBk.exit                   ; tag 0: it is free
        BPL.S     FreeBk.free                   ; nonrelocatable: no master pointer
        MOVEA.L   handle24(A0),A1
        ADDA.L    A6,A1                         ; A1 = the handle
        BSR.W     ReleaseMP
FreeBk.free:
        BSR.W     MakeBkF                       ; write the header with tag 0
        BSR.W     AdjustFree                    ; D0 more free bytes
FreeBk.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; StdGZ                                                                                     $00B238
;
; The standard GrowZone function. InitZone puts its address in each zone, and the Memory Manager
; calls it when the zone has no space. Its purpose is to call the GrowZone procedure of the user
; only when that is really necessary.
;
; A request is critical if no handle moves, or if the handle that moves is the one that the caller
; wants to make larger. For a critical request the routine first tries _ResrvMem. If that gives no
; space, it goes to the procedure of the user. For others it returns 0, if FGZAlways is 0.
;
; In:    4(SP).L  the number of bytes that the zone needs
;        A6.L  the zone
; Out:   8(SP).L  the number of bytes that the function made free, 0 if none. CallGZProc puts 0
;        there before the call.
;        The routine removes the argument.
; Uses:  D0, D2-D5, A1, A2, and what the GrowZone procedure of the user changes. CallGZProc keeps
;        the registers, but D2.
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:4437-4477
;---------------------------------------------------------------------------------------------------
StdGZ:
        MOVEA.L   (SP)+,A1                      ; the return address
        LEA       GZRootHnd,A2
        MOVEM.L   (A2),D3-D5                    ; D3 = GZRootHnd, D4 = GZRootPtr, D5 = GZMoveHnd
        TST.L     D5
        BEQ.S     StdGZ.critical                ; no handle moves: critical
        CMP.L     D3,D5                         ; is it the handle that grows?
        BNE.S     StdGZ.other                   ; no: not critical
        ; A critical request. Bit 3 of the zone flags (FNGZResrv in Apple's source) goes directly to
        ; the user.
StdGZ.critical:
        BTST      #3,flags(A6)
        BNE.S     StdGZ.user                    ; go directly to the user
        MOVE.L    (SP),D0                       ; the size
        ; _ResrvMem can move blocks and thus call this function again. GZRootHnd is 0 then, and
        ; GZMoveHnd is not: the inner call is not critical.
        ; Thus the function does not call itself without end.
        CLR.L     (A2)+                         ; GZRootHnd
        CLR.L     (A2)+                         ; GZRootPtr
        CLR.L     (A2)+                         ; GZMoveHnd
        MOVE.L    TheZone,-(SP)
        MOVE.L    A6,TheZone                    ; the trap uses this zone
        _ResrvMem
        MOVE.L    (SP)+,TheZone
        MOVEM.L   D3-D5,-(A2)                   ; put the three variables back
        TST.L     D0
        BMI.S     StdGZ.user                    ; no space: ask the user
        MOVE.L    (SP)+,(SP)                    ; success: the result is the size from the request
        JMP       (A1)
StdGZ.other:
        BTST      #2,flags(A6)                  ; FGZAlways in Apple's source
        BNE.S     StdGZ.user                    ; ask the user for each request
StdGZ.zero:
        ADDQ.W    #4,SP                         ; remove the argument, the result stays 0
        JMP       (A1)
StdGZ.user:
        MOVE.L    gzProc(A6),D2
        BEQ.S     StdGZ.zero                    ; the user has no procedure
        MOVE.L    A1,-(SP)                      ; it returns to the Memory Manager
        MOVE.L    D2,-(SP)
        RTS                                     ; go to the procedure

;---------------------------------------------------------------------------------------------------
; BlockMove                                                                                 $00B28C
;
; The trap _BlockMove: copies a block of memory. The source and the destination can overlap. The
; Memory Manager also moves its blocks with this routine. The code is long because it is made for
; speed. It has a different loop for each alignment and each direction, and it jumps into rows of
; MOVE instructions.
;
;  1. Direction. If the destination is below the source, the copy starts at the first byte. If not,
;  it starts at the end. This is always correct for blocks that overlap. The code does not examine
;  if they overlap.
;  2. Alignment. If one address is odd and the other is even, the 68000 can copy only bytes. If the
;  two are odd, the routine copies one byte first, and then the two are even.
;  3. Size. Groups of 48 bytes go through 12 registers with MOVEM. Smaller groups of 32 bytes go
;  through 8 MOVE.L instructions. The last 0 to 31 bytes have a table of branches with one entry for
;  each number of bytes.
;
; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the number of bytes. If it is 0 or negative, the routine does not copy.
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1
; Map:   BLOCKMOVE and BLOCK2, and MEMMGREND, the end label of the module before
;---------------------------------------------------------------------------------------------------
BlockMove:
MEMMGREND:
BLOCK2:
        TST.L     D0
        BLE.S     BMDone                        ; no bytes to copy
        ; The high byte of an address can hold flags, for example from a master pointer. The compare
        ; uses 24 bits only.
        MOVE.L    A0,D2
        AND.L     Lo3Bytes,D2
        MOVE.L    A1,D1
        AND.L     Lo3Bytes,D1
        SUB.L     D2,D1                         ; D1 = destination - source
        BLT.S     BlockMove.parity              ; the destination is below: copy up
        ADDA.L    D0,A0                         ; copy down: start after the last byte
        ADDA.L    D0,A1
BlockMove.parity:
        LSR.W     #1,D1                         ; bit 0: is only one address odd? The sign in bit 31 stays
        BCC.S     BlockMove.words               ; no: copy words and longwords
        TST.L     D1
        BPL.S     BlockMove.downBytes           ; plus: copy down
        ; Copy up in bytes, 8 in each loop.
BlockMove.upBytes:
        SUBQ.L    #8,D0
        BLE.S     BlockMove.upLastBytes         ; the last 1 to 8 bytes
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        BRA.S     BlockMove.upBytes
BlockMove.upLastBytes:
        NEG.W     D0                            ; D0 = the number of instructions to skip, 0 to 7
        ADD.W     D0,D0                         ; 2 bytes of code for each
BMUpByteJump:
        JMP       BMUpByte8(PC,D0.W)
BMUpByte8:
        MOVE.B    (A0)+,(A1)+
BMUpByte7:
        MOVE.B    (A0)+,(A1)+
BMUpByte6:
        MOVE.B    (A0)+,(A1)+
BMUpByte5:
        MOVE.B    (A0)+,(A1)+
BMUpByte4:
        MOVE.B    (A0)+,(A1)+
BMUpByte3:
        MOVE.B    (A0)+,(A1)+
BMUpByte2:
        MOVE.B    (A0)+,(A1)+
BMUpByte1:
        MOVE.B    (A0)+,(A1)+
BMDone:
        MOVEQ     #0,D0                         ; noErr
        RTS
        ; Copy down in bytes, 8 in each loop.
BlockMove.downBytes:
        SUBQ.L    #8,D0
        BLE.S     BlockMove.downLastBytes       ; the last 1 to 8 bytes
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        BRA.S     BlockMove.downBytes
BlockMove.downLastBytes:
        NEG.W     D0
        ADD.W     D0,D0
BMDownByteJump:
        JMP       BMDownByte8(PC,D0.W)
BMDownByte8:
        MOVE.B    -(A0),-(A1)
BMDownByte7:
        MOVE.B    -(A0),-(A1)
BMDownByte6:
        MOVE.B    -(A0),-(A1)
BMDownByte5:
        MOVE.B    -(A0),-(A1)
BMDownByte4:
        MOVE.B    -(A0),-(A1)
BMDownByte3:
        MOVE.B    -(A0),-(A1)
BMDownByte2:
        MOVE.B    -(A0),-(A1)
BMDownByte1:
        MOVE.B    -(A0),-(A1)
BMDownDone:
        MOVEQ     #0,D0                         ; noErr
        RTS
        ; The two addresses are both even or both odd.
BlockMove.words:
        MOVE.W    A0,D2                         ; bit 0 = the two are odd
        TST.L     D1
        BPL.W     BlockMove.down                ; plus: copy down
        ; Copy up in longwords.
        LSR.W     #1,D2
        BCC.S     BlockMove.upEven              ; even
        MOVE.B    (A0)+,(A1)+                   ; odd: after one byte, the two are even
        SUBQ.L    #1,D0
BlockMove.upEven:
        SUBI.L    #$20,D0                       ; from here D0 = the bytes left - 32
        BMI.S     BlockMove.upTail              ; less than 32 bytes
        CMPI.L    #$A0,D0                       ; is a MOVEM loop faster?
        BLT.S     BlockMove.up32                ; less than 192 bytes: no
        ; Copy up with MOVEM, 48 bytes in each loop. MOVEM to memory has no (A1)+ mode. Thus the
        ; loop writes down from the end of each group with -(A1). Then it adds 96 to go to the end
        ; of the next group.
        MOVEM.L   D3-D7/A2-A6,-(SP)
        SUBI.L    #$30,D0
        ADDA.W    #$30,A1                       ; the end of the first group
BlockMove.upGroup:
        MOVEM.L   (A0)+,D1-D7/A2-A6             ; 12 registers
        MOVEM.L   D1-D7/A2-A6,-(A1)
        ADDA.W    #$60,A1                       ; to the end of the next group
        SUBI.L    #$30,D0
        BGT.S     BlockMove.upGroup
        SUBA.W    #$30,A1                       ; back to the first byte that is not copied
        ADDI.W    #$30,D0                       ; 1 to 48, for a minimum of 33 bytes left
        MOVEM.L   (SP)+,D3-D7/A2-A6
BlockMove.up32:
        MOVE.L    (A0)+,(A1)+                   ; 8 longwords
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        SUBI.W    #$20,D0
        BGE.S     BlockMove.up32                ; there are 32 bytes or more
        ; D0 = the bytes left - 32, from -32 to -1. The table has 32 branches of 2 bytes and ends at
        ; .up30. Thus the jump goes back from the end of the table. Entry n copies n bytes.
BlockMove.upTail:
        ADD.W     D0,D0
BMUpJump:
        JMP       BlockMove.up30(PC,D0.W)
BlockMove.up28:
        MOVE.L    (A0)+,(A1)+                   ; 28 bytes left
BlockMove.up24:
        MOVE.L    (A0)+,(A1)+                   ; 24 bytes left
BlockMove.up20:
        MOVE.L    (A0)+,(A1)+                   ; 20 bytes left
BlockMove.up16:
        MOVE.L    (A0)+,(A1)+                   ; 16 bytes left
BlockMove.up12:
        MOVE.L    (A0)+,(A1)+                   ; 12 bytes left
BlockMove.up8:
        MOVE.L    (A0)+,(A1)+                   ; 8 bytes left
BlockMove.up4:
        MOVE.L    (A0)+,(A1)+                   ; 4 bytes left
BlockMove.up0:
        MOVEQ     #0,D0                         ; no bytes left
        RTS
BMUpLeft0:
        BRA.S     BlockMove.up0
BMUpLeft1:
        BRA.S     BlockMove.up1
BMUpLeft2:
        BRA.S     BlockMove.up2
BMUpLeft3:
        BRA.S     BlockMove.up3
BMUpLeft4:
        BRA.S     BlockMove.up4
BMUpLeft5:
        BRA.S     BlockMove.up5
BMUpLeft6:
        BRA.S     BlockMove.up6
BMUpLeft7:
        BRA.S     BlockMove.up7
BMUpLeft8:
        BRA.S     BlockMove.up8
BMUpLeft9:
        BRA.S     BlockMove.up9
BMUpLeft10:
        BRA.S     BlockMove.up10
BMUpLeft11:
        BRA.S     BlockMove.up11
BMUpLeft12:
        BRA.S     BlockMove.up12
BMUpLeft13:
        BRA.S     BlockMove.up13
BMUpLeft14:
        BRA.S     BlockMove.up14
BMUpLeft15:
        BRA.S     BlockMove.up15
BMUpLeft16:
        BRA.S     BlockMove.up16
BMUpLeft17:
        BRA.S     BlockMove.up17
BMUpLeft18:
        BRA.S     BlockMove.up18
BMUpLeft19:
        BRA.S     BlockMove.up19
BMUpLeft20:
        BRA.S     BlockMove.up20
BMUpLeft21:
        BRA.S     BlockMove.up21
BMUpLeft22:
        BRA.S     BlockMove.up22
BMUpLeft23:
        BRA.S     BlockMove.up23
BMUpLeft24:
        BRA.S     BlockMove.up24
BMUpLeft25:
        BRA.S     BlockMove.up25
BMUpLeft26:
        BRA.S     BlockMove.up26
BMUpLeft27:
        BRA.S     BlockMove.up27
BMUpLeft28:
        BRA.S     BlockMove.up28
BMUpLeft29:
        BRA.S     BlockMove.up29
BMUpLeft30:
        BRA.S     BlockMove.up30
BMUpLeft31:
        BRA.S     BlockMove.up31
BlockMove.up30:
        MOVE.L    (A0)+,(A1)+
BlockMove.up26:
        MOVE.L    (A0)+,(A1)+
BlockMove.up22:
        MOVE.L    (A0)+,(A1)+
BlockMove.up18:
        MOVE.L    (A0)+,(A1)+
BlockMove.up14:
        MOVE.L    (A0)+,(A1)+
BlockMove.up10:
        MOVE.L    (A0)+,(A1)+
BlockMove.up6:
        MOVE.L    (A0)+,(A1)+
BlockMove.up2:
        MOVE.W    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
BlockMove.up31:
        MOVE.L    (A0)+,(A1)+
BlockMove.up27:
        MOVE.L    (A0)+,(A1)+
BlockMove.up23:
        MOVE.L    (A0)+,(A1)+
BlockMove.up19:
        MOVE.L    (A0)+,(A1)+
BlockMove.up15:
        MOVE.L    (A0)+,(A1)+
BlockMove.up11:
        MOVE.L    (A0)+,(A1)+
BlockMove.up7:
        MOVE.L    (A0)+,(A1)+
BlockMove.up3:
        MOVE.W    (A0)+,(A1)+
BlockMove.up1:
        MOVE.B    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
BlockMove.up29:
        MOVE.L    (A0)+,(A1)+
BlockMove.up25:
        MOVE.L    (A0)+,(A1)+
BlockMove.up21:
        MOVE.L    (A0)+,(A1)+
BlockMove.up17:
        MOVE.L    (A0)+,(A1)+
BlockMove.up13:
        MOVE.L    (A0)+,(A1)+
BlockMove.up9:
        MOVE.L    (A0)+,(A1)+
BlockMove.up5:
        MOVE.L    (A0)+,(A1)+
        MOVE.B    (A0)+,(A1)+
        MOVEQ     #0,D0
        RTS
        ; Copy down in longwords. The code is the mirror of the code above.
BlockMove.down:
        LSR.W     #1,D2                         ; bit 0 = the two are odd
        BCC.S     BlockMove.downEven            ; even
        MOVE.B    -(A0),-(A1)                   ; odd: after one byte, the two are even
        SUBQ.L    #1,D0
BlockMove.downEven:
        SUBI.L    #$20,D0                       ; from here D0 = the bytes left - 32
        BMI.S     BlockMove.downTail            ; less than 32 bytes
        CMPI.L    #$A0,D0
        BLT.S     BlockMove.down32              ; less than 192 bytes: no MOVEM
        ; Copy down with MOVEM, 48 bytes in each loop. Here the read has the problem: there is no
        ; MOVEM from -(A0).
        MOVEM.L   D3-D7/A2-A6,-(SP)
        SUBI.L    #$30,D0
        SUBA.W    #$30,A0                       ; the start of the last group
BlockMove.downGroup:
        MOVEM.L   (A0)+,D1-D7/A2-A6             ; 12 registers
        MOVEM.L   D1-D7/A2-A6,-(A1)
        SUBA.W    #$60,A0                       ; back to the start of the group below
        SUBI.L    #$30,D0
        BGT.S     BlockMove.downGroup
        ADDA.W    #$30,A0                       ; after the last byte that is not copied
        ADDI.W    #$30,D0                       ; 1 to 48, for a minimum of 33 bytes left
        MOVEM.L   (SP)+,D3-D7/A2-A6
BlockMove.down32:
        MOVE.L    -(A0),-(A1)                   ; 8 longwords
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        MOVE.L    -(A0),-(A1)
        SUBI.W    #$20,D0
        BGE.S     BlockMove.down32              ; there are 32 bytes or more
        ; The same jump back from the end of the table.
BlockMove.downTail:
        ADD.W     D0,D0
BMDownJump:
        JMP       BlockMove.down30(PC,D0.W)
BlockMove.down28:
        MOVE.L    -(A0),-(A1)                   ; 28 bytes left
BlockMove.down24:
        MOVE.L    -(A0),-(A1)                   ; 24 bytes left
BlockMove.down20:
        MOVE.L    -(A0),-(A1)                   ; 20 bytes left
BlockMove.down16:
        MOVE.L    -(A0),-(A1)                   ; 16 bytes left
BlockMove.down12:
        MOVE.L    -(A0),-(A1)                   ; 12 bytes left
BlockMove.down8:
        MOVE.L    -(A0),-(A1)                   ; 8 bytes left
BlockMove.down4:
        MOVE.L    -(A0),-(A1)                   ; 4 bytes left
BlockMove.down0:
        MOVEQ     #0,D0                         ; no bytes left
        RTS
BMDownLeft0:
        BRA.S     BlockMove.down0
BMDownLeft1:
        BRA.S     BlockMove.down1
BMDownLeft2:
        BRA.S     BlockMove.down2
BMDownLeft3:
        BRA.S     BlockMove.down3
BMDownLeft4:
        BRA.S     BlockMove.down4
BMDownLeft5:
        BRA.S     BlockMove.down5
BMDownLeft6:
        BRA.S     BlockMove.down6
BMDownLeft7:
        BRA.S     BlockMove.down7
BMDownLeft8:
        BRA.S     BlockMove.down8
BMDownLeft9:
        BRA.S     BlockMove.down9
BMDownLeft10:
        BRA.S     BlockMove.down10
BMDownLeft11:
        BRA.S     BlockMove.down11
BMDownLeft12:
        BRA.S     BlockMove.down12
BMDownLeft13:
        BRA.S     BlockMove.down13
BMDownLeft14:
        BRA.S     BlockMove.down14
BMDownLeft15:
        BRA.S     BlockMove.down15
BMDownLeft16:
        BRA.S     BlockMove.down16
BMDownLeft17:
        BRA.S     BlockMove.down17
BMDownLeft18:
        BRA.S     BlockMove.down18
BMDownLeft19:
        BRA.S     BlockMove.down19
BMDownLeft20:
        BRA.S     BlockMove.down20
BMDownLeft21:
        BRA.S     BlockMove.down21
BMDownLeft22:
        BRA.S     BlockMove.down22
BMDownLeft23:
        BRA.S     BlockMove.down23
BMDownLeft24:
        BRA.S     BlockMove.down24
BMDownLeft25:
        BRA.S     BlockMove.down25
BMDownLeft26:
        BRA.S     BlockMove.down26
BMDownLeft27:
        BRA.S     BlockMove.down27
BMDownLeft28:
        BRA.S     BlockMove.down28
BMDownLeft29:
        BRA.S     BlockMove.down29
BMDownLeft30:
        BRA.S     BlockMove.down30
BMDownLeft31:
        BRA.S     BlockMove.down31
BlockMove.down30:
        MOVE.L    -(A0),-(A1)
BlockMove.down26:
        MOVE.L    -(A0),-(A1)
BlockMove.down22:
        MOVE.L    -(A0),-(A1)
BlockMove.down18:
        MOVE.L    -(A0),-(A1)
BlockMove.down14:
        MOVE.L    -(A0),-(A1)
BlockMove.down10:
        MOVE.L    -(A0),-(A1)
BlockMove.down6:
        MOVE.L    -(A0),-(A1)
BlockMove.down2:
        MOVE.W    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
BlockMove.down31:
        MOVE.L    -(A0),-(A1)
BlockMove.down27:
        MOVE.L    -(A0),-(A1)
BlockMove.down23:
        MOVE.L    -(A0),-(A1)
BlockMove.down19:
        MOVE.L    -(A0),-(A1)
BlockMove.down15:
        MOVE.L    -(A0),-(A1)
BlockMove.down11:
        MOVE.L    -(A0),-(A1)
BlockMove.down7:
        MOVE.L    -(A0),-(A1)
BlockMove.down3:
        MOVE.W    -(A0),-(A1)
BlockMove.down1:
        MOVE.B    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
BlockMove.down29:
        MOVE.L    -(A0),-(A1)
BlockMove.down25:
        MOVE.L    -(A0),-(A1)
BlockMove.down21:
        MOVE.L    -(A0),-(A1)
BlockMove.down17:
        MOVE.L    -(A0),-(A1)
BlockMove.down13:
        MOVE.L    -(A0),-(A1)
BlockMove.down9:
        MOVE.L    -(A0),-(A1)
BlockMove.down5:
        MOVE.L    -(A0),-(A1)
        MOVE.B    -(A0),-(A1)
        MOVEQ     #0,D0
        RTS
