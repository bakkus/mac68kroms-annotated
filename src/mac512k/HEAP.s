; HEAP.s
; Memory Manager
; $002AB0-$0034AE

; The Memory Manager gives blocks of RAM to programs and to the rest of the ROM.
; Callers reach it through traps. BlockMove, at the end of this file, copies bytes
; for all of them.
;
; HEAPS. A zone is a stretch of RAM with a 52-byte header. InitZone clears it as
; 13 longs, then fills the fields this file uses. The blocks follow the header
; with no gap, through a last block of 12 bytes that has no caller data. That
; last block is bkLim, and it is not part of the free total.
;
;     0      bkLim. The last block.
;     4      purgePtr. Where a purge scan starts. InitZone stores the first block.
;     8      hFstFree. The first free master pointer, or 0. InitZone leaves 0.
;     $C     zcbFree. The sum of the physical sizes of the free blocks, headers
;            included.
;     $10    gzProc. The grow-zone procedure, or 0.
;     $14    mAllocCnt. A word: how many master pointers sit in one block of them.
;     $16    flags. A word. The bits below are in its high byte, which is the byte
;            TST.B and BTST.B read.
;            Bit 7: a relocatable block is taken from the high end of a free block.
;            Bit 6, fNSelPurge: purge from the first block to the end.
;            Bit 5, fNoRvrAlloc: the next search starts at the first block.
;            Bit 4, fNSelCompct: compact by moving blocks on the first pass.
;     $18    16 bytes. InitZone clears them. They stay 0.
;     $28    purgeProc. Called with the handle before a purge, or 0 to skip.
;     $2C    a long. InitZone clears it. It stays 0.
;     $30    allocPtr. The free block where the next search starts.
;     $34    heapData. The first block.
;
; The system zone is the first one. InitMemMgr builds it from $B00 to $4B00.
; The application zone starts just after it, at $1800 bytes, and grows toward
; ApplLimit. The stack stays above that limit. A trap that allocates uses
; TheZone, unless bit 10 of the trap word selects SysZone.
;
; BLOCKS. A block header has 8 bytes. A pointer addresses the bytes after it.
;
;     byte 0      bits 7-6: 0 free, 1 nonrelocatable, 2 relocatable. AllocBK
;                 rotates that type in, giving a tag of 0, $40 or $80.
;                 bits 3-0: the size correction, bytes at the end that are
;                 outside the logical size. Bits 5-4 are left 0.
;     bytes 1-3   the physical size, header included. Mask it with Lo3Bytes.
;     bytes 4-7   nonrelocatable: the zone.
;                 relocatable: the master pointer's offset from the zone.
;                 The zone of a relocatable block is the master pointer minus
;                 that offset.
;
; The smallest physical block, and the sentinel, are 12 bytes. A logical size
; becomes a physical size by adding 8, adding 1, clearing the low bit, and
; raising the result to 12 if it is still smaller.
;
; HANDLES. A master pointer holds the address of a relocatable block. A handle
; is the address of the master pointer. The high byte is flags. This file sets
; bit 7 when the block is locked and bit 6 when it is purgeable. A move saves
; that byte, writes the new address, and puts the byte back, so every other
; flag bit stays. The low 3 bytes are the data address, or 0 when the handle is
; empty. Lo3Bytes removes the flag byte. Free master pointers are a list through
; the pointer itself, headed by hFstFree. A new one is 0, so its flags start clear.
;
; HOW A TRAP WORKS. The dispatcher leaves the trap word in D1 and has already
; consumed bit 8, which means A0 is a result. Bit 10 selects the system heap.
; Bit 9 asks NewPtr and NewHandle to clear the new block. MMPrologue,
; MMPPrologue and MMHPrologue save D3-D7 and A2-A6 and leave the zone in A6.
; Internal routines use A6 as the zone. MMEpilogue puts those registers back.
; The result stays in D0, and the dispatcher tests D0.W.
;
; HOW A BLOCK GETS ITS SPACE. AllocBK makes every block. BFindS looks for a free
; block. BKCompacts compacts, and for the application zone can grow it, purge,
; and call gzProc, stopping when a free block is large enough or the procedure
; returns 0. A nonrelocatable block is taken from the low end. MakePtrSpc first
; opens a gap for it as low in the zone as it can.
;
; GZRootHnd, GZRootPtr and GZMoveHnd are written around a grow and a move, for
; the grow-zone procedure. A purge walks the blocks by their flags.
;
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source is a later Memory Manager:
;        it stores MemErr, and it checks the zone.

; The first seven words are copied to Lo3Bytes: the mask $00FFFFFF, MinStack
; $400, DefltStack $2000, and MMDefFlags 0. The copy stops on the high word of
; the start address, and A0 is left on the InitZone record that remains:
; start $B00, limit $4B00, 32 master pointers, and no grow-zone procedure.
InitMemMgr_Data:
        DC.W      $00FF,$FFFF,$0000,$0400,$0000,$2000,$0000,$0000
        DC.W      $0B00,$0000,$4B00,$0020,$0000,$0000
;---------------------------------------------------------------------------------------------------
; InitMemMgr                                                                                $002ACC

; Copies seven words onto Lo3Bytes and builds the system zone from the record that
; follows those words. A0 is left on that record, so _InitZone reads it in place.
; The zone runs from $B00 to $4B00, with 32 master pointers and no grow-zone
; procedure. TheZone is then stored in SysZone.

; In:    none
; Out:   D0.L  0
;        SysZone, TheZone  the new system zone
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
InitMemMgr:
        LEA       InitMemMgr_Data(PC),A0
        LEA       Lo3Bytes,A1
        MOVEQ     #6,D0  ; seven words, the last of them MMDefFlags
COPY_ZONE_PARAMS:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,COPY_ZONE_PARAMS
        _InitZone
        MOVE.L    TheZone,SysZone
        RTS
;---------------------------------------------------------------------------------------------------
; SetAppBase                                                                                $002AE6

; The trap _SetApplBase. The dispatch slot is $A057, the same index as $A857.
; A0 is the requested start of the application heap.
; The new system-zone sentinel is 12 bytes before that. When the sentinel is
; above bkLim, ZoneAdjustEnd extends the system zone so the old sentinel becomes
; a free block. The system zone is left alone when the sentinel is not above
; bkLim. InitApplZone then makes the application heap.

; In:    A0.L  the new start of the application heap
; Out:   D0.L  0
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
SetAppBase:
        MOVEM.L   D3/A2-A6,-(SP)
        MOVEA.L   SysZone,A6
        SUBA.W    #$000C,A0  ; the new sentinel is 12 bytes before the requested base
        CMPA.L    bkLim(A6),A0
        BLS.S     SETAPPBASE_SKIP
        JSR       ZoneAdjustEnd(PC)
SETAPPBASE_SKIP:
        BSR.S     InitApplZone
        MOVEM.L   (SP)+,D3/A2-A6
        RTS
;---------------------------------------------------------------------------------------------------
; InitApplZone                                                                              $002B02

; The trap _InitApplZone ($A02C). Calls _RsrcZoneInit, then makes an empty
; application heap of $1800 bytes directly after the system zone's sentinel.
; ApplLimit becomes BufPtr minus DefltStack. The $1800 zone is shortened when
; it would pass the lower of ApplLimit and SP minus MinStack. The InitZone
; record is built on the stack from its last field: no grow-zone procedure,
; 64 master pointers, the limit, then the start. HeapEnd is the new bkLim and
; ApplZone is TheZone.

; In:    SysZone  the system heap
; Out:   D0.L  0
;        ApplZone, TheZone, HeapEnd, ApplLimit  the new heap
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
InitApplZone:
        MOVE.L    A6,-(SP)
        _RsrcZoneInit
        CLR.L     ApplZone
        JSR       ToMaxLimit(PC)
        MOVE.L    D2,ApplLimit
        MOVEA.L   SysZone,A6
        MOVEA.L   bkLim(A6),A0
        LEA       minFree24(A0),A0
        MOVEA.L   A0,A1
        ADDA.W    #$1800,A1  ; the first application heap is 6K
        CMPA.L    D1,A1
        BCS.S     SETAPPBASE_OK
        MOVEA.L   D1,A1
SETAPPBASE_OK:
        CLR.L     -(SP)  ; pGrowZone: no procedure
        MOVE.W    #$0040,-(SP)  ; cMoreMasters: 64
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   SP,A0
        _InitZone
        ADDA.W    #$000E,SP
        MOVEA.L   TheZone,A6
        MOVE.L    bkLim(A6),HeapEnd
        MOVE.L    A6,ApplZone
        MOVEQ     #0,D0
        MOVEA.L   (SP)+,A6
        RTS
;---------------------------------------------------------------------------------------------------
; InitZone                                                                                  $002B4C

; The trap _InitZone ($A019). Makes a heap in the given range and selects it
; as TheZone. The header is 52 bytes, cleared as 13 longs. One free block fills
; the range, and a 12-byte sentinel with no data is placed at the end. bkLim
; points at that sentinel. purgePtr is the first block. hFstFree is left 0.
; zcbFree is every byte between the header and the sentinel. gzProc, mAllocCnt
; and the flags (MMDefFlags) are stored, then the first master-pointer block
; is allocated. The 16 bytes at offset $18, and the long at $2C, stay 0.

; In:    A0.L  startPtr.L, limitPtr.L, cMoreMasters.W, pGrowZone.L
; Out:   D0.L  0
;        TheZone  the new zone
; Uses:  D0, D1, A0-A3, A6
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
InitZone:
        MOVEM.L   A2-A3/A6,-(SP)
        MOVEA.L   A0,A1
        MOVEA.L   (A1)+,A6
        MOVE.L    A6,TheZone
        MOVEA.L   A6,A0
        MOVEA.L   A6,A2
        MOVEQ     #12,D1  ; DBF runs 13 times: the 52-byte header
INITZONE_LOOP:
        CLR.L     (A0)+
        DBF       D1,INITZONE_LOOP
        MOVEA.L   (A1)+,A3
        MOVEQ     #12,D1  ; the sentinel is 12 bytes
        SUBA.L    D1,A3
        MOVE.L    D1,(A3)  ; a free block of 12 bytes
        MOVE.L    A3,(A2)+  ; bkLim
        MOVE.L    A0,(A2)+  ; purgePtr, the first block
        ADDQ.W    #4,A2  ; hFstFree stays 0
        SUBA.L    A0,A3
        MOVE.L    A3,D0
        MOVE.L    D0,(A2)+  ; zcbFree
        MOVE.W    (A1)+,D1  ; cMoreMasters
        MOVE.L    (A1)+,(A2)+  ; gzProc
        MOVE.W    D1,(A2)+  ; mAllocCnt
        MOVE.W    MMDefFlags,(A2)+  ; flags
        JSR       MakeBKF(PC)
        JSR       HMakeMoreMasters(PC)
        MOVEQ     #0,D0
        MOVEM.L   (SP)+,A2-A3/A6
        RTS
;---------------------------------------------------------------------------------------------------
; GetZone                                                                                   $002B92

; The trap _GetZone ($A11A). Returns TheZone in A0.

; In:    none
; Out:   A0.L  TheZone
;        D0.L  0
; Uses:  none
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
GetZone:
        MOVEA.L   TheZone,A0
        BRA.S     INITZONE_EXIT
;---------------------------------------------------------------------------------------------------
; SetZone                                                                                   $002B98

; The trap _SetZone ($A01B). Stores A0 in TheZone. The address is not examined.

; In:    A0.L  the zone
; Out:   D0.L  0
; Uses:  none
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
SetZone:
        MOVE.L    A0,TheZone
INITZONE_EXIT:
        MOVEQ     #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; CompactMem                                                                                $002BA0

; The trap _CompactMem ($A04C). Sets fNSelCompct so CompactHp slides unlocked
; relocatable blocks down on its first pass, then restores the flag byte.
; D0 comes back as the largest free physical size minus 8, or 0 when the zone
; has no free block. A0 is that free block past its header when one is at least
; the requested size, and 0 when none is. Bit 8 of the trap word is clear, so
; the dispatcher returns the caller's A0. A0 here is for a caller inside the ROM.

; In:    D0.L  the size wanted
;        D1.W  the trap word. Bit 10 selects SysZone.
; Out:   D0.L  the largest logical free size, or 0
;        A0.L  the free block past its header, or 0
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
CompactMem:
        JSR       MMPrologue(PC)
        JSR       Actuals(PC)
        LEA       flags(A6),A1
        MOVE.B    (A1),D2
        BSET.B    #4,(A1)  ; fNSelCompct: move on the first pass
        JSR       CompactHp(PC)
        MOVE.B    D2,(A1)
        MOVE.L    D1,D0
        BEQ.S     PURGEMEM_ERR
        SUBQ.L    #8,D0
        MOVE.L    A0,D1
        BEQ.S     PURGEMEM_ERR
        BRA.S     PURGEMEM_EXIT_2
;---------------------------------------------------------------------------------------------------
; PurgeMem                                                                                  $002BC4

; The trap _PurgeMem ($A04D). Purges until a free block can hold the request,
; then compacts. A0 is 0 when that still fails, and D0 is -108 (memFullErr).
; On success D0 is 0 and A0 is the free block past its header. The ADDQ that
; steps past the header is what the trap's condition codes would see; the
; dispatcher tests D0.W before the caller does.

; In:    D0.L  the size wanted
;        D1.W  the trap word. Bit 10 selects SysZone.
; Out:   D0.L  0, or memFullErr
;        A0.L  the free block past its header, or 0
; Uses:  D1, D2, A1-A4
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
PurgeMem:
        JSR       MMPrologue(PC)
        JSR       Actuals(PC)
        JSR       PurgeHeap(PC)
PURGEMEM_CONT:
        MOVE.L    A0,D0
        BNE.S     PURGEMEM_EXIT
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     PURGEMEM_ERR
PURGEMEM_EXIT:
        MOVEQ     #0,D0
PURGEMEM_EXIT_2:
        ADDQ.L    #8,A0
PURGEMEM_ERR:
        JMP       MMEpilogue(PC)
;---------------------------------------------------------------------------------------------------
; FreeMem                                                                                   $002BE0

; The trap _FreeMem ($A01C). Returns zcbFree, the free bytes already counted.
; The blocks stay where they are.

; In:    D1.W  the trap word. Bit 10 selects SysZone.
; Out:   D0.L  zcbFree
; Uses:  none
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
FreeMem:
        JSR       MMPrologue(PC)
        MOVE.L    zcbFree(A6),D0
        BRA.S     PURGEMEM_ERR
;---------------------------------------------------------------------------------------------------
; ResrvMem                                                                                  $002BEA

; The trap _ResrvMem ($A040). Opens a gap of the requested size as low in the
; zone as MakePtrSpc can, and does not allocate the caller's block. When
; hFstFree is 0 it also reserves mAllocCnt times 4, plus 8, using the stored
; word. HMakeMoreMasters is the routine that substitutes 32 for a word that
; is 0 or negative. Success joins PurgeMem: D0 is 0 and A0 is the gap past
; where a header would sit. Failure is memFullErr and A0 is 0.

; In:    D0.L  the size to reserve
;        D1.W  the trap word. Bit 10 selects SysZone.
; Out:   D0.L  0, or memFullErr
;        A0.L  the gap past a header, or 0
; Uses:  D1, D2, A1-A3
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
ResrvMem:
        JSR       MMPrologue(PC)
        TST.L     hFstFree(A6)
        BNE.S     RESRVMEM_SKIP
        MOVE.W    mAllocCnt(A6),D2
        EXT.L     D2
        ASL.L     #$2,D2
        ADDQ.L    #8,D2
        ADD.L     D2,D0
RESRVMEM_SKIP:
        JSR       MakePtrSpc(PC)
        MOVEA.L   A2,A0
        BRA.S     PURGEMEM_CONT
;---------------------------------------------------------------------------------------------------
; MaxMem                                                                                    $002C08

; The trap _MaxMem ($A11D). Asks BKCompacts for $800000 bytes with D2 clear,
; so the heap is compacted and purged, and it is neither grown nor handed to
; gzProc. D0 is the largest free physical size minus 8, or 0 when there is
; no free block. The grow figure in A0 is computed when TheZone is ApplZone:
; the bytes from HeapEnd up to the lower of ApplLimit and SP minus MinStack.
; Otherwise A0 is 0. The figure follows TheZone, while the free-byte count
; follows the zone in A6.

; In:    D1.W  the trap word. Bit 10 selects SysZone.
; Out:   D0.L  the largest logical free size, or 0
;        A0.L  how far ApplZone can still grow, or 0
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
MaxMem:
        JSR       MMPrologue(PC)
        MOVE.L    #$800000,D0  ; larger than any heap here
        MOVEQ     #0,D2
        JSR       BKCompacts(PC)
        MOVE.L    D1,D0
        BEQ.S     MAXMEM_CONT
        SUBQ.L    #8,D0
MAXMEM_CONT:
        SUBA.L    A0,A0
        MOVEA.L   ApplZone,A1
        CMPA.L    TheZone,A1
        BNE.S     MAXMEM_SKIP
        MOVE.L    ApplLimit,D2
        JSR       MaxLimit(PC)
        SUB.L     HeapEnd,D1
        MOVEA.L   D1,A0
MAXMEM_SKIP:
        JMP       MMEpilogue(PC)
;---------------------------------------------------------------------------------------------------
; SetGrowZone                                                                               $002C3C

; The trap _SetGrowZone ($A04B). Stores the procedure in TheZone. Bit 10 of
; the trap word is not consulted.

; In:    A0.L  the grow-zone procedure, or 0
; Out:   D0.L  0
; Uses:  A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
SetGrowZone:
        MOVEA.L   TheZone,A1
        MOVE.L    A0,gzProc(A1)
        BRA.S     SETAPPLLIMIT_EXIT
;---------------------------------------------------------------------------------------------------
; SetApplLimit                                                                              $002C46

; The trap _SetApplLimit ($A02D). Stores A0 in ApplLimit.

; In:    A0.L  the new limit
; Out:   D0.L  0
; Uses:  none
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
SetApplLimit:
        MOVE.L    A0,ApplLimit
SETAPPLLIMIT_EXIT:
        MOVEQ     #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; NewPtr                                                                                    $002C4E

; The trap _NewPtr ($A11E). A1 is 0, so the block is nonrelocatable and
; MakePtrSpc opens a low gap for it. AllocBK then carves the block. Bit 9
; of the trap word clears the new bytes. Bit 10 selects SysZone. Failure
; is -108 (memFullErr) and A0 is 0.

; In:    D0.L  the logical size
;        D1.W  the trap word. Bit 9 clears. Bit 10 selects SysZone.
; Out:   D0.L  0, or memFullErr
;        A0.L  the data pointer, or 0
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
NewPtr:
        JSR       MMPrologue(PC)
        SUBA.L    A1,A1
        JSR       MakePtrSpc(PC)
        JSR       AllocBK(PC)
        BEQ.S     NEWPTR_ERR_2
        BSR.S     PTRZONE_CONT
NEWPTR_EXIT:
        MOVEQ     #0,D0
NEWPTR_ERR:
        JMP       MMEpilogue(PC)
NEWPTR_ERR_2:
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     NEWPTR_ERR
;---------------------------------------------------------------------------------------------------
; DisposPtr                                                                                 $002C6A

; The trap _DisposPtr ($A01F). A free block returns -111 (memWZErr) from
; the prologue. Any other tag is passed to FreeBk.

; In:    A0.L  the data pointer
;        D1.W  the trap word
; Out:   D0.L  0, or memWZErr
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
DisposPtr:
        JSR       MMPPrologue(PC)
DISPOSPTR_CONT:
        JSR       FreeBk(PC)
        BRA.S     NEWPTR_EXIT
;---------------------------------------------------------------------------------------------------
; GetPtrSize                                                                                $002C74

; The trap _GetPtrSize ($A021). The logical size is the physical size minus
; 8 minus the correction nibble.

; In:    A0.L  the data pointer
;        D1.W  the trap word
; Out:   D0.L  the logical size, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
GetPtrSize:
        JSR       MMPPrologue(PC)
        JSR       GetSize(PC)
        BRA.S     NEWPTR_ERR
;---------------------------------------------------------------------------------------------------
; SetPtrSize                                                                                $002C7E

; The trap _SetPtrSize ($A020). MMPPrologue leaves A1 at 0 and SetSize does
; the work. A pointer is never relocated.

; In:    A0.L  the data pointer
;        D0.L  the new logical size
;        D1.W  the trap word
; Out:   D0.L  0, memFullErr, or memWZErr
; Uses:  D1-D5, A1, A2
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
SetPtrSize:
        JSR       MMPPrologue(PC)
        JSR       SetSize(PC)
        BRA.S     NEWPTR_ERR
;---------------------------------------------------------------------------------------------------
; PtrZone                                                                                   $002C88

; The trap _PtrZone ($A148). A0 is the zone MMPPrologue recovered. For a
; nonrelocatable block, that is the address stored in the header.

; In:    A0.L  the data pointer
;        D1.W  the trap word
; Out:   A0.L  the zone
;        D0.L  0, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
PtrZone:
        JSR       MMPPrologue(PC)
        MOVEA.L   A6,A0
        BRA.S     NEWPTR_EXIT
;---------------------------------------------------------------------------------------------------
; PTRZONE_CONT                                                                              $002C90

; Clears a new block when bit 9 of the trap word is set. D0 is the logical
; size. One is added and the count is halved, so an odd size still clears
; the last byte. A0 is put back to the start of the data.

; In:    A0.L  the data
;        D0.L  the logical size
;        D1.W  the trap word
; Out:   A0.L  the data, as on entry
; Uses:  D0
;---------------------------------------------------------------------------------------------------
PTRZONE_CONT:
        BTST.B    #9,D1  ; bit 9: clear the new block
        BEQ.S     PTRZONE_NO
        MOVE.L    A0,-(SP)
        ADDQ.L    #1,D0
        LSR.L     #$1,D0
PTRZONE_CONT_2:
        CLR.W     (A0)+
        SUBQ.L    #1,D0
        BGT.S     PTRZONE_CONT_2
        MOVEA.L   (SP)+,A0
PTRZONE_NO:
        RTS
;---------------------------------------------------------------------------------------------------
; NewHandle                                                                                 $002CA6

; The trap _NewHandle ($A122). Takes a master pointer from hFstFree, making
; a new block of them when the list is empty. AllocBK then makes a relocatable
; block and stores its data address in the master pointer. Bit 9 clears the
; data. Bit 10 selects SysZone. If no master pointer is free, or no block is
; free, D0 is memFullErr and A0 is 0. The master pointer is returned to the
; free list only when the block itself could not be made.

; In:    D0.L  the logical size
;        D1.W  the trap word. Bit 9 clears. Bit 10 selects SysZone.
; Out:   D0.L  0, or memFullErr
;        A0.L  the handle, or 0
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
NewHandle:
        JSR       MMPrologue(PC)
        JSR       NextMaster(PC)
        BNE.S     NEWHANDLE_ALLOC
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     DISPOSHANDLE_EXIT
NEWHANDLE_ALLOC:
        JSR       AllocBK(PC)
        BEQ.S     NEWHANDLE_2
NEWHANDLE_CONT:
        BSR.S     PTRZONE_CONT
        MOVEA.L   A1,A0
NEWHANDLE_EXIT:
        MOVEQ     #0,D0
NEWHANDLE_EXIT_2:
        JMP       MMEpilogue(PC)
NEWHANDLE_2:
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     DISPOSHANDLE_CONT
;---------------------------------------------------------------------------------------------------
; DisposHandle                                                                              $002CC8

; The trap _DisposHandle ($A023). A live block is freed, and a relocatable
; one also returns its master pointer. An empty handle only returns the
; master pointer. D0 is 0. A0 is cleared on the empty path.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  0, or memWZErr if the block is free
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
DisposHandle:
        JSR       MMHPrologue(PC)
        BNE.S     DISPOSPTR_CONT
        MOVEQ     #0,D0
DISPOSHANDLE_CONT:
        JSR       ReleaseMP(PC)
DISPOSHANDLE_EXIT:
        SUBA.L    A0,A0
        BRA.S     NEWHANDLE_EXIT_2
;---------------------------------------------------------------------------------------------------
; GetHandleSize                                                                             $002CD8

; The trap _GetHandleSize ($A025). An empty handle returns -109
; (nilHandleErr). Otherwise D0 is the logical size.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  the logical size, nilHandleErr, or memWZErr
;        A0.L  the handle
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
GetHandleSize:
        JSR       MMHPrologue(PC)
        BEQ.S     SETHANDLESIZE_EMPTY
        JSR       GetSize(PC)
        BRA.S     SETHANDLESIZE_ERR
;---------------------------------------------------------------------------------------------------
; SetHandleSize                                                                             $002CE4

; The trap _SetHandleSize ($A024). An empty handle returns nilHandleErr.
; Otherwise SetSize grows, shrinks, or relocates the block. A0 comes back
; as the handle.

; In:    A0.L  the handle
;        D0.L  the new logical size
;        D1.W  the trap word
; Out:   D0.L  0, nilHandleErr, memFullErr, or memWZErr
;        A0.L  the handle
; Uses:  D1-D5, A1, A2
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
SetHandleSize:
        JSR       MMHPrologue(PC)
        BNE.S     SETHANDLESIZE_DO
SETHANDLESIZE_EMPTY:
        MOVEQ     #-109,D0  ; nilHandleErr
        BRA.S     SETHANDLESIZE_ERR
SETHANDLESIZE_DO:
        JSR       SetSize(PC)
SETHANDLESIZE_ERR:
        MOVEA.L   A1,A0
        BRA.S     NEWHANDLE_EXIT_2
;---------------------------------------------------------------------------------------------------
; HandleZone                                                                                $002CF6

; The trap _HandleZone ($A126). A0 is the zone of the block. An empty handle
; never reaches a block, so A6 is still the zone MMHPrologue selected, which
; is TheZone.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   A0.L  the zone
;        D0.L  0, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
HandleZone:
        JSR       MMHPrologue(PC)
        MOVEA.L   A6,A0
        BRA.S     NEWHANDLE_EXIT
;---------------------------------------------------------------------------------------------------
; RecoverHandle                                                                             $002CFE

; The trap _RecoverHandle ($A128). The long four bytes before the data is
; the master-pointer offset. The handle is that offset plus the zone in A6,
; which is TheZone, or SysZone when bit 10 is set. D0 is left as the caller
; passed it. A0 returns the handle.

; In:    A0.L  a data pointer in the selected zone
;        D0.L  unchanged
;        D1.W  the trap word. Bit 10 selects SysZone.
; Out:   A0.L  the handle
;        D0.L  the value that came in
; Uses:  A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
RecoverHandle:
        JSR       MMPrologue(PC)
        MOVEA.L   -4(A0),A1  ; master-pointer offset, the header long before the data
        ADDA.L    A6,A1
        BRA.S     SETHANDLESIZE_ERR
;---------------------------------------------------------------------------------------------------
; EmptyHandle                                                                               $002D0A

; The trap _EmptyHandle ($A02B). An empty handle returns 0. A locked block
; returns -112 (memPurErr). Otherwise the purge procedure is called, the
; master pointer is cleared, and the block becomes free.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  0, memPurErr, or memWZErr
;        A0.L  the handle
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
EmptyHandle:
        JSR       MMHPrologue(PC)
        BNE.S     EMPTYHANDLE_CONT
        MOVEQ     #0,D0
        BRA.S     EMPTYHANDLE_EXIT
EMPTYHANDLE_CONT:
        JSR       EH(PC)
EMPTYHANDLE_EXIT:
        BRA.S     SETHANDLESIZE_ERR
;---------------------------------------------------------------------------------------------------
; ReallocHandle                                                                             $002D1A

; The trap _ReallocHandle ($A027). A handle that still has a block is emptied
; first, and a locked block returns memPurErr with the block in place. The
; size saved by the prologue is put back, because emptying reuses D0.
; GZRootHnd holds the handle and GZRootPtr is 0 while AllocBK runs. Success
; joins the NewHandle clear-and-return path. Failure is memFullErr, and the
; handle is empty if it was emptied before the allocation failed.

; In:    A0.L  the handle
;        D0.L  the new logical size
;        D1.W  the trap word. Bit 9 clears.
; Out:   D0.L  0, memFullErr, memPurErr, or memWZErr
;        A0.L  the handle
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
ReallocHandle:
        JSR       MMHPrologue(PC)
        TST.L     (A1)
        BEQ.S     REALLOCHANDLE_OK
        JSR       EH(PC)
        BNE.S     SETHANDLESIZE_ERR
        MOVE.L    D2,D0
REALLOCHANDLE_OK:
        MOVE.L    A1,GZRootHnd  ; published for the grow-zone procedure
        CLR.L     GZRootPtr
        JSR       AllocBK(PC)
        JSR       GETSIZE_CONT(PC)
        MOVE.L    A0,D2
        BNE.W     NEWHANDLE_CONT
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     SETHANDLESIZE_ERR
;---------------------------------------------------------------------------------------------------
; HLock                                                                                     $002D44

; The trap _HLock ($A029). Sets bit 7 of the master pointer. An empty handle
; returns nilHandleErr. The prologue's test of the block pointer is what
; makes that empty handle fail.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  0, nilHandleErr, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
HLock:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BSET.B    #7,(A1)  ; locked
        BRA.S     HNOPURGE_EXIT
;---------------------------------------------------------------------------------------------------
; HUnlock                                                                                   $002D50

; The trap _HUnlock ($A02A). Clears bit 7 of the master pointer. An empty
; handle returns nilHandleErr.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  0, nilHandleErr, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
HUnlock:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BCLR.B    #7,(A1)  ; unlocked
        BRA.S     HNOPURGE_EXIT
;---------------------------------------------------------------------------------------------------
; HPurge                                                                                    $002D5C

; The trap _HPurge ($A049). Sets bit 6 of the master pointer. An empty
; handle returns nilHandleErr.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  0, nilHandleErr, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
HPurge:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BSET.B    #6,(A1)  ; purgeable
        BRA.S     HNOPURGE_EXIT
;---------------------------------------------------------------------------------------------------
; HNoPurge                                                                                  $002D68

; The trap _HNoPurge ($A04A). Clears bit 6 of the master pointer. An empty
; handle returns nilHandleErr.

; In:    A0.L  the handle
;        D1.W  the trap word
; Out:   D0.L  0, nilHandleErr, or memWZErr
; Uses:  D2, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
HNoPurge:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BCLR.B    #6,(A1)  ; clears the purgeable bit
HNOPURGE_EXIT:
        MOVEQ     #0,D0
        BRA.S     HNOPURGE_EXIT_3
HNOPURGE_EXIT_2:
        MOVEQ     #-109,D0  ; nilHandleErr
HNOPURGE_EXIT_3:
        JMP       MMEpilogue(PC)
;---------------------------------------------------------------------------------------------------
; DerefHandle                                                                               $002D7C

; Strips the flag byte of a master pointer with Lo3Bytes. A1 is the master
; pointer. A0 and D0 are its contents, and the condition codes say whether
; that long is 0.

; In:    A0.L  the handle
; Out:   A0.L  the master pointer's contents
;        A1.L  the master pointer
;        D0.L  the same contents
; Uses:  none
;---------------------------------------------------------------------------------------------------
DerefHandle:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        MOVEA.L   A0,A1
        MOVEA.L   (A1),A0
        MOVE.L    A0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; DEREFHANDLE_CONT                                                                          $002D8C

; From a data pointer, finds the zone and rejects a free block. The header
; is 8 bytes before the data. A zero tag returns -111 (memWZErr). A positive
; tag is nonrelocatable and the zone is the long in the header. A negative
; tag is relocatable and the zone is A1 minus the offset in the header.
; A0 is put back on the data.

; In:    A0.L  the data pointer
;        A1.L  the master pointer, for a relocatable block
; Out:   A6.L  the zone
;        D0.L  0, or memWZErr
;        A0.L  the data pointer
; Uses:  none
;---------------------------------------------------------------------------------------------------
DEREFHANDLE_CONT:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        SUBQ.L    #8,A0
        TST.B     (A0)
        BEQ.S     DEREFHANDLE_CONT_4
        BMI.S     DEREFHANDLE_CONT_2
        MOVEA.L   handle(A0),A6
        BRA.S     DEREFHANDLE_CONT_3
DEREFHANDLE_CONT_2:
        MOVEA.L   A1,A6
        SUBA.L    handle(A0),A6
DEREFHANDLE_CONT_3:
        MOVEQ     #0,D0
DEREFHANDLE_EXIT_2:
        ADDQ.L    #8,A0
        RTS
DEREFHANDLE_CONT_4:
        MOVEQ     #-111,D0  ; memWZErr: the block is free
        BRA.S     DEREFHANDLE_EXIT_2
;---------------------------------------------------------------------------------------------------
; MMPPrologue                                                                               $002DB2

; Prologue for a pointer trap. Saves D3-D7 and A2-A6, keeps the caller's
; size in D2, and forces A1 to 0. A free block returns memWZErr and goes
; straight to MMEpilogue. A nonrelocatable block takes its zone from the
; header. A relocatable tag also returns success: A1 is still 0, so the
; zone is the negation of the offset in the header. The return address sits
; under the saved registers, so MMEpilogue returns to the trap's caller.

; In:    A0.L  the data pointer
;        D0.L  a size, when the trap has one
; Out:   A6.L  the zone
;        A0.L  the data pointer
;        A1.L  0
;        D0.L  the size
; Uses:  D2
;---------------------------------------------------------------------------------------------------
MMPPrologue:
        MOVEA.L   (SP)+,A1
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        SUBA.L    A1,A1
        BSR.S     DEREFHANDLE_CONT
        BMI.S     MMHPROLOGUE_ERR
        MOVE.L    D2,D0
        RTS
;---------------------------------------------------------------------------------------------------
; MMHPrologue                                                                               $002DC6

; Prologue for a handle trap. Saves the same registers, keeps the size in
; D2, and starts from TheZone. DerefHandle strips the master pointer. A nil
; master pointer leaves the condition codes set and skips the block. A live
; block is checked, and a free block fails to MMEpilogue. D7 is the data
; pointer. The condition codes on return are those of that pointer, so a
; nil block is an empty handle.

; In:    A0.L  the handle
;        D0.L  a size, when the trap has one
; Out:   A1.L  the master pointer
;        A0.L  the data pointer, or 0
;        A6.L  the zone of a live block, otherwise TheZone
;        D0.L  the size
;        D7.L  the data pointer
; Uses:  D2
;---------------------------------------------------------------------------------------------------
MMHPrologue:
        MOVEA.L   (SP)+,A1
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        MOVEA.L   TheZone,A6
        BSR.S     DerefHandle
        BEQ.S     MMHPROLOGUE_CONT
        BSR.S     DEREFHANDLE_CONT
        BMI.S     MMHPROLOGUE_ERR
MMHPROLOGUE_CONT:
        MOVE.L    D2,D0
        MOVE.L    A0,D7
        RTS
MMHPROLOGUE_ERR:
        ADDQ.L    #4,SP
        BRA.S     MMEpilogue
;---------------------------------------------------------------------------------------------------
; MMPrologue                                                                                $002DE6

; Prologue for a trap that names no block. The zone is TheZone, or SysZone
; when bit 10 of the trap word is set. The zone address is not examined.

; In:    D1.W  the trap word. Bit 10 selects SysZone.
; Out:   A6.L  the zone
; Uses:  A1
;---------------------------------------------------------------------------------------------------
MMPrologue:
        MOVEA.L   (SP)+,A1
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVEA.L   TheZone,A6
        BTST.B    #$0A,D1  ; bit 10: use SysZone
        BEQ.S     MMPROLOGUE_NO
        MOVEA.L   SysZone,A6
MMPROLOGUE_NO:
        RTS
;---------------------------------------------------------------------------------------------------
; MMEpilogue                                                                                $002DFE

; Restores D3-D7 and A2-A6, then returns to the trap's caller. The result
; stays in D0. The dispatcher tests D0.W.

; In:    D0.L  the result
; Out:   D3-D7, A2-A6  restored
; Uses:  none
;---------------------------------------------------------------------------------------------------
MMEpilogue:
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
;---------------------------------------------------------------------------------------------------
; MakeBKF                                                                                   $002E04

; Writes D0 as the size of a free block and clears the tag byte. The high
; byte of D0 is overwritten by that clear, so only the low 3 bytes matter.

; In:    A0.L  the block header
;        D0.L  the physical size
; Out:   (A0)  a free block of that size
; Uses:  none
;---------------------------------------------------------------------------------------------------
MakeBKF:
        MOVE.L    D0,(A0)
        CLR.B     (A0)
        RTS
;---------------------------------------------------------------------------------------------------
; EH                                                                                        $002E0A

; Empties a handle. Bit 7 set returns -112 (memPurErr) and leaves the block.
; Otherwise the block is purged, the master pointer is cleared, and the
; bytes return to zcbFree.

; In:    A0.L  the data pointer
;        A1.L  the master pointer
;        A6.L  the zone
; Out:   D0.L  0, or memPurErr
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
EH:
        BTST.B    #7,(A1)  ; locked
        BNE.S     EH_EXIT_3
        SUBQ.L    #8,A0
        BSR.S     EH_CONT_2
        ADDQ.L    #8,A0
        MOVEQ     #0,D0
EH_EXIT_2:
        RTS
EH_EXIT_3:
        MOVEQ     #-112,D0  ; memPurErr: the block is locked
        BRA.S     EH_EXIT_2
;---------------------------------------------------------------------------------------------------
; EH_CONT                                                                                   $002E1E

; Calls purgeProc with the handle as a Pascal argument. The procedure pops
; the argument. A zero procedure is skipped. D0-D2 and A0-A1 are preserved
; across the call.

; In:    A1.L  the handle
;        A6.L  the zone
; Out:   none
; Uses:  A1 during the call
;---------------------------------------------------------------------------------------------------
EH_CONT:
        TST.L     purgeProc(A6)
        BEQ.S     EH_EXIT_4
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.L    A1,-(SP)
        MOVEA.L   purgeProc(A6),A1
        JSR       (A1)
        MOVEM.L   (SP)+,D0-D2/A0-A1
EH_EXIT_4:
        RTS
;---------------------------------------------------------------------------------------------------
; EH_CONT_2                                                                                 $002E36

; Purges the block at A0. The purge procedure runs, the master pointer is
; cleared, and MakeBKF plus AdjustFree turn the physical block into free
; space. D0 is preserved.

; In:    A0.L  the block header
;        A1.L  the master pointer
;        A6.L  the zone
; Out:   the block is free and the master pointer is 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
EH_CONT_2:
        MOVE.L    D0,-(SP)
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        BSR.S     EH_CONT
        CLR.L     (A1)
        BSR.S     MakeBKF
        BSR.W     AdjustFree
        MOVE.L    (SP)+,D0
        RTS
;---------------------------------------------------------------------------------------------------
; PurgeHeap                                                                                 $002E4C

; Frees purgeable blocks until their bytes, together with the free bytes
; already in the same stretch, cover the request, then compacts.

; With fNSelPurge clear, the scan starts at heapData. Free blocks and
; unlocked purgeable blocks at or above purgePtr add their physical sizes.
; A locked block or a nonrelocatable block ends the stretch and the sum
; starts again after it. An unlocked block that is not purgeable is skipped
; and does not end the stretch. A purgeable block below purgePtr is not
; counted, and the start of the stretch moves past it. The sum is kept.
; Reaching bkLim with
; purgePtr already at heapData purges the whole zone. Otherwise purgePtr
; is set to heapData and the scan repeats. fNSelPurge set skips the plan
; and purges from heapData to bkLim.

; Each purged block goes through EH_CONT_2. A block whose physical size is
; already at least the request ends the purge. purgePtr advances with the
; purge. CompactHp always runs afterwards.

; In:    D0.L  the physical size wanted
;        A6.L  the zone
; Out:   A0.L  from CompactHp, the gap or 0
; Uses:  D1, D2, A0-A4
;---------------------------------------------------------------------------------------------------
PurgeHeap:
        MOVEM.L   D2/A1-A4,-(SP)
PURGEHEAP_CONT:
        MOVEA.L   bkLim(A6),A3
        LEA       heapData(A6),A0
        BTST.B    #6,flags(A6)  ; fNSelPurge: purge the whole zone
        BNE.S     PURGEHEAP_OK_2
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
PURGEHEAP_NO:
        MOVE.L    (A2),D1
        AND.L     Lo3Bytes,D1
        MOVEA.L   A2,A4
        ADDA.L    D1,A2
        TST.B     (A4)
        BEQ.S     PURGEHEAP_CONT_2
        BPL.S     PURGEHEAP_OK
        MOVEA.L   handle(A4),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PURGEHEAP_OK
        BTST.B    #6,(A1)
        BEQ.S     PURGEHEAP_NO_2
        CMPA.L    purgePtr(A6),A4
        BCS.S     PURGEHEAP_SKIP
PURGEHEAP_CONT_2:
        ADD.L     D1,D2
        CMP.L     D0,D2
        BCS.S     PURGEHEAP_NO_2
        BRA.S     PURGEHEAP_OK_3
PURGEHEAP_OK:
        MOVEQ     #0,D2
PURGEHEAP_SKIP:
        MOVEA.L   A2,A0
PURGEHEAP_NO_2:
        CMPA.L    A3,A2
        BCS.S     PURGEHEAP_NO
        LEA       heapData(A6),A0
        CMPA.L    purgePtr(A6),A0
        BEQ.S     PURGEHEAP_OK_2
        MOVE.L    A0,purgePtr(A6)
        BRA.S     PURGEHEAP_CONT
PURGEHEAP_OK_2:
        MOVEA.L   A3,A2
PURGEHEAP_OK_3:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BPL.S     PURGEHEAP_SKIP_2
        MOVEA.L   handle(A0),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PURGEHEAP_SKIP_2
        BTST.B    #6,(A1)
        BEQ.S     PURGEHEAP_SKIP_2
        BSR.W     EH_CONT_2
        CMP.L     D0,D1
        BCC.S     PURGEHEAP_DONE
PURGEHEAP_SKIP_2:
        ADDA.L    D1,A0
        MOVE.L    A0,purgePtr(A6)
        CMPA.L    A2,A0
        BCS.S     PURGEHEAP_OK_3
PURGEHEAP_DONE:
        BSR.S     CompactHeap_Trampoline
        MOVEM.L   (SP)+,D2/A1-A4
        RTS
;---------------------------------------------------------------------------------------------------
; TOTEPURGEABLES_CONT_3                                                                     $002EDE

; Calls gzProc. The needed size is a Pascal argument, so the procedure pops
; it. A zero result was pushed under that argument and comes back in D2.
; D2 is not in the saved set, which is why the result survives the restore.
; A zero procedure leaves D2 as it was.

; In:    D0.L  the size still needed
;        A6.L  the zone
; Out:   D2.L  the procedure's result, or D2 unchanged
; Uses:  A1 during the call
;---------------------------------------------------------------------------------------------------
TOTEPURGEABLES_CONT_3:
        MOVE.L    gzProc(A6),D2
        BEQ.S     TOTEPURGEABLES_EXIT_2
        MOVEM.L   D0-D1/D3-D7/A0-A6,-(SP)
        MOVEA.L   gzProc(A6),A1
        CLR.L     -(SP)  ; gzProc's result
        MOVE.L    D0,-(SP)
        JSR       (A1)
        MOVE.L    (SP)+,D2
        MOVEM.L   (SP)+,D0-D1/D3-D7/A0-A6
TOTEPURGEABLES_EXIT_2:
        RTS
; BSR.S cannot reach CompactHp, so the callers bounce through this BRA.W.
CompactHeap_Trampoline:
        BRA.W     CompactHp
;---------------------------------------------------------------------------------------------------
; BKCompacts                                                                                $002EFE

; Makes room for a physical size. Compacts first. When A6 is ApplZone and
; the incoming D2 is not 0, grows the zone and compacts again. Then purges.
; When D2 is still not 0, calls gzProc and compacts, and repeats while the
; procedure returns a non-zero D2. MaxMem passes D2 as 0, so it compacts
; and purges only. The condition codes on return are those of the free
; block in A0. MOVEM restores D0 and D2 and leaves the codes alone.

; In:    D0.L  the physical size wanted
;        D2.L  0 skips the grow and the grow-zone call
;        A6.L  the zone
; Out:   A0.L  a free block, or 0
;        D1.L  the largest free physical size CompactHp saw
; Uses:  D2 during the call
;---------------------------------------------------------------------------------------------------
BKCompacts:
        MOVEM.L   D0/D2,-(SP)
        BSR.S     CompactHeap_Trampoline
        CMP.L     D1,D0
        BLS.S     BKCOMPACTS_RETRY_DONE
        CMPA.L    ApplZone,A6
        BNE.S     BKCOMPACTS_SKIP
        TST.L     D2
        BEQ.S     BKCOMPACTS_SKIP
        BSR.W     ZONEADJUSTEND_CONT_3
        BSR.S     CompactHeap_Trampoline
        CMP.L     D1,D0
        BLS.S     BKCOMPACTS_RETRY_DONE
BKCOMPACTS_SKIP:
        BSR.W     PurgeHeap
        CMP.L     D1,D0
        BLS.S     BKCOMPACTS_RETRY_DONE
        TST.L     D2
        BEQ.S     BKCOMPACTS_RETRY_DONE
BKCOMPACTS_RETRY:
        BSR.S     TOTEPURGEABLES_CONT_3
        BSR.S     CompactHeap_Trampoline
        CMP.L     D1,D0
        BLS.S     BKCOMPACTS_RETRY_DONE
        TST.L     D2
        BNE.S     BKCOMPACTS_RETRY
        SUBA.L    A0,A0
BKCOMPACTS_RETRY_DONE:
        MOVE.L    A0,D2
        MOVEM.L   (SP)+,D0/D2
        RTS
;---------------------------------------------------------------------------------------------------
; BFindS                                                                                    $002F3E

; Finds a free block of at least D0 bytes, starting at allocPtr, or at
; heapData when that rover is 0. fNoRvrAlloc (bit 5) clears the rover so
; this search starts at the beginning. Adjacent free blocks are merged.
; Their sizes were already in zcbFree, so the total is left alone. A search
; that hits bkLim with a rover set clears the rover and tries once from
; heapData. allocPtr is set to the block that was found, or to 0. The
; condition codes match A0, and the restore does not change them.

; In:    D0.L  the physical size
;        A6.L  the zone
; Out:   A0.L  the free block, or 0
; Uses:  D1, D2, A1, A2
;---------------------------------------------------------------------------------------------------
BFindS:
        MOVEM.L   D1-D2/A1-A2,-(SP)
        MOVE.L    Lo3Bytes,D2
        LEA       allocPtr(A6),A2
        BTST.B    #5,flags(A6)  ; fNoRvrAlloc: start at heapData
        BEQ.S     BFINDS_RETRY
        CLR.L     (A2)
BFINDS_RETRY:
        MOVE.L    (A2),D1
        MOVEA.L   D1,A1
        BNE.S     BFINDS_EMPTY
        LEA       heapData(A6),A1
BFINDS_EMPTY:
        MOVE.L    (A1),D1
        TST.B     (A1)
        BEQ.S     BFINDS_CONT_2
BFINDS_NO:
        AND.L     D2,D1
        ADDA.L    D1,A1
        BRA.S     BFINDS_EMPTY
BFINDS_CONT_2:
        CMPA.L    bkLim(A6),A1
        BCC.S     BFINDS_ERR
BFINDS_OK:
        MOVEA.L   A1,A0
        ADDA.L    D1,A0
        TST.B     (A0)
        BNE.S     BFINDS_NO_2
        CMPA.L    bkLim(A6),A0
        BCC.S     BFINDS_NO_2
        ADD.L     (A0),D1
        MOVE.L    D1,(A1)
        BRA.S     BFINDS_OK
BFINDS_NO_2:
        CMP.L     D0,D1
        BCS.S     BFINDS_NO
        MOVEA.L   A1,A0
        BRA.S     BFINDS_EXIT
BFINDS_ERR:
        TST.L     (A2)
        BEQ.S     BFINDS_ERR_2
        CLR.L     (A2)
        BRA.S     BFINDS_RETRY
BFINDS_ERR_2:
        SUBA.L    A0,A0
BFINDS_EXIT:
        MOVE.L    A0,(A2)
        MOVEM.L   (SP)+,D1-D2/A1-A2
        RTS
;---------------------------------------------------------------------------------------------------
; AllocBK                                                                                   $002F9A

; Allocates every block. Actuals turns the logical size into a physical
; size, BFindS looks for it, and BKCompacts runs with D2 = -1 when there
; is none, so the application zone may grow, purge, and call gzProc.

; A1 = 0 makes a nonrelocatable block: the header's second long is the
; zone, and the block is taken from the low end of the free block. A1 as
; a master pointer makes a relocatable block: the second long is A1 minus
; A6. The block is taken from the high end only when the flags byte is
; negative. The tag is the type rotated into bits 7-6, $40 or $80, plus
; the physical size. A leftover of 12 bytes or more becomes its own free
; block. A smaller leftover stays in the correction nibble. zcbFree loses
; the physical size that was taken. The master pointer, when there is one,
; receives the data address. The condition codes match A0.

; In:    D0.L  the logical size
;        A1.L  the master pointer, or 0 for a nonrelocatable block
;        A6.L  the zone
; Out:   A0.L  the data pointer, or 0
; Uses:  D0-D5, A0, A1
;---------------------------------------------------------------------------------------------------
AllocBK:
        MOVEM.L   D0-D5,-(SP)
        MOVE.L    D0,D4
        BSR.W     Actuals
        BSR.S     BFindS
        BNE.S     ALLOCBK_FOUND
        MOVEQ     #-1,D2  ; allow the grow and the grow-zone call
        BSR.W     BKCompacts
        BNE.S     ALLOCBK_FOUND
        SUBA.L    A0,A0
        BRA.S     ALLOCBK_ERR
ALLOCBK_FOUND:
        MOVE.L    D0,D2
        MOVE.L    (A0),D0
        MOVE.L    A1,D5
        BEQ.S     ALLOCBK_EMPTY
        SUB.L     A6,D5
        MOVEQ     #2,D1  ; relocatable
        MOVEQ     #-1,D3  ; the high end is allowed
        BRA.S     ALLOCBK_CONT
ALLOCBK_EMPTY:
        MOVE.L    A6,D5
        MOVEQ     #1,D1  ; nonrelocatable
        MOVEQ     #0,D3
ALLOCBK_CONT:
        BSR.S     ALLOCBK_CONT_3
        MOVE.L    D5,handle(A0)
        MOVE.L    D4,D0
        BSR.S     ALLOCBK_CONT_2
        ADDQ.L    #8,A0
        MOVE.L    A1,D5
        BEQ.S     ALLOCBK_ERR
        MOVE.L    A0,(A1)
ALLOCBK_ERR:
        MOVE.L    A0,D0
        MOVEM.L   (SP)+,D0-D5
        RTS
;---------------------------------------------------------------------------------------------------
; ALLOCBK_CONT_2                                                                            $002FE4

; Stores the size correction. The physical size minus 8 minus the logical
; size is masked to four bits and written into the tag. Bits 7-6 of the
; tag are kept.

; In:    A0.L  the block header
;        D0.L  the logical size
; Out:   the correction nibble
; Uses:  D1
;---------------------------------------------------------------------------------------------------
ALLOCBK_CONT_2:
        MOVE.L    D1,-(SP)
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        SUBQ.L    #8,D1
        SUB.L     D0,D1
        ANDI.B    #$0F,D1
        ANDI.B    #$C0,(A0)  ; keep the type bits
        OR.B      D1,(A0)
        MOVE.L    (SP)+,D1
        RTS
;---------------------------------------------------------------------------------------------------
; ALLOCBK_CONT_3                                                                            $002FFE

; Splits a free block. D2 is the physical size wanted, D0 the free block's
; size, D1 the type (1 or 2), and D3 zero to force the low end. The allocated
; header is built by rotating the type two bits into the tag and adding the
; size. AdjustFree subtracts that size.

; In:    A0.L  the free block
;        D0.L  its physical size
;        D1.L  1 nonrelocatable, 2 relocatable
;        D2.L  the physical size to take
;        D3.W  0 forces the low end
;        A6.L  the zone
; Out:   A0.L  the allocated header
; Uses:  D0, D2, D4, A1
;---------------------------------------------------------------------------------------------------
ALLOCBK_CONT_3:
        MOVEM.L   D0-D2/D4/A1,-(SP)
        MOVE.L    D0,D4
        SUB.L     D2,D0
        MOVEA.L   A0,A1
        CMPI.L    #$C,D0
        BCS.S     ALLOCBK_NO_2
        TST.W     D3
        BEQ.S     ALLOCBK_NO
        TST.B     flags(A6)
        BPL.S     ALLOCBK_NO
        ADDA.L    D0,A1
        BRA.S     ALLOCBK_CONT_4
ALLOCBK_NO:
        ADDA.L    D2,A0
ALLOCBK_CONT_4:
        BSR.W     MakeBKF
        BRA.S     ALLOCBK_CONT_5
ALLOCBK_NO_2:
        MOVE.L    D4,D2
ALLOCBK_CONT_5:
        MOVE.L    D2,D0
        NEG.L     D0
        BSR.W     AdjustFree
        MOVEA.L   A1,A0
        ROR.L     #$2,D1  ; type 1 or 2 becomes tag $40 or $80
        ADD.L     D2,D1
        MOVE.L    D1,(A0)
        MOVEM.L   (SP)+,D0-D2/D4/A1
        RTS
; Copies D0 bytes from A0 to A1 through the BlockMove trap. D0 is preserved.
ALLOCBK_CONT_6:
        MOVE.L    D0,-(SP)
        _BlockMove
        MOVE.L    (SP)+,D0
        RTS
;---------------------------------------------------------------------------------------------------
; CompactHp                                                                                 $003046

; Slides unlocked relocatable blocks down until one free gap is large
; enough, or reports that none is.

; fNSelCompct clear makes the first pass only measure. SEQ.B leaves D5
; non-zero, unlocked relocatable blocks are stepped over, and free bytes
; are summed between locked and nonrelocatable barriers. When a gap's free
; bytes cover the request, D5 is cleared and that pass is repeated for real.
; fNSelCompct set leaves D5 zero, so the first pass moves blocks immediately
; and stops when the gap it is building is large enough. A moved block's
; master pointer is rewritten to the new data address and its flag byte is
; put back. The whole physical block, header included, is copied. D1 ends
; as the largest free physical size seen. allocPtr is set to the gap that
; satisfied the request, or to 0.

; In:    D0.L  the physical size wanted
;        A6.L  the zone
; Out:   A0.L  the free block, or 0
;        D1.L  the largest free physical size
; Uses:  D0, D2-D5, A1-A4
;---------------------------------------------------------------------------------------------------
CompactHp:
        MOVEM.L   D0/D2-D5/A1-A4,-(SP)
        MOVE.L    D0,D3
        MOVEQ     #0,D1
        LEA       heapData(A6),A0
COMPACTHP_SKIP:
        MOVE.L    (A0),D4
        AND.L     Lo3Bytes,D4
        ADDA.L    D4,A0
        CMPA.L    bkLim(A6),A0
        BCC.S     COMPACTHP_OK
        TST.B     (A0)
        BNE.S     COMPACTHP_SKIP
COMPACTHP_OK:
        BTST.B    #4,flags(A6)  ; fNSelCompct
        SEQ.B     D5
        MOVEA.L   A0,A2
COMPACTHP_CONT_2:
        MOVEA.L   A0,A1
        MOVEQ     #0,D2
COMPACTHP_CONT_3:
        CMPA.L    bkLim(A6),A0
        BCC.S     COMPACTHP_OK_4
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        TST.B     (A0)
        BEQ.S     COMPACTHP_OK_2
        BPL.S     COMPACTHP_OK_3
        MOVEA.L   handle(A0),A3
        ADDA.L    A6,A3
        TST.B     (A3)
        BMI.S     COMPACTHP_OK_3
        TST.B     D5
        BNE.S     COMPACTHP_SKIP_2
        LEA       blkData24(A1),A4
        MOVE.B    (A3),D4
        MOVE.L    A4,(A3)
        MOVE.B    D4,(A3)
        BSR.S     ALLOCBK_CONT_6
        ADDA.L    D0,A1
        BRA.S     COMPACTHP_SKIP_2
COMPACTHP_OK_2:
        ADD.L     D0,D2
        MOVEA.L   A1,A3
        CMP.L     D3,D2
        BCS.S     COMPACTHP_SKIP_2
        TST.B     D5
        BEQ.S     COMPACTHP_OK_5
        CLR.B     D5
        MOVEA.L   A2,A0
        BRA.S     COMPACTHP_CONT_2
COMPACTHP_SKIP_2:
        ADDA.L    D0,A0
        BRA.S     COMPACTHP_CONT_3
COMPACTHP_OK_3:
        BSR.S     COMPACTHP_CONT_4
        BRA.S     COMPACTHP_SKIP
COMPACTHP_OK_4:
        SUBA.L    A3,A3
COMPACTHP_OK_5:
        BSR.S     COMPACTHP_CONT_4
        MOVEA.L   A3,A0
        MOVE.L    A0,allocPtr(A6)
        MOVEM.L   (SP)+,D0/D2-D5/A1-A4
        RTS
COMPACTHP_CONT_4:
        TST.L     D2
        BEQ.S     COMPACTHP_DONE
        TST.B     D5
        BNE.S     COMPACTHP_SKIP_3
        MOVE.L    D2,(A1)
COMPACTHP_SKIP_3:
        CMP.L     D2,D1
        BCC.S     COMPACTHP_DONE
        MOVE.L    D2,D1
COMPACTHP_DONE:
        RTS
;---------------------------------------------------------------------------------------------------
; ToMaxLimit                                                                                $0030DA

; D2 becomes BufPtr minus DefltStack, the application limit InitApplZone
; stores. MaxLimit then takes the lower of that and SP minus MinStack.
; SP is masked with Lo3Bytes first.

; In:    BufPtr, DefltStack, MinStack, SP
; Out:   D2.L  BufPtr minus DefltStack
;        D1.L  the lower of D2 and SP minus MinStack
; Uses:  none
;---------------------------------------------------------------------------------------------------
ToMaxLimit:
        MOVE.L    BufPtr,D2
        SUB.L     DefltStack,D2
;---------------------------------------------------------------------------------------------------
; MaxLimit                                                                                  $0030E2

; D1 becomes the lower of D2 and SP minus MinStack. SP is masked with
; Lo3Bytes.

; In:    D2.L  a limit
; Out:   D1.L  the lower limit
; Uses:  none
;---------------------------------------------------------------------------------------------------
MaxLimit:
        MOVE.L    SP,D1
        AND.L     Lo3Bytes,D1
        SUB.L     MinStack,D1
        CMP.L     D2,D1
        BCS.S     MAXLIMIT_OK
        MOVE.L    D2,D1
MAXLIMIT_OK:
        RTS
;---------------------------------------------------------------------------------------------------
; ZoneAdjustEnd                                                                             $0030F4

; Extends the zone so bkLim moves to A0. The old sentinel becomes a free
; block whose size is the distance the end moved, and zcbFree gains that
; distance. The new sentinel is 12 bytes and free.

; In:    A0.L  the new sentinel
;        A6.L  the zone
; Out:   bkLim  the new sentinel
; Uses:  D0, A0, A3
;---------------------------------------------------------------------------------------------------
ZoneAdjustEnd:
        MOVEM.L   D0/A0/A2-A3,-(SP)
        MOVEA.L   A0,A3
        MOVEA.L   bkLim(A6),A0
        MOVE.L    A3,D0
        SUB.L     A0,D0
        MOVE.L    #$C,(A3)
        BSR.W     MakeBKF
        BSR.W     AdjustFree
        MOVE.L    A3,bkLim(A6)
        MOVEM.L   (SP)+,D0/A0/A2-A3
        RTS
;---------------------------------------------------------------------------------------------------
; ZONEADJUSTEND_CONT_3                                                                      $003116

; Grows ApplZone. Adds $400 to the needed size and clears the low 10 bits,
; so the grow is the next multiple of 1024, or another 1024 when the size
; was already a multiple. The end is clamped to the lower of ApplLimit and
; SP minus MinStack. When the clamped end is at least 12 bytes past HeapEnd,
; the zone grows to that end. Otherwise it stays.

; In:    D0.L  the physical size wanted
;        A6.L  ApplZone
; Out:   HeapEnd, bkLim  the new end, when the zone grew
; Uses:  D0-D2, A0
;---------------------------------------------------------------------------------------------------
ZONEADJUSTEND_CONT_3:
        MOVEM.L   D0-D2/A0,-(SP)
        ADDI.L    #$400,D0  ; grow by at least this, then round
        ANDI.W    #$FC00,D0  ; a multiple of 1024
        MOVE.L    ApplLimit,D2
        BSR.S     MaxLimit
        MOVE.L    HeapEnd,D2
        CMP.L     D2,D1
        BLS.S     ZONEADJUSTEND_OK
        ADD.L     D0,D2
        CMP.L     D2,D1
        BCS.S     ZONEADJUSTEND_NO
        MOVE.L    D2,D1
        BRA.S     ZONEADJUSTEND_CONT_2
ZONEADJUSTEND_NO:
        MOVE.L    D1,D0
        SUB.L     HeapEnd,D0
        CMPI.L    #$C,D0
        BCS.S     ZONEADJUSTEND_OK
ZONEADJUSTEND_CONT_2:
        MOVE.L    D1,HeapEnd
        MOVEA.L   D1,A0
        BSR.S     ZoneAdjustEnd
ZONEADJUSTEND_OK:
        MOVEM.L   (SP)+,D0-D2/A0
        RTS
;---------------------------------------------------------------------------------------------------
; Actuals                                                                                   $003158

; Turns a logical size into a physical size: add 8 and 1, clear the low bit,
; and raise anything under 12 up to 12.

; In:    D0.L  the logical size
; Out:   D0.L  the physical size
; Uses:  none
;---------------------------------------------------------------------------------------------------
Actuals:
        ADDQ.L    #8,D0
        ADDQ.L    #1,D0
        ANDI.W    #$FFFE,D0
        CMPI.L    #$C,D0
        BCC.S     ACTUALS_OK
        MOVEQ     #12,D0
ACTUALS_OK:
        RTS
;---------------------------------------------------------------------------------------------------
; GetSize                                                                                   $00316C

; The logical size. The physical size is masked with Lo3Bytes, then 8 and
; the low nibble of the tag are subtracted. A0 returns to the data.

; In:    A0.L  the data pointer
; Out:   D0.L  the logical size
;        A0.L  the data pointer
; Uses:  D1
;---------------------------------------------------------------------------------------------------
GetSize:
        MOVE.L    D1,-(SP)
        SUBQ.L    #8,A0
        MOVEQ     #15,D1
        AND.B     (A0),D1
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        SUBQ.L    #8,D0
        SUB.L     D1,D0
        ADDQ.L    #8,A0
        MOVE.L    (SP)+,D1
        RTS
; Clears the two grow-zone globals published by SetSize and ReallocHandle.
GETSIZE_CONT:
        CLR.L     GZRootHnd
        CLR.L     GZRootPtr
        RTS
;---------------------------------------------------------------------------------------------------
; SetSize                                                                                   $00318E

; Grows or shrinks the block at A0. The same logical size returns 0 with
; the header untouched. The same physical size only rewrites the correction
; nibble. A shrink that leaves 12 bytes or more splits a free block off the
; end and adds it to zcbFree. A smaller leftover stays in the correction
; nibble.

; A grow locks the master pointer, then tries to free the following blocks
; and absorb them. GZRootHnd and GZRootPtr hold the handle and the data
; during that attempt, and GETSIZE_CONT clears both. When the following
; blocks cannot cover the grow, a handle whose saved flag byte was unlocked
; is relocated. A1 = 0, which is SetPtrSize, takes the memFullErr path
; instead of relocating. The byte saved from (A1) is written back on every
; exit, so SetPtrSize reads and restores the byte at address 0.

; Relocation that finds the handle already purged frees the new block and
; returns 0. The handle is empty.

; In:    A0.L  the data pointer
;        A1.L  the master pointer, or 0
;        D0.L  the new logical size
;        A6.L  the zone
; Out:   D0.L  0, or memFullErr
; Uses:  D1-D5, A0-A2
;---------------------------------------------------------------------------------------------------
SetSize:
        MOVEM.L   D1-D5/A0-A2,-(SP)
        MOVE.B    (A1),-(SP)
        MOVE.L    D0,D1
        BSR.S     Actuals
        MOVE.L    D0,D3
        BSR.S     GetSize
        CMP.L     D0,D1
        BEQ.W     SETSIZE_OK_5
        MOVEA.L   A0,A2
        SUBQ.L    #8,A2
        MOVE.L    (A2),D2
        AND.L     Lo3Bytes,D2
        MOVE.L    D2,D4
        CMP.L     D2,D3
        BEQ.S     SETSIZE_NO_5
        BCS.S     SETSIZE_CONT_4
        MOVE.L    A1,GZRootHnd
        MOVE.L    A0,GZRootPtr
        MOVEA.L   A2,A0
        MOVE.L    D3,D0
        SUB.L     D2,D0
        ADDA.L    D2,A2
        BSET.B    #7,(A1)  ; hold this block while the bytes after it are freed
        BSR.W     MAKEPTRSPC_CONT_2
        BCLR.B    #7,(A1)
        MOVE.L    A2,D4
        BNE.S     SETSIZE_CONT_6
        MOVE.L    A1,D4
        BEQ.S     SETSIZE_CONT_5
        TST.B     (SP)
        BMI.S     SETSIZE_CONT_5
        MOVE.L    D1,D0
        BSR.W     MAKEPTRSPC_CONT_5
        BSR.S     GETSIZE_CONT
        BRA.S     SETSIZE_ERR
SETSIZE_CONT_5:
        BSR.S     GETSIZE_CONT
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     SETSIZE_ERR
SETSIZE_CONT_6:
        BSR.S     GETSIZE_CONT
        MOVE.L    (A2),D0
        MOVE.L    D0,D4
        ADD.L     D2,D4
        MOVEA.L   A0,A2
        MOVE.B    (A2),D5
        MOVE.L    D4,(A2)
        MOVE.B    D5,(A2)
        NEG.L     D0
        BSR.S     AdjustFree
SETSIZE_CONT_4:
        SUB.L     D3,D4
        CMPI.L    #$C,D4
        BCS.S     SETSIZE_NO_5
        MOVEA.L   A2,A0
        ADDA.L    D3,A0
        MOVE.B    (A2),D5
        MOVE.L    D3,(A2)
        MOVE.B    D5,(A2)
        MOVE.L    D4,D0
        BSR.W     MakeBKF
        BSR.S     AdjustFree
SETSIZE_NO_5:
        MOVEA.L   A2,A0
        MOVE.L    D1,D0
        BSR.W     ALLOCBK_CONT_2
SETSIZE_OK_5:
        MOVEQ     #0,D0
SETSIZE_ERR:
        MOVE.B    (SP)+,(A1)
        MOVEM.L   (SP)+,D1-D5/A0-A2
        RTS
;---------------------------------------------------------------------------------------------------
; AdjustFree                                                                                $00322E

; Adds D0 to zcbFree. A negative total calls _SysError with 31. The 1994
; source uses a different number.

; In:    D0.L  the change, negative when bytes were taken
;        A6.L  the zone
; Out:   zcbFree  updated
; Uses:  D0 if it calls _SysError
;---------------------------------------------------------------------------------------------------
AdjustFree:
        ADD.L     D0,zcbFree(A6)
        BMI.S     ADJUSTFREE_ERR_2
        RTS
ADJUSTFREE_ERR_2:
        MOVEQ     #31,D0  ; zcbFree went negative
        _SysError
;---------------------------------------------------------------------------------------------------
; NextMaster                                                                                $00323A

; Pops hFstFree. An empty list calls HMakeMoreMasters and pops the pointer
; that call chained on. Failure leaves the condition codes set and A1 at 0.
; The popped pointer is not cleared; the caller writes it.

; In:    A6.L  the zone
; Out:   A1.L  the master pointer, or 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
NextMaster:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   hFstFree(A6),A1
        MOVE.L    A1,D0
        BNE.S     NEXTMASTER_CONT
        BSR.S     HMakeMoreMasters
        BEQ.S     NEXTMASTER_ERR
NEXTMASTER_CONT:
        MOVE.L    (A1),hFstFree(A6)
        MOVE.L    A1,D0
NEXTMASTER_ERR:
        MOVEM.L   (SP)+,D0/A0
        RTS
;---------------------------------------------------------------------------------------------------
; HMakeMoreMasters                                                                          $003256

; Allocates a nonrelocatable block of master pointers and chains them onto
; hFstFree. The count is mAllocCnt, or 32 when that word is 0 or negative.
; MakePtrSpc places the block low in the zone. The condition codes match
; the last pointer, so a failed allocation returns with Z set.

; In:    A6.L  the zone
; Out:   A1.L  the last new master pointer, or 0
;        hFstFree  the new list, on success
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
HMakeMoreMasters:
        MOVEM.L   D0-D1/A0,-(SP)
        MOVE.W    mAllocCnt(A6),D0
        EXT.L     D0
        BGT.S     HMAKEMOREMASTERS_CONT
        MOVEQ     #32,D0
HMAKEMOREMASTERS_CONT:
        MOVE.L    D0,D1
        ASL.L     #$2,D0
        BSR.S     MakePtrSpc
        SUBA.L    A1,A1
        BSR.W     AllocBK
        BEQ.S     HMAKEMOREMASTERS_ERR
        MOVEA.L   A0,A1
HMAKEMOREMASTERS_CONT_2:
        BSR.S     ReleaseMP
        ADDQ.L    #4,A1
        SUBQ.W    #1,D1
        BNE.S     HMAKEMOREMASTERS_CONT_2
        SUBQ.L    #4,A1
HMAKEMOREMASTERS_ERR:
        MOVE.L    A1,D0
        MOVEM.L   (SP)+,D0-D1/A0
        RTS
;---------------------------------------------------------------------------------------------------
; ReleaseMP                                                                                 $003286

; Pushes A1 onto hFstFree. The long stored there is the previous head.

; In:    A1.L  the master pointer
;        A6.L  the zone
; Out:   hFstFree  A1
; Uses:  none
;---------------------------------------------------------------------------------------------------
ReleaseMP:
        MOVE.L    hFstFree(A6),(A1)
        MOVE.L    A1,hFstFree(A6)
        RTS
;---------------------------------------------------------------------------------------------------
; MakePtrSpc                                                                                $003290

; Opens a gap of the physical size as low in the zone as it can, for a
; nonrelocatable block. Free bytes and unlocked relocatable blocks count
; toward the gap. A locked or nonrelocatable block ends it. The gap is then
; cleared by moving or purging. When A6 is ApplZone, SEQ.B lets the routine
; grow the zone once and scan again. A2 is the gap, or 0.

; In:    D0.L  the logical size
;        A6.L  the zone
; Out:   A2.L  the gap, or 0
;        D0.L  the physical size
; Uses:  D1-D3, A0, A1, A3
;---------------------------------------------------------------------------------------------------
MakePtrSpc:
        MOVEM.L   D0-D3/A0-A1/A3,-(SP)
        BSR.W     Actuals
        CMPA.L    ApplZone,A6
        SEQ.B     D3
MAKEPTRSPC_RETRY:
        LEA       heapData(A6),A0
        MOVEA.L   bkLim(A6),A3
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
MAKEPTRSPC_NO:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BEQ.S     MAKEPTRSPC_OK
        BPL.S     MAKEPTRSPC_OK_3
        MOVEA.L   handle(A0),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     MAKEPTRSPC_OK_3
MAKEPTRSPC_OK:
        ADD.L     D1,D2
        ADDA.L    D1,A0
        CMP.L     D0,D2
        BCS.S     MAKEPTRSPC_NO_3
        BSR.S     MAKEPTRSPC_CONT_2
        MOVE.L    A2,D2
        BNE.S     MAKEPTRSPC_EXIT_2
        BRA.S     MAKEPTRSPC_CONT
MAKEPTRSPC_OK_3:
        ADDA.L    D1,A0
MAKEPTRSPC_CONT:
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
MAKEPTRSPC_NO_3:
        CMPA.L    A3,A0
        BCS.S     MAKEPTRSPC_NO
        ADDQ.B    #1,D3
        BNE.S     MAKEPTRSPC_RETRY_2
        BSR.W     ZONEADJUSTEND_CONT_3
        BRA.S     MAKEPTRSPC_RETRY
MAKEPTRSPC_RETRY_2:
        SUBA.L    A2,A2
MAKEPTRSPC_EXIT_2:
        MOVEM.L   (SP)+,D0-D3/A0-A1/A3
        RTS
;---------------------------------------------------------------------------------------------------
; MAKEPTRSPC_CONT_2                                                                         $0032EA

; Turns the range that starts at A2 into one free block of at least D0
; bytes. Unlocked relocatable blocks are moved out. A purgeable one that
; cannot be moved is purged. A locked or nonrelocatable block, or a block
; that cannot be moved and is not purgeable, stops the range. allocPtr is
; cleared so the next search starts at heapData. A2 is 0 when the range
; comes out short.

; In:    A2.L  the first byte of the range
;        D0.L  the physical size wanted
;        A6.L  the zone
; Out:   A2.L  the free block, or 0
; Uses:  D0-D3, A0, A1, A3
;---------------------------------------------------------------------------------------------------
MAKEPTRSPC_CONT_2:
        MOVEM.L   D0-D3/A0-A1/A3,-(SP)
        MOVE.L    D0,D1
        MOVEA.L   A2,A3
        MOVEQ     #0,D3
MAKEPTRSPC_CONT_3:
        CMP.L     D1,D3
        BCC.S     MAKEPTRSPC_OK_5
        CMPA.L    bkLim(A6),A3
        BCC.S     MAKEPTRSPC_OK_5
        TST.B     (A3)
        BEQ.S     MAKEPTRSPC_OK_4
        BPL.S     MAKEPTRSPC_OK_5
        MOVEA.L   handle(A3),A1
        ADDA.L    A6,A1
        MOVE.B    (A1),D2
        BMI.S     MAKEPTRSPC_OK_5
        BSR.S     MAKEPTRSPC_CONT_4
        BEQ.S     MAKEPTRSPC_OK_4
        BTST.B    #6,D2
        BEQ.S     MAKEPTRSPC_OK_5
        MOVEA.L   (A1),A0
        SUBQ.L    #8,A0
        BSR.W     EH_CONT_2
MAKEPTRSPC_OK_4:
        MOVEA.L   A3,A0
        MOVE.L    (A0),D0
        CMPA.L    allocPtr(A6),A0
        BNE.S     MAKEPTRSPC_SKIP
        CLR.L     allocPtr(A6)
MAKEPTRSPC_SKIP:
        ADD.L     D0,D3
        ADDA.L    D0,A3
        BRA.S     MAKEPTRSPC_CONT_3
MAKEPTRSPC_OK_5:
        AND.L     Lo3Bytes,D3
        BEQ.S     MAKEPTRSPC_SKIP_2
        MOVE.L    D3,(A2)
MAKEPTRSPC_SKIP_2:
        CMP.L     D1,D3
        BCC.S     MAKEPTRSPC_ERR
        SUBA.L    A2,A2
MAKEPTRSPC_ERR:
        CLR.L     allocPtr(A6)
        MOVEM.L   (SP)+,D0-D3/A0-A1/A3
        RTS
;---------------------------------------------------------------------------------------------------
; MAKEPTRSPC_CONT_4                                                                         $00334A

; Moves one unlocked relocatable block out of the gap. The bytes already
; opened are marked nonrelocatable for the duration, with the zone in the
; header, so the allocation will not take them. They are made free again
; afterwards. The condition codes say whether the block left the gap.

; In:    A1.L  the master pointer of the block to move
;        A2.L  the gap opened so far
;        D3.L  the bytes already opened
;        A6.L  the zone
; Out:   D0.L  0 when the block has left, otherwise non-zero
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
MAKEPTRSPC_CONT_4:
        MOVE.L    A0,-(SP)
        MOVE.L    D3,D0
        BEQ.S     MAKEPTRSPC_SKIP_3
        MOVE.L    D3,(A2)
        ORI.L     #$40000000,(A2)  ; nonrelocatable, so this gap will not be taken
        MOVE.L    A6,handle(A2)
        NEG.L     D0
        BSR.W     AdjustFree
MAKEPTRSPC_SKIP_3:
        MOVEA.L   (A1),A0
        BSR.W     GetSize
        BSR.S     MAKEPTRSPC_CONT_5
        MOVEA.L   D0,A0
        MOVE.L    D3,D0
        BEQ.S     MAKEPTRSPC_SKIP_4
        MOVE.L    D3,(A2)
        BSR.W     AdjustFree
MAKEPTRSPC_SKIP_4:
        MOVE.L    A0,D0
        MOVEA.L   (SP)+,A0
        RTS
;---------------------------------------------------------------------------------------------------
; MAKEPTRSPC_CONT_5                                                                         $00337C

; Relocates the handle in A2. The purge bit is cleared first so the new
; allocation cannot purge this same handle. AllocBK is called with A1 = 0
; and therefore makes a nonrelocatable block. The logical bytes are copied.
; The two tags are then flipped with $C0: the old block becomes
; nonrelocatable so FreeBk will not release the master pointer, and the new
; block becomes relocatable. The relative handle is copied, the master
; pointer aims at the new data, and the old header receives the zone before
; it is freed. GZMoveHnd holds the handle during the move and is cleared
; afterwards.

; When the master pointer is already 0, the new block is freed and D0 is 0.
; The handle was purged while AllocBK ran.

; In:    A0.L  the data to move
;        A2.L  the master pointer
;        D0.L  the logical size
;        A6.L  the zone
; Out:   D0.L  0, or memFullErr
;        A0.L  the old data, on the free path
; Uses:  D0, D1, A0-A2
;---------------------------------------------------------------------------------------------------
MAKEPTRSPC_CONT_5:
        MOVEM.L   D1/A0-A2,-(SP)
        MOVEA.L   A1,A2
        MOVE.L    A1,GZMoveHnd  ; published for the grow-zone procedure
        MOVE.B    (A2),D1
        BCLR.B    #6,(A2)
        SUBA.L    A1,A1
        BSR.W     AllocBK
        BEQ.S     MAKEPTRSPC_ERR_3
        TST.L     (A2)
        BEQ.S     MAKEPTRSPC_NO_4
        MOVEA.L   A0,A1
        MOVEA.L   (A2),A0
        BSR.W     GetSize
        BSR.W     ALLOCBK_CONT_6
        SUBQ.L    #8,A0
        MOVEQ     #-64,D0  ; $C0: swap the relocatable and nonrelocatable tags
        EOR.B     D0,(A0)
        ADDQ.L    #4,A0
        SUBQ.L    #8,A1
        EOR.B     D0,(A1)
        ADDQ.L    #4,A1
        MOVE.L    (A0),(A1)+
        MOVE.L    A1,(A2)
        MOVE.B    D1,(A2)
        MOVE.L    A6,(A0)+
MAKEPTRSPC_NO_4:
        BSR.S     FreeBk
        MOVEQ     #0,D0
MAKEPTRSPC_ERR_2:
        CLR.L     GZMoveHnd
        MOVEM.L   (SP)+,D1/A0-A2
        RTS
MAKEPTRSPC_ERR_3:
        MOVE.B    D1,(A2)
        MOVEQ     #-108,D0  ; memFullErr
        BRA.S     MAKEPTRSPC_ERR_2
;---------------------------------------------------------------------------------------------------
; FreeBk                                                                                    $0033CE

; Frees the block whose data is in A0. A zero tag is already free and is
; left alone. A negative tag is relocatable: the master pointer, zone plus
; the header offset, is pushed onto hFstFree. The physical size is added
; to zcbFree and the tag is cleared.

; In:    A0.L  the data pointer
;        A6.L  the zone
; Out:   the block is free
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
FreeBk:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        SUBQ.L    #8,A0
        MOVE.L    (A0),D0
        MOVE.L    D0,D1
        AND.L     Lo3Bytes,D0
        EOR.L     D0,D1
        BEQ.S     FREEBK_SKIP
        BPL.S     FREEBK_NO
        MOVEA.L   handle(A0),A1
        ADDA.L    A6,A1
        BSR.W     ReleaseMP
FREEBK_NO:
        BSR.W     MakeBKF
        BSR.W     AdjustFree
FREEBK_SKIP:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS
;---------------------------------------------------------------------------------------------------
; BlockMove                                                                                 $0033FA

; The trap _BlockMove ($A02E). Copies D0 bytes from A0 to A1. Both
; addresses are masked with Lo3Bytes. A destination below the source is
; copied upward. Any other destination is copied from the end, so a range
; that overlaps itself stays intact. The low bit of the distance selects
; a byte copy. An even distance copies one leading byte when the source is
; odd, then 48-byte chunks when at least 124 bytes remain, then longs, then
; at most three bytes. D0 is 0 at every exit because the counter runs out.
; Bit 8 of the trap word is clear, so the dispatcher restores A0 and A1.

; In:    A0.L  the source
;        A1.L  the destination
;        D0.L  the byte count
; Out:   D0.L  0
; Uses:  D1, D2, A0, A1
; Doc:   Inside Macintosh Vol II, the Memory Manager
; Apple: OS/MemoryMgr/MemoryMgr.a. The 1994 source differs.
;---------------------------------------------------------------------------------------------------
BlockMove:
        TST.L     D0
        BEQ.S     BLKMOVE_BYTE_FWD_RTS
        MOVE.L    A0,D2
        AND.L     Lo3Bytes,D2
        MOVE.L    A1,D1
        AND.L     Lo3Bytes,D1
        SUB.L     D2,D1
        BLT.S     BLKMOVE_NO_OFFSET
        ADDA.L    D0,A0
        ADDA.L    D0,A1
BLKMOVE_NO_OFFSET:
        LSR.W     #1,D1
        BCC.S     BLKMOVE_DIR_DISPATCH
BLKMOVE_TAIL_FIXUP:
        TST.L     D1
        BPL.S     BLKMOVE_BYTE_BACK_LOOP
BLKMOVE_BYTE_FWD_LOOP:
        MOVE.B    (A0)+,(A1)+
        SUBQ.L    #1,D0
        BNE.S     BLKMOVE_BYTE_FWD_LOOP
BLKMOVE_BYTE_FWD_RTS:
        RTS
BLKMOVE_BYTE_BACK_LOOP:
        MOVE.B    -(A0),-(A1)
        SUBQ.L    #1,D0
        BNE.S     BLKMOVE_BYTE_BACK_LOOP
        RTS
BLKMOVE_DIR_DISPATCH:
        MOVE.W    A0,D2
        LSR.W     #1,D2
        BCC.S     BLKMOVE_SKIP_ODD
        TST.L     D1
        BPL.S     BLKMOVE_BYTE_BACK
        MOVE.B    (A0)+,(A1)+
        BRA.S     BLKMOVE_DEC_D0
BLKMOVE_BYTE_BACK:
        MOVE.B    -(A0),-(A1)
BLKMOVE_DEC_D0:
        SUBQ.L    #1,D0
BLKMOVE_SKIP_ODD:
        MOVEQ     #124,D2
        CMP.L     D2,D0
        BCS.S     BLKMOVE_TAIL
        BSR.S     BlockMove_Fast
BLKMOVE_TAIL:
        CMPI.W    #4,D0
        BLT.S     BLKMOVE_TAIL_BYTES
        MOVE.W    D0,D2
        LSR.W     #2,D2
        SUBQ.W    #1,D2
        TST.L     D1
        BMI.S     BLKMOVE_FWD_LONG_LOOP
BLKMOVE_BACK_LONG_LOOP:
        MOVE.L    -(A0),-(A1)
        DBF       D2,BLKMOVE_BACK_LONG_LOOP
        BRA.S     BLKMOVE_TAIL_BYTES
BLKMOVE_FWD_LONG_LOOP:
        MOVE.L    (A0)+,(A1)+
        DBF       D2,BLKMOVE_FWD_LONG_LOOP
BLKMOVE_TAIL_BYTES:
        MOVEQ     #3,D2
        AND.L     D2,D0
        BNE.S     BLKMOVE_TAIL_FIXUP
        RTS
;---------------------------------------------------------------------------------------------------
; BlockMove_Fast                                                                            $00346A

; Copies D0 bytes in 48-byte steps, twelve registers at a time. A negative
; D1 copies upward; any other sign copies from the end. DIVU by $30 splits
; the count into chunks and a remainder. The remainder returns in the low
; word of D0 for the long and byte tail. The registers borrowed for the
; copy are restored.

; In:    A0.L  the source
;        A1.L  the destination, already at the end when copying downward
;        D0.L  the byte count, at least 124
;        D1.L  negative to copy upward
; Out:   D0.L  the remainder, in the low word
;        A0, A1  just past the last chunk, in the copy's direction
; Uses:  D1, D3-D7, A2-A6 during the copy
;---------------------------------------------------------------------------------------------------
BlockMove_Fast:
        MOVEM.L   D1/D3-D7/A2-A6,-(SP)
        MOVE.W    #$0030,-(SP)
        DIVU.W    (SP),D0
        SUBQ.W    #1,D0
        TST.L     D1
        BMI.S     BLKMOVE_FORWARD
        SUBA.W    (SP),A0
BLKMOVE_BACK_LOOP:
        MOVEM.L   (A0)+,D1-D7/A2-A6
        MOVEM.L   D1-D7/A2-A6,-(A1)
        SUBA.W    #$0060,A0
        DBF       D0,BLKMOVE_BACK_LOOP
        ADDA.W    (SP),A0
        BRA.S     BLKMOVE_FAST_EXIT
BLKMOVE_FORWARD:
        ADDA.W    (SP),A1
BLKMOVE_FORWARD_LOOP:
        MOVEM.L   (A0)+,D1-D7/A2-A6
        MOVEM.L   D1-D7/A2-A6,-(A1)
        ADDA.W    #$0060,A1
        DBF       D0,BLKMOVE_FORWARD_LOOP
        SUBA.W    (SP),A1
BLKMOVE_FAST_EXIT:
        ADDQ.L    #2,SP
        MOVEM.L   (SP)+,D1/D3-D7/A2-A6
        SWAP      D0
        RTS
