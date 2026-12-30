; HEAPGUTS.s
; Memory Manager: the internal routines (OS/MemoryMgr/MemoryMgrInternal.a)
; $00E590-$00EEA2
;
; The start of HEAP.s also tells about this file.
;
; FAULTS. ActualS, SetSize and SafeReloc have faults.

;---------------------------------------------------------------------------------------------------
; HEAPGUTS                                                                                  $00E590
;
; The bus error routine for the read in ZoneCheck. It makes the processor use 0 as the result of the
; failed read, and continue with the next step.
;
; A read error always gives the long frame. In the frame, bit 8 (DF) of the special status word
; tells the RTE to do the read again. If the bit is 0, the RTE takes the value of the data input
; buffer as the result. This routine and the 2 similar ones clear the bit and write a value. They do
; not find out which address failed.
;
; In:    (SP)  the long bus error frame of the 68020 (format $B)
; Out:   the read gives 0
; Uses:  none
; Name:  Apple, map: the name of the module. The routine is ZCBusErrHandler in
;        MemoryMgrInternal.a:431
; Doc:   MC68020 User's Manual, 6.2.1 and 6.2.2
;---------------------------------------------------------------------------------------------------
HEAPGUTS:
        ANDI.W    #$FEFF,busErrSSW(SP)          ; bit 8 = 0: do not do the read again
        CLR.L     dataInBuf(SP)                 ; the result of the read
        RTE

;---------------------------------------------------------------------------------------------------
; DHBusErrHandler                                                                           $00E59C
;
; The bus error routine for the read in DerefHandle. It makes the processor use -1 as the result of
; the failed read, and continue with the next step. See HEAPGUTS for the method.
;
; In:    (SP)  the long bus error frame of the 68020 (format $B)
; Out:   the read gives -1
; Uses:  D0. The code after the read writes D0 before it reads it
; Name:  Apple, MemoryMgrInternal.a:461
;---------------------------------------------------------------------------------------------------
DHBusErrHandler:
        ANDI.W    #$FEFF,busErrSSW(SP)          ; bit 8 = 0: do not do the read again
        MOVEQ     #-1,D0
        MOVE.L    D0,dataInBuf(SP)              ; the result of the read
        RTE

;---------------------------------------------------------------------------------------------------
; DerefHandle                                                                               $00E5AA
;
; Reads the master pointer of a handle. If the handle points to an address without memory, the
; routine gives -1, and there is no system error. It sets the bus error vector to DHBusErrHandler
; for the read, and restores the vector at its end.
;
; In:    A0.L  the handle
; Out:   A0.L  the master pointer with its flags, 0 for a NIL handle, or -1 after a bus error
;        A1.L  the handle, with the high byte 0
;        D0.L  the same as A0. The condition codes agree with it
; Uses:  D0, A0-A3
; Name:  Apple, MemoryMgrInternal.a:513
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:480-538
;---------------------------------------------------------------------------------------------------
DerefHandle:
        MOVEA.L   $0008,A2                      ; the bus error vector. A2 keeps the old one
        LEA       DHBusErrHandler(PC),A3
        MOVE.L    A3,$0008
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        MOVEA.L   D0,A1
        BEQ.S     DerefHandle.DHExit            ; a NIL handle is not read
        MOVEA.L   (A1),A0                       ; this read can give a bus error
DerefHandle.DHExit:
        MOVE.L    A2,$0008                      ; the old vector again
        MOVE.L    A0,D0                         ; only for the flags
        RTS

;---------------------------------------------------------------------------------------------------
; WhichZone                                                                                 $00E5CC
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
; Uses:  D0, A0, A2, A3, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:586-610
;---------------------------------------------------------------------------------------------------
WhichZone:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        SUBQ.L    #blkData24,A0
        TST.B     (A0)
        BEQ.S     WhichZone.WZFail              ; a free block has no owner: error
        BMI.S     WhichZone.WZRel               ; relocatable
        MOVEA.L   handle(A0),A6                 ; the zone
        BRA.S     WhichZone.WZCheck
WhichZone.WZRel:
        MOVEA.L   A1,A6
        SUBA.L    handle(A0),A6
WhichZone.WZCheck:
        BSR.S     ZoneCheck
WhichZone.WZDone:
        ADDQ.L    #blkData24,A0                 ; this sets no flags
        RTS
WhichZone.WZFail:
        MOVEQ     #memWZErr,D0
        BRA.S     WhichZone.WZDone

;---------------------------------------------------------------------------------------------------
; ZoneCheck                                                                                 $00E5F2
;
; Tests if an address is the start of a heap zone. The first block of a zone is always a block of
; master pointers. It is nonrelocatable, thus its header has the address of the zone. The read has
; its own bus error routine, because an address without memory must give an error and not stop the
; system.
;
; In:    A6.L  the zone
; Out:   A6.L  the zone, with the high byte 0
;        D0.L  0, or memAZErr. A bus error also gives memAZErr
;        CCR   agrees with D0
; Uses:  D0, A2, A3, A6
; Name:  Apple, MemoryMgrInternal.a:662
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:636-690
;---------------------------------------------------------------------------------------------------
ZoneCheck:
        MOVEA.L   $0008,A2                      ; the bus error vector. A2 keeps the old one
        LEA       HEAPGUTS(PC),A3
        MOVE.L    A3,$0008
        MOVE.L    A6,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A6
        MOVE.L    heapData+handle(A6),D0        ; this read can give a bus error
        MOVE.L    A2,$0008                      ; the old vector again
        AND.L     Lo3Bytes,D0
        SUB.L     A6,D0
        BEQ.S     ZoneCheck.ZCFini              ; it is a zone
        MOVEQ     #memAZErr,D0
ZoneCheck.ZCFini:
        RTS

;---------------------------------------------------------------------------------------------------
; MMPPrologue                                                                               $00E61A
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
; Uses:  D0, D2, A0-A3, A6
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
; MMHPrologue                                                                               $00E62E
;
; The start of the traps that get a handle. It saves the registers, finds the block and the zone,
; and returns to the trap routine. If the test finds an error, the trap routine does not run.
;
; If the handle points to an address without memory, the result is -1, in D0 and in MemErr.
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
; Uses:  D0, D2, D7, A0, A1, A6. A2 and A3 change after their save
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:798-884 has more code, for 32-bit zones
;---------------------------------------------------------------------------------------------------
MMHPrologue:
        MOVEA.L   (SP)+,A1                      ; the registers must be below the return address
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        MOVEA.L   TheZone,A6
        BSR.W     DerefHandle                   ; A0 = the block, A1 = the handle
        BEQ.S     MMHPrologue.MMHPDeflt         ; no block, or a NIL handle
        CMP.L     MinusOne,D0                   ; -1 = there was a bus error
        BEQ.S     MMFail                        ; D0 = -1 is the error code
        BSR.S     WhichZone
MMHPrologue.MMHPCommon:
        BMI.S     MMFail                        ; error
        MOVE.L    D2,D0
        MOVE.L    A0,D7                         ; the trap routines use the Z flag of this
        RTS
        ; No block. If TheZone is the application heap or the system heap, use the heap that
        ; contains the handle. The application heap is above the system heap, thus one compare is
        ; sufficient. If TheZone is a different zone, use it.
MMHPrologue.MMHPDeflt:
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
        BRA.S     MMHPrologue.MMHPCommon
MMFail:
        ADDQ.L    #4,SP                         ; do not return to the trap routine
        BRA.S     MMExit

;---------------------------------------------------------------------------------------------------
; MMPrologue                                                                                $00E676
;
; The start of the traps that work on a zone and get no block. It saves the registers, sets the
; zone, and returns to the trap routine. The flag SYS of the trap selects the system heap.
;
; In:    D1.W  the trap word. Bit 10 = 1: use the system heap. If not, use TheZone.
; Out:   A6.L  the zone
;        D0, D2  D0 of the caller
;        (SP)  the saved registers D3-D7 and A2-A6
; Uses:  D0, D2, A1-A3, A6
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
; MMRHPrologue                                                                              $00E698
;
; The start of RecoverHandle. It is MMPrologue with one more step. If the zone is the application
; heap or the system heap, the address of the block selects one of them.
;
; In:    A0.L  the block
;        D1.W  the trap word. Bit 10 = 1: the system heap or the application heap, and not TheZone.
; Out:   A6.L  the zone
;        D0, D2  D0 of the caller
;        (SP)  the saved registers D3-D7 and A2-A6
; Uses:  D0, D2, A1-A3, A6
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1040-1093 has more code, for 32-bit zones
;---------------------------------------------------------------------------------------------------
MMRHPrologue:
        MOVEA.L   (SP)+,A1                      ; the registers must be below the return address
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D0,D2
        MOVEA.L   TheZone,A6
        BTST      #tSysOrCurZone,D1
        BNE.S     MMRHPrologue.forceSysZone
        CMPA.L    SysZone,A6
        BEQ.S     MMRHPrologue.forceA6
        CMPA.L    ApplZone,A6
        BNE.S     MMRHPrologue.postForce        ; a different zone: use it
MMRHPrologue.forceSysZone:
        MOVEA.L   SysZone,A6
MMRHPrologue.forceA6:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        CMP.L     ApplZone,D0
        BLS.S     MMRHPrologue.postForce        ; the block is below the application heap
        MOVEA.L   ApplZone,A6
MMRHPrologue.postForce:
        BSR.W     ZoneCheck
        BMI.S     MMFail                        ; not a zone: error
        MOVE.L    D2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; MMEpilogue                                                                                $00E6D6
;
; The end of most Memory Manager traps. It sets MemErr, puts back the registers that the prologue
; saved, and returns to the trap dispatcher.
;
; In:    D0.L  a negative error code, or 0 or a positive number for no error. A size is a possible
;              result.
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
MMNoErrEpilogue:
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS

;---------------------------------------------------------------------------------------------------
; MakeBkF                                                                                   $00E6E8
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
; EH                                                                                        $00E6EE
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
        BNE.S     EH.EHNoPurge
        BTST      #ROZ,flags(A6)
        BNE.S     EH.EHSkip                     ; a read-only zone
        SUBQ.L    #blkData24,A0
        BSR.S     PurgeBlock
        ADDQ.L    #blkData24,A0
EH.EHOK:
        MOVEQ     #0,D0
EH.EHExit:
        RTS
EH.EHNoPurge:
        MOVEQ     #memPurErr,D0
        BRA.S     EH.EHExit
EH.EHSkip:
        CLR.L     (A1)                          ; the block stays, only the handle becomes empty
        BRA.S     EH.EHOK

;---------------------------------------------------------------------------------------------------
; CallPurgeProc                                                                             $00E70E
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
        BEQ.S     CallPurgeProc.CPgReturn       ; there is none
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.L    A1,-(SP)                      ; its argument, which the procedure removes
        MOVEA.L   purgeProc(A6),A1
        JSR       (A1)
        MOVEM.L   (SP)+,D0-D2/A0-A1
CallPurgeProc.CPgReturn:
        RTS

;---------------------------------------------------------------------------------------------------
; PurgeBlock                                                                                $00E726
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
; PurgeHeap                                                                                 $00E73C
;
; Purges blocks to get a free space of a given size, and then calls CompactHp. It purges no more
; than necessary, if that is possible.
;
; First it looks for a sufficient space of free, purgeable and movable blocks that follow each
; other. It counts only the free and the purgeable blocks. It starts at the first block, but a
; purgeable block below purgePtr does not count. purgePtr goes through the heap from call to call.
; Thus the same blocks are not always the first to go. If there is no such space, the routine purges
; all purgeable blocks.
;
; Name:  Apple, MemoryMgrInternal.a:1429 (a24PurgeHeap)
; In:    D0.L  the size, with the header
;        A6.L  the zone
; Out:   A0.L  a sufficient free block, or 0
;        D1.L  the size of the largest free block that CompactHp found or only counted
; Uses:  D1, A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1429-1507
;---------------------------------------------------------------------------------------------------
PurgeHeap:
        MOVEM.L   D2/A1-A4,-(SP)
        ; Step 1: look for space. A0 = start of the purge, A2 = next block, D2 = the sum of its free
        ; and purgeable blocks.
PurgeHeap.PurgeScan:
        MOVEA.L   bkLim(A6),A3
        LEA       heapData(A6),A0
        BTST      #fNSelPurge,flags(A6)
        BNE.S     PurgeHeap.PHPrgAll            ; the zone always wants a full purge
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
PurgeHeap.PrgScanLoop:
        MOVE.L    (A2),D1
        AND.L     Lo3Bytes,D1
        MOVEA.L   A2,A4
        ADDA.L    D1,A2
        TST.B     (A4)
        BEQ.S     PurgeHeap.PrgSFree            ; free: count it
        BPL.S     PurgeHeap.PrgSNRel            ; nonrelocatable: the space ends here
        MOVEA.L   handle(A4),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PurgeHeap.PrgSNRel            ; locked: the space ends here
        BTST      #purge,(A1)
        BEQ.S     PurgeHeap.PrgSEnd             ; not purgeable: do not count it, but it can move
        CMPA.L    purgePtr(A6),A4
        BCS.S     PurgeHeap.PrgSAdv             ; purgeable, but below purgePtr: start after it
PurgeHeap.PrgSFree:
        ADD.L     D1,D2
        CMP.L     D0,D2
        BCS.S     PurgeHeap.PrgSEnd             ; not sufficient yet
        BRA.S     PurgeHeap.PHLoop              ; sufficient: purge from A0 to A2
PurgeHeap.PrgSNRel:
        MOVEQ     #0,D2                         ; start at 0 again
PurgeHeap.PrgSAdv:
        MOVEA.L   A2,A0                         ; the new start of the range
PurgeHeap.PrgSEnd:
        CMPA.L    A3,A2                         ; is this the end?
        BCS.S     PurgeHeap.PrgScanLoop
        ; The end of the zone. If purgePtr was not at the start of the zone, go through the zone
        ; again from the start.
        LEA       heapData(A6),A0
        CMPA.L    purgePtr(A6),A0
        BEQ.S     PurgeHeap.PHPrgAll            ; it was at the start: there is no such space
        MOVE.L    A0,purgePtr(A6)
        BRA.S     PurgeHeap.PurgeScan
PurgeHeap.PHPrgAll:
        MOVEA.L   A3,A2                         ; purge up to the end of the zone
        ; Step 2: purge all purgeable blocks from A0 to A2. A single block that is sufficient ends
        ; the loop.
PurgeHeap.PHLoop:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BPL.S     PurgeHeap.PHSkip              ; free or nonrelocatable
        MOVEA.L   handle(A0),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PurgeHeap.PHSkip              ; locked
        BTST      #purge,(A1)
        BEQ.S     PurgeHeap.PHSkip              ; not purgeable
        BSR.W     PurgeBlock
        CMP.L     D0,D1
        BCC.S     PurgeHeap.PHDone              ; this block is sufficient
PurgeHeap.PHSkip:
        ADDA.L    D1,A0
        MOVE.L    A0,purgePtr(A6)               ; the next call starts here
        CMPA.L    A2,A0
        BCS.S     PurgeHeap.PHLoop
        ; Step 3: put the free space together. The results are from CompactHp.
PurgeHeap.PHDone:
        BSR.S     CompactHpNear
        MOVEM.L   (SP)+,D2/A1-A4
        RTS

;---------------------------------------------------------------------------------------------------
; TotePurgeables                                                                            $00E7CE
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
TotePurgeables.PMLoop:
        CMPA.L    bkLim(A6),A1
        BCC.S     TotePurgeables.PMExit         ; the end of the zone
        MOVE.L    (A1),D2
        AND.L     Lo3Bytes,D2
        TST.B     (A1)
        BEQ.S     TotePurgeables.PMGotSome      ; free
        BPL.S     TotePurgeables.PMSandBar      ; nonrelocatable
        MOVEA.L   handle(A1),A2
        ADDA.L    A6,A2
        TST.B     (A2)
        BMI.S     TotePurgeables.PMSandBar      ; locked
        BTST      #purge,(A2)
        BEQ.S     TotePurgeables.PMLEnd         ; not purgeable: it can move, but gives no space
TotePurgeables.PMGotSome:
        ADD.L     D2,D1
TotePurgeables.PMLEnd:
        ADDA.L    D2,A1
        BRA.S     TotePurgeables.PMLoop
        ; The end of a space. The next instructions are also the end of the routine, and one RTS has
        ; 2 functions. At a barrier, the PEA puts the address .PMLEnd on the stack, thus the RTS
        ; continues the loop. At the end of the zone there is no PEA, and the RTS returns to the
        ; caller.
TotePurgeables.PMSandBar:
        PEA       TotePurgeables.PMLEnd(PC)
TotePurgeables.PMExit:
        ADD.L     D1,D0
        CMPA.L    D1,A0
        BCC.S     TotePurgeables.notLarger      ; not the largest
        MOVEA.L   D1,A0
TotePurgeables.notLarger:
        MOVEQ     #0,D1                         ; a new space starts
        RTS

;---------------------------------------------------------------------------------------------------
; CallGZProc                                                                                $00E80E
;
; Calls the standard GrowZone function of the zone, StdGZ. That function can call the GrowZone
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
        BEQ.S     CallGZProc.CGZReturn          ; there is none
        MOVEM.L   D0-D1/D3-A6,-(SP)
        MOVEA.L   zoneStdGZ(A6),A1
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    D0,-(SP)
        JSR       (A1)
        MOVE.L    (SP)+,D2                      ; the function removed its argument
        MOVEM.L   (SP)+,D0-D1/D3-A6
CallGZProc.CGZReturn:
        RTS

;---------------------------------------------------------------------------------------------------
; CompactHpNear                                                                             $00E82A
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
; BkCompactS                                                                                $00E82E
;
; Makes a free block of a given size, if that is possible. It tries these methods, one after the
; other:
;
;   1. compact the heap
;   2. make the application heap larger
;   3. purge blocks
;   4. call StdGZ until it gives no more space. It can call the GrowZone procedure
;
; Name:  Apple, MemoryMgrInternal.a:1777 (a24BkCompactS)
; In:    D0.L  the size, with the header
;        D2.L  0: do not make the heap larger and do not call the GrowZone procedure. MaxMem uses
;              this.
;        A6.L  the zone
; Out:   A0.L  the free block, or 0
;        D1.L  the size of the largest free block that CompactHp found or only counted
;        CCR   agrees with A0
; Uses:  D1, A0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:1777-1807
;---------------------------------------------------------------------------------------------------
BkCompactS:
        MOVEM.L   D0/D2,-(SP)
        BSR.S     CompactHpNear
        CMP.L     D1,D0
        BLS.S     BkCompactS.BCCDone            ; sufficient
        ; Only the application heap can become larger.
        CMPA.L    ApplZone,A6
        BNE.S     BkCompactS.BCCPurge           ; a different zone
        TST.L     D2
        BEQ.S     BkCompactS.BCCPurge           ; the caller does not want it
        BSR.W     GrowApplZone
        BSR.S     CompactHpNear
        CMP.L     D1,D0
        BLS.S     BkCompactS.BCCDone
BkCompactS.BCCPurge:
        BSR.W     PurgeHeap                     ; this also compacts the heap
        CMP.L     D1,D0
        BLS.S     BkCompactS.BCCDone
        TST.L     D2
        BEQ.S     BkCompactS.BCCDone            ; the caller does not want more
BkCompactS.BCCCallGZ:
        BSR.S     CallGZProc                    ; D2 = the bytes that it made free
        BSR.S     CompactHpNear
        CMP.L     D1,D0
        BLS.S     BkCompactS.BCCDone
        TST.L     D2
        BNE.S     BkCompactS.BCCCallGZ          ; it helped: call it again
        SUBA.L    A0,A0                         ; no space
BkCompactS.BCCDone:
        MOVE.L    A0,D2                         ; only to set the flags
        MOVEM.L   (SP)+,D0/D2
        RTS

;---------------------------------------------------------------------------------------------------
; BFindS                                                                                    $00E86E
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
        BEQ.S     BFindS.BFindSS
        CLR.L     (A2)                          ; in this zone, always start at the first block
BFindS.BFindSS:
        MOVE.L    (A2),D1
        MOVEA.L   D1,A1
        BNE.S     BFindS.BFSLoop                ; start at allocPtr
        LEA       heapData(A6),A1
BFindS.BFSLoop:
        CMPA.L    bkLim(A6),A1
        BCC.S     BFindS.BFSFail                ; the end of the zone
        MOVE.L    (A1),D1
        TST.B     (A1)
        BEQ.S     BFindS.BFSFLoop
BFindS.BFSNext:
        AND.L     D2,D1                         ; the size without the tag
        ADDA.L    D1,A1
        BRA.S     BFindS.BFSLoop
        ; A free block: add all free blocks that follow it. A1 = the first one, D1 = the sum.
BFindS.BFSFLoop:
        MOVEA.L   A1,A0
        ADDA.L    D1,A0
        TST.B     (A0)
        BNE.S     BFindS.merged                 ; not free
        CMPA.L    bkLim(A6),A0
        BCC.S     BFindS.merged                 ; the last block looks like a free one, but it stays
        ADD.L     (A0),D1                       ; a free block has the tag 0, thus the long is the size
        MOVE.L    D1,(A1)
        BRA.S     BFindS.BFSFLoop
BFindS.merged:
        CMP.L     D0,D1
        BCS.S     BFindS.BFSNext                ; too small
        MOVEA.L   A1,A0
        BRA.S     BFindS.BFSDone
BFindS.BFSFail:
        TST.L     (A2)                          ; the end of the zone
        BEQ.S     BFindS.none                   ; it started at the first block: there is no such block
        CLR.L     (A2)                          ; start again from the first block
        BRA.S     BFindS.BFindSS
BFindS.none:
        SUBA.L    A0,A0
BFindS.BFSDone:
        MOVE.L    A0,(A2)                       ; also allocPtr for the next search
        MOVEM.L   (SP)+,D1-D2/A1-A2
        RTS

;---------------------------------------------------------------------------------------------------
; AllocBk                                                                                   $00E8CA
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
        BNE.S     AllocBk.ABFound
        MOVEQ     #-1,D2                        ; all methods are permitted
        BSR.W     BkCompactS
        BNE.S     AllocBk.ABFound               ; there is space
        SUBA.L    A0,A0                         ; no space
        BRA.S     AllocBk.ABExit
        ; The header: a relocatable block has the tag 2 and the offset of its master pointer. A
        ; nonrelocatable block has the tag 1 and the zone.
AllocBk.ABFound:
        MOVE.L    D0,D2
        MOVE.L    (A0),D0                       ; the size of the free block
        MOVE.L    A1,D5
        BEQ.S     AllocBk.ABNRel
        SUB.L     A6,D5
        MOVEQ     #2,D1                         ; relocatable
        MOVEQ     #-1,D3                        ; at the end of the free space, if the zone wants that
        BRA.S     AllocBk.ABMake
AllocBk.ABNRel:
        MOVE.L    A6,D5
        MOVEQ     #1,D1
        MOVEQ     #0,D3                         ; always at the start of the free space
AllocBk.ABMake:
        BSR.S     MakeBk
        MOVE.L    D5,handle(A0)
        MOVE.L    D4,D0
        BSR.S     SetLogSize                    ; the number of bytes at the end that are not for the caller
        ADDQ.L    #blkData24,A0
        MOVE.L    A1,D5
        BEQ.S     AllocBk.ABExit                ; no master pointer
        MOVE.L    A0,(A1)                       ; the flags of a new handle are all 0
AllocBk.ABExit:
        MOVE.L    A0,D0                         ; only to set the flags
        MOVEM.L   (SP)+,D0-D5
        RTS

;---------------------------------------------------------------------------------------------------
; SetLogSize                                                                                $00E914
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
; MakeBk                                                                                    $00E92E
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
        BCS.S     MakeBk.MBUseAll               ; too small for a free block
        TST.W     D3
        BEQ.S     MakeBk.atStart
        TST.B     flags(A6)                     ; fRelAtEnd is the sign bit
        BPL.S     MakeBk.atStart
        ADDA.L    D0,A1                         ; the new block is after the free part
        BRA.S     MakeBk.MBFree
MakeBk.atStart:
        ADDA.L    D2,A0                         ; the free part is after the new block
MakeBk.MBFree:
        BSR.W     MakeBkF
        BRA.S     MakeBk.MBDone
MakeBk.MBUseAll:
        MOVE.L    D4,D2
MakeBk.MBDone:
        MOVE.L    D2,D0                         ; make the allocated block
        NEG.L     D0
        BSR.W     AdjustFree                    ; less free space in the zone
        MOVEA.L   A1,A0
        ROR.L     #2,D1                         ; the tag goes to the 2 high bits
        ADD.L     D2,D1
        MOVE.L    D1,(A0)
        MOVEM.L   (SP)+,D0-D2/D4/A1
        RTS

;---------------------------------------------------------------------------------------------------
; HBlockMove                                                                                $00E96E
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
; CompactHp                                                                                 $00E97E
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
        BRA.S     CompactHp.CHStart
        ; Step 1: find the next free block. All blocks before it are in their correct position.
CompactHp.CHSeekFree:
        MOVE.L    (A0),D4
        AND.L     Lo3Bytes,D4
        ADDA.L    D4,A0
        CMPA.L    bkLim(A6),A0
        BCC.S     CompactHp.CHFndFree           ; the end of the zone
CompactHp.CHStart:
        TST.B     (A0)
        BNE.S     CompactHp.CHSeekFree
CompactHp.CHFndFree:
        BTST      #fNSelCompct,flags(A6)        ; a new area of free space
        SEQ       D5                            ; -1: only count
        MOVEA.L   A0,A2                         ; to come back here and move the blocks
        ; Step 2: go through the area. A0 = the source, A1 = the destination, D2 = the free bytes
        ; until now.
CompactHp.CHNR2:
        MOVEA.L   A0,A1
        MOVEQ     #0,D2
CompactHp.CHNextBlock:
        CMPA.L    bkLim(A6),A0
        BCC.S     CompactHp.CHRtsFail           ; the end of the zone
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        TST.B     (A0)
        BEQ.S     CompactHp.CHFreeBlock         ; free
        BPL.S     CompactHp.CHNextFree          ; nonrelocatable: the area ends
        MOVEA.L   handle(A0),A3
        ADDA.L    A6,A3
        TST.B     (A3)
        BMI.S     CompactHp.CHNextFree          ; locked: the area ends
        TST.B     D5
        BNE.S     CompactHp.CHNextRel           ; only count
        ; Move a relocatable block down to A1 and correct its master pointer. The flags in the high
        ; byte must stay.
        LEA       blkData24(A1),A4
        MOVE.B    (A3),D4
        MOVE.L    A4,(A3)
        MOVE.B    D4,(A3)
        BSR.S     HBlockMove
        ADDA.L    D0,A1
        BRA.S     CompactHp.CHNextRel
CompactHp.CHFreeBlock:
        ADD.L     D0,D2
        MOVEA.L   A1,A3                         ; the result, if this is sufficient
        CMP.L     D3,D2
        BCS.S     CompactHp.CHNextRel           ; not sufficient
        TST.B     D5
        BEQ.S     CompactHp.CHRts               ; the blocks moved: ready
        CLR.B     D5                            ; the count shows that a move helps: go back and do it
        MOVEA.L   A2,A0
        BRA.S     CompactHp.CHNR2
CompactHp.CHNextRel:
        ADDA.L    D0,A0                         ; go to the next block
        BRA.S     CompactHp.CHNextBlock
CompactHp.CHNextFree:
        BSR.S     MakeFree                      ; one free block from all free bytes of the area
        BRA.S     CompactHp.CHSeekFree
CompactHp.CHRtsFail:
        SUBA.L    A3,A3                         ; the end of the zone
CompactHp.CHRts:
        BSR.S     MakeFree
        MOVEA.L   A3,A0
        MOVE.L    A0,allocPtr(A6)               ; the next allocation looks here first
        MOVEM.L   (SP)+,D0/D2-D5/A1-A4
        RTS

;---------------------------------------------------------------------------------------------------
; MakeFree                                                                                  $00EA02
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
; ToMaxLimit                                                                                $00EA14
;
; Calculates a limit for the application heap: BufPtr less DefltStack, the default size of the
; stack. It continues in MaxLimit. No code in this ROM calls this entry: IAZ calculates the limit
; from the stack pointer.
;
; In:    none
; Out:   D1.L  the limit, not too near to the stack
;        D2.L  BufPtr - DefltStack, rounded down to a multiple of 4
; Uses:  D1, D2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2521-2522
;---------------------------------------------------------------------------------------------------
ToMaxLimit:
        MOVE.L    BufPtr,D2
        SUB.L     DefltStack,D2

;---------------------------------------------------------------------------------------------------
; MaxLimit                                                                                  $00EA1C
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
; ZoneAdjustEnd                                                                             $00EA36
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
; GrowApplZone                                                                              $00EA58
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
        BLS.S     GrowApplZone.GZClnUp          ; the heap is at its limit
        ADD.L     D0,D2
        BCS.S     GrowApplZone.GZClnUp          ; more than 32 bits
        CMP.L     D2,D1
        BCS.S     GrowApplZone.GZPartGrow       ; the limit is nearer
        MOVE.L    D2,D1
        MOVEQ     #0,D3
        BRA.S     GrowApplZone.GZAdjFree
GrowApplZone.GZPartGrow:
        MOVE.L    D1,D0                         ; increase only to the limit
        SUB.L     HeapEnd,D0
        CMPI.L    #minFree24,D0
        BCS.S     GrowApplZone.GZClnUp          ; too small for a block
GrowApplZone.GZAdjFree:
        MOVE.L    D1,HeapEnd
        MOVEA.L   D1,A0
        BSR.S     ZoneAdjustEnd
GrowApplZone.GZClnUp:
        MOVEM.L   (SP)+,D0-D3/A0-A2
        RTS

;---------------------------------------------------------------------------------------------------
; ActualS                                                                                   $00EAA0
;
; Calculates the size of a block in the heap from the size that the caller wants: it adds the header
; and makes the size a multiple of 4. In the SE it is a multiple of 2. The 68020 reads a longword at
; a multiple of 4 in one access. A block has at least 12 bytes.
;
; There is no test for a negative size, and the result of the additions can be a small number. A
; size of -1 to -11 thus gives a block of 12 bytes. For -12 to -19 the first result is a very large
; size. For a new block and for _SetHandleSize, StdGZ gives this size to _ResrvMem, which adds the
; header again and gets a small size. _ResrvMem thus gives no error, and BkCompactS tries again
; without end.
;
; Name:  Apple, MemoryMgrInternal.a:2774 (a24ActualS)
; In:    D0.L  the size that the caller wants
; Out:   D0.L  the size of the block
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2774-2794
;---------------------------------------------------------------------------------------------------
ActualS:
        ADDQ.L    #blkData24,D0
        ADDQ.L    #3,D0                         ; round up to a multiple of 4
        ANDI.W    #$FFFC,D0
        CMPI.L    #minFree24,D0
        BCC.S     ActualS.done
        MOVEQ     #minFree24,D0
ActualS.done:
        RTS

;---------------------------------------------------------------------------------------------------
; GetSize                                                                                   $00EAB4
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
; ClearGZStuff                                                                              $00EACC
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
; SetSize                                                                                   $00EAD6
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
; the flags at (A1). Thus for a pointer it reads the byte at address 0 and writes it back. If the
; block must become larger, bit 7 of that byte is 1 during MakeSpace.
;
; Name:  Apple, MemoryMgrInternal.a:2927 (a24SetSize)
; In:    A0.L  the block
;        A1.L  the handle, or 0 for a nonrelocatable block
;        A6.L  the zone
;        D0.L  the new size, without the header
; Out:   D0.L  0, memFullErr, or memROZWarn if the zone is read-only and the block must become
;              smaller by 12 bytes or more, or has so many bytes too much after it became larger
; Uses:  D0
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:2927-3206. That source of 1994 also has a part for the
;        68040, and it corrects allocPtr at .SSEnough.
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
        BEQ.W     SetSize.SSDone                ; the same size: nothing to do
        MOVEA.L   A0,A2
        SUBQ.L    #blkData24,A2
        MOVE.L    (A2),D2
        AND.L     Lo3Bytes,D2
        MOVE.L    D2,D4
        CMP.L     D2,D3
        BEQ.W     SetSize.SSLogical             ; the block stays the same, only the size correction changes
        BCS.W     SetSize.SSShrink              ; a smaller block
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
SetSize.SSAftFree:
        CMPA.L    bkLim(A6),A3
        BCC.S     SetSize.SSAFEnd               ; the end of the zone
        TST.B     (A3)
        BNE.S     SetSize.SSAFEnd               ; not free
        ADD.L     (A3),D6                       ; a free block has the tag 0, thus the long is the size
        ADDA.L    (A3),A3
        BRA.S     SetSize.SSAftFree
SetSize.SSAFEnd:
        SUB.L     D6,D5                         ; D5 = the number of bytes that are missing
        BLS.W     SetSize.SSAsUsual             ; none: MakeSpace gets them easily
        MOVE.L    A1,D0
        BEQ.W     SetSize.SSAsUsual             ; a nonrelocatable block
        TST.B     (SP)
        BMI.W     SetSize.SSAsUsual             ; locked
        ; Method 2: look for free space directly before the block. Go from the start of the zone and
        ; put free blocks together. At the end D0 = the free space directly before the
        ; block, and A0 = its start.
        LEA       heapData(A6),A3
SetSize.CoalLoop:
        CMPA.L    A2,A3                         ; the next block before this one
        BCC.S     SetSize.CoalFini              ; this is the block
        MOVE.L    (A3),D0
        TST.B     (A3)
        BEQ.S     SetSize.CoalFree              ; a free block
        AND.L     Lo3Bytes,D0
        ADDA.L    D0,A3
        MOVEQ     #0,D0                         ; there is an allocated block between: start at 0 again
        BRA.S     SetSize.CoalLoop
SetSize.CoalFree:
        MOVEA.L   A3,A0                         ; free space before the block
        MOVEQ     #0,D0
SetSize.CoalFLoop:
        CMPA.L    allocPtr(A6),A3
        BNE.S     SetSize.add
        MOVE.L    A0,allocPtr(A6)               ; this block goes away: use the merged one
SetSize.add:
        ADD.L     (A3),D0
        ADDA.L    (A3),A3
        TST.B     (A3)
        BEQ.S     SetSize.CoalFLoop             ; one more free block
        MOVE.L    D0,(A0)
        BRA.S     SetSize.CoalLoop
        ; Move the block down only if the free space is more than 1/4 of the missing bytes. D5 = the
        ; distance, at least 12 bytes, because it becomes a free block after the moved block.
SetSize.CoalFini:
        MOVE.L    D5,D6
        LSR.L     #2,D6
        CMP.L     D6,D0
        BLS.S     SetSize.SSNoSlide             ; too small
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
        BCS.S     SetSize.SSFullSlide           ; use all of it
        SUB.L     D5,D0
        MOVE.L    D0,(A0)                       ; the lower part stays free
        ADDA.L    D0,A0
        MOVE.L    D5,D0
        ; Move the block down by D0 bytes to A0. The free space is then after the block.
SetSize.SSFullSlide:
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
        BRA.S     SetSize.SSAsUsual             ; continue with method 3
        ; There was no move down. If the next block is an allocated one and larger than the new size
        ; of this block, do not move that one. Method 4 copies less.
SetSize.SSNoSlide:
        MOVEA.L   A2,A0
        ADDA.L    D4,A0
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        CMP.L     D0,D3
        BCC.S     SetSize.SSAsUsual             ; the next block is not larger
        TST.B     (A0)
        BNE.S     SetSize.SSDoReloc             ; go to method 4
        ; Method 3: make space after the block. The lock flag keeps the block itself in its position
        ; during this.
SetSize.SSAsUsual:
        MOVEA.L   A2,A0
        MOVE.L    D3,D0
        SUB.L     D2,D0                         ; the number of bytes to add
        ADDA.L    D2,A2                         ; the position after the block
        BSET      #lock,(A1)
        BSR.W     MakeSpace
        BCLR      #lock,(A1)
        MOVE.L    A2,D4
        BNE.S     SetSize.SSEnough              ; there is space after the block
        ; Method 4: a new block. The purge flag is 0 during this, because the data must stay.
SetSize.SSDoReloc:
        MOVE.L    A1,D4
        BEQ.S     SetSize.SSFail                ; a nonrelocatable block cannot move
        TST.B     (SP)
        BMI.S     SetSize.SSFail                ; locked
        MOVE.L    D1,D0
        BCLR      #purge,(A1)
        BSR.W     RelocRel                      ; D0 = 0 or memFullErr
        MOVE.B    (SP),(A1)                     ; the initial flags
        BSR.W     ClearGZStuff
        BRA.S     SetSize.SSExit
SetSize.SSFail:
        BSR.W     ClearGZStuff
        MOVEQ     #memFullErr,D0
        BRA.S     SetSize.SSExit
        ; There is a sufficient free block at A2, after the block at A0. Put them together, and then
        ; give back the space that is not necessary. The block at A2 is not a block after this step.
        ; But allocPtr cannot point to it, because MakeSpace always clears allocPtr.
SetSize.SSEnough:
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
SetSize.SSShrink:
        SUB.L     D3,D4
        CMPI.L    #minFree24,D4
        BCS.S     SetSize.SSLogical
        BTST      #ROZ,flags(A6)
        BNE.S     SetSize.SSSkip                ; a read-only zone
        MOVEA.L   A2,A0
        ADDA.L    D3,A0
        MOVE.B    (A2),D5                       ; the tag byte must stay
        MOVE.L    D3,(A2)
        MOVE.B    D5,(A2)
        MOVE.L    D4,D0
        BSR.W     MakeBkF                       ; the free block at the end
        BSR.S     AdjustFree
SetSize.SSLogical:
        MOVEA.L   A2,A0                         ; the new size correction
        MOVE.L    D1,D0
        BSR.W     SetLogSize
SetSize.SSDone:
        MOVEQ     #0,D0
SetSize.SSExit:
        MOVE.B    (SP)+,(A1)                    ; the initial flags
        MOVEM.L   (SP)+,D1-D6/A0-A3
        RTS
SetSize.SSSkip:
        MOVEQ     #memROZWarn,D0
        BRA.S     SetSize.SSExit

;---------------------------------------------------------------------------------------------------
; AdjustFree                                                                                $00EC50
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
        BMI.S     AdjustFree.AdjFail            ; negative count: system error
        RTS
AdjustFree.AdjFail:
        MOVEQ     #negZcbFreeErr,D0
        ; There is no RTS after this trap. If the trap returns, execution continues in NextMaster.
        _SysError

;---------------------------------------------------------------------------------------------------
; NextMaster                                                                                $00EC5C
;
; Gets one master pointer from the free list of a zone. If the list is empty, the routine first
; makes a new block of master pointers.
;
; In:    A6.L  the zone
; Out:   A1.L  the address of the master pointer, which is the new handle, or 0 if the zone has no
;              space
;        Z     1 if the zone has no space
; Uses:  A1, A2
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:3557-3572
; Name:  Apple, MemoryMgrInternal.a:3557 (a24NextMaster)
;---------------------------------------------------------------------------------------------------
NextMaster:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   hFstFree(A6),A1               ; head of the free list
        MOVE.L    A1,D0
        BNE.S     NextMaster.NMSuccess          ; the list has one
        BSR.S     HMakeMoreMasters
        BEQ.S     NextMaster.NMExit             ; no space for more: A1 = 0
NextMaster.NMSuccess:
        MOVE.L    (A1),hFstFree(A6)             ; a free master pointer holds the address of the next one
        MOVE.L    A1,D0                         ; Z = 0 for the caller
NextMaster.NMExit:
        MOVEM.L   (SP)+,D0/A0                   ; MOVEM keeps the flags
        RTS

;---------------------------------------------------------------------------------------------------
; HMakeMoreMasters                                                                          $00EC78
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
        BEQ.S     HMakeMoreMasters.HMExit       ; no space: A1 is 0
        MOVEA.L   A0,A1                         ; A0 = the data of the new block
HMakeMoreMasters.HMLoop:
        BSR.S     ReleaseMP                     ; put it on the free list
        ADDQ.L    #4,A1
        SUBQ.W    #1,D1
        BNE.S     HMakeMoreMasters.HMLoop
        SUBQ.L    #4,A1                         ; back to the last one, the head of the list
HMakeMoreMasters.HMExit:
        MOVE.L    A1,D0                         ; Z shows the result
        MOVEM.L   (SP)+,D0-D1/A0
        RTS

;---------------------------------------------------------------------------------------------------
; ReleaseMP                                                                                 $00ECA8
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
; MakePtrSpc                                                                                $00ECB2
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
MakePtrSpc.MPSpc1:
        LEA       heapData(A4),A0
        MOVEA.L   (A6),A3                       ; A3 = the last block (bkLim)
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
        ; Look at one block. A free block or a relocatable block that is not locked makes the group
        ; larger.
MakePtrSpc.RegionLoop:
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
        BNE.S     MakePtrSpc.MPSExit            ; done
        BRA.S     MakePtrSpc.newGroup
        ; The group ended. Start a new group at the next block.
MakePtrSpc.skip:
        ADDA.L    D1,A0
MakePtrSpc.newGroup:
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
MakePtrSpc.next:
        CMPA.L    A3,A0                         ; end of the heap?
        BCS.S     MakePtrSpc.RegionLoop
        ; No group was good. The flag in D3 is -1 only for the first scan of the application heap.
        ; The ADDQ makes it 0, and then 1.
        ADDQ.B    #1,D3
        BNE.S     MakePtrSpc.MPSOuter           ; not the application heap, or the 2nd time: no space
        BSR.W     GrowApplZone                  ; make the heap larger
        BRA.S     MakePtrSpc.MPSpc1
MakePtrSpc.MPSOuter:
        SUBA.L    A2,A2                         ; no space
MakePtrSpc.MPSExit:
        MOVEM.L   (SP)+,D0-D4/A0-A1/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; MakeSpace                                                                                 $00ED38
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
MakeSpace.MSpLoop:
        CMP.L     D1,D3
        BCC.S     MakeSpace.MSpDone             ; sufficient
        CMPA.L    (A6),A3
        BCC.S     MakeSpace.MSpDone             ; end of the zone
        TST.B     (A3)                          ; the tag: 0 = free, bit 7 = relocatable
        BEQ.S     MakeSpace.MSpFree             ; free: use it
        BPL.S     MakeSpace.MSpDone             ; nonrelocatable: stop
        MOVEA.L   handle24(A3),A1
        ADDA.L    A6,A1                         ; A1 = the handle
        MOVE.B    (A1),D2                       ; D2 = the flags of the master pointer
        BMI.S     MakeSpace.MSpDone             ; locked: stop
        BSR.S     SafeReloc
        BEQ.S     MakeSpace.MSpFree             ; it moved, or the allocation purged it
        BTST      #purge,D2
        BEQ.S     MakeSpace.MSpDone             ; not purgeable: stop
        MOVEA.L   (A1),A0
        SUBQ.L    #blkData24,A0                 ; from the data to the header
        BSR.W     PurgeBlock
        ; The block at A3 is free. Add it to the free space.
MakeSpace.MSpFree:
        MOVEA.L   A3,A0
        MOVE.L    (A0),D0
        CMPA.L    allocPtr(A6),A0               ; does the scan for free blocks start here?
        BNE.S     MakeSpace.MSpNext
        CLR.L     allocPtr(A6)                  ; this header goes away: no start point
MakeSpace.MSpNext:
        ADD.L     D0,D3
        ADDA.L    D0,A3
        BRA.S     MakeSpace.MSpLoop
        ; Write one header for all of the free space, also if it is too small.
MakeSpace.MSpDone:
        AND.L     Lo3Bytes,D3
        BEQ.S     MakeSpace.test                ; no free space: no header
        MOVE.L    D3,(A2)                       ; tag 0 = a free block
MakeSpace.test:
        CMP.L     D1,D3
        BCC.S     MakeSpace.MSpExit             ; sufficient
        SUBA.L    A2,A2                         ; too small: no result
MakeSpace.MSpExit:
        CLR.L     allocPtr(A6)                  ; the next scan starts at the first block
        MOVEM.L   (SP)+,D0-D3/A0-A1/A3
        RTS

;---------------------------------------------------------------------------------------------------
; SafeReloc                                                                                 $00ED98
;
; Moves a relocatable block to a different position while MakeSpace makes a free block below it. The
; allocation of the new block can walk through the heap and use free blocks. Thus the routine first
; gives the new free space the header of a nonrelocatable block. After the move it makes the space
; free again.
;
; There is a fault. Only the space that MakeSpace has at this time gets the header. The remaining
; space that is necessary stays free. BFindS starts at allocPtr, and can find the free space
; directly after the block that moves. MakeSpace then comes to the same block again and moves it
; again, until the block is after the new space. The number of moves is almost the necessary size /
; the size of the block. Thus a small block is the slowest.
;
; Examples, at the 7.8336 MHz of the SE. The times are not those of the Mac II:
;
;   1 block of 4 bytes, _NewPtr of 294464 bytes:     24540 moves, 9.7 seconds
;   30 blocks of 100 bytes, _NewPtr of 100000 bytes: 926 moves, 0.44 seconds
;
; If allocPtr is 0, BFindS starts at the first block of the zone. If there is a sufficient free
; block below the group, each block then moves only one time. The flag fNoRvrAlloc of the zone has
; the same effect. The 1994 source has the same method.
;
; In:    A1.L  the handle of the block to move
;        A2.L  the header of the free space that MakeSpace makes
;        D3.L  the size of that space, 0 if there is none
;        A6.L  the zone
; Out:   D0.L  0, or memFullErr if there is no space for the block
;        Z     1 if the block moved, or if the allocation purged it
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
; RelocRel                                                                                  $00EDCA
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
        BEQ.S     RelocRel.RRFail               ; no space
        ; The allocation can purge blocks, also this one. Then there is no data to copy, and the
        ; purge made space. The routine frees the new block again.
        TST.L     (A2)
        BEQ.S     RelocRel.RRFree               ; purged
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
RelocRel.RRFree:
        BSR.S     FreeBk                        ; the initial block, or the new one after a purge
        MOVEQ     #0,D0
RelocRel.RRExit:
        CLR.L     GZMoveHnd                     ; no handle moves
        MOVEM.L   (SP)+,D1-D2/A0-A2
        RTS
RelocRel.RRFail:
        MOVE.B    D1,(A2)                       ; put the flags back
        MOVEQ     #-$6C,D0                      ; memFullErr
        BRA.S     RelocRel.RRExit

;---------------------------------------------------------------------------------------------------
; FreeBk                                                                                    $00EE22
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
        BEQ.S     FreeBk.FBDone                 ; tag 0: it is free
        BPL.S     FreeBk.FBNRel                 ; nonrelocatable: no master pointer
        MOVEA.L   handle24(A0),A1
        ADDA.L    A6,A1                         ; A1 = the handle
        BSR.W     ReleaseMP
FreeBk.FBNRel:
        BSR.W     MakeBkF                       ; write the header with tag 0
        BSR.W     AdjustFree                    ; D0 more free bytes
FreeBk.FBDone:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; StdGZ                                                                                     $00EE4E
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
;                 there before the call. The routine removes the argument.
; Uses:  D0, D2-D5, A1, A2, and what the GrowZone procedure of the user changes. CallGZProc keeps
;        the registers, but D2.
; Apple: OS/MemoryMgr/MemoryMgrInternal.a:4437-4477
;---------------------------------------------------------------------------------------------------
StdGZ:
        MOVEA.L   (SP)+,A1                      ; the return address
        LEA       GZRootHnd,A2
        MOVEM.L   (A2),D3-D5                    ; D3 = GZRootHnd, D4 = GZRootPtr, D5 = GZMoveHnd
        TST.L     D5
        BEQ.S     StdGZ.SGZCritCase             ; no handle moves: critical
        CMP.L     D3,D5                         ; is it the handle that grows?
        BNE.S     StdGZ.SGZPatchGPS             ; no: not critical
        ; A critical request. Bit 3 of the zone flags (FNGZResrv in Apple's source) goes directly to
        ; the user.
StdGZ.SGZCritCase:
        BTST      #3,flags(A6)
        BNE.S     StdGZ.SGZtoUserGZ             ; go directly to the user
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
        BMI.S     StdGZ.SGZtoUserGZ             ; no space: ask the user
        MOVE.L    (SP)+,(SP)                    ; success: the result is the size from the request
        JMP       (A1)
StdGZ.SGZPatchGPS:
        BTST      #2,flags(A6)                  ; FGZAlways in Apple's source
        BNE.S     StdGZ.SGZtoUserGZ             ; ask the user for each request
StdGZ.SGZNonCrit:
        ADDQ.W    #4,SP                         ; remove the argument, the result stays 0
        JMP       (A1)
StdGZ.SGZtoUserGZ:
        MOVE.L    gzProc(A6),D2
        BEQ.S     StdGZ.SGZNonCrit              ; the user has no procedure
        MOVE.L    A1,-(SP)                      ; it returns to the Memory Manager
        MOVE.L    D2,-(SP)
        RTS                                     ; go to the procedure
MEMMGREND:
