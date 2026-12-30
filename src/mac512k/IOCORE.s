; IOCORE.s
; Device Manager
; $0010C4-$001522

INSTDISP_TAIL_PADDING:
        ORI.B     #$4A,D6
        ORI.W     #$0880,(A2)
        DC.W      $000F
FETCH_STASH_COMMON:
        MOVEM.L   D1/A2-A3,-(SP)
        MOVE.L    8(A1),D1
        BEQ.S     IO_CORE_ERR
        MOVEA.L   D1,A3
        MOVE.L    $28(A3),D1
        MOVEA.L   $20(A3),A2
        BCLR.B    #$0F,D0
        BNE.S     FETCH_STASH_WRITE
        MOVE.B    0(A2,D1.L),D0
        BRA.S     FETCH_STASH_ADVANCE
FETCH_STASH_WRITE:
        MOVE.B    D0,0(A2,D1.L)
FETCH_STASH_ADVANCE:
        ADDQ.L    #1,D1
        MOVE.L    D1,$28(A3)
        CMP.L     $24(A3),D1
        BLT.S     FETCH_STASH_EXIT
        BSET.B    #$0F,D0
FETCH_STASH_EXIT:
        TST.W     D0
        MOVEM.L   (SP)+,D1/A2-A3
        RTS
IO_CORE_ERR:
        MOVEQ     #14,D0
        _SysError
        BSET.B    #$0F,D0
        BRA.S     FETCH_STASH_COMMON
IOOK:
        MOVEQ     #0,D0
IODone:
        MOVEA.L   8(A1),A0
        BTST.B    #1,6(A0)
        BNE.S     UNLOCK_DRV_CHECK
        MOVE.W    SR,-(SP)
        MOVE.W    SR,D1
        ORI.W     #$0300,SR
        BSR.S     CLEAR_DRV_BUSY
        BSR.S     DEQUEUE_IOREQ
        TST.L     8(A1)
        BNE.S     DISPATCH_NEXT_REQ
        RTE
CLEAR_DRV_BUSY:
        BCLR.B    #7,5(A1)
UNLOCK_DRV_CHECK:
        BTST.B    #6,4(A1)
        BNE.S     UNLOCK_DRV_DONE
        MOVEA.L   (A1),A0
        BCLR.B    #7,(A0)
        MOVEA.L   SysZone,A0
        ADDA.L    -4(A1),A0
        BCLR.B    #7,(A0)
UNLOCK_DRV_DONE:
        RTS
DEQUEUE_IOREQ:
        MOVEA.L   8(A1),A0
        CMPI.W    #2,4(A0)
        BNE.S     IO_CORE_ERR
        MOVE.L    (A0),8(A1)
        BNE.S     DEQUEUE_RESTORE_SR
        CLR.L     $C(A1)
DEQUEUE_RESTORE_SR:
        MOVE.W    D1,SR
        MOVE.W    D0,$10(A0)
        BLE.S     DEQUEUE_CHK_COMPL
        NEG.W     $10(A0)
DEQUEUE_CHK_COMPL:
        MOVE.L    $C(A0),D1
        BEQ.S     DEQUEUE_DONE
        MOVE.L    A1,-(SP)
        MOVEA.L   D1,A1
        TST.W     D0
        JSR       (A1)
        MOVEA.L   (SP)+,A1
DEQUEUE_DONE:
        RTS
ENQUEUE_IOREQ:
        MOVE.L    A1,D1
        LEA       6(A1),A1
        JSR       Enqueue(PC)
        MOVEA.L   D1,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
DISPATCH_NEXT_REQ:
        BSET.B    #7,5(A1)
        BEQ.S     START_HEAD_REQ
        MOVEQ     #0,D0
        RTE
START_HEAD_REQ:
        MOVE.W    (SP)+,SR
        MOVEA.L   8(A1),A0
START_HEAD_IOPARAM:
        MOVEQ     #12,D1
        CMPI.B    #4,7(A0)
        BEQ.S     CALL_DRV_ENTRY
        MOVEQ     #14,D1
        CMPI.B    #5,7(A0)
        BEQ.S     CALL_DRV_ENTRY
        TST.L     $24(A0)
        BEQ.W     IOOK
        MOVE.W    $2C(A0),D0
        MOVE.L    $2E(A0),D1
        ROXR.B    #2,D0
        BPL.S     IO_PRIME_ENTRY
        BCC.S     IO_SET_POSITION
        ADD.L     $10(A1),D1
IO_SET_POSITION:
        MOVE.L    D1,$10(A1)
IO_PRIME_ENTRY:
        MOVEQ     #10,D1
CALL_DRV_ENTRY:
        MOVE.L    (A1),D0
        BNE.S     CALL_DRV_LOCK
        MOVEQ     #-22,D0
        MOVE.W    D0,$10(A0)
        RTS
CALL_DRV_LOCK:
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   (A1),A2
        BTST.B    #6,5(A1)
        BEQ.S     CALL_DRV_EXEC
        MOVEA.L   SysZone,A3
        ADDA.L    -4(A1),A3
        BSET.B    #7,(A3)
        TST.L     (A2)
        BNE.S     CALL_DRV_LOCK_HDL
        MOVE.L    A2,-(SP)
        _LoadResource
        MOVE.W    ($0A60).W,D0
        BNE.S     CALL_DRV_LOADFAIL
CALL_DRV_LOCK_HDL:
        BSET.B    #7,(A2)
        MOVE.L    (A2),-(SP)
        CLR.B     (SP)
        MOVEA.L   (SP)+,A2
CALL_DRV_EXEC:
        MOVE.W    0(A2,D1.W),D1
        MOVEQ     #0,D0
        JSR       0(A2,D1.W)
        BRA.S     CALL_DRV_EXIT
CALL_DRV_LOADFAIL:
        MOVE.W    D0,$10(A0)
CALL_DRV_EXIT:
        MOVEM.L   (SP)+,D3-D7/A1-A6
        RTS
LOOKUP_UNIT:
        NOT.W     D2
        BMI.S     UNIT_EMPTY_ERR
        CMP.W     UnitNtryCnt,D2
        BGE.S     UNIT_EMPTY_ERR
        ASL.W     #2,D2
        MOVEA.L   UTableBase,A1
        MOVE.L    0(A1,D2.W),D2
        BEQ.S     UNIT_EMPTY_ERR
        MOVEA.L   D2,A2
        MOVE.L    (A2),D2
        BEQ.W     IO_CORE_ERR
        MOVEA.L   D2,A1
        RTS
UNIT_EMPTY_ERR:
        MOVEM.L   (SP)+,D0/D3-D5/A2-A3
        MOVEQ     #-21,D0
        RTS
Open:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.L    A0,D5
        MOVE.W    D1,6(A0)
        TST.W     ($0A58).W
        BMI.S     OPEN_SCAN_UNIT_TBL
        SUBQ.W    #4,SP
        MOVE.L    #$44525652,-(SP)
        MOVEA.L   $12(A0),A3
        MOVE.L    A3,-(SP)
        _GetNamedResource
        MOVE.L    (SP)+,D3
        BEQ.S     OPEN_SCAN_UNIT_TBL
        MOVE.W    ($0A60).W,D0
        BNE.S     OPEN_CHK_INSTALL
        LINK.W    A6,#-$10E
        MOVE.L    D3,-(SP)
        PEA       -4(A6)
        PEA       -8(A6)
        PEA       -$10E(A6)
        _GetResInfo
        MOVE.W    -4(A6),D4
        NOT.W     D4
        UNLK      A6
        MOVE.W    D4,D0
        BSR.W     LOOKUP_UNIT_SLOT
        BNE.S     OPEN_INIT_DCE
        MOVE.W    D4,D0
        _DrvrInstall
OPEN_CHK_INSTALL:
        BNE.W     OPEN_EXIT
OPEN_INIT_DCE:
        MOVE.W    D4,D2
        BSR.W     LOOKUP_UNIT
        MOVE.L    D3,(A1)
        MOVEA.L   D3,A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0)+,4(A1)
        MOVE.L    (A0)+,$22(A1)
        MOVE.W    (A0)+,$26(A1)
        BCLR.B    #7,5(A1)
        BSET.B    #6,5(A1)
        BRA.S     OPEN_LOCK_DRIVER
OPEN_SCAN_UNIT_TBL:
        MOVEA.L   D5,A0
        MOVEA.L   UTableBase,A3
        MOVEQ     #9,D2
        MOVEQ     #-1,D4
OPEN_SCAN_NEXT_ENTRY:
        MOVE.L    (A3)+,D0
        BEQ.S     OPEN_SCAN_NEXT
        MOVEA.L   D0,A2
        MOVE.L    (A2),D0
        BEQ.S     OPEN_SCAN_NEXT
        MOVEA.L   D0,A1
        BTST.B    #6,5(A1)
        BNE.S     OPEN_SCAN_NEXT
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   $12(A0),A0
        MOVEA.L   (A1),A1
        LEA       $12(A1),A1
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.B    (A1)+,D0
        _CmpString
        MOVEM.L   (SP)+,A0-A1
        BEQ.S     OPEN_LOCK_DRIVER
OPEN_SCAN_NEXT:
        SUBQ.W    #1,D4
        SUBQ.W    #1,D2
        BGT.S     OPEN_SCAN_NEXT_ENTRY
        MOVE.W    6(A0),D1
        MOVEM.L   (SP)+,D3-D5/A2-A3
        JMP       FileOpen(PC)
OPEN_LOCK_DRIVER:
        BTST.B    #6,4(A1)
        BEQ.S     OPEN_CHK_PERM
        MOVEQ     #8,D0
        SWAP      D0
        _CompactMem
        MOVEA.L   (A1),A0
        BSET.B    #7,(A0)
        BSET.B    #7,(A2)
OPEN_CHK_PERM:
        MOVEA.L   D5,A0
        MOVE.W    D4,$18(A0)
        MOVEQ     #-23,D0
        MOVE.B    4(A1),D1
        MOVE.W    D1,D2
        OR.B      $1B(A0),D1
        EOR.B     D2,D1
        ANDI.B    #3,D1
        BNE.S     OPEN_EXIT
        BSET.B    #5,5(A1)
        BNE.S     OPEN_RET_NOERR
        MOVEQ     #8,D1
        BSR.W     CALL_DRV_ENTRY
        BTST.B    #6,4(A1)
        BNE.S     OPEN_RET_NOERR
        MOVEQ     #0,D0
OPEN_UNLOCK_RAM:
        MOVEA.L   (A1),A0
        BCLR.B    #7,(A0)
        BCLR.B    #7,(A2)
OPEN_EXIT:
        MOVEM.L   (SP)+,D3-D5/A2-A3
        RTS
OPEN_RET_NOERR:
        MOVEQ     #0,D0
        BRA.S     OPEN_EXIT
Close:
        MOVE.W    $18(A0),D2
        BMI.S     CLOSE_DEVICE
        JMP       FileClose(PC)
CLOSE_DEVICE:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        BSR.W     LOOKUP_UNIT
        BTST.B    #5,5(A1)
        BEQ.S     OPEN_RET_NOERR
CLOSE_WAIT_BUSY:
        BTST.B    #7,5(A1)
        BNE.S     CLOSE_WAIT_BUSY
        MOVEQ     #16,D1
        BSR.W     CALL_DRV_ENTRY
        BCLR.B    #5,5(A1)
        BRA.S     OPEN_UNLOCK_RAM
Read:
        MOVE.W    $18(A0),D2
        BMI.S     READ_DEVICE
        JMP       L_mFileRead(PC)
READ_DEVICE:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVEQ     #-19,D0
        MOVEQ     #0,D4
DEVIO_COMMON:
        BSR.W     LOOKUP_UNIT
        CMPI.B    #3,D1
        BGT.S     DEVIO_SET_INPROGRESS
        CLR.L     $28(A0)
DEVIO_SET_INPROGRESS:
        MOVE.W    #1,$10(A0)
        MOVE.W    D1,6(A0)
        MOVE.W    #2,4(A0)
        BTST.L    D4,4(A1)
        MOVEM.L   (SP)+,D3-D5/A2-A3
        BEQ.S     DEVIO_STORE_RESULT
        MOVEQ     #-28,D0
        BTST.B    #5,5(A1)
        BEQ.S     DEVIO_STORE_RESULT
        BTST.B    #9,D1
        BNE.W     START_HEAD_IOPARAM
        BTST.B    #$0A,D1
        BNE.W     ENQUEUE_IOREQ
        CLR.L     $C(A0)
        MOVE.L    A0,-(SP)
        BSR.W     ENQUEUE_IOREQ
        MOVEA.L   (SP)+,A0
DEVIO_POLL_RESULT:
        MOVE.W    $10(A0),D0
        BGT.S     DEVIO_POLL_RESULT
DEVIO_STORE_RESULT:
        RTS
Write:
        MOVE.W    $18(A0),D2
        BMI.S     WRITE_DEVICE
        JMP       FileWrite(PC)
WRITE_DEVICE:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVEQ     #-20,D0
        MOVEQ     #1,D4
        BRA.S     DEVIO_COMMON
Control:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.W    $18(A0),D2
        MOVEQ     #-17,D0
        MOVEQ     #2,D4
        BRA.S     DEVIO_COMMON
Status:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.W    $18(A0),D2
        CMPI.W    #1,$1A(A0)
        BEQ.S     STATUS_GET_DCE
        MOVEQ     #-18,D0
        MOVEQ     #3,D4
        BRA.W     DEVIO_COMMON
STATUS_GET_DCE:
        BSR.W     LOOKUP_UNIT
        MOVE.L    A2,$1C(A0)
        BRA.W     OPEN_RET_NOERR
KillIO:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.W    $18(A0),D2
        BSR.W     LOOKUP_UNIT
        MOVE.W    #1,$1A(A0)
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVEQ     #12,D1
        BSR.W     CALL_DRV_ENTRY
        BNE.S     KILLIO_RESTORE_SR
KILLIO_DRAIN_QUEUE:
        TST.L     8(A1)
        BEQ.S     KILLIO_DONE
        MOVEQ     #-27,D0
        MOVE.W    #$2300,D1
        BSR.W     DEQUEUE_IOREQ
        BRA.S     KILLIO_DRAIN_QUEUE
KILLIO_DONE:
        BSR.W     CLEAR_DRV_BUSY
        MOVEQ     #0,D0
KILLIO_RESTORE_SR:
        MOVE.W    (SP)+,SR
        BRA.W     OPEN_EXIT
DrvrInstall:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVEA.L   A0,A3
        MOVE.L    D0,D3
        BSR.S     LOOKUP_UNIT_SLOT
        BNE.S     DRVRINST_ZERO_DCE
        MOVEQ     #40,D0
        DC.W      $A522                   ; A-line trap
        BNE.S     DRVRINST_EXIT
DRVRINST_ZERO_DCE:
        MOVEQ     #39,D0
        MOVEA.L   (A0),A1
DRVRINST_ZERO_LOOP:
        CLR.B     (A1)+
        DBF       D0,DRVRINST_ZERO_LOOP
        MOVE.L    A0,(A2)
        MOVEA.L   (A0),A3
        BSET.B    #6,5(A3)
        MOVE.W    D3,$18(A3)
DRVRINST_RET_NOERR:
        MOVEQ     #0,D0
DRVRINST_EXIT:
        MOVEM.L   (SP)+,D3-D5/A2-A3
        RTS
LOOKUP_UNIT_SLOT:
        NOT.W     D0
        BMI.S     DRVRINST_BAD_REFNUM
        CMP.W     UnitNtryCnt,D0
        BGE.S     DRVRINST_BAD_REFNUM
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A2
        ADDA.W    D0,A2
        MOVEA.L   (A2),A0
        MOVE.L    A0,D0
        RTS
DRVRINST_BAD_REFNUM:
        BRA.W     UNIT_EMPTY_ERR
DrvrRemove:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        BSR.S     LOOKUP_UNIT_SLOT
        BEQ.S     DRVRINST_RET_NOERR
        MOVEA.L   A2,A3
        MOVEA.L   D0,A2
        MOVEA.L   (A2),A1
        BTST.B    #5,5(A1)
        BNE.S     DRVRREMOVE_STILL_OPEN
        BTST.B    #6,5(A1)
        BEQ.S     DRVRREMOVE_FREE_DCE
        MOVE.L    (A1),-(SP)
        _ReleaseResource
DRVRREMOVE_FREE_DCE:
        MOVEA.L   A2,A0
        _DisposHandle
        CLR.L     (A3)
        BRA.S     DRVRINST_RET_NOERR
DRVRREMOVE_STILL_OPEN:
        MOVEQ     #-25,D0
        BRA.S     DRVRINST_EXIT
