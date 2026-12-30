; HEAP.s
; Memory Manager
; $002AB0-$0034AE

InitMemMgr_Data:
        DC.W      $00FF,$FFFF,$0000,$0400,$0000,$2000,$0000,$0000
        DC.W      $0B00,$0000,$4B00,$0020,$0000,$0000
InitMemMgr:
        LEA       InitMemMgr_Data(PC),A0
        LEA       Lo3Bytes,A1
        MOVEQ     #6,D0
COPY_ZONE_PARAMS:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,COPY_ZONE_PARAMS
        _InitZone
        MOVE.L    TheZone,SysZone
        RTS
SetAppBase:
        MOVEM.L   D3/A2-A6,-(SP)
        MOVEA.L   SysZone,A6
        SUBA.W    #$000C,A0
        CMPA.L    (A6),A0
        BLS.S     SETAPPBASE_SKIP
        JSR       ZoneAdjustEnd(PC)
SETAPPBASE_SKIP:
        BSR.S     InitApplZone
        MOVEM.L   (SP)+,D3/A2-A6
        RTS
InitApplZone:
        MOVE.L    A6,-(SP)
        _RsrcZoneInit
        CLR.L     ApplZone
        JSR       ToMaxLimit(PC)
        MOVE.L    D2,ApplLimit
        MOVEA.L   SysZone,A6
        MOVEA.L   (A6),A0
        LEA       $C(A0),A0
        MOVEA.L   A0,A1
        ADDA.W    #$1800,A1
        CMPA.L    D1,A1
        BCS.S     SETAPPBASE_OK
        MOVEA.L   D1,A1
SETAPPBASE_OK:
        CLR.L     -(SP)
        MOVE.W    #$0040,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   SP,A0
        _InitZone
        ADDA.W    #$000E,SP
        MOVEA.L   TheZone,A6
        MOVE.L    (A6),HeapEnd
        MOVE.L    A6,ApplZone
        MOVEQ     #0,D0
        MOVEA.L   (SP)+,A6
        RTS
InitZone:
        MOVEM.L   A2-A3/A6,-(SP)
        MOVEA.L   A0,A1
        MOVEA.L   (A1)+,A6
        MOVE.L    A6,TheZone
        MOVEA.L   A6,A0
        MOVEA.L   A6,A2
        MOVEQ     #12,D1
INITZONE_LOOP:
        CLR.L     (A0)+
        DBF       D1,INITZONE_LOOP
        MOVEA.L   (A1)+,A3
        MOVEQ     #12,D1
        SUBA.L    D1,A3
        MOVE.L    D1,(A3)
        MOVE.L    A3,(A2)+
        MOVE.L    A0,(A2)+
        ADDQ.W    #4,A2
        SUBA.L    A0,A3
        MOVE.L    A3,D0
        MOVE.L    D0,(A2)+
        MOVE.W    (A1)+,D1
        MOVE.L    (A1)+,(A2)+
        MOVE.W    D1,(A2)+
        MOVE.W    MMDefFlags,(A2)+
        JSR       MakeBKF(PC)
        JSR       HMakeMoreMasters(PC)
        MOVEQ     #0,D0
        MOVEM.L   (SP)+,A2-A3/A6
        RTS
GetZone:
        MOVEA.L   TheZone,A0
        BRA.S     INITZONE_EXIT
SetZone:
        MOVE.L    A0,TheZone
INITZONE_EXIT:
        MOVEQ     #0,D0
        RTS
CompactMem:
        JSR       MMPrologue(PC)
        JSR       Actuals(PC)
        LEA       $16(A6),A1
        MOVE.B    (A1),D2
        BSET.B    #4,(A1)
        JSR       CompactHp(PC)
        MOVE.B    D2,(A1)
        MOVE.L    D1,D0
        BEQ.S     PURGEMEM_ERR
        SUBQ.L    #8,D0
        MOVE.L    A0,D1
        BEQ.S     PURGEMEM_ERR
        BRA.S     PURGEMEM_EXIT_2
PurgeMem:
        JSR       MMPrologue(PC)
        JSR       Actuals(PC)
        JSR       PurgeHeap(PC)
PURGEMEM_CONT:
        MOVE.L    A0,D0
        BNE.S     PURGEMEM_EXIT
        MOVEQ     #-108,D0
        BRA.S     PURGEMEM_ERR
PURGEMEM_EXIT:
        MOVEQ     #0,D0
PURGEMEM_EXIT_2:
        ADDQ.L    #8,A0
PURGEMEM_ERR:
        JMP       MMEpilogue(PC)
FreeMem:
        JSR       MMPrologue(PC)
        MOVE.L    $C(A6),D0
        BRA.S     PURGEMEM_ERR
ResrvMem:
        JSR       MMPrologue(PC)
        TST.L     8(A6)
        BNE.S     RESRVMEM_SKIP
        MOVE.W    $14(A6),D2
        EXT.L     D2
        ASL.L     #$2,D2
        ADDQ.L    #8,D2
        ADD.L     D2,D0
RESRVMEM_SKIP:
        JSR       MakePtrSpc(PC)
        MOVEA.L   A2,A0
        BRA.S     PURGEMEM_CONT
MaxMem:
        JSR       MMPrologue(PC)
        MOVE.L    #$800000,D0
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
SetGrowZone:
        MOVEA.L   TheZone,A1
        MOVE.L    A0,$10(A1)
        BRA.S     SETAPPLLIMIT_EXIT
SetApplLimit:
        MOVE.L    A0,ApplLimit
SETAPPLLIMIT_EXIT:
        MOVEQ     #0,D0
        RTS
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
        MOVEQ     #-108,D0
        BRA.S     NEWPTR_ERR
DisposPtr:
        JSR       MMPPrologue(PC)
DISPOSPTR_CONT:
        JSR       FreeBk(PC)
        BRA.S     NEWPTR_EXIT
GetPtrSize:
        JSR       MMPPrologue(PC)
        JSR       GetSize(PC)
        BRA.S     NEWPTR_ERR
SetPtrSize:
        JSR       MMPPrologue(PC)
        JSR       SetSize(PC)
        BRA.S     NEWPTR_ERR
PtrZone:
        JSR       MMPPrologue(PC)
        MOVEA.L   A6,A0
        BRA.S     NEWPTR_EXIT
PTRZONE_CONT:
        BTST.B    #9,D1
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
NewHandle:
        JSR       MMPrologue(PC)
        JSR       NextMaster(PC)
        BNE.S     NEWHANDLE_ALLOC
        MOVEQ     #-108,D0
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
        MOVEQ     #-108,D0
        BRA.S     DISPOSHANDLE_CONT
DisposHandle:
        JSR       MMHPrologue(PC)
        BNE.S     DISPOSPTR_CONT
        MOVEQ     #0,D0
DISPOSHANDLE_CONT:
        JSR       ReleaseMP(PC)
DISPOSHANDLE_EXIT:
        SUBA.L    A0,A0
        BRA.S     NEWHANDLE_EXIT_2
GetHandleSize:
        JSR       MMHPrologue(PC)
        BEQ.S     SETHANDLESIZE_EMPTY
        JSR       GetSize(PC)
        BRA.S     SETHANDLESIZE_ERR
SetHandleSize:
        JSR       MMHPrologue(PC)
        BNE.S     SETHANDLESIZE_DO
SETHANDLESIZE_EMPTY:
        MOVEQ     #-109,D0
        BRA.S     SETHANDLESIZE_ERR
SETHANDLESIZE_DO:
        JSR       SetSize(PC)
SETHANDLESIZE_ERR:
        MOVEA.L   A1,A0
        BRA.S     NEWHANDLE_EXIT_2
HandleZone:
        JSR       MMHPrologue(PC)
        MOVEA.L   A6,A0
        BRA.S     NEWHANDLE_EXIT
RecoverHandle:
        JSR       MMPrologue(PC)
        MOVEA.L   -4(A0),A1
        ADDA.L    A6,A1
        BRA.S     SETHANDLESIZE_ERR
EmptyHandle:
        JSR       MMHPrologue(PC)
        BNE.S     EMPTYHANDLE_CONT
        MOVEQ     #0,D0
        BRA.S     EMPTYHANDLE_EXIT
EMPTYHANDLE_CONT:
        JSR       EH(PC)
EMPTYHANDLE_EXIT:
        BRA.S     SETHANDLESIZE_ERR
ReallocHandle:
        JSR       MMHPrologue(PC)
        TST.L     (A1)
        BEQ.S     REALLOCHANDLE_OK
        JSR       EH(PC)
        BNE.S     SETHANDLESIZE_ERR
        MOVE.L    D2,D0
REALLOCHANDLE_OK:
        MOVE.L    A1,GZRootHnd
        CLR.L     GZRootPtr
        JSR       AllocBK(PC)
        JSR       GETSIZE_CONT(PC)
        MOVE.L    A0,D2
        BNE.W     NEWHANDLE_CONT
        MOVEQ     #-108,D0
        BRA.S     SETHANDLESIZE_ERR
HLock:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BSET.B    #7,(A1)
        BRA.S     HNOPURGE_EXIT
HUnlock:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BCLR.B    #7,(A1)
        BRA.S     HNOPURGE_EXIT
HPurge:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BSET.B    #6,(A1)
        BRA.S     HNOPURGE_EXIT
HNoPurge:
        JSR       MMHPrologue(PC)
        BEQ.S     HNOPURGE_EXIT_2
        BCLR.B    #6,(A1)
HNOPURGE_EXIT:
        MOVEQ     #0,D0
        BRA.S     HNOPURGE_EXIT_3
HNOPURGE_EXIT_2:
        MOVEQ     #-109,D0
HNOPURGE_EXIT_3:
        JMP       MMEpilogue(PC)
DerefHandle:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        MOVEA.L   A0,A1
        MOVEA.L   (A1),A0
        MOVE.L    A0,D0
        RTS
DEREFHANDLE_CONT:
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        MOVEA.L   D0,A0
        SUBQ.L    #8,A0
        TST.B     (A0)
        BEQ.S     DEREFHANDLE_CONT_4
        BMI.S     DEREFHANDLE_CONT_2
        MOVEA.L   4(A0),A6
        BRA.S     DEREFHANDLE_CONT_3
DEREFHANDLE_CONT_2:
        MOVEA.L   A1,A6
        SUBA.L    4(A0),A6
DEREFHANDLE_CONT_3:
        MOVEQ     #0,D0
DEREFHANDLE_EXIT_2:
        ADDQ.L    #8,A0
        RTS
DEREFHANDLE_CONT_4:
        MOVEQ     #-111,D0
        BRA.S     DEREFHANDLE_EXIT_2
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
MMPrologue:
        MOVEA.L   (SP)+,A1
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.L    A1,-(SP)
        MOVEA.L   TheZone,A6
        BTST.B    #$0A,D1
        BEQ.S     MMPROLOGUE_NO
        MOVEA.L   SysZone,A6
MMPROLOGUE_NO:
        RTS
MMEpilogue:
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
MakeBKF:
        MOVE.L    D0,(A0)
        CLR.B     (A0)
        RTS
EH:
        BTST.B    #7,(A1)
        BNE.S     EH_EXIT_3
        SUBQ.L    #8,A0
        BSR.S     EH_CONT_2
        ADDQ.L    #8,A0
        MOVEQ     #0,D0
EH_EXIT_2:
        RTS
EH_EXIT_3:
        MOVEQ     #-112,D0
        BRA.S     EH_EXIT_2
EH_CONT:
        TST.L     $28(A6)
        BEQ.S     EH_EXIT_4
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.L    A1,-(SP)
        MOVEA.L   $28(A6),A1
        JSR       (A1)
        MOVEM.L   (SP)+,D0-D2/A0-A1
EH_EXIT_4:
        RTS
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
PurgeHeap:
        MOVEM.L   D2/A1-A4,-(SP)
PURGEHEAP_CONT:
        MOVEA.L   (A6),A3
        LEA       $34(A6),A0
        BTST.B    #6,$16(A6)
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
        MOVEA.L   4(A4),A1
        ADDA.L    A6,A1
        TST.B     (A1)
        BMI.S     PURGEHEAP_OK
        BTST.B    #6,(A1)
        BEQ.S     PURGEHEAP_NO_2
        CMPA.L    4(A6),A4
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
        LEA       $34(A6),A0
        CMPA.L    4(A6),A0
        BEQ.S     PURGEHEAP_OK_2
        MOVE.L    A0,4(A6)
        BRA.S     PURGEHEAP_CONT
PURGEHEAP_OK_2:
        MOVEA.L   A3,A2
PURGEHEAP_OK_3:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BPL.S     PURGEHEAP_SKIP_2
        MOVEA.L   4(A0),A1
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
        MOVE.L    A0,4(A6)
        CMPA.L    A2,A0
        BCS.S     PURGEHEAP_OK_3
PURGEHEAP_DONE:
        BSR.S     CompactHeap_Trampoline
        MOVEM.L   (SP)+,D2/A1-A4
        RTS
TOTEPURGEABLES_CONT_3:
        MOVE.L    $10(A6),D2
        BEQ.S     TOTEPURGEABLES_EXIT_2
        MOVEM.L   D0-D1/D3-D7/A0-A6,-(SP)
        MOVEA.L   $10(A6),A1
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        JSR       (A1)
        MOVE.L    (SP)+,D2
        MOVEM.L   (SP)+,D0-D1/D3-D7/A0-A6
TOTEPURGEABLES_EXIT_2:
        RTS
CompactHeap_Trampoline:
        BRA.W     CompactHp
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
BFindS:
        MOVEM.L   D1-D2/A1-A2,-(SP)
        MOVE.L    Lo3Bytes,D2
        LEA       $30(A6),A2
        BTST.B    #5,$16(A6)
        BEQ.S     BFINDS_RETRY
        CLR.L     (A2)
BFINDS_RETRY:
        MOVE.L    (A2),D1
        MOVEA.L   D1,A1
        BNE.S     BFINDS_EMPTY
        LEA       $34(A6),A1
BFINDS_EMPTY:
        MOVE.L    (A1),D1
        TST.B     (A1)
        BEQ.S     BFINDS_CONT_2
BFINDS_NO:
        AND.L     D2,D1
        ADDA.L    D1,A1
        BRA.S     BFINDS_EMPTY
BFINDS_CONT_2:
        CMPA.L    (A6),A1
        BCC.S     BFINDS_ERR
BFINDS_OK:
        MOVEA.L   A1,A0
        ADDA.L    D1,A0
        TST.B     (A0)
        BNE.S     BFINDS_NO_2
        CMPA.L    (A6),A0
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
AllocBK:
        MOVEM.L   D0-D5,-(SP)
        MOVE.L    D0,D4
        BSR.W     Actuals
        BSR.S     BFindS
        BNE.S     ALLOCBK_FOUND
        MOVEQ     #-1,D2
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
        MOVEQ     #2,D1
        MOVEQ     #-1,D3
        BRA.S     ALLOCBK_CONT
ALLOCBK_EMPTY:
        MOVE.L    A6,D5
        MOVEQ     #1,D1
        MOVEQ     #0,D3
ALLOCBK_CONT:
        BSR.S     ALLOCBK_CONT_3
        MOVE.L    D5,4(A0)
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
ALLOCBK_CONT_2:
        MOVE.L    D1,-(SP)
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        SUBQ.L    #8,D1
        SUB.L     D0,D1
        ANDI.B    #$0F,D1
        ANDI.B    #$C0,(A0)
        OR.B      D1,(A0)
        MOVE.L    (SP)+,D1
        RTS
ALLOCBK_CONT_3:
        MOVEM.L   D0-D2/D4/A1,-(SP)
        MOVE.L    D0,D4
        SUB.L     D2,D0
        MOVEA.L   A0,A1
        CMPI.L    #$C,D0
        BCS.S     ALLOCBK_NO_2
        TST.W     D3
        BEQ.S     ALLOCBK_NO
        TST.B     $16(A6)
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
        ROR.L     #$2,D1
        ADD.L     D2,D1
        MOVE.L    D1,(A0)
        MOVEM.L   (SP)+,D0-D2/D4/A1
        RTS
ALLOCBK_CONT_6:
        MOVE.L    D0,-(SP)
        _BlockMove
        MOVE.L    (SP)+,D0
        RTS
CompactHp:
        MOVEM.L   D0/D2-D5/A1-A4,-(SP)
        MOVE.L    D0,D3
        MOVEQ     #0,D1
        LEA       $34(A6),A0
COMPACTHP_SKIP:
        MOVE.L    (A0),D4
        AND.L     Lo3Bytes,D4
        ADDA.L    D4,A0
        CMPA.L    (A6),A0
        BCC.S     COMPACTHP_OK
        TST.B     (A0)
        BNE.S     COMPACTHP_SKIP
COMPACTHP_OK:
        BTST.B    #4,$16(A6)
        SEQ.B     D5
        MOVEA.L   A0,A2
COMPACTHP_CONT_2:
        MOVEA.L   A0,A1
        MOVEQ     #0,D2
COMPACTHP_CONT_3:
        CMPA.L    (A6),A0
        BCC.S     COMPACTHP_OK_4
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0
        TST.B     (A0)
        BEQ.S     COMPACTHP_OK_2
        BPL.S     COMPACTHP_OK_3
        MOVEA.L   4(A0),A3
        ADDA.L    A6,A3
        TST.B     (A3)
        BMI.S     COMPACTHP_OK_3
        TST.B     D5
        BNE.S     COMPACTHP_SKIP_2
        LEA       8(A1),A4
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
        MOVE.L    A0,$30(A6)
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
ToMaxLimit:
        MOVE.L    BufPtr,D2
        SUB.L     DefltStack,D2
MaxLimit:
        MOVE.L    SP,D1
        AND.L     Lo3Bytes,D1
        SUB.L     MinStack,D1
        CMP.L     D2,D1
        BCS.S     MAXLIMIT_OK
        MOVE.L    D2,D1
MAXLIMIT_OK:
        RTS
ZoneAdjustEnd:
        MOVEM.L   D0/A0/A2-A3,-(SP)
        MOVEA.L   A0,A3
        MOVEA.L   (A6),A0
        MOVE.L    A3,D0
        SUB.L     A0,D0
        MOVE.L    #$C,(A3)
        BSR.W     MakeBKF
        BSR.W     AdjustFree
        MOVE.L    A3,(A6)
        MOVEM.L   (SP)+,D0/A0/A2-A3
        RTS
ZONEADJUSTEND_CONT_3:
        MOVEM.L   D0-D2/A0,-(SP)
        ADDI.L    #$400,D0
        ANDI.W    #$FC00,D0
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
Actuals:
        ADDQ.L    #8,D0
        ADDQ.L    #1,D0
        ANDI.W    #$FFFE,D0
        CMPI.L    #$C,D0
        BCC.S     ACTUALS_OK
        MOVEQ     #12,D0
ACTUALS_OK:
        RTS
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
GETSIZE_CONT:
        CLR.L     GZRootHnd
        CLR.L     GZRootPtr
        RTS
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
        BSET.B    #7,(A1)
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
        MOVEQ     #-108,D0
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
AdjustFree:
        ADD.L     D0,$C(A6)
        BMI.S     ADJUSTFREE_ERR_2
        RTS
ADJUSTFREE_ERR_2:
        MOVEQ     #31,D0
        _SysError
NextMaster:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   8(A6),A1
        MOVE.L    A1,D0
        BNE.S     NEXTMASTER_CONT
        BSR.S     HMakeMoreMasters
        BEQ.S     NEXTMASTER_ERR
NEXTMASTER_CONT:
        MOVE.L    (A1),8(A6)
        MOVE.L    A1,D0
NEXTMASTER_ERR:
        MOVEM.L   (SP)+,D0/A0
        RTS
HMakeMoreMasters:
        MOVEM.L   D0-D1/A0,-(SP)
        MOVE.W    $14(A6),D0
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
ReleaseMP:
        MOVE.L    8(A6),(A1)
        MOVE.L    A1,8(A6)
        RTS
MakePtrSpc:
        MOVEM.L   D0-D3/A0-A1/A3,-(SP)
        BSR.W     Actuals
        CMPA.L    ApplZone,A6
        SEQ.B     D3
MAKEPTRSPC_RETRY:
        LEA       $34(A6),A0
        MOVEA.L   (A6),A3
        MOVEA.L   A0,A2
        MOVEQ     #0,D2
MAKEPTRSPC_NO:
        MOVE.L    (A0),D1
        AND.L     Lo3Bytes,D1
        TST.B     (A0)
        BEQ.S     MAKEPTRSPC_OK
        BPL.S     MAKEPTRSPC_OK_3
        MOVEA.L   4(A0),A1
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
MAKEPTRSPC_CONT_2:
        MOVEM.L   D0-D3/A0-A1/A3,-(SP)
        MOVE.L    D0,D1
        MOVEA.L   A2,A3
        MOVEQ     #0,D3
MAKEPTRSPC_CONT_3:
        CMP.L     D1,D3
        BCC.S     MAKEPTRSPC_OK_5
        CMPA.L    (A6),A3
        BCC.S     MAKEPTRSPC_OK_5
        TST.B     (A3)
        BEQ.S     MAKEPTRSPC_OK_4
        BPL.S     MAKEPTRSPC_OK_5
        MOVEA.L   4(A3),A1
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
        CMPA.L    $30(A6),A0
        BNE.S     MAKEPTRSPC_SKIP
        CLR.L     $30(A6)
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
        CLR.L     $30(A6)
        MOVEM.L   (SP)+,D0-D3/A0-A1/A3
        RTS
MAKEPTRSPC_CONT_4:
        MOVE.L    A0,-(SP)
        MOVE.L    D3,D0
        BEQ.S     MAKEPTRSPC_SKIP_3
        MOVE.L    D3,(A2)
        ORI.L     #$40000000,(A2)
        MOVE.L    A6,4(A2)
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
MAKEPTRSPC_CONT_5:
        MOVEM.L   D1/A0-A2,-(SP)
        MOVEA.L   A1,A2
        MOVE.L    A1,GZMoveHnd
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
        MOVEQ     #-64,D0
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
        MOVEQ     #-108,D0
        BRA.S     MAKEPTRSPC_ERR_2
FreeBk:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        SUBQ.L    #8,A0
        MOVE.L    (A0),D0
        MOVE.L    D0,D1
        AND.L     Lo3Bytes,D0
        EOR.L     D0,D1
        BEQ.S     FREEBK_SKIP
        BPL.S     FREEBK_NO
        MOVEA.L   4(A0),A1
        ADDA.L    A6,A1
        BSR.W     ReleaseMP
FREEBK_NO:
        BSR.W     MakeBKF
        BSR.W     AdjustFree
FREEBK_SKIP:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS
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
