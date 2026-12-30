; IntHnd.s
; VIA and SCC interrupt handlers
; $000B94-$000CEA

Lvl1Int_VIA:
        MOVEM.L   D0-D3/A0-A3,-(SP)
VIA_DISPATCH:
        LEA       KeyThresh,A0
        MOVEA.L   VIA,A1
        MOVE.B    $1A00(A1),D0
        AND.B     $1C00(A1),D0
        BSET.B    #7,D0
VIA_SCAN_NEXT:
        ADDQ.L    #4,A0
        LSR.B     #1,D0
        BCC.S     VIA_SCAN_NEXT
        MOVEA.L   (A0),A0
        JSR       (A0)
LVL1_RETURN:
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTE
Lvl2Int_SCC:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        MOVEA.L   SCCRd,A0
        MOVE.B    (A0),D0
        MOVEA.L   SCCWr,A1
        MOVE.B    #2,(A1)
        LEA       Lvl2DT,A2
        MOVEQ     #14,D0
        AND.B     (A0),D0
        CMPI.B    #8,D0
        BLT.S     SCC_DISPATCH_JMP
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
SCC_DISPATCH_JMP:
        ADD.W     D0,D0
        MOVEA.L   0(A2,D0.W),A2
        JSR       (A2)
        MOVEM.L   (SP)+,D0-D3/A0-A3
Spurious_IntVIAandSCC:
        RTE
ExtBInt_StatusChngSCC:
        LEA       SCCBSts,A3
        LEA       ExtStsDT,A2
        BRA.S     EXTSTATUS_DISPATCH
ExtAInt_StatusChngSCC:
        LEA       SCCASts,A3
        LEA       ($02C6).W,A2
EXTSTATUS_DISPATCH:
        MOVE.B    (A0),D0
        MOVE.B    (A3),D1
        EOR.B     D0,D1
        MOVE.B    D0,(A3)
        MOVE.B    #$10,(A1)
        CMPI.B    #8,D1
        BNE.S     EXTSTATUS_RESET
        ADDQ.W    #4,A2
EXTSTATUS_RESET:
        MOVEA.L   (A2),A2
        JMP       (A2)
OneSecInt_VIA:
        ADDQ.L    #1,Time
        MOVE.B    #1,$1A00(A1)
ONESEC_DONE:
        RTS
VBLInt_VIA:
        ADDQ.L    #1,Ticks
        MOVE.B    #2,$1A00(A1)
        MOVE.W    #$2000,SR
        BSET.B    #6,VBLQueue
        BNE.S     ONESEC_DONE
        MOVE.L    StkLowPt,D0
        BEQ.S     VBL_CURSOR_TASK
        CMPA.L    D0,SP
        BCC.W     VBL_CHECK_HEAP
        MOVE.L    SP,StkLowPt
VBL_CHECK_HEAP:
        MOVEA.L   ApplZone,A1
        CMPA.L    (A1),SP
        BCC.W     VBL_CURSOR_TASK
        MOVEQ     #28,D0
        _SysError
VBL_CURSOR_TASK:
        MOVEA.L   JCrsrTask,A0
        JSR       (A0)
        BTST.B    #0,($016D).W
        BNE.S     VBL_TASK_QUEUE
        MOVEQ     #1,D0
        MOVE.B    ($00EFE1FE).L,D2
        ASL.B     #4,D2
        BPL.S     VBL_CHECK_BTN_CHG
        MOVEQ     #2,D0
VBL_CHECK_BTN_CHG:
        MOVE.B    MBState,D1
        EOR.B     D2,D1
        BPL.S     VBL_BTN_DONE
        MOVE.L    Ticks,D1
        SUB.L     MBTicks,D1
        CMPI.L    #$3,D1
        BLT.S     VBL_BTN_DONE
        ADD.L     D1,RndSeed
        MOVE.L    Ticks,MBTicks
        ANDI.B    #$80,D2
        MOVE.B    D2,MBState
        MOVEA.L   D0,A0
        MOVEQ     #0,D0
        _PostEvent
VBL_BTN_DONE:
        MOVE.B    ($016D).W,D0
        ANDI.B    #$1F,D0
        BNE.S     VBL_TASK_QUEUE
        MOVE.L    JKybdTask,D0
        BEQ.S     VBL_TASK_QUEUE
        MOVEA.L   D0,A0
        JSR       (A0)
VBL_TASK_QUEUE:
        MOVE.L    ($0162).W,D0
        BEQ.S     VBL_TASKS_DONE
VBL_TASK_LOOP:
        MOVEA.L   D0,A0
        SUBQ.W    #1,$A(A0)
        BNE.S     VBL_TASK_NEXT
        MOVE.L    A0,-(SP)
        MOVEA.L   6(A0),A1
        JSR       (A1)
        MOVEA.L   (SP)+,A0
        TST.W     $A(A0)
        BNE.S     VBL_TASK_NEXT
        LEA       VBLQueue,A1
        JSR       Dequeue(PC)
VBL_TASK_NEXT:
        MOVE.L    (A0),D0
        BNE.S     VBL_TASK_LOOP
VBL_TASKS_DONE:
        BCLR.B    #6,VBLQueue
        RTS
